extends RefCounted
const Recipes = preload("res://data/recipes.gd")

# 一座建筑一种产品。0 表示不设生产目标，最低保留量默认为 0。
var reserve = {}
var targets = {}
var plans = []

const FOODS = ["熟食", "野果", "粮食"]
const COLD_INTERVAL = 5
var edible = {"熟食": true, "野果": true, "粮食": true}
var protect_meals = true
# 开工前检查库存，独立于配方扣款后的最低保留量。
var stop_below = {"粮食": 0, "木材": 0}
# 上回合短缺只影响这回合的工坊与灵境。后山保持原产量以便恢复。
var penalty = 0


func _init(resources, buildings):
	for key in resources:
		reserve[key] = 0
		targets[key] = 0
	for b in buildings:
		plans.append(new_plan(b))


static func new_plan(b):
	if b not in Recipes.BUILDINGS:
		return {}
	return {
		"order": Recipes.available(b, 0),
		"disabled": [],
		"fixed": "",
		"paused": false,
		"limit": 0
	}


func toggle(i, key):
	var plan = plans[i]
	if key not in plan.order:
		return
	if key in plan.disabled:
		plan.disabled.erase(key)
	else:
		plan.disabled.append(key)
		if plan.fixed == key:
			plan.fixed = ""


func pin(i, key):
	var plan = plans[i]
	if key not in plan.order:
		return
	plan.disabled.erase(key)
	plan.fixed = "" if plan.fixed == key else key


func shift(i, key, direction):
	var order = plans[i].order
	var j = order.find(key)
	if j < 0 or j + direction < 0 or j + direction >= order.size():
		return
	order.remove_at(j)
	order.insert(j + direction, key)


func protected_spend(stock, cost):
	var warnings = []
	for key in cost:
		var left = stock[key] - cost[key]
		if left < 0:
			return ""
		if cost[key] > 0 and left < reserve[key]:
			warnings.append("%s余 %d，保留 %d" % [key, left, reserve[key]])
	return "   /   ".join(warnings)


func meal_count(stock, cost):
	var count = 0
	for food in FOODS:
		if edible[food]:
			count += stock[food] - cost.get(food, 0)
	return count


# 纯计算。只以传入的临时库存为准，试算失败不会预扣任何材料。
func inspect_batch(stock, key, tier, bonus, cap, limit, mouths):
	var r = Recipes.BOOK[key]
	var product = r.product
	var cost = Recipes.inputs(key, tier)
	if product == "贡品" and stock["粮食"] < stop_below["粮食"]:
		return {"reason": "粮食低于%d" % stop_below["粮食"]}
	if product in ["熟食", "酒水"] and stock["木材"] < stop_below["木材"]:
		return {"reason": "木材低于%d" % stop_below["木材"]}
	var amount = Recipes.amount(key, tier, bonus)
	if cost:
		amount = maxi(1, amount - penalty)
	var target = targets[product]
	if limit > 0 and (target == 0 or limit < target):
		target = limit
	var room = amount
	if target > 0:
		room = mini(room, target - stock[product])
		if room <= 0:
			return {"reason": "已达目标"}
		if cost and room < amount:
			return {"reason": "超出目标"}
	if product != "灵力":
		room = mini(room, cap - stock[product])
		if room <= 0:
			return {"reason": "仓库已满"}
		if cost and room < amount:
			return {"reason": "仓容不足"}
	for k in cost:
		if stock[k] < cost[k]:
			return {"reason": "缺%d%s" % [cost[k] - stock[k], k]}
		if stock[k] - cost[k] < reserve[k]:
			return {"reason": "保留" + k}
	if product == "贡品" and protect_meals:
		var available = meal_count(stock, {})
		if meal_count(stock, cost) < mini(available, mouths):
			return {"reason": "优先留饭"}
	return {"reason": "", "amount": room, "cost": cost}


func apply_batch(stock, key, batch):
	# 直接扣除本批次在检查仓容、保留量时用过的原料。
	for k in batch.cost:
		stock[k] -= batch.cost[k]
	stock[Recipes.BOOK[key].product] += batch.amount


# 每个生产建筑每次只做一批。为面板同时计算所有路线的阻塞原因。
func plan_step(stock, i, tier, bonus, cap, staffed, mouths):
	var plan = plans[i]
	var step = {"key": "", "amount": 0, "status": "", "reasons": {}}
	if plan.paused:
		step.status = "已暂停"
	elif not staffed:
		step.status = "待入驻"
	var reason = ""
	for key in plan.order:
		var batch = inspect_batch(stock, key, tier, bonus, cap, plan.limit, mouths)
		var blocked = batch.reason
		if key in plan.disabled:
			blocked = "已禁用"
		elif plan.fixed and key != plan.fixed:
			blocked = "未指定"
		elif not step.status and not step.key:
			if not blocked:
				step.key = key
				step.amount = batch.amount
				step.cost = batch.cost
			elif not reason or blocked == "优先留饭":
				reason = blocked
		step.reasons[key] = blocked
	if not step.key and not step.status:
		step.status = reason if reason else "全部禁用"
	return step


# 无对应生产建筑时，只允许一只手牌小妖应急采集，优先补足重建伐木场的木材。
func emergency_resource(game):
	if "伐木场" not in game.buildings and game.stock["木材"] < game.BUILD_COST:
		return "木材"
	if "果园" not in game.buildings and "稻田" not in game.buildings:
		if game.stock["野果"] + game.stock["粮食"] < game.FOOD:
			return "野果"
	return ""


# 生产结束后才从临时库存扣口粮和燃料。无有效生产时只显示需求。
func upkeep(game, stock, possible):
	var cold_in = COLD_INTERVAL - 1 - game.turns % COLD_INTERVAL
	var due = 2 if cold_in == 0 else 1
	var mouths = game.kinds.size()
	var result = {
		"need": mouths, "fed": 0, "used": {}, "cold_in": cold_in,
		"fuel": 0, "due": due, "next_penalty": penalty
	}
	if not possible:
		return result
	for food in FOODS:
		if not edible[food]:
			continue
		var amount = mini(stock[food], mouths - result.fed)
		if amount > 0:
			stock[food] -= amount
			result.used[food] = amount
			result.fed += amount
	# 缺失伐木场时，保住重建所需的木材，避免每回合拾取的木材立刻烧完。
	var protected_wood = game.BUILD_COST if "伐木场" not in game.buildings else 0
	result.fuel = clampi(stock["木材"] - protected_wood, 0, due)
	stock["木材"] -= result.fuel
	result.next_penalty = int(result.fed < mouths) + int(result.fuel < due)
	return result


# 一次全村试算。先应用村落提供的仓容，再按资源流向结算，同阶段按格号排序。
func simulate(game):
	var stock = game.stock.duplicate()
	var cap = game.store_limit()
	var fired = []
	var details = {}
	var yields = []
	for row in game.ROWS:
		yields.append({})
	# 棋盘行序已经是后山、村落、工坊、灵境。把所有祭坛移到队尾即可，
	# 其余建筑及祭坛内部仍各自保持从左到右的顺序。
	var producers = []
	var altars = []
	for i in plans.size():
		if not plans[i]:
			continue
		if game.buildings[i] == "祭坛":
			altars.append(i)
		else:
			producers.append(i)

	var emergency = emergency_resource(game)
	var gathered = false
	if emergency and game.hand and (not targets[emergency] or stock[emergency] < targets[emergency]):
		stock[emergency] += 1
		yields[0][emergency] = 1
		gathered = true

	for i in producers + altars:
		var bonus = game.worker_bonus(i) + game.site_bonus(i)
		var step = plan_step(stock, i, game.tiers[i], bonus, cap, game.slots[i] >= 0, game.kinds.size())
		step.extra = ""
		details[i] = step
		if not step.key:
			continue
		apply_batch(stock, step.key, step)
		fired.append(i)
		var product = Recipes.BOOK[step.key].product
		var output = yields[game.row_of(i)]
		output[product] = output.get(product, 0) + step.amount
		# 仅主产物实际入库后才有副产物。副产物满仓或达标时不阻塞主产物。
		var extra = game.extra_product(i)
		if extra and stock[extra] < cap and (not targets[extra] or stock[extra] < targets[extra]):
			stock[extra] += 1
			output[extra] = output.get(extra, 0) + 1
			step.extra = extra
	var possible = gathered or not fired.is_empty()
	var needs = upkeep(game, stock, possible)
	var delta = {}
	var terms = []
	for key in stock:
		var change = stock[key] - game.stock[key]
		delta[key] = change
		if change:
			terms.append("%s %+d" % [key, change])
	return {
		"stock": stock,
		"active": fired,
		"label": "  ".join(terms) if terms else "库存不变",
		"delta": delta,
		"possible": possible,
		"needs": needs,
		"details": details,
		"outputs": yields,
		"emergency": emergency,
		"gathered": gathered
	}
