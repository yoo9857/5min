## godot --headless --path . --script res://tools/art/frost_frames.gd   그 뒤에 python tools/art/pack_sheets.py (여백 자르기)
## 원본은 내보내기에서 제외하고, 발밑 정렬한 게임용 아틀라스와 로비용 초상만 내보낸다.
extends SceneTree

const RAW := "res://art/sprites/raw/frost/"
const OUT := "res://art/sprites/frost/"
const PROOF := "res://evidence/chapter2/foes/"
const SIX := preload("res://tools/art/frost_six.gd")
const IDS := ["slime","hare","owl","crab","boar","wisp","kobold","turtle","yeti","belfry"]
const NAMES := ["01-Slime","02-Hare","03-Owl","04-Crab","05-Boar","06-Wisp","07-Kobold","08-Turtle","09-Yeti","Belfry-Golem"]


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(PROOF)
	if "pack" in OS.get_cmdline_user_args():
		for page: int in 5:
			if "belfry" in OS.get_cmdline_user_args() and page!=4:
				continue
			var sheet := read(RAW+"motion%d.png" % page)
			for half: int in 2:
				if "belfry" in OS.get_cmdline_user_args() and half!=1:
					continue
				if not pack(sheet,2*page+half):
					quit(1)
					return
		quit(0)
		return
	var pages: Array[Image] = []
	for i: int in IDS.size():
		if i%2 == 0:
			var page := Image.create(1024,512,false,Image.FORMAT_RGBA8)
			page.fill(Color("00ff00"))
			pages.append(page)
		var folder: String = OUT+IDS[i]+"/"
		DirAccess.make_dir_recursive_absolute(folder)
		var art := SIX.boss(1) if i==9 else read(RAW+"Frost-"+NAMES[i]+"-V3.png")
		var box := art.get_used_rect()
		art = art.get_region(box)
		var portrait := fit(art,384 if i == 9 else 232)
		portrait.fix_alpha_edges()
		if portrait.save_png(folder+"frame_00.png") != OK:
			quit(1)
			return
		var ref := fit(art,466)
		pages.back().blend_rect(ref,Rect2i(Vector2i.ZERO,ref.get_size()),Vector2i(256+(i%2)*512,256)-ref.get_size()/2)
		print(IDS[i]," ",box)
	for i: int in pages.size():
		if pages[i].save_png(PROOF+"ref%d.png" % i) != OK:
			quit(1)
			return
	quit(0)


func read(path: String) -> Image:
	var img := Image.load_from_file(path)
	img.convert(Image.FORMAT_RGBA8)
	var bytes := img.get_data()
	for k: int in range(0,bytes.size(),4):
		var r := int(bytes[k])
		var g := int(bytes[k+1])
		var b := int(bytes[k+2])
		var excess := g-maxi(r,b)
		if excess < 26:
			continue
		if excess>134 or g>203 and excess>105:
			bytes[k] = 0
			bytes[k+1] = 0
			bytes[k+2] = 0
			bytes[k+3] = 0
			continue
		var alpha := 1.0-smoothstep(26.0,164.0,float(excess))
		bytes[k+1] = clampi(roundi((g-255.0*(1.0-alpha))/maxf(alpha,0.1)),0,maxi(r,b))
		bytes[k+3] = roundi(bytes[k+3]*alpha)
	var cut := Image.create_from_data(img.get_width(),img.get_height(),false,Image.FORMAT_RGBA8,bytes)
	cut.fix_alpha_edges()
	return cut


func fit(img: Image, extent: int) -> Image:
	var result := img.duplicate() as Image
	var size := Vector2(img.get_size())
	size *= extent/maxf(size.x,size.y)
	result.resize(roundi(size.x),roundi(size.y),Image.INTERPOLATE_LANCZOS)
	return result


func pack(sheet: Image, index: int) -> bool:
	var key: String = IDS[index]
	var folder := OUT+key+"/"
	var cell := Vector2i(sheet.get_width()/4,sheet.get_height()/6)
	var frames: Array[Image] = []
	var widest := 0
	var tallest := 0
	var neutral_h := 0
	for i: int in 12:
		var origin := Vector2i(i%4,i/4+3*(index%2))*cell
		var area := Rect2i(origin,cell)
		if index>=8 and i in [2,3]:
			if i == 2:
				area.size.x -= 14
			else:
				area.position.x -= 14
				area.size.x += 14
		var chunk := sheet.get_region(area)
		var bounds := chunk.get_used_rect()
		if bounds.size.x<72 or bounds.size.y<78 or bounds.position.x<1 or bounds.end.x>area.size.x-1 or bounds.position.y<1 or bounds.end.y>area.size.y-1:
			printerr("칸 경계 확인 ",key," ",i," ",bounds)
			return false
		frames.append(chunk.get_region(bounds))
		widest = maxi(widest,bounds.size.x)
		tallest = maxi(tallest,bounds.size.y)
		if i == 5:
			neutral_h = bounds.size.y
	var factor := minf(1.0,(230.0 if key in ["turtle","yeti","boar","belfry"] else 180.0)/maxi(widest,tallest))
	var cw := ceili((widest*factor+12.0)/4.0)*4
	var ch := ceili((tallest*factor+16.0)/4.0)*4
	if key == "hare":
		var extra := Image.load_from_file(RAW+"hare_front.png")
		var tile := extra.get_size()/2
		for j: int in 4:
			var pose := extra.get_region(Rect2i(Vector2i(j%2,j/2)*tile,tile))
			var face := fit(pose.get_region(pose.get_used_rect()),[182,208,224,196][j])
			if j == 2:
				frames[7] = face
			else:
				frames.append(face)
	var six := SIX.ROWS.has(key)
	if six:
		frames = SIX.build(key,frames,factor)
		factor = 1.0
		cw = SIX.SIZES[key].x
		ch = SIX.SIZES[key].y
		neutral_h = SIX.SIZES[key].z
	var atlas := Image.create(4*cw,ceili(frames.size()/4.0)*ch,false,Image.FORMAT_RGBA8)
	var slots := {}
	for i: int in frames.size():
		var sprite := frames[i]
		var dims := Vector2i(roundi(sprite.get_width()*factor),roundi(sprite.get_height()*factor))
		sprite.resize(dims.x,dims.y,Image.INTERPOLATE_LANCZOS)
		var lift := 0
		if key == "owl" and i<18:
			lift = SIX.TALONS[i]
		if key == "hare" and i in [18,20]:
			lift = 8
		var dx := 0
		if key=="boar" and i<6:
			dx = 126-dims.x/2
		if key=="owl" and i<6:
			dx = [-16,-12,-4,7,10,5][i]
		var at := Vector2i(cw*(i%4)+(cw-dims.x)/2+dx,ch*(i/4+1)-dims.y-8-lift)
		if at.x<cw*(i%4)+2 or at.x+dims.x>cw*(i%4+1)-2 or dims.y+lift+10>ch:
			printerr("overflow ",key," ",i," ",dims)
			return false
		if at.y<ch*(i/4)+3 or at.y+dims.y>ch*(i/4+1)-2:
			at.y = ch*(i/4+1)-dims.y-6
		atlas.blit_rect(sprite,Rect2i(Vector2i.ZERO,dims),at)
		slots[str(i)] = i
	atlas.fix_alpha_edges()
	if atlas.save_png(folder+"moves.png") != OK:
		return false
	var settings := ConfigFile.new()
	var import_path := folder+"moves.png.import"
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
	var anims := {"idle":{"frames":[1],"fps":8,"loop":true},"attack":{"frames":[3,2,1],"fps":9,"loop":false}}
	var directions := ["side","down","up"]
	for row: int in 3:
		var k := row*4
		var d: String = directions[row]
		anims["idle_"+d] = {"frames":[k+1],"fps":8,"loop":true}
		anims["walk_"+d] = {"frames":[k,k+1,k+2,k+1],"fps":10,"loop":true}
		anims["attack_"+d] = {"frames":[k+3,k+2,k+1],"fps":10,"durations":[1.32,0.78,0.90],"loop":false,"hit":0}
	if six:
		SIX.configure(anims,key)
	var data := {"name":key,"frame_w":cw,"frame_h":ch,"frame_count":frames.size(),"pivot":"bottom_center",
			"pad":[0,ch-roundi(neutral_h*factor)],"atlas":{"file":"moves.png","columns":4,"cell":[cw,ch],"cells":slots},"anims":anims}
	var file := FileAccess.open(folder+key+".json",FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data,"\t")+"\n")
	file.close()
	print(key," ",atlas.get_size()," body ",roundi(neutral_h*factor))
	return true
