// 서버의 안전장치: 요청 제한 통(util.ts makeBuckets) · 트랜잭션 되돌리기(db.ts runTx)
import assert from "node:assert/strict";
import { test } from "node:test";
import { runTx } from "../src/db.ts";
import { makeBuckets } from "../src/util.ts";

test("제한 통: burst 만큼 쓰고, 시간만큼 다시 찬다", () => {
	let t = 0;
	const b = makeBuckets(2, 3, () => new Date(t * 1000));
	assert.deepEqual([1, 2, 3, 4].map(() => b.take("a")), [true, true, true, false]);
	assert.equal(b.take("b"), true, "다른 사람은 막히지 않는다");
	t = 0.5;
	assert.equal(b.take("a"), true);
	assert.equal(b.take("a"), false);
	t = 100;
	assert.equal(b.left("a"), 3, "가득 차면 더 차지 않는다");
});

test("제한 통: 주소를 많이 바꿔 두드려도 막힌 사람이 풀려나지 않고, 통의 수에는 끝이 있다", () => {
	let t = 0;
	const b = makeBuckets(0.001, 2, () => new Date(t * 1000), 100);
	for (let i = 0; i < 95; i++) b.take(`old${i}`);
	b.take("bad"); b.take("bad");
	assert.equal(b.take("bad"), false);
	for (let i = 0; i < 40; i++) { t += 0.001; b.take(`new${i}`); }
	assert.ok(b.size <= 100, `${b.size}`);
	assert.equal(b.take("bad"), false, "방금까지 두드리던 열쇠는 남아 있다");
	for (let i = 0; i < 1000; i++) {
		t += 0.001;
		b.take(`more${i}`);
		if (i % 10 === 0) assert.equal(b.take("bad"), false, `막힌 채 계속 두드려도 풀려나지 않는다 (${i})`);
	}
	assert.ok(b.size <= 100, `${b.size}`);
});

const fakeClient = (failing: string[]) => {
	const said: string[] = [];
	const freed: (boolean | undefined)[] = [];
	return {
		said, freed,
		async query(sql: string) {
			said.push(sql);
			if (failing.includes(sql)) throw new Error(`fail ${sql}`);
			return { rows: [] };
		},
		release(broken?: boolean) { freed.push(broken); },
	};
};

test("트랜잭션: 잘 되면 COMMIT, 일이 틀리면 ROLLBACK 하고 연결을 돌려준다", async () => {
	const good = fakeClient([]);
	assert.equal(await runTx(good, async (q) => { await q.query("A"); return 7; }), 7);
	assert.deepEqual([good.said, good.freed], [["BEGIN", "A", "COMMIT"], [false]]);
	const bad = fakeClient(["A"]);
	await assert.rejects(runTx(bad, async (q) => { await q.query("A"); }), /fail A/);
	assert.deepEqual([bad.said, bad.freed], [["BEGIN", "A", "ROLLBACK"], [false]]);
});

test("트랜잭션: 되돌리기마저 실패하면 처음 오류를 던지고 그 연결은 버린다", async () => {
	const lost = fakeClient(["A", "ROLLBACK"]);
	await assert.rejects(runTx(lost, async (q) => { await q.query("A"); }), /fail A/);
	assert.deepEqual(lost.freed, [true]);
});
