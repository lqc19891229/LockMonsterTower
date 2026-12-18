extends RefCounted
# 配方名也是稳定的策略键。inputs 内的原料须同时满足，替代路线各占一项。
# 使用 GDScript 常量，让导出的游戏随 preload 一并打包配置。
const BOOK = {
	"拾柴": {"inputs": {}, "product": "木材", "amount": 2},
	"拾果": {"inputs": {}, "product": "野果", "amount": 1},
	"耕种": {"inputs": {}, "product": "粮食", "amount": 2},
	"简易炊饭": {"inputs": {"粮食": 3, "木材": 1}, "product": "熟食", "amount": 3},
	"伐木": {"inputs": {}, "product": "木材", "amount": 3},
	"采果": {"inputs": {}, "product": "野果", "amount": 3},
	"采石": {"inputs": {}, "product": "石材", "amount": 2},
	"采药": {"inputs": {}, "product": "灵草", "amount": 2},
	"种粮": {"inputs": {}, "product": "粮食", "amount": 3, "levels": [3, 5, 6]},
	"灵草饭": {"inputs": {"粮食": 2, "灵草": 1, "木材": 1}, "product": "熟食", "amount": 7},
	"炊饭": {"inputs": {"粮食": 3, "木材": 1}, "product": "熟食", "amount": 6},
	"烤山果": {"inputs": {"野果": 3, "木材": 1}, "product": "熟食", "amount": 5},
	"灵草酒": {"inputs": {"粮食": 2, "灵草": 1}, "product": "酒水", "amount": 3},
	"果酒": {"inputs": {"野果": 3}, "product": "酒水", "amount": 2},
	"米酒": {"inputs": {"粮食": 3}, "product": "酒水", "amount": 2},
	"山果供奉": {"inputs": {"野果": 4}, "product": "灵力", "amount": 2},
	"五谷供奉": {"inputs": {"粮食": 4}, "product": "灵力", "amount": 2},
	"灵草供奉": {"inputs": {"灵草": 3}, "product": "灵力", "amount": 3},
	"美食供奉": {"inputs": {"熟食": 3}, "product": "灵力", "amount": 4},
	"美酒供奉": {"inputs": {"酒水": 2}, "product": "灵力", "amount": 5},
	"酒肉供奉": {"inputs": {"熟食": 2, "酒水": 1}, "product": "灵力", "amount": 7},
	"丰盛供奉": {"inputs": {"熟食": 3, "酒水": 2, "野果": 2}, "product": "灵力", "amount": 12}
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


static func amount(key, tier = 0, bonus = 0):
	var recipe = BOOK[key]
	return (recipe.levels[tier] if recipe.has("levels") else recipe.amount) + bonus


static func label(key, tier = 0, bonus = 0):
	var recipe = BOOK[key]
	var parts = []
	for k in recipe.inputs:
		parts.append("%d%s" % [recipe.inputs[k], k])
	var prefix = " + ".join(parts) + " → " if parts else ""
	return prefix + "%d%s" % [amount(key, tier, bonus), recipe.product]
