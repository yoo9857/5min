// 뽑기 규칙: game/progression/gacha.gd 를 그대로 옮긴 것 (서버가 결과를 정한다).
// 확률 = gacha.csv weight, 시즌 픽업은 확률 × boost (오른 만큼 같은 등급의 나머지에서 덜어 등급별 합은 그대로), 천장(pity) = 가장 높은 등급이 pity − 1 번 연속 안 나왔으면 다음 한 번은 그 등급에서만.
import { bal, type GameData, type Row } from "../gamedata.ts";

export const POOLS = ["character", "weapon", "part"] as const;
export const RARITY_RANK = ["common", "rare", "epic", "legend"];

export interface GachaRow {
	item: string;
	rarity: string;
	weight: number;
	pickup: boolean;
}

export interface Rolled {
	items: { item: string; rarity: string; pickup: boolean }[];
	pity: number;
}

/** 0 이상 1 미만 난수 (테스트는 정해진 수열을 넣는다) */
export type Random = () => number;

export function isPool(pool: string): boolean {
	return (POOLS as readonly string[]).includes(pool);
}

export function poolConfig(data: GameData, pool: string): Row {
	return (bal<Record<string, Row>>(data, "gacha.pools", {})[pool] ?? {}) as Row;
}

export function seasonAt(data: GameData, day: string): Row {
	return data.seasons.find((s) => String(s.start) <= day && day <= String(s.end)) ?? {};
}

export function rows(data: GameData, pool: string, day: string): GachaRow[] {
	const season = seasonAt(data, day);
	const pick = String(season[`pick_${pool}`] ?? "");
	const boost = Number(season.boost ?? 1);
	const list = data.gacha
		.filter((r) => String(r.pool) === pool)
		.map((r) => ({ item: String(r.item), rarity: String(r.rarity), weight: Number(r.weight), pickup: pick !== "" && String(r.item) === pick }));
	const picked = list.find((r) => r.pickup);
	if (!picked) return list;
	const base = picked.weight;
	const tier = list.reduce((sum, r) => sum + (r.rarity === picked.rarity ? r.weight : 0), 0);
	const raised = Math.min(base * boost, tier);
	if (tier <= base) return list;
	for (const r of list) if (r.rarity === picked.rarity) r.weight = r.pickup ? raised : (r.weight * (tier - raised)) / (tier - base);
	return list;
}

export function rank(rarity: string): number {
	return RARITY_RANK.indexOf(rarity);
}

export function topRarity(list: GachaRow[]): string {
	let best = "";
	for (const r of list) if (rank(r.rarity) > rank(best)) best = r.rarity;
	return best;
}

export function pityLimit(data: GameData, pool: string): number {
	return Number(poolConfig(data, pool).pity ?? 0);
}

export function tenCount(data: GameData): number {
	return Number(bal(data, "gacha.ten_count", 10));
}

export function cost(data: GameData, pool: string, count: number): number {
	return Number(poolConfig(data, pool)[count <= 1 ? "one" : "ten"] ?? 0);
}

export function currency(data: GameData, pool: string): "coins" | "gems" {
	return String(poolConfig(data, pool).currency ?? "coins") === "gems" ? "gems" : "coins";
}

/** 한 번에 뽑을 수 있는 수: 1 또는 ten_count (그 밖의 수는 값이 정해져 있지 않다) */
export function validCount(data: GameData, count: number): boolean {
	return count === 1 || count === tenCount(data);
}

function pick(list: GachaRow[], random: Random): GachaRow {
	const total = list.reduce((sum, r) => sum + r.weight, 0);
	let at = random() * total;
	for (const r of list) {
		at -= r.weight;
		if (at < 0) return r;
	}
	return list[list.length - 1];
}

/** count 번 뽑는다 (기록하지 않는 순수 계산) — Gacha.roll 과 같다 */
export function roll(data: GameData, pool: string, count: number, day: string, pity: number, random: Random): Rolled {
	const list = rows(data, pool, day);
	const top = topRarity(list);
	const limit = pityLimit(data, pool);
	const items: Rolled["items"] = [];
	for (let i = 0; i < (list.length > 0 ? count : 0); i++) {
		const forced = limit > 0 && pity + 1 >= limit;
		const row = pick(forced ? list.filter((r) => r.rarity === top) : list, random);
		pity = row.rarity === top ? 0 : pity + 1;
		items.push({ item: row.item, rarity: row.rarity, pickup: row.pickup });
	}
	return { items, pity };
}
