extends "res://scripts/pixels.gd"
## 桃源村全景，480 x 300。只在塔、封印或建筑变化时重绘。
func paint(level:int,stage:int,buildings:Array) -> Image:
	canvas(480,300)
	_valley()
	_ground()
	for i in 49:
		_pine(i*10,98+roll(-8,4),roll(6,15))
	for i in 15:
		crown(roll(0,479),roll(93,103),roll(7,12),i%3==0)
	_hill()
	for x in [68,130,335,411]:
		_tree(x,112,12,true)
	cottage(102,111)
	cottage(377,111)
	if buildings[2]>=1:
		cottage(143,110,16)
	if buildings[2]>=2:
		cottage(342,112,17)
	_tower(level,stage)
	for side in [0,1]:
		for j in 10:
			var x:int=roll(0,43)+side*437
			var y:=roll(111,180)
			_pine(x,y,roll(17,35))
		for j in 4:
			_tree(roll(0,38)+side*442,140+j*32,roll(16,26),j!=1)
		for j in 14:
			crown(side*459+roll(-6,21),roll(251,284),roll(11,23),j%5==1)
		for j in 12:
			crown(roll(0,100)+side*380,roll(270,284),roll(10,16),false)
	return img

func _valley() -> void:
	for y in 103:
		var c := Color("70bdc4").lerp(Color("ffe1a0"),minf(1,(y-28)/40.0))
		box(0,y,480,1,c.to_html(false))
	oval(285,58,21,21,"ffd78d")
	oval(285,58,17,17,"fff2b6")
	for j in 15:
		var x:=roll(0,480)
		var y:=roll(34,64)
		box(x-26,y,56,1,"ffebbe")
		for i in 6:
			var r:=roll(1,5)
			oval(x+roll(-15,15),y-r,r*2,r,"ffefc4")
	for k in 3:
		var noise:=0
		for x in 480:
			if roll(0,3)==0:
				noise=clampi(noise+roll(-1,1),-3,3)
			var y:=roundi(65+k*12+12*cos(x*0.045+k*2.1)+4*sin(x*0.13)+3*sin(x*0.27)+noise)
			box(x,y,1,110-y,["96b6a6","629894","377676"][k])
			box(x,y,1,roll(1,5),["bed2b0","88b29c","548c80"][k])
		for i in 16:
			box(roll(0,480),roll(69+k*10,74+k*10),roll(8,38),1,["e6dfb1","b1c5a4","86aa8f"][k])
	for i in 5:
		var x:=158+i*9
		var y:=39+roundi(3*cos(i))
		stroke(x-2,y-1,x,y,"41535d")
		stroke(x,y,x+2,y-1,"41535d")

func _ground() -> void:
	for y in range(99,300):
		box(0,y,480,1,["92ba58","a5be61","b8c766","b5c364","a7bb5d","91ac55","83a253"][mini((y-99)/26,6)])
	for i in 820:
		var x:=roll(0,479)
		var y:=roll(102,290)
		oval(x,y,roll(2,14),roll(1,3),pick(["a8bb58","96b857","bac862","bfcb71"]))
	for i in 690:
		var x:=roll(0,479)
		var y:=roll(104,278)
		tuft(x,y,pick(["72994b","8ba744","dce178"]))
		if i%5==0:
			flower(x+3,y-2,pick(["ffecc0","ffab69","ef8476"]))
	for y in range(100,300):
		var x:=240+roundi(5*sin(y*0.053))
		var w:=mini(18,8+(y-99)/9)+roll(-1,1)
		box(x-w,y,2*w,1,"c69f57")
		box(x-w+2,y,w*2-4,1,"e5bc70")
		if y%3==0:
			box(x+roll(-6,6),y,roll(1,4),1,"f8d488")
		var river:=408+roundi(13*sin(y*0.060))+(y-100)/9
		var width:=12+(y-100)/26
		box(river-width-3,y,2*width+6,1,"747f50")
		box(river-width-1,y,2*width+2,1,"ffe2a0")
		box(river-width,y,2*width,1,"388d94")
		box(river-width+3,y,2*width-6,1,"59b8b0")
		box(river+roll(-width+2,width-6),y,roll(1,5),1,pick(["a4dfc2","75cbc6","419fa6"]))
	for i in 15:
		var x:=394+i*3
		var y:=193-roundi(4*sin(PI*i/14))
		box(x,y,3,17,"623f38")
		box(x,y+1,2,14,"bc8453")
		box(x,y+3,2,1,"f0bb76")

func _hill() -> void:
	for i in 6:
		oval(240,105-i,65-5*i,7,"57784b" if i<3 else "829848")
	for i in 5:
		box(219-i,101+i*2,43+i*2,2,"705545")
		box(219-i,101+i*2,43+i*2,1,"c3996d")
	for x in [188,205,277,292]:
		_tree(x,105,11,true)

func _pine(x:int,y:int,h:int) -> void:
	box(x-1,y-h,3,h,"463837")
	for j in 3:
		for i in h/2:
			var w:=maxi(0,(i*2)/3-roll(0,2))
			var v:=y-h-(2-j)*h/4+i
			box(x-w,v,w*2+1,1,"214739")
			box(x-w,v,w+roll(0,1),1,"38694c")
			dot(x-w,v,"659249")

func _tree(x:int,y:int,r:int,pink:bool) -> void:
	oval(x,y,r,3,"62783b")
	box(x-r/5,y-r*2,2*r/5+1,2*r,"58322f")
	box(x-r/5+1,y-r*2,2,2*r,"a9623f")
	for s in [-1,1]:
		stroke(x,y-r/2,x+s*r,y-r*3/2,"623731",3)
		stroke(x,y-4,x+s*r/2,y,"6a4531",2)
		crown(x+s*r*2/3,y-r*3/2,r,pink)
	crown(x,y-r*2,r,pink)

func _tower(level:int,stage:int) -> void:
	var y:=101
	var count:=level+2
	for i in count:
		var w:=21-2*i
		var h:=18 if i==0 else (12 if count<5 else 10)
		box(240-w,y-h,w*2+1,h,"492637")
		box(241-w,y-h+2,w*2-1,h-4,"9d3d31")
		box(240-w,y-3,w*2+1,1,"e3783f")
		for j in range(-2,3):
			var x:=240+roundi(j*w*0.36)
			box(x-2,y-h+3,5,h-6,"572c36")
			box(x-1,y-h+4,3,h-8,"fba040")
			box(x,y-h+4,1,h-8,"ffe379")
		roof(240,y-h-2,w+8,9)
		for d in [-1,1]:
			var x:int=240+d*(w+6)
			box(x,y-h-1,1,7,"48252f")
			oval(x,y-h+3,1,2,"ed4732")
			dot(x,y-h+3,"ffc037")
		y-=h
	box(239,y-16,3,6,"573135")
	oval(240,y-16,2,2,"d57542")
	dot(239,y-17,"ffdf71")
	box(234,88,13,13,"3c253c")
	oval(240,89,6,4,"3c253c")
	var k:=240 if stage<3 else 256
	var v:=94 if stage<3 else 108
	oval(k,v,5,4,"9c6095")
	for s in [-1,1]:
		stroke(k+s*3,v-3,k+s*5,v-6,"ffca6b",2)
		box(k+s*2,v-1,1,2,"ffe893")
	for i in 3-stage:
		box(230,96+i*2,21,1,"f9bd56")
