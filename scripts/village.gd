extends RefCounted
const C = preload("res://scripts/catalog.gd")
const Valley = preload("res://scripts/valley.gd")
const Blueprints = preload("res://scripts/blueprints.gd")
var plans:Blueprints
var map := Valley.new()
var sites := {}
var people := []
var stock := [42,22,30,0,0,2]
var ticks := 0
var heat := 160
var hungry := 0
var restored := false
var last_event := ""
var carry_time := 0.0

func _init(map_seed:int=1) -> void:
	map.generate(map_seed)
	plans=Blueprints.new(map_seed)
	_add(C.HOME,C.FIRE,true)
	_add(C.HOME+Vector2i(3,0),C.DEPOT,true)
	for i in 6:
		var p:=C.HOME+Vector2i(i-3,1)
		people.append({"pos":p,"from":p,"job":C.NONE,"action":"idle","goal":C.NONE,
			"wait":0,"cargo":-1,"units":0,"route":[],"retry":0,"note":"待命","moving":false})

func _add(p:Vector2i,kind:int,built:bool) -> void:
	sites[p]={"kind":kind,"left":0 if built else C.BUILD_TIME}
	map.nav.set_point_solid(p,true)
	map.revision+=1

func afford(bill:Dictionary) -> bool:
	for i in bill:
		if stock[i]<bill[i]:
			return false
	return true

func change(bill:Dictionary,sign_v:int) -> void:
	for i in bill:
		stock[i]+=bill[i]*sign_v

func beds() -> int:
	var total:=0
	for b in sites.values():
		if b.left==0: total+=C.BUILDINGS[b.kind].get("beds",0)
	return total

func assigned(p:Vector2i) -> int:
	return people.filter(func(w): return w.job==p).size()

func builders() -> int:
	return assigned(C.NONE)

func allowed(p:Vector2i,k:int) -> String:
	if k<=C.FIRE or k>=C.BUILDINGS.size(): return "不能建造"
	if not plans.is_open(k): return "尚未习得这张图纸"
	if not map.known(p): return "砍开林地才能看清这里"
	if sites.has(p) or map.roads.has(p): return "地块已占用"
	if not map.clear_land(p): return "请先采完这里的资源"
	if k==C.FARM and map.tile(p)!=3: return "农田需要深色条纹沃土"
	if k!=C.ROAD:
		for w in people:
			if w.pos==p: return "小妖站在这里"
	if not afford(C.BUILDINGS[k].cost): return "库存不足"
	return ""

func place(p:Vector2i,k:int) -> bool:
	var reason:=allowed(p,k)
	if reason!="":
		last_event=reason
		return false
	if k==C.ROAD:
		map.roads[p]=true
		map.nav.set_point_weight_scale(p,1.0)
		map.revision+=1
		last_event="小路已铺好"
		return true
	map.nav.set_point_solid(p,true)
	# Verify the new footprint does not sever the settlement from workers or entrances.
	var reachable:Dictionary={}
	var border:Dictionary={}
	var queue:=[people[0].pos]
	reachable[queue[0]]=true
	while not queue.is_empty():
		var u:Vector2i=queue.pop_back()
		for dir in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var v:Vector2i=u+dir
			if map.open(v):
				if not reachable.has(v):
					reachable[v]=true
					queue.append(v)
			else:
				border[v]=true
	if not border.has(p) or not sites.keys().all(func(a):return border.has(a)) or not people.all(func(w):return reachable.has(w.pos)):
		map.nav.set_point_solid(p,false)
		last_event="需要留出一条可通行的路"
		return false
	change(C.BUILDINGS[k].cost,-1)
	_add(p,k,false)
	last_event="已下达建造任务" if builders()>0 else "请先撤回一名工人负责建造"
	for w in people: w.retry=0
	return true

func demolish(p:Vector2i) -> bool:
	if map.roads.has(p):
		map.roads.erase(p)
		map.nav.set_point_weight_scale(p,2.0)
		map.revision+=1
		last_event="已清除道路"
		return true
	if not sites.has(p): return false
	var k:int=sites[p].kind
	if k==C.FIRE or (k==C.DEPOT and sites[p].left==0 and depots().size()==1):
		last_event="必须保留祭坛和最后一座完工仓库"
		return false
	for w in people:
		if w.job==p:
			w.job=C.NONE
			_cancel(w)
		elif w.goal==p:
			_cancel(w)
	change(C.BUILDINGS[k].cost,1)
	sites.erase(p)
	map.nav.set_point_solid(p,false)
	map.revision+=1
	last_event="已拆除，退还建材"
	return true

func assign(p:Vector2i,delta:int) -> bool:
	if not sites.has(p) or sites[p].left!=0 or abs(delta)!=1: return false
	var limit:int=C.BUILDINGS[sites[p].kind].slots
	if delta>0 and assigned(p)>=limit: return false
	var old:Vector2i=C.NONE if delta>0 else p
	# Prefer idle villagers so construction is not interrupted unnecessarily.
	for idle_only in [true,false]:
		for w in people:
			if w.job==old and (not idle_only or w.action=="idle"):
				_cancel(w)
				w.job=p if delta>0 else C.NONE
				last_event="已安排岗位" if delta>0 else "已回到营造队"
				return true
	last_event="没有空闲小妖，请从其他岗位撤回"
	return false

func depots() -> Array:
	return sites.keys().filter(func(p):return sites[p].kind==C.DEPOT and sites[p].left==0)

func _cancel(w:Dictionary) -> void:
	# Interrupted batches return the exact input or output once.
	if w.cargo>=0: stock[w.cargo]+=w.units
	w.cargo=-1
	w.units=0
	_idle(w)

func _idle(w:Dictionary) -> void:
	w.action="idle"
	w.goal=C.NONE
	w.route=[]
	w.retry=0
	w.wait=0
	w.note="待命"

func _start(w:Dictionary,goal:Vector2i,action:String,delay:int) -> bool:
	var path:=map.path_to(w.pos,goal)
	if path.is_empty(): return false
	path.pop_front()
	w.route=path
	w.goal=goal
	w.action=action
	w.note=C.ACTIONS[action]
	w.wait=delay
	return true

func _warehouse(w:Dictionary,action:String) -> bool:
	var choices:=depots()
	choices.sort_custom(func(a,b):return w.pos.distance_squared_to(a)<w.pos.distance_squared_to(b))
	for p in choices:
		if _start(w,p,action,1): return true
	return false

func _free_node(p:Vector2i) -> bool:
	for other in people:
		if other.goal==p and other.action in ["work","build"]: return false
	return true

func _plan(w:Dictionary) -> void:
	w.retry=5
	if w.job==C.NONE:
		for p in sites:
			if sites[p].left>0 and _free_node(p) and _start(w,p,"build",0): return
		w.note="等待营造"
		return
	var b:Dictionary=C.BUILDINGS[sites[w.job].kind]
	if b.has("land"):
		var near: Array=[]
		var radius:int=b.get("radius",C.RANGE)
		for y in range(-radius,radius+1):
			for x in range(-radius,radius+1):
				var p:Vector2i=w.job+Vector2i(x,y)
				if x*x+y*y<=radius*radius and map.known(p) and map.tile(p)==b.land and _free_node(p):
					near.append(p)
		near.sort_custom(func(a,c):return w.job.distance_squared_to(a)<w.job.distance_squared_to(c))
		for p in near:
			if _start(w,p,"work",b.time): return
		w.note="附近无可采资源"
	elif b.has("input"):
		if stock[b.input]<b.need:
			w.note="缺少"+C.ITEMS[b.input]
			return
		_warehouse(w,"fetch")
	else:
		_start(w,w.job,"work",b.time)

func _person(w:Dictionary) -> void:
	w.moving=false
	if w.action=="idle":
		if w.retry>0:
			w.retry-=1
			return
		_plan(w)
		return
	if not w.route.is_empty():
		var next:Vector2i=w.route[0]
		if not map.open(next):
			if not _start(w,w.goal,w.action,w.wait): _cancel(w)
			return
		if ticks%2==1 and not map.roads.has(next): return
		w.from=w.pos
		w.pos=w.route.pop_front()
		w.moving=true
		return
	match w.action:
		"build":
			sites[w.goal].left-=1
			if sites[w.goal].left<=0:
				map.revision+=1
				var kind:int=sites[w.goal].kind
				last_event=C.BUILDINGS[kind].name+"建成了"
				if plans.record(kind): last_event+=" · 获得一次图纸三选一"
				_idle(w)
		"fetch":
			var b:Dictionary=C.BUILDINGS[sites[w.job].kind]
			if stock[b.input]<b.need:
				_idle(w)
				return
			stock[b.input]-=b.need
			w.cargo=b.input
			w.units=b.need
			if not _start(w,w.job,"work",b.time): _cancel(w)
		"work":
			w.wait-=1
			if w.wait>0: return
			var b:Dictionary=C.BUILDINGS[sites[w.job].kind]
			if b.has("land"): map.harvest(w.goal)
			w.cargo=b.out
			w.units=b.qty
			if not _warehouse(w,"return"): _cancel(w)
		"return":
			_cancel(w)

func advance(seconds:float) -> void:
	carry_time+=seconds
	while carry_time>=C.STEP:
		carry_time-=C.STEP
		ticks+=1
		for w in people:
			_person(w)
		heat=maxi(0,heat-1)
		if heat==0:
			if stock[5]>0:
				stock[5]-=1
				heat=160
			elif stock[0]>0:
				stock[0]-=1
				heat=40
		if ticks%240==0: hungry=people.size()
		if hungry>0:
			var eaten:=mini(hungry,stock[2])
			stock[2]-=eaten
			hungry-=eaten

func objective() -> String:
	if restored: return "灵脉已通 · 大王收到村里的第一缕妖火"
	if heat==0: return "祭坛缺火，请补充木材或炭火"
	if hungry>0: return "小妖饿了，请补充粮食"
	if beds()<6: return "备齐 6 个床位，让小妖们住下"
	if not afford(C.DELIVERY): return "备齐 8 木板、6 砖块，接通灵脉"
	return "点亮灵脉"

func deliver() -> bool:
	if objective()!="点亮灵脉": return false
	change(C.DELIVERY,-1)
	restored=true
	map.revision+=1
	last_event="灵脉接通！村落仍可继续发展。"
	return true
