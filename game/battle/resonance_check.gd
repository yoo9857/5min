## 지금 전투에서 이 자동 스킬이 공명 필살기(용사 · 무기가 같은 스킬)로 터지는가. 금빛 연출(BattleFx) · 공명음(Sfx)이 같이 묻는다.
## SkillRunner 이름을 부르지 않는다: Sfx 는 자동 로드라, 이름 하나로 용사 · 전투 코드가 첫 화면 전에 읽힌다 (린트 boot-light)
class_name ResonanceCheck


static func firing(tree: SceneTree, id: String) -> bool:
	return tree != null and tree.get_nodes_in_group("skill_runners").any(func(n: Node) -> bool: return bool(n.call("is_resonant", id)))
