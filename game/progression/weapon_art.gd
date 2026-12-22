## 무기 그림 한 장 (art/weapons/<id>.png). 뽑기 · 상점 같은 데이터 코드도 쓰므로 화면(WeaponPage)과 떨어뜨려 둔다:
## 자동 로드가 화면 스크립트 이름을 부르면 그 화면의 그림 · 셰이더가 첫 화면보다 먼저 줄줄이 읽혀 실행 직후 멈춘다 (docs/PERFORMANCE.md)
class_name WeaponArt

const DIR := "res://art/weapons/%s.png"


static func of(id: String) -> Texture2D:
	var path := DIR % id
	return load(path) as Texture2D if ResourceLoader.exists(path) else null
