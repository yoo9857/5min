// 새 서버가 손님을 받아도 되는지 컨테이너 안에서 보는 짧은 검사 (deploy.sh). 읽기만 한다: 계정 · 기록을 만들지 않는다.
//   node src/smoke.ts [커밋]   → 하나라도 틀리면 까닭을 적고 종료 코드 1
import { hashFiles } from "./live.ts";

const base = `http://127.0.0.1:${process.env.PORT ?? 8787}`;
const want = process.argv[2] ?? "";
const ask = async (path: string, headers: Record<string, string> = {}) => {
	const res = await fetch(base + path, { headers, signal: AbortSignal.timeout(5000) });
	return { status: res.status, text: await res.text() };
};
const problems: string[] = [];
const expect = (fine: boolean, what: string) => { if (!fine) problems.push(what); };

try {
	const ready = await ask("/v1/ready");
	const told = JSON.parse(ready.text) as { able: boolean; release: string; data: string };
	// 아직 손님을 받지 않는 자리에서 돌므로 200 이 아니어도 된다. DB 까지 닿는지만
	expect(told.able, `DB 에 닿지 않는다 (${ready.status})`);
	expect(want === "" || told.release === want, `다른 버전이 답한다 (${told.release})`);
	const live = await ask("/v1/live", { "x-app": "android/0.0.1" });
	expect(live.status === 200, `/v1/live ${live.status}`);
	const pack = await ask(`/v1/live/data/${told.data}`);
	expect(pack.status === 200 && hashFiles((JSON.parse(pack.text) as { files: Record<string, string> }).files) === told.data, "표 묶음의 지문이 다르다");
	// 점검 중(503) · 최소 버전(426)이면 그것도 바른 답이다
	const state = await ask("/v1/state", { "x-app": "windows/99.0.0" });
	expect([401, 503].includes(state.status), `/v1/state 가 ${state.status}`);
	const desk = await ask("/admin");
	expect(desk.status === 200 && desk.text.includes("</html>"), `/admin ${desk.status}`);
	expect((await ask("/v1/admin/gate")).status === 401, "열쇠 없이 운영자 길이 열렸다");
} catch (err) {
	problems.push(String(err));
}
if (problems.length > 0) {
	console.error(problems.join("\n"));
	process.exit(1);
}
console.log("검사 통과");
