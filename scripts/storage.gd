extends RefCounted
const C=preload("res://scripts/catalog.gd")
const Game=preload("res://scripts/village.gd")
const SLOT="user://mountain_01.save"

static func write(s,path:String=SLOT) -> bool:
	var f:=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not f: return false
	f.store_var({"format":1,"seed":s.map.seed_value,"seen":s.map.seen,"land":s.map.land,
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
	if not d is Dictionary or d.get("format")!=1: return null
	for key in ["land","seen","amount"]:
		if not d.get(key) is PackedByteArray or d[key].size()!=C.SIDE*C.SIDE: return null
	for key in ["ticks","heat","hungry","seed"]:
		if not d.get(key) is int: return null
	if not d.get("done") is bool or not d.get("sites") is Dictionary or not d.get("roads") is Dictionary: return null
	if not d.get("stock") is Array or d.stock.size()!=6 or not d.get("people") is Array or d.people.size()!=6: return null
	for val in d.stock:
		if not val is int or val<0: return null
	var s=Game.new(d.seed)
	for p in d.sites:
		var b=d.sites[p]
		if not p is Vector2i or not s.map.inside(p) or not b is Dictionary: return null
		if not b.get("kind") is int or b.kind<0 or b.kind>=C.ROAD or not b.get("left") is int: return null
	if not d.sites.has(C.HOME) or d.sites[C.HOME].kind!=C.FIRE: return null
	for w in d.people:
		if not w is Dictionary or not w.has_all(["pos","from","job","action","goal","wait","cargo","units","route","retry","note","moving"]): return null
		if not w.pos is Vector2i or not s.map.inside(w.pos) or not w.route is Array or not C.ACTIONS.has(w.action): return null
		if w.job!=C.NONE and not d.sites.has(w.job): return null
		if w.cargo < -1 or w.cargo>=6: return null
	s.sites=d.sites
	if s.depots().is_empty(): return null
	s.people=d.people
	s.stock=d.stock
	s.ticks=d.ticks
	s.heat=d.heat
	s.hungry=d.hungry
	s.restored=d.done
	s.map.land=d.land
	s.map.seen=d.seen
	s.map.amount=d.amount
	s.map.roads=d.roads
	s.map.rebuild(s.sites)
	return s
