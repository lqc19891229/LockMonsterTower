extends RefCounted

const COLS = 5
const BUILD_COST = 3
const UPGRADE_COST = [5, 8]
const BASE_CAP = 10
const BASE_POP = 6
const FOOD = 5
const RESOURCES = ["木材", "野果", "粮食", "香火", "灵力"]
const ROWS = [["后山", "采集"], ["村落", "耕种"], ["工坊", "制香"], ["灵境", "聚灵"]]
const OPTIONS = [["伐木场", "果园"], ["田地", "仓库", "住房", "招妖幡"], ["制香坊"], ["聚灵阵"]]
# 区域基础行动与有人工作的配方。每份只有一种原料、一个产品。
const BASE = [
	[["", 0, "木材", 2], ["", 0, "野果", 1]],
	[["", 0, "粮食", 2]],
	[["野果", 2, "香火", 1]],
	[["香火", 1, "灵力", 2]]
]
const RECIPES = {
	"伐木场": ["", 0, "木材", 3],
	"果园": ["", 0, "野果", 3],
	"田地": ["", 0, "粮食", 3],
	"制香坊": ["野果", 2, "香火", 2],
	"聚灵阵": ["香火", 1, "灵力", 3]
}
const FIELD = [3, 5, 6]
const STORE = [10, 20, 40]
const BEDS = [2, 4, 6]
const PICKS = [2, 3, 3]
const SEALS = ["醒神", "开眼", "通灵", "显圣", "破塔"]
const COSTS = [10, 15, 20, 25, 30]
const VOICE = ["塔底传来微弱的鼾声……", "小的们，本王醒啦！", "看见了！是咱们的村子。", "再加把劲，锁链松了。", "只剩最后一层了！", "哈哈哈，本王回来了！"]
const YAO = ["野猪妖", "兔子精", "狸猫妖", "狐狸精", "黑熊精", "松鼠妖", "小鼠精", "白蛇精"]
const FUR = ["bd795b", "f5e4ce", "bb7f49", "ec7945", "765347", "d4914c", "93abb8", "85cca0"]
const JOB = ["伐木场", "田地", "制香坊", "聚灵阵", "伐木场", "果园", "制香坊", "聚灵阵"]
const HELPERS = {"仓库": 5, "住房": 1, "招妖幡": 3}
const BONUS = {"仓库": 5, "住房": 1, "招妖幡": 1}
const OPENING = {0: "伐木场", 1: "果园", 5: "田地", 10: "制香坊", 15: "聚灵阵"}

var stock = {"木材": 3, "野果": 0, "粮食": 0, "香火": 0, "灵力": 0}
var buildings = []
var tiers = []
# -1 表示无人。每只小妖有独立编号，允许多只同种小妖同时在场。
var slots = []
var kinds = [0, 1, 2, 3]
var hand = [0, 1, 2, 3]
var visitors = [4, 5, 6, 7]
var waiting = []
var candidates = []
var level = 0
var turns = 0
var message = "点手牌再点建筑入驻。去后山采果，或点村落空地建招妖幡。"
var last_row = -1
var active = []


func _init():
	for i in range(ROWS.size() * COLS):
		buildings.append(OPENING.get(i, ""))
		tiers.append(0)
		slots.append(-1)
	visitors.shuffle()


func won():
	return level == COSTS.size()


func job_row(kind):
	for row in OPTIONS.size():
		if JOB[kind] in OPTIONS[row]:
			return row
	return 0


func specialty(kind):
	var job = JOB[kind]
	var label = job + " · " + RECIPES[job][2] + " +1"
	for b in HELPERS:
		if HELPERS[b] == kind:
			return label + "  /  " + b
	return label


func worker_bonus(i):
	var b = buildings[i]
	if slots[i] < 0:
		return 0
	var kind = kinds[slots[i]]
	if b in RECIPES:
		return int(JOB[kind] == b)
	return BONUS[b] if HELPERS[b] == kind else 0


func capacity(b):
	var total = BASE_POP if b == "住房" else BASE_CAP
	for i in buildings.size():
		if buildings[i] == b:
			total += (BEDS if b == "住房" else STORE)[tiers[i]] + worker_bonus(i)
	return total


func pop_limit():
	return capacity("住房")


func store_limit():
	return capacity("仓库")


func capacity_error():
	if kinds.size() > pop_limit():
		return "变更后床位不足，先增建或升级住房。"
	var cap = store_limit()
	for k in stock:
		if k != "灵力" and stock[k] > cap:
			return "变更后%s超出仓容，先消耗物资或扩仓。" % k
	return ""


func describe(b, tier = 0, bonus = 0):
	match b:
		"仓库":
			return "每种物资上限 +%d" % (STORE[tier] + bonus)
		"住房":
			return "人口上限 +%d" % (BEDS[tier] + bonus)
		"招妖幡":
			return "%d 食物 · %d 选 1" % [FOOD, PICKS[tier] + bonus]
		"田地":
			return "粮食 +%d" % (FIELD[tier] + bonus)
	var p = RECIPES[b]
	return ("%d%s → " % [p[1], p[0]] if p[1] else "") + "%d%s" % [p[3] + bonus, p[2]]


func build(i, b):
	if won() or i < 0 or i >= slots.size() or b not in OPTIONS[i / COLS] or buildings[i] == b:
		return false
	if stock["木材"] < BUILD_COST:
		message = "木材不足，还缺 %d，先去后山采集。" % (BUILD_COST - stock["木材"])
		return false
	var old = buildings[i]
	var old_tier = tiers[i]
	buildings[i] = b
	tiers[i] = 0
	stock["木材"] -= BUILD_COST
	var error = capacity_error()
	if error:
		buildings[i] = old
		tiers[i] = old_tier
		stock["木材"] += BUILD_COST
		message = error
		return false
	message = (
		"已建%s。%s" % [b, "点招妖幡招募小妖。" if b == "招妖幡" else ("建成即生效。" if b in HELPERS else "派小妖入驻即可开工。")]
	)
	settle_waiting()
	return true


func upgrade(i):
	if won() or i < COLS or i >= COLS * 2 or not buildings[i] or tiers[i] >= 2:
		return false
	var cost = UPGRADE_COST[tiers[i]]
	if stock["木材"] < cost:
		message = "升级还缺 %d 木材，先去后山采集。" % (cost - stock["木材"])
		return false
	stock["木材"] -= cost
	tiers[i] += 1
	message = (
		"%s已升至 %d 级，%s。"
		% [buildings[i], tiers[i] + 1, describe(buildings[i], tiers[i], worker_bonus(i))]
	)
	settle_waiting()
	return true


func move_unit(id, target):
	if won() or id < 0 or id >= kinds.size() or target < -1 or target >= slots.size():
		return
	var source = slots.find(id)
	if source == target or (source == -1 and id not in hand):
		return
	if target >= 0 and not buildings[target]:
		message = "这里只是空地，先建一座建筑。"
		return
	var other = slots[target] if target >= 0 else -1
	# 先按换位后的总容量检查，避免交换相同加成时误判或丢失物资。
	if source >= 0:
		slots[source] = other
	if target >= 0:
		slots[target] = id
	var error = capacity_error()
	if error:
		if source >= 0:
			slots[source] = id
		if target >= 0:
			slots[target] = other
		message = error
		return
	if source < 0:
		hand.erase(id)
		if other >= 0:
			hand.append(other)
	var name = YAO[kinds[id]]
	if target < 0:
		hand.append(id)
		message = name + " 已回到手牌。"
	else:
		var b = buildings[target]
		message = "%s 已入住%s，%s。" % [name, b, describe(b, tiers[target], worker_bonus(target))]
		if b in HELPERS and not worker_bonus(target):
			message += "此处派驻%s才有额外加成。" % YAO[HELPERS[b]]
	settle_waiting()


func add_unit(kind):
	hand.append(kinds.size())
	kinds.append(kind)


func settle_waiting():
	while waiting and kinds.size() < pop_limit():
		var kind = waiting.pop_front()
		add_unit(kind)
		message += " %s 已入村。" % YAO[kind]


func recruitment_error(i):
	if won() or i < 0 or i >= slots.size() or buildings[i] != "招妖幡":
		return "需要先建招妖幡。"
	if kinds.size() >= pop_limit():
		return "人口已满，先建造或升级住房。"
	if stock["粮食"] + stock["野果"] < FOOD:
		return "需 5 份食物，可混用粮食和野果。"
	return ""


func offer(i):
	var error = recruitment_error(i)
	if error:
		message = error
		return []
	# 同一批候选保留到招募成功，取消后不可反复免费重抽。
	if candidates.is_empty():
		var ordinary = [0, 1, 2, 3]
		var rare = [4, 5, 6, 7]
		ordinary.shuffle()
		rare.shuffle()
		candidates = ordinary + rare
	var result = candidates.slice(0, PICKS[tiers[i]] + worker_bonus(i))
	if tiers[i] == 2:
		result[-1] = candidates[4]
	return result


func payment(fruit_first):
	var fruit = mini(FOOD, stock["野果"]) if fruit_first else maxi(0, FOOD - stock["粮食"])
	return {"野果": fruit, "粮食": FOOD - fruit}


func recruit(i, kind, fruit_first = false):
	if kind not in offer(i):
		return false
	var cost = payment(fruit_first)
	for k in cost:
		stock[k] -= cost[k]
	add_unit(kind)
	candidates.clear()
	message = "%s 加入村庄，消耗 %d 粮食、%d 野果。" % [YAO[kind], cost["粮食"], cost["野果"]]
	return true


# 不足以完整入库时按剩余仓位截断。已满的配方不扣原料。
func produce(inventory, p, bonus, cap):
	var product = p[2]
	if p[1] > 0 and inventory[p[0]] < p[1]:
		return false
	var amount = p[3] + bonus
	if product != "灵力":
		amount = mini(amount, cap - inventory[product])
	if amount <= 0:
		return false
	if p[1] > 0:
		inventory[p[0]] -= p[1]
	inventory[product] += amount
	return true


func simulate(row):
	var inventory = stock.duplicate()
	var fired = []
	var cap = store_limit()
	for p in BASE[row]:
		produce(inventory, p, 0, cap)
	for col in COLS:
		var i = row * COLS + col
		var b = buildings[i]
		if slots[i] < 0 or b not in RECIPES:
			continue
		var bonus = worker_bonus(i)
		if b == "田地":
			bonus += FIELD[tiers[i]] - FIELD[0]
		if produce(inventory, RECIPES[b], bonus, cap):
			fired.append(col)
	var delta = []
	for key in inventory:
		var n = inventory[key] - stock[key]
		if n != 0:
			delta.append(key + " %+d" % n)
	var summary = "  ".join(delta)
	if not delta:
		var p = BASE[row][0]
		summary = "仓容已满" if p[2] != "灵力" and stock[p[2]] >= cap else "需要 %d %s" % [p[1], p[0]]
	return {"stock": inventory, "active": fired, "label": summary, "possible": not delta.is_empty()}


func act(row):
	if won():
		return
	var result = simulate(row)
	if not result.possible:
		message = result.label + "，本次未消耗行动。"
		return
	stock = result.stock
	active = result.active
	last_row = row
	turns += 1
	message = "%s  ·  %s    |    %d 座建筑开工" % [ROWS[row][1], result.label, active.size()]


func unseal():
	if won():
		return
	if stock["灵力"] < COSTS[level]:
		message = "还差 %d 灵力。后山采果，工坊制香，再去灵境聚灵。" % (COSTS[level] - stock["灵力"])
		return
	stock["灵力"] -= COSTS[level]
	level += 1
	if won():
		message = "五层封印尽解！共行动 %d 次，大王回家了。" % turns
	else:
		waiting.append(visitors.pop_back())
		message = "解开「%s」！" % SEALS[level - 1]
		settle_waiting()
		if waiting:
			message += "新伙伴在村口等候，扩建住房即可接引。"
