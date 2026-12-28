// DB 한 겹: 운영은 PostgreSQL(pg), 테스트 · 로컬 개발은 PGlite(같은 PostgreSQL 을 Node 안에서) — 같은 SQL 을 쓴다.
// 돈이 걸린 변경은 전부 tx() 안에서: 지갑 · 보유 · 기록이 한꺼번에 바뀌거나 하나도 안 바뀐다.
import { mkdirSync, readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

export interface Queryable {
	query<T = Record<string, unknown>>(sql: string, params?: unknown[]): Promise<{ rows: T[] }>;
}

export interface Db extends Queryable {
	tx<T>(fn: (q: Queryable) => Promise<T>): Promise<T>;
	close(): Promise<void>;
}

/** DATABASE_URL 이 있으면 PostgreSQL, 없으면 PGlite (dir = "" 이면 메모리, 아니면 그 폴더에 저장) */
export async function openDb(url: string, pgliteDir: string): Promise<Db> {
	return url !== "" ? openPg(url) : openPglite(pgliteDir);
}

async function openPg(url: string): Promise<Db> {
	const { default: pg } = await import("pg");
	pg.types.setTypeParser(20, (v: string) => Number(v));
	// 안전장치: 한 쿼리 10초 · 트랜잭션 중 멈춤 30초 · 연결 대기 5초를 넘기면 끊는다 (잠긴 줄이 요청 전체를 막지 않게). docs/SERVER_OPS.md
	const pool = new pg.Pool({
		connectionString: url, max: 10,
		statement_timeout: 10_000, idle_in_transaction_session_timeout: 30_000, connectionTimeoutMillis: 5_000,
	});
	pool.on("error", (err) => console.error("[db] 유휴 연결 오류", err.message));
	return {
		query: (sql, params) => pool.query(sql, params as unknown[]) as never,
		tx: (fn) => untangled(async () => runTx(await pool.connect(), fn)),
		close: () => pool.end(),
	};
}

/** 풀에서 빌린 연결 하나 (release(true) = 풀에 돌려주지 않고 버린다) */
export interface Client {
	query(sql: string, params?: unknown[]): Promise<unknown>;
	release(broken?: boolean): void;
}

/** 트랜잭션 하나. 되돌리기마저 실패하면(연결이 끊김 · 시간 제한) 처음 오류를 그대로 던지고, 반쯤 열린 연결은 버린다 —
 *  풀에 돌려주면 다음 손님의 요청이 앞사람의 트랜잭션 안에서 돈다 */
export async function runTx<T>(client: Client, fn: (q: Queryable) => Promise<T>): Promise<T> {
	let broken = false;
	try {
		await client.query("BEGIN");
		const out = await fn({ query: (sql, params) => client.query(sql, params) as never });
		await client.query("COMMIT");
		return out;
	} catch (err) {
		await client.query("ROLLBACK").catch((lost: unknown) => {
			broken = true;
			console.error("[db] 되돌리기 실패, 연결을 버린다", lost instanceof Error ? lost.message : lost);
		});
		throw err;
	} finally {
		client.release(broken);
	}
}

/** 두 요청이 서로의 줄을 기다리면(교착) PostgreSQL 이 하나를 되돌린다 → 되돌려진 쪽을 처음부터 다시 한다. 아무것도 남지 않았으므로 두 번 되는 일은 없다 */
export async function untangled<T>(run: () => Promise<T>): Promise<T> {
	for (let attempt = 1; ; attempt++) {
		try {
			return await run();
		} catch (err) {
			if ((err as { code?: string }).code !== "40P01" || attempt >= DEADLOCK_TRIES) throw err;
		}
	}
}
const DEADLOCK_TRIES = 3;

async function openPglite(dir: string): Promise<Db> {
	const { PGlite, types } = await import("@electric-sql/pglite");
	if (dir !== "") mkdirSync(dir, { recursive: true });
	const db = new PGlite(dir === "" ? undefined : dir, { parsers: { [types.INT8]: (v: string) => Number(v) } });
	const run: Queryable["query"] = (sql, params) => db.query(sql, params as unknown[]) as never;
	return {
		query: run,
		tx: (fn) => db.transaction((t) => fn({ query: (sql, params) => t.query(sql, params as unknown[]) as never })),
		close: () => db.close(),
	};
}

/** migrations/*.sql 을 이름 순서대로, 아직 안 한 것만 (schema_migrations 에 기록) */
export async function migrate(db: Db, dir: string): Promise<string[]> {
	await db.query("CREATE TABLE IF NOT EXISTS schema_migrations (name text PRIMARY KEY, applied_at timestamptz NOT NULL DEFAULT now())");
	for (let attempt = 1; ; attempt++) {
		try {
			return await migrateOnce(db, dir);
		} catch (err) {
			// 55P03 = 표 잠금을 기다리다 그만둠: 옛 서버가 긴 일을 하는 중이다. 손님을 줄 세우지 않게 물러났다가 다시 한다
			if ((err as { code?: string }).code !== "55P03" || attempt >= LOCK_TRIES) throw err;
			await new Promise((done) => setTimeout(done, 2000));
		}
	}
}

/** 배포할 때는 옛 서버가 손님을 받는 동안 돈다. 두 서버가 함께 켜져도 파일마다 하나씩만 하게 advisory 잠금을 잡고, 잡은 뒤 했는지 다시 본다 */
const LOCK_KEY = 5_000_019;
const LOCK_TRIES = 10;

async function migrateOnce(db: Db, dir: string): Promise<string[]> {
	const done = new Set((await db.query<{ name: string }>("SELECT name FROM schema_migrations")).rows.map((r) => r.name));
	const applied: string[] = [];
	for (const name of readdirSync(dir).filter((f) => f.endsWith(".sql")).sort()) {
		if (done.has(name)) continue;
		const sql = readFileSync(join(dir, name), "utf-8");
		const ran = await db.tx(async (q) => {
			// 요청용 시간 제한(10초)은 마이그레이션에 걸지 않는다 — 큰 표의 인덱스 · 바꾸기는 오래 걸릴 수 있다
			await q.query("SET LOCAL statement_timeout = 0");
			await q.query("SELECT pg_advisory_xact_lock($1)", [LOCK_KEY]);
			if ((await q.query("SELECT 1 FROM schema_migrations WHERE name = $1", [name])).rows.length > 0) return false;
			await q.query("SET LOCAL lock_timeout = '5s'");
			for (const statement of splitSql(sql)) await q.query(statement);
			await q.query("INSERT INTO schema_migrations (name) VALUES ($1)", [name]);
			return true;
		});
		if (ran) applied.push(name);
	}
	return applied;
}

/** 세미콜론으로 나눈 문장들 (-- 주석 줄은 뺀다). 마이그레이션에는 함수 본문($$) 을 쓰지 않는다 */
function splitSql(sql: string): string[] {
	return sql
		.split("\n")
		.filter((line) => !line.trim().startsWith("--"))
		.join("\n")
		.split(";")
		.map((s) => s.trim())
		.filter(Boolean);
}
