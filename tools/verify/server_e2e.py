"""게임 ↔ 서버 끝까지 검사: 게임 서버(server/, 메모리 DB)를 빈 포트에 띄우고 게임의 http Backend 로 실제 요청을 보낸다 (tests/server_e2e.gd).

  python tools/verify/server_e2e.py --godot <godot>      # 종료 코드 = 실패 수 (서버가 못 뜨면 1)

준비: cd server && npm install (한 번). 서버 기록은 evidence/server_e2e_<시각>/server.log 에 남는다.
"""
import argparse, datetime, json, os, socket, subprocess, sys, time, urllib.request
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]


def free_port() -> int:
	with socket.socket() as s:
		s.bind(("127.0.0.1", 0))
		return s.getsockname()[1]


def wait_health(url: str, seconds: float) -> bool:
	end = time.time() + seconds
	while time.time() < end:
		try:
			with urllib.request.urlopen(url + "/v1/health", timeout=2) as r:
				return json.loads(r.read()).get("ok") is True
		except OSError:
			time.sleep(0.3)
	return False


ADMIN_KEY = "e2e-admin-key"


def admin(url: str, path: str, payload: dict) -> dict:
	req = urllib.request.Request(url + path, data=json.dumps(payload).encode(), method="POST",
								 headers={"content-type": "application/json", "x-admin-key": ADMIN_KEY})
	with urllib.request.urlopen(req, timeout=5) as r:
		return json.loads(r.read())


def make_coupons(url: str) -> None:
	"""tests/server_e2e.gd 가 등록해 보는 쿠폰 (운영자 API 로, 진짜 운영과 같은 길). 5MIN-HEROES 는 마이그레이션 013 이 이미 만든다"""
	now = datetime.datetime.now(datetime.timezone.utc)
	at = lambda days: (now + datetime.timedelta(days=days)).isoformat()
	admin(url, "/v1/admin/coupons", {"code": "E2E-LATER", "gems": 1, "starts_at": at(3), "ends_at": at(30)})
	admin(url, "/v1/admin/coupons", {"code": "E2E-OLD", "gems": 1, "starts_at": at(-9), "ends_at": at(-1)})
	admin(url, "/v1/admin/coupons", {"code": "E2E-DRAGON", "claws": 2, "scales": 5, "starts_at": at(-1), "ends_at": at(30)})


def main() -> int:
	ap = argparse.ArgumentParser()
	ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
	args = ap.parse_args()
	if not (ROOT / "server/node_modules").exists():
		print("server/node_modules 가 없다 → cd server && npm install")
		return 1
	out = ROOT / "evidence" / f"server_e2e_{datetime.datetime.now():%Y-%m-%d_%H%M%S}"
	out.mkdir(parents=True, exist_ok=True)
	port = free_port()
	url = f"http://127.0.0.1:{port}"
	raid_port = free_port()
	while raid_port == port:
		raid_port = free_port()
	raid_url = f"http://127.0.0.1:{raid_port}"
	env = dict(os.environ, PORT=str(port), HOST="127.0.0.1", PGLITE_DIR="memory", DATABASE_URL="", DEV_UNLOCK="0",
			   ALLOW_TEST_PURCHASE="1", ALLOW_TEST_LOGIN="1", RAID_E2E_PORT=str(raid_port), ADMIN_KEY=ADMIN_KEY)
	log = open(out / "server.log", "w", encoding="utf-8")
	server = subprocess.Popen(["node", "--import", "./test/raid_e2e.ts", "src/main.ts"], cwd=ROOT / "server", env=env, stdout=log, stderr=subprocess.STDOUT)
	try:
		if not wait_health(url, 30) or not wait_health(raid_url, 5):
			print(f"서버가 뜨지 않았다 → {out / 'server.log'}")
			return 1
		print(f"서버 {url} (메모리 DB)")
		make_coupons(url)
		game = subprocess.run([args.godot, "--headless", "--path", str(ROOT), "res://tests/server_e2e.tscn"],
							  env=dict(os.environ, BACKEND_URL=url, RAID_E2E_URL=raid_url, E2E_ADMIN_KEY=ADMIN_KEY), capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=300)
		lines = [l for l in (game.stdout + game.stderr).splitlines() if "PASS" in l or "FAIL" in l or "결과" in l or "SCRIPT ERROR" in l]
		print("\n".join(lines))
		(out / "game.log").write_text(game.stdout + game.stderr, encoding="utf-8")
		(out / "summary.json").write_text(json.dumps({"url": url, "exit": game.returncode, "lines": lines}, ensure_ascii=False, indent="\t"), encoding="utf-8")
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
