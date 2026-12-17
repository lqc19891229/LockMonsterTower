extends "res://scripts/pixels.gd"
## Original sprite sheets built on the same pixel grid as the village.
const OUT = "402c34"
const RED = "df5036"

func draw_sprite(id:String) -> Image:
	if id in ["tree","rock","trip","home","mountain"]:
		canvas(64,44)
		_scene(id)
	elif id in ["log","ore","soul","peach"]:
		canvas(18,18)
		_icon(id)
	else:
		canvas(36,32)
		_worker(id)
	return img

func _scene(id:String) -> void:
	var spirit := id=="trip" or id=="mountain"
	for j in 44:
		var sky := Color("615284").lerp(Color("efaf99"),j/36.0) if spirit else Color("96cfc3").lerp(Color("fff2b7"),j/27.0)
		box(0,j,64,1,sky.to_html(false))
	oval(47,10,6,6,"ffeca9")
	for i in 12:
		box(roll(0,56),roll(3,17),roll(6,16),1,"d699ad" if spirit else "fff2cd")
	for i in 64:
		var top:=20+roundi(3*sin(i*0.28)+3*sin(i*0.63))
		box(i,top,1,23,"655785" if spirit else "80aba0")
		box(i,top+6,1,18,"4a426b" if spirit else "57977c")
	for i in 13:
		var x:=roll(0,63)
		var r:=roll(2,6)
		for j in r*2:
			box(x-j/2,28+j-2*r,j+1,1,"373a5b" if spirit else "386953")
	box(0,29,64,16,"69b6b0" if spirit else "9cbd57")
	box(0,36,64,9,"4e89a0" if spirit else "7e9e44")
	for i in 90:
		box(roll(0,63),roll(29,43),roll(1,4),1,pick(["a6d7c4","6bbabc"]) if spirit else pick(["bad565","567e42","f1d777"]))
	if not spirit:
		oval(32,38,20,3,"547139")
	match id:
		"tree":
			_tree()
		"rock":
			_rock()
		"home":
			crown(8,21,9,true)
			crown(57,23,9,true)
			cottage(32,36,19)
			for j in 6:
				box(28-j,37+j,9+2*j,1,"eda761")
		"trip","mountain":
			for side in [-1,1]:
				var u:int=32+side*24
				for j in 16:
					box(u-j/2,18+j,j+1,1,"332e53")
				box(u-1,13,3,21,"393452")
				box(u-2,15,5,2,"b0ada2")
				box(u-4,19,9,1,"b6ab9b")
				box(u-1,20,3,4,"ffb555")
				box(u-2,24,5,2,"786386")
			if id=="mountain":
				for i in 15:
					box(31-i,12+i,2*i+1,1,"ebd6ff" if i<4 else "896ab3")
			_flame(32,21)
			for j in 8:
				box(28+roll(-3,3),32+j,roll(4,9),1,pick(["eac6ff","bb92e6"]))
			for j in 12:
				dot(roll(1,62),roll(1,24),"fff6ad")
	for x in [2,5,59,62]:
		tuft(x,40,"425640")
		flower(x,38,pick(["fff6bd","f88a65"]))

func _tree() -> void:
	for d in [-1,1]:
		stroke(30,31,30+14*d,20,OUT,4)
		stroke(31,30,31+14*d,20,"a35935",2)
		stroke(30,33,30+10*d,36,OUT,4)
		stroke(31,33,31+10*d,36,"925333",2)
	oval(32,26,12,12,OUT)
	oval(32,26,11,11,"965332")
	oval(31,26,9,9,"ce8047")
	oval(31,27,8,7,"e9aa61")
	for i in [21,23,39,41]:
		box(i,24,1,roll(4,9),"733e2f")
	_eyes(32,28,4)
	crown(21,16,8,false)
	crown(42,15,8,false)
	crown(32,11,11,false)
	flower(24,12,"fff3c2")
	flower(39,9,"ff9484")
	flower(44,15,"ffbd9e")

func _rock() -> void:
	for d in [-1,1]:
		oval(32+d*15,31,5,5,OUT)
		oval(32+d*15,30,4,4,"81939b")
		box(30+d*15,27,4,1,"d4d4b9")
		oval(32+d*8,37,4,2,OUT)
	for j in 26:
		var w:=mini(14,8+mini(j,25-j)*2)
		box(32-w,11+j,w*2+1,1,OUT)
		if j>0 and j<25:
			box(33-w,11+j,2*w-1,1,"566075")
			box(33-w,11+j,w+5,1,"8d9aa4" if j>3 else "d0d4c7")
			if j<17:
				box(33-w,11+j,4+maxi(0,6-j),1,"afbdc0")
	box(25,16,11,2,"b3bfc0")
	box(38,18,3,2,"b6c5bb")
	_eyes(32,27,5)
	oval(29,12,8,2,"4d783e")
	oval(28,11,7,2,"9cba51")
	stroke(30,11,31,5,"294838",2)
	oval(28,6,4,2,"3c733f")
	oval(35,4,4,2,"91b84d")
	box(34,3,4,1,"e6e67c")
	flower(23,11,"fff4b0")

func _worker(id:String) -> void:
	var pal := ["814630","b96a38","e49c50"]
	if id=="chestnut": pal=["573534","8c4d3b","b6703b"]
	if id=="boar": pal=["b95848","e27c61","fba384"]
	if id=="peach_boar": pal=["a14b5c","de707d","ffa896"]
	if id=="carp": pal=["ca4c25","f57b36","ffb440"]
	if id=="spider": pal=["644873","8962a1","b69aca"]
	oval(18,29,12,2,"c39864")
	for d in [-1,1]:
		oval(18+d*4,27,3,3,OUT)
		oval(18+d*4,27,2,2,pal[0])
		oval(18+d*8,23,3,3,OUT)
		oval(18+d*8,23,2,2,pal[1])
		if id=="spider":
			for j in 3:
				stroke(18+8*d,13+j*3,17+14*d,9+j*5,OUT,2)
				box(17+14*d,9+j*5,2,4,pal[0])
		elif id=="carp":
			oval(18+d*10,15,5,4,OUT)
			oval(18+d*10,15,4,3,"f56231")
			box(16+d*10,15,5,1,"ffd071")
		else:
			var pig:=id in ["boar","peach_boar"]
			oval(18+9*d,7,5,5,OUT)
			oval(18+9*d,7,4,4,pal[1])
			oval(18+9*d,7,2,3 if pig else 2,"f6957c")
	oval(18,23,8,6,OUT)
	oval(18,23,7,5,pal[0])
	oval(18,23,4,4,"f8cc86")
	oval(18,14,12,10,OUT)
	oval(18,14,11,9,pal[0])
	oval(17,13,10,8,pal[1])
	oval(17,14,9,7,pal[2])
	if id=="carp":
		oval(17,14,9,7,"fff3c3")
		oval(18,9,4,3,"ed542e")
		for j in 3:
			box(14+j*3,1+j%2,3,5,OUT)
			box(15+j*3,2+j%2,2,4,"fd7d35")
	if id=="spider":
		for x in [14,18,22]:
			oval(x,8,1,1,"49334e")
		flower(25,6,"ffe895")
	if id in ["bear","chestnut"]:
		oval(18,17,5,4,"ffe095")
	_eyes(18,14,5)
	if id in ["boar","peach_boar"]:
		oval(18,18,5,3,OUT)
		oval(18,18,4,2,"ffb193")
		for x in [16,20]: box(x,17,1,2,"75363a")
	elif id in ["bear","chestnut"]:
		box(16,16,5,2,OUT)
		box(17,18,3,1,OUT)
	box(11,22,15,2,"af3931" if id!="boar" else "205a67")
	box(13,22,11,1,"ff7047" if id!="boar" else "64a491")
	stroke(23,23,28,26,"ce4232" if id!="boar" else "338078",2)

func _eyes(x:int,y:int,w:int) -> void:
	for d in [-1,1]:
		box(x+d*w-1,y-2,3,4,"352332")
		dot(x+d*w-1,y-2,"fffce6")
		box(x+d*(w+1)-1,y+2,3,1,"f17a65")
	box(x-1,y+3,3,1,OUT)
	dot(x-2,y+2,OUT)
	dot(x+2,y+2,OUT)

func _flame(x:int,y:int) -> void:
	oval(x,y,7,7,"533675")
	oval(x,y,6,6,"9a5ee0")
	stroke(x-3,y-3,x+2,y-11,"c791ff",3)
	oval(x,y+1,4,4,"dfacff")
	oval(x,y+2,2,2,"fff6fa")
	flower(x+6,y-7,"fff8be")

func _icon(id:String) -> void:
	match id:
		"soul": _flame(8,10)
		"peach":
			oval(5,6,5,2,"6fbb54")
			oval(12,5,5,2,"95e972")
			oval(9,11,7,6,"d75550")
			oval(9,10,6,5,"ff9180")
			oval(7,9,4,4,"ffd097")
			box(5,7,3,2,"fff0bd")
		"log":
			for i in 8:
				oval(12-i,6+i,5,4,"6c3b28")
				oval(12-i,6+i,4,3,"b46538")
				dot(10-i,3+i,"e6984f")
			oval(5,13,4,3,"ffcb7d")
			oval(5,13,2,2,"bb6b41")
			dot(5,13,"ffe39b")
			oval(6,4,3,2,"aad561")
		"ore":
			oval(9,10,8,5,"62748a")
			box(5,5,9,8,"849bae")
			box(5,4,7,3,"c4d3dc")
			box(3,7,4,4,"a4b6c5")
			box(5,5,4,1,"f9efcf")
