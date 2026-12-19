// 언어 바꾸기. 한국어는 HTML 에 그대로 쓰여 있고(원본), 다른 언어는 /i18n/<언어>.json 의 같은 키로 바꿔 끼운다.
//   <p data-i18n="키">한국어</p> · <meta data-i18n-attr="content:키"> · <img data-i18n-attr="alt:키">
// 고르는 순서: 주소의 ?lang= → 전에 고른 것(브라우저 저장) → 브라우저 언어 → 영어. 키 검사: python web/check.py
(() => {
	const LANGS = ["ko", "en", "ja", "zh"];
	const HTML_LANG = { ko: "ko", en: "en", ja: "ja", zh: "zh-Hans" };
	const STORE_KEY = "5defense.lang";
	const cache = {};
	// 일본어 · 중국어 글꼴은 크다 → 그 언어를 골랐을 때만 부른다 (한국어 · 영어는 /fonts 에 있다: tools/web_fonts.py)
	const FONTS = { ja: "M+PLUS+Rounded+1c:wght@500;800", zh: "ZCOOL+KuaiLe" };

	// <template> 안(스크립트가 꺼내 쓰는 글)까지 바꾼다
	const scopes = [document, ...[...document.querySelectorAll("template")].map((t) => t.content)];
	const textNodes = scopes.flatMap((s) => [...s.querySelectorAll("[data-i18n]")]);
	const attrNodes = scopes.flatMap((s) => [...s.querySelectorAll("[data-i18n-attr]")]);
	const original = new Map(textNodes.map((n) => [n, n.innerHTML]));
	const originalAttr = new Map(attrNodes.map((n) => [n, pairs(n).map(([a]) => [a, n.getAttribute(a)])]));

	function pairs(node) {
		return node.dataset.i18nAttr.split(";").map((p) => p.split(":").map((s) => s.trim()));
	}

	function saved() {
		try { return localStorage.getItem(STORE_KEY); } catch { return null; }
	}
	function save(lang) {
		try { localStorage.setItem(STORE_KEY, lang); } catch { /* 저장 못 해도 이번 화면은 바뀐다 */ }
	}

	function pick() {
		const q = new URLSearchParams(location.search).get("lang");
		if (LANGS.includes(q)) return q;
		const s = saved();
		if (LANGS.includes(s)) return s;
		for (const l of navigator.languages || [navigator.language || ""]) {
			const base = l.toLowerCase().slice(0, 2);
			if (LANGS.includes(base)) return base;
		}
		return "en";
	}

	function font(lang) {
		const old = document.querySelector("link[data-font]") || document.querySelector('link[href*="Rounded"]');
		if (!FONTS[lang] || (old && (!old.dataset.font || old.dataset.font === lang))) return;
		const css = document.createElement("link");
		css.rel = "stylesheet";
		css.dataset.font = lang;
		css.href = `https://fonts.googleapis.com/css2?family=${FONTS[lang]}&display=swap`;
		document.head.append(css);
	}

	async function load(lang) {
		if (lang === "ko") return null;
		if (!cache[lang]) {
			const res = await fetch(`/i18n/${lang}.json`, { cache: "no-cache" });
			if (!res.ok) throw new Error(`i18n ${lang} ${res.status}`);
			cache[lang] = await res.json();
		}
		return cache[lang];
	}

	async function apply(lang) {
		let dict = null;
		try {
			dict = await load(lang);
		} catch (err) {
			console.warn(err);
			lang = "ko";
		}
		for (const n of textNodes) {
			const v = dict?.[n.dataset.i18n];
			n.innerHTML = v ?? original.get(n);
		}
		for (const n of attrNodes) {
			const base = new Map(originalAttr.get(n));
			for (const [attr, key] of pairs(n)) n.setAttribute(attr, dict?.[key] ?? base.get(attr));
		}
		font(lang);
		document.documentElement.lang = HTML_LANG[lang];
		for (const b of document.querySelectorAll("[data-lang]")) b.setAttribute("aria-pressed", String(b.dataset.lang === lang));
		document.dispatchEvent(new CustomEvent("i18n:changed", { detail: { lang } }));
	}

	for (const b of document.querySelectorAll("[data-lang]")) {
		b.addEventListener("click", () => {
			save(b.dataset.lang);
			apply(b.dataset.lang);
		});
	}
	const first = pick();
	if (first !== "ko") apply(first);
})();
