## 원화 알파 안의 붓결은 남기고 기존 숲 몬스터와 같은 윤곽 두께·명암 대역으로 축소한다.
extends RefCounted

## 명암 기울기, 중간톤 위치, 채도, 안쪽 외곽선 두께, 안료 보정
const INK := {
	"slime":[0.92,97.,1.,0,Color(0.92,1.,1.02)],
	"goblin":[0.91,100.,1.05,0,Color(0.99,1.055,1.)],
	"bat":[1.,94.,1.,0,Color(0.98,1.,1.)],
	"orc_elite":[0.92,105.,1.,0,Color(1.04,1.065,1.02)],
	"golem_boss":[0.91,105.,1.04,0,Color(0.97,1.07,1.09)],
	"thorn_snail":[1.16,81.,1.11,3,Color(0.98,1.02,1.03)],
	"axe_mantis":[1.12,96.,1.2,2,Color(0.95,1.09,1.09)],
	"iron_pangolin":[1.14,95.,1.2,3,Color(1.01,1.03,1.10)],
	"lantern_jelly":[1.28,79.,1.29,3,Color(0.95,1.,1.07)],
	"rose_hydra":[1.13,103.,1.17,3,Color(1.04,1.12,1.08)]
}


static func finish(key: String,pic: Image) -> void:
	var ink: Array = INK[key]
	var width: int = ink[3]
	var scale: Color = ink[4]
	var rim := Color("361f16") if key!="lantern_jelly" else Color("28203d")
	var rect := pic.get_used_rect()
	var clean := pic.duplicate() as Image
	for y: int in range(rect.position.y,rect.end.y):
		for x: int in range(rect.position.x,rect.end.x):
			var c := clean.get_pixel(x,y)
			if c.a<0.01:
				continue
			var rgb := Vector3(c.r,c.g,c.b)
			var lum := rgb.dot(Vector3(0.299,0.587,0.114))
			var value: float = (lum-0.376)*ink[0]+float(ink[1])/255.
			var dye: Vector3 = (rgb-Vector3.ONE*lum)*ink[2]+Vector3.ONE*maxf(0.08,value)
			var toned := Color(dye.x,dye.y,dye.z,c.a)*scale
			if key=="axe_mantis" and c.g>c.b and c.r<1.23*c.g:
				var leaf := smoothstep(-0.21,0.06,c.g-c.r)
				toned = toned.lerp(Color(toned.r*0.79,toned.g*1.08,toned.b*1.35,c.a),leaf)
			if key=="iron_pangolin":
				var iron := smoothstep(-0.09,0.04,c.b-c.r)
				toned = toned.lerp(Color(toned.r*0.72,toned.g*1.02,toned.b*1.24,c.a),iron)
			if key=="rose_hydra" and c.g>c.b:
				var moss := smoothstep(-0.05,0.06,c.g-c.r)
				toned = toned.lerp(Color(toned.r*0.74,toned.g*1.09,toned.b*1.30,c.a),moss)
			if width>0:
				var alpha := 1.
				for v: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
					var p := Vector2i(x,y)+v*width
					if not rect.has_point(p):
						alpha = 0.
						break
					alpha = minf(alpha,clean.get_pixelv(p).a)
				toned = toned.lerp(Color(rim,c.a),0.87*(1.-alpha))
			pic.set_pixel(x,y,toned)
