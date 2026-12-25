// DB 바꾸기만 하고 끝난다: 배포(deploy.sh)가 새 서버로 바꾸기 전에 옛 서버가 도는 채로 돌린다. 실패하면 새 서버로 가지 않는다.
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { migrate, openDb } from "./db.ts";

if (!process.env.DATABASE_URL) throw new Error("DATABASE_URL 이 없다");
const db = await openDb(process.env.DATABASE_URL, "");
const applied = await migrate(db, join(dirname(fileURLToPath(import.meta.url)), "..", "migrations"));
console.log(applied.length > 0 ? `DB 바꿈: ${applied.join(" ")}` : "DB 바꿀 것 없음");
await db.close();
