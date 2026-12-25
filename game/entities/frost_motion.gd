## 설원 종별 걸음과 공격 리듬.
extends "res://game/entities/monster_motion.gd"

const STRIDE := {"slime":0.87,"hare":1.53,"owl":1.29,"crab":0.77,"boar":1.49,
		"wisp":1.77,"kobold":1.34,"turtle":1.30,"yeti":1.56,"belfry":1.16}
var _id: String
var _height: float
var _stride := 1.0
var _flight := false
var _heavy := false
var _contact := 0.0
var _load := 0.0
var _lift := 0.0
var _drive := 0.0


func _init(key: String,height: float) -> void:
	_id = key
	_height = height
	_stride = STRIDE[key]
	_flight = key in ["owl","wisp"]
	_heavy = key in ["yeti","turtle","belfry"]
	_contact = 0.17 if _heavy else 0.113
	_recover = 0.44 if _heavy else 0.29
	_load = 0.255 if _heavy else 0.158
	_lift = 0.17 if key == "hare" else (0.104 if key == "slime" else 0.021)
	_drive = 0.182 if key in ["hare","slime","boar"] else (0.046 if _heavy else 0.102)
	if key == "belfry":
		_load = 0.40
		_contact = 0.20
		_recover = 0.61
		_drive = 0.085


func lead() -> float:
	return _load


## 종탑 골렘은 한 걸음에 한 번씩 체중을 싣는다. 첫 접촉 직후 무릎이 충격을 받고, 다음 발을 뗄 때 어깨가 올라간다.
func advance(sprite: SpriteVisual,delta: float,speed: float,since: float) -> Vector3:
	_age += delta
	if _side<0:
		_side = 1
	var hit := since<_recover
	var load_up := 1.0-smoothstep(0.0,_load,_eta) if not hit else 0.0
	var moving := _walking and not hit and load_up<0.61
	_step = move_toward(_step,1.0 if moving else 0.0,delta*8.4)
	if moving or _flight:
		var rate := speed/_stride if not _flight else (2.05 if _id=="owl" else 1.73)
		_gait = fposmod(_gait+delta*minf(3.6,rate),1.0)
	var rig := _id=="belfry" and _side==0
	var mode: StringName = &"stride_side" if rig else WALK[_side]
	var frame := floori(_gait*sprite.sprite_frames.get_frame_count(mode))
	if hit:
		mode = HIT[_side]
		frame = 0 if since<_contact else (1 if since<_recover*0.73 else 2)
		if rig:
			frame = clampi(1+floori((since-_contact)/0.082),0,5)
	elif rig and load_up>0.28:
		mode = &"load_side"
		frame = 0 if _eta>0.19 else (1 if _eta>0.067 else 2)
	elif _id=="hare" and _side==1 and load_up>0.19:
		mode = &"load_down"
		frame = 0 if _eta>0.061 else 1
	elif load_up>0.52:
		if _id=="belfry":
			mode = IDLE[_side]
		frame = 0
	elif not moving and not _flight:
		mode = IDLE[_side]
		frame = 0
	if sprite.animation != mode:
		sprite.animation = mode
	if sprite.frame != frame:
		sprite.set_frame_and_progress(frame,0.0)
	sprite.flip_h = _left
	var t := TAU*_gait
	var rise := sin(t)
	var sway := 0.0
	var spring := 0.0
	var lift := 0.0
	if _id=="belfry":
		var phase := fposmod(_gait*2.0,1.0)
		var plant := 1.0-smoothstep(0.0,0.26,phase)
		plant += smoothstep(0.85,1.0,phase)
		spring = (0.016*plant-0.005)*_step
		sway = 0.0 if rig else 0.018*cos(t-0.36)*_step
	elif _id=="boar" and _side==0:
		lift = 0.017*rise*rise*_step
		spring = cos(2.0*t-0.42)*0.022*_step
	elif _id=="kobold" and _side==2:
		lift = 0.036*rise*rise*_step
		sway = 0.024*cos(t-0.3)*_step
		spring = cos(2.0*t)*0.012*_step
	elif _flight:
		lift = (0.14-0.043*cos(t-0.68)) if _id=="owl" else (0.18+0.059*cos(t))
		sway = 0.019*rise
	elif _id=="hare":
		var air := clampf((_gait-0.17)/0.57,0.0,1.0)
		var arc := 4.0*air*(1.0-air)
		lift = _lift*arc*_step
		spring = (0.042*cos(t+0.32)-0.012*arc)*_step
	elif _id=="slime":
		var jump := maxf(0.0,-rise)
		lift = _lift*jump*_step
		spring = (0.063*maxf(0.0,rise)-0.026*jump)*_step
	else:
		lift = _lift*rise*rise*_step
		sway = cos(t)*0.022*_step
		spring = cos(t*2.0)*0.018*_step
	var idle := sin(_age*3.18+t)*0.012*(1.0-_step)
	var strike := 1.0-smoothstep(_contact*0.44,_recover*0.84,since)
	var back := smoothstep(_contact,_recover*0.75,since)*(1.0-smoothstep(_recover*0.75,_recover,since))
	var force := _drive*(strike-0.47*load_up-0.16*back)
	if rig:
		var reach := smoothstep(0.0,0.11,since)
		force = 0.028*strike*reach-0.012*load_up*smoothstep(0.0,0.08,_eta)
	var body := (_heading*force+Vector2(-_heading.y,_heading.x)*sway*(1.0-strike))*_height
	var impact := (0.18 if _id=="hare" else (0.064 if _flight else 0.026))*strike
	var squash := spring*(1.0-strike)+idle+0.066*load_up-0.037*strike+0.022*back
	if _id=="belfry":
		var settle := smoothstep(0.0,0.067,since)-smoothstep(0.067,0.38,since)
		squash = spring+idle*0.45+0.048*load_up+0.064*settle-0.019*back
		if rig:
			squash *= 0.42
		impact = 0.0
	return Vector3(body.x,(_height*(lift*(1.0-strike)+impact)-body.y*0.64),squash)
