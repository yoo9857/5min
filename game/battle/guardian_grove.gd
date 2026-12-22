## 수관 뒤, 원래 줄기, 앞가지와 밑동을 한 노드에 모은다. 좌표는 발밑을 기준으로 한 화면 평면의 월드 길이다.
extends RefCounted

const LEAVES := preload("res://game/battle/guardian_grove.gdshader")
const ATLAS := preload("res://game/battle/field_art.gd")
const PLANTS := [1, 2, 6, 7, 11]
const LEAF_BANK := [
	Rect2(513,564,180,126), Rect2(607,534,175,124), Rect2(736,509,168,114),
	Rect2(813,557,203,128), Rect2(532,576,138,111)
]
enum Card { CROWN, HERB, DAISY, FERN, CLOVER, CAP, SEED, TRAIL, BUD, SHIMMER }

var _mats: Array[ShaderMaterial] = []
var _st := SurfaceTool.new()
var _seed := 0
var _size := 1.0


## 가지마다 잎과 수액 방울을 달고 뿌리의 앞쪽 문양을 비워 둔다.
func plant(node: MeshInstance3D, layout: MapLayout, tex: Texture2D, size_factor := 1.0) -> void:
	_size = size_factor
	var mesh := ArrayMesh.new()
	var trunk := node.material_override
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, (node.mesh as QuadMesh).get_mesh_arrays())
	mesh.surface_set_material(0, trunk)
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_crown(3,-1.83,3.18,1.80,1.35,-0.23,.21,true)
	_crown(1,-1.11,3.81,2.03,1.31,-0.14,.48)
	_crown(2,0.10,4.03,2.12,1.42,.06,.76,true)
	_crown(3,1.58,3.31,1.91,1.47,.19,.32)
	_crown(0,2.02,2.86,1.54,1.17,.29,.17,true)
	_crown(4,-2.10,2.83,1.43,1.23,-.20,.27)
	_crown(1,-.50,4.28,1.48,1.00,-.09,.95)
	_crown(0,.90,3.93,1.42,1.13,.10,.62,true)
	_plant(Card.FERN,-2.04,.09,1.02,.81,-.15)
	_plant(Card.HERB,-2.38,.01,.58,.51,-.31)
	_plant(Card.CLOVER,-1.81,.17,.81,.68,-.23)
	_plant(Card.CLOVER,1.98,.15,.92,.85,.14)
	_plant(Card.FERN,2.23,.08,.93,.68,.31)
	_plant(Card.DAISY,2.42,.05,.53,.45,.18)
	_commit(mesh, layout, tex, Visuals.GROVE_BACK_PRIORITY)
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_crown(0,-1.91,3.04,1.53,1.11,-.18,.77)
	_crown(1,-.80,3.62,1.61,1.02,.06,.94,true)
	_crown(4,.48,3.84,1.26,.84,.18,.71)
	_crown(3,1.39,3.33,1.60,1.06,-.23,.43,true)
	_crown(2,2.08,2.81,1.28,1.03,.24,.21)
	for drop: Vector3 in [Vector3(-2.31,2.94,1.34), Vector3(-2.12,2.96,.85), Vector3(-1.40,3.22,.61),
			Vector3(-1.94,2.7,1.55),Vector3(.95,3.11,.66), Vector3(2.08,2.81,1.37), Vector3(2.34,2.77,.80)]:
		var length := drop.z
		_card(Card.TRAIL,Vector2(drop.x,drop.y-length*.5),Vector2(.24,length),Rect2(),0.0,.64)
		_card(Card.SEED,Vector2(drop.x,drop.y-length),Vector2(.34,.48),Rect2(),0.0,.85)
	_plant(Card.FERN,-1.61,-.29,.89,.69,-.17)
	_plant(Card.DAISY,-1.95,-.33,.52,.55,.12)
	_plant(Card.CLOVER,-.85,-.48,.63,.57,-.17)
	_plant(Card.HERB,-.39,-.48,.43,.38,-.12)
	_plant(Card.CLOVER,.59,-.47,.47,.36,.08)
	_plant(Card.FERN,1.34,-.42,.71,.67,.13)
	_plant(Card.CAP,1.80,-.37,.47,.48,.17)
	_plant(Card.HERB,2.10,-.21,.54,.59,.19)
	_plant(Card.DAISY,.92,-.42,.43,.46,.12)
	for bud: Vector3 in [Vector3(-1.91,2.83,.93),Vector3(-1.82,2.89,.48),Vector3(-1.26,3.25,.64),
			Vector3(-.98,3.37,.97),Vector3(-.32,4.21,.75),Vector3(.55,3.73,.67),Vector3(1.19,3.37,.91),
			Vector3(1.31,3.34,.51),Vector3(1.69,2.70,.78),Vector3(1.78,2.59,.46),Vector3(2.19,2.95,.64)]:
		_card(Card.BUD,Vector2(bud.x,bud.y),Vector2(.18,.20)*bud.z,Rect2(),bud.x*2.0,.55)
	for i: int in 11:
		_card(Card.SHIMMER,Vector2(0,2.60),Vector2(.23,.28),Rect2(),0.,float(i)/11.)
	_commit(mesh, layout, tex, -4)
	node.material_override = null
	node.mesh = mesh


func _commit(mesh: ArrayMesh, layout: MapLayout, tex: Texture2D, priority: int) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = LEAVES
	mat.render_priority = priority
	mat.set_shader_parameter("grove",tex)
	for i: int in PLANTS.size():
		mat.set_shader_parameter("sprig_%d" % i,ATLAS.texture("res://art/sprites/props_detail/frame_%02d.png" % PLANTS[i]))
	mat.set_shader_parameter("sun",layout.tone("sun",Color.WHITE))
	mat.set_shader_parameter("shade",layout.tone("shade",Color("98b3cb")))
	mat.set_shader_parameter("power",float(layout.lighting.get("power",1.0)))
	mat.set_shader_parameter("winter",layout.snowbound())
	_mats.append(mat)
	_st.set_material(mat)
	_st.commit(mesh)
	_st.clear()


func _crown(frame: int, x: float, y: float, w: float, h: float, a: float, gold: float, flip := false) -> void:
	_card(Card.CROWN,Vector2(x,y),Vector2(w,h),LEAF_BANK[frame],a,gold,flip)


func _plant(kind: int, x: float, feet: float, w: float, h: float, angle: float) -> void:
	_card(kind,Vector2(x,feet+.45*h),Vector2(w,h),Rect2(),angle,.45,x>0.0)


func _card(kind: int, at: Vector2, size: Vector2, region: Rect2, angle: float, warm: float, flip := false) -> void:
	_seed += 1
	var info := Color(float(kind)/16.,warm,fposmod(float(_seed)*.618034,1.0),1.0)
	for uv: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		var p := (at + ((uv-Vector2(.5,.5))*size*Vector2(1,-1)).rotated(-angle)) * _size
		_st.set_color(info)
		_st.set_uv(uv)
		var source := Vector2(1.0-uv.x if flip else uv.x,uv.y)
		_st.set_uv2(region.position + source * region.size if kind == Card.CROWN else source)
		_st.add_vertex(Vector3(p.x,p.y,0))


func update(health: float, charge: float, impact: float) -> void:
	for mat: ShaderMaterial in _mats:
		mat.set_shader_parameter("life",Vector3(health,charge,impact))
