// 결과 화면의 광고 보상 배수 (docs/ADS.md · balance ad_reward). 게임 쪽 같은 규칙: game/net/ad_reward_rules.gd — 둘을 함께 고친다.
//   전투 결과(/v1/battle/report)를 적을 때 offerAdBonus 가 제안 { id = battle_id, base, mult } 를 그 판 줄에 적고 응답의 ad_offer 로 준다.
//   POST /v1/battle/ad_bonus { request_id, battle_id } → { bonus, mult }: 광고를 끝까지 본 뒤 그 판에 한 번 base × (mult - 1) 코인.
//     409 claimed = 이미 받음 · 제안 없음, 409 limit = 오늘(서버 날짜) 다 받음, 409 not_reported = 결과보다 먼저 옴, 404 not_found
// 보여 준 제안은 그대로 지킨다 (잭팟 하루 수는 제안을 만들 때 막는다). 광고를 정말 봤는지는 아직 게임의 말을 믿는다 —
// 실제 광고 SDK 를 붙이면 광고 네트워크의 서버 확인(AdMob SSV) 콜백을 받아 확인한다 (docs/ADS.md "출시 전에").
import type { FastifyInstance, FastifyReply, FastifyRequest } from "fastify";
import type { Queryable } from "./db.ts";
import { ApiError } from "./errors.ts";
import { bal, type GameData, type Row } from "./gamedata.ts";
import { addCurrency } from "./state.ts";
import { text } from "./util.ts";

type Mutate = (req: FastifyRequest, reply: FastifyReply, op: string, run: (q: Queryable, who: { playerId: string }, b: Row) => Promise<Row>) => Promise<FastifyReply>;

const BATTLE_ID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

export interface AdOffer {
	id: string;
	base: number;
	mult: number;
}

export interface AdRewardContext {
	data: GameData;
	now: () => Date;
	serverDay: (now: Date) => string;
	mutate: Mutate;
}

const cfg = (data: GameData, key: string, fallback: number | boolean) => bal(data, `ad_reward.${key}`, fallback);

/** 제안 배수: 0 = 제안 없음. used · jackpots = 오늘 이미 받은 수 · 그중 잭팟 수, roll = [0, 1) 난수 (ad_reward_rules.gd offer_mult) */
export function offerMult(data: GameData, base: number, used: number, jackpots: number, roll: number): number {
	if (!cfg(data, "enabled", false) || base <= 0 || base < Number(cfg(data, "min_base", 1))) return 0;
	if (used >= Number(cfg(data, "daily_limit", 0))) return 0;
	if (jackpots < Number(cfg(data, "jackpot_daily_limit", 0)) && roll < Number(cfg(data, "jackpot_chance", 0))) return Number(cfg(data, "jackpot_mult", 3));
	return Number(cfg(data, "mult", 2));
}

async function usedToday(q: Queryable, data: GameData, playerId: string, day: string): Promise<{ used: number; jackpots: number }> {
	const row = (
		await q.query<{ used: number; jackpots: number }>(
			"SELECT count(*)::int AS used, count(*) FILTER (WHERE ad_mult > $3)::int AS jackpots FROM battles WHERE player_id = $1 AND ad_day = $2",
			[playerId, day, Number(cfg(data, "mult", 2))],
		)
	).rows[0];
	return { used: Number(row?.used ?? 0), jackpots: Number(row?.jackpots ?? 0) };
}

/** 결과를 적은 판에 광고 보상 제안을 단다 (같은 트랜잭션). null = 제안 없음 */
export async function offerAdBonus(q: Queryable, data: GameData, playerId: string, battleId: string, base: number, day: string, roll: number): Promise<AdOffer | null> {
	const { used, jackpots } = await usedToday(q, data, playerId, day);
	const mult = offerMult(data, Math.floor(base), used, jackpots, roll);
	if (mult === 0) return null;
	await q.query("UPDATE battles SET ad_base = $2, ad_mult = $3 WHERE id = $1 AND player_id = $4", [battleId, Math.floor(base), mult, playerId]);
	return { id: battleId, base: Math.floor(base), mult };
}

export function registerAdReward(app: FastifyInstance, ctx: AdRewardContext): void {
	const { data, now, serverDay, mutate } = ctx;
	app.post("/v1/battle/ad_bonus", (req, reply) =>
		mutate(req, reply, "battle.ad_bonus", async (q, who, b) => {
			const battleId = text(b, "battle_id", BATTLE_ID);
			const battle = (
				await q.query<{ reported_at: Date | null; ad_base: number; ad_mult: number; ad_claimed_at: Date | null }>(
					"SELECT reported_at, ad_base, ad_mult, ad_claimed_at FROM battles WHERE id = $1 AND player_id = $2 FOR UPDATE",
					[battleId, who.playerId],
				)
			).rows[0];
			if (battle === undefined) throw new ApiError(404, "not_found");
			if (battle.reported_at === null) throw new ApiError(409, "not_reported");
			if (battle.ad_claimed_at !== null || Number(battle.ad_mult) < 2) throw new ApiError(409, "claimed");
			const day = serverDay(now());
			if ((await usedToday(q, data, who.playerId, day)).used >= Number(cfg(data, "daily_limit", 0))) throw new ApiError(409, "limit");
			const mult = Number(battle.ad_mult);
			const bonus = Number(battle.ad_base) * (mult - 1);
			await q.query("UPDATE battles SET ad_claimed_at = $2, ad_day = $3 WHERE id = $1", [battleId, now(), day]);
			await addCurrency(q, who.playerId, bonus, 0, "ad_bonus", battleId);
			return { bonus, mult };
		}),
	);
}
