## 게임에 넣은 아틀라스와 보행 순서를 그대로 펼쳐 발과 날개의 대칭을 비교한다.
extends SceneTree

const CELLS := preload("res://tools/art/sheet_cells.gd")
const ART := "res://art/sprites/frost/"
const OUT := "res://evidence/chapter2/foes/"


func _initialize() -> void:
	for direction: String in ["focus","up","side","down"]:
		var board := Image.create(1440,1050,false,Image.FORMAT_RGBA8)
		board.fill(Color("091728"))
		var row := 0
		for key: String in ["hare","kobold","owl","boar","belfry"]:
			var folder := ART+key+"/"
			var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder+key+".json"))
			var page := Image.load_from_file(folder+"moves.png")
			var size := Vector2i(data.frame_w,data.frame_h)
			var view: String = ["side","up","side","side","down"][row] if direction=="focus" else direction
			var frames: Array = data.anims["walk_"+view].frames
			for i: int in 6:
				var id := int(frames[i])
				var frame := CELLS.cell(page,data.atlas,id)
				var scale := minf(223.0/size.x,198.0/size.y)
				frame.resize(roundi(size.x*scale),roundi(size.y*scale),Image.INTERPOLATE_LANCZOS)
				var cell := Vector2i(i*240,row*210)
				board.fill_rect(Rect2i(cell+Vector2i(2,2),Vector2i(236,206)),Color("203950") if i<3 else Color("23344c"))
				board.fill_rect(Rect2i(cell+Vector2i(18,198),Vector2i(204,2)),Color("64dfce") if i==0 or i==3 else Color("49627b"))
				board.blend_rect(frame,Rect2i(Vector2i.ZERO,frame.get_size()),cell+Vector2i(120-frame.get_width()/2,204-frame.get_height()))
			row += 1
		if board.save_png(OUT+"stride_"+direction+".png")!=OK:
			quit(1)
			return
	quit(0)
