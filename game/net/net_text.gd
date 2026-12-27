## 서버 오류 코드 → 화면 안내 한 줄 (texts.csv net.*)
class_name NetText
extends RefCounted


static func error(code: String) -> String:
	match code:
		Backend.ERR_OFFLINE:
			return T.t("net.offline")
		Backend.ERR_DATA:
			return T.t("live.need_app" if Backend.live != null and Backend.live.needs_app else "live.outdated")
		Backend.ERR_CHANGED:
			return T.t("net.changed")
		"implausible":
			return T.t("net.implausible")
		Backend.ERR_NICKNAME_BANNED:
			return T.t("settings.nickname_banned")
	return T.t("net.failed", [code])
