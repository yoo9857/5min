// 게임 데이터: 클라이언트와 같은 파일(data/generated/*.json · data/config/balance.json)을 읽는다.
// 표를 고치는 곳은 data/source/*.csv 하나뿐 → 빌드하면 게임과 서버가 같은 확률 · 가격 · 보상을 쓴다.
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

export type Row = Record<string, unknown>;

export interface GameData {
	balance: Row;
	gacha: Row[];
	seasons: Row[];
	shop: Record<string, Row>;
	stages: Record<string, Row>;
	chapters: Record<string, Row>;
	classes: Record<string, Row>;
	weapons: Record<string, Row>;
	parts: Record<string, Row>;
	heroTowers: Record<string, Row>;
	attendance: Row[];
	missions: Record<string, Row>;
	events: Record<string, Row>;
	eventMissions: Row[];
	eventLogin: Row[];
	/** 상품 이름 (texts.json shop.<id>.name 의 한국어) — 운영 대시보드가 보여 준다 */
	shopNames: Record<string, string>;
	/** 게임에도 그대로 보낼 수 있는 표 묶음 (파일 이름 → 글 그대로, src/live.ts) */
	files: Record<string, string>;
	/** 이 서버와 같은 때의 게임 버전 (project.godot config/version) */
	app: string;
}

function readJson(dir: string, file: string): unknown {
	return JSON.parse(readFileSync(join(dir, file), "utf-8"));
}

export function loadGameData(root: string): GameData {
	const gen = join(root, "data", "generated");
	return {
		balance: readJson(join(root, "data", "config"), "balance.json") as Row,
		gacha: readJson(gen, "gacha.json") as Row[],
		seasons: readJson(gen, "gacha_seasons.json") as Row[],
		shop: readJson(gen, "shop.json") as Record<string, Row>,
		stages: readJson(gen, "stages.json") as Record<string, Row>,
		chapters: readJson(gen, "chapters.json") as Record<string, Row>,
		classes: readJson(gen, "classes.json") as Record<string, Row>,
		weapons: readJson(gen, "weapons.json") as Record<string, Row>,
		parts: readJson(gen, "tower_parts.json") as Record<string, Row>,
		heroTowers: readJson(gen, "hero_towers.json") as Record<string, Row>,
		attendance: (readJson(gen, "attendance.json") as Row[]).sort((a, b) => Number(a.day) - Number(b.day)),
		missions: readJson(gen, "missions.json") as Record<string, Row>,
		events: readJson(gen, "events.json") as Record<string, Row>,
		eventMissions: readJson(gen, "event_missions.json") as Row[],
		eventLogin: (readJson(gen, "event_login.json") as Row[]).sort((a, b) => Number(a.day) - Number(b.day)),
		shopNames: shopNames(readJson(gen, "texts.json") as Record<string, Row>),
		files: liveFiles(root, gen),
		app: gameVersion(root),
	};
}

function liveFiles(root: string, gen: string): Record<string, string> {
	const out: Record<string, string> = { "balance.json": readFileSync(join(root, "data", "config", "balance.json"), "utf-8") };
	for (const name of readdirSync(gen).filter((f) => f.endsWith(".json") && f !== "manifest.json")) out[name] = readFileSync(join(gen, name), "utf-8");
	return out;
}

function gameVersion(root: string): string {
	const path = join(root, "project.godot");
	return existsSync(path) ? (/^config\/version="([0-9.]+)/m.exec(readFileSync(path, "utf-8"))?.[1] ?? "") : "";
}

function shopNames(texts: Record<string, Row>): Record<string, string> {
	const out: Record<string, string> = {};
	for (const [key, row] of Object.entries(texts)) {
		const m = /^shop\.([a-z0-9_]+)\.name$/.exec(key);
		if (m !== null && typeof row.ko === "string") out[m[1]] = row.ko;
	}
	return out;
}

/** 운영 대시보드에 보일 상품 이름: 글자 표에 이름이 없는 재화 묶음(gems_650 · coins_55k)은 내용으로 */
export function shopName(data: GameData, id: string): string {
	if (data.shopNames[id] !== undefined) return data.shopNames[id];
	const row = data.shop[id];
	if (row !== undefined && Number(row.gems ?? 0) > 0 && Number(row.coins ?? 0) === 0) return `보석 ${Number(row.gems).toLocaleString("ko-KR")}개`;
	if (row !== undefined && Number(row.coins ?? 0) > 0 && Number(row.gems ?? 0) === 0) return `코인 ${Number(row.coins).toLocaleString("ko-KR")}`;
	return id;
}

/** balance.json 의 점 경로 값 ("gacha.pools") — 없으면 fallback (GameDB.bal 과 같은 규칙) */
export function bal<T>(data: GameData, path: string, fallback: T): T {
	let node: unknown = data.balance;
	for (const key of path.split(".")) {
		if (node !== null && typeof node === "object" && key in (node as Row)) {
			node = (node as Row)[key];
		} else {
			return fallback;
		}
	}
	return node as T;
}

/** 이야기 순서의 스테이지 id (챕터 order → 스테이지 order) — GameDB.stage_ids 와 같다 */
/** 화면에 보이는 스테이지 번호 ("1-2") — 게임의 GameDB.stage_code 와 같다 */
export function stageCode(data: GameData, stageId: string): string {
	const stage = data.stages[stageId];
	return `${Number(data.chapters[String(stage.chapter)]?.order ?? 0)}-${Number(stage.order)}`;
}

export function stageIds(data: GameData, chapterId = ""): string[] {
	const chapters = Object.values(data.chapters)
		.sort((a, b) => Number(a.order) - Number(b.order))
		.map((c) => String(c.id));
	const out: string[] = [];
	for (const chapter of chapters) {
		if (chapterId !== "" && chapter !== chapterId) continue;
		const own = Object.values(data.stages)
			.filter((s) => String(s.chapter) === chapter)
			.sort((a, b) => Number(a.order) - Number(b.order))
			.map((s) => String(s.id));
		out.push(...own);
	}
	return out;
}

export function nextStage(data: GameData, id: string): string {
	const ids = stageIds(data);
	const at = ids.indexOf(id);
	return at >= 0 && at + 1 < ids.length ? ids[at + 1] : "";
}

export function itemExists(data: GameData, pool: string, item: string): boolean {
	if (pool === "character") return item in data.classes;
	if (pool === "weapon") return item in data.weapons;
	if (pool === "part") return item in data.parts;
	return false;
}

/** 처음부터 가진 것 (Profile.has 의 기본 보유와 같다): 시작 용사 · 기본 무기 · 히어로 타워의 처음 부품 */
export function starterOwned(data: GameData, pool: string, item: string): boolean {
	if (pool === "character") return item === bal(data, "gacha.starter_class", "");
	if (pool === "weapon") return Boolean(data.weapons[item]?.starter);
	if (pool === "part") {
		return Object.values(data.heroTowers).some((t) => ["base", "body", "weapon", "rune"].some((slot) => t[slot] === item));
	}
	return false;
}

/** shop.csv perks / items / tickets 칸 풀기 (GameDB.shop_* 와 같다) */
export function shopPerks(row: Row): string[] {
	return String(row.perks ?? "").split(";").map((s) => s.trim()).filter(Boolean);
}

/** 우편 · 쿠폰 · 초대가 주는 보상 한 묶음. 재화가 늘면 여기와 grantReward · 우편 표에 더한다 */
export type Reward = {
	coins: number;
	gems: number;
	claws: number;
	scales: number;
	tickets: string;
	items: string;
};

export function rewardOf(row: Row): Reward {
	const whole = (key: string) => Math.max(0, Math.floor(Number(row[key] ?? 0)) || 0);
	const words = (key: string) => (typeof row[key] === "string" ? (row[key] as string) : "");
	return { coins: whole("coins"), gems: whole("gems"), claws: whole("claws"), scales: whole("scales"), tickets: words("tickets"), items: words("items") };
}

export function shopItems(row: Row): [string, string][] {
	return String(row.items ?? "")
		.split(";")
		.map((s) => s.trim().split(":"))
		.filter((bits) => bits.length === 2)
		.map((bits) => [bits[0], bits[1]] as [string, string]);
}

export function shopTickets(row: Row): Record<string, number> {
	const out: Record<string, number> = {};
	for (const part of String(row.tickets ?? "").split(";")) {
		const bits = part.trim().split(":");
		if (bits.length === 2 && /^\d+$/.test(bits[1])) out[bits[0]] = (out[bits[0]] ?? 0) + Number(bits[1]);
	}
	return out;
}

/** 그 날(서버 날짜)에 기간 안인 이벤트 id (Profile.events_open 과 같다) */
export function openEvents(data: GameData, day: string): string[] {
	return Object.values(data.events)
		.filter((e) => String(e.start) <= day && day <= String(e.end))
		.sort((a, b) => Number(a.order) - Number(b.order))
		.map((e) => String(e.id));
}

