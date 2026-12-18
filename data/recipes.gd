extends RefCounted
# 配方名也是稳定的策略键。inputs 内的原料须同时满足，替代路线各占一项。
# 使用 GDScript 常量，让导出的游戏随 preload 一并打包配置。
const BOOK = {
	"拾柴": {"inputs": {}, "product": "木材", "amount": 2},
	"拾果": {"inputs": {}, "product": "野果", "amount": 1},
	"耕种": {"inputs": {}, "product": "粮食", "amount": 2},
	"简易炊饭": {"inputs": {"粮食": 3, "木材": 1}, "product": "熟食", "amount": 3},
	"伐木": {"inputs": {}, "product": "木材", "levels": [3, 4, 5]},
	"采果": {"inputs": {}, "product": "野果", "levels": [3, 4, 5]},
	"采石": {"inputs": {}, "product": "石材", "levels": [2, 3, 4]},
	"采药": {"inputs": {}, "product": "灵草", "levels": [2, 3, 4]},
	"种粮": {"inputs": {}, "product": "粮食", "levels": [3, 5, 6]},
	"灵草饭": {"inputs": {"粮食": 2, "灵草": 1, "木材": 1}, "product": "熟食", "levels": [7, 8, 9]},
	"炊饭": {"inputs": {"粮食": 3, "木材": 1}, "product": "熟食", "levels": [6, 7, 7]},
	"烤山果": {"inputs": {"野果": 3, "木材": 1}, "product": "熟食", "levels": [5, 6, 6]},
	"灵草酒": {"inputs": {"粮食": 2, "灵草": 1}, "product": "酒水", "levels": [3, 4, 5]},
	"果酒": {"inputs": {"野果": 3}, "product": "酒水", "levels": [2, 3, 3]},
	"米酒": {"inputs": {"粮食": 3}, "product": "酒水", "levels": [2, 3, 3]},
	"山果供奉": {"inputs": {"野果": 4}, "product": "灵力", "levels": [2, 3, 4]},
	"五谷供奉": {"inputs": {"粮食": 4}, "product": "灵力", "levels": [2, 3, 4]},
	"灵草供奉": {"inputs": {"灵草": 3}, "product": "灵力", "levels": [3, 4, 5]},
	"美食供奉": {"inputs": {"熟食": 3}, "product": "灵力", "levels": [4, 5, 6]},
	"美酒供奉": {"inputs": {"酒水": 2}, "product": "灵力", "levels": [5, 6, 7]},
	"酒肉供奉": {"inputs": {"熟食": 2, "酒水": 1}, "product": "灵力", "levels": [7, 9, 11]},
	"丰盛供奉": {"inputs": {"熟食": 3, "酒水": 2, "野果": 2}, "product": "灵力", "levels": [12, 15, 18]}
}
# 三级时只替换这四条配方的原料，区域基础行动始终按一级结算。
const MAX_INPUTS = {
	"炊饭": {"粮食": 2, "木材": 1},
	"烤山果": {"野果": 2, "木材": 1},
	"果酒": {"野果": 2},
	"米酒": {"粮食": 2}
}
const BASIC = [["拾柴", "拾果"], ["耕种"], ["简易炊饭"], ["山果供奉"]]
const BUILDINGS = {
	"伐木场": ["伐木"],
	"果园": ["采果"],
	"采石场": ["采石"],
	"采药棚": ["采药"],
	"田地": ["种粮"],
	"厨房": ["灵草饭", "炊饭", "烤山果"],
	"酿酒坊": ["灵草酒", "果酒", "米酒"],
	"祭坛": ["丰盛供奉", "酒肉供奉", "美酒供奉", "美食供奉", "灵草供奉", "山果供奉", "五谷供奉"]
}


static func inputs(key, tier = 0):
	if tier == 2 and key in MAX_INPUTS:
		return MAX_INPUTS[key]
	return BOOK[key].inputs


static func amount(key, tier = 0, bonus = 0):
	var recipe = BOOK[key]
	return (recipe.levels[tier] if recipe.has("levels") else recipe.amount) + bonus


static func label(key, tier = 0, bonus = 0):
	var recipe = BOOK[key]
	var parts = []
	var cost = inputs(key, tier)
	for k in cost:
		parts.append("%d%s" % [cost[k], k])
	var prefix = " + ".join(parts) + " → " if parts else ""
	return prefix + "%d%s" % [amount(key, tier, bonus), recipe.product]
