// 서버 시작: 환경 변수로 설정 (docs/SERVER.md "설정").
//   APPLE_TEAM_ID · APPLE_LOGIN_KEY_ID · APPLE_LOGIN_KEY (.p8 의 base64) = 계정을 지울 때 Apple 로그인을 끊는 열쇠 (비우면 끊지 않는다)
//   RELEASE (배포한 커밋, /v1/health 에 보인다) · DRAIN_SEC (끄라는 신호 뒤 새 요청이 다른 서버로 갈 때까지 기다리는 초)
//   NEWS_WEBHOOK (새 버전 소식을 같이 올릴 디스코드 웹훅, 비우면 안 올린다) · NOTICE_WEBHOOK (점검 · 이벤트, 비우면 NEWS_WEBHOOK) · NEWS_ROLES (부를 역할, update:번호,notice:번호)
//   SERVE_FILE (이 파일이 있을 때만 손님을 받는다, 비우면 늘. 무중단 배포가 쓴다)
//   PORT · HOST · DATABASE_URL (없으면 PGlite) · PGLITE_DIR (memory = 메모리) · DATA_DIR (게임 저장소 뿌리) · ALLOW_TEST_PURCHASE=1 · ALLOW_TEST_LOGIN=1 (가짜 로그인 "test", 개발 서버만) · TRUST_PROXY=1 (Caddy 뒤) · DEV_UNLOCK=1 (잠긴 스테이지도, 개발 서버만) · ADMIN_KEY (운영자 우편 API 열쇠, 비우면 없음) · PUBLIC_URL (바깥 주소, https://api.5defense.com) · GOOGLE_CLIENT_SECRET (Google 웹 로그인, 비우면 없음)
import { existsSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { buildApp, cleanup } from "./app.ts";
import { migrate, openDb } from "./db.ts";
import { loadGameData } from "./gamedata.ts";
import { flushRevocations, makeAppleLogin } from "./apple_login.ts";
import { makeIdentityVerifier } from "./identity.ts";
import { newsRoles } from "./live.ts";
import { makeStoreVerifier } from "./stores.ts";

const here = dirname(fileURLToPath(import.meta.url));
const env = process.env;
const pgliteDir = env.PGLITE_DIR === "memory" ? "" : (env.PGLITE_DIR ?? join(here, "..", ".data", "pglite"));
const db = await openDb(env.DATABASE_URL ?? "", pgliteDir);
const applied = await migrate(db, join(here, "..", "migrations"));
const data = loadGameData(resolve(env.DATA_DIR ?? join(here, "..", "..")));
const identity = makeIdentityVerifier({ data, allowTest: env.ALLOW_TEST_LOGIN === "1", now: () => new Date() });
const audiences = ((data.balance.account as Record<string, unknown> | undefined)?.apple_audiences ?? []) as string[];
const apple = makeAppleLogin({ teamId: env.APPLE_TEAM_ID ?? "", keyId: env.APPLE_LOGIN_KEY_ID ?? "", key: env.APPLE_LOGIN_KEY ?? "", clientId: audiences[0] ?? "", now: () => new Date() });
let leaving = false;
const app = await buildApp({ data, db, serving: () => !leaving && (!env.SERVE_FILE || existsSync(env.SERVE_FILE)), stores: makeStoreVerifier(env.ALLOW_TEST_PURCHASE === "1", data), identity, apple, logger: true, trustProxy: env.TRUST_PROXY === "1", devUnlock: env.DEV_UNLOCK === "1", adminKey: env.ADMIN_KEY ?? "", discord: { hook: env.NEWS_WEBHOOK ?? "", noticeHook: env.NOTICE_WEBHOOK, roles: newsRoles(env.NEWS_ROLES ?? "") }, webLogin: { clientSecret: env.GOOGLE_CLIENT_SECRET ?? "", publicUrl: env.PUBLIC_URL ?? "" } });
if (applied.length > 0) app.log.info({ applied }, "migrations applied");
const tidy = setInterval(() => {
	cleanup(db, new Date())
		.then((removed) => app.log.info({ removed }, "cleanup"))
		.catch((err: unknown) => app.log.error(err));
	flushRevocations(db, apple).catch((err: unknown) => app.log.error(err));
}, 3600_000);
tidy.unref();
/** 천천히 끄기: 준비 안 됨으로 알리고 → 앞의 Caddy 가 발길을 돌릴 틈을 주고 → 하던 요청을 마치고 → 끈다. 끝나지 않는 요청이 있어도 20초면 나간다 */
const close = async () => {
	if (leaving) return;
	leaving = true;
	clearInterval(tidy);
	const drain = Number(env.DRAIN_SEC ?? 0) * 1000;
	setTimeout(() => process.exit(1), drain + 20_000).unref();
	if (drain > 0) await new Promise((done) => setTimeout(done, drain));
	await app.close();
	await db.close();
	process.exit(0);
};
process.on("SIGINT", close);
process.on("SIGTERM", close);
await app.listen({ port: Number(env.PORT ?? 8787), host: env.HOST ?? "127.0.0.1" });
