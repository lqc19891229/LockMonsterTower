extends "res://scripts/pixels.gd"
const C=preload("res://scripts/catalog.gd")
const OUT="402c34"
const SIZE=32
var tiles:Dictionary={}
var buildings:Dictionary={}
var faces:Array=[]
var icons:Array=[]
var surface:Image
var revision:=-1

func _init() -> void:
	for i in 6:
		canvas(36,32)
		_worker(["bear","boar","carp","spider","chestnut","peach_boar"][i])
		faces.append(ImageTexture.create_from_image(img))
		canvas(18,18)
		_icon(["log","ore","grain","board","brick","coal"][i])
		icons.append(ImageTexture.create_from_image(img))
	for i in range(6,C.ITEMS.size()):
		canvas(18,18)
		var tint:String=["d8904b","58d7a9","d18b73","a0afc3","81b454","ee946a","d95451","dc8770"][i%8]
		oval(9,10,7,6,OUT)
		oval(9,9,6,5,tint)
		box(6,6,4,2,"fff2c0")
		for j in 3:
			if (i/8)&(1<<j): box(5+j*3,11,2,3,OUT)
		icons.append(ImageTexture.create_from_image(img))
	for k in range(C.BUILDINGS.size())+[C.SCAFFOLD]:
		canvas(48,56)
		_structure(k)
		buildings[k]=img
	for k in 7:
		for n in 12:
			canvas(40,48,2048+k*30+n)
			_feature(k,n)
			tiles[k*12+n]=img
	surface=Image.create(2048,2048,false,Image.FORMAT_RGBA8)

func _feature(k:int,n:int) -> void:
	match k:
		0:
			for i in 8:
				box(roll(5,33),roll(16,46),roll(1,4),1,pick(["b5c96b","9eb959","cfda7b"]))
			for i in 3:
				tuft(roll(6,32),roll(19,45),pick(["749e44","91b548","cdd969"]))
			if n<4:
				flower(roll(8,29),roll(20,43),pick(["fff5ad","fd9571","fffbd1"]))
		1:
			oval(20,40,15,5,"537638")
			stroke(18,20,18,39,"543838",4)
			box(18,31,2,9,"a36941")
			for side in [-1,1]:
				stroke(19,31,19+10*side,21,"67402e",2)
				stroke(19,37,19+6*side,40,"67402e",2)
			if n>=8:
				for j in 3:
					for a in 14:
						var w:=a+roll(0,2)
						var v:=21+a-j*9
						box(20-w,v,2*w,1,"254938")
						box(20-w,v,w+4,1,"39724d")
						box(20-w,v,roll(1,4),1,"6ca456")
			else:
				crown(12,24,9,n<3)
				crown(26,22,11,n<3)
				crown(19,14,12,n<3)
		2:
			oval(20,40,16,5,"6f843e")
			for x in [21,12,29]:
				var y:=31 if x==21 else 38
				for j in 13:
					var w:=mini(j+4,10)-maxi(0,j-9)
					box(x-w,y+j-10,w*2,1,"474359")
					box(x-w+1,y+j-10,w*2-3,1,"696d80")
					box(x-w+1,y+j-10,w,1,"969fa7")
					if j<4: box(x-w,y+j-10,w+4,1,"d2d4b9")
			tuft(23,42,"457540")
		3:
			box(4,16,32,32,"8d6535")
			for j in 5:
				box(4,17+j*6,32,3,"d7994d")
				box(4,17+j*6,32,1,"f6c66d")
				for x in 4: tuft(8+x*8,18+j*6,"5a8e3e")
		4:
			oval(20,41,14,4,"68893f")
			for x in [12,25,19]:
				oval(x,32,8,8,"276049")
				oval(x,30,7,6,"539842")
				oval(x-1,27,5,3,"9dc945")
				for j in 4:
					var u:int=x+roll(-5,5)
					var y:=roll(27,34)
					oval(u,y,1,1,"be3744")
					dot(u,y-1,"ffc9a1")
		5:
			oval(20,32,16,15,"4b8662")
			oval(20,32,15,13,"367891")
			oval(20,34,14,10,"55abb4")
			for x in [10,21,27]: box(x,roll(24,40),6,1,"ace9cc")
			oval(14,31,4,2,"eb8944")
			dot(12,31,OUT)
			tuft(28,42,"336e43")
		6:
			for j in 10:
				oval(roll(6,34),roll(15,44),roll(4,9),roll(3,6),pick(["243c44","2c4949","304e50"]))

func _structure(k:int) -> void:
	oval(24,49,22,5,"62763d")
	if k==C.FIRE:
		for j in 3:
			box(6+j*2,48-j*2,37-j*4,2,"655354")
			box(6+j*2,48-j*2,37-j*4,1,"e2b570")
		for j in 3:
			var w:=15-j*3
			box(24-w,33-j*10,w*2+1,11,"602b34")
			for i in range(-2,3):
				box(23+i*(w/3),34-j*10,3,8,"d95531")
				box(23+i*(w/3),35-j*10,2,5,"ffe892")
			roof(24,32-j*10,w+6,7)
		box(23,1,3,5,"693535")
		oval(24,2,1,1,"ffd26a")
		box(17,42,15,5,"4a3242")
		return
	if k==C.ROAD:
		for j in 7:
			box(13+j,16+5*j,19,5,"8f643e")
			box(13+j,16+5*j,19,4,"f0bb71")
		return
	if k==C.SCAFFOLD:
		for x in [6,35]:
			box(x,20,4,30,"6d4435")
			box(x+1,20,2,30,"d49257")
		for y in [24,37,45]:
			box(4,y,38,4,"66382d")
			box(4,y,38,2,"eda259")
		stroke(10,43,33,24,"ffcb7d",2)
		return
	if k>=C.HERBAL:
		_village_house(k)
		return
	if k>C.ROAD:
		_special(k)
		return
	if k==C.FARM:
		for j in 4:
			box(9,20+j*8,31,8,"99552e")
			box(9,20+j*8,31,4,"ca873f")
			for x in 5:
				tuft(13+x*6,21+j*8,"d4e047")
				box(12+x*6,17+j*8,2,4,"ffd540")
		return
	if k in [C.KILN,C.COAL]:
		box(26,13,8,22,"694038")
		box(27,14,4,14,"b56b4c")
		box(24,12,12,3,"492f38")
		oval(22,38,15,14,"623c3b")
		oval(21,37,13,12,"c16240" if k==C.KILN else "6d6a76")
		for j in 4: box(12,31+j*4,20,1,"88403c" if k==C.KILN else "514854")
		oval(21,44,7,7,"532730")
		box(17,44,9,5,"f46b26")
		box(20,42,3,6,"ffdd48")
		return
	cottage(24,46,20)
	if k==C.HUT:
		roof(24,31,20,10,"ad6537")
	elif k==C.DEPOT:
		roof(24,30,22,10,"9a3d37")
		for x in [6,33]:
			box(x,40,10,10,"643b34")
			box(x+1,41,8,8,"c5874b")
			stroke(x+1,41,x+8,48,"ffe094")
	elif k==C.GATHER:
		roof(24,31,21,10,"457145")
		for x in [9,15,30,37]:
			oval(x,46,3,3,"ef5942")
			tuft(x,43,"b7ce40")
	elif k==C.MINE:
		for x in [9,17,33]:
			oval(x,45,6,5,"5c6073")
			oval(x-1,43,4,3,"b4bdc0")
		stroke(27,29,38,16,"563d30",2)
		stroke(31,14,41,20,"c5d8e7",3)
	else:
		for x in [9,17,30]:
			if k==C.MILL:
				box(x,43,14,7,"6b4136")
				box(x+1,44,12,2,"ffc364")
			else:
				oval(x,45,4,4,"754134")
				oval(x,45,3,3,"edb258")
				dot(x,45,"a66137")
		if k==C.MILL:
			oval(33,25,7,7,"463634")
			oval(33,25,5,5,"996c4b")
			for i in 6: stroke(33,25,33+roundi(5*cos(i*PI/3)),25+roundi(5*sin(i*PI/3)),"ffce84")

func _special(k:int) -> void:
	if k in [C.BRICKWORKS,C.CHARCOAL]:
		var brick:=k==C.BRICKWORKS
		for x in ([11,30] if brick else [22]):
			box(x,13,8,25,OUT)
			box(x+1,14,5,20,"729697" if brick else "855345")
			box(x-2,11,12,4,OUT)
			box(x-1,12,10,1,"f5b761")
		oval(24,37,18,14,OUT)
		oval(24,37,16,12,"608488" if brick else "514359")
		for j in 4:
			var y:=30+j*5
			box(10,y,29,1,"384050")
			for x in range(12+j%2*4,40,8): box(x,y,1,5,"384050")
		oval(24,44,8,8,OUT)
		oval(24,45,6,5,"e15029")
		oval(23,46,3,4,"ffe16a")
		if brick:
			for x in [4,34]: box(x,46,10,5,"9cb8ab")
		else:
			for x in [9,14,35,40]:
				oval(x,47,4,4,"342d41")
				box(x-2,45,4,1,"857790")
		return
	cottage(24,46,19)
	if k==C.LODGE:
		cottage(24,31,14)
		roof(24,16,16,9,"207665")
		roof(24,31,21,9,"207665")
		for x in [6,11,35,40]:
			box(x,34,3,16,"945a32")
			box(x,34,1,16,"f7d777")
			for y in [38,45]: box(x,y,3,1,"574132")
	elif k==C.MUSHROOM:
		roof(24,31,21,12,"90415b")
		for x in [10,38,17,31]:
			var y:=45 if x in [10,38] else 49
			box(x-2,y-5,5,6,"fff0b1")
			oval(x,y-6,5,4,OUT)
			oval(x,y-7,4,3,"ed593f")
			box(x-2,y-9,2,2,"fff1ad")
	elif k==C.FORAGER:
		roof(24,30,20,10,"996536")
		for x in [10,38]:
			box(x-2,26,4,22,"603938")
			crown(x,29,9,false)
			for d in [-4,1,5]: oval(x+d,30+d%3,2,2,"f04532")
	elif k==C.FORESTER:
		roof(24,30,21,12,"306650")
		for x in [10,17,33,40]:
			for j in 2:
				oval(x-2*j,47-6*j,4,4,OUT)
				oval(x-2*j,47-6*j,3,3,"ffc372")
				dot(x-2*j,47-6*j,"a96037")
		stroke(16,29,30,12,"75402d",3)
		stroke(23,12,32,19,"e1efe2",5)
	elif k==C.QUARRY:
		box(10,10,4,38,OUT)
		box(11,10,2,38,"db9354")
		stroke(12,26,29,11,"69392e",3)
		box(7,9,33,4,OUT)
		box(8,10,31,2,"e9a950")
		stroke(36,13,36,28,"48333c")
		for x in [10,18,32,40,36]:
			var y:=28 if x==36 else 46
			oval(x,y,6,5,"4c465d")
			oval(x-1,y-2,4,3,"acb4b4")
	else:
		roof(24,31,21,12,"a44835")
		for j in 3:
			box(4,38+j*5,19,5,OUT)
			box(5,39+j*5,17,3,"eca056")
		oval(34,35,11,11,OUT)
		oval(34,35,9,9,"9e5331")
		for j in 8:
			stroke(34,35,34+roundi(8*cos(j*PI/4)),35+roundi(8*sin(j*PI/4)),"ffce76",2)
		oval(34,35,3,3,"644032")

func _village_house(k:int) -> void:
	var color:String=["377459","99503b","397589","8b793e","9a4860","b15135","7a4558","764679","475773","af513d","3f8490","ab353d","346469","545394","623d6f","28736f","993040","37355e"][k-C.HERBAL]
	cottage(24,46,19)
	roof(24,31,21,11,color)
	match k:
		C.HERBAL,C.PADDY,C.ORCHARD:
			for x in [9,15,33,39]:
				if k==C.ORCHARD:
					box(x,34,2,15,"704233")
					oval(x,33,6,7,"407947")
					for d in [-2,2]: oval(x+d,34+d,2,2,"ff946b")
				else:
					box(x-3,45,7,5,"90452e")
					tuft(x,43,"467438")
					tuft(x,41,"bed456")
					box(x-1,37,3,4,"ffcd34" if k==C.PADDY else "e690d4")
		C.HUNTER,C.FISHERY:
			for d in [-1,1]:
				stroke(24+d*15,48,24-d*11,13,OUT,3)
				stroke(24+d*15,48,24-d*11,13,"e6aa5f")
				if k==C.HUNTER:
					oval(24-d*11,13,2,4,"e0e4cd")
				else:
					stroke(24-d*11,13,24-d*15,34,"d9edc0")
					oval(24-d*15,36,3,6,"82ded1")
					dot(24-d*15,33,OUT)
		C.KITCHEN,C.BREW,C.ALCHEMY,C.SMITH:
			for x in [11,36]:
				oval(x,43,7,8,OUT)
				oval(x,42,6,6,color)
				box(x-6,36,13,3,OUT)
				box(x-4,36,9,1,"ffcd66")
				if k==C.BREW: box(x-2,40,5,6,"f8bf66")
				else:
					oval(x,36,4,2,"8af8c9" if k==C.ALCHEMY else "ff883b")
					for j in 3: oval(x+j%2,31-j*4,1,1,"ffe4b6")
			if k==C.SMITH:
				stroke(16,30,29,11,OUT,3)
				stroke(23,9,34,16,"a0baca",5)
		C.TEMPLE,C.SEAL,C.CIRCLE,C.LAPIDARY:
			roof(24,20,14,9,color)
			for x in [10,38]:
				box(x-2,34,5,16,"ab3832")
				box(x-3,46,7,4,"e2a54d")
			var glow:="ffbd48" if k in [C.SEAL,C.TEMPLE] else "6dffea"
			for j in 11:
				var w:int=5-absi(5-j)
				box(24-w,35+j,w*2+1,1,glow)
			stroke(23,38,23,42,"fff5ce",2)
			if k==C.SEAL:
				for d in [-1,1]: stroke(24-14*d,20,24+14*d,43,"efc45e",2)
		C.SPRING:
			oval(24,45,20,7,"6b5962")
			oval(24,44,17,5,"63c5bd")
			for x in [13,23,32]:
				stroke(x,42,x+3,36,"cce9ca",2)
				stroke(x+3,36,x,31,"cce9ca",2)
		_:
			for d in [-1,1]:
				var x:int=24+d*16
				box(x-1,13,2,36,OUT)
				box(x-4,14,9,18,color)
				box(x-3,15,7,2,"ffd365")
				box(x-2,20,5,5,"ffd365")
				if k==C.TAVERN: oval(x,41,4,6,"ed5132")
				if k==C.WEAVER: box(x-5,36,10,13,"eaa9d3")
			if k==C.STAGE: box(6,45,37,5,"da6142")
			if k==C.BANNER:
				box(23,2,3,27,OUT)
				box(25,3,12,10,"ed5132")
				box(26,5,6,4,"ffd365")

func _stamp(picture:Image,pos:Vector2i) -> void:
	surface.blend_rect(picture,Rect2i(Vector2i.ZERO,picture.get_size()),pos)

func bake(s) -> void:
	if s.map.revision==revision: return
	revision=s.map.revision
	surface.fill(Color("233944"))
	for y in 64:
		for x in 64:
			var p:=Vector2i(x,y)
			var q:=p*SIZE
			var n:int=absi(hash(Vector3i(x,y,s.map.seed_value)))%12
			if not s.map.known(p):
				_stamp(tiles[72+n],q-Vector2i(4,16))
				continue
			surface.fill_rect(Rect2i(q,Vector2i(32,32)),Color("afc55d") if n<5 else Color("abc25d"))
			_stamp(tiles[n],q-Vector2i(4,16))
			if s.map.roads.has(p):
				for d in [Vector2i.ZERO,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
					if s.map.roads.has(p+d):
						surface.fill_rect(Rect2i(q+Vector2i(5,5)+d*7,Vector2i(22,22)),Color("e6b974"))
				surface.fill_rect(Rect2i(q+Vector2i(7+n,10+n),Vector2i(4,2)),Color("c99457"))
	for y in 64:
		for x in 64:
			var p:=Vector2i(x,y)
			if not s.map.known(p): continue
			var q:=p*SIZE
			var n:int=absi(hash(Vector3i(x,y,s.map.seed_value)))%12
			var k:int=s.map.tile(p)
			if k>0 and not s.sites.has(p) and not s.map.roads.has(p):
				_stamp(tiles[k*12+n],q-Vector2i(4,16))
			if s.sites.has(p):
				var b:Dictionary=s.sites[p]
				_stamp(buildings[b.kind if b.left==0 else C.SCAFFOLD],q-Vector2i(8,23))
func _worker(id:String) -> void:
	var pal := ["814630","b96a38","e49c50"]
	if id=="chestnut": pal=["573534","8c4d3b","b6703b"]
	if id=="boar": pal=["b95848","e27c61","fba384"]
	if id=="peach_boar": pal=["a14b5c","de707d","ffa896"]
	if id=="carp": pal=["ca4c25","f57b36","ffb440"]
	if id=="spider": pal=["644873","8962a1","b69aca"]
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

func _icon(id:String) -> void:
	match id:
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
		"grain":
			for x in [4,9,14]:
				stroke(9,16,x,5,"94bd4e",2)
				oval(x,5,2,4,"f3ab39")
				box(x-1,2,1,5,"ffed88")
		"board","brick":
			for i in 3:
				box(i,3+i*4,15,4,"74413c")
				box(i,3+i*4,15,3,"efb564" if id=="board" else "df7554")
				box(i,3+i*4,13,1,"ffd496")
		"coal":
			oval(9,11,7,6,"c74827")
			oval(8,11,5,5,"f99929")
			stroke(6,9,10,1,"f88823",2)
			oval(9,13,3,3,"fff086")
