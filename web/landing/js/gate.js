// 첫 그림 전에 정할 것. HTML 안에 쓴 스크립트는 서버 보안 설정(Caddyfile 의 Content-Security-Policy)이 막아서 파일로 둔다.
(() => {
	// 오프닝을 볼지 (깜빡임 없이): 이번 방문에 이미 봤거나 움직임 줄이기면 건너뛴다. ?replay=1 이면 다시
	let seen = false;
	try { seen = sessionStorage.getItem("5defense.intro") === "1"; } catch { /* 저장소가 막혀도 오프닝은 본다 */ }
	const replay = new URLSearchParams(location.search).has("replay");
	const calm = matchMedia("(prefers-reduced-motion: reduce)").matches;
	if ((seen && !replay) || calm) document.documentElement.classList.add("no-intro");
	// 숫자 글꼴은 쓰는 글자만 (시계 · 쿠폰 · CHAPTER), 첫 그림을 기다리게 하지 않고
	const css = document.createElement("link");
	css.rel = "stylesheet";
	css.href = "https://fonts.googleapis.com/css2?family=Fredoka:wght@600;700&display=swap&text=" + encodeURIComponent("0123456789:-?· ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz");
	document.head.append(css);
	// 가로 화면 첫 화면: 왼쪽 글 칸을 그림 높이에 맞춰 같은 비율로 (css/home.css 「가로로 놓인 화면」 의 셈과 같다). 첫 그림 전에 정해 흔들림이 없다
	const fit = () => {
		const w = innerWidth, view = Math.max(620, innerHeight), side = Math.min(110, Math.max(20, w * 0.042));
		const scene = Math.max(w, Math.min((view - 92) * 1.919, (w - side - 322) / 0.648));
		const pich = Math.min(view, scene / 1.919 + 92) - 92;
		document.documentElement.style.setProperty("--kv-k", Math.min(1, Math.max(0.56, pich / 808)).toFixed(3));
	};
	fit();
	addEventListener("resize", fit);
})();
