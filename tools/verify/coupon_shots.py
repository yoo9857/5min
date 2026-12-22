"""쿠폰 화면 증거: 게임 서버(server/, 메모리 DB)를 빈 포트에 띄우고 운영자 API 로 쿠폰을 만든 뒤, 실제 로비의 쿠폰 탭을 그 서버로 조작해 찍는다 (tools/verify/coupon_shots.gd).

  python tools/verify/coupon_shots.py --godot <godot> [--quick]     # 종료 코드 = 어긋난 수 (서버가 못 뜨면 1)

그림: evidence/coupon/<시각>/<언어>_<순서>_<장면>.png + summary.json · server.log · game.log. 창이 잠깐 뜬다 (그림이 필요해 --headless 아님).
5MIN-HEROES 는 마이그레이션 013 이 만든 실제 쿠폰 (보석 300 + 용사 소환권 1장) — 서버에 그대로 있는지 먼저 확인한다. SOON-GIFT 는 찍기용.
"""
import argparse, datetime, json, os, subprocess, sys, urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from server_e2e import ADMIN_KEY, ROOT, admin, free_port, wait_health  # noqa: E402


def main() -> int:
	ap = argparse.ArgumentParser()
	ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
	ap.add_argument("--quick", action="store_true", help="한국어만")
	args = ap.parse_args()
	if not (ROOT / "server/node_modules").exists():
		print("server/node_modules 가 없다 → cd server && npm install")
		return 1
	folder = f"{datetime.datetime.now():%Y-%m-%d_%H%M%S}"
	out = ROOT / "evidence" / "coupon" / folder
	out.mkdir(parents=True, exist_ok=True)
	port = free_port()
	url = f"http://127.0.0.1:{port}"
	env = dict(os.environ, PORT=str(port), HOST="127.0.0.1", PGLITE_DIR="memory", DATABASE_URL="", DEV_UNLOCK="0",
			   ALLOW_TEST_PURCHASE="0", ALLOW_TEST_LOGIN="0", ADMIN_KEY=ADMIN_KEY)
	log = open(out / "server.log", "w", encoding="utf-8")
	server = subprocess.Popen(["node", "src/main.ts"], cwd=ROOT / "server", env=env, stdout=log, stderr=subprocess.STDOUT)
	try:
		if not wait_health(url, 30):
			print(f"서버가 뜨지 않았다 → {out / 'server.log'}")
			return 1
		now = datetime.datetime.now(datetime.timezone.utc)
		at = lambda days: (now + datetime.timedelta(days=days)).isoformat()
		req = urllib.request.Request(url + "/v1/admin/coupons", headers={"x-admin-key": ADMIN_KEY})
		with urllib.request.urlopen(req, timeout=5) as r:
			launch = next((c for c in json.loads(r.read())["coupons"] if c["code"] == "5MIN-HEROES"), None)
		if not launch or (launch["gems"], launch["tickets"], launch["status"]) != (300, "character:1", "live"):
			print(f"5MIN-HEROES 가 마이그레이션 013 과 다르다: {launch}")
			return 1
		admin(url, "/v1/admin/coupons", {"code": "SOON-GIFT", "gems": 100, "starts_at": at(3), "ends_at": at(30)})
		print(f"서버 {url} (메모리 DB) · 쿠폰 2개")
		cmd = [args.godot, "--path", str(ROOT), "res://tools/verify/coupon_shots.tscn", "--", folder] + (["quick"] if args.quick else [])
		game = subprocess.run(cmd, env=dict(os.environ, BACKEND_URL=url), capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=600)
		(out / "game.log").write_text(game.stdout + game.stderr, encoding="utf-8")
		lines = [l for l in (game.stdout + game.stderr).splitlines() if "coupon:" in l or "어긋남" in l or "SCRIPT ERROR" in l]
		print("\n".join(lines))
		print(f"그림: {out}")
		return game.returncode
	finally:
		server.terminate()
		try:
			server.wait(10)
		except subprocess.TimeoutExpired:
			server.kill()
		log.close()


if __name__ == "__main__":
	sys.exit(main())
