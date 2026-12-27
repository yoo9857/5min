// 랭킹 (docs/RANKING.md): 주 나누기 · 보스 타임어택 · 무한 모드 이번 주 / 역대 · 내 주변 · 운영자 숨기기 · 닉네임 금칙어 · 계정 합치기 · 보스 기록 옮겨 담기
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { after, before, describe, test } from "node:test";
import { lockPlayers, mergeInto } from "../src/merge.ts";
import { bossBoard, endlessBoard, nicknameBanned, nicknameKey, weekEnd, weekKey, weekOfDay } from "../src/ranking.ts";
import { harness, requestId, type Harness } from "./helpers.ts";

let h: Harness;
before(async () => { h = await harness({ devUnlock: true }); });
after(async () => { await h.close(); });

const ADMIN = { "x-admin-key": "test-admin-key" };
const version = () => Number((h.data.balance.boss as Record<string, number>).rules_version);
const tick = (ms: number) => { h.clock.now = new Date(h.clock.now.getTime() + ms); };
const board = (token: string, query: string) => h.call("GET", `/v1/ranking?${query}`, token);

async function player(name: string) {
	const p = await h.login();
	await h.call("PUT", "/v1/profile", p.token, { nickname: name });
	return p;
}

/** 무한 모드 한 판 (버틴 초 · 처치), 실제로 그만큼 시간이 흐른 뒤 보고 */
async function endless(token: string, survived: number, kills: number, classId = "swordsman") {
	const start = await h.call("POST", "/v1/battle/start", token, { mode: "endless", class_id: classId });
	assert.equal(start.status, 200, JSON.stringify(start.body));
	tick(survived * 1000);
	const res = await h.call("POST", "/v1/battle/report", token, {
		request_id: requestId(), battle_id: start.body.battle_id, victory: false, survived_sec: survived, kills, gold_earned: 10, circle_ratio: 0,
	});
	assert.equal(res.status, 200, JSON.stringify(res.body));
	return res.body;
}

const rounds = [
	{ pads_ms: [4400], success: true, broken: true },
	{ pads_ms: [36000], success: true, broken: true },
	{ pads_ms: [66000, 69500], success: true, broken: true },
];
const win = { mode: "boss", raid_id: "bell_warden", difficulty: "normal", victory: true, outcome: "victory", elapsed_ms: 80000, circle_ratio: 0.8,
	hero_ratio: 0.5, boss_hp: 0, phase: 3, echoes: 3, attempts: 3, kills: 15, gold_earned: 0, rounds };

/** 보스 한 판 (1-10 을 깬 계정), extra 로 경과 · 수호석 · 승패를 바꾼다 */
async function boss(token: string, playerId: string, extra: object = {}, classId = "swordsman") {
	await h.db.query("INSERT INTO story_stars (player_id, stage_id, stars) VALUES ($1, 'forest_10', 1) ON CONFLICT DO NOTHING", [playerId]);
	const start = await h.call("POST", "/v1/battle/start", token, { mode: "boss", raid_id: "bell_warden", difficulty: "normal", stage_id: "", request_id: requestId(), class_id: classId });
	assert.equal(start.status, 200, JSON.stringify(start.body));
	tick(90000);
	const res = await h.call("POST", "/v1/battle/report", token, { ...win, request_id: requestId(), battle_id: start.body.battle_id, ...extra });
	assert.equal(res.status, 200, JSON.stringify(res.body));
	return res.body;
}

describe("주 나누기 (서버 날짜, 월요일 0시)", () => {
	test("한국 시각 일요일 23:59 는 지난주, 월요일 0시부터 새 주 · 끝나는 때 · 해 넘김", () => {
		assert.equal(weekKey(h.data, new Date("2026-12-20T14:59:59Z")), "2026-W51");
		assert.equal(weekKey(h.data, new Date("2026-12-20T15:00:00Z")), "2026-W52");
		assert.equal(weekEnd(h.data, new Date("2026-12-14T03:00:00Z")).toISOString(), "2026-12-20T15:00:00.000Z");
		assert.equal(weekEnd(h.data, new Date("2026-12-20T15:00:00Z")).toISOString(), "2026-12-27T15:00:00.000Z");
		assert.equal(weekOfDay("2027-01-01"), "2026-W53", "2026년은 53주까지 (1월 1일이 목요일)");
		assert.equal(weekOfDay("2027-01-04"), "2027-W01");
		assert.equal(bossBoard("bell_warden", "normal", 3, "2026-W52"), "boss:bell_warden:normal:3:2026-W52");
		assert.equal(endlessBoard(), "endless_best");
	});
});

describe("닉네임 금칙어", () => {
	test("정리 규칙: 전각 → 반각 · 소문자 · 빈칸 · 기호 · 숫자 빼기 (게임 nickname_rules.gd 와 같은 예)", () => {
		assert.equal(nicknameKey(" Ｆ.u-c_k 1 "), "fuck");
		assert.equal(nicknameKey("꼬마 용사"), "꼬마용사");
		for (const bad of ["씨 발", "ｆｕｃｋ", "s.h.i.t", "운영자123", "GM", "g m", "병1신"]) assert.equal(nicknameBanned(h.data, bad), true, bad);
		for (const ok of ["꼬마 용사", "GMaster", "용사123", "", "별빛"]) assert.equal(nicknameBanned(h.data, ok), false, ok);
	});

	test("서버가 막는다: 금칙어 닉네임은 400 nickname_banned, 원래 이름은 그대로", async () => {
		const { token } = await player("착한용사");
		const res = await h.call("PUT", "/v1/profile", token, { nickname: "시 발 놈" });
		assert.equal(res.status, 400);
		assert.equal(res.body.error, "nickname_banned");
		assert.equal((await h.call("GET", "/v1/state", token)).body.state.nickname, "착한용사");
	});
});

describe("무한 모드 이번 주 / 역대", () => {
	test("버틴 시간 → 같으면 처치 수, 이번 주 판은 시작한 주, 쓴 용사는 가진 것만, 남은 시간 · 전체 인원", async () => {
		h.clock.now = new Date("2026-12-14T03:00:00Z");
		const a = await player("긴밤A"), b = await player("긴밤B"), c = await player("긴밤C");
		await endless(a.token, 300, 100);
		const gacha = h.data.balance.gacha as Record<string, unknown>;
		const everything = gacha.own_everything;
		try {
			gacha.own_everything = false;
			await endless(b.token, 300, 120, "mage");
		} finally { gacha.own_everything = everything; }
		await endless(c.token, 200, 500, "mage");
		const strange = await h.call("POST", "/v1/battle/start", c.token, { mode: "endless", class_id: "constructor" });
		assert.equal((await h.db.query<{ class_id: string }>("SELECT class_id FROM battles WHERE id = $1", [strange.body.battle_id])).rows[0].class_id, "");
		const week = await board(a.token, "board=endless&period=week");
		assert.equal(week.status, 200);
		assert.equal(week.body.board, "endless:2026-W51");
		assert.equal(week.body.kind, "endless");
		assert.ok(week.body.ends_in > 0 && week.body.ends_in <= 7 * 86400, String(week.body.ends_in));
		const names = week.body.top.map((r: { nickname: string }) => r.nickname);
		assert.deepEqual(names.slice(0, 3), ["긴밤B", "긴밤A", "긴밤C"], "같은 300초면 처치가 많은 B 가 앞");
		const rowB = week.body.top[0];
		assert.equal(rowB.score, 300);
		assert.equal(rowB.tiebreak, 120);
		assert.equal(rowB.class_id, "", "가지지 않은 용사는 적지 않는다 (고른 용사도 없으면 빈칸)");
		assert.equal(week.body.top[2].class_id, "mage");
		assert.equal(week.body.me.rank, 2);
		assert.equal(week.body.total, 3);
		assert.deepEqual(week.body.around, []);
		const all = await board(a.token, "board=endless&period=all");
		assert.equal(all.body.board, "endless_best");
		assert.equal(all.body.ends_in, 0);
		assert.equal((await board(a.token, "board=endless_best")).body.board, "endless_best", "옛 게임의 board 값도 받는다");

		// 일요일 23시 59분에 시작한 판은 월요일에 끝나도 그 주 판으로
		h.clock.now = new Date("2026-12-20T14:59:00Z");
		const late = await h.call("POST", "/v1/battle/start", a.token, { mode: "endless", class_id: "swordsman" });
		tick(400_000);
		await h.call("POST", "/v1/battle/report", a.token, { request_id: requestId(), battle_id: late.body.battle_id, victory: false, survived_sec: 400, kills: 10, gold_earned: 0, circle_ratio: 0 });
		const lastWeek = await h.db.query<{ score: number }>("SELECT score FROM rankings WHERE board = 'endless:2026-W51' AND player_id = $1", [a.playerId]);
		assert.equal(lastWeek.rows[0].score, 400);
		const fresh = await board(a.token, "board=endless&period=week");
		assert.equal(fresh.body.board, "endless:2026-W52");
		assert.equal(fresh.body.me, null, "새 주에는 아직 기록이 없다 (역대는 그대로)");
		assert.equal((await board(a.token, "board=endless&period=all")).body.me.score, 400);
	});

	test("나쁜 기록으로는 앞 기록을 덮지 않고, 거절된 보고는 판에 남지 않는다", async () => {
		const p = await player("덮지마");
		await endless(p.token, 500, 50);
		await endless(p.token, 120, 999);
		const start = await h.call("POST", "/v1/battle/start", p.token, { mode: "endless" });
		tick(10_000);
		const cheat = await h.call("POST", "/v1/battle/report", p.token, { request_id: requestId(), battle_id: start.body.battle_id, victory: false, survived_sec: 9000, kills: 1, gold_earned: 0, circle_ratio: 0 });
		assert.equal(cheat.body.error, "implausible");
		const mine = (await board(p.token, "board=endless&period=all")).body.me;
		assert.equal(mine.score, 500);
		assert.equal(mine.tiebreak, 50);
	});
});

describe("보스 타임어택", () => {
	test("빠를수록 앞, 같으면 수호석 잔량, 패배는 남지 않음, 규칙 버전 · 주별 판, ms 로 보냄", async () => {
		h.clock.now = new Date("2026-12-28T03:00:00Z");
		const fast = await player("빠른용"), slow = await player("느린용"), tie = await player("같은용"), lost = await player("진용");
		await boss(fast.token, fast.playerId, { elapsed_ms: 77000, circle_ratio: 0.5 });
		await boss(slow.token, slow.playerId, { elapsed_ms: 86000, circle_ratio: 1 });
		await boss(tie.token, tie.playerId, { elapsed_ms: 77000, circle_ratio: 0.9 }, "mage");
		await boss(lost.token, lost.playerId, { circle_ratio: 0, hero_ratio: 0, victory: false, outcome: "stone" });
		for (const period of ["week", "all"]) {
			const res = await board(slow.token, `board=boss&period=${period}`);
			assert.equal(res.status, 200);
			const top = res.body.top.filter((r: { nickname: string }) => ["빠른용", "느린용", "같은용", "진용"].includes(r.nickname));
			assert.deepEqual(top.map((r: { nickname: string }) => r.nickname), ["같은용", "빠른용", "느린용"], period);
			assert.equal(top[0].score, 77000);
			assert.equal(top[0].tiebreak, 0.9);
			assert.equal(top[0].class_id, "mage");
			assert.equal(res.body.me.score, 86000);
		}
		const week = await board(slow.token, "board=boss&period=week");
		assert.equal(week.body.board, `boss:bell_warden:normal:${version()}:2026-W53`);
		assert.equal((await board(slow.token, "board=boss")).body.board, `boss:bell_warden:normal:${version()}`);
		const left = await h.db.query<{ board: string }>("SELECT board FROM rankings WHERE player_id = $1 ORDER BY board", [fast.playerId]);
		assert.deepEqual(left.rows.map((r) => r.board), [`boss:bell_warden:normal:${version()}`, `boss:bell_warden:normal:${version()}:2026-W53`],
			"보스는 별 · 무한 모드 판에 섞이지 않는다");
		// 더 느린 승리는 기록을 바꾸지 않는다
		await boss(fast.token, fast.playerId, { elapsed_ms: 88000, circle_ratio: 1 });
		assert.equal((await board(fast.token, "board=boss")).body.me.score, 77000);
	});

	test("모르는 판 · 기간 · 보스 · 난이도는 400", async () => {
		const { token } = await h.login();
		for (const q of ["board=survival", "board=nope", "board=boss&period=month", "board=boss&raid=unknown", "board=boss&difficulty=hard"]) {
			assert.equal((await board(token, q)).status, 400, q);
		}
		assert.equal((await board(token, "board=stars&period=week")).body.period, "all", "별은 역대만");
	});
});

describe("내 주변 · 숨기기 · 닉네임 가리기", () => {
	test("위 limit 밖이면 내 앞뒤 2명씩, 숨긴 사람은 세지 않고 본인에게는 hidden", async () => {
		h.clock.now = new Date("2027-01-12T03:00:00Z");
		const players = [];
		for (let i = 0; i < 8; i++) {
			const p = await player(`주변${i}`);
			await endless(p.token, 100 + 10 * (8 - i), 0);
			players.push(p);
		}
		const me = players[6];
		const res = await board(me.token, "board=endless&period=week&limit=3");
		assert.equal(res.body.top.length, 3);
		assert.equal(res.body.me.rank, 7);
		assert.deepEqual(res.body.around.map((r: { rank: number }) => r.rank), [5, 6, 7, 8]);
		assert.equal(res.body.around.find((r: { me: boolean }) => r.me).nickname, "주변6");
		const near = await board(players[3].token, "board=endless&period=week&limit=3");
		assert.deepEqual(near.body.around.map((r: { rank: number }) => r.rank), [4, 5, 6], "limit 바로 밑이면 위 줄과 겹치지 않게");

		assert.equal((await h.app.inject({ method: "POST", url: "/v1/admin/ranking/hide", payload: { player_id: players[0].playerId, hidden: true } })).statusCode, 401);
		const hide = await h.app.inject({ method: "POST", url: "/v1/admin/ranking/hide", headers: ADMIN, payload: { player_id: players[0].playerId, hidden: true } });
		assert.equal(hide.statusCode, 200);
		const after = await board(me.token, "board=endless&period=week&limit=3");
		assert.equal(after.body.me.rank, 6, "숨긴 사람 한 명만큼 올라간다");
		assert.equal(after.body.total, 7);
		assert.ok(!after.body.top.some((r: { nickname: string }) => r.nickname === "주변0"));
		const self = await board(players[0].token, "board=endless&period=week");
		assert.equal(self.body.me.hidden, true);
		assert.equal(self.body.me.rank, 0);
		const admin = await h.app.inject({ method: "GET", url: "/v1/admin/ranking?board=endless&period=week", headers: ADMIN });
		const rows = admin.json().rows as { nickname: string; hidden: boolean; player_id: string }[];
		assert.equal(rows.find((r) => r.nickname === "주변0")?.hidden, true, "운영자 화면에는 숨긴 사람도 보인다");
		await h.app.inject({ method: "POST", url: "/v1/admin/ranking/hide", headers: ADMIN, payload: { player_id: players[0].playerId, hidden: false } });
		assert.equal((await board(me.token, "board=endless&period=week&limit=3")).body.me.rank, 7);

		await h.db.query("UPDATE players SET nickname = '병신' WHERE id = $1", [players[1].playerId]);
		const masked = await board(me.token, "board=endless&period=week");
		assert.equal(masked.body.top[1].nickname, "", "금칙어에 걸린 옛 닉네임은 비워서 보낸다 (게임이 기본 이름)");
	});

	test("운영자 화면: 이번 주 기록이 지난주 1위의 2배를 넘으면 이상 표시", async () => {
		h.clock.now = new Date("2027-01-19T03:00:00Z");
		const steady = await player("꾸준"), jump = await player("껑충");
		await endless(steady.token, 300, 10);
		tick(7 * 86400_000);
		await endless(steady.token, 320, 10);
		await endless(jump.token, 700, 10);
		const admin = (await h.app.inject({ method: "GET", url: "/v1/admin/ranking?board=endless&period=week", headers: ADMIN })).json();
		assert.equal(admin.previous_best >= 300, true);
		const flags = Object.fromEntries((admin.rows as { nickname: string; suspicious: boolean }[]).map((r) => [r.nickname, r.suspicious]));
		assert.equal(flags["껑충"], true);
		assert.equal(flags["꾸준"], false);
	});
});

describe("계정 합치기 · 보스 기록 옮겨 담기", () => {
	test("판마다 앞서는 기록과 그 용사, 숨김은 따라간다", async () => {
		h.clock.now = new Date("2027-02-02T03:00:00Z");
		const guest = await player("손님"), main = await player("본계정");
		await endless(guest.token, 400, 5, "mage");
		await endless(main.token, 400, 3);
		await h.db.query("UPDATE players SET rank_hidden = true WHERE id = $1", [guest.playerId]);
		await h.db.tx(async (q) => {
			await lockPlayers(q, [guest.playerId, main.playerId]);
			await mergeInto(q, h.data, guest.playerId, main.playerId, h.clock.now);
		});
		const row = (await h.db.query<{ score: number; tiebreak: number; class_id: string }>(
			"SELECT score, tiebreak, class_id FROM rankings WHERE board = 'endless_best' AND player_id = $1", [main.playerId])).rows[0];
		assert.deepEqual({ ...row, score: Number(row.score), tiebreak: Number(row.tiebreak) }, { score: 400, tiebreak: 5, class_id: "mage" });
		assert.equal((await h.db.query<{ rank_hidden: boolean }>("SELECT rank_hidden FROM players WHERE id = $1", [main.playerId])).rows[0].rank_hidden, true);
	});

	test("015 마이그레이션: 예전 보스 승리 기록을 역대 판에 (그 판의 용사 · 시각과 함께)", async () => {
		const p = await player("옛기록");
		await boss(p.token, p.playerId, { elapsed_ms: 79000 }, "mage");
		const key = `boss:bell_warden:normal:${version()}`;
		await h.db.query("DELETE FROM rankings WHERE player_id = $1", [p.playerId]);
		const sql = readFileSync(join(import.meta.dirname, "..", "migrations", "015_rankings.sql"), "utf-8")
			.split("\n").filter((l) => !l.trim().startsWith("--")).join("\n");
		const insert = sql.slice(sql.indexOf("INSERT INTO rankings")).split(";")[0];
		await h.db.query(insert);
		const row = (await h.db.query<{ board: string; score: number; tiebreak: number; class_id: string }>(
			"SELECT board, score, tiebreak, class_id FROM rankings WHERE player_id = $1", [p.playerId])).rows;
		assert.deepEqual(row.map((r) => [r.board, Number(r.score), Number(r.tiebreak), r.class_id]), [[key, -79000, 0.8, "mage"]]);
	});
});

describe("닉네임 신고 · 가리기 (App Store 지침 1.2)", () => {
	const lines = async (token: string) => (await board(token, "board=endless&period=week&limit=100")).body.top as { nickname: string; me: boolean; ref: string; rank: number }[];
	const report = (token: string, ref: string) => h.call("POST", "/v1/ranking/report", token, { board: "endless", period: "week", ref });

	test("신고한 사람에게는 바로 · 세 사람이 신고하면 모두에게 가린다 · 이름을 바꾸면 풀리지만 신고한 사람에게는 계속", async () => {
		h.clock.now = new Date("2027-03-02T03:00:00Z");
		const bad = await player("나쁜이름");
		await endless(bad.token, 500, 5);
		const seen = [];
		for (const n of ["하나", "둘", "셋", "넷"]) seen.push(await player(n));
		const [a, b, c, d] = seen;
		const row = (await lines(a.token)).find((r) => r.nickname === "나쁜이름")!;
		assert.match(row.ref, /^[0-9a-f]{24}$/);
		assert.ok(!JSON.stringify(row).includes(bad.playerId), "계정 번호는 내보내지 않는다");
		assert.equal((await lines(bad.token)).find((r) => r.me)!.ref, "", "내 줄은 신고할 수 없다");
		assert.equal((await report(a.token, row.ref)).status, 200);
		assert.equal((await report(a.token, row.ref)).status, 200, "두 번 눌러도 한 번");
		assert.ok(!(await lines(a.token)).some((r) => r.nickname === "나쁜이름"), "신고한 사람에게는 바로 가려진다");
		assert.ok((await lines(b.token)).some((r) => r.nickname === "나쁜이름"), "한 사람의 신고로는 남에게 가려지지 않는다");
		await report(b.token, row.ref);
		await report(c.token, row.ref);
		assert.ok(!(await lines(d.token)).some((r) => r.nickname === "나쁜이름"), "세 사람이면 모두에게");
		const list = (await h.app.inject({ method: "GET", url: "/v1/admin/ranking/names", headers: ADMIN })).json();
		assert.deepEqual([list.hide_at, list.rows[0].nickname, list.rows[0].reports], [3, "나쁜이름", 3]);
		await h.call("PUT", "/v1/profile", bad.token, { nickname: "착한이름" });
		assert.ok((await lines(d.token)).some((r) => r.nickname === "착한이름"), "이름을 바꾸면 풀린다");
		assert.ok(!(await lines(a.token)).some((r) => r.nickname === "착한이름"), "신고한 사람에게는 계속 가린다");
	});

	test("운영자: 괜찮음 = 모두에게 다시 보임 · 비움 = 이름이 없어짐, 열쇠가 없으면 401", async () => {
		const target = await player("괜찮은이름");
		await endless(target.token, 450, 5);
		const eyes = await player("구경꾼");
		const ref = (await lines(eyes.token)).find((r) => r.nickname === "괜찮은이름")!.ref;
		for (const n of ["ㄱ", "ㄴ", "ㄷ"]) await report((await player(n)).token, ref);
		assert.ok(!(await lines(eyes.token)).some((r) => r.nickname === "괜찮은이름"));
		const act = (payload: object, headers: Record<string, string> = ADMIN) => h.app.inject({ method: "POST", url: "/v1/admin/ranking/name", headers, payload });
		assert.equal((await act({ player_id: target.playerId, keep: true }, {})).statusCode, 401);
		assert.equal((await act({ player_id: target.playerId, keep: true })).statusCode, 200);
		assert.ok((await lines(eyes.token)).some((r) => r.nickname === "괜찮은이름"));
		assert.equal((await act({ player_id: target.playerId, keep: false })).statusCode, 200);
		assert.equal((await h.db.query<{ nickname: string }>("SELECT nickname FROM players WHERE id = $1", [target.playerId])).rows[0].nickname, "");
	});

	test("모르는 표 · 틀린 모양 · 하루 상한", async () => {
		const p = await player("신고쟁이");
		assert.equal((await report(p.token, "0".repeat(24))).status, 404);
		assert.equal((await report(p.token, "x")).status, 400);
		const others = [];
		for (let n = 0; n < 3; n++) { const o = await player(`이름${"가나다"[n]}`); await endless(o.token, 460 + n, 1); others.push(o); }
		const rules = h.data.balance.ranking as Record<string, number>, before = rules.report_daily;
		rules.report_daily = 2;
		try {
			const refs = (await lines(p.token)).filter((r) => r.nickname.startsWith("이름")).map((r) => r.ref);
			assert.equal(refs.length, 3);
			assert.deepEqual([(await report(p.token, refs[0])).status, (await report(p.token, refs[1])).status, (await report(p.token, refs[2])).body.error], [200, 200, "too_many_tries"]);
		} finally { rules.report_daily = before; }
	});
});
