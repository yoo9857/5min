## 축소한 전투 시트와 실제 원화 분리 지점을 비교하는 제작용 보드.
extends SceneTree

const ROOT := "res://evidence/chapter1/motion/"
const PATH := "res://art/sprites/"
const KEYS := ["thorn_snail","lantern_jelly"]


func _initialize() -> void:
	if "joints" in OS.get_cmdline_user_args():
		_anchors()
	elif "cast" in OS.get_cmdline_user_args():
		_cast()
	elif "trio" in OS.get_cmdline_user_args():
		_trio()
	elif "raw" in OS.get_cmdline_user_args():
		_raw()
	else:
		_sheet()
	quit()


const FOREST := ["axe_mantis","iron_pangolin","rose_hydra"]


func _trio() -> void:
	var args := OS.get_cmdline_user_args()
	var overlay := "grid" in args
	for id: String in FOREST:
		if "only" in args and not id in args:
			continue
		if overlay:
			var grid := Image.create(1536,256,false,Image.FORMAT_RGBA8)
			grid.fill(Color("4c6472"))
			var src := Image.load_from_file(PATH+"raw/forest/"+id+".png")
			for col: int in 6:
				var index: int = [0,6,12,18,19,21][col]
				grid.blend_rect(src,Rect2i(index%6*256,index/6*256,256,256),Vector2i(col*256,0))
			for y: int in 256:
				for x: int in 1536:
					if x%16==0 or y%16==0:
						grid.set_pixel(x,y,grid.get_pixel(x,y).blend(Color(0.34,1.,0.85,0.37 if x%64==0 or y%64==0 else 0.14)))
			grid.save_png(ROOT+id+"_joints.png")
			continue
		var folder := PATH+id+"/"
		var atlas := Image.load_from_file(folder+"moves.png")
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder+id+".json"))
		var cell := Vector2i(data.frame_w,data.frame_h)
		var board := Image.create(1560,900,false,Image.FORMAT_RGBA8)
		if "zoom" in args:
			board = Image.create(1200,900,false,Image.FORMAT_RGBA8)
		board.fill(Color("1c344c"))
		for i: int in 3:
			var dir: String = ["side","down","up"][i]
			if "zoom" in args:
				var zoom: Array = [data.anims["walk_"+dir].frames[-1],data.anims["load_"+dir].frames[2],data.anims["attack_"+dir].frames[0],data.anims["attack_"+dir].frames[2]]
				for n: int in 4:
					var index := int(zoom[n])
					var tile := atlas.get_region(Rect2i(Vector2i(index%4,index/4)*cell,cell))
					var crop := tile.get_used_rect()
					tile = tile.get_region(crop)
					var factor := 280./maxf(crop.size.x,crop.size.y)
					tile.resize(roundi(crop.size.x*factor),roundi(crop.size.y*factor),Image.INTERPOLATE_NEAREST)
					board.blend_rect(tile,Rect2i(Vector2i.ZERO,tile.get_size()),Vector2i(300*n+150-tile.get_width()/2,300*i+288-tile.get_height()))
				continue
			for row: int in 2:
				var seq: Array = data.anims.get("stride_"+dir,data.anims["walk_"+dir]).frames
				if row==1:
					seq = data.anims["load_"+dir].frames+data.anims["attack_"+dir].frames
				for j: int in mini(seq.size(),12):
					var k := int(seq[j])
					var pic := atlas.get_region(Rect2i(Vector2i(k%4,k/4)*cell,cell))
					var scale := minf(130./cell.x,148./cell.y)
					pic.resize(roundi(cell.x*scale),roundi(cell.y*scale),Image.INTERPOLATE_LANCZOS)
					var pos := Vector2i(j*130+65-pic.get_width()/2,(i*2+row)*150+147-pic.get_height())
					board.blend_rect(pic,Rect2i(Vector2i.ZERO,pic.get_size()),pos)
		board.save_png(ROOT+id+("_zoom.png" if "zoom" in args else "_poses.png"))


func _anchors() -> void:
	for key: String in ["goblin","orc_elite","golem_boss","bat","slime"]:
		var raw := Image.load_from_file(PATH+"raw/forest/"+key+".png")
		var board := Image.create(1536,512,false,Image.FORMAT_RGBA8)
		board.fill(Color("354960"))
		for i: int in 12:
			var idx: int = [0,2,6,8,12,14,18,19,20,21,22,23][i]
			board.blend_rect(raw,Rect2i(idx%6*256,idx/6*256,256,256),Vector2i(i%6*256,i/6*256))
		for y: int in 512:
			for x: int in 1536:
				if x%16==0 or y%16==0:
					board.set_pixel(x,y,board.get_pixel(x,y).blend(Color(0.58,0.95,1.,0.36 if x%64==0 or y%64==0 else 0.12)))
		board.save_png(ROOT+"anchor_"+key+".png")


func _cast() -> void:
	var keys := ["slime","bat","goblin","orc_elite","golem_boss"]
	for mode: String in ["side","down","up","walk"]:
		var board := Image.create(1440,760,false,Image.FORMAT_RGBA8)
		board.fill(Color("1c344c"))
		for i: int in keys.size():
			var folder: String = PATH+keys[i]+"/"
			var atlas := Image.load_from_file(folder+"moves.png")
			var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder+keys[i]+".json"))
			var cell := Vector2i(data.frame_w,data.frame_h)
			var cols: int = data.atlas.columns
			var seq: Array
			if mode=="walk":
				seq = data.anims.get("stride_side",data.anims.walk_side).frames
			else:
				seq = [data.anims["walk_"+mode].frames[3]]+data.anims["load_"+mode].frames+data.anims["attack_"+mode].frames
			var factor := minf(143./cell.x,150./cell.y)
			for n: int in mini(10,seq.size()):
				var index: int = seq[n]
				var tile := atlas.get_region(Rect2i(Vector2i(index%cols,index/cols)*cell,cell))
				tile.resize(roundi(cell.x*factor),roundi(cell.y*factor),Image.INTERPOLATE_LANCZOS)
				board.blend_rect(tile,Rect2i(Vector2i.ZERO,tile.get_size()),Vector2i(144*n+72-tile.get_width()/2,152*i+150-tile.get_height()))
		board.save_png(ROOT+"cast_"+mode+".png")


func _raw() -> void:
	var board := Image.create(1024,512,false,Image.FORMAT_RGBA8)
	board.fill(Color("435868"))
	for row: int in 2:
		var src := Image.load_from_file(PATH+"raw/forest/"+KEYS[row]+".png")
		for col: int in 4:
			var index: int = [[18,20,12,6],[0,6,12,19]][row][col]
			board.blend_rect(src,Rect2i(index%6*256,index/6*256,256,256),Vector2i(col*256,row*256))
	for y: int in 512:
		for x: int in 1024:
			if x%16==0 or y%16==0:
				board.set_pixel(x,y,board.get_pixel(x,y).blend(Color(0.3,0.95,0.88,0.4 if x%64==0 or y%64==0 else 0.14)))
	board.save_png(ROOT+"layers.png")


func _sheet() -> void:
	var board := Image.create(1440,900,false,Image.FORMAT_RGBA8)
	board.fill(Color("192d3b"))
	for id: String in KEYS:
		var folder: String = PATH+id+"/"
		var atlas := Image.load_from_file(folder+"moves.png")
		var metadata: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder+id+".json"))
		var cell := Vector2i(metadata.frame_w,metadata.frame_h)
		for row: int in 3:
			var dir: String = ["side","down","up"][row]
			var seq: Array = metadata.anims.get("stride_"+dir,metadata.anims["walk_"+dir]).frames
			var line := 3*KEYS.find(id)+row
			for i: int in 9:
				var wind: Array = metadata.anims["load_"+dir].frames
				var strike: Array = metadata.anims["attack_"+dir].frames
				var k: int
				if "attack" in OS.get_cmdline_user_args():
					k = int(wind[i+1] if i<4 else strike[i-4])
				else:
					k = int(seq[i*seq.size()/6] if i<6 else (wind[2] if i==6 else strike[0 if i==7 else 2]))
				var pic := atlas.get_region(Rect2i(Vector2i(k%4,k/4)*cell,cell))
				var scale := minf(155./cell.x,149./cell.y)
				pic.resize(roundi(cell.x*scale),roundi(cell.y*scale),Image.INTERPOLATE_LANCZOS)
				var size := pic.get_size()
				board.blend_rect(pic,Rect2i(Vector2i.ZERO,size),Vector2i(i*160+80-size.x/2,line*150+149-size.y))
	board.save_png(ROOT+("marsh_hit.png" if "attack" in OS.get_cmdline_user_args() else "marsh.png"))
