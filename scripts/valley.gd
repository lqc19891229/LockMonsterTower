extends RefCounted
const C = preload("res://scripts/catalog.gd")
var land := PackedByteArray()
var seen := PackedByteArray()
var amount := PackedByteArray()
var roads := {}
var revision := 0
var seed_value := 1
var nav := AStarGrid2D.new()

func inside(p:Vector2i) -> bool:
	return p.x>=0 and p.y>=0 and p.x<C.SIDE and p.y<C.SIDE

func index(p:Vector2i) -> int:
	return p.x+C.SIDE*p.y

func known(p:Vector2i) -> bool:
	return inside(p) and seen[index(p)]==1

func tile(p:Vector2i) -> int:
	return land[index(p)]

func clear_land(p:Vector2i) -> bool:
	return tile(p) in [0,3]

func put(p:Vector2i,kind:int) -> void:
	land[index(p)]=kind
	amount[index(p)]=[0,2,10,0,6,18][kind]

func generate(map_seed:int) -> void:
	seed_value=map_seed
	var rng:=RandomNumberGenerator.new()
	rng.seed=map_seed
	var noise:=FastNoiseLite.new()
	noise.seed=map_seed
	noise.frequency=0.093
	roads.clear()
	for buf in [land,seen,amount]:
		buf.resize(C.SIDE*C.SIDE)
		buf.fill(0)
	for y in C.SIDE:
		for x in C.SIDE:
			var p:=Vector2i(x,y)
			var t:=noise.get_noise_2d(x,y)
			var kind:=1 if t<0.03 else (3 if t>0.44 else 0)
			if rng.randf()<0.088:
				kind=2 if rng.randf()<0.55 else 4
			var d:=p-C.HOME
			# Every seed offers a buildable initial clearing and a surrounding tree belt.
			if abs(d.x)<=10 and abs(d.y)<=7:
				kind=1
			if abs(d.x)<=8 and abs(d.y)<=5:
				kind=0
			if Rect2i(-7,-4,3,2).has_point(d) or Rect2i(7,-1,2,3).has_point(d):
				kind=2
			if Rect2i(3,2,3,3).has_point(d):
				kind=3
			if Rect2i(-7,2,2,2).has_point(d) or Rect2i(5,-4,2,2).has_point(d):
				kind=4
			if d in [Vector2i(-8,0),Vector2i(-7,0),Vector2i(-3,-5),Vector2i(1,-5),Vector2i(7,4),Vector2i(-3,5)]:
				kind=1
			if d in [Vector2i(-4,4),Vector2i(6,-2)] or (abs(d.x)>10 and kind==4 and (x+y)%4==0): kind=5
			put(p,kind)
			if (abs(d.x)<=9 and abs(d.y)<=6) or Vector2(d.x,d.y*1.34).length()<10.7:
				seen[index(p)]=1
	for i in range(-4,5):
		roads[C.HOME+Vector2i(i,1)]=true
	for i in range(-3,5):
		roads[C.HOME+Vector2i(-1,i)]=true
	rebuild({})

func rebuild(buildings:Dictionary) -> void:
	nav.region=Rect2i(0,0,C.SIDE,C.SIDE)
	nav.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER
	nav.default_compute_heuristic=AStarGrid2D.HEURISTIC_MANHATTAN
	nav.default_estimate_heuristic=AStarGrid2D.HEURISTIC_MANHATTAN
	nav.update()
	for y in C.SIDE:
		for x in C.SIDE:
			var p:=Vector2i(x,y)
			nav.set_point_solid(p,not known(p) or not clear_land(p) or buildings.has(p))
			nav.set_point_weight_scale(p,1.0 if roads.has(p) else 2.0)
	revision+=1

func open(p:Vector2i) -> bool:
	return known(p) and not nav.is_point_solid(p)

func harvest(p:Vector2i) -> void:
	if tile(p)==5: return
	amount[index(p)]-=1
	if amount[index(p)]>0:
		return
	put(p,0)
	nav.set_point_solid(p,false)
	for y in range(p.y-3,p.y+4):
		for x in range(p.x-3,p.x+4):
			var q:=Vector2i(x,y)
			if inside(q) and not known(q) and q.distance_squared_to(p)<=10:
				seen[index(q)]=1
				nav.set_point_solid(q,not clear_land(q))
	revision+=1

# Buildings, forests and mines are solid. Approach from the nearest reachable side.
func path_to(start:Vector2i,goal:Vector2i) -> Array:
	if start.distance_squared_to(goal)==1:
		return [start]
	var candidates: Array=[]
	for dir in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
		var p:Vector2i=goal+dir
		if open(p):
			candidates.append(p)
	candidates.sort_custom(func(a,b): return start.distance_squared_to(a)<start.distance_squared_to(b))
	for p in candidates:
		var path:=nav.get_id_path(start,p)
		if not path.is_empty():
			return path
	return []
