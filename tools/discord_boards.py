"""디스코드 채널에 붙는 글: 환영 · 규칙(4개 언어) · 채널 안내 · 용사 도감 (tools/discord_setup.py 가 올리고 고친다, docs/COMMUNITY.md).

읽기 쉽게: 한 줄에 한 가지, 문장은 짧게, 항목마다 제목(###), 덩어리 사이에는 선. 가운뎃점으로 길게 잇지 않는다.
글 안의 표시: {#질문} = 채널로 가는 단추, {:gem:} = 서버 이모지, {@도우미} = 역할 이름 (부르지는 않는다). 게임 메뉴 이름이 바뀌면 여기도 고친다.
글 하나 = 판(BOX) 여러 개. 디스코드 한도: 글 하나에 4,000자 · 조각 40개.
"""
import discord_art as art

SITE = "https://5defense.com"
GOLD, RED, SKY, GREEN, PURPLE = 0xE8B04A, 0xD9534F, 0x58C1E0, 0x7ED36B, 0x9D7BFF


def say(text: str) -> dict:
	return {"type": 10, "content": text.strip()}


def line() -> dict:
	return {"type": 14, "divider": True, "spacing": 2}


def picture(name: str) -> dict:
	return {"type": 12, "items": [{"media": {"url": f"attachment://{name}.webp"}}]}


def box(color: int, *parts: dict) -> dict:
	return {"type": 17, "accent_color": color, "components": list(parts)}


def parted(*texts: str) -> list:
	"""글 사이마다 선"""
	return [part for i, text in enumerate(texts) for part in ([line()] if i else []) + [say(text)]]


def items(*rows: tuple) -> str:
	"""(제목, 글) 을 제목 줄 + 글로"""
	return "\n".join(f"### {title}\n{text.strip()}" for title, text in rows)


def links(*pairs: tuple) -> dict:
	return {"type": 1, "components": [{"type": 2, "style": 5, "label": label, "url": SITE + path, "emoji": {"name": emoji}} for emoji, label, path in pairs]}


WELCOME = """
# 어서 오세요, 꼬마 용사님!
**《5분만 버텨!》 공식 디스코드**예요.

귀환 마법진을 딱 5분만 지키면 집으로 가는 길이 열려요.
그 5분을 함께 버틸 동료가 여기 있어요.
"""
WELCOME_STEPS = """
## 처음이라면
### 1. 약속 읽기
{#규칙}
### 2. 언어와 알림 고르기
<id:customize>
### 3. 인사 남기기
{#자유-대화}
좋아하는 용사는 누구인가요?
"""
WELCOME_MAP = """
## 어디로 갈까요
### {:bellkeeper:} 소식
{#공지}
{#업데이트}
### {:swordsman:} 용사 이야기
{#용사-도감}
{#공략-팁}
### {:rank:} 자랑
{#자랑하기}
{#팬아트}
### {:gift:} 같이 하기
{#친구-초대}
{#모여라}
### {:frost_witch:} 도움
{#질문}
{#버그-신고}
{#건의}
"""
WELCOME_HONOR = """
## {:star:} 명예 역할
활약한 분께 운영자가 달아 드려요. 이름 색도 바뀌어요!

{@잿불룡 사냥꾼}
보스 잿불룡을 멋지게 쓰러뜨린 분

{@긴 밤의 주인}
무한 모드에서 놀라운 기록을 세운 분

{@창작자}
팬아트로 사랑받은 분

{@버그 사냥꾼}
버그를 찾아 게임을 튼튼하게 해 준 분
"""
WELCOME_WORLD = ("""
### English
Welcome to the official server of **Hold Out 5 Minutes!**
1. Read {#규칙}
2. Pick your language in <id:customize>
3. Say hi in {#english}
""", """
### 日本語
**『5分だけ耐えろ!』** 公式サーバーへようこそ!
1. {#규칙} を読む
2. <id:customize> で言語を選ぶ
3. {#日本語} であいさつする
""", """
### 中文
欢迎来到**《坚持5分钟!》**官方服务器!
1. 阅读 {#규칙}
2. 在 <id:customize> 选择语言
3. 到 {#中文} 打个招呼
""")

# 규칙: 언어 → (첫머리, [(묶음 이름, [(제목, 글)])], 어기면, 바로 내보내는 일, 도움)
RULES = {
	"rules": ("이곳은 5분을 **함께** 버티는 곳이에요.\n아래 아홉 가지만 지켜 주세요.", [
		("사람을 지켜요", [
			("🤝 1. 서로 존중해요", "욕설, 차별, 따돌림은 안 돼요.\n상대가 그만하자고 하면 멈춰 주세요."),
			("🧒 2. 모두가 보는 곳이에요", "어린 용사도 함께해요.\n성적이거나 잔인한 것, 도박 권유는 올리지 않아요."),
			("🔒 3. 개인정보를 지켜요", "이름, 전화번호, 학교, 영수증을 올리지 않아요.\n> **인계 코드를 알려 주면 계정을 빼앗겨요.**\n> 운영자는 절대 묻지 않아요."),
		]),
		("게임을 지켜요", [
			("⚖️ 4. 공정하게 놀아요", "핵, 매크로, 버그 악용은 안 돼요.\n계정과 재화를 사고팔지 않아요."),
			("🎨 5. 만든 사람을 아껴요", "남의 그림과 공략은 출처를 적어 주세요."),
			("🙈 6. 이야기의 비밀은 가려요", "결말은 `||이렇게||` 적으면 가려져요."),
		]),
		("이곳을 지켜요", [
			("📢 7. 광고와 도배는 안 돼요", "홍보, 서버 초대, 수상한 링크를 올리지 않아요.\n같은 글을 되풀이하지 않아요."),
			("🗂️ 8. 알맞은 곳에 적어요", "궁금한 것은 {#질문}\n버그는 {#버그-신고}\n바라는 것은 {#건의}"),
			("🎂 9. 나이를 지켜요", "디스코드를 쓸 수 있는 나이여야 해요.\n한국은 만 14세예요."),
		]),
	], ("약속을 어기면", ["글을 지우고 까닭을 알려 드려요", "**하루** 동안 말할 수 없어요", "**7일** 동안 말할 수 없어요", "서버에서 내보내요"]),
	("바로 내보내는 일", ["성적인 글이나 혐오", "사기 링크", "남의 개인정보 퍼뜨리기", "운영자인 척하기", "어린 유저에게 부적절하게 다가가기"]),
	("도움이 필요하면", [
		("😟 불편한 글을 보았어요", "맞서 싸우지 말고 {@도우미}를 불러 주세요."),
		("✉️ 이상한 개인 메시지를 받았어요", "화면을 찍어 {@운영자}에게 보내 주세요.\n멤버 목록 맨 위에 있어요."),
		("🙋 조치가 억울해요", "디스코드 이름과 날짜를 적어 고객 지원으로 보내 주세요.\n다시 살펴볼게요."),
		("💳 결제나 계정 문제예요", "개인정보가 필요해서 여기에서는 도울 수 없어요.\n게임의 **설정 → 언어 · 지원 → 고객 지원**으로 보내 주세요."),
	])),
	"rules_en": ("We hold out **together** here.\nPlease keep these nine promises.", [
		("Protect people", [
			("🤝 1. Be kind", "No insults, hate or bullying.\nIf someone asks you to stop, stop."),
			("🧒 2. Keep it safe for everyone", "Younger players are here.\nNo sexual, gory or gambling content."),
			("🔒 3. Keep private info private", "No names, phone numbers, schools or receipts.\n> **Share your transfer code and you can lose your account.**\n> Staff will never ask for it."),
		]),
		("Protect the game", [
			("⚖️ 4. Play fair", "No cheats, macros or exploits.\nNo trading accounts or currency."),
			("🎨 5. Credit creators", "Name the source of art and guides you share."),
			("🙈 6. Hide spoilers", "Write `||like this||` to cover them."),
		]),
		("Protect this place", [
			("📢 7. No ads or spam", "No promotion, server invites or shady links.\nDon't repeat the same post."),
			("🗂️ 8. Use the right channel", "Questions: {#질문}\nBugs: {#버그-신고}\nIdeas: {#건의}\nEnglish is welcome in all of them."),
			("🎂 9. Mind the age limit", "You must be old enough to use Discord in your country."),
		]),
	], ("If a rule is broken", ["We remove the post and tell you why", "You can't talk for **1 day**", "You can't talk for **7 days**", "You are removed from the server"]),
	("Removed right away", ["Sexual content or hate", "Scam links", "Spreading private info", "Pretending to be staff", "Approaching minors inappropriately"]),
	("Need help?", [
		("😟 Someone is being unkind", "Don't fight back. Call {@도우미}."),
		("💳 Payments, accounts or appeals", "In the game, go to **Settings → Support**."),
	])),
	"rules_ja": ("ここは5分を**一緒に**耐える場所です。\n次の九つを守ってください。", [
		("人を守る", [
			("🤝 1. お互いを尊重する", "暴言、差別、いじめは禁止です。\n「やめて」と言われたら、やめましょう。"),
			("🧒 2. みんなが見る場所", "小さな勇者もいます。\n性的・残酷な内容、ギャンブルの勧誘は禁止です。"),
			("🔒 3. 個人情報を守る", "名前、電話番号、学校、領収書は載せないでください。\n> **引き継ぎコードを教えると、アカウントを取られます。**\n> 運営が聞くことは絶対にありません。"),
		]),
		("ゲームを守る", [
			("⚖️ 4. 公平に遊ぶ", "チート、マクロ、不具合の悪用は禁止です。\nアカウントや通貨の売買もできません。"),
			("🎨 5. 作った人を大切に", "他の人の絵や攻略は、出典を書いてください。"),
			("🙈 6. ネタバレは隠す", "`||このように||` 書くと隠れます。"),
		]),
		("この場所を守る", [
			("📢 7. 宣伝と連投は禁止", "宣伝、サーバー招待、怪しいリンクは載せないでください。\n同じ投稿を繰り返さないでください。"),
			("🗂️ 8. 合った場所に書く", "質問は {#질문}\n不具合は {#버그-신고}\n要望は {#건의}\nどこでも日本語で大丈夫です。"),
			("🎂 9. 年齢を守る", "お住まいの国でDiscordを使える年齢であることが必要です。"),
		]),
	], ("約束を破ったとき", ["投稿を消して、理由をお知らせします", "**1日**、発言できません", "**7日**、発言できません", "サーバーから退出になります"]),
	("すぐに退出になること", ["性的な内容やヘイト", "詐欺リンク", "他人の個人情報の拡散", "運営のなりすまし", "未成年への不適切な接触"]),
	("困ったときは", [
		("😟 嫌な投稿を見た", "言い返さずに {@도우미} を呼んでください。"),
		("💳 支払い・アカウント・異議申し立て", "ゲームの **設定 → サポート** からどうぞ。"),
	])),
	"rules_zh": ("这里是大家**一起**坚持5分钟的地方。\n请遵守下面九条约定。", [
		("保护他人", [
			("🤝 1. 互相尊重", "禁止辱骂、歧视和欺凌。\n对方说停,就请停下。"),
			("🧒 2. 这里人人可见", "也有年幼的勇者。\n禁止色情、血腥内容和赌博宣传。"),
			("🔒 3. 保护个人信息", "不要发布姓名、电话、学校或付款凭证。\n> **告诉别人继承码,账号就会被拿走。**\n> 运营人员绝不会索要。"),
		]),
		("保护游戏", [
			("⚖️ 4. 公平游戏", "禁止外挂、宏和漏洞利用。\n禁止买卖账号或货币。"),
			("🎨 5. 尊重创作者", "分享他人的画作或攻略,请注明出处。"),
			("🙈 6. 隐藏剧透", "写成 `||这样||` 就会被遮住。"),
		]),
		("保护这里", [
			("📢 7. 禁止广告和刷屏", "不要发推广、服务器邀请或可疑链接。\n不要重复发同样的内容。"),
			("🗂️ 8. 选对频道", "提问 {#질문}\n问题反馈 {#버그-신고}\n建议 {#건의}\n都可以使用中文。"),
			("🎂 9. 遵守年龄限制", "您必须达到所在地区使用 Discord 的最低年龄。"),
		]),
	], ("违反约定时", ["删除内容并说明原因", "**1天**内不能发言", "**7天**内不能发言", "移出服务器"]),
	("会被立即移出的行为", ["色情内容或仇恨言论", "诈骗链接", "散布他人隐私", "冒充运营人员", "不当接近未成年人"]),
	("需要帮助时", [
		("😟 看到不友善的内容", "不要争吵,请呼叫 {@도우미}。"),
		("💳 付款、账号或申诉", "请通过游戏的 **设置 → 语言与帮助 → 客服支持** 联系我们。"),
	])),
}
STEP = ["1️⃣", "2️⃣", "3️⃣", "4️⃣"]

# 글쓰기 전에 체크하는 화면 (한 줄 300자까지)
TERMS = [
	"서로 존중해요. 욕설, 차별, 괴롭힘은 안 돼요. / Be kind. No insults, hate or bullying.",
	"성적이거나 잔인한 것, 도박 권유는 올리지 않아요. / No sexual, gory or gambling content.",
	"개인정보와 인계 코드를 올리지 않아요. 운영자는 절대 묻지 않아요. / Never share personal info or transfer codes.",
	"핵, 매크로, 계정 거래는 안 돼요. / No cheats, macros or account trading.",
	"광고, 도배, 서버 초대, 수상한 링크는 안 돼요. / No ads, spam, invites or shady links.",
	"남의 작품은 출처를 적고, 이야기의 비밀은 가려요. / Credit creators and hide spoilers.",
	"디스코드를 쓸 수 있는 나이예요 (한국은 만 14세). / I am old enough to use Discord in my country.",
]

BUG = ("""
## 이렇게 적어 주세요
아래를 복사해서 새 글로 올려 주세요.
```
기기: 예) 갤럭시 S20+, Android 13
게임 버전: 예) 0.1.0
어디에서: 예) 이야기 1-2
무엇을 했더니:
어떻게 되었나요:
다시 해도 똑같나요: 늘 / 가끔 / 한 번
```
""", """
### 📷 사진이나 영상이 있으면
훨씬 빨리 고칠 수 있어요.
### 🔢 게임 버전은
**설정 → 언어 · 지원** 맨 아래에 있어요.
### 🏷️ 꼬리표의 뜻
**확인 중** 살펴보고 있어요
**고침** 다음 업데이트에 들어가요
""", """
### 🔒 올리지 마세요
인계 코드, 결제 영수증, 이메일
### 💳 결제나 계정 문제는
게임의 **설정 → 언어 · 지원 → 고객 지원**으로 보내 주세요.
""", """
### English
Please copy the form above.
Tell us your device, game version, where it happened, what you did and what went wrong.
""")
FAQ = [
	("📱 폰을 바꿔도 이어서 할 수 있나요?", "네! 미리 하나만 해 두세요.\n- 게임 설정의 **연결 · 인계 관리**에서 로그인을 연결하기\n- 또는 인계 코드를 만들어 적어 두기\n\n게스트로만 하면, 앱을 지울 때 진행이 사라져요."),
	("🔑 누가 인계 코드를 알려 달라고 해요", "**절대 알려 주지 마세요.** 계정을 빼앗길 수 있어요.\n운영자는 묻지 않아요."),
	("🎲 뽑기 확률은 어디에서 보나요?", "뽑기 화면의 **확률 보기**에 있어요.\n홈페이지에서도 볼 수 있어요."),
	("🎁 쿠폰 보상은 어디로 오나요?", "**우편함**으로 와요.\n쿠폰마다 계정당 한 번 쓸 수 있어요."),
	("💳 결제, 환불, 계정 복구는요?", "개인정보가 필요해서 여기에서는 도울 수 없어요.\n게임의 **설정 → 언어 · 지원 → 고객 지원**으로 보내 주세요."),
]
IDEA = (items(
	("1️⃣ 먼저 찾아보기", "같은 건의가 있으면 새 글 대신 👍 를 눌러 주세요."),
	("2️⃣ 한 글에 하나만", "그래야 👍 로 마음을 모을 수 있어요."),
	("3️⃣ 왜 필요한지", "까닭을 적어 주시면 더 좋은 방법을 같이 찾을 수 있어요.")), """
### 🏷️ 꼬리표의 뜻
**검토 중** 살펴보고 있어요
**반영** 게임에 들어갔거나 들어갈 예정이에요

모두 들어드리지는 못해도, 다 읽을게요.
""")
GUIDE = ("""
### ✏️ 제목
스테이지나 모드를 적으면 찾기 쉬워요.
> 이야기 2-3 별 3개
> 무한 모드 고리 10
""", """
### 📋 내용
```
용사와 무기:
타워 배치:
어려웠던 곳:
넘긴 방법:
```
""", """
### 📷 배치는 사진으로
글보다 화면을 찍은 사진 한 장이 더 잘 보여요.
### 🙈 이야기의 비밀은
`||이렇게||` 적어서 가려 주세요.
""")
FANART = ("""
용사와 마물을 그리거나 만들었다면 여기에 올려 주세요.
낙서도, 뜨개질도, 케이크도 좋아요!
""", items(
	("🎨 직접 만든 것만", "남의 작품은 허락을 받고 출처를 적어 주세요."),
	("💛 따뜻하게 말하기", "고칠 점은 만든 사람이 물어볼 때만 알려 주세요."),
	("⭐ 사랑받은 분께는", "{@창작자} 역할을 드려요.")))


def rules_page(name: str) -> tuple:
	intro, groups, (broken, steps), (at_once, bad), (help_title, helps) = RULES[name]
	parts = [box(GOLD, picture(name), say(intro), line(), *parted(*[f"## {title}\n{items(*rows)}" for title, rows in groups])),
		box(RED, *parted(f"## {broken}\n" + "\n".join(f"{n} {t}" for n, t in zip(STEP, steps)), f"### 🚫 {at_once}\n" + "\n".join(f"- {t}" for t in bad))),
		box(SKY, say(f"## {help_title}\n{items(*helps)}"))]
	if name == "rules":
		parts += [say("-# 게임 안에서의 일은 게임 이용약관을 따라요. 약속이 바뀌면 공지에 알려 드려요."), links(("📄", "게임 이용약관", "/terms/"), ("💌", "고객 지원", "/support/"))]
	return parts, {name: lambda: art.banner(*art.BANNERS[name])}


def boards() -> dict:
	"""채널 → 위에서부터 글들. 글 = (판들, 그림 이름 → 만드는 함수)"""
	page = lambda name, color, *texts: ([box(color, picture(name), *parted(*texts))], {name: lambda: art.banner(*art.BANNERS[name])})
	return {
		"어서오세요": [
			([box(GOLD, picture("welcome"), say(WELCOME)), box(GREEN, say(WELCOME_STEPS)), box(SKY, say(WELCOME_MAP)), box(PURPLE, say(WELCOME_HONOR))], {"welcome": art.welcome}),
			([box(GOLD, *parted(*WELCOME_WORLD)), links(("🏠", "홈페이지", "/"), ("🎲", "뽑기 확률", "/rates/"), ("💌", "고객 지원", "/support/"))], {}),
		],
		"규칙": [rules_page(name) for name in RULES],
		"공지": [page("notice", SKY, "점검 시간과 이벤트 소식이 올라와요.", "### 🔔 알림 받기\n<id:customize>에서 **점검 · 이벤트**를 골라 주세요.\n새 소식이 있을 때만 알려 드려요.")],
		"업데이트": [page("update", PURPLE, "새 버전이 나오면 바뀐 점을 적어요.", "### 🔔 알림 받기\n<id:customize>에서 **업데이트**를 골라 주세요.\n새 소식이 있을 때만 알려 드려요.")],
		"자유-대화": [page("talk", GOLD, "## 버티는 자들의 쉼터 {:swordsman:}\n오늘 몇 분까지 버텼나요?\n어떤 용사를 키우고 있나요?\n무엇이든 편하게 이야기해 주세요.", "-# 궁금한 것은 {#질문}\n-# 이상한 것은 {#버그-신고}")],
		"자랑하기": [page("show", RED, "## 마음껏 자랑해 주세요 {:berserker:}\n- 새로 세운 신기록\n- 반짝이는 뽑기 결과\n- 아슬아슬하게 버틴 순간", "### 🏅 멋진 기록에는\n{@잿불룡 사냥꾼} {@긴 밤의 주인} 역할을 드려요.\n### 🔒 올리기 전에\n화면에 인계 코드가 보이지 않는지 꼭 확인해 주세요.")],
		"친구-초대": [page("invite", GREEN, "## 초대 코드 나누는 법 {:gift:}\n1. 게임에서 **친구 초대** 열기\n2. **초대 글 복사** 누르기\n3. 여기에 붙여넣기\n\n친구가 코드를 등록하면 **서로** 선물을 받아요.", "### 🔒 꼭 확인해 주세요\n초대 코드는 **8자리**예요.\n**16자리 인계 코드는 절대 올리지 마세요.** 계정을 빼앗길 수 있어요.", "-# 한 사람이 여섯 시간에 한 번 올릴 수 있어요.")],
		"english": [page("english", GREEN, "## Welcome, survivors! {:lancer:}\nHow long did you last today?\nWhich hero do you love?\nTell us anything.", "-# Questions: {#질문}\n-# Bugs: {#버그-신고}\n-# Ideas: {#건의}\n-# English is welcome in all of them.")],
		"日本語": [page("japanese", PURPLE, "## ようこそ、勇者のみなさん! {:assassin:}\n今日は何分耐えられましたか?\nお気に入りの勇者は誰ですか?\n気軽に話してください。", "-# 質問は {#질문}\n-# 不具合は {#버그-신고}\n-# 要望は {#건의}\n-# どこでも日本語で大丈夫です。")],
		"中文": [page("chinese", RED, "## 欢迎各位勇者! {:warlock:}\n今天坚持了几分钟?\n最喜欢哪位勇者?\n欢迎随意聊天。", "-# 提问 {#질문}\n-# 问题反馈 {#버그-신고}\n-# 建议 {#건의}\n-# 都可以使用中文。")],
	}


def threads() -> dict:
	"""포럼 → [(제목, 글들, 고정)]. 도감은 뒤에 만든 것이 앞에 보이므로 거꾸로 올린다. 첫 글의 그림이 모두 목록에 나오므로 전신 그림은 둘째 글에"""
	guide = lambda title, name, color, *texts: [(title, [([box(color, picture(name), *parted(*texts))], {name: lambda: art.banner(*art.BANNERS[name])})], True)]
	out = {
		"질문": guide("먼저 읽어 보세요 — 자주 묻는 질문", "question", SKY, *[f"### {ask}\n{answer}" for ask, answer in FAQ], "### {:clear:} 답을 찾았으면\n글에 **해결됨** 꼬리표를 붙여 주세요.\n다음 사람에게 큰 도움이 돼요."),
		"버그-신고": guide("버그 신고는 이렇게 적어 주세요", "bug", GREEN, *BUG),
		"건의": guide("건의는 이렇게 해 주세요", "idea", RED, *IDEA),
		"공략-팁": guide("공략을 나눌 때", "guide", PURPLE, *GUIDE),
		"팬아트": guide("팬아트를 올릴 때", "fanart", GOLD, *FANART),
		"용사-도감": [],
	}
	for i, h in reversed(art.heroes().items()):
		color = h["color"][0] << 16 | h["color"][1] << 8 | h["color"][2]
		body = (f"# {h['name']} {{:{i}:}}\n**{h['job']}**\n-# {h['en']}, {h['job_en']}\n\n> {h['voice']}\n\n" + h["bio"].replace(". ", ".\n"), "### 기술\n" + "\n".join(f"- {skill}" for skill in h["skills"]))
		join = "과" if (ord(h["name"][-1]) - 0xAC00) % 28 else "와"
		out["용사-도감"].append((f"{h['name']} — {h['job']}", [
			([box(color, picture(f"card_{i}"), *parted(*body))], {f"card_{i}": lambda i=i: art.hero_card(i)}),
			([box(color, picture(f"full_{i}"), say(f"💬 {h['name']}{join} 함께 버틴 이야기를 아래에 남겨 주세요!"))], {f"full_{i}": lambda i=i: art.full(i)}),
		], False))
	return out
