## 신의 축복 화면의 단계 판: 고른 축복의 이름 · 받는 이, 1 ~ 3단계의 사다리(또는 가진 날개들), 아래 받침의 값과 [올리기].
## 테는 소환 성소의 손그림 액자(sentinel_frame): 모서리와 받침은 제 비율로 두고 사이만 늘인다
extends Control

signal raise_requested
signal step_picked(step: int)
signal wing_picked(id: String)
signal wear_requested

const Opt := preload("res://game/ui/option_skin.gd")
const Rung := preload("res://game/app/radiance_rung.gd")
const Ink := preload("res://game/app/radiance_ink.gd")
const FRAME := preload("res://art/gacha/sentinel_frame.png")
const SCALE := preload("res://art/ui/icons/scale.png")
const COIN := preload("res://art/ui/icons/coin.png")
const GLOW := preload("res://art/gacha/spark_dot.png")
const SPARK := preload("res://art/gacha/spark_star.png")
## 액자 그림을 자르는 줄: 모서리 · 늘어나는 곳 · 가운데 별 · 늘어나는 곳 · 모서리 / 위 · 늘어나는 곳 · 받침
const CUT_X: Array[float] = [12.0, 170.0, 430.0, 594.0, 854.0, 1012.0]
const CUT_Y: Array[float] = [34.0, 180.0, 1190.0, 1506.0]
## 받침의 안쪽 (그림의 px): 아래에서 · 옆에서
const TRAY := Vector4(58.0, 1290.0, 966.0, 1452.0)
const WIDE_K := 0.584
const TALL_K := 0.44

var button: Opt.Action
## 지금 보이는 줄들 (단계 1 ~ 3 또는 날개)
var rungs: Array[Rung] = []
## 판이 보여 주는 날개 (떼었어도 다시 달 수 있게 남는다)
var wing := ""
## 고른 축복의 이름 (Radiance.slots 의 id) · 그 단계
var slot := ""
var step := 0
var _kind := ""
var _name := ""
var _owner := ""
var _wide := true
var _k := WIDE_K
var _scales := 0
var _coins := 0
var _priced := false
var _beat := 1.0


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_STOP
	button = Opt.command("", 84, true)
	button.pressed.connect(func() -> void: (wear_requested if _kind == Radiance.WINGS else raise_requested).emit())
	add_child(button)


func lay(r: Rect2, wide: bool) -> void:
	_wide = wide
	_k = WIDE_K * r.size.x / 600.0 if wide else TALL_K
	position = r.position
	size = r.size
	_seat()


## 이 축복을 보여 준다. pair = { character: 용사 }, view = 입어 보는 단계 (-1 = 지금)
func tell(which: Dictionary, pair: Dictionary, busy: bool, view: int) -> void:
	slot = str(which["id"])
	_kind = str(which["kind"])
	_name = T.t(Radiance.title_key(which))
	if _kind == Radiance.WINGS:
		_tell_wings()
	else:
		_tell_steps(pair, busy, view)
	button.queue_redraw()
	queue_redraw()


func _tell_steps(pair: Dictionary, busy: bool, view: int) -> void:
	var id := Aura.SHARED if slot == Aura.STRIKE else str(pair["character"])
	step = Aura.step(slot, id)
	_owner = T.t("aura.everyone") if slot == Aura.STRIKE else T.t("radiance.only", [Gacha.item_name("character", id)])
	_stock(Aura.max_step(), false)
	for i: int in rungs.size():
		var rung := rungs[i]
		var on := (view if view >= 0 else step) == rung.step
		rung.title = T.t("aura.%s_%d" % [slot, rung.step])
		rung.note = T.t("aura.%s_%d_note" % [slot, rung.step])
		rung.gain = "+%d%%" % Aura.percent(rung.step)
		rung.dress(slot == Aura.STRIKE)
		rung.tell(rung.step <= step, rung.step == step, on, T.t("aura.now") if rung.step == step else T.t("radiance.try") if on else "")
	var why := Aura.check(slot, id)
	_priced = why != Aura.ERR_MAX and why != Aura.ERR_LOCKED
	_scales = Aura.scales(slot, id)
	_coins = Aura.coins(slot, id)
	button.text = T.t("aura.locked") if why == Aura.ERR_LOCKED else T.t("aura.max") if why == Aura.ERR_MAX else T.t("aura.raise", [step + 1])
	if why == Aura.ERR_SCALES:
		button.text = T.t("aura.short_scales", [maxi(1, _scales - Profile.currency("scales"))])
	elif why == Aura.ERR_COINS:
		button.text = T.t("enhance.short_coins")
	button.primary = why != Aura.ERR_SCALES and why != Aura.ERR_COINS
	button.disabled = busy or not _priced
	button.accessibility_name = "%s, %s" % [_name, button.text]
	_seat()


func _tell_wings() -> void:
	var owned := HeroWings.owned()
	if HeroWings.worn() != "":
		wing = HeroWings.worn()
	elif not wing in owned:
		wing = owned[0] if not owned.is_empty() else ""
	step = 0
	_priced = false
	_owner = T.t("radiance.shared")
	_stock(owned.size(), true)
	for i: int in rungs.size():
		var on := HeroWings.worn() == owned[i]
		rungs[i].title = HeroWings.title(owned[i])
		rungs[i].tell(on, on, owned[i] == wing, T.t("radiance.on") if on else "")
	var worn := wing != "" and HeroWings.worn() == wing
	button.text = T.t("radiance.take_off" if worn else "radiance.wear")
	button.primary = not worn
	button.disabled = wing == ""
	button.accessibility_name = "%s, %s" % [HeroWings.title(wing) if wing != "" else "", button.text]
	_seat()


## 줄의 수와 종류를 맞춘다
func _stock(count: int, wings: bool) -> void:
	if rungs.size() == count and (count == 0 or (rungs[0].step == 0) == wings):
		return
	for old: Rung in rungs:
		old.queue_free()
	rungs.clear()
	for i: int in count:
		var rung := Rung.new(0 if wings else i + 1, Radiance.FEATHER if wings else null)
		rung.pressed.connect(func() -> void:
			if wings:
				wing_picked.emit(HeroWings.owned()[i])
			else:
				step_picked.emit(rung.step))
		add_child(rung)
		rungs.append(rung)


## 한 단계 올랐다: 그 단계가 도장처럼 내려앉고 판이 밝아진다
func beat() -> void:
	_beat = 0.0
	if step > 0 and step <= rungs.size():
		rungs[step - 1].stamp()


## 비늘이 떠나는 자리 (화면 좌표)
func purse_spot() -> Vector2:
	return get_global_transform() * (_cost(0).position + Vector2(20, _cost(0).size.y * 0.5))


## 올리는 의식 동안 물러난다. 구슬은 제 셰이더로 그려 함께 옅어지지 않으므로 따로 알린다
func recede(left: float) -> void:
	modulate.a = left
	for rung: Rung in rungs:
		rung.recede(left)


## 단계 at 의 월계관 자리 (화면 좌표)
func seat_spot(at: int) -> Vector2:
	return get_global_transform() * (rungs[clampi(at, 1, rungs.size()) - 1].heart() if not rungs.is_empty() else size * 0.5)


func _inner() -> Rect2:
	var edge := (107.0 - CUT_X[0]) * _k + (18.0 if _wide else 10.0)
	var top := (150.0 - CUT_Y[0]) * _k + (10.0 if _wide else 4.0)
	var low := size.y - (CUT_Y[3] - 1249.0) * _k - (12.0 if _wide else 6.0)
	return Rect2(edge, top, size.x - edge * 2.0, low - top)


func _tray() -> Rect2:
	var top := size.y - (CUT_Y[3] - TRAY.y) * _k
	return Rect2((TRAY.x - CUT_X[0]) * _k, top, size.x - (TRAY.x - CUT_X[0]) * _k * 2.0, (TRAY.w - TRAY.y) * _k)


func _head() -> float:
	return 100.0 if _wide else 44.0


## 값 한 칸 (0 = 비늘 · 1 = 코인)
func _cost(i: int) -> Rect2:
	var tray := _tray()
	if _wide:
		return Rect2(tray.position.x + 32.0, tray.position.y + tray.size.y * (0.07 + 0.44 * i), 142, tray.size.y * 0.42)
	return Rect2(tray.position.x + 26.0 + 96.0 * i, tray.position.y, 92.0 + 32.0 * i, tray.size.y)


func _seat() -> void:
	var inner := _inner()
	var space := Rect2(inner.position.x, inner.position.y + _head(), inner.size.x, inner.size.y - _head())
	var count := rungs.size()
	if count > 0:
		if _kind == Radiance.WINGS and not _wide or _wide and not (_kind == Radiance.WINGS and count == 1):
			var tall := minf(168.0, space.size.y / count)
			var top := space.position.y + (space.size.y - tall * count) * 0.5
			for i: int in count:
				_put(rungs[i], Rect2(space.position.x, top + i * tall, space.size.x, tall - 8.0))
		else:
			var across := space.size.x / count
			for i: int in count:
				_put(rungs[i], Rect2(space.position.x + i * across + 3.0, space.position.y, across - 6.0, space.size.y - (0.0 if _wide else 26.0)))
	var tray := _tray()
	var from := _cost(1).end.x + 10.0 if _priced else tray.position.x + tray.size.x * 0.20
	var to := tray.end.x - (10.0 if _priced else tray.size.x * 0.20)
	var high := minf(84.0, tray.size.y + 2.0)
	_put(button, Rect2(from, tray.get_center().y - high * 0.5, to - from, high))


func _put(part: Control, r: Rect2) -> void:
	if part == button:
		part.custom_minimum_size = Vector2(0, r.size.y)
	part.position = r.position
	part.size = r.size


func _process(delta: float) -> void:
	if _beat < 1.0 and is_visible_in_tree():
		_beat = minf(1.0, _beat + delta / 0.8)
		queue_redraw()


func _draw() -> void:
	_draw_bed()
	_draw_frame()
	var inner := _inner()
	if _wide:
		var wide := Ink.line(self, _name, Rect2(inner.position.x + 6.0, inner.position.y, inner.size.x - 12.0, 50), 38, Ink.GOLD, 0.0, 7)
		draw_texture_rect(SPARK, Rect2(inner.position.x + wide - 2.0, inner.position.y - 10.0, 44, 44), false, Color("fff3c4", 0.85))
		Ink.line(self, _owner, Rect2(inner.position.x + 6.0, inner.position.y + 50.0, inner.size.x - 12.0, 30), 21, Ink.ICE)
		if _kind == Radiance.AURA:
			Ink.line(self, T.t("aura.stat"), Rect2(inner.end.x - 190.0, inner.position.y + 62.0, 176, 30), 18, Ink.GOLD, 1.0)
	else:
		var used := Ink.line(self, _name, Rect2(inner.position.x + 4.0, inner.position.y, inner.size.x * 0.5, 38), 30, Ink.GOLD, 0.0, 6)
		Ink.line(self, _owner, Rect2(inner.position.x + used + 20.0, inner.position.y + 3.0, inner.size.x - used - 24.0, 36), 19, Ink.ICE, 1.0)
		if _kind == Radiance.AURA:
			_draw_note(inner)
	_draw_chain()
	if _priced:
		_draw_cost(0, SCALE, str(_scales), Profile.currency("scales") < _scales)
		_draw_cost(1, COIN, ShopPage.grouped(_coins), Profile.currency("coins") < _coins)


## 세로 화면: 세 칸에는 설명이 들어가지 않아 보고 있는 단계의 것만 아래 한 줄로
func _draw_note(inner: Rect2) -> void:
	for rung: Rung in rungs:
		if rung.chosen:
			Ink.line(self, rung.note, Rect2(inner.position.x, inner.end.y - 28.0, inner.size.x, 28), 20, Ink.IVORY, 0.5)


## 판의 바탕: 뒤의 성소가 은은히 비치는 남색 유리와 위에서 드는 빛
func _draw_bed() -> void:
	var r := Rect2(Vector2.ZERO, size).grow(-56.0 * _k)
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
			PackedColorArray([Color(0.075, 0.115, 0.27, 0.93), Color(0.075, 0.115, 0.27, 0.93), Color(0.02, 0.028, 0.085, 0.95), Color(0.02, 0.028, 0.085, 0.95)]))
	var glow := 0.13 + 0.45 * pow(1.0 - _beat, 2.0) * Calm.light()
	var low := r.position.y + r.size.y * 0.42
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), Vector2(r.end.x, low), Vector2(r.position.x, low)]),
			PackedColorArray([Color("ffce7a", glow), Color("ffce7a", glow), Color("ffce7a", 0.0), Color("ffce7a", 0.0)]))


func _draw_frame() -> void:
	var to_x: Array[float] = [0.0, (CUT_X[1] - CUT_X[0]) * _k, size.x * 0.5 - (CUT_X[3] - CUT_X[2]) * 0.5 * _k, size.x * 0.5 + (CUT_X[3] - CUT_X[2]) * 0.5 * _k,
			size.x - (CUT_X[5] - CUT_X[4]) * _k, size.x]
	var to_y: Array[float] = [0.0, (CUT_Y[1] - CUT_Y[0]) * _k, size.y - (CUT_Y[3] - CUT_Y[2]) * _k, size.y]
	for x: int in 5:
		for y: int in 3:
			draw_texture_rect_region(FRAME, Rect2(to_x[x], to_y[y], to_x[x + 1] - to_x[x], to_y[y + 1] - to_y[y]),
					Rect2(CUT_X[x], CUT_Y[y], CUT_X[x + 1] - CUT_X[x], CUT_Y[y + 1] - CUT_Y[y]))


## 단계를 잇는 빛의 사슬: 닿은 단계까지 타오른다
func _draw_chain() -> void:
	if _kind != Radiance.AURA:
		return
	for i: int in range(1, rungs.size()):
		var a := rungs[i - 1].heart()
		var b := rungs[i].heart()
		var lit := i < step
		var way := (b - a).normalized()
		var reach := rungs[i].size.y * 0.30 if _wide else rungs[i].size.x * 0.30
		var from := a + way * reach
		var to := b - way * reach
		var across := way.orthogonal()
		if lit:
			for j: int in 7:
				draw_texture_rect(GLOW, Rect2(from.lerp(to, j / 6.0) - Vector2.ONE * 15.0, Vector2.ONE * 30.0), false, Color("ffb54a", 0.55))
		draw_colored_polygon(PackedVector2Array([from + across * 4.5, to + across * 4.5, to - across * 4.5, from - across * 4.5]), Color("2a1608"))
		draw_colored_polygon(PackedVector2Array([from + across * 2.5, to + across * 2.5, to - across * 2.5, from - across * 2.5]), Color("ffd977") if lit else Color("4d5c82"))


func _draw_cost(i: int, art: Texture2D, words: String, short: bool) -> void:
	var r := _cost(i)
	var side := minf(40.0, r.size.y * 0.92)
	draw_texture_rect(art, Rect2(r.position.x, r.get_center().y - side * 0.5, side, side), false)
	Ink.line(self, words, Rect2(r.position.x + side + 6.0, r.position.y, r.size.x - side - 6.0, r.size.y), 27 if _wide else 23, Ink.SHORT if short else Color.WHITE)
