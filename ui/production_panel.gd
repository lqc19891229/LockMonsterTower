extends RefCounted

const Recipes = preload("res://data/recipes.gd")
const GOLD = "efc67e"
const MUTE = "aecbc0"
const JADE = "8addbe"
const DARK = "112e32"
const CREAM = "fff1ce"

# 画按钮时登记同一个矩形用于命中测试，不保留界面节点引用。
var controls = {}


func button(ui, rect, label, action, on = false):
	controls[action] = rect
	var hover = rect.has_point(ui.pointer)
	ui.box(
		rect,
		("ffe1a1" if hover else GOLD) if on else ("426860" if hover else "27484a"),
		8,
		GOLD if hover else "50746d"
	)
	ui.mid(
		rect.position.x + 4, rect.get_center().y, rect.size.x - 8, label, 17, DARK if on else CREAM
	)


func stepper(ui, x, y, value, setting, key):
	var label = str(value)
	if setting != "reserve" and value == 0:
		label = "不限"
	ui.mid(x + 88, y, 82, label, 21, JADE, true)
	for j in 4:
		var n = [-5, -1, 1, 5][j]
		button(ui, Rect2(x + [0, 45, 170, 215][j], y - 19, 41, 38), "%+d" % n, [setting, key, n])


func draw(ui):
	controls.clear()
	ui.draw_rect(Rect2(0, 0, 1600, 900), Color("071a20de"))
	ui.box(Rect2(207, 73, 1186, 754), "193b3d", 20, "977e53", 2)
	if ui.dialog == "inventory":
		inventory(ui)
	else:
		workshop(ui)
	ui.line(248, 731, 1352, 731, "47655e")
	ui.txt(254, 776, 720, "设置立即生效。Esc 或右键关闭。", 17, MUTE)
	button(ui, Rect2(1138, 752, 205, 47), "完成", ["done"], true)


func inventory(ui):
	var g = ui.game
	var prod = g.production
	ui.txt(257, 116, 650, "全村仓库  /  生产管理", 31, GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui.txt(257, 156, 1090, "保留量保护自动生产的原料。全村目标限制所有建筑及基础行动的产出，设为 0 表示不限。", 19, MUTE)
	for col in [["物资", 257], ["库存 / 仓容", 407], ["可加工", 585], ["最低保留量", 798], ["全村生产目标", 1135]]:
		ui.txt(col[1], 193, 195, col[0], 17, GOLD)
	for j in g.RESOURCES.size():
		var key = g.RESOURCES[j]
		var y = 235 + 47 * j
		ui.box(Rect2(244, y - 22, 1112, 44), DARK, 9)
		ui.symbol(275, y, key)
		ui.txt(306, y, 90, key, 21, CREAM, HORIZONTAL_ALIGNMENT_LEFT, true)
		ui.txt(
			412,
			y,
			145,
			"%d / " % g.stock[key] + ("不限" if key == "灵力" else str(g.store_limit())),
			18,
			CREAM
		)
		ui.mid(567, y, 87, maxi(0, g.stock[key] - prod.reserve[key]), 20, JADE)
		stepper(ui, 712, y, prod.reserve[key], "reserve", key)
		stepper(ui, 1060, y, prod.targets[key], "target", key)
	ui.txt(257, 620, 1050, "区域基础行动  ·  先于建筑执行，关闭后只结算在岗建筑", 19, GOLD)
	for row in g.ROWS.size():
		button(
			ui,
			Rect2(254 + row * 278, 653, 250, 49),
			g.ROWS[row][0] + "   /   " + ("开启" if prod.basic[row] else "关闭"),
			["basic", row],
			prod.basic[row]
		)


func workshop(ui):
	var g = ui.game
	var i = ui.plot
	var row = i / g.COLS
	var prod = g.production
	var plan = prod.plans[i]
	var simulation = g.simulate(row)
	var step = simulation.details[i]
	var bonus = g.worker_bonus(i)
	var b = g.buildings[i]
	var staff = "待入驻" if g.slots[i] < 0 else g.YAO[g.kinds[g.slots[i]]]
	ui.txt(
		257,
		127,
		555,
		"%s   /   %s · 第 %d 格" % [b, g.ROWS[row][0], i % g.COLS + 1],
		30,
		GOLD,
		HORIZONTAL_ALIGNMENT_LEFT,
		true
	)
	ui.txt(
		257,
		174,
		610,
		(
			"工位  "
			+ staff
			+ ("  ·  专长产量 +1" if bonus else "")
			+ "    |    "
			+ ("已暂停" if plan.paused else ("指定 " + plan.fixed if plan.fixed else "自动择优"))
		),
		18,
		MUTE
	)
	if row in [0, 2]:
		button(ui, Rect2(782, 111, 126, 51), "改建", ["rebuild"])
	button(ui, Rect2(924, 111, 186, 51), "恢复生产" if plan.paused else "暂停生产", ["pause"], plan.paused)
	button(ui, Rect2(1126, 111, 214, 51), "移动建筑", ["move"])
	ui.box(Rect2(248, 195, 1104, 60), DARK, 10)
	var base = []
	for key in Recipes.BASIC[row]:
		base.append(Recipes.label(key))
	ui.txt(270, 225, 468, "区域基础    " + "  ·  ".join(base), 18, MUTE)
	button(
		ui,
		Rect2(734, 204, 111, 42),
		"已开启" if prod.basic[row] else "已关闭",
		["basic", row],
		prod.basic[row]
	)
	ui.txt(878, 225, 451, "本次基础    " + simulation.base, 18, JADE)
	ui.txt(255, 276, 1068, "从上往下选第一条可用配方，每次只做一批。点「指定」只做这一条，再点恢复自动。", 18, CREAM)
	for j in plan.order.size():
		var key = plan.order[j]
		var y = 319 + j * 46
		var used = step.key == key
		ui.box(
			Rect2(248, y - 22, 1104, 44), "214f49" if used else DARK, 9, JADE if used else "345555"
		)
		ui.mid(251, y, 53, str(j + 1), 19, GOLD, true)
		ui.txt(305, y, 96, key, 19, CREAM, HORIZONTAL_ALIGNMENT_LEFT, true)
		ui.txt(404, y, 288, Recipes.label(key, g.tiers[i], bonus), 17, CREAM)
		var state = step.reasons[key]
		if used:
			state = "本次 +%d" % step.amount
		elif not state:
			state = step.status if step.status else "备用"
		ui.mid(695, y, 143, state, 17, JADE if used else MUTE)
		button(
			ui,
			Rect2(845, y - 20, 108, 40),
			"已禁用" if key in plan.disabled else "已启用",
			["enable", key],
			key not in plan.disabled
		)
		button(
			ui,
			Rect2(967, y - 20, 125, 40),
			"已指定" if plan.fixed == key else "指定",
			["pin", key],
			plan.fixed == key
		)
		if j > 0:
			button(ui, Rect2(1110, y - 20, 102, 40), "上移", ["shift", key, -1])
		if j + 1 < plan.order.size():
			button(ui, Rect2(1225, y - 20, 102, 40), "下移", ["shift", key, 1])
	var product = Recipes.BOOK[plan.order[0]].product
	ui.txt(256, 646, 235, "本建筑目标 · " + product, 19, GOLD)
	stepper(ui, 469, 646, plan.limit, "limit", product)
	ui.txt(754, 646, 325, "参照全村库存，0 为不限", 16, MUTE)
	button(ui, Rect2(1108, 625, 225, 42), "全村仓库", ["inventory"])
	ui.box(Rect2(248, 677, 1104, 43), DARK, 8)
	ui.txt(
		268,
		699,
		375,
		"本格    " + (step.key + " · " + product + " +%d" % step.amount if step.key else step.status),
		20,
		GOLD
	)
	ui.txt(650, 699, 675, "全行预览    " + simulation.label, 20, JADE)


func click(ui, p):
	for action in controls:
		if controls[action].has_point(p):
			execute(ui, action)
			controls.clear()
			return


func execute(ui, action):
	var prod = ui.game.production
	var i = ui.plot
	match action[0]:
		"done":
			ui.dismiss()
		"inventory":
			ui.show_panel("inventory")
		"rebuild":
			ui.open_build(i)
		"move":
			ui.start_move(i)
		"basic":
			prod.basic[action[1]] = not prod.basic[action[1]]
		"enable":
			prod.toggle(i, action[1])
		"pin":
			prod.pin(i, action[1])
		"pause":
			prod.plans[i].paused = not prod.plans[i].paused
		"shift":
			prod.shift(i, action[1], action[2])
		"limit":
			prod.plans[i].limit = maxi(0, prod.plans[i].limit + action[2])
		"reserve", "target":
			var settings = prod.reserve if action[0] == "reserve" else prod.targets
			settings[action[1]] = maxi(0, settings[action[1]] + action[2])
