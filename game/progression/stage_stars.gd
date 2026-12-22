## 이야기 판의 별 수: 수호석(마법진)이 남은 비율로 1 ~ 3개 (balance story.star_circle). 전투와 로컬 서버가 같이 쓴다.
## 서버 쪽 코드(자동 로드 Backend)가 Battle 이름을 부르면 전투 전체가 첫 화면보다 먼저 읽혀 실행 직후 멈춘다 (docs/PERFORMANCE.md)
class_name StageStars


static func of(circle_ratio: float) -> int:
	var stars := 1
	for need: Variant in GameDB.bal("story.star_circle", []):
		if circle_ratio >= float(need):
			stars += 1
	return stars
