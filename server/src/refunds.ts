// 환불 (환불 정책 제6조): 스토어가 돈을 돌려준 구매로 준 것을 거두고, 환불이 되돌려지면 다시 준다. App Store 는 알림으로(app.ts), Google Play 는 한 시간마다 목록을 읽어(refundVoided) 안다
import type { Db, Queryable } from "./db.ts";
import { shopItems, shopPerks, shopTickets, type GameData, type Row } from "./gamedata.ts";
import type { PlayStore } from "./google_play.ts";
import { addCurrency, gachaRow, gain, saveGachaRow, wallet } from "./state.ts";

export async function grantPerks(q: Queryable, playerId: string, row: Row): Promise<void> {
	for (const perk of shopPerks(row)) await q.query("INSERT INTO perks (player_id, perk) VALUES ($1, $2) ON CONFLICT DO NOTHING", [playerId, perk]);
}

/** 그 상품에서 준 것을 거둔다: 남아 있는 만큼만 — 지갑은 0 아래로 내려가지 않고, 강화에 써 버린 중복은 두고 간다. 돌려주는 값 = 실제로 거둔 것.
 *  복원으로 받은 줄(pay = restore)은 재화를 받은 적이 없으므로 물건만, 그것도 그때 새로 준 것(granted)만 */
async function takeBack(q: Queryable, data: GameData, playerId: string, itemId: string, pay: string, granted: [string, string][] | null): Promise<Row> {
	const row = (data.shop[itemId] ?? {}) as Row;
	const out = { coins: 0, gems: 0, tickets: {} as Record<string, number>, items: [] as [string, string][] };
	if (pay !== "restore") {
		const have = await wallet(q, playerId);
		out.coins = Math.min(Number(have.coins), Number(row.coins ?? 0));
		out.gems = Math.min(Number(have.gems), Number(row.gems ?? 0) + Number(row.bonus ?? 0));
		await addCurrency(q, playerId, -out.coins, -out.gems, "refund", itemId);
		for (const [pool, n] of Object.entries(shopTickets(row))) {
			const g = await gachaRow(q, playerId, pool);
			out.tickets[pool] = Math.min(g.tickets, n);
			await saveGachaRow(q, playerId, pool, { ...g, tickets: g.tickets - out.tickets[pool] });
		}
	}
	for (const [pool, item] of granted ?? shopItems(row)) {
		const taken = await q.query(
			"UPDATE inventory SET count = count - 1 WHERE player_id = $1 AND pool = $2 AND item = $3 AND count > 0 AND (count = 1 OR count - 1 > spent_dupes) RETURNING item",
			[playerId, pool, item],
		);
		if (taken.rows.length > 0) out.items.push([pool, item]);
	}
	return out;
}

/** 거둔 만큼 다시 준다 */
async function giveBack(q: Queryable, playerId: string, itemId: string, taken: Row): Promise<void> {
	await addCurrency(q, playerId, Number(taken.coins ?? 0), Number(taken.gems ?? 0), "refund_reversed", itemId);
	for (const [pool, n] of Object.entries((taken.tickets ?? {}) as Record<string, number>)) {
		const g = await gachaRow(q, playerId, pool);
		await saveGachaRow(q, playerId, pool, { ...g, tickets: g.tickets + Number(n) });
	}
	for (const [pool, item] of (taken.items ?? []) as [string, string][]) await gain(q, playerId, pool, item);
}

/** 한 구매(와 그것을 복원한 줄들)를 환불한 것으로, back = 환불이 되돌려졌다. 같은 것을 두 번 불러도 한 번만. 바뀐 줄 수 */
export async function refund(db: Db, data: GameData, deal: { stores: string[]; storeTx: string }, back: boolean, at: Date): Promise<number> {
	return db.tx(async (q) => {
		const mine = "store = ANY($1) AND (store_tx = $2 OR store_tx LIKE $2 || ':%')";
		await q.query(`SELECT id FROM players WHERE id IN (SELECT player_id FROM purchases WHERE ${mine}) ORDER BY id FOR UPDATE`, [deal.stores, deal.storeTx]);
		const hit = await q.query<{ id: number; player_id: string; item_id: string; pay: string; reclaimed: Row | null; granted: [string, string][] | null }>(
			`UPDATE purchases SET refunded_at = ${back ? "NULL" : "$3"} WHERE ${mine} AND refunded_at IS ${back ? "NOT NULL" : "NULL"} RETURNING id, player_id, item_id, pay, reclaimed, granted`,
			back ? [deal.stores, deal.storeTx] : [deal.stores, deal.storeTx, at],
		);
		for (const { id, player_id, item_id, pay, reclaimed, granted } of hit.rows) {
			const row = (data.shop[item_id] ?? {}) as Row;
			if (back) {
				await giveBack(q, player_id, item_id, reclaimed ?? {});
				await q.query("UPDATE purchases SET reclaimed = NULL WHERE id = $1", [id]);
				await grantPerks(q, player_id, row);
				continue;
			}
			await q.query("UPDATE purchases SET reclaimed = $2 WHERE id = $1", [id, JSON.stringify(await takeBack(q, data, player_id, item_id, pay, granted))]);
			const kept = new Set<string>();
			for (const other of (await q.query<{ item_id: string }>("SELECT item_id FROM purchases WHERE player_id = $1 AND refunded_at IS NULL", [player_id])).rows) {
				for (const perk of shopPerks(data.shop[other.item_id] ?? {})) kept.add(perk);
			}
			for (const perk of shopPerks(row)) if (!kept.has(perk)) await q.query("DELETE FROM perks WHERE player_id = $1 AND perk = $2", [player_id, perk]);
		}
		return hit.rows.length;
	});
}

/** Google Play 에서 취소 · 환불된 것을 거둔다. 거둔 줄 수 */
export async function refundVoided(db: Db, data: GameData, play: PlayStore, since: number, at: Date): Promise<number> {
	let n = 0;
	for (const storeTx of await play.voided(since)) n += await refund(db, data, { stores: ["google", "google_sandbox"], storeTx }, false, at);
	return n;
}
