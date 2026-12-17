extends RefCounted
## Low resolution raster primitives. Draw once into a nearest-filtered texture.
var img: Image
var rng := RandomNumberGenerator.new()

func canvas(w:int, h:int, seed_value:int=2026) -> void:
	img = Image.create(w,h,false,Image.FORMAT_RGBA8)
	rng.seed = seed_value

func box(x:int,y:int,w:int,h:int,c:String) -> void:
	if w>0 and h>0:
		img.fill_rect(Rect2i(x,y,w,h),Color(c))

func dot(x:int,y:int,c:String) -> void:
	if x>=0 and y>=0 and x<img.get_width() and y<img.get_height():
		img.set_pixel(x,y,Color(c))

func oval(x:int,y:int,w:int,h:int,c:String) -> void:
	for j in range(-h,h+1):
		var span := roundi(w*sqrt(maxf(0,1-pow(j/(h+0.25),2))))
		box(x-span,y+j,2*span+1,1,c)

func stroke(x:int,y:int,u:int,v:int,c:String,n:=1) -> void:
	var steps:=maxi(1,maxi(abs(x-u),abs(y-v)))
	for i in steps+1:
		box(x+roundi(float((u-x)*i)/steps),y+roundi(float((v-y)*i)/steps),n,n,c)

func roll(a:int,b:int) -> int:
	return rng.randi_range(a,b)

func pick(colors:Array) -> String:
	return colors[roll(0,colors.size()-1)]

func tuft(x:int,y:int,c:String) -> void:
	box(x-2,y-1,1,2,c)
	box(x,y-2,1,3,c)
	dot(x+1,y-3,c)
	dot(x+2,y,c)

func flower(x:int,y:int,c:String) -> void:
	box(x-1,y,3,1,c)
	box(x,y-1,1,3,c)
	dot(x,y,"ffcd54")

func crown(x:int,y:int,r:int,pink:bool) -> void:
	var pal := ["9e4950","cc5b61","f2807a","ffa297","ffd0a6"] if pink else ["245044","347255","62a151","a2c34d","e0e77b"]
	oval(x,y,r,r*2/3,pal[0])
	for i in 16:
		var a:=TAU*i/16.0
		var u:=x+roundi(r*cos(a)*0.8)
		var v:=y+roundi(r*sin(a)*0.56)
		oval(u,v,r/3,1+r/4,pal[0])
		oval(u,v-1,r/3,r/4,pal[1])
	for i in 27:
		var u:=roll(-r*4/5,r*4/5)
		var v:=roll(-r/2,r/3)
		var shade := 2 if u+v<r/2 else 1
		oval(x+u,y+v,r/4+1,r/5,pal[shade])
		if v<0:
			oval(x+u-1,y+v-1,1+r/5,1+r/7,pal[3])
	for i in 3*r:
		var u := x+roll(-r,r)
		var v := y+roll(-r/2,r/3)
		box(u,v,roll(1,2),1,pal[roll(2,4)] if v<y else pal[roll(1,3)])

func roof(x:int,y:int,w:int,h:int,tile:String="315067") -> void:
	for i in range(-w,w+1):
		var z:=absf(float(i)/w)
		var top:=y-h+roundi(h*(1.0-pow(1-z,2))-4*pow(z,9))
		var base:=y+3-roundi(4*pow(z,6))
		box(x+i,top,1,base-top+1,"392637")
		box(x+i,top+1,1,base-top-2,tile if i%3 else Color(tile).lightened(0.12).to_html(false))
		dot(x+i,top+1,"739596")
		dot(x+i,base-1,"c6834f")
	for d in [-1,1]:
		box(x+d*w,y-6,1,4,"462f36")
		dot(x+d*w,y-6,"ffc663")

func cottage(x:int,y:int,w:=20) -> void:
	oval(x,y,w+4,3,"586738")
	box(x-w+3,y-14,2*w-6,15,"552f31")
	box(x-w+5,y-11,w*2-10,10,"d9965c")
	box(x-w+5,y-9,w*2-10,7,"ffcf84")
	box(x-4,y-10,9,11,"553236")
	box(x-3,y-9,3,9,"85503a")
	for d in [-1,1]:
		box(x+d*10-2,y-9,5,5,"7c3f32")
		box(x+d*10-1,y-8,3,3,"ffaf48")
		dot(x+d*10,y-7,"fff1a4")
	roof(x,y-15,w,9)
	for d in [-1,1]:
		oval(x+d*(w-3),y-10,1,2,"dc4536")
		dot(x+d*(w-3),y-10,"ffc035")
