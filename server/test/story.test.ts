// 실제 생성된 장·스테이지 표로 처음부터 2장 끝까지 일반 계정의 전투 시작과 정산을 확인한다.
import assert from "node:assert/strict";
import { test } from "node:test";
import { harness, requestId } from "./helpers.ts";

test("1-10에서 2-1 해금, 첫 클리어·별 상자는 장별 한 번, 2-10까지 진행 후 3장 대기", async (t) => {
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
	for (const chapter of ["forest", "pass"]) {
		assert.equal((await chest(chapter)).body.error, "locked");
		for (let i = 1; i <= 10; i++) {
			const stage = `${chapter}_${i}`;
			const next = i < 10 ? `${chapter}_${i + 1}` : chapter === "forest" ? "pass_1" : "";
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
