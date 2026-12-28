// 계정 합치기 (docs/SERVER.md "계정 · 합치기"): 게스트의 진행을 본 계정에 붓고 게스트를 지운다. 항상 트랜잭션 안의 q 로, 두 계정을 잠근 뒤에.
// 규칙 (표마다):
//   더함    — 지갑(코인 · 보석 · 용의 발톱 · 비늘, 장부도 옮김) · 뽑기권 · 통계(판 · 승 · 처치 · 골드) · 무한 모드 판 수 · 보유 수(겹치면 중복이 늘어 강화 재료)
//   높은 쪽 — 강화 · 오로라 단계(낮은 쪽에 쓴 중복 · 발톱 · 비늘은 돌려받음) · 뽑기 천장 · 이야기 별 · 최고 기록 · 랭킹 점수
//   합침    — 별 상자 받은 기록 · 상점 혜택 · 현금 구매 기록(5년 보관도 이어짐) · 초대 관계 · 기기 · 로그인 (Apple 계정 + Google 계정)
//   옮김    — 안 받은 우편 (환영 선물 · 본 계정이 이미 가진 전체 우편은 빼고)
//   본 계정 것 — 출석 · 일일 미션 · 이벤트 · 하루 무료 뽑기 (하루 보상을 두 번 받지 않게) · 닉네임 · 장착 · 초대 코드 (비어 있으면 게스트 것)
import type { Queryable } from "./db.ts";
import { ApiError } from "./errors.ts";
import type { GameData } from "./gamedata.ts";
import { payInvite } from "./invites.ts";
import * as auraRule from "./rules/aura.ts";
import * as enhance from "./rules/enhance.ts";

export interface AccountFacts {
	/** Apple · Google 도 인계 코드도 없다 = 이 기기를 잃으면 다시 찾을 수 없는 계정 */
	guest: boolean;
	/** 한 판도 안 했고 뽑거나 사지도 않았다 (새로 깐 앱) — 묻지 않고 버린다 */
	empty: boolean;
	/** 현금 결제가 있다 — 버릴 수 없다 (늘 합친다) */
	paid: boolean;
}

/** '합칠까요?' 창에 보이는 계정 요약 */
export interface AccountSummary {
	nickname: string;
	stars: number;
	heroes: number;
	coins: number;
	gems: number;
	claws: number;
	scales: number;
	plays: number;
	paid: boolean;
	created_at: string;
	last_seen: string;
}

export async function accountFacts(q: Queryable, playerId: string): Promise<AccountFacts> {
	const row = (
		await q.query<{ ids: number; code: number; paid: number; bought: number; inv: number; plays: number }>(
			`SELECT (SELECT count(*)::int FROM identities WHERE player_id = $1) AS ids,
			        (SELECT count(*)::int FROM transfer_codes WHERE player_id = $1) AS code,
			        (SELECT count(*)::int FROM purchases WHERE player_id = $1 AND pay = 'krw') AS paid,
			        (SELECT count(*)::int FROM purchases WHERE player_id = $1) AS bought,
			        (SELECT count(*)::int FROM inventory WHERE player_id = $1) AS inv,
			        (COALESCE((SELECT plays FROM stats WHERE player_id = $1), 0)
			         + COALESCE((SELECT sum(plays) FROM raid_records WHERE player_id = $1), 0))::int AS plays`,
			[playerId],
		)
	).rows[0];
	return {
		guest: Number(row.ids) === 0 && Number(row.code) === 0,
		empty: Number(row.plays) === 0 && Number(row.bought) === 0 && Number(row.inv) === 0,
		paid: Number(row.paid) > 0,
	};
}

export async function accountSummary(q: Queryable, playerId: string): Promise<AccountSummary> {
	const row = (
		await q.query<{ nickname: string; created_at: Date; last_seen: string; coins: number; gems: number; claws: number; scales: number; plays: number; stars: number; heroes: number; paid: number }>(
			`SELECT p.nickname, p.created_at, p.last_seen, COALESCE(w.coins, 0) AS coins, COALESCE(w.gems, 0) AS gems, COALESCE(w.claws, 0) AS claws, COALESCE(w.scales, 0) AS scales,
			        COALESCE(s.plays, 0)::int AS plays,
			        (SELECT COALESCE(sum(stars), 0)::int FROM story_stars WHERE player_id = p.id) AS stars,
			        (SELECT count(*)::int FROM inventory WHERE player_id = p.id AND pool = 'character' AND count > 0) AS heroes,
			        (SELECT count(*)::int FROM purchases WHERE player_id = p.id AND pay = 'krw') AS paid
			 FROM players p LEFT JOIN wallets w ON w.player_id = p.id LEFT JOIN stats s ON s.player_id = p.id WHERE p.id = $1`,
			[playerId],
		)
	).rows[0];
	if (row === undefined) throw new ApiError(404, "not_found");
	return {
		nickname: row.nickname,
		stars: Number(row.stars),
		heroes: Number(row.heroes),
		coins: Number(row.coins),
		gems: Number(row.gems),
		claws: Number(row.claws),
		scales: Number(row.scales),
		plays: Number(row.plays),
		paid: Number(row.paid) > 0,
		created_at: new Date(row.created_at).toISOString(),
		last_seen: new Date(row.last_seen).toISOString(),
	};
}

/** 잃을 것이 하나도 없는 계정: empty 이고 지갑 · 뽑기권 · 별 · 쿠폰 · 안 받은 개인 우편도 없다 → 로그인만 옮기고 묻지 않고 지워도 된다 */
export async function isBlank(q: Queryable, playerId: string, now: Date): Promise<boolean> {
	if (!(await accountFacts(q, playerId)).empty) return false;
	const row = (
		await q.query<{ kept: boolean }>(
			`SELECT EXISTS (SELECT 1 FROM wallets WHERE player_id = $1 AND (coins > 0 OR gems > 0 OR claws > 0 OR scales > 0))
			     OR EXISTS (SELECT 1 FROM gacha_state WHERE player_id = $1 AND tickets > 0)
			     OR EXISTS (SELECT 1 FROM story_stars WHERE player_id = $1)
			     OR EXISTS (SELECT 1 FROM coupon_redemptions WHERE player_id = $1)
			     OR EXISTS (SELECT 1 FROM mails WHERE player_id = $1 AND claimed_at IS NULL AND expires_at > $2 AND kind <> 'welcome' AND broadcast_id IS NULL) AS kept`,
			[playerId, now],
		)
	).rows[0];
	return !row.kept;
}

/** 두 계정에 같은 종류의 로그인이 따로 있나 (Google 둘) — 한 계정에 하나뿐이라 하나로 모을 수 없다 */
export async function loginsClash(q: Queryable, a: string, b: string): Promise<boolean> {
	return (await q.query("SELECT 1 FROM identities x JOIN identities y ON y.provider = x.provider WHERE x.player_id = $1 AND y.player_id = $2 LIMIT 1", [a, b])).rows.length > 0;
}

/** 빈 계정(isBlank)의 로그인 · 기기를 다른 계정으로 옮기고 빈 계정을 지운다 */
export async function absorbBlank(q: Queryable, blankId: string, intoId: string): Promise<void> {
	await q.query("UPDATE identities SET player_id = $2 WHERE player_id = $1", [blankId, intoId]);
	await q.query("UPDATE devices SET player_id = $2 WHERE player_id = $1", [blankId, intoId]);
	await q.query("DELETE FROM players WHERE id = $1", [blankId]);
}

/** 두 계정을 늘 같은 순서(id)로 잠근다 — 서로 상대를 기다리며 멈추지 않게 */
export async function lockPlayers(q: Queryable, ids: string[]): Promise<void> {
	const { rows } = await q.query<{ id: string }>("SELECT id FROM players WHERE id = ANY($1::uuid[]) ORDER BY id FOR UPDATE", [ids]);
	if (rows.length !== new Set(ids).size) throw new ApiError(409, "ticket_expired");
}

/** 본 계정이 다음에 합칠 수 있는 때 (지금 되면 null) */
export async function mergeReadyAt(q: Queryable, intoId: string, cooldownDays: number, now: Date): Promise<Date | null> {
	const last = (await q.query<{ at: Date | null }>("SELECT max(created_at) AS at FROM account_merges WHERE into_id = $1", [intoId])).rows[0]?.at;
	if (last === null || last === undefined) return null;
	const ready = new Date(new Date(last).getTime() + cooldownDays * 86400_000);
	return ready.getTime() > now.getTime() ? ready : null;
}

/** 두 계정이 함께 가진 것은 높은 단계만 남는다 → 낮은 쪽에 들어간 용의 발톱 · 비늘 (돌려줄 몫) */
async function dragonRefund(q: Queryable, data: GameData, fromId: string, intoId: string): Promise<{ claws: number; scales: number }> {
	const { rows } = await q.query<{ level: number; aura: number }>(
		`SELECT LEAST(f.level, i.level) AS level, LEAST(f.aura, i.aura) AS aura
		 FROM inventory f JOIN inventory i ON i.player_id = $2 AND i.pool = f.pool AND i.item = f.item WHERE f.player_id = $1`,
		[fromId, intoId],
	);
	const spent = (steps: number, price: (at: number) => number) => Array.from({ length: Number(steps) }, (_, at) => price(at)).reduce((a, b) => a + b, 0);
	return {
		claws: rows.reduce((sum, r) => sum + spent(r.level, (at) => enhance.clawsNeeded(data, at)), 0),
		scales: rows.reduce((sum, r) => sum + spent(r.aura, (at) => auraRule.scales(data, at)), 0),
	};
}

/** fromId 를 intoId(본 계정)에 붓고 fromId 를 지운다. 두 계정은 이미 잠겨 있고, fromId 의 로그인은 intoId 의 것과 겹치지 않아야 한다 (loginsClash) */
export async function mergeInto(q: Queryable, data: GameData, fromId: string, intoId: string, now: Date): Promise<AccountSummary> {
	if (fromId === intoId) throw new ApiError(409, "self");
	const from = await accountSummary(q, fromId);
	const args = [fromId, intoId];
	// 지갑: 더하고, 장부도 본 계정으로 옮긴다 (장부 합 = 지갑이 그대로 맞게). 합친 자리는 돌려준 재료만 적힌 줄로 표시
	const back = await dragonRefund(q, data, fromId, intoId);
	await q.query(
		`UPDATE wallets i SET coins = i.coins + f.coins, gems = i.gems + f.gems, claws = i.claws + f.claws + $4, scales = i.scales + f.scales + $5, updated_at = $3
		 FROM wallets f WHERE i.player_id = $2 AND f.player_id = $1`,
		[...args, now, back.claws, back.scales],
	);
	await q.query("UPDATE ledger SET player_id = $2 WHERE player_id = $1", args);
	await q.query("INSERT INTO ledger (player_id, coins, gems, reason, ref, claws, scales) VALUES ($1, 0, 0, 'merge', $2, $3, $4)", [intoId, fromId, back.claws, back.scales]);
	// 보유: 수는 더하고, 강화 단계는 높은 쪽 (그쪽이 쓴 중복을 남긴다 = 낮은 쪽에 쓴 중복은 돌려받는다)
	await q.query(
		`INSERT INTO inventory (player_id, pool, item, count, level, spent_dupes, aura)
		 SELECT $2, pool, item, count, level, spent_dupes, aura FROM inventory WHERE player_id = $1
		 ON CONFLICT (player_id, pool, item) DO UPDATE SET
		   count = inventory.count + EXCLUDED.count,
		   spent_dupes = CASE WHEN EXCLUDED.level > inventory.level THEN EXCLUDED.spent_dupes ELSE inventory.spent_dupes END,
		   level = GREATEST(inventory.level, EXCLUDED.level),
		   aura = GREATEST(inventory.aura, EXCLUDED.aura)`,
		args,
	);
	// 뽑기: 천장은 높은 쪽 · 뽑기권은 더함 · 오늘 무료는 본 계정 것 (본 계정에 없던 종류는 아직 안 쓴 것으로)
	await q.query(
		`INSERT INTO gacha_state (player_id, pool, pity, free_day, tickets)
		 SELECT $2, pool, pity, '', tickets FROM gacha_state WHERE player_id = $1
		 ON CONFLICT (player_id, pool) DO UPDATE SET pity = GREATEST(gacha_state.pity, EXCLUDED.pity), tickets = gacha_state.tickets + EXCLUDED.tickets`,
		args,
	);
	await q.query(
		`INSERT INTO story_stars (player_id, stage_id, stars, cleared_at)
		 SELECT $2, stage_id, stars, cleared_at FROM story_stars WHERE player_id = $1
		 ON CONFLICT (player_id, stage_id) DO UPDATE SET stars = GREATEST(story_stars.stars, EXCLUDED.stars), cleared_at = LEAST(story_stars.cleared_at, EXCLUDED.cleared_at)`,
		args,
	);
	await q.query(
		`INSERT INTO story_chests (player_id, chapter_id, idx, claimed_at)
		 SELECT $2, chapter_id, idx, claimed_at FROM story_chests WHERE player_id = $1 ON CONFLICT DO NOTHING`,
		args,
	);
	await q.query(
		`UPDATE stats i SET plays = i.plays + f.plays, wins = i.wins + f.wins, best_sec = GREATEST(i.best_sec, f.best_sec),
		   total_kills = i.total_kills + f.total_kills, total_gold = i.total_gold + f.total_gold
		 FROM stats f WHERE i.player_id = $2 AND f.player_id = $1`,
		args,
	);
	await q.query(
		`INSERT INTO endless_records (player_id, best_sec, best_ring, plays, updated_at)
		 SELECT $2, best_sec, best_ring, plays, updated_at FROM endless_records WHERE player_id = $1
		 ON CONFLICT (player_id) DO UPDATE SET best_sec = GREATEST(endless_records.best_sec, EXCLUDED.best_sec),
		   best_ring = GREATEST(endless_records.best_ring, EXCLUDED.best_ring), plays = endless_records.plays + EXCLUDED.plays`,
		args,
	);
	await q.query(
		`INSERT INTO raid_grants (player_id, raid_id, difficulty, period)
		 SELECT $2, raid_id, difficulty, period FROM raid_grants WHERE player_id = $1 ON CONFLICT DO NOTHING`,
		args,
	);
	await q.query(
		`INSERT INTO raid_records (player_id, raid_id, difficulty, rules_version, plays, wins, kills, best_ms, best_ratio)
		 SELECT $2, raid_id, difficulty, rules_version, plays, wins, kills, best_ms, best_ratio FROM raid_records WHERE player_id = $1
		 ON CONFLICT (player_id, raid_id, difficulty, rules_version) DO UPDATE SET
		   plays = raid_records.plays + EXCLUDED.plays, wins = raid_records.wins + EXCLUDED.wins, kills = raid_records.kills + EXCLUDED.kills,
		   best_ms = LEAST(raid_records.best_ms, EXCLUDED.best_ms),
		   best_ratio = CASE WHEN raid_records.best_ms IS NULL OR EXCLUDED.best_ms < raid_records.best_ms THEN EXCLUDED.best_ratio
		                     WHEN EXCLUDED.best_ms = raid_records.best_ms THEN GREATEST(raid_records.best_ratio, EXCLUDED.best_ratio)
		                     ELSE raid_records.best_ratio END`,
		args,
	);
	// 상점: 현금 · 보석 구매 기록을 통째로 (영수증 번호는 그대로 유일), 혜택은 합침
	await q.query("UPDATE purchases SET player_id = $2 WHERE player_id = $1", args);
	await q.query("INSERT INTO perks (player_id, perk, granted_at) SELECT $2, perk, granted_at FROM perks WHERE player_id = $1 ON CONFLICT DO NOTHING", args);
	// 랭킹: 판마다 앞서는 쪽 (점수 → 동점 값, 그 기록의 용사 · 시각째로), 별 합은 이야기를 합친 뒤 다시 센다 (합친 별은 두 계정 어느 쪽보다 많을 수 있다).
	// 운영자가 순위에서 뺀 계정은 합쳐도 빠진 채로 (docs/RANKING.md)
	await q.query(
		`INSERT INTO rankings (board, player_id, score, tiebreak, class_id, updated_at)
		 SELECT board, $2, score, tiebreak, class_id, updated_at FROM rankings WHERE player_id = $1
		 ON CONFLICT (board, player_id) DO UPDATE SET
		   score = EXCLUDED.score, tiebreak = EXCLUDED.tiebreak, class_id = EXCLUDED.class_id, updated_at = EXCLUDED.updated_at
		 WHERE EXCLUDED.score > rankings.score OR (EXCLUDED.score = rankings.score AND EXCLUDED.tiebreak > rankings.tiebreak)`,
		args,
	);
	await q.query("UPDATE players SET rank_hidden = true WHERE id = $2 AND (SELECT rank_hidden FROM players WHERE id = $1)", args);
	const stars = Number((await q.query<{ n: number }>("SELECT COALESCE(sum(stars), 0)::int AS n FROM story_stars WHERE player_id = $1", [intoId])).rows[0].n);
	if (stars > 0) {
		await q.query(
			`INSERT INTO rankings (board, player_id, score, updated_at) VALUES ('stars', $1, $2, $3)
			 ON CONFLICT (board, player_id) DO UPDATE SET score = $2, updated_at = $3 WHERE rankings.score < $2`,
			[intoId, stars, now],
		);
	}
	// 쿠폰: 두 계정이 같은 쿠폰을 등록했으면 게스트의 보상 우편은 옮기지 않는다 (합친 계정도 쿠폰마다 한 번). 등록 기록은 본 계정으로
	await q.query(
		`DELETE FROM mails m USING coupon_redemptions g, coupon_redemptions i
		 WHERE g.player_id = $1 AND i.player_id = $2 AND g.code_key = i.code_key AND m.id = g.mail_id AND m.player_id = $1`,
		args,
	);
	await q.query(
		"INSERT INTO coupon_redemptions (code_key, player_id, mail_id, created_at) SELECT code_key, $2, mail_id, created_at FROM coupon_redemptions WHERE player_id = $1 ON CONFLICT DO NOTHING",
		args,
	);
	// 주간 랭킹 보상: 두 계정이 같은 판(같은 주) 보상을 받았으면 게스트의 보상 우편은 옮기지 않는다 (판 × 주마다 한 번). 정산 기록은 본 계정에 없는 것만
	await q.query(
		`DELETE FROM mails m USING ranking_rewards g, ranking_rewards i
		 WHERE g.player_id = $1 AND i.player_id = $2 AND g.board = i.board AND i.mail_id IS NOT NULL AND m.id = g.mail_id AND m.player_id = $1`,
		args,
	);
	await q.query(
		`INSERT INTO ranking_rewards (board, player_id, kind, week, rank, total, tier, mail_id, created_at)
		 SELECT board, $2, kind, week, rank, total, tier, mail_id, created_at FROM ranking_rewards WHERE player_id = $1 ON CONFLICT DO NOTHING`,
		args,
	);
	// 첫 클리어 축하 선물: 두 계정이 같은 스테이지 선물을 받았으면 게스트의 우편은 옮기지 않는다 (스테이지마다 한 번)
	await q.query("DELETE FROM mails g USING mails i WHERE g.player_id = $1 AND i.player_id = $2 AND g.kind = 'clear' AND i.kind = 'clear' AND g.title = i.title", args);
	// 우편: 아직 안 받은 것만 (환영 선물은 본 계정이 이미 받았다 · 같은 전체 우편은 한 번만)
	await q.query(
		`UPDATE mails SET player_id = $2
		 WHERE player_id = $1 AND claimed_at IS NULL AND expires_at > $3 AND kind <> 'welcome'
		   AND (broadcast_id IS NULL OR broadcast_id NOT IN (SELECT broadcast_id FROM mails WHERE player_id = $2 AND broadcast_id IS NOT NULL))`,
		[...args, now],
	);
	// 초대: 게스트가 받은 초대(본 계정에 없을 때) · 게스트가 초대한 친구 · 누적 단계 우편 기록
	await q.query(
		`UPDATE invites SET invitee_id = $2
		 WHERE invitee_id = $1 AND inviter_id <> $2 AND NOT EXISTS (SELECT 1 FROM invites WHERE invitee_id = $2)`,
		args,
	);
	await q.query("UPDATE invites SET inviter_id = $2 WHERE inviter_id = $1 AND invitee_id <> $2", args);
	await q.query("UPDATE players SET invited = invited + (SELECT invited FROM players WHERE id = $1) WHERE id = $2", args);
	await q.query("INSERT INTO invite_milestones (player_id, friends, sent_at) SELECT $2, friends, sent_at FROM invite_milestones WHERE player_id = $1 ON CONFLICT DO NOTHING", args);
	await payInvite(q, data, intoId, now);
	// 약관 동의: 버전마다 먼저 동의한 시각
	await q.query(
		`INSERT INTO consents (player_id, terms_version, agreed_at) SELECT $2, terms_version, agreed_at FROM consents WHERE player_id = $1
		 ON CONFLICT (player_id, terms_version) DO UPDATE SET agreed_at = LEAST(consents.agreed_at, EXCLUDED.agreed_at)`,
		args,
	);
	// 닉네임 · 장착: 본 계정 것, 비어 있으면 게스트 것
	await q.query(
		`UPDATE players i SET nickname = CASE WHEN i.nickname = '' THEN f.nickname ELSE i.nickname END,
		   loadout = CASE WHEN i.loadout = '{}'::jsonb THEN f.loadout ELSE i.loadout END
		 FROM players f WHERE i.id = $2 AND f.id = $1`,
		args,
	);
	await q.query("UPDATE identities SET player_id = $2 WHERE player_id = $1", args);
	await q.query("UPDATE devices SET player_id = $2 WHERE player_id = $1", args);
	await q.query("INSERT INTO account_merges (into_id, from_id, summary, created_at) VALUES ($1, $2, $3, $4)", [intoId, fromId, JSON.stringify(from), now]);
	// 나머지(출석 · 일일 · 이벤트 · 요청 기록 · 세션 · 전투 · 우편 남은 것)는 게스트와 함께 지운다
	await q.query("DELETE FROM players WHERE id = $1", [fromId]);
	return from;
}
