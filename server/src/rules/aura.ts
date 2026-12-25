// 신의 축복 규칙 (몸 오로라 = 용사마다, 타격 축복 = 계정에 하나): game/progression/aura.gd 를 그대로 옮긴 것. 단계 값은 balance.json aura.
import { bal, type GameData } from "../gamedata.ts";

/** 타격 축복: 계정에 하나 (어느 용사 · 무기나 함께 받는다) */
export const STRIKE = "strike";
export const SHARED = "all";

export function maxStep(data: GameData): number {
	return Number(bal(data, "aura.max", 3));
}

export function scales(data: GameData, step: number): number {
	return Number(bal<number[]>(data, "aura.scales", [])[step] ?? 0);
}

export function coins(data: GameData, step: number): number {
	return Number(bal<number[]>(data, "aura.coins", [])[step] ?? 0);
}
