// API 오류: 게임이 보고 안내를 고르는 짧은 코드 (docs/SERVER.md "오류 코드")
export class ApiError extends Error {
	readonly status: number;
	readonly code: string;

	constructor(status: number, code: string, detail = "") {
		super(detail === "" ? code : `${code}: ${detail}`);
		this.status = status;
		this.code = code;
	}
}
