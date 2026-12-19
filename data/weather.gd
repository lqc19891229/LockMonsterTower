extends RefCounted

# 每季依次列出两种有利天气和一种不利天气。普通天气四季通用。
const POOLS = [
	["春雨绵绵", "百花齐放", "山间迷雾"],
	["雨水充沛", "草木繁茂", "烈日炎炎"],
	["五谷丰登", "秋高气爽", "蝗灾"],
	["暖冬", "灵气涌动", "暴雪"]
]
# 每批只修正主产物，篝火单独按月计算。
const RULES = {
	"普通天气": {"effect": "无额外影响"},
	"春雨绵绵": {"effect": "稻田 +1", "output": {"稻田": 1}},
	"百花齐放": {"effect": "采药棚、果园 +1", "output": {"采药棚": 1, "果园": 1}},
	"山间迷雾": {"effect": "采石场 −1", "output": {"采石场": -1}},
	"雨水充沛": {"effect": "稻田、果园 +1", "output": {"稻田": 1, "果园": 1}},
	"草木繁茂": {"effect": "伐木场 +1", "output": {"伐木场": 1}},
	"烈日炎炎": {"effect": "稻田 −1", "output": {"稻田": -1}},
	"五谷丰登": {"effect": "稻田 +2", "output": {"稻田": 2}},
	"秋高气爽": {"effect": "所有工坊 +1", "output": {
		"厨房": 1, "酿酒坊": 1, "锯木坊": 1, "石匠坊": 1, "木器坊": 1
	}},
	"蝗灾": {"effect": "稻田、果园 −1", "output": {"稻田": -1, "果园": -1}},
	"暖冬": {"fuel": -1},
	"灵气涌动": {"effect": "祭坛灵力 +1", "output": {"祭坛": 1}},
	"暴雪": {"fuel": 2}
}


# 200 个等概率区间，普通 40%，有利各 17.5%，不利 25%。
static func pick(season, roll):
	if roll < 80:
		return "普通天气"
	return POOLS[season][0 if roll < 115 else (1 if roll < 150 else 2)]


# 按整局种子和从开局起的季序取样，预览、招募和重绘不会改变预报。
static func forecast(map_seed, index, season, base_fuel):
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(["weather", map_seed, index])
	var name = pick(season, rng.randi_range(0, 199))
	var rule = RULES[name]
	var fuel = base_fuel + rule.get("fuel", 0)
	return {
		"name": name, "season": season, "fuel": fuel,
		"effect": rule.get("effect", "篝火每月 %d 木" % fuel),
		"output": rule.get("output", {}),
		"adverse": name == POOLS[season][2]
	}
