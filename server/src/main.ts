// 서버 시작: 환경 변수로 설정 (docs/SERVER.md "설정").
//   PORT · HOST · DATABASE_URL (없으면 PGlite) · PGLITE_DIR (memory = 메모리) · DATA_DIR (게임 저장소 뿌리) · ALLOW_TEST_PURCHASE=1 · ALLOW_TEST_LOGIN=1 (가짜 로그인 "test", 개발 서버만) · TRUST_PROXY=1 (Caddy 뒤) · DEV_UNLOCK=1 (잠긴 스테이지도, 개발 서버만) · ADMIN_KEY (운영자 우편 API 열쇠, 비우면 없음) · PUBLIC_URL (바깥 주소, https://api.5defense.com) · GOOGLE_CLIENT_SECRET (Google 웹 로그인, 비우면 없음)
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { buildApp, cleanup } from "./app.ts";
import { migrate, openDb } from "./db.ts";
import { loadGameData } from "./gamedata.ts";
import { makeIdentityVerifier } from "./identity.ts";
import { makeStoreVerifier } from "./stores.ts";

const here = dirname(fileURLToPath(import.meta.url));
const env = process.env;
const pgliteDir = env.PGLITE_DIR === "memory" ? "" : (env.PGLITE_DIR ?? join(here, "..", ".data", "pglite"));
const db = await openDb(env.DATABASE_URL ?? "", pgliteDir);
const applied = await migrate(db, join(here, "..", "migrations"));
const data = loadGameData(resolve(env.DATA_DIR ?? join(here, "..", "..")));
const identity = makeIdentityVerifier({ data, allowTest: env.ALLOW_TEST_LOGIN === "1", now: () => new Date() });
const app = await buildApp({ data, db, stores: makeStoreVerifier(env.ALLOW_TEST_PURCHASE === "1"), identity, logger: true, trustProxy: env.TRUST_PROXY === "1", devUnlock: env.DEV_UNLOCK === "1", adminKey: env.ADMIN_KEY ?? "", webLogin: { clientSecret: env.GOOGLE_CLIENT_SECRET ?? "", publicUrl: env.PUBLIC_URL ?? "" } });
if (applied.length > 0) app.log.info({ applied }, "migrations applied");
const tidy = setInterval(() => {
	cleanup(db, new Date())
		.then((removed) => app.log.info({ removed }, "cleanup"))
		.catch((err: unknown) => app.log.error(err));
}, 3600_000);
tidy.unref();
const close = async () => {
	clearInterval(tidy);
	await app.close();
	await db.close();
	process.exit(0);
};
process.on("SIGINT", close);
process.on("SIGTERM", close);
await app.listen({ port: Number(env.PORT ?? 8787), host: env.HOST ?? "127.0.0.1" });
