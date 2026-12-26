## 졌을 때의 조언 하나: 이번 판에서 실제로 있었던 일을 보고 다음에 바꿔 볼 것 한 가지만 말한다 (결과 창, docs/ONBOARDING.md).
## 해당하는 것 가운데 덜 들은 것부터 — 같은 말을 되풀이하지 않는다. 기준 수는 balance guide.coach.
class_name DefeatCoach
extends HBoxContainer

const PICTURE := Vector2(212, 96)
## 조언이 길어도 결과 창이 늘어나지 않게 글자를 줄여 넣는 높이
const TEXT := 88.0
## 조언 → 보여 줄 움직이는 그림 (먼저 적은 것이 더 급한 까닭)
const SCENES := { "showdown": "boss", "gold": "build", "few": "build", "hunted": "hunted", "match": "match", "special": "special", "mix": "mix", "boss": "boss", "enhance": "enhance", "close": "stars", "cards": "supply" }


## 이번 판에서 고칠 점 { id, args }. 이야기 스테이지에서 졌을 때만
static func read(battle: Battle) -> Dictionary:
	var limits: Dictionary = GameDB.bal("guide.coach", {})
	var kinds := {}
	for tower: Tower in battle._towers:
		kinds[tower.tower_id] = int(kinds.get(tower.tower_id, 0)) + 1
	var special := battle._hero_defs.keys().any(func(id: String) -> bool: return kinds.has(id))
	var gold := battle._wallet.gold
	var count := battle._towers.size()
	var downed := battle._players.all(func(hero: Player) -> bool: return hero.downed)
	var found := {}
	if battle.showdown.step == Showdown.Step.FIGHT:
		found["showdown"] = []
	if gold >= int(limits.get("gold", 100)):
		found["gold"] = [gold]
	if count < int(limits.get("towers", 5)):
		found["few"] = []
	if downed:
		found["hunted"] = []
	if _fit(battle) < float(limits.get("dull", 0.0)):
		found["match"] = []
	if not special and battle._wallet.earned >= int(limits.get("special_gold", 200)):
		found["special"] = []
	if kinds.size() == 1 and count >= int(limits.get("same", 3)):
		found["mix"] = []
	if Foes.all(battle.get_tree()).any(func(foe: Monster) -> bool: return bool(foe._def.get("is_boss", false))):
		found["boss"] = []
	if Enhance.check("character", Profile.selected_class()) == Enhance.OK or Enhance.check("weapon", Profile.worn_weapon(Profile.selected_class())) == Enhance.OK:
		found["enhance"] = []
	var left := ceili(battle.duration - battle.elapsed)
	if left > 0 and left <= int(limits.get("close_sec", 60)):
		found["close"] = [left]
	found["cards"] = []
	var heard := Guide.heard()
	var best := ""
	for id: String in SCENES:
		if found.has(id) and (best == "" or int(heard.get(id, 0)) < int(heard.get(best, 0))):
			best = id
	Guide.hear(best)
	return { "id": best, "args": found[best] }


## 남은 마물에게 타워들이 얼마나 통했나 (1 = 제값, 체력이 큰 마물일수록 무겁게). 때리는 타워나 마물이 없으면 1
static func _fit(battle: Battle) -> float:
	var sum := 0.0
	var weight := 0.0
	for tower: Tower in battle._towers:
		if tower._strike == "":
			continue
		for foe: Monster in Foes.all(battle.get_tree()):
			sum += foe.match_up(tower._element, tower._strike) * foe.max_hp
			weight += foe.max_hp
	return sum / weight if weight > 0.0 else 1.0


## 결과 창의 한 줄: 움직이는 그림 + 안내하는 친구의 말
static func row(advice: Dictionary) -> DefeatCoach:
	var line := DefeatCoach.new()
	line.name = "DefeatCoach"
	line.add_theme_constant_override("separation", 14)
	var scene := LessonScene.new(PICTURE)
	scene.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	scene.process_mode = Node.PROCESS_MODE_ALWAYS
	line.add_child(scene)
	scene.play(SCENES[advice.id])
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 6)
	line.add_child(col)
	var tag := GuideNote.chip()
	tag.text = T.t("guide.coach.title", [Guide.mentor_name()])
	tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(tag)
	var words := HudKit.label("", 23)
	var text := Guide.keep(T.t("guide.coach." + str(advice.id), advice.args))
	words.custom_minimum_size.y = TEXT
	words.resized.connect(func() -> void: GuideNote.fit(words, text, Vector2(words.size.x, TEXT), Vector2i(23, 15)))
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_theme_color_override("font_color", Color("fff2b0"))
	col.add_child(words)
	return line
