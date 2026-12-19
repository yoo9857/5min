// 5defense.com 첫 페이지의 움직임 (설계: docs/WEB_LANDING.md). 의존성 없음 · 움직임 줄이기 설정을 따른다.
(() => {
	const root = document.documentElement;
	const calm = matchMedia("(prefers-reduced-motion: reduce)").matches;
	const $ = (s, el = document) => el.querySelector(s);
	const $$ = (s, el = document) => [...el.querySelectorAll(s)];
	const store = {
		get(k) { try { return sessionStorage.getItem(k); } catch { return null; } },
		set(k, v) { try { sessionStorage.setItem(k, v); } catch { /* 저장 못 해도 화면은 계속 */ } },
	};

	// ── 소리: 기본은 끔. 켜면 로비 음악을 천천히 키운다 (브라우저는 누르기 전에는 소리를 막는다)
	const theme = $("audio.theme");
	const soundButtons = $$(".sound-toggle");
	let soundOn = false;
	function setSound(on) {
		soundOn = on;
		soundButtons.forEach((b) => b.setAttribute("aria-pressed", String(on)));
		if (!theme) return;
		if (on) {
			theme.volume = 0;
			theme.play().then(() => fadeTo(0.45, 500)).catch(() => setSound(false));
		} else fadeTo(0, 300, () => theme.pause());
	}
	function fadeTo(target, ms, done) {
		const from = theme.volume, t0 = performance.now();
		const step = (t) => {
			const k = Math.min(1, (t - t0) / ms);
			theme.volume = from + (target - from) * k;
			if (k < 1) requestAnimationFrame(step); else done?.();
		};
		requestAnimationFrame(step);
	}
	soundButtons.forEach((b) => b.addEventListener("click", () => setSound(!soundOn)));

	// ── 불티: 온빛 · 하늘색 점이 위로 떠오른다. 화면 밖 · 탭이 숨으면 멈춘다
	function sparks(canvas, count) {
		const ctx = canvas.getContext("2d");
		let w = 0, h = 0, dots = [], running = false, burst = 0;
		const fit = () => {
			const r = canvas.getBoundingClientRect(), dpr = Math.min(2, devicePixelRatio || 1);
			w = r.width; h = r.height; canvas.width = w * dpr; canvas.height = h * dpr; ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
		};
		const spawn = (d = {}) => Object.assign(d, { x: Math.random() * w, y: h * (0.4 + Math.random() * 0.7), r: 1.5 + Math.random() * 2, v: 0.2 + Math.random() * 0.5,
			drift: (Math.random() - 0.5) * 0.3, a: 0, warm: Math.random() < 0.6 });
		const frame = () => {
			if (!running) return;
			ctx.clearRect(0, 0, w, h);
			const boost = 1 + burst * 2.8; burst *= 0.95;
			for (const d of dots) {
				d.y -= d.v * boost; d.x += d.drift * boost; d.a = Math.min(1, d.a + 0.02);
				if (d.y < -10) spawn(d), d.y = h + 10;
				ctx.beginPath(); ctx.arc(d.x, d.y, d.r, 0, Math.PI * 2);
				ctx.fillStyle = d.warm ? `rgba(255,207,112,${0.75 * d.a})` : `rgba(103,240,255,${0.7 * d.a})`;
				ctx.shadowBlur = 10; ctx.shadowColor = d.warm ? "#ffcf70" : "#67f0ff"; ctx.fill();
			}
			requestAnimationFrame(frame);
		};
		const api = {
			start() { if (running || calm) return; running = true; fit(); if (!dots.length) dots = Array.from({ length: count }, () => spawn()); requestAnimationFrame(frame); },
			stop() { running = false; },
			burst() { burst = 1; },
		};
		addEventListener("resize", () => running && fit());
		return api;
	}
	const many = matchMedia("(min-width: 1024px)").matches ? 36 : 18;

	// ── 오프닝 (7.8초): 마법진 → 05:00 → 04:59 충격파 → 키아트 공개 → 레터박스 → 넘김
	const intro = $("#intro");
	if (intro && !root.classList.contains("no-intro")) {
		document.body.classList.add("locked");
		const fx = sparks($(".intro-sparks", intro), many);
		fx.start();
		const timers = [];
		const at = (ms, fn) => timers.push(setTimeout(fn, ms));
		const end = (fast) => {
			timers.forEach(clearTimeout);
			store.set("5defense.intro", "1");
			intro.classList.add("leaving");
			setTimeout(() => { intro.classList.add("done"); fx.stop(); document.body.classList.remove("locked"); kvIn(); }, fast ? 250 : 450);
		};
		at(400, () => intro.classList.add("b1"));
		at(1600, () => intro.classList.add("b2"));
		at(2450, () => { $(".t-min", intro).textContent = "04"; $(".t-sec", intro).textContent = "59"; intro.classList.add("tick"); fx.burst(); });
		at(2900, () => intro.classList.add("b3"));
		at(4800, () => intro.classList.add("b4"));
		at(6500, () => end(false));
		$(".intro-skip", intro).addEventListener("click", () => end(true));
		addEventListener("keydown", (e) => { if (e.key === "Escape" && !intro.classList.contains("done")) end(true); });
		$(".intro-skip", intro).focus({ preventScroll: true });
	} else kvIn();
	$(".replay")?.addEventListener("click", () => { location.href = location.pathname + "?replay=1"; });

	// ── 키 비주얼: 잉크 지도에서 색이 번진다 (css wash) · 마우스를 따라 그림이 아주 조금 움직인다
	function kvIn() {
		const kv = $(".kv"), color = $(".kv-color", kv), img = $("img", color);
		const wake = () => kv.classList.add("awake");
		(img.decode ? img.decode() : Promise.resolve()).then(wake, wake);
		color.addEventListener("animationend", () => kv.classList.add("painted"), { once: true });
		if (calm || !matchMedia("(hover: hover) and (min-width: 900px) and (min-aspect-ratio: 1/1)").matches) return;
		const scene = $(".kv-scene", kv);
		kv.addEventListener("pointermove", (e) => scene.style.setProperty("--px", (0.5 - e.clientX / innerWidth).toFixed(3)));
	}

	// ── 머리: 내리면 단단해지고, 읽은 만큼 막대가 차고, 지금 섹션에 밑줄
	const header = $("header.top");
	const bar = $(".progress", header);
	const onScroll = () => {
		header.classList.toggle("solid", scrollY > 80);
		const max = document.documentElement.scrollHeight - innerHeight;
		bar.style.setProperty("--p", max > 0 ? (scrollY / max).toFixed(4) : 0);
	};
	addEventListener("scroll", onScroll, { passive: true }); onScroll();
	const links = new Map($$(".anchors a").map((a) => [a.hash.slice(1), a]));
	const spy = new IntersectionObserver((es) => es.forEach((e) => {
		if (e.isIntersecting) links.forEach((a, id) => a.classList.toggle("on", id === e.target.id));
	}), { rootMargin: "-45% 0px -50% 0px" });
	$$("main .sec[id]").forEach((s) => spy.observe(s));

	// ── 가까워지면 한 번: 무거운 그림은 그 구역에 다다르기 조금 전에 부른다
	function near(el, fn) {
		const io = new IntersectionObserver((es) => { if (es.some((e) => e.isIntersecting)) { io.disconnect(); fn(); } }, { rootMargin: "700px 0px" });
		io.observe(el);
	}

	// ── 나타나기
	const reveal = new IntersectionObserver((es) => es.forEach((e) => {
		if (e.isIntersecting) { e.target.classList.add("in"); reveal.unobserve(e.target); }
	}), { threshold: 0.15 });
	$$(".reveal").forEach((el) => reveal.observe(el));

	// ── 5분의 규칙: 흐른 시간(0~300초)에 따라 시계 · 설명 · 보급 카드
	const rules = $("#rules");
	const beats = $$("li", $("#rule-beats").content).map((li) => ({
		at: Number(li.dataset.at), supply: li.hasAttribute("data-supply"), danger: li.hasAttribute("data-danger"), win: li.hasAttribute("data-win"), node: li,
	}));
	const slider = $(".clock-slider", rules), num = $(".clock-num", rules), fill = $(".clock-ring .fill", rules);
	const supply = $(".supply", rules), cards = $(".cards", rules);
	const steps = $(".clock-steps", rules);
	const scenes = $$(".scenes picture", rules), track = $(".timeline", rules);
	const CIRC = 2 * Math.PI * fill.r.baseVal.value;
	fill.style.strokeDasharray = CIRC;
	for (const b of beats) {
		const btn = document.createElement("button");
		btn.type = "button"; btn.textContent = $("b", b.node).textContent.split(" ")[0];
		btn.addEventListener("click", () => { stop(); show(b.at); });
		const li = document.createElement("li"); li.append(btn); steps.append(li); b.step = btn;
	}
	// 장면 그림: 지금 것과 다음 것만 받는다 (여섯 장을 한꺼번에 받지 않게)
	let scenesOn = false;
	function fetchScene(i) {
		const img = scenesOn && scenes[i] && $("img[data-src]", scenes[i]);
		if (!img) return;
		const source = $("source", scenes[i]);
		source.srcset = source.dataset.srcset; img.src = img.dataset.src; img.removeAttribute("data-src");
	}
	let current = null;
	near(rules, () => { scenesOn = true; const i = beats.indexOf(current); fetchScene(i); fetchScene(i + 1); });
	function show(elapsed) {
		elapsed = Math.max(0, Math.min(300, Math.round(elapsed)));
		slider.value = elapsed;
		const left = 300 - elapsed;
		num.textContent = `${String(Math.floor(left / 60)).padStart(2, "0")}:${String(left % 60).padStart(2, "0")}`;
		fill.style.setProperty("--off", (CIRC * elapsed / 300).toFixed(2));
		track.style.setProperty("--at", (elapsed / 3).toFixed(2));
		rules.style.setProperty("--pulse", `${(2.4 - 1.6 * elapsed / 300).toFixed(2)}s`);
		const beat = [...beats].reverse().find((b) => elapsed >= b.at) ?? beats[0];
		rules.classList.toggle("danger", elapsed >= 240 && elapsed < 300);
		slider.setAttribute("aria-valuetext", `${num.textContent} · ${$("strong", beat.node).textContent}`);
		if (beat === current) return;
		current = beat;
		beats.forEach((b) => (b === beat ? b.step.setAttribute("aria-current", "step") : b.step.removeAttribute("aria-current")));
		const now = beats.indexOf(beat);
		scenes.forEach((s, i) => s.classList.toggle("on", i === now));
		fetchScene(now); fetchScene(now + 1);
		$(".brief-tag", rules).textContent = $("b", beat.node).textContent;
		$(".brief-title", rules).textContent = $("strong", beat.node).textContent;
		$(".brief-text", rules).textContent = $("span", beat.node).textContent;
		const on = beat.supply && elapsed - beat.at < 60;
		supply.classList.toggle("on", on); supply.setAttribute("aria-hidden", String(!on));
		$$(".card", cards).forEach((c) => (c.tabIndex = on ? 0 : -1));
		cards.classList.remove("picked"); $$(".card", cards).forEach((c) => c.classList.remove("on"));
	}
	$$(".card", cards).forEach((c) => c.addEventListener("click", () => {
		if (!supply.classList.contains("on")) return;
		cards.classList.add("picked"); $$(".card", cards).forEach((x) => x.classList.toggle("on", x === c));
	}));
	slider.addEventListener("input", () => { stop(); show(Number(slider.value)); });
	const play = $(".clock-play", rules);
	let playing = null;
	function stop() { if (playing) cancelAnimationFrame(playing); playing = null; play.setAttribute("aria-pressed", "false"); }
	function run() {
		play.setAttribute("aria-pressed", "true");
		let last = performance.now(), t = Number(slider.value) >= 300 ? 0 : Number(slider.value);
		const step = (now) => {
			t += ((now - last) / 1000) * 18; last = now; // 18배속: 300초를 17초에 (장면마다 3초 남짓)
			show(t);
			if (t >= 300) return stop();
			playing = requestAnimationFrame(step);
		};
		playing = requestAnimationFrame(step);
	}
	play.addEventListener("click", () => (playing ? stop() : run()));
	show(0);
	if (!calm) new IntersectionObserver(([e], io) => { if (e.isIntersecting) { io.disconnect(); setTimeout(run, 500); } }, { threshold: 0.5 }).observe($(".clock", rules));
	document.addEventListener("i18n:changed", () => { const v = Number(slider.value); current = null; show(v); });

	// ── 용사: 열두 명 중 공개한 아이만 그림을 보여 주고 나머지는 카드 뒷면 (공개할 때 여기와 tools/web_img.py 의 HEROES 에 더한다 — 비공개 그림은 웹 폴더에 두지 않는다)
	const REVEALED = ["swordsman", "mage", "knight", "frost_witch", "pyromancer", "priest"];
	const picker = $(".picker"), spot = $(".spot-card"), spotImg = $(".spot-img");
	const heroes = $$("button", $("#hero-list").content).sort((a, b) => Number(!REVEALED.includes(a.dataset.id)) - Number(!REVEALED.includes(b.dataset.id)));
	let chosen = 0, heroesOn = false;
	heroes.forEach((h, i) => {
		const id = h.dataset.id, open = REVEALED.includes(id);
		const btn = document.createElement("button");
		btn.type = "button"; btn.setAttribute("role", "tab"); btn.dataset.id = id;
		if (!open) btn.classList.add("sealed");
		btn.addEventListener("click", () => pick(i));
		btn.addEventListener("keydown", (e) => {
			const d = e.key === "ArrowRight" ? 1 : e.key === "ArrowLeft" ? -1 : 0;
			if (d) { e.preventDefault(); pick((chosen + d + heroes.length) % heroes.length, true); }
		});
		picker.append(btn);
	});
	function pick(i, focus) {
		chosen = i;
		const h = heroes[i], id = h.dataset.id, open = REVEALED.includes(id);
		$$("button", picker).forEach((b, j) => { b.setAttribute("aria-selected", String(j === i)); b.tabIndex = j === i ? 0 : -1; b.setAttribute("aria-label", open || j !== i ? $("b", heroes[j]).textContent : "?"); });
		if (focus) $$("button", picker)[i].focus();
		$(".profile-class").textContent = $("i", h).textContent;
		$(".profile-name").textContent = open ? $("b", h).textContent : "???";
		$(".profile-bio").textContent = open ? $("em", h).textContent : $("#sealed-text").content.textContent;
		if (!heroesOn) return;
		showCard(id, open);
		[heroes[(i + 1) % heroes.length], heroes[(i + heroes.length - 1) % heroes.length]].forEach((n) => REVEALED.includes(n.dataset.id) && load(n.dataset.id));
	}

	// 카드 그림 두 장을 겹쳐 두고, 새 그림을 다 받은 뒤(decode) 위 장으로 올려 교차한다 — 빈 순간 · 깜빡임 없이
	const cache = new Map();
	const wide = () => (spot.getBoundingClientRect().width * (devicePixelRatio || 1) > 420 ? 840 : 420);
	const avif = () => $(".kv-color img").currentSrc.endsWith(".avif"); // 첫 그림을 AVIF 로 받은 브라우저면 카드도
	function load(id) {
		const src = !REVEALED.includes(id) ? "/img/atlas/card-back-560.webp" : avif() ? `/img/heroes/card-${id}-${wide()}.avif` : `/img/heroes/card-${id}-840.webp`;
		if (!cache.has(src)) {
			const im = new Image();
			im.src = src;
			cache.set(src, im.decode().then(() => src, () => src));
		}
		return cache.get(src);
	}
	const layers = [spotImg, spotImg.cloneNode()];
	layers[1].classList.add("back");
	spotImg.after(layers[1]);
	let front = 0, want = "";
	function showCard(id, open) {
		want = id;
		load(id).then((src) => {
			if (want !== id) return;
			const next = layers[1 - front];
			next.src = src;
			next.classList.add("up"); layers[front].classList.remove("up");
			spot.classList.toggle("sealed", !open);
			front = 1 - front;
		});
	}
	spotImg.classList.add("up");
	pick(0);
	near($("#heroes"), () => {
		heroesOn = true;
		$$("button:not(.sealed)", picker).forEach((b) => b.style.setProperty("--thumb", `url(/img/heroes/thumb-${b.dataset.id}-204.webp)`));
		pick(chosen);
	});
	document.addEventListener("i18n:changed", () => pick(chosen));
	if (!calm && matchMedia("(hover: hover) and (pointer: fine)").matches) {
		spot.addEventListener("pointermove", (e) => {
			const r = spot.getBoundingClientRect(), x = (e.clientX - r.left) / r.width - 0.5, y = (e.clientY - r.top) / r.height - 0.5;
			spot.style.setProperty("--ry", `${(x * 12).toFixed(1)}deg`); spot.style.setProperty("--rx", `${(-y * 12).toFixed(1)}deg`);
			spot.style.setProperty("--sa", `${(115 + x * 60).toFixed(0)}deg`);
		});
		spot.addEventListener("pointerleave", () => { spot.style.removeProperty("--rx"); spot.style.removeProperty("--ry"); });
	}

	// ── 룬: 고르면 마법진 색과 설명이 바뀐다
	const chips = $$(".rune-chips button"), descs = $$("span", $("#rune-descs").content);
	const circle = $(".rune-circle"), runeDesc = $(".rune-desc");
	const tower = $(".tower-art"), slots = $$(".slots button");
	// 부품 칸: 가리키거나 고르면 타워의 그 부분이 떠오른다 (css data-on)
	let held = null;
	const lift = (n) => (n === null ? tower.removeAttribute("data-on") : tower.setAttribute("data-on", n));
	slots.forEach((s) => {
		s.setAttribute("aria-pressed", "false");
		s.addEventListener("pointerenter", (e) => { if (e.pointerType === "mouse") lift(s.dataset.part); });
		s.addEventListener("pointerleave", (e) => { if (e.pointerType === "mouse") lift(held); });
		s.addEventListener("click", () => {
			held = held === s.dataset.part ? null : s.dataset.part;
			lift(held);
			slots.forEach((x) => x.setAttribute("aria-pressed", String(x.dataset.part === held)));
		});
	});
	let rune = 0;
	function setRune(i) {
		rune = i;
		chips.forEach((c, j) => { c.setAttribute("aria-checked", String(j === i)); c.tabIndex = j === i ? 0 : -1; });
		for (const el of [circle, tower]) el.style.setProperty("--hue", `${chips[i].dataset.hue}deg`);
		circle.classList.add("boost"); setTimeout(() => circle.classList.remove("boost"), 600);
		runeDesc.textContent = descs[i].textContent;
	}
	chips.forEach((c, i) => {
		c.addEventListener("click", () => setRune(i));
		c.addEventListener("keydown", (e) => {
			const d = e.key === "ArrowRight" || e.key === "ArrowDown" ? 1 : e.key === "ArrowLeft" || e.key === "ArrowUp" ? -1 : 0;
			if (d) { e.preventDefault(); setRune((rune + d + chips.length) % chips.length); chips[rune].focus(); }
		});
	});
	setRune(0);
	document.addEventListener("i18n:changed", () => setRune(rune));

	// ── 챕터: 누르면 펼친다 (봉인된 챕터는 줄거리를 흐리게)
	const chapters = $$(".chapter");
	near($(".chapters"), () => $(".chapters").classList.add("near")); // 배경 그림은 css 가 .near 일 때 부른다
	chapters.forEach((c) => c.addEventListener("click", () => chapters.forEach((x) => x.setAttribute("aria-selected", String(x === c)))));

	// ── 화면 크게 보기
	const lb = $(".lightbox"), lbImg = $("img", lb);
	let opener = null;
	$$(".shot").forEach((s) => s.addEventListener("click", () => {
		opener = s; lbImg.src = s.dataset.full; lbImg.alt = $("span", s).textContent;
		lb.hidden = false; document.body.classList.add("locked"); $(".lb-close", lb).focus();
	}));
	const closeLb = () => { lb.hidden = true; document.body.classList.remove("locked"); opener?.focus(); };
	$(".lb-close", lb).addEventListener("click", closeLb);
	lb.addEventListener("click", (e) => { if (e.target === lb) closeLb(); });
	addEventListener("keydown", (e) => { if (e.key === "Escape" && !lb.hidden) closeLb(); });

	// ── 쿠폰 복사
	const toast = document.createElement("p"); toast.className = "toast"; toast.setAttribute("role", "status"); document.body.append(toast);
	$$("[data-copy]").forEach((b) => b.addEventListener("click", async () => {
		const code = $(b.dataset.copy).textContent.trim();
		try { await navigator.clipboard.writeText(code); } catch { /* 복사가 막힌 브라우저 — 코드는 화면에 보인다 */ }
		toast.textContent = b.dataset.done ?? code;
		toast.classList.add("on"); setTimeout(() => toast.classList.remove("on"), 2500);
	}));
})();
