// 첫 보스 전용. 진행 중 패치나 자정이 지급액·허용 속도·기록 묶음을 바꾸지 않도록 입장 때 고정한다.
import type { Queryable } from "./db.ts";
import { ApiError } from "./errors.ts";
import { bal, type GameData, type Row } from "./gamedata.ts";
import { recordRaid } from "./ranking.ts";
import { addCurrency, hasPerk, inventoryRow } from "./state.ts";
import { num, sha256, text } from "./util.ts";

interface Rules {
	raid_id: string;
	difficulty: string;
	rules_version: number;
	start_day: string;
	first_side: string;
	speed_cap: number;
	shell_hp: number[];
	cycle_ms: number;
	/** 이 칸이 생기기 전에 시작한 판에는 없다 → 10회 */
	max_rounds?: number;
	activate_ms: number;
	lock_ms: number;
	hold_ms: number;
	echo_ms: number;
	spawns: number[];
	first_coins: number;
	daily_coins: number;
	/** 이길 때마다 (하루 clears_per_day 번까지) 주는 재화. 이 칸이 생기기 전에 시작한 판에는 없다 → 주지 않는다 */
	clear_reward?: { claws: number; scales: number; gems: number };
	clears_per_day?: number;
	time_ratio: number;
	slack_ms: number;
}

/** 재시작으로 JSON 필드 순서가 달라져도 같은 요청이다. 배열 원소 순서는 판정의 일부다. */
export function raidOperation(op: string, b: Row): string {
	const json = JSON.stringify(b, (_key, v) => v && typeof v === "object" && !Array.isArray(v)
		? Object.fromEntries(Object.entries(v).sort(([a], [z]) => a < z ? -1 : a > z ? 1 : 0)) : v);
	return op + "." + sha256(json);
}

export async function startRaid(q: Queryable, data: GameData, id: string, b: Row, now: Date, day: string,
	owns: (count: number, pool: string, item: string) => boolean): Promise<Row> {
	const raid = text(b, "raid_id", /^bell_warden$/);
	const difficulty = text(b, "difficulty", /^normal$/);
	const hero = text(b, "class_id", /^[a-z0-9_]+$/);
	if ((b.stage_id !== undefined && b.stage_id !== "") || !Object.hasOwn(data.classes, hero)) throw new ApiError(400, "bad_request");
	if (b.deck !== undefined && (!Array.isArray(b.deck) || b.deck.length > Number(bal(data, "deck.hero_slots", 3))
		|| new Set(b.deck).size !== b.deck.length || !b.deck.every(item => typeof item === "string" && Object.hasOwn(data.heroTowers, item)))) {
		throw new ApiError(400, "bad_request", "deck");
	}
	if (bal(data, "boss.enabled", true) !== true) throw new ApiError(503, "unavailable");
	const stage = bal(data, "boss.unlock_stage", "forest_10");
	if (!(await q.query("SELECT 1 FROM story_stars WHERE player_id = $1 AND stage_id = $2 AND stars > 0", [id, stage])).rows.length) {
		throw new ApiError(409, "locked");
	}
	if (!owns((await inventoryRow(q, id, "character", hero)).count, "character", hero)) throw new ApiError(409, "locked");
	const last = (await q.query<{ side: string }>(
		`SELECT raid_config->>'first_side' AS side FROM battles WHERE player_id = $1 AND mode = 'boss'
		 AND raid_config->>'raid_id' = $2 AND raid_config->>'difficulty' = $3 ORDER BY started_at DESC, id DESC LIMIT 1`,
		[id, raid, difficulty],
	)).rows[0];
	const won = (await q.query("SELECT 1 FROM raid_grants WHERE player_id = $1 AND raid_id = $2 AND difficulty = $3 AND period = 'first'",
		[id, raid, difficulty])).rows.length > 0;
	const repeat = b.first_side === undefined ? "" : text(b, "first_side", /^(left|right)?$/);
	if (repeat && repeat !== last?.side) throw new ApiError(409, "bad_request");
	const waves = bal<unknown[][][]>(data, "boss.waves", []);
	const rules: Rules = {
		raid_id: raid, difficulty, start_day: day, rules_version: Number(bal(data, "boss.rules_version", 1)),
		first_side: repeat || (won && last?.side === "left" ? "right" : "left"),
		speed_cap: await hasPerk(q, id, "speed_x2") ? Number(bal(data, "shop.battle_speed", 2)) : 1,
		shell_hp: bal(data, "boss.shell_hp", [3600, 4200, 4200]), cycle_ms: Number(bal(data, "boss.cycle_sec", 30)) * 1000,
		max_rounds: Number(bal(data, "boss.duration_sec", 300)) / Number(bal(data, "boss.cycle_sec", 30)),
		activate_ms: Number(bal(data, "boss.activate_sec", 4)) * 1000, lock_ms: Number(bal(data, "boss.lock_sec", 12)) * 1000,
		hold_ms: Number(bal(data, "boss.hold_sec", 0.4)) * 1000, echo_ms: Number(bal(data, "boss.echo_sec", 15)) * 1000,
		spawns: waves.map(group => group.reduce((sum, row) => sum + Number(row[3]) * Number(row[5]), 0)),
		first_coins: Number(bal(data, "boss.first_coins", 500)), daily_coins: Number(bal(data, "boss.daily_coins", 100)),
		clear_reward: { claws: Number(bal(data, "boss.clear_reward.claws", 0)), scales: Number(bal(data, "boss.clear_reward.scales", 0)), gems: Number(bal(data, "boss.clear_reward.gems", 0)) },
		clears_per_day: Number(bal(data, "boss.clears_per_day", 0)),
		time_ratio: Number(bal(data, "backend.battle.time_ratio", 0.9)), slack_ms: Number(bal(data, "backend.battle.time_slack_sec", 5)) * 1000,
	};
	if (b.rules_version !== undefined && b.rules_version !== rules.rules_version) throw new ApiError(409, "version_mismatch");
	if (rules.shell_hp.length !== 3 || rules.shell_hp.some((hp) => !Number.isFinite(hp) || hp <= 0) ||
		rules.spawns.length !== 3 || rules.spawns.some(n => !Number.isSafeInteger(n) || n < 0) ||
		!(rules.activate_ms >= 0 && rules.hold_ms > 0 && rules.activate_ms + 2 * rules.hold_ms <= rules.lock_ms &&
			rules.lock_ms < rules.echo_ms && rules.echo_ms < rules.cycle_ms) ||
		![rules.first_coins, rules.daily_coins, rules.clears_per_day!, ...Object.values(rules.clear_reward!)].every((n) => Number.isSafeInteger(n) && n >= 0) ||
		!Number.isSafeInteger(rules.rules_version) || rules.rules_version < 1 || rules.cycle_ms !== 30000 ||
		!Number.isSafeInteger(rules.max_rounds) || rules.max_rounds! < 3) throw new ApiError(503, "unavailable");
	const loadout = (await q.query<{ loadout: Row }>("SELECT loadout FROM players WHERE id = $1", [id])).rows[0].loadout;
	const config = { ...rules, class_id: hero, deck: b.deck ?? loadout?.hero_deck ?? [] };
	const battle = await q.query<{ id: string }>(
		"INSERT INTO battles (player_id, mode, started_at, raid_config) VALUES ($1, 'boss', $2, $3) RETURNING id", [id, now, JSON.stringify(config)],
	);
	return { battle_id: battle.rows[0].id, rules_version: rules.rules_version, start_day: day, first_side: rules.first_side, speed_cap: rules.speed_cap };
}

function check(ok: unknown): asserts ok {
	if (!ok) throw new ApiError(422, "implausible");
}

// 전투 재현이 아니라 입력 범위·시각·전이·종료 사유의 정합성 검사다.
function validate(b: Row, rules: Rules, realMs: number) {
	check(b.mode === "boss" && b.raid_id === rules.raid_id && b.difficulty === rules.difficulty && b.gold_earned === 0);
	check(b.rules_version === undefined || b.rules_version === rules.rules_version);
	check(!("reward" in b) && !("coins" in b) && !("first_clear" in b));
	const cycle = rules.cycle_ms;
	const most = rules.max_rounds ?? 10;
	const ms = num(b, "elapsed_ms", 0, cycle * most);
	check(Number.isSafeInteger(ms) && realMs >= 0 && realMs >= ms / rules.speed_cap * rules.time_ratio - rules.slack_ms);
	const ratio = num(b, "circle_ratio", 0, 1);
	const hero = num(b, "hero_ratio", 0, 1);
	const kills = num(b, "kills", 0, Math.max(...rules.spawns) * most);
	const total = rules.shell_hp.reduce((sum, hp) => sum + hp, 0);
	const hp = num(b, "boss_hp", 0, total);
	const rounds = b.rounds;
	check(Array.isArray(rounds) && rounds.length <= most && b.attempts === rounds.length);
	// 밀리초 반올림으로 +15초와 같은 값이 된 직전 종료만 양쪽 순서를 허용한다.
	check(ms >= (rounds.length - 1) * cycle + rules.echo_ms && ms <= rounds.length * cycle + rules.echo_ms);
	let broken = 0, successes = 0, spawns = 0, lastBroken = false, lastSuccess = false, damaged = false;
	for (const [i, row] of rounds.entries()) {
		check(row && typeof row === "object" && Array.isArray(row.pads_ms) && typeof row.broken === "boolean");
		const pads: unknown[] = row.pads_ms;
		const need = broken === 2 ? 2 : 1;
		check(pads.length <= need && row.success === (pads.length === need) && (!row.broken || row.success));
		let last = i * cycle + rules.activate_ms;
		for (const stamp of pads) {
			check(typeof stamp === "number" && Number.isSafeInteger(stamp) && stamp >= last + rules.hold_ms && stamp <= i * cycle + rules.lock_ms);
			last = stamp;
		}
		spawns += rules.spawns[broken];
		lastBroken = row.broken;
		lastSuccess = row.success;
		if (row.success) { successes++; damaged = true; }
		if (row.broken) { broken++; damaged = false; }
		if (i + 1 < rounds.length) check(broken < 3 && 3 - broken <= most - 1 - i);
	}
	const boundary = rounds.length * cycle;
	const stillInRound = ms <= boundary;
	if (!stillInRound) spawns += rules.spawns[broken];
	check(Number.isInteger(kills) && kills <= spawns && b.echoes === successes);
	const phase = Math.min(3, 1 + broken - (stillInRound && lastBroken ? 1 : 0));
	check(b.phase === phase || (ms === boundary && lastBroken && b.phase === Math.min(3, 1 + broken)));
	const remaining = rules.shell_hp.slice(broken).reduce((sum, n) => sum + n, 0);
	check(hp <= remaining && (damaged || hp === remaining));
	if (broken < 3) check(hp > remaining - rules.shell_hp[broken]);
	else check(lastBroken && stillInRound && ms >= cycle * 2 + rules.echo_ms);
	const victory = ratio > 0 && hero > 0 && broken === 3;
	const exhausted = 3 - broken > most - rounds.length && (!lastSuccess || ms >= boundary);
	const outcome = ratio === 0 ? "stone" : hero === 0 ? "hero" : victory ? "victory" : ms === cycle * most ? "timeout" : exhausted ? "exhausted" : "quit";
	check(b.victory === victory && b.outcome === outcome);
	return { ms, ratio, victory, kills };
}

const REPORT_DAYS = 7;

export async function reportRaid(q: Queryable, id: string, battle: string, b: Row, now: Date): Promise<Row> {
	const run = (await q.query<{ raid_config: Rules; raid_receipt: Row | null; started_at: Date }>(
		"SELECT raid_config, raid_receipt, started_at FROM battles WHERE id = $1 AND player_id = $2 AND mode = 'boss' FOR UPDATE", [battle, id],
	)).rows[0];
	if (!run) throw new ApiError(404, "not_found");
	if (run.raid_receipt) return { ...run.raid_receipt, replayed: true };
	const realMs = now.getTime() - new Date(run.started_at).getTime();
	// 이긴 채 끊긴 사람이 다음 날 더 늦게 열어도 받게: 보고 없는 판을 지우는 때(app.ts cleanup, 7일)와 같다. 규칙은 입장할 때 것으로 고정돼 있다
	if (realMs > REPORT_DAYS * 86400_000) throw new ApiError(410, "expired");
	const rules = run.raid_config;
	const { ms, ratio, victory, kills } = validate(b, rules, realMs);
	const key = [id, rules.raid_id, rules.difficulty];
	const record = [...key, rules.rules_version];
	await q.query(
		`INSERT INTO raid_records (player_id, raid_id, difficulty, rules_version, plays, wins, kills) VALUES ($1, $2, $3, $4, 1, $5, $6)
		 ON CONFLICT (player_id, raid_id, difficulty, rules_version) DO UPDATE SET
		   plays = raid_records.plays + 1, wins = raid_records.wins + $5, kills = raid_records.kills + $6`, [...record, victory ? 1 : 0, kills],
	);
	let reward = 0, newRecord = false;
	let loot = { claws: 0, scales: 0, gems: 0 };
	if (victory) {
		for (const [period, amount] of [["first", rules.first_coins], [rules.start_day, rules.daily_coins]] as const) {
			const grant = await q.query("INSERT INTO raid_grants (player_id, raid_id, difficulty, period) VALUES ($1, $2, $3, $4) ON CONFLICT DO NOTHING RETURNING period", [...key, period]);
			if (!grant.rows.length) continue;
			await addCurrency(q, id, amount, 0, period === "first" ? "raid_first" : "raid_daily", battle);
			reward += amount;
		}
		// 하루 몇 번째 승리인가: 날짜#번호 한 줄이 곧 한 번 (같은 플레이어의 요청은 lockPlayer 가 한 줄로 세운다)
		const cleared = Number((await q.query<{ n: number }>(
			"SELECT count(*)::int AS n FROM raid_grants WHERE player_id = $1 AND raid_id = $2 AND difficulty = $3 AND period LIKE $4", [...key, rules.start_day + "#%"],
		)).rows[0].n);
		if (rules.clear_reward && cleared < (rules.clears_per_day ?? 0)) {
			await q.query("INSERT INTO raid_grants (player_id, raid_id, difficulty, period) VALUES ($1, $2, $3, $4)", [...key, `${rules.start_day}#${cleared + 1}`]);
			loot = { ...rules.clear_reward };
			await addCurrency(q, id, 0, loot.gems, "raid_clear", battle, loot);
		}
		newRecord = (await q.query(
			`UPDATE raid_records SET best_ms = $5, best_ratio = $6 WHERE player_id = $1 AND raid_id = $2 AND difficulty = $3 AND rules_version = $4
			 AND (best_ms IS NULL OR best_ms > $5 OR (best_ms = $5 AND best_ratio < $6)) RETURNING best_ms`, [...record, ms, ratio],
		)).rows.length > 0;
		// 공개 순위 (docs/RANKING.md): 검증을 지난 승리만, 같은 트랜잭션에서
		await recordRaid(q, id, rules as Rules & { class_id?: string }, ms, ratio, now);
	}
	const receipt = { battle_id: battle, reward, ...loot, new_record: newRecord, start_day: rules.start_day, rules_version: rules.rules_version };
	await q.query("UPDATE battles SET reported_at = $2, raid_result = $3, raid_receipt = $4 WHERE id = $1", [battle, now, JSON.stringify(b), JSON.stringify(receipt)]);
	return receipt;
}
