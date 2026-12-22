// tools/verify/server_e2e.py 전용. 일반 검사와 별도인 메모리 DB에 1-10 완료 계정을 준비한다.
// 실제 시작·보고·검증 경로를 그대로 쓰고 입장 승인 직후 서버 시계만 진행한다.
import { harness } from "./helpers.ts";

const raid = await harness();
// 검사 시각이 한국 자정 직전이어도 테스트용 가속으로 날짜가 바뀌지 않는다.
const koreaDay = new Date(Date.now() + 9 * 3600_000).toISOString().slice(0, 10);
raid.clock.now = new Date(koreaDay + "T03:00:00Z");
raid.app.addHook("onResponse", async (req, reply) => {
	if (req.url === "/v1/battle/start" && reply.statusCode === 200) {
		raid.clock.now = new Date(raid.clock.now.getTime() + 90_000);
	}
});
const { playerId } = await raid.login("raid-e2e-device-local");
await raid.db.query("INSERT INTO story_stars (player_id, stage_id, stars) VALUES ($1, 'forest_10', 1)", [playerId]);
await raid.app.listen({ port: Number(process.env.RAID_E2E_PORT), host: "127.0.0.1" });
