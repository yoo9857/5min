// 우편함 (docs/SERVER.md): 한 사람에게 보내기 · 모두에게 보내기(우편함을 열 때 그 사람 몫을 만든다) · 목록 · 받기.
// 보상은 grantReward 로 (코인 · 보석 · 용의 발톱 · 비늘 · 뽑기권 · 물건). 받지 않은 우편은 expires_at 이 지나면 목록에서 빠지고 받을 수 없다.
import type { Queryable } from "./db.ts";
import { ApiError } from "./errors.ts";
import { bal, type GameData, type Row } from "./gamedata.ts";
import { grantReward } from "./state.ts";

/** 우편 글: 글자 표 키 (+ 인자) 또는 언어별 글 */
export type MailText = { key: string; args?: (string | number)[] } | Record<string, string>;

export interface MailInput {
	kind: string;
	title: MailText;
	body: MailText;
	coins?: number;
	gems?: number;
	claws?: number;
	scales?: number;
	tickets?: string;
	items?: string;
	expireDays?: number;
}

const DAY = 86400_000;

export async function sendMail(q: Queryable, data: GameData, playerId: string, mail: MailInput, now: Date): Promise<number> {
	const days = mail.expireDays ?? Number(bal(data, "mail.expire_days", 30));
	const { rows } = await q.query<{ id: number }>(
		`INSERT INTO mails (player_id, kind, title, body, coins, gems, claws, scales, tickets, items, created_at, expires_at)
		 VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12) RETURNING id`,
		[
			playerId,
			mail.kind,
			JSON.stringify(mail.title),
			JSON.stringify(mail.body),
			Math.max(0, mail.coins ?? 0),
			Math.max(0, mail.gems ?? 0),
			Math.max(0, mail.claws ?? 0),
			Math.max(0, mail.scales ?? 0),
			mail.tickets ?? "",
			mail.items ?? "",
			now,
			new Date(now.getTime() + days * DAY),
		],
	);
	return Number(rows[0].id);
}

/** 모두에게 보낸 우편 중 아직 이 사람 몫이 없는 것을 만든다 (기한이 남은 것만, 한 번씩) */
export async function deliverBroadcasts(q: Queryable, playerId: string, now: Date): Promise<void> {
	await q.query(
		`INSERT INTO mails (player_id, broadcast_id, kind, title, body, coins, gems, claws, scales, tickets, items, created_at, expires_at)
		 SELECT $1, b.id, 'notice', b.title, b.body, b.coins, b.gems, b.claws, b.scales, b.tickets, b.items, b.created_at, b.expires_at
		 FROM mail_broadcasts b WHERE b.expires_at > $2
		 ON CONFLICT (player_id, broadcast_id) DO NOTHING`,
		[playerId, now],
	);
}

export async function unclaimedCount(q: Queryable, playerId: string, now: Date): Promise<number> {
	const { rows } = await q.query<{ n: number }>("SELECT count(*)::int AS n FROM mails WHERE player_id = $1 AND claimed_at IS NULL AND expires_at > $2", [
		playerId,
		now,
	]);
	return Number(rows[0].n);
}

/** 목록: 받지 않은 것(기한 안) 먼저 새것부터, 그다음 최근 keep_claimed_days 일 안에 받은 것 */
export async function listMail(q: Queryable, data: GameData, playerId: string, now: Date): Promise<Row[]> {
	const keep = new Date(now.getTime() - Number(bal(data, "mail.keep_claimed_days", 7)) * DAY);
	const { rows } = await q.query<Row>(
		`SELECT id, kind, title, body, coins, gems, claws, scales, tickets, items, created_at, expires_at, claimed_at FROM mails
		 WHERE player_id = $1 AND ((claimed_at IS NULL AND expires_at > $2) OR claimed_at > $3)
		 ORDER BY (claimed_at IS NULL) DESC, created_at DESC, id DESC LIMIT $4`,
		[playerId, now, keep, Number(bal(data, "mail.max_list", 100))],
	);
	return rows.map((r) => ({
		id: Number(r.id),
		kind: r.kind,
		title: r.title,
		body: r.body,
		coins: Number(r.coins),
		gems: Number(r.gems),
		claws: Number(r.claws),
		scales: Number(r.scales),
		tickets: r.tickets,
		items: r.items,
		created_at: new Date(r.created_at as string).toISOString(),
		expires_at: new Date(r.expires_at as string).toISOString(),
		claimed: r.claimed_at !== null,
	}));
}

/** 우편 하나 받기 → 받은 보상. 남의 우편 · 없는 우편 not_found, 이미 받음 already, 기한 지남 expired */
export async function claimMail(q: Queryable, data: GameData, playerId: string, mailId: number, now: Date): Promise<Row> {
	const mail = (
		await q.query<Row>("SELECT id, coins, gems, claws, scales, tickets, items, expires_at, claimed_at FROM mails WHERE id = $1 AND player_id = $2 FOR UPDATE", [mailId, playerId])
	).rows[0];
	if (mail === undefined) throw new ApiError(404, "not_found");
	if (mail.claimed_at !== null) throw new ApiError(409, "already");
	if (new Date(mail.expires_at as string).getTime() <= now.getTime()) throw new ApiError(409, "expired");
	await q.query("UPDATE mails SET claimed_at = $2 WHERE id = $1", [mailId, now]);
	return grantReward(q, data, playerId, mail, "mail", String(mailId));
}

/** 받을 수 있는 우편을 모두 → 받은 보상 합 · 받은 수 */
export async function claimAllMail(q: Queryable, data: GameData, playerId: string, now: Date): Promise<Row> {
	const ids = (
		await q.query<{ id: number }>("SELECT id FROM mails WHERE player_id = $1 AND claimed_at IS NULL AND expires_at > $2 ORDER BY id", [playerId, now])
	).rows.map((r) => Number(r.id));
	const total = { coins: 0, gems: 0, claws: 0, scales: 0, tickets: {} as Record<string, number>, items: [] as string[], count: 0 };
	for (const id of ids) {
		const got = await claimMail(q, data, playerId, id, now);
		total.coins += Number(got.coins);
		total.gems += Number(got.gems);
		total.claws += Number(got.claws);
		total.scales += Number(got.scales);
		for (const [pool, n] of Object.entries(got.tickets as Record<string, number>)) total.tickets[pool] = (total.tickets[pool] ?? 0) + n;
		total.items.push(...(got.items as string[]));
		total.count += 1;
	}
	return total;
}
