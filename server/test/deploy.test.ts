// 배포 스크립트 (deploy/deploy.sh) 를 가짜 docker · 진짜 git 으로: 어디서 실패해도 손님을 받는 서버가 하나는 켜져 있고, 되돌리기는 늘 잘 돌던 배포로 간다.
import assert from "node:assert/strict";
import { execFileSync, spawn } from "node:child_process";
import { chmodSync, cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { describe, test } from "node:test";

const HERE = import.meta.dirname;
const SCRIPT = join(HERE, "..", "deploy", "deploy.sh");
const BASH = process.platform === "win32" ? "C:/Program Files/Git/bin/bash.exe" : "bash";
const posix = (p: string) => (process.platform === "win32" ? p.replace(/^([A-Za-z]):/, (_, d: string) => `/${d.toLowerCase()}`).replaceAll("\\", "/") : p);

class Host {
	readonly root = mkdtempSync(join(tmpdir(), "deploy-"));
	readonly app = join(this.root, "app");
	readonly fake = join(this.root, "fake");
	private n = 0;

	/** from 을 주면 그 서버를 통째로 베낀다 */
	constructor(from?: Host) {
		if (from !== undefined) {
			cpSync(from.root, this.root, { recursive: true });
			this.n = from.n;
			return;
		}
		for (const dir of ["app/server/deploy/caddy", "app/data/generated", "app/data/config", "fake/run", "fake/serve", "fake/hash", "bin"]) mkdirSync(join(this.root, dir), { recursive: true });
		cpSync(join(HERE, "fake_host"), join(this.root, "bin"), { recursive: true });
		writeFileSync(join(this.app, ".gitignore"), "server/deploy/.env\n");
		writeFileSync(join(this.app, "server/deploy/.env"), "DOMAIN=api.test\nALERT_WEBHOOK=https://hook.test/x\n");
		writeFileSync(join(this.app, "server/deploy/backup.sh"), "#!/usr/bin/env bash\necho 백업 >> \"$FAKE/events\"\n");
		chmodSync(join(this.app, "server/deploy/backup.sh"), 0o755); // 리눅스는 실행 권한이 없으면 부르지 못한다 (윈도우는 가리지 않는다)
		for (const f of ["data/generated/a.json", "data/config/balance.json", "project.godot", "server/Dockerfile", "server/deploy/caddy/Caddyfile"]) writeFileSync(join(this.app, f), "x");
		this.git("init", "-q", "-b", "main");
		this.git("config", "core.autocrlf", "false");
		writeFileSync(join(this.fake, "run/legacy"), "old");
		writeFileSync(join(this.fake, "hash/db"), "db1\n");
		writeFileSync(join(this.fake, "hash/caddy"), "caddy0\n");
	}

	git(...args: string[]): string {
		return execFileSync("git", ["-c", "user.name=t", "-c", "user.email=t@t", ...args], { cwd: this.app, encoding: "utf-8" }).trim();
	}

	commit(hashes = { db: "db1", caddy: "caddy1" }): string {
		writeFileSync(join(this.app, "server/deploy/docker-compose.yml"), `# db-설정 ${hashes.db}\n# caddy-설정 ${hashes.caddy}\n`);
		writeFileSync(join(this.app, "server/version.txt"), String(++this.n));
		this.git("add", "-A");
		this.git("update-index", "--chmod=+x", "server/deploy/backup.sh");
		this.git("commit", "-qm", `배포 "${this.n}"`);
		return this.git("rev-parse", "HEAD");
	}

	async run(args: string[], fail = ""): Promise<{ code: number; events: string[]; out: string }> {
		const before = this.events().length;
		// 윈도우의 git bash 는 자기 폴더를 PATH 맨 앞에 넣으므로, 가짜 프로그램 폴더는 bash 안에서 앞에 놓는다
		const child = spawn(BASH, ["-c", 'PATH="$BIN:$PATH"; exec bash "$0" "$@"', posix(SCRIPT), ...args], {
			env: { ...process.env, BIN: posix(join(this.root, "bin")), APP: posix(this.app), STATE: posix(join(this.root, "state")), LOG: posix(join(this.root, "log")), LOCK: posix(join(this.root, "lock")), FAKE: posix(this.fake), FAIL: fail, GOOD: this.serving(), WAIT_READY: "2", WATCH_SEC: "1", SETTLE: "0" },
		});
		let out = "";
		child.stdout.on("data", (d: Buffer) => { out += d.toString(); });
		child.stderr.on("data", (d: Buffer) => { out += d.toString(); });
		const code = await new Promise<number>((done) => child.on("close", (c) => done(c ?? -1)));
		return { code, events: this.events().slice(before), out };
	}

	private read(name: string): string { return existsSync(join(this.fake, name)) ? readFileSync(join(this.fake, name), "utf-8") : ""; }
	events(): string[] { return this.read("events").split("\n").filter(Boolean); }
	told(): string[] { return this.read("told").split("\n").filter(Boolean).map((l) => JSON.parse(l).content); }
	/** 지금 손님이 가는 자리와 거기서 도는 버전 ("" = 꺼진 곳을 가리킨다) */
	serving(): string {
		if (this.read("hash/caddy").trim() === "caddy0") return "legacy";
		return ["blue", "green"].find((slot) => existsSync(join(this.fake, "run", slot)) && existsSync(join(this.fake, "serve", slot))) ?? "";
	}
	/** 한 일을 처음부터 따라가며: Caddy 가 새 설정이 된 뒤로 받는 서버가 하나도 없던 순간이 있었나 */
	neverEmpty(): boolean {
		const on = new Set<string>();
		let modern = false;
		return this.events().every((e) => {
			const [what, slot] = e.split(" ");
			if (e === "다시 만듦 caddy") modern = true;
			if (what === "받음") on.add(slot);
			if (what === "비킴" || what === "끔") on.delete(slot);
			return !modern || on.size > 0;
		});
	}
	version(): string { return this.read(`run/${this.serving()}`).trim(); }
	head(): string { return this.git("rev-parse", "HEAD"); }
}

const short = (sha: string) => sha.slice(0, 12);

/** 두 번 배포해 blue → green 까지 온 서버. 한 번만 만들고 시험마다 베껴 쓴다 */
const ready = (async () => {
	const host = new Host();
	const first = host.commit();
	const one = await host.run(["deploy", first, "--gap"]);
	assert.equal(one.code, 0, one.out);
	const second = host.commit();
	const two = await host.run(["deploy", second]);
	assert.equal(two.code, 0, two.out);
	assert.deepEqual([host.serving(), host.version()], ["green", short(second)]);
	return { host, first, second };
})();
async function settled(): Promise<{ host: Host; first: string; second: string }> {
	const made = await ready;
	return { ...made, host: new Host(made.host) };
}

test("이미지에 담는 파일은 모두 보내는 목록(Dockerfile.dockerignore)과 배포 묶음(deploy.sh)에 있다", () => {
	const lines = (file: string) => readFileSync(join(HERE, "..", file), "utf-8").split("\n");
	const wanted = lines("Dockerfile").filter((l) => l.startsWith("COPY ")).flatMap((l) => l.split(/\s+/).slice(1, -1));
	const sent = lines("Dockerfile.dockerignore").filter((l) => l.startsWith("!")).map((l) => l.slice(1).trim());
	const packed = (/archive "\$TARGET" ([^|]+)\|/.exec(readFileSync(SCRIPT, "utf-8"))?.[1] ?? "").trim().split(/\s+/);
	const under = (file: string, tops: string[]) => tops.some((top) => file === top || file.startsWith(`${top}/`));
	assert.ok(wanted.length > 5);
	assert.deepEqual(wanted.filter((file) => !under(file, sent)), []);
	assert.deepEqual(wanted.filter((file) => !under(file, packed)), []);
});

describe("배포 스크립트", { concurrency: 6 }, () => {
test("첫 전환: 끊김을 허락해야 시작하고, 예전 컨테이너는 새 서버가 답한 뒤에야 꺼진다", async () => {
	const host = new Host();
	const sha = host.commit();
	const no = await host.run(["deploy", sha]);
	assert.deepEqual([no.code, no.events, host.version()], [1, [], "old"], no.out);
	const yes = await host.run(["deploy", sha, "--gap"]);
	assert.equal(yes.code, 0, yes.out);
	assert.deepEqual(yes.events, ["이미지", "백업", "DB 바꾸기", `켬 blue ${short(sha)}`, "받음 blue", "다시 만듦 caddy", "끔 legacy"]);
	assert.equal(host.version(), short(sha));
	assert.match(host.told().at(-1) ?? "", /✅ 배포 끝/);
});

test("평소 배포: 새 것을 띄워 검사 → 보낼 곳 바꾸기 → 옛 것 끄기. caddy · db 는 건드리지 않는다", async () => {
	const { host, second } = await settled();
	const third = host.commit();
	const res = await host.run(["deploy", third]);
	assert.deepEqual([res.code, res.events], [0, ["이미지", "백업", "DB 바꾸기", `켬 blue ${short(third)}`, "받음 blue", "비킴 green", "끔 green"]], res.out);
	assert.equal(host.head(), third);
	const back = await host.run(["rollback"]);
	assert.deepEqual([back.code, back.events], [0, [`켬 green ${short(second)}`, "받음 green", "비킴 blue", "끔 blue"]], back.out);
	assert.deepEqual([host.version(), host.head()], [short(second), second]);
	assert.ok(host.neverEmpty(), "받는 서버가 없던 순간이 있다");
});

test("db · caddy 설정이 바뀐 배포는 허락 없이는 시작하지 않는다", async () => {
	const { host, second } = await settled();
	const res = await host.run(["deploy", host.commit({ db: "db2", caddy: "caddy1" })]);
	assert.deepEqual([res.code, res.events, host.version()], [1, [], short(second)]);
	assert.match(res.out, /db 컨테이너/);
});

for (const [fail, what] of [["build", "이미지를 못 만듦"], ["migrate", "DB 를 못 바꿈"], ["smoke", "검사에 떨어짐"], ["outside", "바꾼 뒤 응답이 나쁨"], ["crash", "바꾼 뒤 자꾸 다시 켜짐"]] as const) {
	test(`실패 (${what}): 손님은 옛 서버를 계속 쓰고, 뒤의 되돌리기도 멀쩡하다`, async () => {
		const { host, first, second } = await settled();
		const third = host.commit();
		host.git("checkout", "-q", "--detach", second);
		const res = await host.run(["deploy", third], fail);
		assert.equal(res.code, 1, res.out);
		assert.deepEqual([host.serving(), host.version(), host.head()], ["green", short(second), second], res.out);
		assert.ok(!res.events.some((e) => e.startsWith("끔 green")), "옛 서버를 끄지 않았다");
		assert.ok(!existsSync(join(host.fake, "run/blue")), "떨어진 새 서버가 남지 않는다");
		assert.ok(host.neverEmpty(), "받는 서버가 없던 순간이 있다");
		if (fail !== "build") assert.match(host.told().at(-1) ?? "", /❌|↩️/);
		const back = await host.run(["rollback"]);
		assert.deepEqual([back.code, host.version()], [0, short(first)], `실패한 배포가 아니라 그 앞의 잘 돌던 배포로\n${back.out}`);
	});
}

test("첫 전환이 나빠도 예전 컨테이너로 저절로 돌아간다", async () => {
	const host = new Host();
	const old = host.commit({ db: "db1", caddy: "caddy0" });
	const next = host.commit();
	host.git("checkout", "-q", "--detach", old);
	const res = await host.run(["deploy", next, "--gap"], "outside");
	assert.deepEqual([res.code, host.serving(), host.version()], [1, "legacy", "old"], res.out);
});

test("새 Caddyfile 이 틀렸으면 알리고 옛 설정으로 계속 돈다", async () => {
	const { host, second } = await settled();
	writeFileSync(join(host.app, "server/deploy/caddy/Caddyfile"), "틀린 설정");
	const third = host.commit();
	host.git("checkout", "-q", "--detach", second);
	const res = await host.run(["deploy", third], "caddyfile");
	assert.deepEqual([res.code, host.version()], [0, short(third)], res.out);
	assert.ok(host.told().some((l) => l.includes("Caddyfile")));
});
});
