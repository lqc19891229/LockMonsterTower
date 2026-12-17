extends Control
## 村落、塔与寻灵小径共享一幅山景。动画只读取状态，不参与资源结算。
const C = preload("res://scripts/catalog.gd")
const INK = Color("443531")
var state
var portrait := -1
var clock := 0.0
var last_frame := 0.0
var running := true

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true

func _process(delta: float) -> void:
	if running and portrait<0:
		clock += delta
		if clock-last_frame >= 1.0/30.0:
			last_frame = clock
			queue_redraw()

func _poly(points: Array, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points),color)

func _path(points: Array, color: Color, width: float) -> void:
	draw_polyline(PackedVector2Array(points), color, width, true)

func _oval(p: Vector2, rx: float, ry: float, color: Color) -> void:
	var points := []
	for i in 28:
		points.append(p+Vector2(rx*cos(TAU*i/28),ry*sin(TAU*i/28)))
	_poly(points,color)

func _draw() -> void:
	if portrait>=0:
		var info: Array = C.WORKERS[portrait]
		_face(Vector2(34,34),info[1],Color(info[3]),27)
		return
	if state==null:
		return
	_land()
	for i in 27:
		_pine(Vector2(i*38,199+sin(i*0.81)*18),0.55+0.24*cos(2.0*i))
	_tower(Vector2(660,248))
	_peach(Vector2(252,234),0.79)
	_peach(Vector2(459,221),0.88)
	_house(Vector2(338,233),0.96,Color("9b513e"))
	_house(Vector2(423,271),1.12,Color("496965"))
	if state.buildings[2]>0:
		_house(Vector2(247,275),0.86,Color("a5533d"))
	if state.buildings[2]>1:
		_house(Vector2(535,244),0.86,Color("466765"))
	_peach(Vector2(65,312),1.23)
	_peach(Vector2(188,278),0.86)
	for i in 3:
		_pine(Vector2(103+i*32,243+(i%2)*21),0.85)
	if state.buildings[0]>0:
		_house(Vector2(130,315),0.60+state.buildings[0]*0.09,Color("ae6947"))
	for i in 5:
		var p := Vector2(352+i*34,350-18*(i%2))
		_poly([p+Vector2(-31,8),p+Vector2(-12,-24),p+Vector2(9,-29),p+Vector2(26,9)],Color("899891"))
		_poly([p+Vector2(-31,8),p+Vector2(-12,-24),p+Vector2(9,-29),p+Vector2(-6,8)],Color("c0c6b1"))
	if state.buildings[1]>0:
		_house(Vector2(475,352),0.55+state.buildings[1]*0.09,Color("526960"))
	_peach(Vector2(931,266),1.3)
	_spring(Vector2(812,290))
	for i in state.jobs.size():
		var j: int = state.jobs[i]
		var home := Vector2(355+i*9,277)
		var target: Vector2 = [Vector2(160,324),Vector2(408,362),Vector2(809,310),Vector2(283,276)][j]
		var t := 0.5-0.5*cos(clock*0.63+i*1.34)
		if j==3:
			t = 0.9
		var point := home.lerp(target,t)+Vector2(i*5,sin(clock*6+i)*2+i*4)
		if j==2:
			point.y += 29*sin(t*PI)
		_face(point,C.WORKERS[i][1],Color(C.WORKERS[i][3]),16.0)
	if state.stage == C.SEALS.size():
		var king := Vector2(563+sin(clock*0.6)*48,277+sin(clock*3.4)*3)
		_oval(king+Vector2(0,18),28,8,Color("60745360"))
		_face(king,"king",Color("9974aa"),26)
	_peach(Vector2(5,399),1.20)
	_peach(Vector2(903,409),1.02)
	for i in 24:
		var p := Vector2(fposmod(clock*16+i*193,965),fposmod(clock*22+i*73,348)+38)
		_oval(p+Vector2(sin(i+clock)*11,0),3.6,1.7,Color("ffd0bb"))

func _land() -> void:
	draw_rect(Rect2(0,0,948,400),Color("eedfb7"))
	draw_circle(Vector2(784,75),46,Color("efaa70"))
	draw_circle(Vector2(784,75),39,Color("f8be79"))
	for k in 3:
		var pts := [Vector2(-5,251)]
		for x in range(-5,965,6):
			var h := 107+37*k+cos(x*0.019+k*5.0)*32+sin(x*0.045+k)*9+sin(x*0.007)*23
			pts.append(Vector2(x,h))
		pts.append(Vector2(966,251))
		_poly(pts,[Color("c3c9ab"),Color("91ada0"),Color("648f83")][k])
	for i in 9:
		var p := Vector2(fposmod(i*243-clock*2.2,1130)-90,64+i*13)
		_oval(p,85,6,Color("fff2cf90"))
		_oval(p+Vector2(17,-5),30,10,Color("fff2cf86"))
	for i in 4:
		var p := Vector2(514+i*23,58+sin(i*1.26)*12)
		_path([p+Vector2(-6,-4),p,p+Vector2(7,-4)],Color("506658"),2)
	draw_rect(Rect2(0,192,948,215),Color("a6bf85"))
	_oval(Vector2(404,340),480,136,Color("bdd18c"))
	_oval(Vector2(625,365),312,95,Color("afc681"))
	for i in 100:
		var p := Vector2((i*179)%949,222+((i*53)%165))
		_path([p+Vector2(-3,-4),p,p+Vector2(3,-5)],Color("779b64"),1.5)
		if i%4==0:
			draw_circle(p,2,Color("fff3c6"))
	var stream := [Vector2(954,203),Vector2(879,228),Vector2(865,279),Vector2(788,332),Vector2(642,360),Vector2(580,416)]
	_path(stream,Color("eee2af"),46)
	_path(stream,Color("6dadad"),38)
	_path(stream,Color("8bcac0"),30)
	for i in 9:
		draw_line(Vector2(678+i*6,329-i),Vector2(686+i*6,377-i),Color("995d3e"),7)
		draw_line(Vector2(678+i*6,329-i),Vector2(686+i*6,377-i),Color("d79653"),4)
	for road in [[Vector2(123,309),Vector2(324,284),Vector2(514,295),Vector2(658,248)],
		[Vector2(318,282),Vector2(351,316),Vector2(372,390)],
		[Vector2(513,295),Vector2(609,320),Vector2(716,302),Vector2(827,269)]]:
		_path(road,Color("dbc185"),22)
		_path(road,Color("efd4a0"),14)

func _pine(p: Vector2, s: float) -> void:
	draw_line(p,p-Vector2(0,33*s),Color("534b35"),5*s)
	for i in 3:
		var q := p-Vector2(0,(10+14*i)*s)
		var w := (23-4*i)*s
		_poly([q+Vector2(-w,0),q+Vector2(0,-32*s),q+Vector2(w,0)],Color("326353").lightened(0.08*i))

func _peach(p: Vector2, s: float) -> void:
	_oval(p,40*s,9*s,Color("55764170"))
	_path([p,p+Vector2(-4,-34)*s,p+Vector2(15,-58)*s],Color("80563a"),9*s)
	draw_line(p-Vector2(2,26)*s,p-Vector2(25,45)*s,Color("80563a"),6*s)
	for i in 8:
		var q := p+Vector2(cos(i*2.4)*30,-57+sin(i*2.4)*17)*s
		draw_circle(q,24*s,Color("c96560"))
		draw_circle(q-Vector2(0,5)*s,22*s,Color("ed9181"))
		draw_circle(q-Vector2(3,10)*s,16*s,Color("f6ad98"))
	for i in 27:
		var q := p+Vector2(cos(i*4.7)*i*1.55,-64+sin(i*2.34)*25)*s
		draw_circle(q,(2+i%3)*s,Color("ffe3bd") if i%2 else Color("db7074"))

func _roof(p: Vector2, w: float, h: float, col: Color) -> void:
	var rim := []
	for j in range(-10,11):
		var t := j/10.0
		rim.append(p+Vector2(w*t, -h*0.38*pow(absf(t),5)))
	var ridge := p+Vector2(0,-h)
	_poly(rim+[p+Vector2(w*0.62,-0.55*h),ridge,p+Vector2(-w*0.62,-0.55*h)],col)
	for i in range(2,19,2):
		draw_line(ridge.lerp(rim[i],0.42),rim[i],col.lightened(0.13),1.5,true)
	_path(rim,Color("483e36"),5)
	_path(rim,Color("f2bd78"),2)
	for end in [rim[0],rim[-1]]:
		draw_circle(end,3,Color("f2bd78"))

func _house(p: Vector2, s: float, color: Color) -> void:
	_oval(p,61*s,11*s,Color("49734166"))
	draw_rect(Rect2(p+Vector2(-42,-42)*s,Vector2(84,44)*s),Color("986040"))
	draw_rect(Rect2(p+Vector2(-39,-38)*s,Vector2(78,36)*s),Color("ffdfa1"))
	draw_rect(Rect2(p+Vector2(-10,-27)*s,Vector2(20,29)*s),Color("623e32"))
	for a in [-1,1]:
		draw_rect(Rect2(p+Vector2(24*a-6,-25)*s,Vector2(12,12)*s),Color("906047"))
		draw_line(p+Vector2(24*a,-25)*s,p+Vector2(24*a,-13)*s,Color("edb86b"),2)
		draw_circle(p+Vector2(40*a,-27)*s,5*s,Color("dc5036"))
	_roof(p-Vector2(0,37*s),56*s,31*s,color)

func _tower(p: Vector2) -> void:
	_oval(p,105,22,Color("3e673d70"))
	for i in 3:
		draw_rect(Rect2(p+Vector2(-82+5*i,-i*6),Vector2(164-10*i,7)),Color("7c7660").lightened(i*0.14))
	var levels: int = 2 + state.tower
	var q := p-Vector2(0,12)
	for i in levels:
		var w := 66.0-i*7.3
		var h := 55.0 if i==0 else 34.0
		draw_rect(Rect2(q+Vector2(-w,-h),Vector2(w*2,h)),Color("984433"))
		draw_rect(Rect2(q+Vector2(-w+4,-h+4),Vector2(w*2-8,h-9)),Color("672e30"))
		for j in range(-2,3):
			var x := j*w*0.36
			draw_rect(Rect2(q+Vector2(x-4,-h+9),Vector2(8,h*0.43)),Color("f3ae54"))
			draw_line(q+Vector2(x+0.16*w,-h),q+Vector2(x+0.16*w,-2),Color("b65738"),4)
		_roof(q-Vector2(0,h-3),w*1.33,32,Color("244f4f"))
		for a in [-1,1]:
			var tip := q+Vector2(w*1.24*a,-h-3)
			draw_line(tip,tip+Vector2(0,20),Color("853e2d"),1.8)
			draw_circle(tip+Vector2(0,14),4,Color("ef7341"))
		q.y -= h
	draw_line(q-Vector2(0,24),q-Vector2(0,48),Color("745139"),4)
	draw_circle(q-Vector2(0,46),6,Color("ffca6d"))
	var door := p-Vector2(0,34)
	draw_circle(door,27,Color("40293c"))
	if state.stage < C.SEALS.size():
		_face(door+Vector2(0,2*sin(clock*2)),"king",Color("9974aa"),21)
	for i in 3-state.stage:
		var mid := door+Vector2(0,10+i*5)
		draw_line(mid-Vector2(49,4),mid+Vector2(49,4),Color("efb252"),2)
		draw_circle(mid+Vector2((i-1)*17,0),4,Color("ffe891"))

func _spring(p: Vector2) -> void:
	_oval(p,53,14,Color("4b8876"))
	for i in 5:
		var q := p+Vector2(i*17-36,-3)
		var h: float = 18+23*sin(PI*i/4)+state.buildings[3]*6
		_poly([q+Vector2(-11,0),q-Vector2(0,h),q+Vector2(12,0)],Color("8a71ac"))
		_poly([q+Vector2(-11,0),q-Vector2(0,h),q+Vector2(-1,0)],Color("eac4ff"))
	for i in 9:
		var q := p+Vector2(40*sin(i*13.7+clock*0.7),-fposmod(i*9.0+clock*18,74))
		draw_circle(q,2.5,Color("fff5ca"))

func _face(p: Vector2,kind: String,color: Color,r: float) -> void:
	var edge:=color.darkened(0.2)
	_oval(p+Vector2(0,r*0.92),r*0.85,r*0.21,Color("59483446"))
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
