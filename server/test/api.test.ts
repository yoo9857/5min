// 서버 API 테스트: 실제 게임 데이터 + 메모리 PostgreSQL(PGlite). 돈이 걸린 규칙마다 "되는 것"과 "안 되고 아무것도 안 바뀌는 것"을 본다.
import assert from "node:assert/strict";
import { after, before, describe, test } from "node:test";
import { cleanup, cryptoRandom } from "../src/app.ts";
import * as enhance from "../src/rules/enhance.ts";
import * as gacha from "../src/rules/gacha.ts";
import { fund, harness, requestId, type Harness } from "./helpers.ts";

let h: Harness;

before(async () => {
	h = await harness();
});

after(async () => {
	await h.close();
});

const pull = (token: string, pool: string, count: number, id = requestId()) => h.call("POST", "/v1/gacha/pull", token, { request_id: id, pool, count });
const buy = (token: string, item: string, store = "test", id = requestId()) => h.call("POST", "/v1/shop/buy", token, { request_id: id, item_id: item, store });
const report = (token: string, battleId: string, extra: object) =>
	h.call("POST", "/v1/battle/report", token, { request_id: requestId(), battle_id: battleId, kills: 300, gold_earned: 400, circle_ratio: 0.95, ...extra });

describe("로그인", () => {
	test("새 기기 = 새 계정(지갑 0), 같은 기기 = 같은 계정, 토큰 없으면 401", async () => {
		const a = await h.call("POST", "/v1/auth/device", "", { device_id: "device-aaaaaaaaaaaaaaaa" });
		assert.equal(a.status, 200);
		assert.equal(a.body.created, true);
		assert.deepEqual(a.body.state.wallet, { coins: 0, gems: 0, claws: 0, scales: 0 });
		const b = await h.call("POST", "/v1/auth/device", "", { device_id: "device-aaaaaaaaaaaaaaaa" });
		assert.equal(b.body.player_id, a.body.player_id);
		assert.equal(b.body.created, false);
		assert.notEqual(b.body.token, a.body.token);
		assert.equal((await h.call("GET", "/v1/state", "")).status, 401);
		assert.equal((await h.call("GET", "/v1/state", "nope")).status, 401);
		assert.equal((await h.call("POST", "/v1/auth/device", "", { device_id: "short" })).status, 400);
	});
});

describe("뽑기", () => {
	test("하루 한 번 무료 → 다음은 보석, 모자라면 short 이고 아무것도 안 바뀐다", async () => {
		const { token, playerId } = await h.login();
		const free = await pull(token, "character", 1);
		assert.equal(free.status, 200);
		assert.equal(free.body.free, true);
		assert.equal(free.body.items.length, 1);
		assert.equal(free.body.state.gacha.free.character, free.body.state.day);
		const short = await pull(token, "character", 1);
		assert.equal(short.status, 409);
		assert.equal(short.body.error, "short");
		const after = await h.call("GET", "/v1/state", token);
		assert.deepEqual(after.body.state.gacha.owned, free.body.state.gacha.owned);
		await fund(h, playerId, 0, 2000);
		const paid = await pull(token, "character", 1);
		assert.equal(paid.status, 200);
		assert.equal(paid.body.free, false);
		assert.equal(paid.body.state.wallet.gems, 2000 - gacha.cost(h.data, "character", 1));
		const ten = await pull(token, "character", gacha.tenCount(h.data));
		assert.equal(ten.body.items.length, gacha.tenCount(h.data));
		assert.equal(ten.body.state.wallet.gems, 2000 - gacha.cost(h.data, "character", 1) - gacha.cost(h.data, "character", 10));
	});

	test("같은 request_id 를 다시 보내면 처음 결과 그대로 · 두 번 치르지 않는다", async () => {
		const { token, playerId } = await h.login();
		await pull(token, "weapon", 1);
		await fund(h, playerId, 0, 500);
		const id = requestId();
		const first = await pull(token, "weapon", 1, id);
		const again = await pull(token, "weapon", 1, id);
		assert.equal(again.status, 200);
		assert.equal(again.body.replayed, true);
		assert.deepEqual(again.body.items, first.body.items);
		const state = await h.call("GET", "/v1/state", token);
		assert.equal(state.body.state.wallet.gems, 500 - gacha.cost(h.data, "weapon", 1));
		const misuse = await h.call("POST", "/v1/shop/buy", token, { request_id: id, item_id: "gems_60", store: "test" });
		assert.equal(misuse.body.error, "request_reused");
	});

	test("천장: pity − 1 번 연속 최고 등급이 안 나오면 다음은 최고 등급", async () => {
		const { token, playerId } = await h.login();
		const day = "2026-12-14";
		const list = gacha.rows(h.data, "part", day);
		const top = gacha.topRarity(list);
		const limit = gacha.pityLimit(h.data, "part");
		await fund(h, playerId, 1_000_000, 0);
		const total = list.reduce((s, r) => s + r.weight, 0);
		const lowAt = list.findIndex((r) => r.rarity !== top);
		const low = list.slice(0, lowAt).reduce((s, r) => s + r.weight, 0) / total + 1e-9;
		for (let i = 0; i < limit * 2 + 1; i++) h.randoms.push(low);
		await pull(token, "part", 1);
		const first = await pull(token, "part", 10);
		const second = await pull(token, "part", 10);
		h.randoms.length = 0;
		const all = [...first.body.items, ...second.body.items];
		const topAt = all.findIndex((it: { rarity: string }) => it.rarity === top);
		assert.equal(topAt, limit - 2, `최고 등급은 ${limit - 1} 번째 유료 뽑기에서 확정 (무료 1회 포함 ${limit} 번째)`);
	});

	test("다음 날(UTC+9 자정)이 되면 무료가 다시 생긴다", async () => {
		const { token } = await h.login();
		assert.equal((await pull(token, "part", 1)).body.free, true);
		const saved = h.clock.now;
		h.clock.now = new Date(saved.getTime() + 86400_000);
		const next = await pull(token, "part", 1);
		h.clock.now = saved;
		assert.equal(next.body.free, true);
	});

	test("뽑기권이 있으면 재화 대신 쓴다", async () => {
		const { token } = await h.login();
		await pull(token, "character", 1);
		const bought = await buy(token, "hero_tickets");
		assert.equal(bought.body.state.gacha.tickets.character, 10);
		const used = await pull(token, "character", 10);
		assert.equal(used.status, 200);
		assert.equal(used.body.ticket, true);
		assert.equal(used.body.state.gacha.tickets.character, undefined);
		assert.equal(used.body.state.wallet.gems, 0);
	});

	test("이상한 종류 · 횟수는 400", async () => {
		const { token } = await h.login();
		assert.equal((await pull(token, "dragon", 1)).status, 400);
		assert.equal((await pull(token, "character", 3)).status, 400);
		assert.equal((await h.call("POST", "/v1/gacha/pull", token, { pool: "character", count: 1 })).status, 400);
	});
});

describe("상점", () => {
	test("VIP: 테스트 결제로 평생 혜택 2개, 한 번만", async () => {
		const { token } = await h.login();
		const vip = await buy(token, "vip");
		assert.equal(vip.status, 200);
		assert.deepEqual(vip.body.state.shop.perks, ["no_ads", "speed_x2"]);
		assert.equal(vip.body.state.shop.bought.vip, 1);
		const again = await buy(token, "vip");
		assert.equal(again.body.error, "sold_out");
	});

	test("올인원: 보석 · 코인 · 용사 · 무기 · 부품 (VIP 혜택은 없다)", async () => {
		const { token } = await h.login();
		const res = await buy(token, "all_in_one");
		const s = res.body.state;
		assert.equal(s.wallet.gems, 2000);
		assert.equal(s.wallet.coins, 150000);
		assert.equal(s.gacha.owned.character.paladin, 1);
		assert.equal(s.gacha.owned.weapon.dawn_saber, 1);
		assert.equal(s.gacha.owned.part.rune_crit, 1);
	});

	test("보석 상품은 보너스까지, 코인 상품은 보석을 뺀다 · 모자라면 아무것도 안 바뀐다", async () => {
		const { token } = await h.login();
		const gems = await buy(token, "gems_650");
		assert.equal(gems.body.state.wallet.gems, 750);
		const coins = await buy(token, "coins_55k");
		assert.equal(coins.body.state.wallet.gems, 500);
		assert.equal(coins.body.state.wallet.coins, 55000);
		await buy(token, "coins_120k");
		const short = await buy(token, "coins_120k");
		assert.equal(short.body.error, "short");
		const state = await h.call("GET", "/v1/state", token);
		assert.deepEqual(state.body.state.wallet, { coins: 175000, gems: 0, claws: 0, scales: 0 });
		assert.equal(state.body.state.shop.bought.coins_120k, 1);
	});

	test("스토어 결제는 아직 연결 전(501), 모르는 상품 404", async () => {
		const { token } = await h.login();
		assert.equal((await buy(token, "gems_60", "google")).status, 501);
		assert.equal((await buy(token, "nope")).status, 404);
	});

	test("테스트 결제를 끈 서버는 거절한다", async () => {
		const strict = await harness({ allowTest: false });
		try {
			const { token } = await strict.login();
			const res = await strict.call("POST", "/v1/shop/buy", token, { request_id: requestId(), item_id: "gems_60", store: "test" });
			assert.equal(res.body.error, "test_purchase_off");
		} finally {
			await strict.close();
		}
	});
});

describe("강화", () => {
	test("값 = coin_base × growth^단계, 정해진 단계에서 중복이 든다", async () => {
		const { token, playerId } = await h.login();
		await fund(h, playerId, 1_000_000, 0);
		let coins = 1_000_000;
		for (let level = 0; level < 2; level++) {
			const res = await h.call("POST", "/v1/enhance", token, { request_id: requestId(), pool: "weapon", item: "training_sword" });
			assert.equal(res.status, 200);
			coins -= enhance.cost(h.data, "weapon", "training_sword", level);
			assert.equal(res.body.state.wallet.coins, coins);
			assert.equal(res.body.level, level + 1);
		}
		const needDupe = await h.call("POST", "/v1/enhance", token, { request_id: requestId(), pool: "weapon", item: "training_sword" });
		assert.equal(needDupe.body.error, "dupes");
	});

	test("가지지 않은 것은 locked (테스트판 own_everything 을 끈 서버)", async () => {
		const strict = await harness({ data: (d) => ((d.balance.gacha as Record<string, unknown>).own_everything = false) });
		try {
			const { token } = await strict.login();
			const res = await strict.call("POST", "/v1/enhance", token, { request_id: requestId(), pool: "weapon", item: "dawn_saber" });
			assert.equal(res.body.error, "locked");
		} finally {
			await strict.close();
		}
	});
});

describe("전투", () => {
	test("너무 빨리 온 승리 보고는 거절, 시간이 지나면 별 · 첫 클리어 보상 · 번 코인", async () => {
		const { token } = await h.login();
		const start = await h.call("POST", "/v1/battle/start", token, { stage_id: "forest_1" });
		const fast = await report(token, start.body.battle_id, { victory: true, survived_sec: 300 });
		assert.equal(fast.body.error, "implausible");
		h.clock.now = new Date(h.clock.now.getTime() + 300_000);
		const ok = await report(token, start.body.battle_id, { victory: true, survived_sec: 300 });
		assert.equal(ok.status, 200);
		assert.equal(ok.body.stars, 3);
		assert.equal(ok.body.first_clear, true);
		assert.equal(ok.body.next, "forest_2");
		const reward = Number(h.data.stages.forest_1.reward);
		assert.equal(ok.body.state.wallet.coins, 400 + reward);
		assert.equal(ok.body.state.story.stars.forest_1, 3);
		assert.equal(ok.body.state.stats.wins, 1);
		const twice = await report(token, start.body.battle_id, { victory: true, survived_sec: 300 });
		assert.equal(twice.body.error, "already_reported");
	});

	test("VIP 2배속이면 절반 시간에 끝난 판도 받는다", async () => {
		const { token } = await h.login();
		await buy(token, "vip");
		const start = await h.call("POST", "/v1/battle/start", token, { stage_id: "forest_1" });
		h.clock.now = new Date(h.clock.now.getTime() + 150_000);
		const ok = await report(token, start.body.battle_id, { victory: true, survived_sec: 300 });
		assert.equal(ok.status, 200);
	});

	test("초당 처치 · 골드가 말이 안 되면 거절, 지면 별 없이 기록만", async () => {
		const { token } = await h.login();
		const start = await h.call("POST", "/v1/battle/start", token, { stage_id: "forest_1" });
		h.clock.now = new Date(h.clock.now.getTime() + 120_000);
		const cheat = await report(token, start.body.battle_id, { victory: false, survived_sec: 100, gold_earned: 999_999 });
		assert.equal(cheat.body.error, "implausible");
		const lost = await report(token, start.body.battle_id, { victory: false, survived_sec: 100, kills: 50, gold_earned: 60 });
		assert.equal(lost.status, 200);
		assert.equal(lost.body.stars, 0);
		assert.equal(lost.body.state.stats.plays, 1);
		assert.equal(lost.body.state.stats.wins, 0);
		assert.equal(lost.body.state.wallet.coins, 60);
	});
});

describe("스테이지 잠금", () => {
	test("앞 스테이지를 안 깼으면 시작도 보고도 locked, 깨면 다음이 열린다", async () => {
		const { token } = await h.login();
		assert.equal((await h.call("POST", "/v1/battle/start", token, { stage_id: "forest_3" })).body.error, "locked");
		const first = await h.call("POST", "/v1/battle/start", token, { stage_id: "forest_1" });
		h.clock.now = new Date(h.clock.now.getTime() + 300_000);
		await report(token, first.body.battle_id, { victory: true, survived_sec: 300 });
		assert.equal((await h.call("POST", "/v1/battle/start", token, { stage_id: "forest_2" })).status, 200);
		assert.equal((await h.call("POST", "/v1/battle/start", token, { stage_id: "forest_3" })).body.error, "locked");
	});

	test("개발 서버(DEV_UNLOCK)는 잠긴 스테이지도 받는다", async () => {
		const dev = await harness({ devUnlock: true });
		try {
			const { token } = await dev.login();
			const start = await dev.call("POST", "/v1/battle/start", token, { stage_id: "forest_10" });
			assert.equal(start.status, 200);
		} finally {
			await dev.close();
		}
	});
});

describe("별 상자 · 프로필 · 랭킹", () => {
	test("별이 모자라면 상자는 locked", async () => {
		const { token } = await h.login();
		const res = await h.call("POST", "/v1/story/chest", token, { request_id: requestId(), chapter_id: "forest", index: 0 });
		assert.equal(res.body.error, "locked");
	});

	test("닉네임은 최대 8글자, 장착은 그대로 저장", async () => {
		const { token } = await h.login();
		assert.equal((await h.call("PUT", "/v1/profile", token, { nickname: "가나다라마바사아자" })).status, 400);
		const ok = await h.call("PUT", "/v1/profile", token, { nickname: " 꼬마용사 ", loadout: { selected_class: "mage" } });
		assert.equal(ok.body.state.nickname, "꼬마용사");
		assert.deepEqual(ok.body.state.loadout, { selected_class: "mage" });
	});

	test("랭킹: 별이 많은 순, 같으면 먼저 낸 사람 · 내 순위", async () => {
		const players = [];
		for (const [name, stars] of [
			["하나", 0.95],
			["둘", 0.6],
		] as const) {
			const { token } = await h.login();
			await h.call("PUT", "/v1/profile", token, { nickname: name });
			const start = await h.call("POST", "/v1/battle/start", token, { stage_id: "forest_1" });
			h.clock.now = new Date(h.clock.now.getTime() + 300_000);
			await report(token, start.body.battle_id, { victory: true, survived_sec: 300, circle_ratio: stars });
			players.push(token);
		}
		const board = await h.call("GET", "/v1/ranking?board=stars&limit=100", players[1]);
		assert.equal(board.status, 200);
		const names = board.body.top.map((r: { nickname: string }) => r.nickname);
		assert.ok(names.indexOf("하나") < names.indexOf("둘"));
		assert.equal(board.body.me.score, 2);
		assert.equal(board.body.top.find((r: { me: boolean }) => r.me).nickname, "둘");
		assert.equal((await h.call("GET", "/v1/ranking?board=nope", players[0])).status, 400);
	});
});

describe("게임과 같은 규칙", () => {
	test("확률 합 100% · 시즌 픽업은 boost 배 · 값은 balance.json 그대로", () => {
		for (const pool of gacha.POOLS) {
			const plain = gacha.rows(h.data, pool, "2026-06-01");
			const season = gacha.rows(h.data, pool, "2026-12-14");
			assert.ok(plain.length > 0);
			const pick = season.find((r) => r.pickup);
			assert.ok(pick, `${pool}: 서리 축제 픽업`);
			const base = plain.find((r) => r.item === pick.item);
			const boost = Number(gacha.seasonAt(h.data, "2026-12-14").boost);
			assert.ok(Math.abs(pick.weight - (base?.weight ?? 0) * boost) < 1e-9);
			const tier = (list: gacha.GachaRow[], rarity: string) => list.reduce((sum, r) => sum + (r.rarity === rarity ? r.weight : 0), 0);
			for (const rarity of gacha.RARITY_RANK) assert.ok(Math.abs(tier(plain, rarity) - tier(season, rarity)) < 1e-9, `${pool} ${rarity}: 등급별 합은 시즌과 상관없이 같다`);
			const pools = h.data.balance.gacha as { pools: Record<string, { one: number; ten: number }> };
			assert.equal(gacha.cost(h.data, pool, 1), pools.pools[pool].one);
			assert.equal(gacha.cost(h.data, pool, 10), pools.pools[pool].ten);
		}
	});
});

describe("운영 난수", () => {
	test("암호학적 난수는 0 이상 1 미만이고 고르게 퍼진다", () => {
		const buckets = new Array(10).fill(0);
		for (let i = 0; i < 20000; i++) {
			const v = cryptoRandom();
			assert.ok(v >= 0 && v < 1, `범위 밖 ${v}`);
			buckets[Math.floor(v * 10)] += 1;
		}
		for (const n of buckets) assert.ok(n > 1700 && n < 2300, `칸마다 약 2000 (${buckets})`);
	});
});

describe("요청 수 제한", () => {
	test("IP 하나가 burst 를 넘게 몰아치면 429, 시간이 지나면 다시 된다", async () => {
		const tight = await harness({ data: (d) => (((d.balance.backend as Record<string, unknown>).rate as Record<string, number>).burst = 5) });
		try {
			const codes = [];
			for (let i = 0; i < 7; i++) codes.push((await tight.call("GET", "/v1/health", "")).status);
			assert.deepEqual(codes, [200, 200, 200, 200, 200, 429, 429]);
			tight.clock.now = new Date(tight.clock.now.getTime() + 2000);
			assert.equal((await tight.call("GET", "/v1/health", "")).status, 200);
		} finally {
			await tight.close();
		}
	});
});

describe("계정 · 정리", () => {
	test("계정 삭제: confirm 이 있어야 하고, 지우면 토큰이 죽고 같은 기기는 새 계정", async () => {
		const device = "device-delete-me-000001";
		const { token, playerId } = await h.login(device);
		await buy(token, "gems_650");
		assert.equal((await h.call("DELETE", "/v1/account", token, {})).status, 400);
		const gone = await h.call("DELETE", "/v1/account", token, { confirm: "DELETE" });
		assert.equal(gone.body.deleted, true);
		assert.equal((await h.call("GET", "/v1/state", token)).status, 401);
		const left = await h.db.query("SELECT count(*)::int AS n FROM ledger WHERE player_id = $1", [playerId]);
		assert.equal(left.rows[0].n, 0);
		const kept = await h.db.query("SELECT * FROM purchase_archive WHERE item_id = 'gems_650' AND store = 'test'");
		assert.ok(kept.rows.length >= 1, "현금 구매는 계정을 지워도 보관 표에 남는다");
		assert.ok(!("player_id" in kept.rows[0]), "보관 표에는 계정과 잇는 값이 없다");
		const again = await h.login(device);
		assert.notEqual(again.playerId, playerId);
		assert.equal(again.state.wallet.gems, 0);
	});

	test("정리: 계정을 지운 뒤 보관한 구매 기록은 5년이 지나야 지운다", async () => {
		const now = h.clock.now;
		const old = new Date(now); old.setUTCFullYear(old.getUTCFullYear() - 5); old.setUTCDate(old.getUTCDate() - 1);
		const young = new Date(now); young.setUTCFullYear(young.getUTCFullYear() - 4);
		await h.db.query("INSERT INTO purchase_archive (item_id, pay, price, store, store_tx, purchased_at) VALUES ('vip', 'krw', 19000, 'test', 'archive-old', $1), ('vip', 'krw', 19000, 'test', 'archive-young', $2)", [old, young]);
		const removed = await cleanup(h.db, now);
		assert.ok(removed.archive >= 1, JSON.stringify(removed));
		const rest = await h.db.query("SELECT store_tx FROM purchase_archive WHERE store_tx LIKE 'archive-%'");
		assert.deepEqual(rest.rows.map((r) => r.store_tx), ["archive-young"]);
	});

	test("정리: 30일 지난 요청 기록 · 만료 세션 · 7일 넘게 보고 없는 전투를 지운다", async () => {
		const { token } = await h.login();
		await pull(token, "part", 1);
		await h.call("POST", "/v1/battle/start", token, { stage_id: "forest_1" });
		const later = new Date(h.clock.now.getTime() + 120 * 86400_000);
		const removed = await cleanup(h.db, later);
		assert.ok(removed.requests >= 1 && removed.sessions >= 1 && removed.battles >= 1, JSON.stringify(removed));
		assert.equal((await h.call("GET", "/v1/state", token)).status, 401);
	});

	test("요청 수 제한은 로그인한 사람마다 따로 (같은 IP 의 다른 사람은 막히지 않는다)", async () => {
		const tight = await harness({ data: (d) => (((d.balance.backend as Record<string, unknown>).rate as Record<string, number>).burst = 6) });
		try {
			const a = await tight.login();
			const b = await tight.login();
			const codes = [];
			for (let i = 0; i < 7; i++) codes.push((await tight.call("GET", "/v1/state", a.token)).status);
			assert.equal(codes.at(-1), 429);
			assert.equal((await tight.call("GET", "/v1/state", b.token)).status, 200);
		} finally {
			await tight.close();
		}
	});
});

describe("출석 체크", () => {
	const claim = (token: string, id = requestId()) => h.call("POST", "/v1/attendance/claim", token, { request_id: id });
	const nextDay = () => (h.clock.now = new Date(h.clock.now.getTime() + 86400_000));

	test("하루 한 번: 1일 보상 → 같은 날 다시는 already → 다음 날 2일 보상", async () => {
		const { token } = await h.login();
		const first = await claim(token);
		assert.equal(first.status, 200);
		assert.equal(first.body.day, 1);
		assert.equal(first.body.state.wallet.coins, Number(h.data.attendance[0].coins));
		assert.deepEqual(first.body.state.attendance, { count: 1, last_day: first.body.state.day });
		const again = await claim(token);
		assert.equal(again.body.error, "already");
		nextDay();
		const second = await claim(token);
		assert.equal(second.body.day, 2);
		assert.equal(second.body.state.wallet.gems, Number(h.data.attendance[1].gems));
	});

	test("빠진 날이 있어도 이어서, 표를 다 돌면 다시 1일 · 뽑기권도 준다", async () => {
		const { token } = await h.login();
		const days = h.data.attendance.length;
		let last: Record<string, any> = {};
		for (let i = 0; i < days + 1; i++) {
			last = (await claim(token)).body;
			nextDay();
			if (i === 2) nextDay();
		}
		assert.equal(last.day, 1, "표를 다 돌면 1일");
		assert.equal(last.state.attendance.count, days + 1);
		const ticketDays = h.data.attendance.filter((r) => String(r.tickets ?? "") !== "");
		assert.ok(ticketDays.length > 0 && Object.keys(last.state.gacha.tickets).length > 0, "뽑기권 보상이 들어옴");
	});

	test("같은 request_id 는 한 번만", async () => {
		const { token } = await h.login();
		const id = requestId();
		const a = await claim(token, id);
		const b = await claim(token, id);
		assert.equal(b.body.replayed, true);
		assert.equal(b.body.day, a.body.day);
		assert.equal((await h.call("GET", "/v1/state", token)).body.state.attendance.count, 1);
	});
});

describe("일일 미션", () => {
	const claimDaily = (token: string, id: string) => h.call("POST", "/v1/daily/claim", token, { request_id: requestId(), mission_id: id });
	const chest = (token: string, index: number) => h.call("POST", "/v1/daily/chest", token, { request_id: requestId(), index });

	test("행동이 받아들여질 때만 진행이 오르고, goal 을 채워야 받는다", async () => {
		const { token } = await h.login();
		assert.equal((await claimDaily(token, "pulls")).body.error, "not_done");
		await pull(token, "part", 1);
		const short = await pull(token, "part", 1);
		assert.equal(short.body.error, "short", "실패한 뽑기는 세지 않는다");
		const state = (await h.call("GET", "/v1/state", token)).body.state;
		assert.equal(state.daily.progress.pull, 1);
		assert.equal(state.daily.day, state.day);
	});

	test("출석 · 전투 → 미션 받기 → 점수 → 상자, 두 번은 already", async () => {
		const { token } = await h.login();
		await h.call("POST", "/v1/attendance/claim", token, { request_id: requestId() });
		const start = await h.call("POST", "/v1/battle/start", token, { stage_id: "forest_1" });
		h.clock.now = new Date(h.clock.now.getTime() + 300_000);
		await report(token, start.body.battle_id, { victory: true, survived_sec: 300, kills: 320, gold_earned: 600 });
		const progress = (await h.call("GET", "/v1/state", token)).body.state.daily.progress;
		assert.deepEqual(progress, { attendance: 1, battle: 1, win: 1, kills: 320, gold: 600 });
		const coinsBefore = (await h.call("GET", "/v1/state", token)).body.state.wallet.coins;
		const got = await claimDaily(token, "kills");
		assert.equal(got.status, 200);
		assert.equal(got.body.state.wallet.coins, coinsBefore + Number(h.data.missions.kills.coins));
		assert.equal((await claimDaily(token, "kills")).body.error, "already");
		assert.equal((await claimDaily(token, "battles")).body.error, "not_done", "3판 중 1판");
		for (const id of ["attend", "win", "gold"]) assert.equal((await claimDaily(token, id)).status, 200);
		const points = ["kills", "attend", "win", "gold"].reduce((s, id) => s + Number(h.data.missions[id].points), 0);
		const chests = h.data.balance.missions as { chests: { points: number }[] };
		const open = chests.chests.filter((c) => c.points <= points).length;
		assert.equal((await chest(token, 0)).status, open > 0 ? 200 : 409);
		assert.equal((await chest(token, 0)).body.error, open > 0 ? "already" : "locked");
		assert.equal((await chest(token, chests.chests.length - 1)).body.error, "locked");
	});

	test("다음 날(서버 날짜)이 되면 진행 · 받은 것이 처음으로", async () => {
		const { token } = await h.login();
		await pull(token, "part", 1);
		h.clock.now = new Date(h.clock.now.getTime() + 86400_000);
		const state = (await h.call("GET", "/v1/state", token)).body.state;
		assert.deepEqual(state.daily.progress, {});
		assert.deepEqual(state.daily.claimed, []);
	});
});

describe("이벤트", () => {
	const claimEvent = (token: string, eventId: string, missionId: string) =>
		h.call("POST", "/v1/event/claim", token, { request_id: requestId(), event_id: eventId, mission_id: missionId });
	const login = (token: string, eventId: string) => h.call("POST", "/v1/event/login", token, { request_id: requestId(), event_id: eventId });

	test("미션 이벤트: 기간 동안 누적 (다음 날에도 이어짐), goal 을 채우면 한 번", async () => {
		const { token } = await h.login();
		await pull(token, "part", 1);
		h.clock.now = new Date(h.clock.now.getTime() + 86400_000);
		const state = (await h.call("GET", "/v1/state", token)).body.state;
		assert.equal(state.events.frost_trial.progress.pull, 1, "다음 날에도 이벤트 진행은 남는다");
		assert.deepEqual(state.daily.progress, {}, "일일 미션은 처음으로");
		assert.equal((await claimEvent(token, "frost_trial", "pulls")).body.error, "not_done");
		assert.equal((await claimEvent(token, "frost_trial", "nope")).status, 404);
	});

	test("이벤트 기간이 아니면 closed — 시작 전 이벤트는 진행도 세지 않는다", async () => {
		const { token } = await h.login();
		await pull(token, "part", 1);
		const state = (await h.call("GET", "/v1/state", token)).body.state;
		assert.equal(state.events.newyear_trial, undefined, "12/28 시작 이벤트는 아직 세지 않음");
		assert.equal((await claimEvent(token, "newyear_trial", "battles")).body.error, "closed");
	});

	test("출석 이벤트: 하루 한 번씩, 표 끝까지 받으면 더 없음 · 뽑기권", async () => {
		const { token } = await h.login();
		const days = h.data.eventLogin.filter((r) => r.event_id === "winter_login").length;
		let last: Record<string, any> = {};
		for (let i = 0; i < days; i++) {
			const res = await login(token, "winter_login");
			assert.equal(res.status, 200, `${i + 1}일째`);
			assert.equal(res.body.day, i + 1);
			assert.equal((await login(token, "winter_login")).body.error, "already", "같은 날 두 번");
			last = res.body;
			h.clock.now = new Date(h.clock.now.getTime() + 86400_000);
		}
		assert.equal((await login(token, "winter_login")).body.error, "already", "끝까지 받으면 더 없음");
		assert.equal(last.state.events.winter_login.login.count, days);
		assert.ok(last.state.gacha.tickets.character >= 3);
	});

	test("미션 이벤트 받기: 전투로 채우면 받고, 두 번은 already", async () => {
		const strict = await harness({ devUnlock: true, data: (d) => (d.eventMissions.find((m) => m.event_id === "frost_trial" && m.id === "win") as Record<string, unknown>).goal = 1 });
		try {
			const { token } = await strict.login();
			const start = await strict.call("POST", "/v1/battle/start", token, { stage_id: "forest_1" });
			strict.clock.now = new Date(strict.clock.now.getTime() + 300_000);
			await strict.call("POST", "/v1/battle/report", token, {
				request_id: requestId(), battle_id: start.body.battle_id, victory: true, survived_sec: 300, kills: 100, gold_earned: 100, circle_ratio: 1,
			});
			const got = await strict.call("POST", "/v1/event/claim", token, { request_id: requestId(), event_id: "frost_trial", mission_id: "win" });
			assert.equal(got.status, 200);
			assert.equal(got.body.gems, 50);
			const again = await strict.call("POST", "/v1/event/claim", token, { request_id: requestId(), event_id: "frost_trial", mission_id: "win" });
			assert.equal(again.body.error, "already");
		} finally {
			await strict.close();
		}
	});
});

describe("우편함", () => {
	const mails = async (token: string) => (await h.call("GET", "/v1/mail", token)).body.mails as Record<string, any>[];
	const claimMail = (token: string, id: number) => h.call("POST", "/v1/mail/claim", token, { request_id: requestId(), mail_id: id });
	const admin = (payload: object, key = "test-admin-key") =>
		h.app.inject({ method: "POST", url: "/v1/admin/mail", headers: { "x-admin-key": key }, payload }).then((r) => ({ status: r.statusCode, body: r.json() }));

	test("새 계정에는 환영 선물 우편 → 받으면 보상, 두 번은 already", async () => {
		const { token, state } = await h.login();
		assert.equal(state.mail_unclaimed, 1);
		const list = await mails(token);
		assert.equal(list.length, 1);
		assert.deepEqual(list[0].title, { key: "mail.welcome.title" });
		const got = await claimMail(token, list[0].id);
		assert.equal(got.status, 200);
		const welcome = h.data.balance.mail as { welcome: { coins: number; gems: number } };
		assert.equal(got.body.state.wallet.coins, welcome.welcome.coins);
		assert.equal(got.body.state.wallet.gems, welcome.welcome.gems);
		assert.equal(got.body.state.gacha.tickets.character, 1);
		assert.equal(got.body.state.mail_unclaimed, 0);
		assert.equal((await claimMail(token, list[0].id)).body.error, "already");
		assert.equal((await mails(token))[0].claimed, true, "받은 우편은 며칠 더 보인다");
	});

	test("남의 우편은 not_found, 기한이 지나면 목록에서 빠지고 받을 수 없다", async () => {
		const a = await h.login();
		const b = await h.login();
		const bMail = (await mails(b.token))[0];
		assert.equal((await claimMail(a.token, bMail.id)).body.error, "not_found");
		const saved = h.clock.now;
		h.clock.now = new Date(saved.getTime() + 31 * 86400_000);
		assert.equal((await mails(b.token)).length, 0);
		assert.equal((await claimMail(b.token, bMail.id)).body.error, "expired");
		h.clock.now = saved;
	});

	test("운영자: 열쇠가 맞아야, 한 사람 · 모두에게 (모두에게는 우편함을 열 때 받아 간다) · 모두 받기", async () => {
		const { token, playerId } = await h.login();
		assert.equal((await admin({ to: playerId, title: { ko: "x" }, body: { ko: "x" } }, "wrong")).status, 401);
		const one = await admin({ to: playerId, title: { ko: "점검 보상", en: "Maintenance" }, body: { ko: "고마워요" }, gems: 100 });
		assert.equal(one.status, 200);
		const all = await admin({ to: "all", title: { ko: "모두에게" }, body: { ko: "선물" }, coins: 777, tickets: "part:2" });
		assert.ok(all.body.broadcast_id > 0);
		const later = await h.login();
		const list = await mails(token);
		assert.equal(list.length, 3, "환영 · 한 사람 · 모두에게");
		assert.deepEqual(list.find((m) => m.coins === 777)?.title, { ko: "모두에게" });
		const before = (await h.call("GET", "/v1/state", token)).body.state.wallet;
		const got = await h.call("POST", "/v1/mail/claim_all", token, { request_id: requestId() });
		assert.equal(got.body.count, 3);
		assert.equal(got.body.state.wallet.gems, before.gems + 100 + 100);
		assert.equal(got.body.state.mail_unclaimed, 0);
		assert.equal((await mails(later.token)).filter((m) => m.coins === 777).length, 1, "모두에게 보낸 우편은 나중에 온 사람도 한 번");
		assert.equal((await admin({ to: "all", title: {}, body: { ko: "x" } })).status, 400, "글이 없으면 400");
		assert.equal((await admin({ to: playerId, title: { ko: "x" }, body: { ko: "x" }, items: "character:nobody" })).status, 400, "없는 물건은 보내기 전에 거절");
		assert.equal((await admin({ to: playerId, title: { ko: "x" }, body: { ko: "x" }, tickets: "dragon:3" })).status, 400, "없는 뽑기 종류도 거절");
		assert.equal((await admin({ to: playerId, title: { ko: "x" }, body: { ko: "x" }, tickets: "character3" })).status, 400, "모양이 틀린 뽑기권도 거절");
	});

	test("운영자 열쇠가 없는 서버는 운영자 API 가 없다", async () => {
		const res = await h.app.inject({ method: "POST", url: "/v1/admin/mail", headers: {}, payload: {} });
		assert.ok([401, 404].includes(res.statusCode));
	});
});

describe("친구 초대", () => {
	const info = async (token: string) => (await h.call("GET", "/v1/invite", token)).body;
	const redeem = (token: string, code: string) => h.call("POST", "/v1/invite/redeem", token, { request_id: requestId(), code });

	test("코드는 한 번 만들면 그대로 · 헷갈리는 글자 없음", async () => {
		const { token } = await h.login();
		const a = await info(token);
		const b = await info(token);
		assert.equal(a.code, b.code);
		assert.match(a.code, /^[A-HJ-NP-Z2-9]{8}$/);
		assert.equal(a.can_redeem, true);
		assert.equal(a.friends, 0);
	});

	const clear = async (token: string, stage = "forest_1") => {
		const run = await h.call("POST", "/v1/battle/start", token, { stage_id: stage });
		h.clock.now = new Date(h.clock.now.getTime() + 300_000);
		const done = await report(token, run.body.battle_id, { victory: true, survived_sec: 300 });
		assert.equal(done.status, 200);
		return done.body;
	};

	test("등록만 하면 아무 보상도 없고, 첫 스테이지를 깨면 두 사람 모두 우편 · 누적 1명 단계 우편 (한 번만) · 다시는 already · 자기 코드는 self", async () => {
		const inviter = await h.login();
		await h.call("PUT", "/v1/profile", inviter.token, { nickname: "초대왕" });
		const code = (await info(inviter.token)).code;
		assert.equal((await redeem(inviter.token, code)).body.error, "self");
		const friend = await h.login();
		await h.call("PUT", "/v1/profile", friend.token, { nickname: "새친구" });
		const waiting = (await h.call("GET", "/v1/state", friend.token)).body.state.mail_unclaimed;
		const ok = await redeem(friend.token, code.toLowerCase());
		assert.equal(ok.status, 200);
		assert.equal(ok.body.inviter, "초대왕");
		assert.equal(ok.body.paid, false);
		assert.equal(ok.body.state.mail_unclaimed, waiting, "깨기 전에는 우편이 없다");
		assert.equal((await redeem(friend.token, code)).body.error, "already");
		const before = await info(inviter.token);
		assert.deepEqual([before.friends, before.list[0].nickname, before.list[0].cleared, before.milestones[0].sent], [0, "새친구", false, false]);
		assert.equal((await info(friend.token)).paid, false);
		const first = await clear(friend.token);
		assert.equal(first.first_clear, true);
		const mailed = (await h.call("GET", "/v1/mail", friend.token)).body.mails as Record<string, any>[];
		assert.deepEqual(mailed.filter((m) => m.kind === "invite").map((m) => [m.title.key, m.body.args[0], m.gems]), [["mail.invitee.title", "초대왕", 300]]);
		await clear(friend.token);
		await clear(friend.token, "forest_2");
		assert.equal((await info(friend.token)).paid, true);
		const mine = await info(inviter.token);
		assert.equal(mine.friends, 1);
		assert.equal(mine.list[0].cleared, true);
		assert.equal(mine.milestones[0].sent, true);
		const box = (await h.call("GET", "/v1/mail", inviter.token)).body.mails as Record<string, any>[];
		const kinds = box.map((m) => m.title.key);
		assert.deepEqual(kinds.filter((k) => String(k).startsWith("mail.inviter") || String(k).startsWith("mail.milestone")).sort(), ["mail.inviter.title", "mail.milestone.title"]);
		assert.equal(box.find((m) => m.title.key === "mail.inviter.title")?.body.args[0], "새친구");
	});

	test("이미 첫 스테이지를 깬 사람은 등록하자마자 두 사람 모두 받는다", async () => {
		const inviter = await h.login();
		const code = (await info(inviter.token)).code;
		const friend = await h.login();
		await clear(friend.token);
		const ok = await redeem(friend.token, code);
		assert.equal(ok.body.paid, true);
		assert.equal((await info(inviter.token)).friends, 1);
		const box = (await h.call("GET", "/v1/mail", friend.token)).body.mails as Record<string, any>[];
		assert.equal(box.filter((m) => m.title.key === "mail.invitee.title").length, 1);
	});

	test("없는 코드 not_found · 가입 30일이 지나면 expired · 지우고 다시 만든 같은 기기는 device_used", async () => {
		const inviter = await h.login();
		const code = (await info(inviter.token)).code;
		const late = await h.login();
		assert.equal((await redeem(late.token, "ZZZZZZZZ")).body.error, "not_found");
		const saved = h.clock.now;
		h.clock.now = new Date(saved.getTime() + 31 * 86400_000);
		assert.equal((await redeem(late.token, code)).body.error, "expired");
		assert.equal((await info(late.token)).can_redeem, false);
		h.clock.now = saved;
		const device = "device-farm-0000000001";
		const first = await h.login(device);
		assert.equal((await redeem(first.token, code)).status, 200);
		await h.call("DELETE", "/v1/account", first.token, { confirm: "DELETE" });
		const again = await h.login(device);
		assert.equal((await redeem(again.token, code)).body.error, "device_used");
	});
});

describe("무한 모드", () => {
	const start = (token: string) => h.call("POST", "/v1/battle/start", token, { mode: "endless" });

	test("1-10 을 깨기 전에는 locked, 개발 서버는 열림", async () => {
		const { token } = await h.login();
		assert.equal((await start(token)).body.error, "locked");
		const dev = await harness({ devUnlock: true });
		try {
			const d = await dev.login();
			assert.equal((await dev.call("POST", "/v1/battle/start", d.token, { mode: "endless" })).status, 200);
		} finally {
			await dev.close();
		}
	});

	test("5분을 넘는 보고도 받고, 승리는 없고, 기록 · 역대 랭킹 · 이야기 최고와 따로", async () => {
		const dev = await harness({ devUnlock: true });
		try {
			const { token } = await dev.login();
			const run = await dev.call("POST", "/v1/battle/start", token, { mode: "endless" });
			dev.clock.now = new Date(dev.clock.now.getTime() + 700_000);
			const cheat = await dev.call("POST", "/v1/battle/report", token, {
				request_id: requestId(), battle_id: run.body.battle_id, victory: true, survived_sec: 690, kills: 900, gold_earned: 900, circle_ratio: 0,
			});
			assert.equal(cheat.body.error, "implausible", "무한 모드에는 승리가 없다");
			const ok = await dev.call("POST", "/v1/battle/report", token, {
				request_id: requestId(), battle_id: run.body.battle_id, victory: false, survived_sec: 690, kills: 900, gold_earned: 900, circle_ratio: 0,
			});
			assert.equal(ok.status, 200);
			assert.equal(ok.body.ring, 12);
			assert.equal(ok.body.new_record, true);
			assert.deepEqual(ok.body.state.endless, { best_sec: 690, best_ring: 12, plays: 1 });
			assert.equal(ok.body.state.stats.best_sec, 0, "이야기 '가장 오래 버틴 시간' 에는 섞지 않는다");
			const board = await dev.call("GET", "/v1/ranking?board=endless_best", token);
			assert.equal(board.body.me.score, 690);
			const fast = await dev.call("POST", "/v1/battle/start", token, { mode: "endless" });
			dev.clock.now = new Date(dev.clock.now.getTime() + 60_000);
			const tooFast = await dev.call("POST", "/v1/battle/report", token, {
				request_id: requestId(), battle_id: fast.body.battle_id, victory: false, survived_sec: 1200, kills: 10, gold_earned: 10, circle_ratio: 0,
			});
			assert.equal(tooFast.body.error, "implausible", "실제로 흐른 시간보다 오래 버틸 수 없다");
		} finally {
			await dev.close();
		}
	});
});

