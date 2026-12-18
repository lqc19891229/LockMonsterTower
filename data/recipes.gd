extends RefCounted
# 配方名也是稳定的策略键。inputs 内的原料须同时满足，替代路线各占一项。
# 使用 GDScript 常量，让导出的游戏随 preload 一并打包配置。
const BOOK = {
	"拾柴": {"inputs": {}, "product": "木材", "amount": 2},
	"拾果": {"inputs": {}, "product": "野果", "amount": 1},
	"耕种": {"inputs": {}, "product": "粮食", "amount": 2},
	"简易制香": {"inputs": {"野果": 2}, "product": "香火", "amount": 1},
	"简易聚灵": {"inputs": {"香火": 1}, "product": "灵力", "amount": 2},
	"伐木": {"inputs": {}, "product": "木材", "amount": 3},
	"采果": {"inputs": {}, "product": "野果", "amount": 3},
	"种粮": {"inputs": {}, "product": "粮食", "amount": 3, "levels": [3, 5, 6]},
	"果香": {"inputs": {"野果": 2}, "product": "香火", "amount": 2},
	"木香": {"inputs": {"木材": 3}, "product": "香火", "amount": 2},
	"谷香": {"inputs": {"粮食": 3}, "product": "香火", "amount": 2},
	"焚香聚灵": {"inputs": {"香火": 1}, "product": "灵力", "amount": 3},
	"献果聚灵": {"inputs": {"野果": 4}, "product": "灵力", "amount": 2},
	"献谷聚灵": {"inputs": {"粮食": 4}, "product": "灵力", "amount": 2}
}
const BASIC = [["拾柴", "拾果"], ["耕种"], ["简易制香"], ["简易聚灵"]]
const BUILDINGS = {
	"伐木场": ["伐木"],
	"果园": ["采果"],
	"田地": ["种粮"],
	"制香坊": ["果香", "木香", "谷香"],
	"聚灵阵": ["焚香聚灵", "献果聚灵", "献谷聚灵"]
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
