// 약관 · 환불 · 개인정보: 한 페이지에 언어별 절(#ko · #en · #ja · #zh · #zh-hant)이 있다.
// 주소에 #언어 가 없으면(게임 안 링크는 /terms/ 처럼 언어 없이 연다) 고른 언어 → 브라우저 언어의 절로 옮기고, 위 바로가기에 지금 절을 표시한다.
(() => {
	const ids = [...document.querySelectorAll("article > section[id]")].map((s) => s.id);
	const links = [...document.querySelectorAll('.langs a[href^="#"]')];
	const mark = () => {
		const now = ids.includes(location.hash.slice(1)) ? location.hash.slice(1) : "ko";
		for (const a of links) a.toggleAttribute("aria-current", a.getAttribute("href") === "#" + now);
		for (const a of links) if (a.hasAttribute("aria-current")) a.setAttribute("aria-current", "true");
	};
	const section = (code) => {
		const v = code.toLowerCase();
		if (v.startsWith("zh")) return /(hant|tw|hk|mo)/.test(v) && ids.includes("zh-hant") ? "zh-hant" : "zh";
		return v.slice(0, 2);
	};
	if (!ids.includes(location.hash.slice(1))) {
		let saved = null;
		try { saved = localStorage.getItem("5defense.lang"); } catch { /* 저장소가 막혀도 브라우저 언어로 */ }
		const wants = [saved, ...(navigator.languages || [navigator.language || ""])].filter(Boolean).map(section);
		const id = wants.find((w) => ids.includes(w));
		if (id && id !== "ko") {
			history.replaceState(null, "", "#" + id);
			document.getElementById(id).scrollIntoView();
		}
	}
	mark();
	addEventListener("hashchange", mark);
})();
