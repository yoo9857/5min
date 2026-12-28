// 계정 잇기 테스트 (docs/SERVER.md "계정"): 연결 · 옮기기 · 합치기 · 인계 코드 · 로그인 토큰 확인. 돈이 걸린 합치기는 표마다 결과를 본다.
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { after, before, describe, test } from "node:test";
import { cleanup } from "../src/app.ts";
import { formatCode, normalizeCode } from "../src/account.ts";
import { fund, harness, OTHER_KEY, requestId, signJwt, type Harness } from "./helpers.ts";

let h: Harness;

before(async () => {
	h = await harness();
});

after(async () => {
	await h.close();
});

interface Session {
	token: string;
	playerId: string;
	device: string;
}

let deviceSeq = 0;

/** 새 기기 하나로 게스트 로그인 */
async function phone(device = `phone-${process.pid}-${++deviceSeq}-${Math.random().toString(36).slice(2, 10)}`): Promise<Session> {
	const s = await h.login(device);
	return { token: s.token, playerId: s.playerId, device };
}

async function nonce(s: Session): Promise<string> {
	const r = await h.call("POST", "/v1/account/nonce", s.token);
	assert.equal(r.status, 200);
	return r.body.nonce;
}

async function linkTest(s: Session, subject: string, n?: string) {
	return h.call("POST", "/v1/account/link", s.token, { provider: "test", token: `test.${subject}.${n ?? (await nonce(s))}`, device_id: s.device });
}

async function account(s: Session) {
	const r = await h.call("GET", "/v1/account", s.token);
	assert.equal(r.status, 200);
	return r.body.account;
}

/** 진행이 있는 게스트로 만든다 (뽑기 한 번 = 보유가 생긴다) */
async function play(s: Session): Promise<void> {
	const r = await h.call("POST", "/v1/gacha/pull", s.token, { request_id: requestId(), pool: "character", count: 1 });
	assert.equal(r.status, 200);
}

async function stars(playerId: string, stage: string, n: number): Promise<void> {
	await h.db.query("INSERT INTO story_stars (player_id, stage_id, stars) VALUES ($1, $2, $3) ON CONFLICT (player_id, stage_id) DO UPDATE SET stars = $3", [playerId, stage, n]);
}

async function exists(playerId: string): Promise<boolean> {
	return (await h.db.query("SELECT 1 FROM players WHERE id = $1", [playerId])).rows.length > 0;
}

function day(n: number): void {
	h.clock.now = new Date(h.clock.now.getTime() + n * 86400_000);
}

describe("계정 정보 · 연결", () => {
	test("새 기기는 게스트, test 로그인을 붙이면 본 계정 · 같은 로그인 다시는 linked · 다른 test 계정은 provider_taken", async () => {
		const s = await phone();
		const before = await account(s);
		assert.equal(before.guest, true);
		assert.deepEqual(before.providers, []);
		assert.ok(before.available.includes("test"));
		const sub = `sub-${deviceSeq}`;
		const linked = await linkTest(s, sub);
		assert.equal(linked.status, 200);
		assert.equal(linked.body.result, "linked");
		assert.equal(linked.body.account.guest, false);
		assert.deepEqual(linked.body.account.providers, ["test"]);
		assert.equal((await linkTest(s, sub)).body.result, "linked");
		const other = await linkTest(s, `${sub}-other`);
		assert.equal(other.status, 409);
		assert.equal(other.body.error, "provider_taken");
	});

	test("nonce: 서버가 준 값이어야 하고 한 번만 · 남의 nonce · 만료된 nonce 는 bad_login", async () => {
		const s = await phone();
		const n = await nonce(s);
		assert.equal((await linkTest(s, `n-${deviceSeq}`, "made-up-nonce-123")).body.error, "bad_login");
		assert.equal((await linkTest(s, `n-${deviceSeq}`, n)).status, 200);
		assert.equal((await linkTest(s, `n2-${deviceSeq}`, n)).body.error, "bad_login");
		const other = await phone();
		const theirs = await nonce(other);
		assert.equal((await linkTest(s, `n3-${deviceSeq}`, theirs)).body.error, "bad_login");
		const old = await nonce(s);
		h.clock.now = new Date(h.clock.now.getTime() + 11 * 60_000);
		assert.equal((await linkTest(s, `n4-${deviceSeq}`, old)).body.error, "bad_login");
	});

	test("남의 기기 id 로는 옮길 수 없다 (bad_request)", async () => {
		const main = await phone();
		await linkTest(main, `dev-${deviceSeq}`);
		const fresh = await phone();
		const other = await phone();
		const r = await h.call("POST", "/v1/account/link", fresh.token, { provider: "test", token: `test.dev-${deviceSeq - 2}.${await nonce(fresh)}`, device_id: other.device });
		assert.equal(r.status, 400);
	});
});

describe("새 폰에서 불러오기", () => {
	test("빈 게스트는 묻지 않고 그 계정으로 (switched): 새 토큰 · 게스트는 지워지고 · 이 기기는 다음에도 본 계정", async () => {
		const main = await phone();
		const sub = `move-${deviceSeq}`;
		await linkTest(main, sub);
		await fund(h, main.playerId, 100, 50);
		const fresh = await phone();
		const r = await linkTest(fresh, sub);
		assert.equal(r.status, 200);
		assert.equal(r.body.result, "switched");
		assert.equal(r.body.player_id, main.playerId);
		assert.equal(r.body.state.wallet.gems, 50);
		assert.equal(await exists(fresh.playerId), false);
		assert.equal((await h.call("GET", "/v1/state", fresh.token)).status, 401);
		assert.equal((await h.call("GET", "/v1/state", r.body.token)).status, 200);
		const again = await h.login(fresh.device);
		assert.equal(again.playerId, main.playerId);
		assert.equal((await h.call("GET", "/v1/state", main.token)).status, 200, "원래 폰도 그대로 (Apple · Google 로그인은 기기 여러 대)");
	});
});

describe("합치기", () => {
	test("진행이 있는 게스트 → conflict (두 요약) → merge: 표마다 규칙대로, 게스트는 지워진다", async () => {
		const stages = Object.keys(h.data.stages).slice(0, 3);
		const main = await phone();
		const sub = `merge-${deviceSeq}`;
		await linkTest(main, sub);
		await fund(h, main.playerId, 1000, 10);
		await stars(main.playerId, stages[0], 3);
		await stars(main.playerId, stages[1], 1);
		const att = await h.call("POST", "/v1/attendance/claim", main.token, { request_id: requestId() });
		assert.equal(att.status, 200);
		await h.db.query("INSERT INTO inventory (player_id, pool, item, count, level, spent_dupes) VALUES ($1, 'character', 'mage', 5, 3, 2)", [main.playerId]);
		await h.db.query("INSERT INTO gacha_state (player_id, pool, pity, free_day, tickets) VALUES ($1, 'weapon', 7, '', 1)", [main.playerId]);

		const guest = await phone();
		await play(guest);
		await fund(h, guest.playerId, 500, 20);
		await stars(guest.playerId, stages[0], 1);
		await stars(guest.playerId, stages[1], 3);
		await stars(guest.playerId, stages[2], 2);
		await h.db.query(
			`INSERT INTO inventory (player_id, pool, item, count, level, spent_dupes) VALUES ($1, 'character', 'mage', 4, 4, 3)
			 ON CONFLICT (player_id, pool, item) DO UPDATE SET count = 4, level = 4, spent_dupes = 3`,
			[guest.playerId],
		);
		await h.db.query("INSERT INTO gacha_state (player_id, pool, pity, free_day, tickets) VALUES ($1, 'weapon', 3, '2026-12-14', 2)", [guest.playerId]);
		const guestState = (await h.call("GET", "/v1/state", guest.token)).body.state;
		const mainState = (await h.call("GET", "/v1/state", main.token)).body.state;

		const r = await linkTest(guest, sub);
		assert.equal(r.status, 200);
		assert.equal(r.body.result, "conflict");
		assert.equal(r.body.guest, true);
		assert.equal(r.body.can_merge, true);
		assert.equal(r.body.must_merge, false);
		assert.equal(r.body.mine.gems, guestState.wallet.gems);
		assert.equal(r.body.other.stars, 4);
		assert.equal(r.body.mine.stars, 6);

		const done = await h.call("POST", "/v1/account/resolve", guest.token, { ticket: r.body.ticket, choice: "merge" });
		assert.equal(done.status, 200, JSON.stringify(done.body));
		assert.equal(done.body.result, "merged");
		assert.equal(done.body.player_id, main.playerId);
		const st = done.body.state;
		assert.equal(st.wallet.coins, mainState.wallet.coins + guestState.wallet.coins, "지갑은 더함");
		assert.equal(st.wallet.gems, mainState.wallet.gems + guestState.wallet.gems);
		assert.deepEqual(st.story.stars, { [stages[0]]: 3, [stages[1]]: 3, [stages[2]]: 2 }, "별은 스테이지마다 높은 쪽");
		assert.equal(st.gacha.owned.character.mage, 9, "보유 수는 더함");
		assert.equal(st.enhance.levels.character.mage, 4, "강화 단계는 높은 쪽");
		assert.equal(st.enhance.spent.character.mage, 3, "높은 쪽이 쓴 중복만 남는다 (낮은 쪽 것은 돌려받음)");
		assert.equal(st.gacha.pity.weapon, 7, "천장은 높은 쪽");
		assert.equal(st.gacha.tickets.weapon, 3, "뽑기권은 더함");
		assert.equal(st.gacha.free.weapon, undefined, "오늘 무료는 본 계정 것 (본 계정은 아직 안 씀)");
		assert.deepEqual(st.attendance, mainState.attendance, "출석은 본 계정 것");
		assert.equal(st.stats.plays, mainState.stats.plays + guestState.stats.plays);
		assert.equal(await exists(guest.playerId), false, "게스트는 지워진다");
		assert.equal((await h.login(guest.device)).playerId, main.playerId, "게스트의 기기는 본 계정으로");
		const marker = await h.db.query("SELECT 1 FROM ledger WHERE player_id = $1 AND reason = 'merge' AND ref = $2", [main.playerId, guest.playerId]);
		assert.equal(marker.rows.length, 1, "장부에 합친 자리 표시");
		const log = await h.db.query<{ summary: { gems: number } }>("SELECT summary FROM account_merges WHERE into_id = $1 AND from_id = $2", [main.playerId, guest.playerId]);
		assert.equal(log.rows[0].summary.gems, guestState.wallet.gems, "합치기 기록에 게스트 요약");
		const ranks = await h.db.query<{ score: number }>("SELECT score FROM rankings WHERE board = 'stars' AND player_id = $1", [main.playerId]);
		assert.equal(Number(ranks.rows[0].score), 8, "별 랭킹은 합친 별로 다시");
		assert.equal((await account({ ...main, token: done.body.token })).merge_ready_at !== null, true, "다음 합치기는 30일 뒤");
	});

	test("본 계정마다 30일에 한 번: 두 번째는 can_merge false · merge 는 merge_locked (대기표는 남아 switch 는 된다) · 30일 뒤엔 다시", async () => {
		const main = await phone();
		const sub = `cool-${deviceSeq}`;
		await linkTest(main, sub);
		await fund(h, main.playerId, 1, 0);
		const first = await phone();
		await play(first);
		const r1 = await linkTest(first, sub);
		assert.equal((await h.call("POST", "/v1/account/resolve", first.token, { ticket: r1.body.ticket, choice: "merge" })).body.result, "merged");

		const second = await phone();
		await play(second);
		const r2 = await linkTest(second, sub);
		assert.equal(r2.body.can_merge, false);
		assert.ok(r2.body.merge_ready_at);
		const locked = await h.call("POST", "/v1/account/resolve", second.token, { ticket: r2.body.ticket, choice: "merge" });
		assert.equal(locked.status, 409);
		assert.equal(locked.body.error, "merge_locked");
		assert.equal(await exists(second.playerId), true, "거절되면 아무것도 안 바뀐다");
		const sw = await h.call("POST", "/v1/account/resolve", second.token, { ticket: r2.body.ticket, choice: "switch" });
		assert.equal(sw.body.result, "switched", "같은 대기표로 다른 것을 고를 수 있다");
		assert.equal(await exists(second.playerId), false);

		day(31);
		const third = await phone();
		await play(third);
		const r3 = await linkTest(third, sub);
		assert.equal(r3.body.can_merge, true);
	});

	test("현금 결제한 게스트는 버릴 수 없다: must_merge · switch 거절 · 30일 제한을 넘어 합쳐지고 구매 기록도 본 계정으로", async () => {
		const main = await phone();
		const sub = `paid-${deviceSeq}`;
		await linkTest(main, sub);
		const first = await phone();
		await play(first);
		const r1 = await linkTest(first, sub);
		await h.call("POST", "/v1/account/resolve", first.token, { ticket: r1.body.ticket, choice: "merge" });

		const payer = await phone();
		const bought = await h.call("POST", "/v1/shop/buy", payer.token, { request_id: requestId(), item_id: "vip", store: "test" });
		assert.equal(bought.status, 200, JSON.stringify(bought.body));
		const r = await linkTest(payer, sub);
		assert.equal(r.body.result, "conflict");
		assert.equal(r.body.must_merge, true);
		assert.equal(r.body.can_merge, true, "30일 제한보다 결제가 먼저");
		const sw = await h.call("POST", "/v1/account/resolve", payer.token, { ticket: r.body.ticket, choice: "switch" });
		assert.equal(sw.body.error, "must_merge");
		const m = await h.call("POST", "/v1/account/resolve", payer.token, { ticket: r.body.ticket, choice: "merge" });
		assert.equal(m.body.result, "merged");
		assert.equal(m.body.state.shop.bought.vip, 1);
		assert.ok(m.body.state.shop.perks.length > 0);
	});

	test("switch = 게스트 진행을 버리고 그 계정으로 (게스트 삭제)", async () => {
		const main = await phone();
		const sub = `drop-${deviceSeq}`;
		await linkTest(main, sub);
		await fund(h, main.playerId, 1, 0);
		const guest = await phone();
		await play(guest);
		await fund(h, guest.playerId, 0, 999);
		const r = await linkTest(guest, sub);
		const sw = await h.call("POST", "/v1/account/resolve", guest.token, { ticket: r.body.ticket, choice: "switch" });
		assert.equal(sw.body.result, "switched");
		assert.equal(sw.body.state.wallet.gems < 999, true);
		assert.equal(await exists(guest.playerId), false);
	});

	test("같은 종류의 로그인을 가진 본 계정끼리는 합치지 않는다: 옮기기만, 원래 계정은 남아 그 로그인으로 다시 갈 수 있다", async () => {
		const a = await phone();
		await linkTest(a, `a-${deviceSeq}`);
		const subA = `a-${deviceSeq}`;
		const b = await phone();
		const subB = `b-${deviceSeq}`;
		await linkTest(b, subB);
		await play(a);
		const r = await linkTest(a, subB);
		assert.equal(r.body.result, "conflict");
		assert.equal(r.body.guest, false);
		assert.equal(r.body.can_merge, false);
		const merge = await h.call("POST", "/v1/account/resolve", a.token, { ticket: r.body.ticket, choice: "merge" });
		assert.equal(merge.body.error, "not_guest");
		const sw = await h.call("POST", "/v1/account/resolve", a.token, { ticket: r.body.ticket, choice: "switch" });
		assert.equal(sw.body.player_id, b.playerId);
		assert.equal(await exists(a.playerId), true);
		assert.equal((await h.call("GET", "/v1/state", a.token)).status, 401, "이 기기의 옛 토큰은 끝");
		const back = await linkTest({ ...a, token: sw.body.token, playerId: b.playerId }, subA);
		assert.equal(back.body.result, "conflict", "B 에서 A 의 로그인 → 다시 고르기");
	});

	test("대기표: 다른 사람 것 · 만료 · 그사이 로그인이 풀리면 ticket_expired", async () => {
		const main = await phone();
		const sub = `ticket-${deviceSeq}`;
		await linkTest(main, sub);
		await fund(h, main.playerId, 1, 0);
		const guest = await phone();
		await play(guest);
		const r = await linkTest(guest, sub);
		const stranger = await phone();
		assert.equal((await h.call("POST", "/v1/account/resolve", stranger.token, { ticket: r.body.ticket, choice: "switch" })).body.error, "ticket_expired");
		h.clock.now = new Date(h.clock.now.getTime() + 16 * 60_000);
		assert.equal((await h.call("POST", "/v1/account/resolve", guest.token, { ticket: r.body.ticket, choice: "switch" })).body.error, "ticket_expired");
		const r2 = await linkTest(guest, sub);
		assert.equal((await h.call("POST", "/v1/account/unlink", main.token, { provider: "test", force: true })).status, 200);
		assert.equal((await h.call("POST", "/v1/account/resolve", guest.token, { ticket: r2.body.ticket, choice: "switch" })).body.error, "ticket_expired");
		assert.equal(await exists(guest.playerId), true);
	});

	test("우편 · 초대도 합친다: 안 받은 우편(환영 선물 제외) · 게스트가 초대한 친구", async () => {
		const main = await phone();
		const sub = `mail-${deviceSeq}`;
		await linkTest(main, sub);
		await fund(h, main.playerId, 1, 0);
		const guest = await phone();
		await play(guest);
		const sent = await h.app.inject({ method: "POST", url: "/v1/admin/mail", headers: { "x-admin-key": "test-admin-key" }, payload: { to: guest.playerId, title: { ko: "보상" }, body: { ko: "본문" }, gems: 7 } });
		assert.equal(sent.statusCode, 200);
		const code = (await h.call("GET", "/v1/invite", guest.token)).body.code;
		const friend = await phone();
		await stars(friend.playerId, "forest_1", 1);
		assert.equal((await h.call("POST", "/v1/invite/redeem", friend.token, { request_id: requestId(), code })).body.paid, true);
		const r = await linkTest(guest, sub);
		const m = await h.call("POST", "/v1/account/resolve", guest.token, { ticket: r.body.ticket, choice: "merge" });
		assert.equal(m.body.result, "merged");
		const mails = (await h.call("GET", "/v1/mail", m.body.token)).body.mails as { kind: string; gems: number }[];
		assert.equal(mails.filter((x) => x.kind === "welcome").length, 1, "환영 선물은 본 계정 것 하나");
		assert.ok(mails.some((x) => x.kind === "admin" && x.gems === 7), "게스트의 안 받은 우편은 옮겨진다");
		assert.equal((await h.call("GET", "/v1/invite", m.body.token)).body.friends >= 1, true, "게스트가 초대한 친구도 본 계정으로");
	});

	test("초대 코드를 등록한 게스트가 이미 스테이지를 깬 본 계정에 합치면 그때 두 사람의 초대 보상이 온다", async () => {
		const main = await phone();
		const sub = `invited-${deviceSeq}`;
		await linkTest(main, sub);
		await stars(main.playerId, "forest_1", 2);
		const inviter = await phone();
		const code = (await h.call("GET", "/v1/invite", inviter.token)).body.code;
		const guest = await phone();
		await play(guest);
		assert.equal((await h.call("POST", "/v1/invite/redeem", guest.token, { request_id: requestId(), code })).body.paid, false);
		const r = await linkTest(guest, sub);
		const m = await h.call("POST", "/v1/account/resolve", guest.token, { ticket: r.body.ticket, choice: "merge" });
		assert.equal(m.body.result, "merged");
		assert.equal((await h.call("GET", "/v1/invite", inviter.token)).body.friends, 1);
		const mails = (await h.call("GET", "/v1/mail", m.body.token)).body.mails as { kind: string }[];
		assert.equal(mails.filter((x) => x.kind === "invite").length, 1);
	});
});

describe("인계 코드", () => {
	test("만들면 본 계정 · 네 글자씩 · 다시 만들면 예전 코드는 not_found · 띄어쓰기 · 소문자 · 붙임표는 상관없다", async () => {
		const main = await phone();
		const made = await h.call("POST", "/v1/account/transfer_code", main.token);
		assert.equal(made.status, 200);
		assert.match(made.body.code, /^[A-Z2-9]{4}-[A-Z2-9]{4}-[A-Z2-9]{4}-[A-Z2-9]{4}$/);
		assert.doesNotMatch(made.body.code, /[01OI]/);
		assert.equal(made.body.account.guest, false);
		assert.equal(made.body.account.transfer_code, true);
		const old = made.body.code;
		const again = await h.call("POST", "/v1/account/transfer_code", main.token);
		assert.notEqual(again.body.code, old);
		const fresh = await phone();
		assert.equal((await h.call("POST", "/v1/account/transfer", fresh.token, { code: old, device_id: fresh.device })).body.error, "not_found");
		const typed = ` ${again.body.code.toLowerCase().replaceAll("-", " ")} `;
		const r = await h.call("POST", "/v1/account/transfer", fresh.token, { code: typed, device_id: fresh.device });
		assert.equal(r.body.result, "switched");
		assert.equal(normalizeCode("ab-cd 0o1i"), "ABCD");
		assert.equal(formatCode("ABCDEFGH"), "ABCD-EFGH");
	});

	test("인계 = 옮기기: 코드는 없어지고, 옛 기기는 로그아웃 · 다시 켜면 새 게스트", async () => {
		const old = await phone();
		await fund(h, old.playerId, 0, 33);
		const code = (await h.call("POST", "/v1/account/transfer_code", old.token)).body.code;
		const fresh = await phone();
		const r = await h.call("POST", "/v1/account/transfer", fresh.token, { code, device_id: fresh.device });
		assert.equal(r.body.result, "switched");
		assert.equal(r.body.player_id, old.playerId);
		assert.equal(r.body.state.wallet.gems, 33);
		assert.equal(r.body.account.transfer_code, false, "한 번 쓰면 없어진다");
		assert.equal((await h.call("GET", "/v1/state", old.token)).status, 401, "옛 기기는 로그아웃");
		const oldAgain = await h.login(old.device);
		assert.notEqual(oldAgain.playerId, old.playerId, "옛 기기는 새 게스트");
		const third = await phone();
		assert.equal((await h.call("POST", "/v1/account/transfer", third.token, { code, device_id: third.device })).body.error, "not_found");
	});

	test("진행이 있는 게스트가 코드를 쓰면 합칠지 묻는다 · 자기 코드는 self · 틀리기를 몰아치면 too_many_tries", async () => {
		const main = await phone();
		const code = (await h.call("POST", "/v1/account/transfer_code", main.token)).body.code;
		assert.equal((await h.call("POST", "/v1/account/transfer", main.token, { code, device_id: main.device })).body.error, "self");
		const guest = await phone();
		await play(guest);
		const r = await h.call("POST", "/v1/account/transfer", guest.token, { code, device_id: guest.device });
		assert.equal(r.body.result, "conflict");
		assert.equal(r.body.via, "transfer");
		const m = await h.call("POST", "/v1/account/resolve", guest.token, { ticket: r.body.ticket, choice: "merge" });
		assert.equal(m.body.result, "merged");
		assert.equal(m.body.account.transfer_code, false);
		assert.equal((await h.call("GET", "/v1/state", main.token)).status, 401);
		const guesser = await phone();
		let blocked = false;
		for (let i = 0; i < 12; i++) {
			const t = await h.call("POST", "/v1/account/transfer", guesser.token, { code: `WRONG${i}`, device_id: guesser.device });
			if (t.status === 429) blocked = true;
		}
		assert.equal(blocked, true);
	});
});

describe("연결 해제", () => {
	test("마지막 수단이면 last_login (force 면 된다 → 게스트), 인계 코드가 있으면 바로", async () => {
		const s = await phone();
		await linkTest(s, `un-${deviceSeq}`);
		assert.equal((await h.call("POST", "/v1/account/unlink", s.token, { provider: "google" })).body.error, "not_found");
		assert.equal((await h.call("POST", "/v1/account/unlink", s.token, { provider: "test" })).body.error, "last_login");
		const forced = await h.call("POST", "/v1/account/unlink", s.token, { provider: "test", force: true });
		assert.equal(forced.body.account.guest, true);
		await linkTest(s, `un2-${deviceSeq}`);
		await h.call("POST", "/v1/account/transfer_code", s.token);
		const ok = await h.call("POST", "/v1/account/unlink", s.token, { provider: "test" });
		assert.equal(ok.status, 200);
		assert.equal(ok.body.account.guest, false);
	});
});

describe("계정 삭제 · 정리", () => {
	test("계정을 지우면 연결 · 인계 코드도 사라지고, 같은 로그인은 새 계정에 다시 붙일 수 있다", async () => {
		const s = await phone();
		const sub = `del-${deviceSeq}`;
		await linkTest(s, sub);
		await h.call("POST", "/v1/account/transfer_code", s.token);
		assert.equal((await h.call("DELETE", "/v1/account", s.token, { confirm: "DELETE" })).status, 200);
		const left = await h.db.query("SELECT 1 FROM identities WHERE player_id = $1 UNION ALL SELECT 1 FROM transfer_codes WHERE player_id = $1", [s.playerId]);
		assert.equal(left.rows.length, 0);
		const again = await phone();
		assert.equal((await linkTest(again, sub)).body.result, "linked");
	});

	test("정리: 만료된 nonce · 대기표를 지운다", async () => {
		const s = await phone();
		await nonce(s);
		h.clock.now = new Date(h.clock.now.getTime() + 60 * 60_000);
		await cleanup(h.db, h.clock.now);
		assert.equal((await h.db.query("SELECT 1 FROM login_nonces WHERE player_id = $1", [s.playerId])).rows.length, 0);
		assert.equal((await h.db.query("SELECT 1 FROM account_tickets WHERE expires_at < $1", [h.clock.now])).rows.length, 0);
	});
});

describe("Apple · Google 로그인 토큰", () => {
	const APPLE = "com.signpost.fivemin";
	const GOOGLE = "1234-web.apps.googleusercontent.com";
	let g: Harness;
	before(async () => {
		g = await harness({
			allowTestLogin: false,
			data: (d) => {
				const account = d.balance.account as Record<string, unknown>;
				account.apple_audiences = [APPLE];
				account.google_audiences = [GOOGLE];
			},
		});
	});
	after(async () => {
		await g.close();
	});

	const sha = (t: string) => createHash("sha256").update(t).digest("hex");
	const nowSec = () => Math.floor(g.clock.now.getTime() / 1000);
	async function guest(): Promise<Session> {
		const device = `jwt-${process.pid}-${++deviceSeq}-abcdefgh`;
		const s = await g.login(device);
		return { token: s.token, playerId: s.playerId, device };
	}
	async function freshNonce(s: Session): Promise<string> {
		return (await g.call("POST", "/v1/account/nonce", s.token)).body.nonce;
	}
	const link = (s: Session, provider: string, token: string) => g.call("POST", "/v1/account/link", s.token, { provider, token, device_id: s.device });
	const apple = (n: string, extra: object = {}) =>
		signJwt({ iss: "https://appleid.apple.com", aud: APPLE, sub: "001234.abcdef.0001", exp: nowSec() + 600, iat: nowSec(), nonce: sha(n), ...extra });

	test("Apple: 맞는 토큰(nonce = sha256) 이면 연결, 받는 쪽 · 발급자 · 만료 · alg · kid · 서명 · nonce 가 하나라도 틀리면 거절", async () => {
		const s = await guest();
		assert.deepEqual((await g.call("GET", "/v1/account", s.token)).body.account.available, ["apple", "google"]);
		const bad: [object, object, string][] = [
			[{ aud: "com.other.app" }, {}, "bad_login"],
			[{ iss: "https://evil.example" }, {}, "bad_login"],
			[{ exp: nowSec() - 3600 }, {}, "login_expired"],
			[{}, { alg: "HS256" }, "bad_login"],
			[{}, { kid: "unknown" }, "bad_login"],
			[{ nonce: "not-the-nonce" }, {}, "bad_login"],
		];
		for (const [claims, header, error] of bad) {
			const n = await freshNonce(s);
			const t = signJwt({ iss: "https://appleid.apple.com", aud: APPLE, sub: "001234.abcdef.0001", exp: nowSec() + 600, nonce: sha(n), ...claims }, header);
			const r = await link(s, "apple", t);
			assert.equal(r.body.error, error, JSON.stringify(claims) + JSON.stringify(header));
		}
		const forged = signJwt({ iss: "https://appleid.apple.com", aud: APPLE, sub: "x", exp: nowSec() + 600, nonce: sha(await freshNonce(s)) }, {}, OTHER_KEY);
		assert.equal((await link(s, "apple", forged)).body.error, "bad_login", "다른 열쇠로 서명");
		const tampered = apple(await freshNonce(s)).split(".");
		tampered[1] = Buffer.from(JSON.stringify({ iss: "https://appleid.apple.com", aud: APPLE, sub: "someone-else", exp: nowSec() + 600 })).toString("base64url");
		assert.equal((await link(s, "apple", tampered.join("."))).body.error, "bad_login", "내용을 바꾼 토큰");
		assert.equal((await link(s, "apple", "not.a.jwt")).body.error, "bad_login");
		const ok = await link(s, "apple", apple(await freshNonce(s)));
		assert.equal(ok.body.result, "linked", JSON.stringify(ok.body));
		assert.deepEqual(ok.body.account.providers, ["apple"]);
	});

	test("Google: nonce 그대로 · 발급자 두 가지 모양 · aud 가 배열이어도", async () => {
		const s = await guest();
		const n = await freshNonce(s);
		const t = signJwt({ iss: "accounts.google.com", aud: [GOOGLE, "other"], sub: "109876543210", exp: nowSec() + 600, nonce: n });
		assert.equal((await link(s, "google", t)).body.result, "linked");
		const s2 = await guest();
		const t2 = signJwt({ iss: "https://accounts.google.com", aud: GOOGLE, sub: "109876543210", exp: nowSec() + 600, nonce: await freshNonce(s2) });
		assert.equal((await link(s2, "google", t2)).body.result, "switched", "같은 Google 계정 = 같은 플레이어");
	});

	describe("Apple 계정과 Google 계정이 따로 있을 때 (한 사람에게 하나로)", () => {
		let who = 0;
		const sign = async (s: Session, provider: string, sub: string) => {
			const n = await freshNonce(s);
			const google = signJwt({ iss: "https://accounts.google.com", aud: GOOGLE, sub, exp: nowSec() + 600, nonce: n });
			return provider === "apple" ? apple(n, { sub }) : google;
		};
		const join = async (s: Session, provider: string, sub: string) => link(s, provider, await sign(s, provider, sub));
		const pull = async (s: Session) => {
			await fund(g, s.playerId, 0, 1000);
			assert.equal((await g.call("POST", "/v1/gacha/pull", s.token, { request_id: requestId(), pool: "character", count: 1 })).status, 200);
		};
		const owners = async (...subs: string[]) =>
			(await g.db.query<{ player_id: string }>("SELECT player_id FROM identities WHERE subject = ANY($1) ORDER BY provider", [subs])).rows.map((r) => r.player_id);
		const alive = async (id: string) => (await g.db.query("SELECT 1 FROM players WHERE id = $1", [id])).rows.length > 0;
		const pair = [["google", "apple"], ["apple", "google"]] as const;

		for (const [first, second] of pair) {
			test(`${first} → ${second}: 처음 쓰는 로그인이면 바로 둘 다 연결되고, 어느 쪽으로 들어와도 같은 계정`, async () => {
				const id = `new-${++who}`;
				const s = await guest();
				await pull(s);
				assert.equal((await join(s, first, `${first}-${id}`)).body.result, "linked");
				const r = await join(s, second, `${second}-${id}`);
				assert.equal(r.body.result, "linked");
				assert.deepEqual(r.body.account.providers, ["apple", "google"]);
				for (const provider of [first, second]) {
					assert.equal((await join(await guest(), provider, `${provider}-${id}`)).body.player_id, s.playerId);
				}
			});

			test(`${first} → ${second}: ${second} 쪽이 빈 계정이면 묻지 않고 그 로그인이 이 계정으로 온다`, async () => {
				const id = `blank-${++who}`;
				const blank = await guest();
				await join(blank, second, `${second}-${id}`);
				const s = await guest();
				await join(s, first, `${first}-${id}`);
				await pull(s);
				const r = await join(s, second, `${second}-${id}`);
				assert.equal(r.body.result, "linked", JSON.stringify(r.body));
				assert.deepEqual(r.body.account.providers, ["apple", "google"]);
				assert.deepEqual(await owners(`apple-${id}`, `google-${id}`), [s.playerId, s.playerId]);
				assert.equal(await alive(blank.playerId), false);
				assert.equal((await g.login(blank.device)).playerId, s.playerId, "빈 계정을 쓰던 기기도 이 계정으로");
			});

			test(`${first} → ${second}: 새 폰에서 ${first} 를 먼저 누른 빈 계정이면 진행이 있는 ${second} 계정으로 가고 둘 다 연결된다`, async () => {
				const id = `fresh-${++who}`;
				const main = await guest();
				await join(main, second, `${second}-${id}`);
				await pull(main);
				const s = await guest();
				await join(s, first, `${first}-${id}`);
				const r = await join(s, second, `${second}-${id}`);
				assert.equal(r.body.result, "switched", JSON.stringify(r.body));
				assert.equal(r.body.player_id, main.playerId);
				assert.deepEqual(r.body.account.providers, ["apple", "google"]);
				assert.equal(await alive(s.playerId), false);
				assert.equal((await g.call("GET", "/v1/state", r.body.token)).status, 200);
			});

			test(`${first} → ${second}: 둘 다 진행이 있으면 합칠 수 있고, 재화는 더하고 로그인은 둘 다 남는다`, async () => {
				const id = `both-${++who}`;
				const other = await guest();
				await join(other, second, `${second}-${id}`);
				await pull(other);
				const s = await guest();
				await join(s, first, `${first}-${id}`);
				await pull(s);
				const gems = async (p: string) => Number((await g.db.query<{ gems: number }>("SELECT gems FROM wallets WHERE player_id = $1", [p])).rows[0].gems);
				const sum = (await gems(s.playerId)) + (await gems(other.playerId));
				const r = await join(s, second, `${second}-${id}`);
				assert.equal(r.body.result, "conflict");
				assert.equal(r.body.can_merge, true);
				const m = await g.call("POST", "/v1/account/resolve", s.token, { ticket: r.body.ticket, choice: "merge" });
				assert.equal(m.body.result, "merged", JSON.stringify(m.body));
				assert.deepEqual(m.body.account.providers, ["apple", "google"]);
				assert.equal(await gems(other.playerId), sum);
				assert.deepEqual(await owners(`apple-${id}`, `google-${id}`), [other.playerId, other.playerId]);
				assert.equal(await alive(s.playerId), false);
			});
		}

		test("재화만 받아 둔 계정은 빈 계정이 아니다: 말없이 지우지 않고 묻는다", async () => {
			const id = `gift-${++who}`;
			const gift = await guest();
			await join(gift, "apple", `apple-${id}`);
			await fund(g, gift.playerId, 0, 300);
			const s = await guest();
			await join(s, "google", `google-${id}`);
			await pull(s);
			const r = await join(s, "apple", `apple-${id}`);
			assert.equal(r.body.result, "conflict");
			assert.equal(await alive(gift.playerId), true);
		});

		test("로그인 종류가 겹치면 합치지 않는다 (Google 이 둘): 바꾸기만, 아무것도 잃지 않는다", async () => {
			const id = `clash-${++who}`;
			const other = await guest();
			await join(other, "apple", `apple-${id}`);
			await join(other, "google", `google-${id}-b`);
			const s = await guest();
			await join(s, "google", `google-${id}-a`);
			await pull(s);
			const r = await join(s, "apple", `apple-${id}`);
			assert.equal(r.body.result, "conflict");
			assert.equal(r.body.can_merge, false);
			assert.equal((await g.call("POST", "/v1/account/resolve", s.token, { ticket: r.body.ticket, choice: "merge" })).body.error, "not_guest");
			assert.equal((await owners(`apple-${id}`, `google-${id}-a`, `google-${id}-b`)).length, 3);
		});

		test("합친 계정은 30일 안에 또 합치지 못한다 (본 계정끼리도, 어느 쪽이 합쳤든)", async () => {
			const id = `lock-${++who}`;
			const a = await guest();
			await join(a, "google", `google-${id}`);
			await pull(a);
			const extra = await guest();
			await pull(extra);
			const first = await join(extra, "google", `google-${id}`);
			const merged = await g.call("POST", "/v1/account/resolve", extra.token, { ticket: first.body.ticket, choice: "merge" });
			const b = await guest();
			await join(b, "apple", `apple-${id}`);
			await pull(b);
			const r = await join({ ...extra, token: merged.body.token, playerId: a.playerId }, "apple", `apple-${id}`);
			assert.equal(r.body.can_merge, false);
			assert.notEqual(r.body.merge_ready_at, null);
			assert.equal((await g.call("POST", "/v1/account/resolve", merged.body.token, { ticket: r.body.ticket, choice: "merge" })).body.error, "merge_locked");
		});

		test("답을 못 받아 같은 토큰을 다시 보내도 연결됨 · 남이 그 토큰을 보내면 거절", async () => {
			const id = `retry-${++who}`;
			const s = await guest();
			const token = await sign(s, "apple", `apple-${id}`);
			assert.equal((await link(s, "apple", token)).body.result, "linked");
			assert.equal((await link(s, "apple", token)).body.result, "linked");
			assert.equal((await link(await guest(), "apple", token)).body.error, "bad_login");
		});

		test("두 기기가 한 로그인을 동시에 연결해도 주인은 하나", async () => {
			const id = `race-${++who}`;
			const [a, b] = [await guest(), await guest()];
			await pull(a);
			await pull(b);
			const [ta, tb] = [await sign(a, "apple", `apple-${id}`), await sign(b, "apple", `apple-${id}`)];
			const got = await Promise.all([link(a, "apple", ta), link(b, "apple", tb)]);
			assert.ok(got.every((r) => r.status < 500), JSON.stringify(got.map((r) => r.body)));
			assert.equal((await owners(`apple-${id}`)).length, 1);
			assert.ok((await alive(a.playerId)) && (await alive(b.playerId)));
		});
	});

	test("test 로그인을 끈 서버는 test_login_off, 모르는 provider 는 400", async () => {
		const s = await guest();
		assert.equal((await link(s, "test", `test.someone.${await freshNonce(s)}`)).body.error, "test_login_off");
		assert.equal((await link(s, "facebook", "x")).status, 400);
	});

	test("Apple 알림: 동의 철회 · Apple 계정 삭제면 연결을 끊는다, 서명이 틀리면 거절", async () => {
		const s = await guest();
		await link(s, "apple", apple(await freshNonce(s), { sub: "notice-sub" }));
		const forged = signJwt({ iss: "https://appleid.apple.com", aud: APPLE, exp: nowSec() + 600, events: JSON.stringify({ type: "consent-revoked", sub: "notice-sub" }) }, {}, OTHER_KEY);
		assert.equal((await g.call("POST", "/v1/account/apple/notify", "", { payload: forged })).status, 401);
		const notice = signJwt({ iss: "https://appleid.apple.com", aud: APPLE, exp: nowSec() + 600, events: JSON.stringify({ type: "consent-revoked", sub: "notice-sub" }) });
		assert.equal((await g.call("POST", "/v1/account/apple/notify", "", { payload: notice })).status, 200);
		assert.deepEqual((await g.call("GET", "/v1/account", s.token)).body.account.providers, []);
	});

	test("Apple 알림: 늦게 온 옛 알림은 그 뒤에 다시 이은 연결을 끊지 않는다 (시각은 초 · 1/1000 초 둘 다)", async () => {
		const s = await guest();
		await link(s, "apple", apple(await freshNonce(s), { sub: "late-sub" }));
		const say = (event_time: number) => g.call("POST", "/v1/account/apple/notify", "", {
			payload: signJwt({ iss: "https://appleid.apple.com", aud: APPLE, exp: nowSec() + 600, events: JSON.stringify({ type: "consent-revoked", sub: "late-sub", event_time }) }) });
		const kept = async () => (await g.call("GET", "/v1/account", s.token)).body.account.providers as string[];
		await say(nowSec() - 60);
		await say((nowSec() - 60) * 1000);
		assert.deepEqual(await kept(), ["apple"]);
		await say((nowSec() + 1) * 1000);
		assert.deepEqual(await kept(), []);
	});

	test("aud 를 정하지 않은 로그인은 login_unavailable", async () => {
		const k = await harness({
			allowTestLogin: false,
			data: (d) => {
				const account = d.balance.account as Record<string, unknown>;
				account.apple_audiences = [];
				account.google_audiences = [];
			},
		});
		try {
			const device = `jwt-none-${process.pid}-abcdefgh`;
			const s = await k.login(device);
			const n = (await k.call("POST", "/v1/account/nonce", s.token)).body.nonce;
			const r = await k.call("POST", "/v1/account/link", s.token, { provider: "apple", token: apple(n), device_id: device });
			assert.equal(r.status, 501);
			assert.equal(r.body.error, "login_unavailable");
			assert.deepEqual((await k.call("GET", "/v1/account", s.token)).body.account.available, []);
		} finally {
			await k.close();
		}
	});
});
