extends RefCounted
const C=preload("res://scripts/catalog.gd")
const MILESTONES := [0,2,4]
const GROUPS := [
	[C.FORESTER,C.QUARRY,C.FORAGER],
	[C.JOINERY,C.BRICKWORKS,C.CHARCOAL],
	[C.MUSHROOM,C.LODGE]
]
const LABELS := ["山林采集","工坊加工","村落民生"]
var learned:=[]
var completed:=[]
var offer:=[]
var village_seed:int

func _init(map_seed:int) -> void:
	village_seed=map_seed
	_draw()

func available() -> int:
	var count:=0
	for threshold in MILESTONES:
		if completed.size()>=threshold: count+=1
	return count-learned.size()

func is_open(kind:int) -> bool:
	return (kind>=C.FIRE and kind<=C.ROAD) or kind in learned

func record(kind:int) -> bool:
	# The starting altar and warehouse, roads and duplicate rebuilds never count.
	if kind<=C.DEPOT or kind==C.ROAD or kind in completed: return false
	completed.append(kind)
	if completed.size() not in MILESTONES: return false
	if offer.is_empty(): _draw()
	return true

func choose(kind:int) -> bool:
	if available()<=0 or kind not in offer: return false
	learned.append(kind)
	_draw()
	return true

func _draw() -> void:
	offer.clear()
	if available()<=0: return
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector2i(village_seed,learned.size()))
	var remaining:=[]
	# Draw across categories first. Fill a depleted category from the other pools.
	for group in GROUPS:
		var pool:Array=group.filter(func(k):return k not in learned)
		if not pool.is_empty(): offer.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))
		remaining.append_array(pool)
	while offer.size()<3:
		offer.append(remaining.pop_at(rng.randi_range(0,remaining.size()-1)))

func snapshot() -> Dictionary:
	return {"learned":learned,"completed":completed,"offer":offer}

func restore(data:Dictionary) -> bool:
	for key in ["learned","completed","offer"]:
		if not data.get(key) is Array: return false
		var seen:=[]
		for k in data[key]:
			if not k is int or k<=C.DEPOT or k==C.ROAD or k>=C.BUILDINGS.size() or k in seen: return false
			if key!="completed" and k<=C.ROAD: return false
			seen.append(k)
	learned=data.learned
	completed=data.completed
	offer=data.offer
	if available()<0 or offer.size()!=(3 if available()>0 else 0): return false
	for k in offer:
		if k in learned: return false
	for k in completed:
		if not is_open(k): return false
	return true
