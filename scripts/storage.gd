extends RefCounted
const C=preload("res://scripts/catalog.gd")
const Game=preload("res://scripts/village.gd")
const SLOT="user://mountain_01.save"

static func write(s,path:String=SLOT) -> bool:
	var f:=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not f: return false
	f.store_var({"format":3,"rescued":s.rescued,"recruits":s.recruits,"comfort":s.comfort_ticks,
		"plans":s.plans.snapshot(),"seed":s.map.seed_value,"seen":s.map.seen,"land":s.map.land,
		"amount":s.map.amount,"roads":s.map.roads,"sites":s.sites,"people":s.people,
		"stock":s.stock,"ticks":s.ticks,"heat":s.heat,"hungry":s.hungry,"done":s.restored})
	f.flush()
	var ok:=f.get_error()==OK
	f.close()
	if not ok: return false
	if FileAccess.file_exists(path):
		if DirAccess.rename_absolute(path,path+".bak")!=OK: return false
	return DirAccess.rename_absolute(path+".tmp",path)==OK

static func read_slot(path:String=SLOT):
	var game=_read(path)
	if game==null:
		game=_read(path+".bak")
		if game: game.last_event="已恢复上次保存的备份"
	return game

static func _read(path:String):
	var f:=FileAccess.open(path,FileAccess.READ)
	if f==null or f.get_length()<100: return null
	var d=f.get_var(false)
	if not d is Dictionary or d.get("format") not in [1,2,3]: return null
	for key in ["land","seen","amount"]:
		if not d.get(key) is PackedByteArray or d[key].size()!=C.SIDE*C.SIDE: return null
	for key in ["ticks","heat","hungry","seed"]:
		if not d.get(key) is int: return null
	if not d.get("done") is bool or not d.get("sites") is Dictionary or not d.get("roads") is Dictionary: return null
	var legacy:bool=d.format<3
	if not d.get("stock") is Array or d.stock.size()!=(6 if legacy else C.ITEMS.size()): return null
	if not d.get("people") is Array: return null
	if not legacy:
		if not d.get("recruits") is int or d.recruits<0 or d.recruits>2: return null
		if not d.get("rescued") is bool or not d.get("comfort") is int or d.comfort<0: return null
	if d.people.size()!=6+(0 if legacy else d.recruits): return null
	for val in d.stock:
		if not val is int or val<0: return null
	var s=Game.new(d.seed)
	if not legacy:
		s.rescued=d.rescued
		s.recruits=d.recruits
		s.comfort_ticks=d.comfort
	if d.format>=2:
		if not d.get("plans") is Dictionary or not s.plans.restore(d.plans,legacy): return null
	for p in d.sites:
		var b=d.sites[p]
		if not p is Vector2i or not s.map.inside(p) or not b is Dictionary: return null
		if not b.get("kind") is int or b.kind==C.ROAD or not s.plans.is_open(b.kind): return null
		if not b.get("left") is int or b.left<0 or b.left>C.BUILD_TIME: return null
		var count:int=C.RECIPES.get(b.kind,[]).size()
		if legacy:
			b.enabled=1
			b.next=0
		if not b.get("enabled") is int or b.enabled<0 or b.enabled>=1<<maxi(1,count): return null
		if not b.get("next") is int or b.next<0 or b.next>=maxi(1,count): return null
		if b.left==0 and b.kind>C.DEPOT:
			if d.format==1: s.plans.record(b.kind)
			elif b.kind not in s.plans.completed: return null
	if not d.sites.has(C.HOME) or d.sites[C.HOME].kind!=C.FIRE: return null
	for w in d.people:
		if not w is Dictionary or not w.has_all(["pos","from","job","action","goal","wait","cargo","units","route","retry","note","moving"]): return null
		if not w.pos is Vector2i or not s.map.inside(w.pos) or not w.route is Array or not C.ACTIONS.has(w.action): return null
		if w.job!=C.NONE and not d.sites.has(w.job): return null
		if not w.cargo is int or w.cargo < -1 or w.cargo>=d.stock.size(): return null
		if legacy: w.recipe=0
		if not w.get("recipe") is int or w.recipe<0: return null
		if w.job!=C.NONE:
			var job:Dictionary=d.sites[w.job]
			if job.left!=0 or C.BUILDINGS[job.kind].slots==0: return null
			if w.action in ["fetch","work","return"] and w.recipe>=C.RECIPES[job.kind].size(): return null
		elif w.action in ["fetch","work","return"]: return null
	s.sites=d.sites
	if s.depots().is_empty(): return null
	s.people=d.people
	s.stock=d.stock
	while s.stock.size()<C.ITEMS.size(): s.stock.append(0)
	s.ticks=d.ticks
	s.heat=d.heat
	s.hungry=d.hungry
	s.restored=d.done
	s.map.land=d.land
	s.map.seen=d.seen
	s.map.amount=d.amount
	s.map.roads=d.roads
	if legacy:
		# Seed one pond on unoccupied grass in old villages.
		for x in range(25,40):
			var cell:=Vector2i(x,36)
			if s.map.tile(cell)==0 and not s.sites.has(cell) and not s.map.roads.has(cell) and not s.people.any(func(w):return w.pos==cell):
				s.map.put(cell,5)
				break
		s.check_orders()
	s.map.rebuild(s.sites)
	return s
