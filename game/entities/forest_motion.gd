## 숲 마물의 보폭은 두 발이 한 번씩 지면을 밀 때 이동하는 거리다. 타격 시각은 Monster가 결정한다.
extends "res://game/entities/monster_motion.gd"

const PLANT := [&"plant_side",&"plant_down",&"plant_up"]
const WIND := [&"load_side",&"load_down",&"load_up"]
const PLANT_AT := 0.16
const LOAD_AT := 0.30
const BETWEEN := [&"stride_side",&"stride_down",&"stride_up"]
## 한 주기 거리, 준비 시간, 접촉 유지, 회수 종료, 전진량(키 대비)
const PROFILES := {
	"slime": [0.89,0.17,0.068,0.31,0.154],
	"goblin": [1.44,0.19,0.063,0.30,0.138],
	"bat": [1.50,0.15,0.048,0.26,0.147],
	"orc_elite": [2.08,0.32,0.087,0.48,0.083],
	"golem_boss": [2.57,0.43,0.102,0.62,0.056],
	"thorn_snail": [1.12,0.27,0.094,0.39,0.112],
	"axe_mantis": [1.43,0.26,0.065,0.36,0.12],
	"lantern_jelly": [2.52,0.245,0.085,0.38,0.126],
	"iron_pangolin": [1.34,0.32,0.165,0.54,0.135],
	"rose_hydra": [1.17,0.39,0.078,0.51,0.044]
}
const RELEASE_TIME := 0.085
var _unit: String
var _length: float
var _lead: float
var _contact: float
var _power: float
var _size: float
var _footed: bool
var _return_count: int
var _release_at := INF
var _pursuing := false
var _impact_axis := Vector2.DOWN


func _init(key: String,height: float) -> void:
	_unit = key
	_size = height
	var settings: Array = PROFILES[key]
	_length = settings[0]
	_lead = settings[1]
	_contact = settings[2]
	_recover = settings[3]
	_power = settings[4]
	_return_count = 4 if key in ["thorn_snail","lantern_jelly"] else 6
	_footed = key in ["goblin","iron_pangolin","axe_mantis","golem_boss","orc_elite"]


## 추격이 시작되면 그림만 짧은 회수 구간을 거친다. 실제 이동과 공격 시계는 멈추지 않는다.
func follows_target(since: float, moving := false) -> bool:
	if _pursuing or since>=_recover:
		return since>=_contact
	if moving and _release_at==INF:
		_release_at = maxf(since,minf(0.12,_contact))
	return since>=_release_at+RELEASE_TIME or since>=_recover*0.96


## 발이 닿는 순간에만 판정을 내도록 한 전투 시계에 맞춰 중간 자세를 고른다.
func _attack_frame(since: float) -> int:
	var frame := _regular_frame(since)
	if since<_release_at:
		return frame
	var end := minf(_release_at+RELEASE_TIME,_recover*0.96)
	var t := clampf((since-_release_at)/maxf(0.001,end-_release_at),0.,1.)
	var first := maxi(_regular_frame(_release_at),6 if _unit=="iron_pangolin" else 1)
	var last := 9 if _unit=="iron_pangolin" else _return_count
	return maxi(frame,mini(last,first+floori((last+1-first)*t)))


func _regular_frame(since: float) -> int:
	if _unit=="iron_pangolin":
		return mini(9,floori(10.*since/_recover))
	if since<_contact:
		return 0
	return mini(_return_count,1+floori(_return_count*(since-_contact)/(_recover-_contact)))


## 실제로 화면에 보인 마지막 보폭에서 가장 가까운 착지 자세를 선택한다.
func _plant_frame(sprite: SpriteVisual,phase: float) -> int:
	var steps := sprite.sprite_frames.get_frame_count(BETWEEN[_side])
	var last := floorf(phase*steps)/steps
	return roundi(last*4.)%4


## 타격 직전부터 가속하고 접촉 뒤 천천히 복귀한다. 바닥의 충돌 좌표에는 관여하지 않는다.
func advance(sprite: SpriteVisual,delta: float,speed: float,since: float) -> Vector3:
	_age += delta
	if _side<0:
		_side = 1
	if since==0. or since>=_recover:
		_pursuing = false
		_release_at = INF
		_impact_axis = _heading
	elif since>=_release_at+RELEASE_TIME or (_walking and since>=_recover*0.96):
		_pursuing = true
	var strike := since<_recover and not _pursuing
	var t := 0. if strike else clampf(1.-_eta/_lead,0.,1.)
	var wind := smoothstep(0.,1.,t)
	var aerial := _unit=="bat" or _unit=="lantern_jelly"
	var preparing := t>=PLANT_AT
	var stepping := _walking and not strike and not preparing
	if strike:
		_gait = 0.5 if _footed and _gait>=0.25 and _gait<0.75 else 0.
	elif stepping or (aerial and not preparing):
		var rate := 2.53 if _unit=="bat" else (1.38 if aerial else speed/_length)
		_gait = fposmod(_gait+delta*rate,1.)
	var phase := fposmod(_gait+0.5,1.) if _footed and _left else _gait
	var anim: StringName = IDLE[_side]
	var frame := 0
	if strike:
		anim = HIT[_side]
		frame = _attack_frame(since)
	elif t>=LOAD_AT:
		anim = WIND[_side]
		var count := sprite.sprite_frames.get_frame_count(anim)
		frame = mini(count-1,floori(count*inverse_lerp(LOAD_AT,1.,t)))
	elif preparing and (_walking or aerial):
		anim = PLANT[_side]
		frame = _plant_frame(sprite,phase)
	elif stepping or aerial:
		anim = BETWEEN[_side]
		frame = floori(phase*sprite.sprite_frames.get_frame_count(anim))
	if sprite.animation!=anim:
		sprite.animation = anim
	if sprite.frame!=frame:
		sprite.set_frame_and_progress(frame,0.)
	sprite.flip_h = _left
	if stepping and not aerial and wind==0. and since>=_recover:
		return Vector3.ZERO
	var thrust := maxf(smoothstep(0.61,1.,t),1.-smoothstep(_contact*0.56,_recover*0.78,since))
	var brace := wind*(1.-smoothstep(0.55,0.91,t))
	var hit := smoothstep(0.,_contact*0.5,since)-smoothstep(_contact*0.5,_recover*0.71,since)
	var direction := _impact_axis if since<_recover else _heading
	var drive := thrust-0.38*brace
	if _unit=="thorn_snail" or _unit=="rose_hydra":
		drive *= 0.74
	var shift := direction*(_size*_power*drive)
	var lift := 0.
	var squash := 0.046*brace+0.042*hit-0.022*thrust
	if _unit=="thorn_snail" or _unit=="iron_pangolin":
		squash *= 0.26
	if aerial:
		var float_amt := (1.-wind)*smoothstep(_contact,_recover,since)
		if _unit=="lantern_jelly":
			lift = (0.24-0.063*float_amt*cos(TAU*_gait-0.85))*(1.-0.44*thrust)
		else:
			lift = (0.135-0.026*float_amt*cos(TAU*_gait-0.58))*(1.-0.71*thrust)
	elif not stepping and not strike and wind==0.:
		squash += (0.012 if _unit=="slime" else 0.004)*sin(_age*3.5+_gait*TAU)
	return Vector3(shift.x,lift*_size-shift.y*0.56,squash)
