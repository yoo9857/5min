// 주간 랭킹 보상 (docs/RANKING.md 6장 · src/ranking_rewards.ts): 구간 경계 · 월요일 0시 뒤 첫 요청 · 두 번 해도 한 번 · 숨긴 계정 · 기준 미달 · 동점 ·
// 보스 판 · 우편 내용과 받기 · 랭킹 창의 last_week · 밀린 정산 · 계정 합치기
import assert from "node:assert/strict";
import { after, before, describe, test } from "node:test";
import { lockPlayers, mergeInto } from "../src/merge.ts";
import { bossBoard, endlessBoard, weekKey } from "../src/ranking.ts";
import { minScore, rewardTier, settleBoard, settlePending, tierCuts, tiers } from "../src/ranking_rewards.ts";
import { harness, requestId, type Harness } from "./helpers.ts";

let h: Harness;
before(async () => { h = await harness(); });
after(async () => { await h.close(); });

const ADMIN = { "x-admin-key": "test-admin-key" };
const WEEK = 7 * 86400_000;
/** i 번째 주의 월요일 0시 (한국 시각). 0 = 2027-W01. 테스트마다 다른 주를, 테스트 순서대로 커지게 쓴다
 *  (로그인 요청도 지난 두 주를 정산해 빈 판을 닫으므로, 뒤 테스트가 앞 주에 기록을 넣으면 이미 닫혀 있다) */
const monday = (i: number) => new Date(Date.parse("2027-01-03T15:00:00Z") + i * WEEK);
const midweek = (i: number) => new Date(monday(i).getTime() + 2 * 86400_000 + 3600_000);
const version = () => Number((h.data.balance.boss as Record<string, number>).rules_version);

async function players(n: number) {
	const out: { token: string; playerId: string }[] = [];
	for (let i = 0; i < n; i += 1) out.push(await h.login());
	return out;
}

/** 판에 기록 하나 (전투 보고 없이 바로 — 정산만 본다) */
async function record(board: string, playerId: string, score: number, tiebreak = 0, at = h.clock.now) {
	await h.db.query("INSERT INTO rankings (board, player_id, score, tiebreak, class_id, updated_at) VALUES ($1, $2, $3, $4, '', $5)", [board, playerId, score, tiebreak, at]);
}

async function rewardsOf(board: string): Promise<Map<string, { rank: number; tier: string; mail: number | null }>> {
	const rows = (await h.db.query<{ player_id: string; rank: number; tier: string; mail_id: number | null }>(
		"SELECT player_id, rank, tier, mail_id FROM ranking_rewards WHERE board = $1", [board])).rows;
	return new Map(rows.map((r) => [r.player_id, { rank: Number(r.rank), tier: r.tier, mail: r.mail_id === null ? null : Number(r.mail_id) }]));
}

async function rankingMails(playerId: string) {
	return (await h.db.query<{ id: number; title: Record<string, unknown>; body: Record<string, unknown>; gems: number; coins: number; tickets: string }>(
		"SELECT id, title, body, gems, coins, tickets FROM mails WHERE player_id = $1 AND kind = 'ranking' ORDER BY id", [playerId])).rows;
}

async function settlement(board: string) {
	return (await h.db.query<{ total: number; rewarded: number }>("SELECT total, rewarded FROM ranking_settlements WHERE board = $1", [board])).rows[0];
}

describe("구간 (balance.json ranking.rewards)", () => {
	test("경계: 1위 · 2~3위 · 상위 1 · 10 · 30% (대상 인원 × % 올림) · 참가, 한 사람은 처음 맞는 구간 하나", () => {
		const list = tiers(h.data);
		const id = (rank: number, total: number) => rewardTier(list, rank, total)?.id ?? "";
		assert.deepEqual([1, 2, 3, 4, 10, 11, 100, 101, 300, 301, 1000].map((r) => id(r, 1000)),
			["first", "top3", "top3", "top1", "top1", "top10", "top10", "top30", "top30", "join", "join"], "1000명: 1% = 10위 · 10% = 100위 · 30% = 300위");
		assert.deepEqual([1, 2, 3, 4, 5, 12].map((r) => id(r, 12)), ["first", "top3", "top3", "top30", "join", "join"], "12명: 30% = 3.6 → 4위까지");
		assert.deepEqual(tierCuts(list, 5), [1, 3, 1, 1, 2, 5], "5명: 상위 30% = 2위까지 (1.5 올림)");
		assert.equal(id(1001, 1000), "", "대상 인원 밖은 없음");
		assert.equal(minScore(h.data, "endless"), 120, "무한 모드 고리 3 = 120초부터");
		assert.equal(minScore(h.data, "boss"), null);
	});

	test("설정: id 는 겹치지 않고 · 뽑기권 묶음은 있는 것 · 마지막은 참가(100%) · 판은 무한 모드와 보스", () => {
		const list = tiers(h.data);
		const pools = Object.keys((h.data.balance.gacha as Record<string, Record<string, unknown>>).pools);
		assert.equal(new Set(list.map((t) => t.id)).size, list.length);
		for (const t of list) {
			for (const part of String(t.tickets ?? "").split(",").filter((s) => s !== "")) assert.ok(pools.includes(part.split(":")[0]), `${t.id}: ${part}`);
			assert.ok((t.rank !== undefined) !== (t.percent !== undefined), `${t.id}: rank · percent 중 하나`);
		}
		assert.equal(list.at(-1)?.percent, 100);
		assert.deepEqual((h.data.balance.ranking as Record<string, Record<string, unknown>>).rewards.boards, ["endless", "boss"]);
	});
});

describe("정산 (무한 모드)", () => {
	test("월요일 0시 뒤 첫 요청에 한 번: 순위 = 판 순서(동점은 먼저 세운 쪽) · 숨긴 계정 · 고리 3 미만 제외 · 우편 · last_week", async () => {
		h.clock.now = midweek(0);
		const week = weekKey(h.data, h.clock.now);
		const board = endlessBoard(week);
		const p = await players(14);
		const t0 = h.clock.now.getTime();
		// p1 · p0 동점 (같은 초 · 같은 처치) → 먼저 세운 p1 이 1위
		await record(board, p[0].playerId, 600, 40, new Date(t0 + 5000));
		await record(board, p[1].playerId, 600, 40, new Date(t0 + 1000));
		for (let i = 2; i <= 10; i += 1) await record(board, p[i].playerId, 600 - i * 40, 0);
		await record(board, p[11].playerId, 120, 0);
		await record(board, p[12].playerId, 119, 999);
		await record(board, p[13].playerId, 9999, 999);
		await h.db.query("UPDATE players SET rank_hidden = true WHERE id = $1", [p[13].playerId]);

		// 일요일 23:59:59 = 아직 그 주
		h.clock.now = new Date(monday(1).getTime() - 1000);
		assert.equal((await h.call("GET", "/v1/state", p[0].token)).status, 200);
		assert.equal(await settlement(board), undefined, "주가 끝나기 전에는 정산하지 않는다");

		// 월요일 0시 정각 뒤 첫 요청 (누구든)
		h.clock.now = monday(1);
		assert.equal((await h.call("GET", "/v1/state", p[5].token)).status, 200);
		assert.deepEqual({ ...(await settlement(board)) }, { total: 12, rewarded: 12 }, "대상 12명 (숨긴 1 · 119초 1 제외), 모두 참가 이상");

		const got = await rewardsOf(board);
		const pick = (i: number) => got.get(p[i].playerId);
		assert.deepEqual(pick(1), { rank: 1, tier: "first", mail: pick(1)?.mail }, "동점이면 먼저 세운 쪽이 1위");
		assert.equal(pick(0)?.tier, "top3");
		assert.equal(pick(0)?.rank, 2);
		assert.equal(pick(2)?.tier, "top3");
		assert.equal(pick(3)?.tier, "top30", "12명 중 4위 = 상위 30% (3.6 → 4)");
		assert.equal(pick(4)?.tier, "join");
		assert.deepEqual([pick(11)?.rank, pick(11)?.tier], [12, "join"], "딱 120초(고리 3)는 들어간다");
		assert.equal(pick(12), undefined, "119초는 기준 미달");
		assert.equal(pick(13), undefined, "숨긴 계정은 빠진다 (순위도 앞당겨진다)");

		const first = await rankingMails(p[1].playerId);
		assert.equal(first.length, 1);
		assert.deepEqual(first[0].title, { key: "mail.ranking.title.endless" });
		assert.deepEqual(first[0].body, { key: "mail.ranking.first", args: [1] });
		assert.deepEqual([Number(first[0].gems), Number(first[0].coins), first[0].tickets], [1000, 0, "character:3"]);
		assert.deepEqual((await rankingMails(p[0].playerId))[0].body, { key: "mail.ranking.top", args: [2] });
		const pct = await rankingMails(p[3].playerId);
		assert.deepEqual([pct[0].body, Number(pct[0].gems), pct[0].tickets], [{ key: "mail.ranking.percent", args: [4, 30] }, 150, ""]);
		const join = await rankingMails(p[4].playerId);
		assert.deepEqual([join[0].body, Number(join[0].gems)], [{ key: "mail.ranking.join", args: [5] }, 50]);
		assert.deepEqual(await rankingMails(p[12].playerId), []);
		assert.deepEqual(await rankingMails(p[13].playerId), []);

		// 우편함에서 받기: 보석 · 용사 소환권
		const before = (await h.call("GET", "/v1/state", p[1].token)).body.state;
		const listed = ((await h.call("GET", "/v1/mail", p[1].token)).body.mails as Record<string, any>[]).find((m) => m.kind === "ranking");
		assert.ok(listed);
		const claim = await h.call("POST", "/v1/mail/claim", p[1].token, { request_id: requestId(), mail_id: listed.id });
		assert.equal(claim.status, 200, JSON.stringify(claim.body));
		assert.equal(claim.body.state.wallet.gems, before.wallet.gems + 1000);
		assert.equal(claim.body.state.gacha.tickets.character, (before.gacha.tickets.character ?? 0) + 3);

		// 랭킹 창: 이번 주 판에 지난주 자리
		const week2 = await h.call("GET", "/v1/ranking?board=endless&period=week", p[3].token);
		assert.equal(week2.status, 200);
		assert.deepEqual(week2.body.last_week, { rank: 4, total: 12, tier: "top30", mailed: true });
		assert.equal((await h.call("GET", "/v1/ranking?board=endless&period=all", p[3].token)).body.last_week, null, "역대 판에는 없음");
		assert.equal((await h.call("GET", "/v1/ranking?board=endless&period=week", p[12].token)).body.last_week, null, "대상이 아니었으면 null");
		assert.equal((await h.call("GET", "/v1/ranking?board=boss&period=week", p[3].token)).body.last_week, null, "다른 판은 따로");

		// 다시 해도 한 번: 직접 · 운영자 API · 다음 요청
		assert.deepEqual(await settlePending(h.db, h.data, h.clock.now), []);
		assert.equal(await settleBoard(h.db, h.data, board, h.clock.now), null);
		assert.equal((await h.app.inject({ method: "POST", url: "/v1/admin/ranking/settle" })).statusCode, 401);
		const admin = await h.app.inject({ method: "POST", url: "/v1/admin/ranking/settle", headers: ADMIN });
		assert.equal(admin.statusCode, 200);
		assert.deepEqual(admin.json().settled, []);
		assert.ok(admin.json().recent.some((r: { board: string; total: number; rewarded: number }) => r.board === board && r.total === 12 && r.rewarded === 12), "운영자 답에 지난 정산 기록");
		h.clock.now = new Date(monday(1).getTime() + 3600_000);
		await h.call("GET", "/v1/state", p[2].token);
		for (const who of p) assert.ok((await rankingMails(who.playerId)).length <= 1);
		assert.equal((await h.db.query<{ n: number }>("SELECT count(*)::int AS n FROM ranking_rewards WHERE board = $1", [board])).rows[0].n, 12);

		// 정산 뒤 늦게 끝난 지난주 판: 판에는 쓰여도 보상은 그대로
		await h.db.query("UPDATE rankings SET score = 5000 WHERE board = $1 AND player_id = $2", [board, p[12].playerId]);
		assert.deepEqual(await settlePending(h.db, h.data, h.clock.now), []);
		assert.deepEqual(await rankingMails(p[12].playerId), []);
	});

	test("동시에 두 번 (요청 + 운영자): 판 × 주 × 플레이어 한 번", async () => {
		h.clock.now = midweek(4);
		const board = endlessBoard(weekKey(h.data, h.clock.now));
		const p = await players(3);
		for (const [i, s] of [[0, 300], [1, 200], [2, 180]] as const) await record(board, p[i].playerId, s, 0);
		h.clock.now = new Date(monday(5).getTime() + 1000);
		const [a, b] = await Promise.all([
			settlePending(h.db, h.data, h.clock.now),
			h.app.inject({ method: "POST", url: "/v1/admin/ranking/settle", headers: ADMIN }).then((r) => r.json().settled as unknown[]),
		]);
		assert.equal(a.filter((s) => s.board === board).length + b.filter((s) => (s as { board: string }).board === board).length, 1, "한 쪽만 정산");
		for (const who of p) assert.equal((await rankingMails(who.playerId)).length, 1);
		assert.deepEqual({ ...(await settlement(board)) }, { total: 3, rewarded: 3 });
		// 5명 미만: 1위 · 2~3위만으로 끝
		const got = await rewardsOf(board);
		assert.deepEqual(p.map((x) => got.get(x.playerId)?.tier), ["first", "top3", "top3"]);
	});
});

describe("정산 (보스 · 밀린 주 · 계정 합치기)", () => {
	test("보스 주간 판: 빠를수록 앞 (점수 = -ms, 기준 없음) · 역대 판은 정산하지 않음 · 기록 없는 무한 모드 판도 닫는다", async () => {
		h.clock.now = midweek(6);
		const week = weekKey(h.data, h.clock.now);
		const board = bossBoard("bell_warden", "normal", version(), week);
		const allTime = bossBoard("bell_warden", "normal", version());
		const p = await players(2);
		await record(board, p[0].playerId, -90000, 0.9);
		await record(board, p[1].playerId, -80000, 0.2);
		await record(allTime, p[0].playerId, -90000, 0.9);
		h.clock.now = new Date(monday(7).getTime() + 60_000);
		const done = await settlePending(h.db, h.data, h.clock.now);
		assert.ok(done.some((s) => s.board === board && s.total === 2 && s.rewarded === 2), JSON.stringify(done));
		assert.ok(done.some((s) => s.board === endlessBoard(week) && s.total === 0), "기록 없는 판도 닫는다 (늦은 기록이 다시 열지 않게)");
		assert.equal(await settlement(allTime), undefined);
		const got = await rewardsOf(board);
		assert.equal(got.get(p[1].playerId)?.tier, "first", "80초가 90초보다 앞");
		assert.deepEqual((await rankingMails(p[1].playerId))[0].title, { key: "mail.ranking.title.boss" });
		const last = await h.call("GET", "/v1/ranking?board=boss&period=week", p[0].token);
		assert.deepEqual(last.body.last_week, { rank: 2, total: 2, tier: "top3", mailed: true });
	});

	test("서버가 멈춰 있었으면 catch_up_weeks(2) 주 전 판까지만 밀린 정산", async () => {
		h.clock.now = midweek(8);
		const p = await players(1);
		const old = endlessBoard(weekKey(h.data, midweek(8)));
		const recent = endlessBoard(weekKey(h.data, midweek(9)));
		await record(old, p[0].playerId, 500);
		await record(recent, p[0].playerId, 500);
		h.clock.now = midweek(11);
		const done = (await settlePending(h.db, h.data, h.clock.now)).map((s) => s.board);
		assert.ok(done.includes(recent), JSON.stringify(done));
		assert.equal(await settlement(old), undefined, "3주 전 판은 그대로");
		assert.equal((await rankingMails(p[0].playerId)).length, 1);
	});

	test("계정 합치기: 두 계정이 같은 판 보상을 받았으면 게스트 우편은 옮기지 않는다, 다른 판은 옮긴다", async () => {
		h.clock.now = midweek(12);
		const week = weekKey(h.data, h.clock.now);
		const [guest, main] = await players(2);
		await record(endlessBoard(week), guest.playerId, 900);
		await record(endlessBoard(week), main.playerId, 300);
		await record(bossBoard("bell_warden", "normal", version(), week), guest.playerId, -70000, 0.5);
		h.clock.now = new Date(monday(13).getTime() + 1000);
		await settlePending(h.db, h.data, h.clock.now);
		assert.equal((await rankingMails(guest.playerId)).length, 2);
		await h.db.tx(async (q) => {
			await lockPlayers(q, [guest.playerId, main.playerId]);
			await mergeInto(q, h.data, guest.playerId, main.playerId, h.clock.now);
		});
		const mails = await rankingMails(main.playerId);
		assert.deepEqual(mails.map((m) => (m.title as { key: string }).key).sort(), ["mail.ranking.title.boss", "mail.ranking.title.endless"],
			"무한 모드는 본 계정 것 하나 · 보스는 게스트 것이 옮겨 옴");
		assert.equal(Number(mails.find((m) => (m.title as { key: string }).key === "mail.ranking.title.endless")?.gems), 700, "본 계정 자기 몫 (2위)");
		const rows = await h.db.query<{ board: string }>("SELECT board FROM ranking_rewards WHERE player_id = $1 ORDER BY board", [main.playerId]);
		assert.equal(rows.rows.length, 2);
	});
});
