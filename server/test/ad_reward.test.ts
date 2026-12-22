// 결과 화면의 광고 보상 배수 (ad_reward.ts): 결과에 제안 · 잭팟 · 한 판에 한 번 · 같은 요청 다시 보내기 · 하루 수 · 잭팟 하루 수 · 남의 판 · 결과 전
import assert from "node:assert/strict";
import { after, before, describe, test } from "node:test";
import { offerMult } from "../src/ad_reward.ts";
import { harness, requestId, type Harness } from "./helpers.ts";

let h: Harness;
const cfg = () => h.data.balance.ad_reward as Record<string, number>;

before(async () => {
	h = await harness();
});

after(async () => {
	await h.close();
});

/** 무한 모드가 아닌 자유 전투(스테이지 없음)를 한 판 하고 결과를 보낸다 → 응답 본문 */
async function play(token: string, gold: number, roll = 0.5): Promise<Record<string, any>> {
	const start = await h.call("POST", "/v1/battle/start", token, { mode: "story", stage_id: "" });
	assert.equal(start.status, 200, JSON.stringify(start.body));
	h.clock.now = new Date(h.clock.now.getTime() + 120_000);
	h.randoms.push(roll);
	const res = await h.call("POST", "/v1/battle/report", token, {
		request_id: requestId(), battle_id: start.body.battle_id, victory: false, survived_sec: 120, kills: 40, gold_earned: gold, circle_ratio: 0,
	});
	assert.equal(res.status, 200, JSON.stringify(res.body));
	return res.body;
}

const claim = (token: string, battleId: string, id = requestId()) => h.call("POST", "/v1/battle/ad_bonus", token, { request_id: id, battle_id: battleId });

describe("광고 보상 규칙 (게임 ad_reward_rules.gd offer_mult 와 같은 예)", () => {
	test("적게 번 판 · 하루 다 씀 = 제안 없음, 잭팟은 확률 안 · 잭팟 하루 수 안에서만", () => {
		const c = cfg();
		assert.equal(offerMult(h.data, 0, 0, 0, 0.5), 0);
		assert.equal(offerMult(h.data, c.min_base - 1, 0, 0, 0.5), 0);
		assert.equal(offerMult(h.data, c.min_base, 0, 0, 0.99), c.mult);
		assert.equal(offerMult(h.data, 500, c.daily_limit, 0, 0), 0);
		assert.equal(offerMult(h.data, 500, 0, 0, c.jackpot_chance / 2), c.jackpot_mult);
		assert.equal(offerMult(h.data, 500, 0, c.jackpot_daily_limit, 0), c.mult);
	});
});

describe("광고 보상 받기", () => {
	test("결과에 제안 → 광고 뒤 한 번만 base × (mult - 1), 같은 request_id 는 처음 응답 그대로", async () => {
		const { token } = await h.login();
		const report = await play(token, 300);
		assert.deepEqual(report.ad_offer, { id: report.ad_offer.id, base: 300, mult: cfg().mult });
		const coins = Number(report.state.wallet.coins);
		const id = requestId();
		const first = await claim(token, report.ad_offer.id, id);
		assert.equal(first.status, 200, JSON.stringify(first.body));
		assert.equal(first.body.bonus, 300 * (cfg().mult - 1));
		assert.equal(first.body.state.wallet.coins, coins + first.body.bonus);
		const again = await claim(token, report.ad_offer.id, id);
		assert.equal(again.body.replayed, true);
		assert.equal(again.body.bonus, first.body.bonus);
		const other = await claim(token, report.ad_offer.id);
		assert.equal(other.status, 409);
		assert.equal(other.body.error, "claimed");
		const state = await h.call("GET", "/v1/state", token);
		assert.equal(state.body.state.wallet.coins, coins + first.body.bonus, "두 번 주지 않음");
	});

	test("잭팟: 결과를 적을 때 서버가 정한 배수 (게임이 고르지 않는다)", async () => {
		const { token } = await h.login();
		const report = await play(token, 200, cfg().jackpot_chance / 2);
		assert.equal(report.ad_offer.mult, cfg().jackpot_mult);
		const got = await claim(token, report.ad_offer.id);
		assert.equal(got.body.bonus, 200 * (cfg().jackpot_mult - 1));
		assert.equal(got.body.mult, cfg().jackpot_mult);
	});

	test("하루 수를 다 쓰면 제안이 없고, 잭팟 하루 수를 다 쓰면 잭팟이 나오지 않는다 · 날이 바뀌면 다시", async () => {
		const { token } = await h.login();
		const c = cfg();
		for (let i = 0; i < c.daily_limit; i++) {
			const roll = i < c.jackpot_daily_limit ? 0 : 0.99;
			const report = await play(token, 100, roll);
			assert.equal(report.ad_offer.mult, roll === 0 ? c.jackpot_mult : c.mult, `${i}번째`);
			assert.equal((await claim(token, report.ad_offer.id)).status, 200);
		}
		const capped = await play(token, 100, 0);
		assert.equal(capped.ad_offer, undefined, "하루 수를 다 씀");
		h.clock.now = new Date(h.clock.now.getTime() + 86400_000);
		const fresh = await play(token, 100, 0);
		assert.equal(fresh.ad_offer.mult, c.jackpot_mult, "다음 날");
	});

	test("두 판의 제안을 쌓아 두어도 하루 수를 넘겨 받지 못한다", async () => {
		const { token } = await h.login();
		const c = cfg();
		const offers: string[] = [];
		for (let i = 0; i < c.daily_limit + 1; i++) offers.push((await play(token, 100, 0.99)).ad_offer.id);
		for (let i = 0; i < c.daily_limit; i++) assert.equal((await claim(token, offers[i])).status, 200);
		const over = await claim(token, offers[c.daily_limit]);
		assert.equal(over.status, 409);
		assert.equal(over.body.error, "limit");
	});

	test("적게 번 판은 제안 없음 · 남의 판 · 결과 전 · 모양이 틀린 id", async () => {
		const { token } = await h.login();
		const poor = await play(token, cfg().min_base - 1);
		assert.equal(poor.ad_offer, undefined);
		assert.equal((await claim(token, "00000000-0000-4000-8000-000000000000")).body.error, "not_found");
		const mine = await play(token, 100);
		const stranger = await h.login();
		assert.equal((await claim(stranger.token, mine.ad_offer.id)).body.error, "not_found");
		const open = await h.call("POST", "/v1/battle/start", token, { mode: "story", stage_id: "" });
		assert.equal((await claim(token, open.body.battle_id)).body.error, "not_reported");
		assert.equal((await claim(token, "not-a-battle")).status, 400);
	});

	test("ad_reward.enabled = false 면 서버도 제안하지 않는다", async () => {
		const off = await harness({ data: (d) => ((d.balance.ad_reward as Record<string, unknown>).enabled = false) });
		try {
			const { token } = await off.login();
			const start = await off.call("POST", "/v1/battle/start", token, { mode: "story", stage_id: "" });
			off.clock.now = new Date(off.clock.now.getTime() + 120_000);
			const res = await off.call("POST", "/v1/battle/report", token, {
				request_id: requestId(), battle_id: start.body.battle_id, victory: false, survived_sec: 120, kills: 40, gold_earned: 500, circle_ratio: 0,
			});
			assert.equal(res.status, 200);
			assert.equal(res.body.ad_offer, undefined);
		} finally {
			await off.close();
		}
	});
});
