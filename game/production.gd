extends RefCounted
const Recipes = preload("res://data/recipes.gd")

# 一座建筑一种产品。0 表示不设生产目标，最低保留量默认为 0。
var reserve = {}
var targets = {}
# 默认仅开启无消耗的基础行动，避免抢走加工和组合供奉的原料。
var basic = [true, true, false, false]
var plans = []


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
		"order": Recipes.BUILDINGS[b].duplicate(),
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


# 纯计算。只以传入的临时库存为准，试算失败不会预扣任何材料。
func inspect_batch(stock, key, tier, bonus, cap, limit):
	var r = Recipes.BOOK[key]
	var product = r.product
	var cost = Recipes.inputs(key, tier)
	var amount = Recipes.amount(key, tier, bonus)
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
	return {"reason": "", "amount": room, "cost": cost}


func apply_batch(stock, key, batch):
	# 直接扣除本批次在检查仓容、保留量时用过的原料。
	for k in batch.cost:
		stock[k] -= batch.cost[k]
	stock[Recipes.BOOK[key].product] += batch.amount


# 每个生产建筑每次只做一批。为面板同时计算所有路线的阻塞原因。
func plan_step(stock, i, tier, bonus, cap, staffed):
	var plan = plans[i]
	var step = {"key": "", "amount": 0, "status": "", "reasons": {}}
	if plan.paused:
		step.status = "已暂停"
	elif not staffed:
		step.status = "待入驻"
	var reason = ""
	for key in plan.order:
		var batch = inspect_batch(stock, key, tier, bonus, cap, plan.limit)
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
			elif not reason:
				reason = blocked
		step.reasons[key] = blocked
	if not step.key and not step.status:
		step.status = reason if reason else "全部禁用"
	return step


func simulate(game, row):
	var stock = game.stock.duplicate()
	var cap = game.store_limit()
	var fired = []
	var details = {}
	var base_log = []
	var first_block = ""
	if basic[row]:
		for key in Recipes.BASIC[row]:
			var batch = inspect_batch(stock, key, 0, 0, cap, 0)
			if not batch.reason:
				apply_batch(stock, key, batch)
				base_log.append("%s +%d" % [Recipes.BOOK[key].product, batch.amount])
			else:
				first_block = batch.reason
				base_log.append(batch.reason)
	for col in game.COLS:
		var i = row * game.COLS + col
		if not plans[i]:
			continue
		var step = plan_step(stock, i, game.tiers[i], game.worker_bonus(i), cap, game.slots[i] >= 0)
		details[i] = step
		if step.key:
			apply_batch(stock, step.key, step)
			fired.append(col)
		elif not first_block:
			first_block = step.status
	var delta = []
	for key in stock:
		var change = stock[key] - game.stock[key]
		if change:
			delta.append("%s %+d" % [key, change])
	var label = "  ".join(delta)
	if not label:
		label = first_block if first_block else "基础行动已关"
	return {
		"stock": stock,
		"active": fired,
		"label": label,
		"delta": delta,
		"possible": not delta.is_empty(),
		"details": details,
		"base": "  ".join(base_log) if basic[row] else "已关闭"
	}
