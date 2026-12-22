extends RefCounted

const RAW := "res://art/sprites/raw/frost/"
const RIG := preload("res://tools/art/belfry_stride.gd")
const ROWS := {
	"hare":["steps",0,"vertical",0,"vertical",1],
	"boar":["stride",0,"vertical",2,"vertical",3],
	"owl":["steps",2,"flight",2,"flight",3],
	"kobold":["flight",0,"flight",1,"steps",1],
	"belfry":["march",0,"march",1,"march",2]
}
# 가로, 세로, 기준 키. 날개 끝이 내려와도 발톱과 눈의 위치를 유지한다.
const SIZES := {"hare":Vector3i(212,192,158),"owl":Vector3i(208,204,102),
	"kobold":Vector3i(196,200,174),"boar":Vector3i(268,236,196),"belfry":Vector3i(336,324,276)}
const TALONS := [27,27,27,27,3,27,32,32,32,32,4,29,16,16,16,16,8,16]


static func cut(page: Image,rect: Rect2i,low := 76,high := 192) -> Image:
	var img := page.get_region(rect)
	var bytes := img.get_data()
	for p: int in range(3,bytes.size(),4):
		bytes[p] = roundi(255.0*smoothstep(low,high,bytes[p]))
	img = Image.create_from_data(rect.size.x,rect.size.y,false,Image.FORMAT_RGBA8,bytes)
	var bounds := img.get_used_rect()
	assert(bounds.size.x>80 and bounds.size.y>80)
	img = img.get_region(bounds)
	img.fix_alpha_edges()
	return img


static func boss(row: int, col := 1) -> Image:
	var sheet := Image.load_from_file(RAW+"warden.png")
	return cut(sheet,Rect2i(col*362,row*362,362,362),208,238)


static func sized(img: Image,scale: float) -> Image:
	img.resize(roundi(scale*img.get_width()),roundi(scale*img.get_height()),Image.INTERPOLATE_LANCZOS)
	return img


static func build(key: String,old: Array[Image],factor: float) -> Array[Image]:
	var result: Array[Image] = []
	var pages := {}
	for row: int in 3:
		var source: String = ROWS[key][2*row]
		if not pages.has(source):
			pages[source] = Image.load_from_file(RAW+source+".png")
		var sheet: Image = pages[source]
		var columns := 3 if source=="stride" else 6
		var w := sheet.get_width()/columns
		for i: int in 6:
			var j := i
			if key=="boar" and row>0:
				j = [0,1,4,3,2,5][i]
			var y: int = ROWS[key][2*row+1]+j/columns
			var area := Rect2i((j%columns)*w,y*w,w,w)
			if source=="steps" and y==0 and j in [2,3]:
				area.position.x += 20 if j==3 else 0
				area.size.x += 20 if j==2 else -20
			var img := cut(sheet,area)
			if key=="kobold" and row==2 and i>=3:
				# 반대 보폭의 부츠만 바꾸고 후드와 허리띠 방향은 고정한다.
				var boot := Rect2i(0,roundi(img.get_height()*0.665),img.get_width(),0)
				boot.size.y = img.get_height()-boot.position.y
				var legs := img.get_region(boot)
				legs.flip_x()
				img.blit_rect(legs,Rect2i(Vector2i.ZERO,boot.size),boot.position)
			var scale: float = {"hare":0.78,"kobold":0.79,"owl":0.75,"boar":0.94,"belfry":1.05}[key]
			if source=="stride":
				scale = 0.59
			if key=="kobold" and row==2:
				scale = 0.83
			result.append(sized(img,scale))
	for row: int in 3:
		result.append(sized(boss(row,3),0.90) if key=="belfry" else sized(old[4*row+3],factor))
	if key=="hare":
		for k: int in [12,13,14]:
			result.append(sized(old[k],factor))
	if key=="belfry":
		RIG.new().bake(result)
	return result


static func configure(anims: Dictionary,key: String) -> void:
	for row: int in 3:
		var suffix: String = ["side","down","up"][row]
		var first := 6*row
		var rest := first+(0 if key=="hare" else 1)
		anims["idle_"+suffix].frames = [rest]
		anims["walk_"+suffix].frames = range(first,first+6)
		anims["attack_"+suffix].frames = [18+row,first+2,rest]
	if key=="belfry":
		anims.idle_side.frames = [39]
		anims["stride_side"] = {"frames":RIG.CYCLE,"fps":20,"loop":true}
		anims["load_side"] = {"frames":[40,41,42],"fps":12,"loop":false}
		anims.attack_side.frames = [18,43,44,45,46,39]
		anims.attack_side.erase("durations")
	anims.idle.frames = anims.idle_side.frames
	anims.attack.frames = anims.attack_side.frames
	if key=="hare":
		anims["load_down"] = {"frames":[21,22],"fps":14,"loop":false}
		anims.attack_down.frames = [19,23,6]
