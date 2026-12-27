"""이 컴퓨터의 지금 IP 를 서버 방화벽(Linode Cloud Firewall)의 SSH 규칙에 넣는다: python tools/server_allow.py [--yes]

그냥 부르면 무엇이 바뀌는지만 보이고, --yes 를 붙여야 바꾼다 (bash tools/server.sh allow 가 부른다).
건드리는 것은 22번 포트의 허용 규칙 하나뿐이다: 이 컴퓨터가 전에 넣은 IP 를 빼고 지금 IP 를 넣는다. 다른 컴퓨터의 IP · 다른 규칙은 그대로 다시 보낸다.
열쇠: Linode → 프로필 → API Tokens → Personal Access Token, 권한은 Firewalls 만 Read/Write. 저장소 밖 ~/.5min/linode.token 에 (읽기 권한은 나만).
"""
import ipaddress, json, os, sys, urllib.error, urllib.request
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8")
HOME = Path(os.environ.get("FIVEMIN_HOME", Path.home() / ".5min"))
API = "https://api.linode.com/v4/networking/firewalls"
FIREWALL = "min-firewall"
WHERE = "https://cloud.linode.com/firewalls"


def my_ip() -> str:
    with urllib.request.urlopen("https://api.ipify.org", timeout=10) as got:
        return str(ipaddress.IPv4Address(got.read().decode().strip()))


def call(method: str, path: str, body=None):
    token = HOME / "linode.token"
    if not token.exists():
        raise SystemExit(f"열쇠가 없다: {token}\n  만드는 법은 이 파일의 머리말. 지금 한 번만 손으로 하려면 {WHERE} → {FIREWALL} → 22번 규칙에 {my_ip()}/32 를 더한다.")
    ask = urllib.request.Request(API + path, method=method, data=None if body is None else json.dumps(body).encode(),
                                 headers={"Authorization": "Bearer " + token.read_text().strip(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(ask, timeout=30) as got:
            return json.loads(got.read())
    except urllib.error.HTTPError as err:
        raise SystemExit(f"Linode 가 거절함 ({err.code}): {err.read().decode('utf-8', 'replace')[:300]}") from None


def is_ssh(rule: dict) -> bool:
    return rule.get("protocol") == "TCP" and rule.get("action") == "ACCEPT" and str(rule.get("ports", "")).replace(" ", "") == "22"


def change(rules: dict, ip: str, before: str) -> tuple[dict, list[str], list[str]]:
    """규칙 묶음 → (새 묶음, 전의 IP, 새 IP). SSH 규칙이 정확히 하나일 때만 고친다"""
    mine = [r for r in rules.get("inbound") or [] if is_ssh(r)]
    if len(mine) != 1:
        raise SystemExit(f"22번 허용 규칙이 {len(mine)}개다 (하나여야 고친다). 손으로 본다: {WHERE}")
    old = list((mine[0].get("addresses") or {}).get("ipv4") or [])
    if "0.0.0.0/0" in old:
        raise SystemExit("22번이 모든 곳에 열려 있다. 닫는 것은 사람이 정한다")
    new = [a for a in old if a != before] + ([] if f"{ip}/32" in old and before != f"{ip}/32" else [f"{ip}/32"])
    out = json.loads(json.dumps(rules))
    for rule in out["inbound"]:
        if is_ssh(rule):
            rule["addresses"]["ipv4"] = new
    return {k: out[k] for k in ("inbound", "inbound_policy", "outbound", "outbound_policy") if k in out}, old, new


def main() -> int:
    ip, note = my_ip(), HOME / "server_ip"
    before = note.read_text().strip() if note.exists() else ""
    found = [f for f in call("GET", "")["data"] if f["label"] == FIREWALL]
    if len(found) != 1:
        raise SystemExit(f"방화벽 {FIREWALL} 을 찾지 못함")
    path = f"/{found[0]['id']}/rules"
    rules, old, new = change(call("GET", path), ip, before)
    if set(old) == set(new):
        print(f"이미 들어 있다: {ip}")
    else:
        print(f"{FIREWALL} 22번: 더함 {sorted(set(new) - set(old))} · 뺌 {sorted(set(old) - set(new))} · 그대로 {len(set(old) & set(new))}개")
        if "--yes" not in sys.argv:
            print("바꾸려면 --yes")
            return 0
        call("PUT", path, rules)
        print("바꿨다")
    note.write_text(f"{ip}/32")
    return 0


if __name__ == "__main__":
    sys.exit(main())
