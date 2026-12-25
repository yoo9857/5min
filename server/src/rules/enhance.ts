// 강화 규칙: game/progression/enhance.gd 를 그대로 옮긴 것.
// 값 = coin_base[등급] × coin_growth^지금 단계 (코인, 반올림). 정해진 단계(enhance.dupes)로 올라갈 때는 중복도 든다.
import { bal, type GameData } from "../gamedata.ts";

export function maxLevel(data: GameData): number {
	return Number(bal(data, "enhance.max", 10));
}

export function rarity(data: GameData, pool: string, id: string): string {
	if (pool === "weapon") return String(data.weapons[id]?.rarity ?? "common");
	const row = data.gacha.find((r) => String(r.pool) === pool && String(r.item) === id);
	return row ? String(row.rarity) : "rare";
}

export function cost(data: GameData, pool: string, id: string, level: number): number {
	const base = Number(bal<Record<string, number>>(data, "enhance.coin_base", {})[rarity(data, pool, id)] ?? 100);
	return Math.round(base * Math.pow(Number(bal(data, "enhance.coin_growth", 1.3)), level));
}

/** +11 부터 드는 용의 발톱 */
export function clawsNeeded(data: GameData, level: number): number {
	return Number(bal<Record<string, number>>(data, "enhance.claws", {})[String(level + 1)] ?? 0);
}

export function dupesNeeded(data: GameData, level: number): number {
	return Number(bal<Record<string, number>>(data, "enhance.dupes", {})[String(level + 1)] ?? 0);
}
