"""디스코드 서버를 이 파일에 적힌 모양으로 맞춘다 (docs/COMMUNITY.md). 몇 번을 돌려도 같은 결과이고, 원래 있던 채널 · 역할은 지우지 않는다.

  python tools/discord_setup.py plan      무엇을 만들고 바꿀지만 (디스코드에 아무것도 쓰지 않음)
  python tools/discord_setup.py apply     만든다. 유저 채널은 아직 운영자만 보인다 (비공개)
  python tools/discord_setup.py open      유저에게 연다: 채널 공개 · 첫 화면 안내(언어 · 알림 고르기) 켜기
  python tools/discord_setup.py close     다시 운영자만 보이게
  python tools/discord_setup.py status    지금 상태

봇 토큰은 ~/.5min/discord_bot_token.txt (git 밖). 봇은 서버에 관리자 권한으로 초대되어 있어야 한다. 여러 서버에 있으면 --guild "서버 이름".
만든 웹훅 주소는 ~/.5min/discord_webhooks.json 에만 적는다 (주소를 아는 사람은 누구나 글을 올릴 수 있으므로 화면에 찍지 않는다).
"""
import argparse, base64, hashlib, io, json, os, re, sys, time, urllib.error, urllib.request, uuid
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import discord_art as art
import discord_boards as boards

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
HOME = Path(os.environ.get("FIVEMIN_HOME", Path.home() / ".5min"))
ROOT = art.ROOT
API = os.environ.get("DISCORD_API", "https://discord.com/api/v10")

TEXT, VOICE, CATEGORY, NEWS, FORUM = 0, 2, 4, 5, 15
VIEW, SEND, REACT, EMBED, ATTACH, HISTORY = 1 << 10, 1 << 11, 1 << 6, 1 << 14, 1 << 15, 1 << 16
THREAD_NEW, THREAD_SEND, CONNECT, SPEAK, NICK = 1 << 35, 1 << 38, 1 << 20, 1 << 21, 1 << 26
CARDS = 1 << 15  # 글을 판 · 그림 · 단추로 (Components V2)
KICK, BAN, MUTE, AUDIT, MSG_MANAGE, THREAD_MANAGE, NICKS = 1 << 1, 1 << 2, 1 << 40, 1 << 7, 1 << 13, 1 << 34, 1 << 27
EVERYONE = VIEW | SEND | REACT | EMBED | ATTACH | HISTORY | THREAD_NEW | THREAD_SEND | CONNECT | SPEAK | NICK

STAFF = "운영자"
HELPER = "도우미"
ROLES = [
	{"name": STAFF, "color": 0xE8B04A, "hoist": True, "permissions": EVERYONE | KICK | BAN | MUTE | AUDIT | MSG_MANAGE | THREAD_MANAGE | NICKS},
	{"name": HELPER, "color": 0x58C1E0, "hoist": True, "mentionable": True, "permissions": EVERYONE | MUTE | MSG_MANAGE | THREAD_MANAGE},
	# 명예 역할: 권한은 없고 이름 색만. 운영자가 손으로 준다 (boards.WELCOME_HONOR)
	{"name": "잿불룡 사냥꾼", "color": 0xFF6A4A, "permissions": 0},
	{"name": "긴 밤의 주인", "color": 0x9D7BFF, "permissions": 0},
	{"name": "창작자", "color": 0xFF9EC4, "permissions": 0},
	{"name": "버그 사냥꾼", "color": 0x7ED36B, "permissions": 0},
	{"name": "업데이트 알림", "color": 0, "mentionable": False, "permissions": 0},
	{"name": "이벤트 알림", "color": 0, "mentionable": False, "permissions": 0},
	{"name": "한국어", "color": 0, "permissions": 0},
	{"name": "English", "color": 0, "permissions": 0},
	{"name": "日本語", "color": 0, "permissions": 0},
	{"name": "中文", "color": 0, "permissions": 0},
]

# (이름, 종류, 설명, 더). read = 읽기만 (운영자 · 웹훅만 쓴다), "talk" = 새 글은 못 쓰지만 댓글은 된다. gallery = 포럼을 그림판으로
PUBLIC = [
	("안내", [
		("어서오세요", TEXT, "처음 오셨나요? 여기에서 시작해요.", {"read": True}),
		("규칙", TEXT, "모두가 즐겁게 지내기 위한 약속이에요.", {"read": True}),
		("공지", NEWS, "점검 · 이벤트 소식. [팔로우]하면 내 서버에서도 받아 볼 수 있어요.", {"read": True}),
		("업데이트", NEWS, "새 버전과 바뀐 점이 올라와요.", {"read": True}),
		("용사-도감", FORUM, "꼬마 용사들을 만나 보세요. 댓글로 좋아하는 용사 이야기를 나눠요.", {"read": "talk", "gallery": True}),
	]),
	("이야기", [
		("자유-대화", TEXT, "무엇이든 편하게 이야기해요.", {}),
		("공략-팁", FORUM, "타워 배치, 용사 조합, 스테이지 공략을 나눠요.", {"tags": ["이야기 모드", "무한 모드", "보스", "용사 · 무기", "타워"]}),
		("자랑하기", TEXT, "신기록 · 뽑기 결과 · 멋진 장면을 올려 주세요.", {"slow": 10}),
		("팬아트", FORUM, "직접 그리거나 만든 것을 올려 주세요. 남의 작품은 허락과 출처가 필요해요.", {"tags": ["그림", "만들기", "움짤 · 영상", "글"], "gallery": True}),
		("친구-초대", TEXT, "게임의 초대 코드(8자리)를 나눠요. 16자리 인계 코드는 절대 올리지 마세요!", {"slow": 21600}),
	]),
	("도움", [
		("질문", FORUM, "모르는 것을 물어보세요. 해결되면 [해결됨]을 붙여 주세요.", {"tags": ["해결됨", "계정", "결제", "플레이"]}),
		("버그-신고", FORUM, "기기 이름 · 게임 버전(설정 맨 아래) · 어떻게 하면 생기는지를 적어 주세요. 계정 정보는 올리지 마세요.", {"tags": ["확인 중", "고침", "Android", "iOS", "PC"]}),
		("건의", FORUM, "이런 게 있으면 좋겠어요! 마음에 드는 글에는 👍 를 눌러 주세요.", {"tags": ["검토 중", "반영", "용사", "타워", "편의"], "react": "👍"}),
	]),
	("글로벌", [
		("english", TEXT, "Chat in English.", {}),
		("日本語", TEXT, "日本語で話しましょう。", {}),
		("中文", TEXT, "用中文聊天吧。", {}),
	]),
	("음성", [("모여라", VOICE, "", {})]),
]
PRIVATE = ("운영", [
	("서버-경고", TEXT, "게임 서버 이상 · 백업 · 인증서 경고 (자동)", {}),
	("배포-기록", TEXT, "서버 배포 시작 · 끝 · 되돌림 (자동)", {}),
	("신고-기록", TEXT, "자동 관리가 막은 글과 안전 알림", {}),
	("디스코드-소식", TEXT, "디스코드가 커뮤니티 운영자에게 보내는 안내", {}),
	("운영-회의", TEXT, "운영자끼리 이야기하는 곳", {}),
])
# 화면에 보이는 이름. 도구와 문서는 왼쪽 이름을 쓴다. 옛 모양도 알아보도록 셋째부터 적는다
SHOW = {
	"안내": ("✦ 안내 · INFO", "📌 안내"), "이야기": ("✦ 이야기 · TALK", "💬 이야기"), "도움": ("✦ 도움 · HELP", "🛟 도움"), "글로벌": ("✦ 글로벌 · GLOBAL", "🌐 Global"), "음성": ("✦ 음성 · VOICE", "🔊 음성"), "운영": ("✦ 운영 · STAFF", "🔒 운영"),
	"어서오세요": ("👋┃어서오세요",), "규칙": ("📜┃규칙",), "공지": ("📢┃공지",), "업데이트": ("🔧┃업데이트",), "용사-도감": ("📖┃용사-도감",),
	"자유-대화": ("💬┃자유-대화",), "공략-팁": ("🧭┃공략-팁",), "자랑하기": ("🏆┃자랑하기",), "팬아트": ("🎨┃팬아트",), "친구-초대": ("🎁┃친구-초대",),
	"질문": ("❓┃질문",), "버그-신고": ("🐛┃버그-신고",), "건의": ("💡┃건의",), "english": ("🌎┃english",), "日本語": ("🌸┃日本語",), "中文": ("🐼┃中文",), "모여라": ("🔊┃모여라",),
	"서버-경고": ("🚨┃서버-경고",), "배포-기록": ("📦┃배포-기록",), "신고-기록": ("🛡️┃신고-기록",), "디스코드-소식": ("📨┃디스코드-소식",), "운영-회의": ("🗣️┃운영-회의",),
}
KEYS = {old: key for key, names in SHOW.items() for old in names}
# 디스코드가 서버를 만들 때 넣어 준 칸. 우리 채널과 겹치므로 지우지는 않고 늘 숨긴다 (서버 주인에게만 보임)
OLD = ("채팅 채널", "음성 채널")
# 웹훅 이름 → 채널, .env 의 열쇠
HOOKS = {"5min 서버": ("서버-경고", "ALERT_WEBHOOK"), "5min 배포": ("배포-기록", "DEPLOY_WEBHOOK"), "5분만 버텨! 소식": ("업데이트", "NEWS_WEBHOOK"), "5분만 버텨! 공지": ("공지", "NOTICE_WEBHOOK")}
# 게임 서버가 소식을 올릴 때 부를 역할 (server/src/live.ts newsRoles)
NEWS_ROLES = {"update": "업데이트 알림", "notice": "이벤트 알림"}

# 그림: 파일 · 자를 곳(왼쪽, 위, 오른쪽, 아래) · 크기. 봇은 네바 얼굴이라 서버 아이콘(피아 · 네바)과 작은 크기에서도 구별된다
PICTURES = {
	"server": ("art/app/icon_1024.png", None, (512, 512)),
	"bot": ("art/app/icon_1024.png", (524, 540, 1008, 1024), (640, 640)),
	"banner": ("art/app/launch/heroes_wide.webp", (0, 215, 2560, 1119), (1360, 480)),
}
HOOK_PICTURE = {"5min 서버": "bot", "5min 배포": "bot", "5분만 버텨! 소식": "server", "5분만 버텨! 공지": "server"}
ABOUT = "《5분만 버텨!》 공식 커뮤니티 — 소식 · 공략 · 버그 신고 · 건의"

AUTOMOD = [
	{"name": "도배 막기", "trigger_type": 3, "trigger_metadata": {}, "say": "도배로 보여서 막았어요."},
	{"name": "한꺼번에 부르기 막기", "trigger_type": 5, "trigger_metadata": {"mention_total_limit": 5, "mention_raid_protection_enabled": True}, "say": "한 번에 너무 많은 사람을 불렀어요.", "timeout": 600},
	{"name": "나쁜 말 막기", "trigger_type": 4, "trigger_metadata": {"presets": [1, 2, 3]}, "say": "쓸 수 없는 말이 들어 있어요."},
	{"name": "초대 링크 · 계정 거래 막기", "trigger_type": 1, "trigger_metadata": {"keyword_filter": ["*discord.gg/*", "*discord.com/invite/*", "*계정 팝니다*", "*계정 삽니다*", "*계정 판매*", "*대리 충전*", "*핵 판매*"]}, "say": "초대 링크와 거래 글은 올릴 수 없어요."},
	{"name": "개인정보 막기", "trigger_type": 1, "trigger_metadata": {"regex_patterns": [r"\b01[016789][-. ]?\d{3,4}[-. ]?\d{4}\b", r"\b\d{6}[- ]?[1-4]\d{6}\b", r"(?i)\b[a-hj-np-z2-9]{4}(-[a-hj-np-z2-9]{4}){3}\b"]}, "say": "전화번호 · 주민등록번호 · 인계 코드처럼 보여서 막았어요. 개인정보는 올리지 마세요."},
	{"name": "사기 링크 막기", "trigger_type": 1, "trigger_metadata": {"keyword_filter": ["*free nitro*", "*nitro free*", "*무료 니트로*", "*discord-gift*", "*discordgift*", "*dlscord*", "*discorcl*", "*steamcommunlty*", "*steancommunity*", "*steamcomunity*", "*무료 보석 생성*", "*보석 생성기*", "*gem generator*"]}, "say": "사기 링크로 보여서 막았어요. 누르거나 로그인하지 마세요."},
	# 이름으로 운영자인 척하면 바꿀 때까지 말할 수 없다
	{"name": "운영자 사칭 이름 막기", "trigger_type": 6, "trigger_metadata": {"keyword_filter": ["*운영자*", "*운영진*", "*운영팀*", "*관리자*", "*official staff*", "*moderator*", "*管理员*", "*運営*"]}, "say": ""},
]
# 욕설(한 · 日 · 中)은 게임의 닉네임 금칙어를 같이 쓴다: 디스코드 기본 목록은 영어 위주다. 아래는 닉네임에는 못 쓰지만 대화에서는 평범한 말 ("보지 못했어요", "운영자님", "날씨 바뀌면")
CHAT_OK = {"보지", "자지", "씨바", "운영자", "관리자", "운영팀", "개발자", "運営", "管理员", "官方"}
SWEAR = [w for w in json.loads((ROOT / "data/config/balance.json").read_text(encoding="utf-8"))["nickname"]["banned"] if not w.isascii() and w not in CHAT_OK]
AUTOMOD.append({"name": "욕설 막기 (한 · 日 · 中)", "trigger_type": 1, "trigger_metadata": {"keyword_filter": [f"*{w}*" for w in SWEAR], "allow_list": ["*시발점*", "*시발역*"]}, "say": "쓸 수 없는 말이 들어 있어요."})

# 커뮤니티를 켜면 목록에 보이는 디스코드의 느슨한 기본값. 진짜 규칙이 아니라 고칠 수는 없고(404), 같은 종류를 새로 만들면 그것으로 바뀐다
DISCORD_MADE = {"Block Mention Spam"}


class Discord:
	def __init__(self, token: str, write: bool):
		self.token, self.write, self.did = token, write, 0

	def call(self, method: str, path: str, body=None, files: dict | None = None, missing=None):
		"""files = { 이름: 내용 }: 그림을 함께 보낸다. missing = 아직 없으면(404) 대신 돌려줄 것"""
		data, kind = None if body is None else json.dumps(body).encode(), "application/json"
		if files:
			mark = uuid.uuid4().hex
			parts = [("name=\"payload_json\"\r\nContent-Type: application/json", data)] if "sticker" not in path else [(f'name="{k}"', str(v).encode()) for k, v in body.items()]
			parts += [(f'name="{"file" if "sticker" in path else f"files[{i}]"}"; filename="{name}"\r\nContent-Type: image/{name.rsplit(".", 1)[1]}', raw) for i, (name, raw) in enumerate(files.items())]
			data = b"".join(f"--{mark}\r\nContent-Disposition: form-data; {head}\r\n\r\n".encode() + raw + b"\r\n" for head, raw in parts) + f"--{mark}--\r\n".encode()
			kind = f"multipart/form-data; boundary={mark}"
		for _ in range(6):
			req = urllib.request.Request(API + path, data=data, method=method, headers={
				"Authorization": "Bot " + self.token, "Content-Type": kind, "User-Agent": "DiscordBot (https://discord.com/developers, 1.0)", "X-Audit-Log-Reason": "discord_setup"})
			try:
				with urllib.request.urlopen(req, timeout=60) as res:
					raw = res.read()
					return json.loads(raw) if raw else None
			except urllib.error.HTTPError as err:
				raw = err.read().decode("utf-8", "replace")
				if err.code == 429:
					time.sleep(float(json.loads(raw).get("retry_after", 1)) + 0.1)
					continue
				if err.code == 404 and missing is not None:
					return missing
				raise SystemExit({401: "토큰이 틀렸다 → 개발자 페이지에서 Reset Token 뒤 파일에 다시", 403: f"봇에게 권한이 없다 ({path}) → 관리자 권한으로 다시 초대"}.get(err.code, f"디스코드가 거절했다 {err.code} {method} {path}: {raw[:400]}"))
		raise SystemExit("디스코드가 계속 기다리라고 한다. 잠시 뒤 다시")

	def change(self, what: str, method: str, path: str, body=None, files: dict | None = None):
		"""바꾸는 요청. plan 이면 무엇을 할지만 적는다"""
		self.did += 1
		print(("· " if self.write else "할 일: ") + what)
		return self.call(method, path, body, files) if self.write else None


def differs(now: dict, want: dict) -> dict:
	"""지금과 다른 칸만"""
	return {k: v for k, v in want.items() if (str(now.get(k)) if k == "permissions" else now.get(k)) != (str(v) if k == "permissions" else v)}


def find_guild(d: Discord, name: str) -> dict:
	mine = d.call("GET", "/users/@me/guilds")
	picked = [g for g in mine if name in ("", g["name"])]
	if len(picked) != 1:
		raise SystemExit("봇이 어느 서버에도 없다 → 초대 주소로 서버에 넣는다" if not mine else f"서버를 하나 고른다: --guild {[g['name'] for g in mine]}")
	return d.call("GET", f"/guilds/{picked[0]['id']}")


def rooms_of(d: Discord, guild: dict) -> list:
	"""채널 목록. key = 이 파일의 이름 (보이는 이름이 무엇이든)"""
	rows = d.call("GET", f"/guilds/{guild['id']}/channels")
	for c in rows:
		c["key"] = KEYS.get(c["name"], c["name"])
	return rows


def set_roles(d: Discord, guild: dict) -> dict:
	have = {r["name"]: r for r in d.call("GET", f"/guilds/{guild['id']}/roles")}
	for role in ROLES:
		want = {**role, "permissions": str(role["permissions"])}
		if role["name"] not in have:
			made = d.change(f"역할 만들기 「{role['name']}」", "POST", f"/guilds/{guild['id']}/roles", want)
			have[role["name"]] = made or {"id": "0", **want}
		elif diff := differs(have[role["name"]], want):
			d.change(f"역할 고치기 「{role['name']}」 {list(diff)}", "PATCH", f"/guilds/{guild['id']}/roles/{have[role['name']]['id']}", diff)
	base = next(r for r in have.values() if r["id"] == guild["id"])
	if str(base["permissions"]) != str(EVERYONE):
		d.change("모두의 기본 권한: 읽기 · 쓰기 · 사진 · 음성만 (@everyone 부르기 · 초대 만들기는 끔)", "PATCH", f"/guilds/{guild['id']}/roles/{guild['id']}", {"permissions": str(EVERYONE)})
	# 서버 주인이 곧 운영자: 이름이 멤버 목록 맨 위에 보여야 규칙 글의 안내가 맞는다
	owner = d.call("GET", f"/guilds/{guild['id']}/members/{guild['owner_id']}")
	if have[STAFF]["id"] not in owner["roles"]:
		d.change(f"서버 주인에게 「{STAFF}」 역할", "PUT", f"/guilds/{guild['id']}/members/{guild['owner_id']}/roles/{have[STAFF]['id']}")
	return {name: r["id"] for name, r in have.items()}


def overwrites(guild: dict, roles: dict, read: bool | str, shut: bool) -> list:
	deny = (VIEW if shut else 0) | ((SEND | THREAD_NEW | (0 if read == "talk" else THREAD_SEND)) if read else 0)
	out = [{"id": guild["id"], "type": 0, "allow": "0", "deny": str(deny)}] if deny else []
	staff = VIEW | SEND | HISTORY | THREAD_SEND | THREAD_NEW | EMBED | ATTACH | CONNECT | SPEAK
	out += [{"id": roles[STAFF], "type": 0, "allow": str(staff), "deny": "0"}]
	if not read:
		out += [{"id": roles[HELPER], "type": 0, "allow": str(staff), "deny": "0"}]
	return out


def same_overwrites(a: list, b: list) -> bool:
	key = lambda rows: sorted((o["id"], str(o["allow"]), str(o["deny"])) for o in rows if str(o["allow"]) != "0" or str(o["deny"]) != "0")
	return key(a) == key(b)


def set_channels(d: Discord, guild: dict, roles: dict, tree: list, shut: bool, known: list) -> dict:
	"""칸(카테고리)마다 채널을 맞춘다 → { 이름: id }"""
	ids = {}
	for cat_name, rooms in tree:
		cat = next((c for c in known if c["type"] == CATEGORY and c["key"] == cat_name), None)
		perms = overwrites(guild, roles, False, shut)
		if cat is None:
			cat = d.change(f"칸 만들기 「{cat_name}」" + (" (운영자만 보임)" if shut else ""), "POST", f"/guilds/{guild['id']}/channels", {"name": SHOW[cat_name][0], "type": CATEGORY, "permission_overwrites": perms}) or {"id": "0"}
		else:
			diff = differs(cat, {"name": SHOW[cat_name][0]})
			if not same_overwrites(cat["permission_overwrites"], perms):
				diff["permission_overwrites"] = perms
			if diff:
				d.change(f"칸 고치기 「{cat_name}」 {list(diff)}", "PATCH", f"/channels/{cat['id']}", diff)
		for name, kind, topic, more in rooms:
			perms = overwrites(guild, roles, more.get("read", False), shut)
			want = {"name": SHOW[name][0], "parent_id": cat["id"]}
			if topic:
				want["topic"] = topic
			if "slow" in more:
				want["rate_limit_per_user"] = more["slow"]
			if more.get("gallery"):
				want["default_forum_layout"] = 2
			room = next((c for c in known if c["key"] == name and c.get("parent_id") == cat["id"] and c["type"] != CATEGORY), None)
			if room is None:
				if "tags" in more:
					want["available_tags"] = [{"name": t, "moderated": t in ("확인 중", "고침", "검토 중", "반영")} for t in more["tags"]]
				if "react" in more:
					want["default_reaction_emoji"] = {"emoji_id": None, "emoji_name": more["react"]}
				room = d.change(f"채널 만들기 「{name}」", "POST", f"/guilds/{guild['id']}/channels", {**want, "type": kind, "permission_overwrites": perms}) or {"id": "0"}
			else:
				diff = differs(room, want)
				if not same_overwrites(room["permission_overwrites"], perms):
					diff["permission_overwrites"] = perms
				# 글 채널로 먼저 만들어 둔 것을 공지 채널로 (커뮤니티를 켠 뒤에만 된다)
				if room["type"] == TEXT and kind == NEWS:
					diff["type"] = NEWS
				if diff:
					d.change(f"채널 고치기 「{name}」 {list(diff)}", "PATCH", f"/channels/{room['id']}", diff)
			ids[name] = room["id"]
	return ids


def hide_old(d: Discord, guild: dict, known: list) -> None:
	cats = {c["id"] for c in known if c["type"] == CATEGORY and c["name"] in OLD}
	for c in known:
		if c["id"] not in cats and c.get("parent_id") not in cats:
			continue
		perms = c["permission_overwrites"]
		if not any(o["id"] == guild["id"] and int(o["deny"]) & VIEW for o in perms):
			d.change(f"기본 채널 숨기기 「{c['name']}」", "PATCH", f"/channels/{c['id']}", {"permission_overwrites": [o for o in perms if o["id"] != guild["id"]] + [{"id": guild["id"], "type": 0, "allow": "0", "deny": str(VIEW)}]})


def set_order(d: Discord, guild: dict, known: list) -> None:
	"""위에서부터 이 파일에 적힌 차례로. 「운영」과 기본 채널은 맨 아래"""
	cats = [name for name, _ in PUBLIC + [PRIVATE]] + list(OLD)
	rooms = [name for _, group in PUBLIC + [PRIVATE] for name, *_ in group]
	now = lambda rows: [c["key"] for c in sorted(rows, key=lambda c: (c["position"], int(c["id"])))]
	place = lambda order, rows: sorted(rows, key=lambda c: (order.index(c["key"]) if c["key"] in order else len(order), c["position"], int(c["id"])))
	tops = [c for c in known if c["type"] == CATEGORY]
	want_tops, ordered = place(cats, tops), []
	for top in want_tops:
		ordered += place(rooms, [c for c in known if c.get("parent_id") == top["id"]])
	same = now(tops) == [c["key"] for c in want_tops]
	for top in tops:
		for voice in (False, True):
			inside = [c for c in known if c.get("parent_id") == top["id"] and (c["type"] == VOICE) == voice]
			same = same and now(inside) == [c["key"] for c in place(rooms, inside)]
	if not same:
		moves = [{"id": c["id"], "position": i} for rows in (want_tops, ordered) for i, c in enumerate(rows)]
		d.change("칸과 채널 차례 맞추기", "PATCH", f"/guilds/{guild['id']}/channels", moves)


def set_community(d: Discord, guild: dict, ids: dict) -> None:
	want = {"verification_level": 2, "default_message_notifications": 1, "explicit_content_filter": 2, "preferred_locale": "ko", "rules_channel_id": ids["규칙"],
		"public_updates_channel_id": ids["디스코드-소식"], "safety_alerts_channel_id": ids["신고-기록"], "system_channel_id": ids["운영-회의"]}
	diff = differs(guild, want)
	if "COMMUNITY" not in guild["features"]:
		diff = {**want, "features": guild["features"] + ["COMMUNITY"]}
	if diff:
		d.change("커뮤니티 켜기 · 인증 단계 중간 · 모든 사진 검사 · 알림은 멘션만", "PATCH", f"/guilds/{guild['id']}", diff)


def set_automod(d: Discord, guild: dict, roles: dict, ids: dict) -> None:
	rules = d.call("GET", f"/guilds/{guild['id']}/auto-moderation/rules")
	have, kinds = {r["name"] for r in rules}, {r["trigger_type"] for r in rules if r["name"] not in DISCORD_MADE}
	for rule in AUTOMOD:
		mine = next((r for r in rules if r["name"] == rule["name"] and r["trigger_type"] in (1, 6)), None)
		if mine and any(sorted(mine["trigger_metadata"].get(k) or []) != sorted(v) for k, v in rule["trigger_metadata"].items()):
			d.change(f"자동 관리 고치기 「{rule['name']}」", "PATCH", f"/guilds/{guild['id']}/auto-moderation/rules/{mine['id']}", {"trigger_metadata": rule["trigger_metadata"]})
		# 키워드(1) 말고는 종류마다 하나만 둘 수 있다 → 디스코드나 사람이 만들어 둔 것이 있으면 그것을 쓴다
		if rule["name"] in have or (rule["trigger_type"] != 1 and rule["trigger_type"] in kinds):
			continue
		if rule["trigger_type"] == 6:
			d.change(f"자동 관리 「{rule['name']}」", "POST", f"/guilds/{guild['id']}/auto-moderation/rules", {"name": rule["name"], "event_type": 2, "trigger_type": 6, "trigger_metadata": rule["trigger_metadata"],
				"actions": [{"type": 4}, {"type": 2, "metadata": {"channel_id": ids["신고-기록"]}}], "enabled": True, "exempt_roles": [roles[STAFF], roles[HELPER]]})
			continue
		actions = [{"type": 1, "metadata": {"custom_message": rule["say"]}}, {"type": 2, "metadata": {"channel_id": ids["신고-기록"]}}]
		if "timeout" in rule:
			actions.append({"type": 3, "metadata": {"duration_seconds": rule["timeout"]}})
		d.change(f"자동 관리 「{rule['name']}」", "POST", f"/guilds/{guild['id']}/auto-moderation/rules", {"name": rule["name"], "event_type": 1, "trigger_type": rule["trigger_type"],
			"trigger_metadata": rule["trigger_metadata"], "actions": actions, "enabled": True, "exempt_roles": [roles[STAFF]]})


def set_emojis(d: Discord, guild: dict) -> dict:
	have = {e["name"]: e["id"] for e in d.call("GET", f"/guilds/{guild['id']}/emojis")}
	for name in list(art.heroes()) + list(art.ICONS):
		if name not in have and (made := d.change(f"이모지 :{name}:", "POST", f"/guilds/{guild['id']}/emojis", {"name": name, "image": "data:image/png;base64," + base64.b64encode(art.emoji(name)).decode()})):
			have[name] = made["id"]
	stuck = {x["name"] for x in d.call("GET", f"/guilds/{guild['id']}/stickers")}
	for name, hero, line, tag in art.STICKERS:
		if name not in stuck:
			d.change(f"스티커 「{name}」", "POST", f"/guilds/{guild['id']}/stickers", {"name": name, "description": f"{art.heroes()[hero]['name']}: {line}", "tags": tag}, {f"{hero}.png": art.sticker(hero, line)})
	return have


def set_boards(d: Discord, guild: dict, roles: dict, ids: dict, emojis: dict) -> None:
	"""boards.py 의 글을 채널에. 그림은 디스코드가 이름을 바꿔 돌려주므로 보낸 것의 지문을 적어 두고 견준다. 봇이 쓴 글만 고치고 지운다"""
	path = HOME / "discord_looks.json"
	kept = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}
	me = d.call("GET", "/users/@me")["id"]
	rooms, forums = boards.boards(), boards.threads()
	makers = {name: make for page in [p for pages in rooms.values() for p in pages] + [p for posts in forums.values() for post in posts for p in post[1]] for name, make in page[1].items()}
	with ThreadPoolExecutor(4) as pool:  # 그림 46장: 하나씩 29초 → 네 장씩 8초
		drawn = dict(zip(makers, pool.map(lambda make: make(), makers.values())))

	def fill(text: str) -> str:
		text = re.sub(r"\{#([^}]+)\}", lambda m: f"<#{ids[m[1]]}>", text)
		text = re.sub(r"\{@([^}]+)\}", lambda m: f"<@&{roles[m[1]]}>", text)
		return re.sub(r"\{:([^}]+):\}", lambda m: f"<:{m[1]}:{emojis.get(m[1], '0')}>", text)

	def ready(parts: list, pictures: dict) -> tuple:
		body = json.loads(fill(json.dumps(parts, ensure_ascii=False)))
		files = {f"{name}.webp": drawn[name] for name in pictures}
		sha = hashlib.sha256(json.dumps(body, ensure_ascii=False).encode() + b"".join(files.values())).hexdigest()
		return {"flags": CARDS, "components": body, "attachments": [{"id": i, "filename": name} for i, name in enumerate(files)], "allowed_mentions": {"parse": []}}, files, sha

	def note(key: str, sha: str, message: dict | None) -> None:
		if message:
			kept[key] = [sha, message["id"]]
			path.write_text(json.dumps(kept, indent="\t") + "\n", encoding="utf-8")

	def sync(where: str, key: str, pages: list, mine: list) -> None:
		"""봇이 쓴 글(위에서부터)을 pages 와 같게"""
		for i, page in enumerate(pages):
			body, files, sha = ready(*page)
			if i >= len(mine):
				note(f"{key}/{i}", sha, d.change(f"글 「{key}」 {i + 1}", "POST", f"/channels/{where}/messages", body, files))
			elif kept.get(f"{key}/{i}") != [sha, mine[i]["id"]]:
				note(f"{key}/{i}", sha, d.change(f"글 고치기 「{key}」 {i + 1}", "PATCH", f"/channels/{where}/messages/{mine[i]['id']}", {**body, "content": None}, files))
		for old in mine[len(pages):]:
			d.change(f"남은 봇 글 지우기 「{key}」", "DELETE", f"/channels/{where}/messages/{old['id']}")

	def written(where: str, first: str = "") -> list:
		"""first = 이 글부터 뒤로 (글타래: 댓글이 많아도 처음 글들을 찾는다)"""
		rows = d.call("GET", f"/channels/{where}/messages?limit=100" + (f"&after={first}" if first else ""))
		return [m for m in sorted(rows, key=lambda m: int(m["id"])) if m["author"]["id"] == me and m["type"] == 0]

	for room, pages in rooms.items():
		if ids[room] == "0":
			d.change(f"글 「{room}」 {len(pages)}개", "POST", "")
		else:
			sync(ids[room], room, pages, written(ids[room]))
	live = d.call("GET", f"/guilds/{guild['id']}/threads/active")["threads"]
	for room, posts in forums.items():
		old = [] if ids[room] == "0" else d.call("GET", f"/channels/{ids[room]}/threads/archived/public?limit=100")["threads"]
		for title, pages, pin in posts:
			key = f"{room}/{title}"
			post = next((t for t in live + old if t["parent_id"] == ids[room] and t["owner_id"] == me and t["name"] == title), None)
			if post is None:
				body, files, sha = ready(*pages[0])
				post = d.change(f"포럼 글 「{key}」", "POST", f"/channels/{ids[room]}/threads", {"name": title, "auto_archive_duration": 10080, "message": body}, files)
				note(f"{key}/0", sha, post)
			if post is None:
				continue
			mine = [{"id": post["id"]}] + (written(post["id"], post["id"]) if len(pages) > 1 else [])  # 첫 글의 번호 = 글타래 번호
			asleep = post.get("thread_metadata", {}).get("archived")
			if asleep and any(kept.get(f"{key}/{i}", [""])[0] != ready(*page)[2] for i, page in enumerate(pages)):
				d.change(f"잠든 글 깨우기 「{title}」", "PATCH", f"/channels/{post['id']}", {"archived": False})
			sync(post["id"], key, pages, mine)
			if pin and not post.get("flags", 0) & 2:
				d.change(f"맨 위에 고정 「{title}」", "PATCH", f"/channels/{post['id']}", {"flags": 2})


def set_terms(d: Discord, guild: dict) -> None:
	"""글쓰기 전에 규칙에 체크하는 화면"""
	path = f"/guilds/{guild['id']}/member-verification"
	now = d.call("GET", path, missing={})
	if (now.get("form_fields") or [{}])[0].get("values") != boards.TERMS:
		d.change("규칙 동의 화면 (체크해야 말할 수 있음)", "PATCH", path, {"enabled": True, "description": ABOUT, "form_fields": [{"field_type": "TERMS", "label": "모두의 약속을 읽고 지킬게요 / I agree to the rules", "required": True, "values": boards.TERMS}]})


def set_hooks(d: Discord, ids: dict, roles: dict) -> None:
	path = HOME / "discord_webhooks.json"
	kept = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}
	for name, (room, key) in HOOKS.items():
		have = [] if ids[room] == "0" else [h for h in d.call("GET", f"/channels/{ids[room]}/webhooks") if h["name"] == name and h.get("token")]
		hook = have[0] if have else d.change(f"웹훅 「{name}」 → {room}", "POST", f"/channels/{ids[room]}/webhooks", {"name": name})
		if hook:
			kept[key] = f"https://discord.com/api/webhooks/{hook['id']}/{hook['token']}"
	if d.write:
		kept["NEWS_ROLES"] = ",".join(f"{kind}:{roles[role]}" for kind, role in NEWS_ROLES.items())
		path.write_text(json.dumps(kept, indent="\t") + "\n", encoding="utf-8")
		print(f"게임 서버 .env 에 넣을 값 {len(kept)}개 → {path}")


def picture(name: str) -> str:
	from PIL import Image
	path, crop, size = PICTURES[name]
	img, out = Image.open(ROOT / path).convert("RGB"), io.BytesIO()
	(img.crop(crop) if crop else img).resize(size, Image.LANCZOS).save(out, "PNG")
	return "data:image/png;base64," + base64.b64encode(out.getvalue()).decode()


def set_looks(d: Discord, guild: dict, ids: dict) -> None:
	"""서버 아이콘 · 봇 얼굴과 배너 · 웹훅 얼굴. 디스코드는 그림 대신 이름표만 돌려주므로, 보낸 그림과 받은 이름표를 적어 두고 견준다"""
	path = HOME / "discord_looks.json"
	kept = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}

	def put(what: str, where: str, field: str, now: str | None, name: str) -> None:
		data = picture(name)
		sha, key = hashlib.sha256(data.encode()).hexdigest(), f"{where} {field}"
		if now and kept.get(key) == [sha, now]:
			return
		if done := d.change(what, "PATCH", where, {field: data}):
			kept[key] = [sha, done[field]]
			path.write_text(json.dumps(kept, indent="\t") + "\n", encoding="utf-8")

	me, app = d.call("GET", "/users/@me"), d.call("GET", "/applications/@me")
	put("서버 아이콘", f"/guilds/{guild['id']}", "icon", guild.get("icon"), "server")
	put("봇 얼굴", "/users/@me", "avatar", me.get("avatar"), "bot")
	# 봇이 서버에 들어온 뒤 바꾼 얼굴은 화면에 늦게 퍼진다 → 이 서버 전용 얼굴로도 준다
	put("봇 얼굴 (이 서버)", f"/guilds/{guild['id']}/members/@me", "avatar", d.call("GET", f"/guilds/{guild['id']}/members/{me['id']}").get("avatar"), "bot")
	put("봇 배너", "/users/@me", "banner", me.get("banner"), "banner")
	put("봇 앱 아이콘", "/applications/@me", "icon", app.get("icon"), "bot")
	for name, (room, _) in HOOKS.items():
		for hook in [] if ids[room] == "0" else d.call("GET", f"/channels/{ids[room]}/webhooks"):
			if hook["name"] == name:
				put(f"웹훅 얼굴 「{name}」", f"/webhooks/{hook['id']}", "avatar", hook.get("avatar"), HOOK_PICTURE[name])
	if d.call("GET", f"/guilds/{guild['id']}").get("description") != ABOUT:
		d.change("서버 소개 글", "PATCH", f"/guilds/{guild['id']}", {"description": ABOUT})


def set_invite(d: Discord, guild: dict, ids: dict) -> None:
	"""만료 없는 초대 하나. 게임의 단추가 여는 주소라 balance community.discord 에 적는다 (배포해야 게임에 보인다)"""
	me = d.call("GET", "/users/@me")["id"]
	have = [i for i in d.call("GET", f"/guilds/{guild['id']}/invites") if (i.get("inviter") or {}).get("id") == me and i["max_age"] == 0 and i["max_uses"] == 0]
	invite = have[0] if have else d.change("만료 없는 초대 주소 만들기", "POST", f"/channels/{ids['규칙']}/invites", {"max_age": 0, "max_uses": 0, "unique": True})
	path, url = ROOT / "data/config/balance.json", f"https://discord.gg/{invite['code']}"
	text = path.read_bytes().decode("utf-8")
	now = json.loads(text)["community"]["discord"]
	if now != url:
		slot = f'"discord": {json.dumps(now)}'
		if text.count(slot) != 1:
			raise SystemExit(f"balance.json 의 community.discord 자리를 찾지 못했다 → 손으로 적는다: {url}")
		path.write_bytes(text.replace(slot, f'"discord": {json.dumps(url)}').encode("utf-8"))
		print(f"게임의 단추 주소 → {url} (data/config/balance.json, 배포하면 보인다)")


def set_onboarding(d: Discord, guild: dict, roles: dict, ids: dict, on: bool) -> None:
	"""처음 들어온 사람: 언어 · 알림 고르기. 디스코드 규칙: 기본 채널 7개 이상, 그중 5개는 모두가 쓸 수 있어야 켜진다"""
	now = d.call("GET", f"/guilds/{guild['id']}/onboarding")
	pick = lambda title, emoji, role, rooms=(): {"title": title, "description": "", "emoji_name": emoji, "role_ids": [roles[role]], "channel_ids": [ids[r] for r in rooms] if on else []}
	prompts = [
		{"id": "1", "type": 0, "title": "어떤 언어로 이야기할까요? / Which language?", "single_select": False, "required": True, "in_onboarding": True,
			"options": [pick("한국어", "🇰🇷", "한국어", ["자유-대화"]), pick("English", "🇺🇸", "English", ["english"]), pick("日本語", "🇯🇵", "日本語", ["日本語"]), pick("中文", "🇨🇳", "中文", ["中文"])]},
		{"id": "2", "type": 0, "title": "어떤 소식을 받을까요? / Notifications", "single_select": False, "required": False, "in_onboarding": True,
			"options": [pick("업데이트 · Updates", "🔧", "업데이트 알림"), pick("점검 · 이벤트 · Notices", "🎉", "이벤트 알림")]},
	]
	# 숨긴 채널은 디스코드가 받아 주지 않는다 (DEFAULT_CHANNEL_REQUIRES_EVERYONE_ACCESS) → 닫혀 있을 때는 물음만 준비한다
	rooms = [ids[r[0]] for _, group in PUBLIC for r in group if r[1] != VOICE] if on else []
	key = lambda rows: [(p["title"], [(o["title"], sorted(o["role_ids"]), sorted(o["channel_ids"])) for o in p["options"]]) for p in rows]
	if now["enabled"] == on and key(now["prompts"]) == key(prompts) and sorted(now["default_channel_ids"]) == sorted(rooms):
		return
	# 이미 있는 물음은 디스코드가 준 번호를 그대로 써야 새로 만들지 않는다
	for new, old in zip(prompts, now["prompts"]):
		new["id"] = old["id"]
	d.change("첫 화면 안내 " + ("켜기" if on else "준비 (꺼 둔 채로)") + ": 언어 · 알림 고르기", "PUT", f"/guilds/{guild['id']}/onboarding", {"prompts": prompts, "default_channel_ids": rooms, "enabled": on, "mode": 0})


def status(d: Discord, guild: dict) -> None:
	rooms = rooms_of(d, guild)
	names = {name for name, _ in PUBLIC}
	cats = [c for c in rooms if c["type"] == CATEGORY and c["key"] in names]
	shut = [c for c in cats if any(o["id"] == guild["id"] and int(o["deny"]) & VIEW for o in c["permission_overwrites"])]
	print(f"서버 「{guild['name']}」 · 커뮤니티 {'켜짐' if 'COMMUNITY' in guild['features'] else '꺼짐'} · 채널 {len(rooms)}개")
	print("유저 채널: " + ("아직 없음 (apply)" if not cats else "비공개 (운영자만)" if len(shut) == len(cats) else "공개" if not shut else "일부만 공개"))


def main() -> None:
	ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	ap.add_argument("what", choices=["plan", "apply", "open", "close", "status"])
	ap.add_argument("--guild", default="")
	a = ap.parse_args()
	path = HOME / "discord_bot_token.txt"
	token = path.read_text(encoding="utf-8-sig").strip() if path.exists() else ""
	if token == "":
		raise SystemExit(f"봇 토큰이 없다 → {path} 에 토큰 한 줄")
	d = Discord(token, a.what in ("apply", "open", "close"))
	guild = find_guild(d, a.guild)
	if a.what == "status":
		return status(d, guild)
	print(f"서버 「{guild['name']}」")
	known = rooms_of(d, guild)
	live = any(c["type"] == CATEGORY and c["key"] == PUBLIC[0][0] and not any(o["id"] == guild["id"] and int(o["deny"]) & VIEW for o in c["permission_overwrites"]) for c in known)
	# 이미 연 서버에 apply 를 다시 돌려도 닫지 않는다
	shut = {"open": False, "close": True}.get(a.what, not live)
	roles = set_roles(d, guild)
	ids = set_channels(d, guild, roles, [PRIVATE], True, known)
	if a.what == "close":
		# 채널을 숨기기 전에 먼저 끈다
		set_onboarding(d, guild, roles, {}, False)
	# 공지 · 포럼 채널은 커뮤니티를 켠 서버에만 만들 수 있고, 커뮤니티를 켜려면 규칙 채널이 먼저 있어야 한다
	first = [(PUBLIC[0][0], [r for r in PUBLIC[0][1] if r[0] == "규칙"])]
	ids |= set_channels(d, guild, roles, first, shut, known)
	set_community(d, guild, ids)
	known = rooms_of(d, guild) if d.write else known
	ids |= set_channels(d, guild, roles, PUBLIC, shut, known)
	hide_old(d, guild, known)
	set_order(d, guild, rooms_of(d, guild) if d.write else known)
	set_automod(d, guild, roles, ids)
	set_hooks(d, ids, roles)
	set_looks(d, guild, ids)
	set_boards(d, guild, roles, ids, set_emojis(d, guild))
	set_terms(d, guild)
	if a.what != "close":
		set_onboarding(d, guild, roles, ids, not shut)
	if a.what == "open":
		set_invite(d, guild, ids)
	if a.what == "close" and json.loads((ROOT / "data/config/balance.json").read_text(encoding="utf-8"))["community"]["discord"]:
		print("게임의 [디스코드 참여하기] 단추도 숨기려면 balance community.discord 를 비우고 배포한다 (초대 주소는 그대로 살아 있다)")
	ours = {n for n, _ in PUBLIC + [PRIVATE]} | {r[0] for _, g in PUBLIC + [PRIVATE] for r in g}
	extra = [c["name"] for c in known if c["key"] not in ours]
	if extra:
		print("원래 있던 것은 그대로 두었다: " + " · ".join(extra))
	print("바꿀 것이 없다" if d.did == 0 else f"{'한' if d.write else '할'} 일 {d.did}가지")
	if d.write:
		status(d, d.call("GET", f"/guilds/{guild['id']}"))


if __name__ == "__main__":
	main()
