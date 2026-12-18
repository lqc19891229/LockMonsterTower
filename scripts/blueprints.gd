extends RefCounted
const C=preload("res://scripts/catalog.gd")
const MILESTONES := [0,0,1,2,3,5,7,9]
const GROUPS := [
	[C.FORESTER,C.QUARRY,C.FORAGER,C.HERBAL,C.HUNTER,C.FISHERY],
	[C.JOINERY,C.BRICKWORKS,C.CHARCOAL,C.WEAVER,C.SMITH],
	[C.MUSHROOM,C.PADDY,C.ORCHARD,C.KITCHEN,C.BREW,C.LODGE],
	[C.TAVERN,C.SPRING,C.STAGE,C.TEMPLE],
	[C.CIRCLE,C.ALCHEMY,C.LAPIDARY,C.BANNER]
]
const LABELS := ["山林采集","工坊加工","食宿供给","村落服务","妖术灵能"]
const ORDERS := ["建成两种建筑","建成四种建筑","建成六种建筑","备齐全村床位","发现 300 格地形","发现 330 格地形",
	"仓内存有 8 木板","仓内存有 6 砖块","仓内存有 4 炭火","暖饱全村满一分钟","接通灵脉","积累 6 欢悦","积累 12 灵能"]
const BOONS := ["林间秘径","点石成金","余烬不息","五谷丰登","匠心独运","聚气成灵"]
const EFFECTS := ["每批木材额外产出 2","每批石料额外产出 2","燃料燃烧时间延长一半","每批可食用产物额外产出 2","每批木板、砖块多产 1","每次献祭额外获得 2 灵能"]
var learned:=[]
var completed:=[]
var marks:=[]
var offer:=[]
var rerolls:=0
var blessings:=[]
var village_seed:int

func _init(map_seed:int) -> void:
	village_seed=map_seed
	_draw()

func fame() -> int:
	return mini(10,marks.size())

func available() -> int:
	var count:=0
	for threshold in MILESTONES:
		if fame()>=threshold: count+=1
	return count-learned.size()

func is_open(kind:int) -> bool:
	return (kind>=C.FIRE and kind<=C.ROAD) or kind in learned or (kind==C.SEAL and fame()==10)

func earn(id:int) -> bool:
	if id in marks or id<0 or id>=ORDERS.size(): return false
	marks.append(id)
	if offer.is_empty(): _draw()
	return true

func record(kind:int) -> void:
	if kind<=C.DEPOT or kind==C.ROAD or kind in completed: return
	completed.append(kind)
	for i in 3:
		if completed.size()>=(i+1)*2: earn(i)

func choose(kind:int) -> bool:
	if available()<=0 or kind not in offer: return false
	learned.append(kind)
	rerolls=0
	_draw()
	return true

func advanced() -> bool:
	return learned.size()>=6

func refresh() -> bool:
	if offer.is_empty() or rerolls>0: return false
	rerolls=1
	_draw(offer.duplicate())
	return true

func _draw(exclude:Array=[]) -> void:
	offer.clear()
	if available()<=0: return
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector3i(village_seed,learned.size(),rerolls))
	var pool:=[]
	# Early picks cover gathering, industry and food. Late picks favor services and magic.
	var groups:=[0,1,2]
	if advanced():
		groups=[3,4]
	elif learned.size()>=2 and learned.filter(func(k):return k in GROUPS[3]).size()<1:
		# Keep enough late buildings for two advanced choices with full rerolls.
		groups.append(3)
	for i in groups:
		var options:Array=GROUPS[i].filter(func(k):return k not in learned and k not in exclude)
		if not options.is_empty(): pool.append(options)
	while offer.size()<3:
		if pool.is_empty():
			var reserve:=[]
			for group in [GROUPS[1],GROUPS[2]]:
				reserve.append_array(group.filter(func(k):return k not in learned and k not in exclude and k not in offer))
			pool.append(reserve)
		var index:int=0 if learned.size()<2 else rng.randi_range(0,pool.size()-1)
		var options:Array=pool[index]
		offer.append(options.pop_at(rng.randi_range(0,options.size()-1)))
		if options.is_empty() or learned.size()<2: pool.remove_at(index)

func blessing_offer() -> Array:
	if blessings.size()>=2 or fame()<[3,7][blessings.size()]: return []
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector3i(village_seed,blessings.size(),42))
	var pool:=range(BOONS.size()).filter(func(i):return i not in blessings)
	var result:=[]
	for i in 3: result.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))
	return result

func bless(id:int) -> bool:
	if id not in blessing_offer(): return false
	blessings.append(id)
	return true

func snapshot() -> Dictionary:
	return {"learned":learned,"completed":completed,"offer":offer,"marks":marks,"rerolls":rerolls,"blessings":blessings}

func _valid(values,low:int,high:int) -> bool:
	if not values is Array: return false
	var seen:=[]
	for v in values:
		if not v is int or v<low or v>=high or v in seen: return false
		seen.append(v)
	return true

func restore(data:Dictionary,legacy:bool=false) -> bool:
	var limit:=C.LODGE+1 if legacy else C.SEAL
	for key in ["learned","offer"]:
		if not _valid(data.get(key),C.ROAD+1,limit): return false
	if not _valid(data.get("completed"),C.HUT,C.BUILDINGS.size()): return false
	learned=data.learned
	offer=data.offer
	if legacy:
		for k in data.completed: record(k)
		if offer.is_empty(): _draw()
	else:
		if not _valid(data.get("marks"),0,ORDERS.size()) or not _valid(data.get("blessings"),0,BOONS.size()): return false
		if not data.get("rerolls") is int or data.rerolls not in [0,1]: return false
		marks=data.marks
		rerolls=data.rerolls
		blessings=data.blessings
		completed=data.completed
		if blessings.size()>int(fame()>=3)+int(fame()>=7): return false
	if available()<0 or offer.size()!=(3 if available()>0 else 0): return false
	for k in offer:
		if k in learned: return false
	for k in completed:
		if k==C.ROAD or not is_open(k): return false
	return true
