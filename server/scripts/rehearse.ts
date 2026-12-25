// 무중단 배포 예행연습: 진짜 PostgreSQL 하나 · 진짜 Caddy(운영과 같은 설정) 하나 · 서버 둘로, 손님이 쉬지 않고 요청하는 동안 바꿔 끼운다.
//   node scripts/rehearse.ts --caddy <caddy 실행 파일> --pg <PostgreSQL bin 폴더> [--old <옛 서버 폴더>]
//   --old = 옛 커밋의 저장소 사본 (git archive 로 푼 것, /v1/ready 가 있는 커밋). 주면 "옛 코드 → 지금 코드" 로 DB 바꾸기까지 연습한다
// 종료 코드 = 잃은 요청이 있거나 어긋나면 1. 만든 것은 모두 임시 폴더에 두고 끝나면 끈다.
import { execFileSync, spawn, type ChildProcess } from "node:child_process";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const arg = (name: string) => { const i = process.argv.indexOf(`--${name}`); return i < 0 ? "" : process.argv[i + 1]; };
const caddyExe = arg("caddy"), pg = arg("pg");
if (caddyExe === "" || pg === "") throw new Error("--caddy · --pg 가 필요하다");
const here = join(import.meta.dirname, "..");
const oldServer = arg("old") === "" ? here : join(arg("old"), "server");
const exe = process.platform === "win32" ? ".exe" : "";
const dir = mkdtempSync(join(tmpdir(), "rehearse-"));
const PG_PORT = 54329, WEB = 18080, ADMIN = 12919, OLD = 18787, NEW = 18788;
const running: ChildProcess[] = [];
const nap = (ms: number) => new Promise((r) => setTimeout(r, ms));
const say = (line: string) => console.log(`${((Date.now() - began) / 1000).toFixed(1).padStart(5)}초  ${line}`);
const began = Date.now();

function start(cmd: string, args: string[], cwd: string, env: Record<string, string> = {}): ChildProcess {
	const child = spawn(cmd, args, { cwd, env: { ...process.env, ...env }, stdio: ["ignore", "pipe", "pipe"] });
	child.stderr?.on("data", (d: Buffer) => { log += d.toString(); });
	child.stdout?.on("data", (d: Buffer) => { log += d.toString(); });
	running.push(child);
	return child;
}
let log = "";
async function until(what: string, ask: () => Promise<boolean>, sec = 40): Promise<void> {
	const end = Date.now() + sec * 1000;
	while (Date.now() < end) { if (await ask().catch(() => false)) return; await nap(150); }
	throw new Error(`${what}: ${sec}초 안에 되지 않았다\n${log.slice(-3000)}`);
}
const ok = (url: string) => async () => (await fetch(url, { signal: AbortSignal.timeout(1500) })).ok;

function server(code: string, port: number, release: string): ChildProcess {
	return start("node", ["src/main.ts"], code, { PORT: String(port), HOST: "127.0.0.1", DATABASE_URL: DB, RELEASE: release, DRAIN_SEC: "3", SERVE_FILE: flag(release), TRUST_PROXY: "1", ALLOW_TEST_PURCHASE: "1", ADMIN_KEY: "k" });
}
const flag = (release: string) => join(dir, `serving-${release}`);
/** 운영의 Caddyfile 에서 API 자리만 그대로 떼어 쓴다 (주소 · 기록 폴더만 이 컴퓨터 것으로) */
function caddyfile(): void {
	const real = readFileSync(join(here, "deploy", "caddy", "Caddyfile"), "utf-8");
	const from = real.indexOf("{$DOMAIN} {"), to = real.indexOf("\n}\n", from) + 3;
	const block = real.slice(from, to).replace("{$DOMAIN}", `http://127.0.0.1:${WEB}`).replace("	import access api\n", "").replace("api-blue:8787 api-green:8787", `127.0.0.1:${NEW} 127.0.0.1:${OLD}`);
	writeFileSync(join(dir, "Caddyfile"), `{\n	admin 127.0.0.1:${ADMIN}\n	auto_https off\n	http_port ${WEB}\n}\n${block}`);
}
const DB = `postgres://game@127.0.0.1:${PG_PORT}/postgres`;
const base = `http://127.0.0.1:${WEB}`;
let bad = 1;
try {
	execFileSync(join(pg, `initdb${exe}`), ["-D", join(dir, "db"), "-U", "game", "--auth=trust", "-E", "UTF8", "--locale=C"], { stdio: "pipe" });
	start(join(pg, `postgres${exe}`), ["-D", join(dir, "db"), "-p", String(PG_PORT), "-c", "listen_addresses=127.0.0.1", "-c", "unix_socket_directories=", "-c", "max_connections=40", "-c", "fsync=off"], dir);
	const { default: pgLib } = await import("pg");
	await until("DB", async () => { const c = new pgLib.Client(DB); await c.connect(); await c.end(); return true; });
	const first = server(oldServer, OLD, "old");
	writeFileSync(flag("old"), "");
	await until("옛 서버", ok(`http://127.0.0.1:${OLD}/v1/ready`));
	caddyfile();
	start(caddyExe, ["run", "--config", join(dir, "Caddyfile"), "--adapter", "caddyfile"], dir);
	await until("Caddy", ok(`${base}/v1/health`));
	say("옛 서버가 손님을 받는다");

	// 손님 12명: 저마다 계정을 만들고, 상태를 묻고, 뽑고(돈이 드는 요청), 다시 로그인한다. 사이사이 쉬지 않는다
	const lost: string[] = [], slow: number[] = [];
	let done = 0, go = true, pulls = 0;
	const seen: Record<string, number> = {};
	const call = async (who: number, method: string, path: string, token = "", payload?: object): Promise<any> => {
		const at = Date.now();
		try {
			const res = await fetch(base + path, { method, signal: AbortSignal.timeout(10_000), headers: { "content-type": "application/json", "x-app": "android/0.1.0", ...(token === "" ? {} : { authorization: `Bearer ${token}` }) }, body: payload === undefined ? undefined : JSON.stringify(payload) });
			const text = await res.text();
			slow.push(Date.now() - at);
			done++;
			if (res.status >= 500 || res.status === 404) lost.push(`${method} ${path} → ${res.status} ${text.slice(0, 80)}`);
			return { status: res.status, body: text === "" ? {} : JSON.parse(text) };
		} catch (err) {
			lost.push(`${method} ${path} (손님 ${who}) → ${String((err as Error).cause ?? err)}`);
			return { status: 0, body: {} };
		}
	};
	const guest = async (n: number) => {
		const device = `rehearse-device-${String(n).padStart(4, "0")}`;
		const me = await call(n, "POST", "/v1/auth/device", "", { device_id: device });
		const token = me.body.token as string;
		for (let i = 0; go; i++) {
			const state = await call(n, "GET", "/v1/state", token);
			if (state.status === 401) lost.push(`손님 ${n}: 로그인이 풀렸다`);
			const day = i % 6 === 0 ? await call(n, "POST", "/v1/gacha/pull", token, { pool: ["character", "weapon", "part"][(i / 6) % 3], count: 1, request_id: `r-${n}-${i}-xxxxxxxx` }) : null;
			if (day?.status === 200) pulls++;
			const health = await call(n, "GET", "/v1/health");
			const release = String(health.body.release ?? "old") || "old";
			seen[release] = (seen[release] ?? 0) + 1;
			await nap(40);
		}
	};
	const crowd = Array.from({ length: 12 }, (_, n) => guest(n));
	await nap(3000);

	say("DB 바꾸기 (옛 서버가 손님을 받는 채로)");
	say(`  ${execFileSync("node", ["src/migrate.ts"], { cwd: here, env: { ...process.env, DATABASE_URL: DB } }).toString().trim().split("\n").at(-1)}`);
	const second = server(here, NEW, "new");
	await until("새 서버", async () => { execFileSync("node", ["src/smoke.ts", "new"], { cwd: here, env: { ...process.env, PORT: String(NEW) }, stdio: "pipe" }); return true; });
	say("새 서버가 검사를 통과했다 → 받기 시작하고, 옛 서버가 비킨다");
	writeFileSync(flag("new"), "");
	await nap(3000);
	rmSync(flag("old"));
	await nap(3000);
	say(`옛 서버를 끈다 (지금까지 ${done}건, 잃은 것 ${lost.length})`);
	first.kill("SIGTERM");
	await nap(3000);

	say("새 서버가 갑자기 죽었다가 2초 뒤 다시 켜진다 (Caddy 가 붙들어 둔다)");
	const before = lost.length;
	second.kill("SIGKILL");
	await nap(500);
	const third = server(here, NEW, "new");
	await until("다시 켜짐", ok(`http://127.0.0.1:${NEW}/v1/ready`));
	await nap(3000);
	const crash = lost.length - before;
	go = false;
	await Promise.all(crowd);
	third.kill("SIGTERM");

	slow.sort((a, b) => a - b);
	say(`요청 ${done}건 · 뽑기 성공 ${pulls}번 · 버전마다 ${JSON.stringify(seen)}`);
	say(`답까지: 가운데 ${slow[Math.floor(slow.length / 2)]}ms · 99% ${slow[Math.floor(slow.length * 0.99)]}ms · 가장 느린 ${slow.at(-1)}ms`);
	say(`바꿔 끼우는 동안 잃은 요청 ${before} · 갑자기 죽었을 때 잃은 요청 ${crash} (그 순간 처리하던 것)`);
	for (const line of new Set(lost)) console.log(`   ✗ ${line}`);
	// 갑자기 죽는 순간 처리하던 요청은 답을 못 받는다 → 게임이 같은 request_id 로 다시 보낸다. 손님 수보다 많으면 다른 문제다
	bad = before === 0 && crash <= 12 && (seen.new ?? 0) > 0 ? 0 : 1;
	console.log(bad === 0 ? "통과" : "실패");
} catch (err) {
	console.error(err);
} finally {
	for (const child of running.reverse()) child.kill(process.platform === "win32" ? "SIGKILL" : "SIGINT");
	await nap(500);
	process.exit(bad);
}
