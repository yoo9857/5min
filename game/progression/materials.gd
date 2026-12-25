## 상단의 재화 서랍(lobby_pouch)에 담기는 재화들. 목록은 balance.json `pouch.items` 의 한 줄씩이라, 새 재화는 줄을 더하면 서랍에 생긴다.
## (지갑에 새 재화를 두는 일은 따로다: Profile.CURRENCIES 와 서버)
class_name Materials
extends RefCounted

const StoryShortcut := preload("res://game/app/pages/story_shortcut.gd")
const RAID := "raid"


static func all() -> Array:
	return GameDB.bal("pouch.items", []) as Array


## 이 재화를 아는 플레이어인가: 하나라도 가졌거나 얻는 곳이 열렸다. 모르는 재화는 서랍에 보이지 않는다
static func known(item: Dictionary) -> bool:
	return Profile.currency(str(item["id"])) > 0 or (str(item.get("from", "")) == RAID and StoryShortcut.boss_unlocked())


static func title(item: Dictionary) -> String:
	return T.t(str(item["name"]))


## 줄의 빛
static func tone(item: Dictionary) -> Color:
	return Color(str(item["tone"]))
