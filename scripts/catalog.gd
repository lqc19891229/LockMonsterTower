extends RefCounted
## 放置原型配置：资源、妖种、建筑、科技、妖王复苏。没有战斗依赖。
const RESOURCE_IDS = ["spirit", "crystal", "food"]
const RESOURCE_NAMES = {"spirit":"灵气", "crystal":"妖晶", "food":"血食"}
const SPECIES = [
	{"id":"bear", "name":"黑熊精", "glyph":"熊", "job":"crystal", "color":"967b61", "trait":"力气大，挖矿效率 +50%"},
	{"id":"boar", "name":"野猪精", "glyph":"猪", "job":"food", "color":"d69b8a", "trait":"干活卖力，采食效率 +50%"},
	{"id":"carp", "name":"鲤鱼精", "glyph":"鲤", "job":"spirit", "color":"dda06d", "trait":"亲近灵脉，采灵效率 +50%"},
	{"id":"spider", "name":"蜘蛛精", "glyph":"蛛", "job":"", "color":"a7a0cb", "trait":"心灵手巧，所有采集效率 +15%"}
]
const BUILDINGS = [
	{"id":"spirit", "name":"聚灵阵", "job":"采灵", "desc":"采集灵气，供养妖王与研究妖术", "rate":12.0, "cost":{"crystal":14, "spirit":7}, "color":"83a69c"},
	{"id":"crystal", "name":"灵石矿", "job":"挖矿", "desc":"开采妖晶，升级建筑与研究", "rate":10.0, "cost":{"crystal":12, "food":8}, "color":"c3a277"},
	{"id":"food", "name":"百草田", "job":"采食", "desc":"种植山野灵草，招募与供奉", "rate":14.0, "cost":{"crystal":10, "spirit":8}, "color":"aeb97d"},
	{"id":"storage", "name":"山货仓", "job":"", "desc":"扩大三种资源的储存上限", "rate":0.0, "cost":{"crystal":18, "food":10}, "color":"b79a77"},
	{"id":"housing", "name":"小妖居", "job":"", "desc":"每升一级多容纳 3 名小妖", "rate":0.0, "cost":{"crystal":18, "food":12}, "color":"c49379"}
]
const TECHS = [
	{"id":"spirit_flow", "floor":"一层 · 聚灵殿", "name":"灵脉导引", "desc":"聚灵阵产量 +25%，解锁第一次供奉", "cost":{"spirit":20, "crystal":10}, "duration":20.0, "requires":[]},
	{"id":"ore_tools", "floor":"二层 · 炼器坊", "name":"灵镐炼制", "desc":"灵石矿产量 +25%", "cost":{"spirit":15, "crystal":15}, "duration":25.0, "requires":[]},
	{"id":"herbalism", "floor":"三层 · 百草堂", "name":"百草辨识", "desc":"百草田产量 +25%", "cost":{"spirit":10, "food":10}, "duration":20.0, "requires":[]},
	{"id":"logistics", "floor":"四层 · 营造殿", "name":"搬运诀", "desc":"全部采集产量 +20%，解锁第二次供奉", "cost":{"spirit":25, "crystal":20}, "duration":30.0, "requires":["ore_tools", "herbalism"]},
	{"id":"seal_lore", "floor":"五层 · 藏经阁", "name":"破封古籍", "desc":"解锁第三次供奉，查明封印的秘密", "cost":{"spirit":50, "crystal":35, "food":25}, "duration":45.0, "requires":["spirit_flow", "logistics"]}
]
const STAGES = ["沉眠", "苏醒", "凝聚妖丹", "封印松动"]
const PROGRESS = [0, 30, 65, 100]
const OFFERINGS = [
	{"requires":"spirit_flow", "cost":{"spirit":25,"food":15}},
	{"requires":"logistics", "cost":{"spirit":60,"crystal":35,"food":30}},
	{"requires":"seal_lore", "cost":{"spirit":100,"crystal":60,"food":50}}
]
const MAX_LEVEL = 5
const OFFLINE_LIMIT = 8 * 60 * 60
const VERSION = 1
static func _find(items: Array, id: String) -> Dictionary:
	for item in items:
		if item.id==id:
			return item
	return {}

static func species(id: String) -> Dictionary:
	return _find(SPECIES,id)

static func building(id: String) -> Dictionary:
	return _find(BUILDINGS,id)

static func tech(id: String) -> Dictionary:
	return _find(TECHS,id)

static func tech_name(id: String) -> String:
	return String(tech(id).get("name",id))

static func cost_text(cost: Dictionary) -> String:
	var parts: PackedStringArray=[]
	for key in RESOURCE_IDS:
		if cost.has(key):
			parts.append("%s %d" % [RESOURCE_NAMES[key],cost[key]])
	return "  ·  ".join(parts)
