// DB 한 겹: 로컬 개발 DB(PGlite 파일)는 없는 폴더도 만들고, 껐다 켜도 데이터가 남는다
import assert from "node:assert/strict";
import { mkdtempSync, readdirSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { test } from "node:test";
import { migrate, openDb } from "../src/db.ts";

test("PGlite 파일 DB: 없는 하위 폴더를 만들고, 다시 열어도 데이터 · 마이그레이션 기록이 남는다", async () => {
	const root = mkdtempSync(join(tmpdir(), "5min-db-"));
	const dir = join(root, "nested", "pglite");
	try {
		const first = await openDb("", dir);
		const all = readdirSync(join(import.meta.dirname, "..", "migrations")).filter((f) => f.endsWith(".sql")).sort();
		assert.deepEqual(await migrate(first, join(import.meta.dirname, "..", "migrations")), all);
		await first.query("INSERT INTO players (nickname) VALUES ('남는다')");
		await first.close();
		const again = await openDb("", dir);
		assert.deepEqual(await migrate(again, join(import.meta.dirname, "..", "migrations")), []);
		const { rows } = await again.query<{ nickname: string }>("SELECT nickname FROM players");
		assert.deepEqual(rows.map((r) => r.nickname), ["남는다"]);
		await again.close();
	} finally {
		rmSync(root, { recursive: true, force: true });
	}
});
