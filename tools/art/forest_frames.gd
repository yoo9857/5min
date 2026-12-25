## 챕터 1 원화는 원본 그대로 보존하고, 전투용 프레임은 오프라인으로 묶는다. 그 뒤에 python tools/art/pack_sheets.py (여백 자르기). 골렘은 golem_rig.py 가 큰 원화로 따로 만든다
extends SceneTree

const Rig := preload("res://tools/art/forest_guard.gd")

const Marsh := preload("res://tools/art/marsh_rig.gd")
const CYCLE := preload("res://tools/art/forest_cycle.gd")
const Flight := preload("res://tools/art/forest_flight.gd")
const NEW_RIG := {
	"rose_hydra":preload("res://tools/art/hydra_rig.gd"),
	"iron_pangolin":preload("res://tools/art/pangolin_rig.gd"),
	"axe_mantis":preload("res://tools/art/mantis_rig.gd"),
}
const POND := ["thorn_snail","lantern_jelly"]
const RAW := "res://art/sprites/raw/forest/"
const OUT := "res://art/sprites/"
const PROOF := "res://evidence/chapter1/motion/"
const EXTRA := ["thorn_snail","axe_mantis","lantern_jelly","iron_pangolin","rose_hydra"]
const NAMES := ["goblin","orc_elite","slime","bat"]+EXTRA
const PAINT := preload("res://tools/art/forest_palette.gd")


func read(id: String) -> Array[Image]:
	var image := Image.load_from_file(RAW+id+".png")
	assert(image.get_size()==Vector2i(1536,1024))
	var data := image.get_data()
	for i: int in range(3,data.size(),4):
		data[i] = roundi(255.*smoothstep(72.,173.,data[i]))
	image = Image.create_from_data(1536,1024,false,Image.FORMAT_RGBA8,data)
	var result: Array[Image] = []
	for i: int in 24:
		var r := Rect2i(i%6*256,i/6*256,256,256)
		if id=="bat" and i<18:
			var left: int = [0,256,507,778,1024,1280,1536][i%6]
			var right: int = [0,256,507,778,1024,1280,1536][i%6+1]
			r.position.x = left
			r.size.x = right-left
		if id=="axe_mantis" and i>=18:
			var cuts := [0,256,534,738,1024,1250,1536]
			r.position.x = cuts[i-18]
			r.size.x = cuts[i-17]-r.position.x
		if id=="orc_elite" and i in [15,17,21,23]:
			if i<18:
				r.size.y -= 10
			else:
				r.position.y -= 10
				r.size.y += 10
		var pic := image.get_region(r)
		if id not in POND and not "guide" in OS.get_cmdline_user_args():
			PAINT.finish(id,pic)
		pic.fix_alpha_edges()
		result.append(pic)
	return result


func guide(id: String,parts: Array[Image]) -> void:
	var board := Image.create(1536,768,false,Image.FORMAT_RGBA8)
	board.fill(Color("445b69"))
	for row: int in 3:
		for col: int in 6:
			var at := Vector2i(col*256,row*256)
			board.blend_rect(parts[row*6+col],Rect2i(0,0,256,256),at)
			for k: int in range(0,256,16):
				var colr := Color(1,0.8,0.1,0.20 if k%64==0 else 0.07)
				for j: int in 256:
					for pt: Vector2i in [at+Vector2i(k,j),at+Vector2i(j,k)]:
						board.set_pixelv(pt,board.get_pixelv(pt).blend(colr))
	board.save_png(PROOF+id+"_guide.png")


const METRICS := {
	"goblin":[184,128,109,212],"orc_elite":[260,180,146,220],
	"bat":[180,136,94,172],"slime":[132,108,72,151],
	"thorn_snail":[144,136,104,191],"axe_mantis":[180,140,118,225],"lantern_jelly":[156,136,104,188],
	"iron_pangolin":[216,164,126,173],"rose_hydra":[284,224,180,216]
}
const DIRS := ["side","down","up"]


func _place(id: String,tile: int,pic: Image,atlas: Image,cell: Vector2i,scale: float,columns: int) -> bool:
	var bounds := pic.get_used_rect()
	if not bounds.has_area():
		printerr(id," empty ",tile)
		return false
	var pivot := Vector2(128,235)
	if pic.get_width()==384:
		pivot = CYCLE.PIVOT

	var dims := Vector2i((Vector2(bounds.size)*scale).round())
	var local := Vector2i(cell.x/2,cell.y-8)+Vector2i(((Vector2(bounds.position)-pivot)*scale).round())
	if not Rect2i(Vector2i(2,2),cell-Vector2i(4,4)).encloses(Rect2i(local,dims)):
		printerr(id," exceeds ",tile," ",local," ",dims," ",cell)
		return false
	var frame := pic.get_region(bounds)
	frame.resize(dims.x,dims.y,Image.INTERPOLATE_LANCZOS)
	if Rig.PARTS.has(id) or id=="rose_hydra":
		_clear_specks(frame)
	atlas.blit_rect(frame,Rect2i(Vector2i.ZERO,dims),Vector2i(tile%columns,tile/columns)*cell+local)
	return true


## 무기나 돌팔을 자른 경계가 축소 후 한두 픽셀씩 떨어져 남은 경우만 지운다.
func _clear_specks(pic: Image) -> void:
	var w := pic.get_width()
	var h := pic.get_height()
	var data := pic.get_data()
	for y: int in h:
		for x: int in w:
			var i := 4*(y*w+x)+3
			if data[i]<60 or (x>0 and data[i-4]>160 and x+1<w and data[i+4]>160):
				continue
			var neighbor := _single_neighbor(data,w,h,x,y)
			if neighbor==-1:
				pic.set_pixel(x,y,Color.TRANSPARENT)
			elif neighbor>=0 and _single_neighbor(data,w,h,neighbor%w,neighbor/w)==y*w+x:
				pic.set_pixel(x,y,Color.TRANSPARENT)


func _single_neighbor(data: PackedByteArray,w: int,h: int,x: int,y: int) -> int:
	var neighbor := -1
	for v: int in range(maxi(0,y-1),mini(h,y+2)):
		for u: int in range(maxi(0,x-1),mini(w,x+2)):
			if (x!=u or y!=v) and data[4*(v*w+u)+3]>60:
				if neighbor>=0:
					return -2
				neighbor = v*w+u
	return neighbor


func _compress(import_path: String) -> bool:
	var settings := ConfigFile.new()
	if FileAccess.file_exists(import_path):
		settings.load(import_path)
	settings.set_value("remap","importer","texture")
	settings.set_value("remap","type","CompressedTexture2D")
	settings.set_value("params","compress/mode",2)
	settings.set_value("params","compress/high_quality",true)
	settings.set_value("params","mipmaps/generate",false)
	settings.set_value("params","process/fix_alpha_border",true)
	settings.set_value("params","detect_3d/compress_to",1)
	if settings.save(import_path) != OK:
		return false
	return true


func _save(key: String,frames: Array[Image],anims: Dictionary) -> bool:
	var spec: Array = METRICS[key]
	var cw: int = spec[0]
	var ch: int = spec[1]
	var folder := OUT+key+"/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var columns := 4
	while ch*ceili(float(frames.size())/columns)>4096:
		columns += 2
		if cw*columns>4096:
			printerr(key," exceeds atlas limit")
			return false
	var atlas := Image.create(cw*columns,ch*ceili(float(frames.size())/columns),false,Image.FORMAT_RGBA8)
	var slots := {}
	for i: int in frames.size():
		if not _place(key,i,frames[i],atlas,Vector2i(cw,ch),float(spec[2])/spec[3],columns):
			return false
		slots[str(i)] = i
	atlas.fix_alpha_edges()
	if atlas.save_png(folder+"moves.png") != OK:
		return false
	if key in EXTRA:
		var icon := frames[anims.idle_down.frames[0]]
		if icon.get_region(icon.get_used_rect().grow(4)).save_png(folder+"frame_00.png")!=OK:
			return false
	if not _compress(folder+"moves.png.import") or (key in EXTRA and not _compress(folder+"frame_00.png.import")):
		return false
	var data := {"name":key,"frame_w":cw,"frame_h":ch,"frame_count":frames.size(),"pivot":"bottom_center",
			"pad":[0,ch-spec[2]],"atlas":{"file":"moves.png","columns":columns,"cell":[cw,ch],"cells":slots},"anims":anims}
	var file := FileAccess.open(folder+key+".json",FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data,"\t")+"\n")
	file.close()
	print(key," ",atlas.get_size()," frames ",frames.size())
	return true


func _build(id: String) -> bool:
	var parts := read(id)
	if "guide" in OS.get_cmdline_user_args():
		guide(id,parts)
		return true
	var specialist: CYCLE = NEW_RIG[id].new(parts) if NEW_RIG.has(id) else null
	if id in ["slime","bat"]:
		specialist = Flight.new(id,parts)
	var rig := Rig.new(id,parts) if Rig.PARTS.has(id) else null
	var marsh := Marsh.new(id,parts) if id in POND else null
	var anims := {}
	for row: int in 3:
		var steps := 12
		var idle := row*6
		var dir: String = DIRS[row]
		# 마지막 보폭의 어느 지점에서 멈춰도 같은 쪽 다리로 체중을 받는다.
		var start := parts.size()
		for k: int in 4:
			var phase := k*0.25
			if rig!=null:
				parts.append(rig.pose(row,phase,0.48))
			elif specialist!=null:
				parts.append(specialist.render(row,phase,-1,0.48))
			else:
				parts.append(marsh.pose(row,lerp_angle(phase*TAU,0.,0.5)/TAU))
		anims["plant_"+dir] = {"frames":range(start,start+4),"fps":12,"loop":false}
		if specialist!=null:
			specialist.bake(row,dir,parts,anims)
			continue
		if marsh!=null:
			marsh.bake(row,dir,parts,anims)
			continue
		if rig!=null:
			idle = parts.size()
			parts.append(rig.pose(row,0.,0.))
			rig.contacts.clear()
			var stride := []
			for frame: int in steps:
				var pose := rig.pose(row,float(frame)/steps)
				if frame%(steps/6)==0:
					var index := row*6+frame/(steps/6)
					stride.append(index)
					parts[index] = pose
				else:
					stride.append(parts.size())
					parts.append(pose)
			anims["stride_"+dir] = {"frames":stride,"fps":steps,"loop":true}
			if not _check_feet(id,dir,steps,rig.contacts):
				return false
			if id=="orc_elite":
				# 두 지지발 각각 보행 주기의 첫 1/12 동안 보폭과 팔 흔들림을 함께 늘린다.
				var resume := []
				for foot: int in 2:
					for k: int in 3:
						var phase := 0.5*foot+(k+0.5)/36.
						resume.append(parts.size())
						parts.append(rig.pose(row,phase,[0.18,0.49,0.80][k]))
				anims["resume_"+dir] = {"frames":resume,"fps":steps,"loop":false}
			rig.bake_attack(row,dir,parts,anims,idle)
			anims["idle_"+dir] = {"frames":[idle],"fps":8,"loop":true}
			anims["walk_"+dir] = {"frames":range(row*6,row*6+6),"fps":12,"loop":true}
			continue
	anims.idle = anims.idle_down
	anims.attack = anims.attack_down
	if rig!=null:
		guide(id+"_rig",parts)
	if "rig" in OS.get_cmdline_user_args():
		return true
	return _save(id,parts,anims)


func _check_feet(id: String,dir: String,steps: int,feet: Array) -> bool:
	var left := 0
	var right := 0
	for k: int in steps:
		var a: Array = feet[2*k]
		var b: Array = feet[2*k+1]
		if a[2]!=-b[2] or absf(absf(a[1]-b[1])-0.5)>0.001 or minf(a[5],b[5])>0.001:
			printerr(id," lost contact ",dir,k)
			return false
		left += int(a[5]>0.01)
		right += int(b[5]>0.01)
	var proof := FileAccess.open(PROOF+id+"_"+dir+"_feet.json",FileAccess.WRITE)
	proof.store_string(JSON.stringify(feet))
	return left==right and left==steps/2-1


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PROOF))
	var ok := true
	for id: String in NAMES:
		if "only" in OS.get_cmdline_user_args() and not id in OS.get_cmdline_user_args():
			continue
		if not _build(id):
			ok = false
	quit(0 if ok else 1)
