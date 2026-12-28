// 바깥 서비스(Apple · Google)에 묻기: 5초 안에 답이 없으면 실패, 답이 JSON 이 아니면 빈 묶음
const TIMEOUT_MS = 5000;

export interface Answer {
	status: number;
	body: Record<string, unknown>;
}

export interface Question {
	method?: "GET" | "POST";
	bearer?: string;
	form?: Record<string, string>;
}

export type Ask = (url: string, question?: Question) => Promise<Answer>;

export const ask: Ask = async (url, { method = "GET", bearer, form } = {}) => {
	const res = await fetch(url, {
		method,
		headers: bearer === undefined ? {} : { authorization: `Bearer ${bearer}` },
		body: form === undefined ? undefined : new URLSearchParams(form),
		signal: AbortSignal.timeout(TIMEOUT_MS),
	});
	const raw = await res.text();
	let parsed: unknown = {};
	try {
		parsed = raw === "" ? {} : JSON.parse(raw);
	} catch {
		parsed = {};
	}
	return { status: res.status, body: parsed !== null && typeof parsed === "object" ? (parsed as Record<string, unknown>) : {} };
};
