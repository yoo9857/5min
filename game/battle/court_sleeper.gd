## 싸움이 시작될 때부터 성문 앞에 서 있는 보스의 빈 갑옷. 제 시각이 되면 빛이 돌아오고, 그 자리에서 진짜 보스가 걷기 시작한다.
extends Node3D

## 잠든 갑옷의 빛깔과, 눈을 뜰 때 제 빛깔로 돌아오는 데 걸리는 시간
const ASLEEP := Color(0.80, 0.80, 0.94)
const WAKE_SEC := 1.1
var _sprite: SpriteVisual
var _layout: MapLayout
var _wake := -1.0


func _init(layout: MapLayout) -> void:
	_layout = layout
	name = "Sleeper"


func _ready() -> void:
	var role := ""
	for row: Dictionary in GameDB.stage_waves(_layout.map_id):
		if str(row.gate) == _layout.post_gate():
			role = str(row.monster)
	var def := GameDB.foe_def(_layout.map_id, role) if role != "" else {}
	var radius := float(def.get("radius", 1.0))
	var size := float(def.get("size", 1.0))
	_sprite = SpriteVisual.create(GameDB.FROST.sprite(_layout.map_id, role), Monster.stature(radius, size)) if role != "" else null
	if _sprite == null:
		queue_free()
		return
	_sprite.offset.y -= float(SpriteVisual.frames_of(GameDB.FROST.sprite(_layout.map_id, role))["foot"])
	_sprite.set_base_anim(&"idle_down")
	_sprite.set_tint(ASLEEP)
	add_child(_sprite)
	var shadow := Visuals.blob_shadow(1.0, 0.5)
	shadow.scale = Vector3.ONE * radius * 2.4 * size
	add_child(shadow)
	var at := _layout.gate_position(_layout.post_gate())
	position = Vector3(at.x, _layout.height_at(at), at.y)
	set_process(false)
	Events.gate_warning.connect(_on_warning)
	Events.boss_spawned.connect(func(_id: String) -> void: queue_free())


## 문지기의 차례가 다가온다: 갑옷에 빛이 돌아온다
func _on_warning(warnings: Array[Dictionary], _lead: float) -> void:
	for warning: Dictionary in warnings:
		if str(warning.get("id", "")) == _layout.post_gate() and _wake < 0.0:
			_wake = 0.0
			set_process(true)


func _process(delta: float) -> void:
	_wake = minf(WAKE_SEC, _wake + delta)
	_sprite.set_tint(ASLEEP.lerp(Color.WHITE, smoothstep(0.0, WAKE_SEC, _wake)))
	if _wake >= WAKE_SEC:
		set_process(false)
