## 도감 능력치 아이콘. 13칸의 픽셀을 정수 배율로 그려 26px에서도 테두리를 선명하게 유지한다.
extends Control

const Album := preload("res://game/app/pages/collection_album.gd")
const PALETTE := {
	"X": Color("302137"), "w": Color("fffbeb"),
	"R": Color("ff4657"), "r": Color("ce183f"), "u": Color("8a1246"),
	"G": Color("ffdc57"), "g": Color("bd6320"),
	"B": Color("7ddfff"), "b": Color("3165ad"),
	"E": Color("19c893"), "e": Color("076058"),
	"V": Color("e89bff"), "v": Color("9d46ec"), "P": Color("572397"),
}
## 책 위에서는 같은 붓으로 칠한 채색 그림 (책의 능력치는 색보다 숫자가 먼저 보여야 한다)
var inked := false:
	set(value):
		inked = value
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if value else CanvasItem.TEXTURE_FILTER_PARENT_NODE
		queue_redraw()

const GLYPHS := {
	"projectile_speed": [
		".............",
		"......XX.....",
		"......XBX....",
		"...XXXXwBX...",
		"..XBBwwwBbX..",
		"....XXBwBBbX.",
		"XXXXXwwwwBBbX",
		"XBBBBwwwBBbX.",
		".XXXXXBwBbX..",
		"...XXXBBbX...",
		".....XBbX....",
		".....XXX.....",
		".............",
	],
	"pierce": [
		"......XXX....",
		"......XRX....",
		"......XrX.XX.",
		"......XrXXGX.",
		".XXXXXXRXGwGX",
		"XGGwwwwwGGXGX",
		"XwwwwwwwwGGGX",
		"XggGGGGGGGXGX",
		".XXXXXXrXggGX",
		"......XuXXgX.",
		"......XuX.XX.",
		"......XXX....",
		".............",
	],
	"copies": [
		"..XXXXXXX....",
		".XGGGGGGGX...",
		".XGwXXXXXXX..",
		".XGXBwwwwwBX.",
		".XGXwbbbbbwX.",
		".XGXwbwwwbwX.",
		".XGXwbwwwbwX.",
		".XGXwbbbbbwX.",
		".XGXbbwwwbbX.",
		".XXXbwwwwwbX.",
		"...XwwwwwwwX.",
		"...XBBBBBBBX.",
		"....XXXXXXX..",
	],
	"max_hp": [
		".............",
		"..XXX...XXX..",
		".XRRRX.XRRRX.",
		"XRwwRRXRRRRrX",
		"XRwRRRRRRRrrX",
		"XRRRRRRRRrrrX",
		"XrRRRRRRrrruX",
		".XrRRRRrrruX.",
		"..XrRRrrruX..",
		"...XrrrruX...",
		"....XrruX....",
		".....XuX.....",
		"......X......",
	],
	"damage": [
		".........XXXX",
		"........XwwBX",
		".......XwwBbX",
		"......XwwBbX.",
		".....XwwBbX..",
		"..XX.XwBbX...",
		".XGGXwBbX....",
		"..XGGBbX.....",
		"..XrXGGXX....",
		".XrX.XGgX....",
		"XGX...XX.....",
		"XgX..........",
		".X...........",
	],
	"move_speed": [
		"XX...........",
		"XwXX.XXXXX...",
		"XwwwXGGGGgX..",
		".XBwwXggggX..",
		".XXBBXEEEeX..",
		".XwwBXEeeX...",
		"..XBBXEGeX...",
		"...XXEeeEXXX.",
		"....XEEEEEeeX",
		"....XEEEeeeeX",
		"....XgggggggX",
		"....XXX.XXXX.",
		".............",
	],
	"attack_range": [
		"......X......",
		"....XXXXX....",
		"..XXwwXwwXX..",
		"..XwRRRRRwX..",
		".XwRRwwwRRwX.",
		".XwRwwRwwRwX.",
		"XXXRwRRRwRXXX",
		".XwRwwRwwRwX.",
		".XwRRwwwrrwX.",
		"..XwrrrrrwX..",
		"..XXwwXwwXX..",
		"....XXXXX....",
		"......X......",
	],
	"attack_interval": [
		".XXXXXXXXXXX.",
		".XGGGGGGGggX.",
		"..XgggggggX..",
		"..XwBBBBBbX..",
		"...XwGGGbX...",
		"....XwgbX....",
		".....XgX.....",
		"....XwgBX....",
		"...XwBgBBX...",
		"..XwBGGGgbX..",
		"..XGGGGgggX..",
		".XGGGGGGgggX.",
		".XXXXXXXXXXX.",
	],
	"projectile_count": [
		".....XXX.....",
		"....XVwVX....",
		"....XVvPX....",
		".....XvX.....",
		".XX..XvX..XX.",
		"XwVX.XPX.XVwX",
		"XVvPX.X.XPvVX",
		".XvvX.X.XvvX.",
		"..XPX...XPX..",
		"...XX.X.XX...",
		"....X...X....",
		"......X......",
		".............",
	],
}

var key := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if inked and Album.EMBLEMS.has(key):
		var side := minf(size.x, size.y) + 5.0
		Album.emblem(self, key, Rect2((size - Vector2.ONE * side) * 0.5, Vector2.ONE * side))
		return
	if not GLYPHS.has(key):
		return
	var rows: Array = GLYPHS[key]
	var unit := floorf(minf(size.x, size.y) / rows.size())
	if unit < 1.0:
		return
	var offset := ((size - Vector2.ONE * unit * rows.size()) * 0.5).round()
	for y: int in rows.size():
		var row: String = rows[y]
		var x := 0
		while x < row.length():
			var ink := row[x]
			var start := x
			x += 1
			while x < row.length() and row[x] == ink:
				x += 1
			if ink != ".":
				draw_rect(Rect2(offset + Vector2(start, y) * unit, Vector2(x - start, 1) * unit), PALETTE[ink])
