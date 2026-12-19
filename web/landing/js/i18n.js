// 언어 바꾸기. 한국어는 HTML 에 그대로 쓰여 있고(원본), 다른 언어는 /i18n/<언어>.json 의 같은 키로 바꿔 끼운다.
//   <p data-i18n="키">한국어</p> · <meta data-i18n-attr="content:키"> · <img data-i18n-attr="alt:키">
//   글자가 그려진 그림(금색 로고): <img src="/img/logo/logo-ko-480.webp" data-i18n-img="ko:780x645 en:780x655 …"> → 파일 이름의 -ko- 를 그 언어로, 크기도 그 언어 것으로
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
	const imgNodes = [...document.querySelectorAll("[data-i18n-img]")];

	function pairs(node) {
		return node.dataset.i18nAttr.split(";").map((p) => p.split(":").map((s) => s.trim()));
	}

	// JSON 을 기다리지 않고 바로 (한국어 로고를 받았다가 바꾸는 시간을 줄인다)
	function images(lang) {
		for (const n of imgNodes) {
			const size = new Map(n.dataset.i18nImg.split(" ").map((p) => p.split(":")));
			const l = size.has(lang) ? lang : "ko";
			for (const a of ["src", "srcset"]) {
				const v = n.getAttribute(a);
				if (v) n.setAttribute(a, v.replace(/-(ko|en|ja|zh)-(\d+)\./g, `-${l}-$2.`));
			}
			[n.width, n.height] = size.get(l).split("x").map(Number);
		}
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
		images(lang);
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
	images(first);
	if (first !== "ko") apply(first);
})();
