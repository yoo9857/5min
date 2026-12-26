// 실제 생성된 장·스테이지 표로 처음부터 2장 끝까지 일반 계정의 전투 시작과 정산을 확인한다.
import assert from "node:assert/strict";
import { test } from "node:test";
import { harness, requestId } from "./helpers.ts";

test("1-10에서 2-1 해금, 첫 클리어·별 상자는 장별 한 번, 3-10까지 진행 후 4장 대기", async (t) => {
	const h = await harness();
	t.after(() => h.close());
	const { token, state } = await h.login();
	const start = (stage_id: string) => h.call("POST", "/v1/battle/start", token, { mode: "story", stage_id });
	const chest = (chapter_id: string) => h.call("POST", "/v1/story/chest", token, { request_id: requestId(), chapter_id, index: 0 });
	const duration = Number(h.data.balance.battle_duration_sec);
	const win = async (stage: string) => {
		const battle = await start(stage);
		assert.equal(battle.status, 200, stage);
		h.clock.now = new Date(h.clock.now.getTime() + duration * 1000);
		const result = await h.call("POST", "/v1/battle/report", token, {
			request_id: requestId(), battle_id: battle.body.battle_id, victory: true, survived_sec: duration,
			kills: 300, gold_earned: 0, circle_ratio: 1,
		});
		assert.equal(result.status, 200, stage);
		return result.body;
	};

	let coins = Number(state.wallet.coins);
	const chapters = ["forest", "pass", "isle"];
	for (const [order, chapter] of chapters.entries()) {
		assert.equal((await chest(chapter)).body.error, "locked");
		for (let i = 1; i <= 10; i++) {
			const stage = `${chapter}_${i}`;
			const next = i < 10 ? `${chapter}_${i + 1}` : order + 1 < chapters.length ? `${chapters[order + 1]}_1` : "";
			if (next) assert.equal((await start(next)).body.error, "locked", next);
			const clear = await win(stage);
			assert.equal(clear.next, next);
			assert.equal(clear.first_clear, true);
			assert.equal(clear.reward, Number(h.data.stages[stage].reward));
			assert.equal(clear.state.story.stars[stage], 3);
			coins += clear.reward;
			assert.equal(clear.state.wallet.coins, coins);
			if (stage === "forest_10" || stage === "pass_1") {
				const replay = await win(stage);
				assert.equal(replay.first_clear, false);
				assert.equal(replay.reward, 0);
				assert.equal(replay.next, "");
				assert.equal(replay.state.wallet.coins, coins);
			}
		}
		const claim = await chest(chapter);
		assert.equal(claim.status, 200);
		assert.ok(claim.body.coins > 0);
		coins += claim.body.coins;
		assert.equal(claim.body.state.wallet.coins, coins);
		assert.equal((await chest(chapter)).body.error, "sold_out");
	}
	assert.equal((await start("castle_1")).body.error, "bad_request");
	assert.equal((await chest("castle")).body.error, "locked");
});

test("1-2 첫 클리어 축하 선물은 우편 한 통, 다시 깨도 한 번 · 합치면 두 계정이 받은 같은 선물은 하나만", async (t) => {
	const h = await harness({ allowTestLogin: true });
	t.after(() => h.close());
	const duration = Number(h.data.balance.battle_duration_sec);
	const win = async (token: string, stage_id: string) => {
		const battle = await h.call("POST", "/v1/battle/start", token, { mode: "story", stage_id });
		assert.equal(battle.status, 200, stage_id);
		h.clock.now = new Date(h.clock.now.getTime() + duration * 1000);
		const r = await h.call("POST", "/v1/battle/report", token, {
			request_id: requestId(), battle_id: battle.body.battle_id, victory: true, survived_sec: duration,
			kills: 300, gold_earned: 0, circle_ratio: 1,
		});
		assert.equal(r.status, 200, stage_id);
		return r.body;
	};
	const gifts = async (token: string) =>
		((await h.call("GET", "/v1/mail", token)).body.mails as { id: number; kind: string; title: unknown; coins: number; gems: number; tickets: string; claimed: boolean }[]).filter(
			(m) => m.kind === "clear",
		);
	const link = async (token: string, device_id: string) => {
		const nonce = (await h.call("POST", "/v1/account/nonce", token)).body.nonce;
		return h.call("POST", "/v1/account/link", token, { provider: "test", token: `test.clear-gift.${nonce}`, device_id });
	};

	const main = await h.login("clear-gift-main-device");
	const unread = Number((await win(main.token, "forest_1")).state.mail_unclaimed);
	assert.equal((await gifts(main.token)).length, 0);
	const clear = await win(main.token, "forest_2");
	assert.equal(clear.state.mail_unclaimed, unread + 1, "결과 응답에 바로 빨간 점");
	const [gift] = await gifts(main.token);
	assert.deepEqual(gift.title, { key: "mail.clear.title", args: ["1-2"] });
	assert.deepEqual([gift.coins, gift.gems, gift.tickets], [1000, 500, "character:1"]);
	await win(main.token, "forest_2");
	assert.equal((await gifts(main.token)).length, 1);
	const wallet = clear.state.wallet;
	const claim = await h.call("POST", "/v1/mail/claim", main.token, { request_id: requestId(), mail_id: gift.id });
	assert.equal(claim.status, 200);
	assert.deepEqual([claim.body.state.wallet.coins - wallet.coins, claim.body.state.wallet.gems - wallet.gems], [1000, 500]);
	assert.equal((await link(main.token, "clear-gift-main-device")).status, 200);

	const guest = await h.login("clear-gift-guest-device");
	await win(guest.token, "forest_1");
	await win(guest.token, "forest_2");
	assert.equal((await gifts(guest.token)).length, 1);
	const conflict = await link(guest.token, "clear-gift-guest-device");
	const merged = await h.call("POST", "/v1/account/resolve", guest.token, { ticket: conflict.body.ticket, choice: "merge" });
	assert.equal(merged.body.result, "merged", JSON.stringify(merged.body));
	const left = await gifts(merged.body.token);
	assert.deepEqual(left.map((m) => m.claimed), [true]);
});
