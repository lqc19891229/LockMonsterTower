extends Control
## 原创卡通占位场景：动态小妖与工作地点、塔楼封印殿。
const Catalog=preload("res://scripts/catalog.gd")
var state
var mode:="village"
var clock:=0.0
var font: Font
const INK=Color("554b3a")

func _ready() -> void:
	font=get_theme_default_font()
	mouse_filter=Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	if is_visible_in_tree():
		clock+=delta
		queue_redraw()

func _label(p: Vector2,value: String,px: int=16,color: Color=INK) -> void:
	if font!=null:
		draw_string(font,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _draw() -> void:
	if state==null or size.x<=0 or size.y<=0:
		return
	if mode=="village":
		draw_set_transform(Vector2.ZERO,0,Vector2(size.x/700.0,size.y/320.0))
		_village()
	else:
		draw_set_transform(Vector2.ZERO,0,Vector2(size.x/400.0,size.y/260.0))
		_tower()
	draw_set_transform(Vector2.ZERO)

func _poly(points: Array, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points),color)

func _village() -> void:
	draw_rect(Rect2(0,0,700,320),Color("e9e5cb"))
	draw_circle(Vector2(617,48),28,Color("efd69c"))
	for i in range(4):
		var x:=60.0+float(i)*184
		_poly([Vector2(x-155,120),Vector2(x,22+float(i%2)*30),Vector2(x+160,120)],Color("a9b99b").darkened(i*0.035))
		_poly([Vector2(x-137,126),Vector2(x+15,52+float(i%2)*19),Vector2(x+157,126)],Color("bcc9a9"))
	draw_rect(Rect2(0,111,700,209),Color("b7c99d"))
	# winding trail, riverbank and small plants
	draw_polyline(PackedVector2Array([Vector2(325,320),Vector2(325,257),Vector2(200,207),Vector2(350,174),Vector2(503,206),Vector2(590,160)]),Color("d8c39a"),40,true)
	draw_polyline(PackedVector2Array([Vector2(0,225),Vector2(86,239),Vector2(116,281),Vector2(175,320)]),Color("9abeb7"),30,true)
	for i in range(24):
		var p:=Vector2(18+(i*97)%664,122+(i*29)%174)
		draw_line(p,p+Vector2(-5,-9),Color("819968"),2,true)
		draw_line(p,p+Vector2(6,-7),Color("819968"),2,true)
	for p in [Vector2(43,155),Vector2(102,129),Vector2(646,129),Vector2(660,246),Vector2(250,120),Vector2(435,125)]:
		_tree(p)
	var loc={"spirit":Vector2(155,172),"crystal":Vector2(350,121),"food":Vector2(550,177),"rest":Vector2(350,270)}
	_spirit(loc.spirit,state.buildings.spirit)
	_mine(loc.crystal,state.buildings.crystal)
	_field(loc.food,state.buildings.food)
	_house(Vector2(340,253),Color("b47f60"),float(state.buildings.housing),1.0)
	_house(Vector2(443,265),Color("8b9071"),float(state.buildings.storage),0.75)
	_label(Vector2(97,222),"聚灵阵 Lv.%d" % state.buildings.spirit,15)
	_label(Vector2(305,164),"灵石矿 Lv.%d" % state.buildings.crystal,15)
	_label(Vector2(500,223),"百草田 Lv.%d" % state.buildings.food,15)
	_label(Vector2(297,307),"小妖居 Lv.%d" % state.buildings.housing,14)
	_label(Vector2(412,307),"山货仓",14)
	var n:=0
	for worker in state.workers:
		var species: Dictionary=Catalog.species(worker.kind)
		var job: String=worker.job
		var home:=Vector2(344,263)
		var goal: Vector2=loc.get(job,home)
		var phase:=fposmod(clock*0.12+float(worker.id)*0.157,1.0)
		var route:=1.0-absf(phase*2.0-1.0)
		var p:=home.lerp(goal,route)
		p+=Vector2((float(worker.id%5)-2.0)*13.0, (float(worker.id%3)-1.0)*10.0+sin(clock*6.0+n)*2.0)
		if job=="rest":
			p=home+Vector2(cos(clock*0.65+n)*37,sin(clock*0.65+n)*16)
		_face(p,worker.kind,Color(species.color),9.0)
		if job!="rest" and route>0.72:
			draw_rect(Rect2(p+Vector2(7,-2),Vector2(9,8)),Color(Catalog.building(job).color))
		n+=1

func _tree(p: Vector2) -> void:
	draw_rect(Rect2(p+Vector2(-3,-5),Vector2(6,24)),Color("8b7355"))
	draw_circle(p+Vector2(-10,-14),15,Color("7e9f78"))
	draw_circle(p+Vector2(6,-16),18,Color("92ad80"))
	draw_circle(p+Vector2(0,-29),15,Color("a1b88b"))

func _house(p: Vector2,color: Color,level: float,scale_v: float) -> void:
	var w:=58.0*scale_v
	var h:=(34.0+level*2.0)*scale_v
	draw_rect(Rect2(p+Vector2(-w/2,-h),Vector2(w,h)),Color("e4c69d"))
	_poly([p+Vector2(-w/2-9,-h+4),p+Vector2(0,-h-26*scale_v),p+Vector2(w/2+9,-h+4)],color)
	draw_rect(Rect2(p+Vector2(-7,-19*scale_v),Vector2(14,19*scale_v)),Color("765c48"))
	draw_rect(Rect2(p+Vector2(-22*scale_v,-27*scale_v),Vector2(10,9)*scale_v),Color("f5dd9f"))

func _spirit(p: Vector2,level: int) -> void:
	draw_circle(p,35,Color("d9d9b8"))
	draw_arc(p,28,0,TAU,40,Color("829f8f"),2,true)
	for i in range(4):
		var a:=float(i)*PI/2.0
		var pos:=p+Vector2(cos(a),sin(a))*28.0
		draw_circle(pos,7,Color("8cafa3"))
	_poly([p+Vector2(0,-27.0-level*2.0),p+Vector2(13,-7),p+Vector2(0,19),p+Vector2(-13,-7)],Color("82b6a6"))
	_poly([p+Vector2(0,-27.0-level*2.0),p+Vector2(0,19),p+Vector2(-13,-7)],Color("d1e0bb"))
	draw_arc(p,36,clock*0.6,clock*0.6+PI,28,Color("f6f0ba"),2,true)

func _mine(p: Vector2,level: int) -> void:
	_poly([p+Vector2(-55,17),p+Vector2(-33,-32),p+Vector2(6,-49-level*3),p+Vector2(50,-23),p+Vector2(59,17)],Color("a89c88"))
	_poly([p+Vector2(-34,-28),p+Vector2(6,-49-level*3),p+Vector2(4,17),p+Vector2(-55,17)],Color("c0b1a0"))
	draw_circle(p+Vector2(7,1),22,Color("665b50"))
	draw_rect(Rect2(p+Vector2(-15,1),Vector2(44,16)),Color("665b50"))
	draw_line(p+Vector2(-17,-16),p+Vector2(-17,17),Color("805e44"),5)
	draw_line(p+Vector2(31,-16),p+Vector2(31,17),Color("805e44"),5)
	draw_line(p+Vector2(-18,-16),p+Vector2(32,-16),Color("805e44"),5)
	for i in range(3):
		var q:=p+Vector2(-48+i*12,19)
		_poly([q+Vector2(-5,2),q+Vector2(1,-10),q+Vector2(8,2),q+Vector2(2,9)],Color("c3a4d0"))

func _field(p: Vector2,level: int) -> void:
	draw_rect(Rect2(p+Vector2(-50,-29),Vector2(100,58)),Color("9d825e"))
	for i in range(3):
		draw_line(p+Vector2(-42,-19+i*19),p+Vector2(42,-19+i*19),Color("bca475"),6,true)
		for j in range(4+mini(level-1,2)):
			var q:=p+Vector2(-38+j*18,-19+i*19)
			draw_circle(q+Vector2(-3,0),5,Color("8fa769"))
			draw_circle(q+Vector2(4,-3),5,Color("bbca80"))

func _tower() -> void:
	draw_rect(Rect2(0,0,400,260),Color("e7e0c8"))
	draw_circle(Vector2(200,121),105,Color("e3d5b8"))
	for i in range(5):
		var y:=30.0+float(i)*36
		var w:=78.0+float(i)*25
		draw_rect(Rect2(200-w/2,y+16,w,28),Color("cfb185"))
		_poly([Vector2(200-w/2-15,y+16),Vector2(200,y-10),Vector2(200+w/2+15,y+16)],Color("899d86") if i%2==0 else Color("a67c60"))
		draw_rect(Rect2(195,y+22,10,18),Color("795f4b"))
		for sign_v in [-1,1]:
			draw_rect(Rect2(200+sign_v*w*0.28-5,y+23,10,8),Color("f3d69a"))
	_face(Vector2(200,202),"king",Color("a39bb3"),24.0)
	for i in range(3-state.stage):
		var y:=188.0+float(i)*13
		draw_line(Vector2(163,y),Vector2(237,y+15),Color("c99851"),5,true)
		draw_circle(Vector2(199,y+7),4,Color("f5d997"))
	draw_arc(Vector2(200,202),38,0,TAU,40,Color("c6aa70"),2,true)

func _face(p: Vector2,kind: String,color: Color,r: float) -> void:
	var edge:=color.darkened(0.2)
	draw_circle(p+Vector2(0,r*0.8),r*0.8,Color("74654d",0.35))
	draw_circle(p+Vector2(0,r*0.3),r*0.75,edge)
	if kind in ["bear","boar"]:
		for sign_v in [-1,1]:
			draw_circle(p+Vector2(sign_v*r*0.68,-r*0.68),r*0.35,edge)
			draw_circle(p+Vector2(sign_v*r*0.68,-r*0.68),r*0.22,color.lightened(0.3))
	elif kind=="king":
		for sign_v in [-1,1]:
			_poly([p+Vector2(sign_v*r*0.42,-r*0.6),p+Vector2(sign_v*r*1.03,-r*1.2),p+Vector2(sign_v*r*0.89,-r*0.2)],Color("e7cd91"))
	elif kind=="carp":
		_poly([p+Vector2(-r*0.4,-r*0.55),p+Vector2(0,-r*1.25),p+Vector2(r*0.4,-r*0.55)],Color("c18060"))
	elif kind=="spider":
		for sign_v in [-1,1]:
			for i in range(3):
				draw_line(p+Vector2(sign_v*r*0.5,float(i)*3-r*0.3),p+Vector2(sign_v*r*1.1,float(i)*4-r*0.5),edge,1.8,true)
	draw_circle(p,r*0.9,edge)
	draw_circle(p,r*0.82,color.lightened(0.26))
	for sign_v in [-1,1]:
		draw_circle(p+Vector2(sign_v*r*0.31,-r*0.14),maxf(1,r*0.09),INK)
		draw_circle(p+Vector2(sign_v*r*0.42,r*0.25),r*0.12,Color("d08e7b"))
	if kind=="boar":
		draw_circle(p+Vector2(0,r*0.24),r*0.27,Color("d19b86"))
		draw_circle(p+Vector2(-r*0.11,r*0.22),maxf(1,r*0.05),INK)
		draw_circle(p+Vector2(r*0.11,r*0.22),maxf(1,r*0.05),INK)
	else:
		draw_arc(p+Vector2(0,r*0.18),r*0.23,0,PI,10,INK,1.3,true)
