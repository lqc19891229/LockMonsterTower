extends RefCounted
## 妖王复苏战役：资源、建筑、功法与破封仪式；不依赖界面或随机数。
const STAGES = ["沉眠", "苏醒", "凝聚妖丹", "封印松动"]
const PROGRESS = [0, 30, 65, 100]
const KING_HP = [180, 220, 260, 300]
const KING_ATK = [14, 20, 26, 32]
const OFFERINGS = [
	{"qi":20, "crystal":4, "soul":0, "relic":0},
	{"qi":30, "crystal":6, "soul":3, "relic":1},
	{"qi":40, "crystal":8, "soul":6, "relic":2}
]
const BUILDINGS = [
	{"id":"spring", "name":"聚灵阵", "output":"灵气", "rate":4},
	{"id":"mine", "name":"灵石矿洞", "output":"妖晶", "rate":3},
	{"id":"hunt", "name":"狩猎场", "output":"血食", "rate":3}
]
const PATHS = [
	{"id":"body", "name":"不灭妖身", "effect":"每波前排获得 2×复苏阶护甲"},
	{"id":"soul", "name":"万魂归宗", "effect":"每次击杀额外获得 1 魂魄；聚魂台前排恢复生命"},
	{"id":"blood", "name":"血煞魔功", "effect":"全体驻守小妖攻击 +复苏阶"},
	{"id":"magic", "name":"通天妖术", "effect":"山门敌人每波受 2×复苏阶伤害；无视护甲"}
]
const MAX_BUILDING = 3
const RECRUIT_FOOD = 2
const SPELL_COST = 8
var enabled := false
var stage := 0
var crystal := 6
var food := 6
var soul := 0
var relic := 0
var buildings := {"spring":1, "mine":1, "hunt":1}
var path := ""
var spell_queued := false
var ritual := false

func reset(active: bool) -> void:
	enabled = active
	stage = 0
	crystal = 6
	food = 6
	soul = 0
	relic = 0
	buildings = {"spring":1, "mine":1, "hunt":1}
	path = ""
	spell_queued = false
	ritual = false

func copy_state():
	var copy = get_script().new()
	copy.enabled = enabled
	copy.stage = stage
	copy.crystal = crystal
	copy.food = food
	copy.soul = soul
	copy.relic = relic
	copy.buildings = buildings.duplicate()
	copy.path = path
	copy.spell_queued = spell_queued
	copy.ritual = ritual
	return copy

func production(id: String) -> int:
	for building in BUILDINGS:
		if building.id == id:
			return building.rate * int(buildings[id])
	return 0

func collect() -> int:
	crystal += production("mine")
	food = mini(30, food + production("hunt"))
	return production("spring")

func upgrade_cost(id: String) -> int:
	return int(buildings.get(id, MAX_BUILDING)) * 5

func can_upgrade(id: String) -> bool:
	return enabled and not ritual and buildings.has(id) and buildings[id] < MAX_BUILDING and crystal >= upgrade_cost(id)

func upgrade(id: String) -> bool:
	if not can_upgrade(id):
		return false
	crystal -= upgrade_cost(id)
	buildings[id] += 1
	return true

func can_offer(qi: int) -> bool:
	if not enabled or ritual or stage >= OFFERINGS.size():
		return false
	var cost: Dictionary = OFFERINGS[stage]
	return qi >= cost.qi and crystal >= cost.crystal and soul >= cost.soul and relic >= cost.relic

## 返回已支付灵气；失败返回 -1，所有资源保持不变。
func offer(qi: int) -> int:
	if not can_offer(qi):
		return -1
	var cost: Dictionary = OFFERINGS[stage]
	crystal -= cost.crystal
	soul -= cost.soul
	relic -= cost.relic
	stage += 1
	return cost.qi

func can_choose_path(id: String) -> bool:
	if not enabled or stage < 1 or not path.is_empty() or ritual:
		return false
	for option in PATHS:
		if option.id == id:
			return true
	return false

func on_kill(elite: bool) -> void:
	if not enabled:
		return
	soul += (2 if elite else 1) + (1 if path == "soul" else 0)
	crystal += 2 if elite else 1

func snapshot() -> Dictionary:
	return {"stage":stage, "crystal":crystal, "food":food, "soul":soul, "relic":relic, "ritual":ritual, "path":path}
