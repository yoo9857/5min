// 실시간 소식과 데이터 패치 (docs/UPDATES.md). 게임이 로비에서 이따금 묻는다. 로그인하지 않아도 되고, 점검 중에도 열려 있다.
//   GET  /v1/live                    지금 표의 지문 · 새 버전 · 점검 예고 · 공지 (작고, DB 를 두드리지 않는다)
//   GET  /v1/live/data/<지문>         표 묶음 전체. 앱은 지문을 확인한 뒤에만 쓴다. 숫자와 글자뿐이고 코드는 없다 (스토어 규정)
//   GET  /v1/admin/live              공지 · 지금 표 · 버전마다 들어온 사람 (x-admin-key)
//   POST /v1/admin/notices           공지 만들기,  POST /v1/admin/notices/update  { id, active?, ends_at? }
import type { FastifyInstance, FastifyRequest } from "fastify";
import type { Db, Queryable } from "./db.ts";
import { ApiError } from "./errors.ts";
import { appOf, older, VERSION, type GateView } from "./gate.ts";
import { bal, type GameData, type Row } from "./gamedata.ts";
import { body, num, sha256, text } from "./util.ts";

export interface LiveContext {
	db: Db;
	data: GameData;
	now: () => Date;
	adminKey: string;
	sameSecret(given: unknown, secret: string): boolean;
	gate(): GateView;
	/** 공지를 같이 올릴 디스코드 (비우면 디스코드에는 안 올린다) */
	discord: DiscordNews;
	/** 테스트가 가짜로 바꾼다 */
	post?: (url: string, payload: object) => Promise<boolean>;
}

/** 새 버전은 hook, 점검 · 이벤트는 noticeHook (비우면 hook) 으로. roles = 종류마다 부를 역할: 그 알림을 고른 사람에게만 울린다 */
export interface DiscordNews {
	hook: string;
	noticeHook?: string;
	roles?: Record<string, string>;
}

export interface Bundle {
	hash: string;
	deals: string;
	json: string;
}

interface Notice {
	id: number;
	kind: string;
	title: Record<string, string>;
	body: Record<string, string>;
	popup: boolean;
	min_app: string;
	starts_at: Date;
	ends_at: Date;
	active: boolean;
}

/** 확률 · 값 · 보상을 정하는 balance 묶음: 여기가 다르면 앱이 보여 준 것과 서버가 하는 것이 다르다 */
const DEAL_KEYS = ["gacha", "enhance", "aura", "shop"];
const LANGS = ["ko", "en", "ja", "zh"];
const REFRESH_MS = 15_000;
const MAX_SHOWN = 20;
const MAX_TITLE = 60;
const MAX_BODY = 1500;

/** 표 묶음의 지문. 게임의 LivePatch.hash_of 와 같은 셈: 이름 순서로 "이름\n바이트 수\n내용" 을 이어 sha256 */
export function hashFiles(files: Record<string, string>): string {
	return sha256(Object.keys(files).sort().map((name) => `${name}\n${Buffer.byteLength(files[name])}\n${files[name]}`).join(""));
}

export function makeBundle(data: GameData): Bundle {
	const hash = hashFiles(data.files);
	const deals = sha256(JSON.stringify([data.gacha, data.seasons, data.shop, DEAL_KEYS.map((k) => data.balance[k] ?? null)]));
	return { hash, deals, json: JSON.stringify({ hash, app: data.app, needs: Number(bal(data, "app.data_api", 1)), files: data.files }) };
}

export interface Live {
	/** 앱이 든 표의 값 · 확률이 서버와 다르면 409. 돈 · 재화를 쓰는 요청이 부른다 (같은 요청을 다시 보낸 것은 mutate 가 먼저 걸러 준다). q = 그 요청의 트랜잭션 — 연결을 하나 더 빌리면 서로 기다리다 멈춘다 */
	checkDeals(req: FastifyRequest, q: Queryable): Promise<void>;
	hash: string;
}

export async function registerLive(app: FastifyInstance, ctx: LiveContext): Promise<Live> {
	const { db, data, now } = ctx;
	const bundle = makeBundle(data);
	await db.query("INSERT INTO data_releases (hash, deals, app, first_seen) VALUES ($1, $2, $3, $4) ON CONFLICT (hash) DO UPDATE SET deals = $2, app = $3", [bundle.hash, bundle.deals, data.app, now()]);
	const known = new Map<string, string>([[bundle.hash, bundle.deals]]);

	async function checkDeals(req: FastifyRequest, q: Queryable): Promise<void> {
		const hash = req.headers["x-data"];
		if (typeof hash !== "string" || !/^[0-9a-f]{64}$/.test(hash) || hash === bundle.hash) return;
		let deals = known.get(hash);
		if (deals === undefined) {
			deals = (await q.query<{ deals: string }>("SELECT deals FROM data_releases WHERE hash = $1", [hash])).rows[0]?.deals;
			if (deals === undefined) {
				// 운영에 나간 적이 없는 표: 개발 빌드이거나 스토어가 서버보다 먼저 나갔다. 모두를 막는 사고가 되지 않게 지나가고 기록만 남긴다
				req.log.warn({ data: hash.slice(0, 12), app: req.headers["x-app"] }, "모르는 표를 든 앱");
				return;
			}
			if (known.size < 1000) known.set(hash, deals);
		}
		if (deals !== bundle.deals) throw new ApiError(409, "data_outdated");
	}

	const load = async () => (await db.query<Notice>("SELECT * FROM notices WHERE active AND ends_at > $1 ORDER BY starts_at DESC, id DESC LIMIT $2", [now(), MAX_SHOWN * 2])).rows;
	let notices = await load();
	let readAt = Date.now();

	app.get("/v1/live", async (req, reply) => {
		if (Date.now() - readAt > REFRESH_MS) {
			readAt = Date.now();
			notices = await load().catch(() => notices);
		}
		const who = appOf(req.headers["x-app"]);
		const at = now();
		const gate = ctx.gate();
		const latest = who === null ? "" : who.os === "android" ? gate.latest_android : who.os === "ios" ? gate.latest_ios : "";
		reply.header("cache-control", "no-store");
		return {
			now: at.toISOString(),
			data: { hash: bundle.hash, app: data.app, size: Buffer.byteLength(bundle.json) },
			latest: who !== null && latest !== "" && older(who.version, latest) ? latest : "",
			maintenance: gate.from === null ? null : { from: gate.from, until: gate.until },
			notices: notices
				.filter((n) => new Date(n.starts_at) <= at && new Date(n.ends_at) > at && (n.min_app === "" || (who !== null && !older(who.version, n.min_app))))
				.slice(0, MAX_SHOWN)
				.map((n) => ({ id: Number(n.id), kind: n.kind, title: n.title, body: n.body, popup: n.popup, at: new Date(n.starts_at).toISOString() })),
		};
	});

	app.get<{ Params: { hash: string } }>("/v1/live/data/:hash", async (req, reply) => {
		// 배포가 끼어들어 다른 지문을 물으면 404 → 앱은 /v1/live 부터 다시
		if (req.params.hash !== bundle.hash) throw new ApiError(404, "not_found");
		return reply.header("cache-control", "public, max-age=31536000, immutable").type("application/json; charset=utf-8").send(bundle.json);
	});

	const guard = (req: FastifyRequest) => {
		if (ctx.adminKey === "" || !ctx.sameSecret(req.headers["x-admin-key"], ctx.adminKey)) throw new ApiError(401, "unauthorized");
	};
	const view = (n: Notice) => ({ ...n, id: Number(n.id), starts_at: new Date(n.starts_at).toISOString(), ends_at: new Date(n.ends_at).toISOString(), open: n.active && new Date(n.starts_at) <= now() && new Date(n.ends_at) > now() });

	app.get("/v1/admin/live", async (req) => {
		guard(req);
		const list = (await db.query<Notice>("SELECT * FROM notices ORDER BY starts_at DESC, id DESC LIMIT 50")).rows.map(view);
		const apps = (await db.query<{ app: string; n: number }>("SELECT app, sum(players)::int AS n FROM app_days WHERE day > ($1::timestamptz)::date - 7 GROUP BY app ORDER BY n DESC, app LIMIT 30", [now()])).rows;
		const releases = (await db.query<{ hash: string; app: string; first_seen: Date }>("SELECT hash, app, first_seen FROM data_releases ORDER BY first_seen DESC LIMIT 5")).rows;
		return { notices: list, apps, data: { hash: bundle.hash, app: data.app, size: Buffer.byteLength(bundle.json) }, releases, version: process.env.RELEASE ?? "" };
	});

	app.post("/v1/admin/notices", async (req) => {
		guard(req);
		const b = body(req);
		const kind = text(b, "kind", /^(notice|update)$/);
		const title = words(b, "title", MAX_TITLE);
		const lines = words(b, "body", MAX_BODY);
		const starts = b.starts_at === undefined || b.starts_at === "" ? now() : moment(b, "starts_at");
		const ends = moment(b, "ends_at");
		if (ends <= starts || ends <= now()) throw new ApiError(400, "bad_request", "ends_at");
		const minApp = b.min_app === undefined || b.min_app === "" ? "" : text(b, "min_app", VERSION);
		if (b.popup !== undefined && typeof b.popup !== "boolean") throw new ApiError(400, "bad_request", "popup");
		const row = (
			await db.query<Notice>("INSERT INTO notices (kind, title, body, popup, min_app, starts_at, ends_at, created_at) VALUES ($1, $2, $3, $4, $5, $6, $7, $8) RETURNING *", [
				kind, JSON.stringify(title), JSON.stringify(lines), b.popup ?? true, minApp, starts, ends, now(),
			])
		).rows[0];
		notices = await load();
		// 디스코드가 안 되어도 게임 공지는 이미 올라갔다 → 실패는 알려 주기만
		const hook = (kind === "notice" && ctx.discord.noticeHook) || ctx.discord.hook;
		const discord = b.discord !== true ? "off" : hook === "" ? "no_hook" : (await (ctx.post ?? postJson)(hook, discordNews(kind, title, lines, ctx.discord.roles?.[kind]))) ? "sent" : "failed";
		return { notice: view(row), discord };
	});

	app.post("/v1/admin/notices/update", async (req) => {
		guard(req);
		const b = body(req);
		const id = num(b, "id", 1, Number.MAX_SAFE_INTEGER);
		if (b.active !== undefined && typeof b.active !== "boolean") throw new ApiError(400, "bad_request", "active");
		const ends = b.ends_at === undefined ? null : moment(b, "ends_at");
		const row = (await db.query<Notice>("UPDATE notices SET active = COALESCE($2, active), ends_at = COALESCE($3, ends_at) WHERE id = $1 RETURNING *", [id, b.active ?? null, ends])).rows[0];
		if (row === undefined) throw new ApiError(404, "not_found");
		notices = await load();
		return { notice: view(row) };
	});

	return { checkDeals, hash: bundle.hash };
}

/** 디스코드에 올릴 모양: 한국어를 앞에, 있는 언어를 이어서. 알림을 고른 역할만 부르고, 그 밖에는 누구도 부르지 않는다 (글에 @everyone 이 있어도) */
export function discordNews(kind: string, title: Record<string, string>, lines: Record<string, string>, role = ""): object {
	const embeds = LANGS.filter((l) => title[l] !== undefined && lines[l] !== undefined).map((l) => ({ title: title[l], description: lines[l], color: kind === "update" ? 0x3aa6d8 : 0xe8b04a }));
	return { ...(role === "" ? {} : { content: `<@&${role}>` }), embeds: embeds.length > 0 ? embeds : [{ title: title.ko, description: lines.ko }], allowed_mentions: { parse: [], roles: role === "" ? [] : [role] } };
}

/** NEWS_ROLES="update:123,notice:456" → { update: "123", notice: "456" }. 모양이 틀린 것은 버린다 */
export function newsRoles(line: string): Record<string, string> {
	return Object.fromEntries([...line.matchAll(/(notice|update):(\d{5,25})/g)].map((m) => [m[1], m[2]]));
}

async function postJson(url: string, payload: object): Promise<boolean> {
	return fetch(url, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify(payload), signal: AbortSignal.timeout(5000) }).then((r) => r.ok, () => false);
}

/** { ko, en, ja, zh } 글. 한국어는 꼭, 나머지는 있으면 */
function words(b: Row, key: string, max: number): Record<string, string> {
	const given = b[key];
	if (given === null || typeof given !== "object" || Array.isArray(given)) throw new ApiError(400, "bad_request", key);
	const out: Record<string, string> = {};
	for (const lang of LANGS) {
		const line = (given as Row)[lang];
		if (line === undefined || line === "") continue;
		if (typeof line !== "string" || line.trim() === "" || line.length > max) throw new ApiError(400, "bad_request", `${key}.${lang}`);
		out[lang] = line.trim();
	}
	if (out.ko === undefined) throw new ApiError(400, "bad_request", `${key}.ko`);
	return out;
}

function moment(b: Row, key: string): Date {
	const at = new Date(text(b, key));
	if (Number.isNaN(at.getTime())) throw new ApiError(400, "bad_request", key);
	return at;
}
