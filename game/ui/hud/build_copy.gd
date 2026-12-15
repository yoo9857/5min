## 설치 칸은 짧은 이름을 쓰고, 새로 추가된 타워는 원래 이름으로 표시한다.
extends RefCounted


static func title(def: Dictionary) -> String:
	return T.data("build", str(def.get("id", "")), "title", str(def.get("name", "")))


## 교체하면 보게 될 묶음 이름. 줄을 나눌 위치는 번역에서 정한다.
static func swap(special: bool) -> String:
	return T.t("build.swap_basic" if special else "build.swap_special", ["\n"])


static func empty() -> String:
	return T.t("build.empty")


static func install() -> String:
	return T.t("build.install")
