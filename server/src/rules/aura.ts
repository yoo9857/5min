// 오로라 규칙: game/progression/aura.gd 를 그대로 옮긴 것. 단계 값은 balance.json aura.
import { bal, type GameData } from "../gamedata.ts";

export function maxStep(data: GameData): number {
	return Number(bal(data, "aura.max", 3));
}

export function scales(data: GameData, step: number): number {
	return Number(bal<number[]>(data, "aura.scales", [])[step] ?? 0);
}

export function coins(data: GameData, step: number): number {
	return Number(bal<number[]>(data, "aura.coins", [])[step] ?? 0);
}
