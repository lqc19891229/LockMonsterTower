extends "res://ui/art.gd"

const HAND = Rect2(32, 718, 1536, 156)
const SEAL = Rect2(1232, 547, 310, 66)
const RESET = Rect2(1446, 36, 119, 47)
const CONFIRM = Rect2(810, 479, 154, 52)
const CANCEL = Rect2(636, 479, 154, 52)
const BACK = Rect2(681, 587, 238, 47)
const PAY = Rect2(570, 500, 460, 52)
const PAGE_LEFT = Rect2(1300, 661, 64, 48)
const PAGE_RIGHT = Rect2(1465, 661, 64, 48)
const PAGE_SIZE = 8
const INVENTORY = Rect2(36, 65, 226, 32)
const EXTRA = Rect2(375, 587, 241, 47)
const MOVE = Rect2(984, 587, 241, 47)
var panel = preload("res://ui/production_panel.gd").new()
var moving = -1
var pending = Callable()
var warning = ""

var game = Village.new()
var selected = -1
var pressed = -1
var origin = Vector2.ZERO
var pointer = Vector2(-100, -100)
var dragging = false
var page = 0
var dialog = ""
var plot = -1
var choices = []
var fruit_first = false
var with_wine = false
var flash = 0.0


func _ready():
	setup_fonts()
	queue_redraw()


func _process(delta):
	if flash > 0.0:
		flash = maxf(0, flash - delta)
		queue_redraw()


func row_button(row):
	return Rect2(32, 135 + row * 130, 182, 118)


func tile(i):
	return Rect2(226 + (i % 5) * 195, 135 + (i / 5) * 130, 185, 118)


func card(i):
	return Rect2(44 + (i % PAGE_SIZE) * 190, 732, 181, 128)


func visible_cards():
	page = clampi(page, 0, maxi(0, game.hand.size() - 1) / PAGE_SIZE)
	return range(page * PAGE_SIZE, mini(game.hand.size(), (page + 1) * PAGE_SIZE))


func choice_rect(index):
	return Rect2(800 - choices.size() * 115 + index * 230 + 7, 298, 216, 175)


func show_panel(kind, i = -1):
	dismiss()
	dialog = kind
	plot = i
	panel.controls.clear()


func start_move(i):
	dismiss()
	moving = i


func spend(cost, operation):
	warning = game.production.protected_spend(game.stock, cost)
	if warning:
		pending = operation
		dialog = "spend"
		return
	operation.call()
	dismiss()


func dismiss():
	moving = -1
	pending = Callable()
	warning = ""
	dialog = ""
	choices = []
	plot = -1
	clear_selection()


func unit_at(p):
	for i in visible_cards():
		if card(i).has_point(p):
			return game.hand[i]
	for i in game.slots.size():
		if tile(i).has_point(p) and game.slots[i] >= 0:
			return game.slots[i]
	return -1


func _input(event):
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		dismiss()
	if event is InputEventMouseMotion:
		pointer = event.position
		if pressed >= 0 and origin.distance_to(pointer) > 8:
			dragging = true
		queue_redraw()
	if event is InputEventMouseButton:
		pointer = event.position
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if not dialog and moving < 0 and not game.won():
				var id = unit_at(pointer)
				if id >= 0 and id in game.slots:
					game.move_unit(id, -1)
			dismiss()
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				origin = pointer
				if not dialog and moving < 0 and not game.won():
					pressed = unit_at(pointer)
			else:
				if dragging:
					drop(pressed, pointer)
				elif origin.distance_to(pointer) < 9:
					click(pointer)
				pressed = -1
				dragging = false
				queue_redraw()


func clear_selection():
	selected = -1
	pressed = -1
	dragging = false
	queue_redraw()


func drop(id, p):
	for i in game.slots.size():
		if tile(i).has_point(p):
			game.move_unit(id, i)
			break
	if HAND.has_point(p):
		game.move_unit(id, -1)
	clear_selection()


func open_build(i):
	plot = i
	dialog = "build"
	choices = Village.OPTIONS[i / Village.COLS].duplicate()
	clear_selection()


func manage(i):
	plot = i
	dialog = "manage"
	choices = []
	if game.buildings[i] == "招妖幡":
		choices.append("招募")
		choices.append("美酒招募")
	if game.tiers[i] < 2:
		choices.append("升级")
	choices.append("改建")
	clear_selection()


func pick(index):
	var action = choices[index]
	match dialog:
		"build":
			if game.buildings[plot] == action:
				return
			spend(game.build_cost(action), game.build.bind(plot, action))
			return
		"manage":
			if action == "改建":
				open_build(plot)
				return
			if action in ["招募", "美酒招募"]:
				with_wine = action == "美酒招募"
				choices = game.offer(plot, with_wine)
				if choices:
					fruit_first = false
					dialog = "recruit"
					return
			else:
				spend(Village.UPGRADE_COST[game.tiers[plot]], game.upgrade.bind(plot))
				return
		"recruit":
			spend(
				game.payment(fruit_first, with_wine),
				finish_recruit.bind(plot, action, fruit_first, with_wine)
			)
			return
	dismiss()


func finish_recruit(i, kind, priority, wine):
	if game.recruit(i, kind, priority, wine):
		page = (game.hand.size() - 1) / PAGE_SIZE


func click(p):
	if dialog == "spend":
		if CONFIRM.has_point(p):
			pending.call()
			dismiss()
		elif CANCEL.has_point(p):
			dismiss()
		return
	if dialog in ["production", "inventory"]:
		panel.click(self, p)
		return
	if dialog == "manage":
		if MOVE.has_point(p):
			start_move(plot)
			return
		if EXTRA.has_point(p) and game.buildings[plot] in ["田地", "仓库"]:
			show_panel("production" if game.buildings[plot] == "田地" else "inventory", plot)
			return
	if moving >= 0:
		for i in game.buildings.size():
			if tile(i).has_point(p):
				if moving == i or game.move_building(moving, i):
					moving = -1
					flash = 0.0
				return
		dismiss()
		return
	if dialog == "reset":
		if CONFIRM.has_point(p):
			game = Village.new()
			page = 0
			flash = 0
			dismiss()
		elif CANCEL.has_point(p):
			dismiss()
		return
	if dialog:
		if BACK.has_point(p):
			dismiss()
		elif dialog == "recruit" and PAY.has_point(p):
			fruit_first = not fruit_first
		else:
			for j in choices.size():
				if choice_rect(j).has_point(p):
					pick(j)
					break
		return
	if RESET.has_point(p) or (game.won() and SEAL.has_point(p)):
		clear_selection()
		dialog = "reset"
		return
	if game.won():
		return
	if INVENTORY.has_point(p) or Rect2(298, 7, 890, 92).has_point(p):
		show_panel("inventory")
		return
	if SEAL.has_point(p):
		spend({"灵力": Village.COSTS[game.level]}, game.unseal)
		return
	for row in Village.ROWS.size():
		if row_button(row).has_point(p):
			var before = game.turns
			game.act(row)
			flash = 0.65 if before != game.turns else 0.0
			selected = -1
			return
	if game.hand.size() > PAGE_SIZE and (PAGE_LEFT.has_point(p) or PAGE_RIGHT.has_point(p)):
		page += -1 if PAGE_LEFT.has_point(p) else 1
		page = clampi(page, 0, (game.hand.size() - 1) / PAGE_SIZE)
		selected = -1
		return
	for i in game.slots.size():
		var r = tile(i)
		if r.has_point(p):
			var row = i / Village.COLS
			if not game.buildings[i]:
				if Village.OPTIONS[row].size() == 1:
					var b = Village.OPTIONS[row][0]
					spend(game.build_cost(b), game.build.bind(i, b))
				else:
					open_build(i)
			elif selected >= 0 and selected != game.slots[i]:
				drop(selected, p)
			elif p.y >= r.position.y + 76 or game.slots[i] < 0:
				if row == 1:
					manage(i)
				else:
					show_panel("production", i)
			elif game.slots[i] >= 0:
				selected = game.slots[i] if selected < 0 else -1
			else:
				game.message = "请先选中一张小妖牌，再点这座空房。"
			return
	var id = unit_at(p)
	if id >= 0:
		selected = id if selected != id else -1
	elif selected >= 0 and HAND.has_point(p):
		drop(selected, p)
	else:
		selected = -1


func hovered(r):
	return not dialog and r.has_point(pointer)


func _draw():
	draw_rect(Rect2(0, 0, 1600, 900), Color("10272c"))
	box(Rect2(0, 0, 1600, 106), "18373a", 0)
	line(0, 105, 1600, 105, "44615a")
	txt(35, 35, 275, "大王，等我！", 37, GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	box(INVENTORY, "43655a" if hovered(INVENTORY) else "244b49", 7, "537a6a")
	mid(36, 81, 226, "全村仓库  ·  保留与目标  ›", 16, PAPER)
	var limit = game.store_limit()
	for k in Village.RESOURCES.size():
		var key = Village.RESOURCES[k]
		var x = 298 + (k % 4) * 225
		var y = 29 + (k / 4) * 48
		var capped = key != "灵力"
		var full = capped and game.stock[key] >= limit
		box(Rect2(x, y - 21, 215, 42), "102c30", 10, GOLD if full else "385753")
		symbol(x + 25, y, key)
		txt(x + 50, y, 48, key, 19, MUTE)
		var value = str(game.stock[key]) + ("/%d" % limit if capped else "")
		txt(x + 101, y, 98, value, 21, GOLD if full else PAPER, HORIZONTAL_ALIGNMENT_RIGHT, true)
	var pop = game.kinds.size()
	var beds = game.pop_limit()
	mid(1205, 34, 217, "人口  %d / %d" % [pop, beds], 22, GOLD if pop >= beds else PAPER, true)
	var waiting = "  ·  等候 %d" % game.waiting.size() if game.waiting else ""
	mid(1205, 72, 217, "行动 %d 次" % game.turns + waiting, 17, MUTE)
	box(RESET, "426059" if hovered(RESET) else "1e4042", 10, "62817a")
	mid(RESET.position.x, 59, 119, "重新开始", 18)
	for row in Village.ROWS.size():
		draw_row(row)
	draw_seals()
	draw_hand()
	if dragging:
		portrait(pointer.x, pointer.y, game.kinds[pressed], 34)
	if dialog in ["production", "inventory"]:
		panel.draw(self)
	elif dialog == "spend":
		draw_rect(Rect2(0, 0, 1600, 900), Color("091c22cc"))
		box(Rect2(468, 325, 664, 250), "214244", 20, GOLD)
		mid(486, 378, 628, "使用保留的物资？", 30, GOLD, true)
		mid(486, 432, 628, warning, 20)
		box(CANCEL, "34585b" if CANCEL.has_point(pointer) else INK)
		box(CONFIRM, PAPER if CONFIRM.has_point(pointer) else GOLD)
		mid(636, 505, 154, "取消")
		mid(810, 505, 154, "继续使用", 20, INK)
	elif dialog and dialog != "reset":
		draw_dialog()
	if dialog == "reset":
		draw_rect(Rect2(0, 0, 1600, 900), Color("091c22cc"))
		box(Rect2(542, 325, 516, 250), "214244", 20, GOLD)
		mid(555, 380, 490, "重新开始？", 32, GOLD, true)
		mid(555, 430, 490, "当前村庄和解封进度将被清空。", 20)
		box(CANCEL, "34585b" if CANCEL.has_point(pointer) else INK)
		box(CONFIRM, PAPER if CONFIRM.has_point(pointer) else GOLD)
		mid(636, 505, 154, "继续游戏")
		mid(810, 505, 154, "重新开始", 20, INK)


func draw_row(row):
	var data = Village.ROWS[row]
	var r = row_button(row)
	var y = r.position.y
	var tone = TONES[row]
	var preview = game.simulate(row)
	box(r, tone if hovered(r) else "274744", 13, tone, 2)
	var ink = INK if hovered(r) else PAPER
	mid(34, y + 23, 178, data[0] + " · " + data[1], 24, ink, true)
	if preview.delta.size() <= 2:
		mid(40, y + 61, 166, preview.label, 17, ink)
	else:
		var lines = ceili(preview.delta.size() / 2.0)
		for j in lines:
			var items = preview.delta.slice(j * 2, j * 2 + 2)
			mid(40, y + 61 + (j - (lines - 1) * 0.5) * 19, 166, "  ".join(items), 16, ink)
	mid(
		40, y + 101, 166, "点击开工  ›" if preview.possible else "暂不可用", 16, INK if hovered(r) else tone
	)
	var first_plot = true
	for col in Village.COLS:
		var i = row * Village.COLS + col
		var t = tile(i)
		var x = t.position.x
		var id = game.slots[i]
		var glow = game.last_row == row and flash > 0 and col in game.active
		var movable = moving >= 0 and moving / Village.COLS == row
		var focus = (
			(hovered(t) and (moving < 0 or movable))
			or (selected >= 0 and selected == id)
			or moving == i
		)
		var b = game.buildings[i]
		if not b:
			box(t, "274747" if focus else "173238", 12, GOLD if focus else "315052")
			if movable:
				mid(x, y + 58, 185, "移到这里", 19, GOLD)
			elif focus or first_plot:
				mid(x, y + 32, 185, "＋", 26, GOLD if focus else "76968b")
				mid(x, y + 64, 185, ["建设采集点", "建设村落", "厨房 / 酿酒坊", "建祭坛"][row], 18, MUTE)
				mid(
					x,
					y + 92,
					185,
					(
						"%d 木材" % Village.BUILD_COST
						+ (" + %d 石材" % Village.ALTAR_STONE if row == 3 else "")
					),
					16,
					(
						GOLD
						if (
							game.stock["木材"] >= Village.BUILD_COST
							and (row != 3 or game.stock["石材"] >= Village.ALTAR_STONE)
						)
						else "87a299"
					)
				)
			else:
				mid(x, y + 55, 185, "＋", 32, "597c73")
				for j in 4:
					var px = x + 15 + (i * 27 + j * 41) % 151
					var py = y + 93 + (i * 11 + j * 7) % 14
					line(px, py, px - 4, py - 6, "305251")
					line(px, py, px + 4, py - 9, "305251")
			first_plot = false
			continue
		box(
			t,
			"426158" if glow else "244346",
			12,
			GOLD if focus or glow else tone,
			3 if focus or glow else 1
		)
		if id == -1:
			hut(x + 40, y + 40, row, b)
		else:
			portrait(x + 40, y + 42, game.kinds[id], 28)
		var caption = b + (" · %d" % (game.tiers[i] + 1) if row == 1 else "")
		txt(x + 78, y + 25, 100, caption, 20, PAPER, HORIZONTAL_ALIGNMENT_LEFT, true)
		var status = "待入驻"
		if b in Village.HELPERS:
			status = "主动招募" if b == "招妖幡" else "持续生效"
		if id >= 0:
			status = Village.YAO[game.kinds[id]]
		txt(x + 78, y + 56, 100, status, 17, MUTE if id < 0 else tone)
		var bonus = game.worker_bonus(i)
		var label = game.describe(b, game.tiers[i], bonus)
		var color = GOLD if row == 1 or bonus else MUTE
		if i in preview.details:
			var step = preview.details[i]
			if step.key:
				label = step.key + " +%d" % step.amount
				color = "90e0bc"
			elif step.status != "待入驻":
				label = step.status
				color = "ffb187"
			elif game.production.plans[i].order.size() > 1:
				label = "配方 · %d 种" % game.production.plans[i].order.size()
		if movable:
			label = "取消移动" if moving == i else "交换建筑"
			color = GOLD
		box(Rect2(x + 9, y + 79, 167, 31), "405c54" if focus or row == 1 else "163236", 7)
		mid(x + 9, y + 94, 167, label + "  ›", 16, color)


func draw_seals():
	var x = 1210
	var level = game.level
	box(Rect2(x, 135, 354, 508), "1e4142", 16, "816f4d")
	tower(x, 135, level)
	mid(x, 391, 354, "锁妖塔   ·   %d / 5" % level, 26, GOLD, true)
	for j in 5:
		var dx = x + 28 + j * 62
		var on = level == j
		box(Rect2(dx, 421, 51, 36), GOLD if level > j else INK, 8, GOLD if on else "47635c")
		mid(dx, 439, 51, Village.SEALS[j], 17, INK if level > j else PAPER if on else MUTE)
	if game.won():
		mid(x, 501, 354, "大王重获自由！", 30, GOLD, true)
		box(SEAL, GOLD)
		mid(x, 580, 354, "再建一座村庄", 23, INK, true)
		return
	var cost = Village.COSTS[level]
	var got = game.stock["灵力"]
	mid(x, 489, 354, "灵力   %d / %d" % [got, cost], 21)
	box(Rect2(x + 24, 515, 306, 10), INK, 5)
	if got > 0:
		box(Rect2(x + 24, 515, 306 * minf(float(got) / cost, 1), 10), "7cdbcb", 5)
	var ready = got >= cost
	box(SEAL, GOLD if ready else "315557", 12, PAPER if hovered(SEAL) else "52716b")
	mid(x, 570, 354, "解开「%s」" % Village.SEALS[level], 22, INK if ready else MUTE, true)
	mid(
		x,
		596,
		354,
		(
			("新伙伴将在村口等候" if game.kinds.size() >= game.pop_limit() else "迎来一只新小妖")
			if level < 4
			else "迎大王回家"
		),
		15,
		INK if ready else MUTE
	)


func draw_hand():
	var cards = visible_cards()
	var info = game.message
	if moving >= 0:
		info = "移动「%s」 ·  点同一行的建筑交换位置，或点空地搬迁。Esc 取消。" % game.buildings[moving]
	if selected >= 0:
		info = Village.YAO[game.kinds[selected]] + "  ·  点房屋入驻或换位，点手牌区空白处召回。"
	txt(35, 685, 1120, info, 21, GOLD)
	if game.hand.size() > PAGE_SIZE:
		for rect in [PAGE_LEFT, PAGE_RIGHT]:
			box(rect, "375751" if hovered(rect) else INK, 8, MUTE)
			mid(
				rect.position.x,
				rect.position.y + rect.size.y / 2,
				rect.size.x,
				"‹" if rect == PAGE_LEFT else "›",
				25
			)
		mid(1364, 685, 101, "%d / %d" % [page + 1, 1 + (game.hand.size() - 1) / PAGE_SIZE], 17)
	else:
		txt(1155, 685, 410, "拖动或点选派遣   /   右键召回", 17, MUTE, HORIZONTAL_ALIGNMENT_RIGHT)
	box(HAND, "19383c", 15, "355351")
	if game.hand.is_empty():
		mid(32, 777, 1536, "小妖全部在岗", 25, MUTE, true)
		mid(32, 817, 1536, "右键召回，或拖动小妖交换岗位。", 18, MUTE)
	for i in cards:
		var r = card(i)
		var uid = game.hand[i]
		var id = game.kinds[uid]
		var x = r.position.x
		var tone = TONES[game.job_row(id)]
		var focus = hovered(r) or selected == uid
		box(r, "fff1d1" if focus else "ead9b6", 12, GOLD if focus else "94794d", 3 if focus else 1)
		portrait(x + 44, 780, id, 32)
		txt(x + 85, 778, 90, Village.YAO[id], 22, INK, HORIZONTAL_ALIGNMENT_LEFT, true)
		box(Rect2(x + 9, 815, 163, 34), INK, 8)
		mid(x + 9, 832, 163, game.specialty(id), 17, tone)
	if game.hand.size() > 0 and game.hand.size() <= 5:
		txt(1198, 771, 343, "野果可直接供奉，熟食配酒灵力更高。", 18, PAPER)
		txt(1198, 812, 343, "点建筑底栏配置配方或移动建筑。", 17, MUTE)


func draw_dialog():
	draw_rect(Rect2(0, 0, 1600, 900), Color("081a20d9"))
	box(Rect2(288, 201, 1024, 459), "1c3c3d", 20, "967b50", 2)
	var b = game.buildings[plot]
	var tier = game.tiers[plot]
	var title = ""
	var hint = ""
	var row = plot / Village.COLS
	if dialog == "build":
		title = Village.ROWS[row][0] + "   /   选择建筑"
		hint = "每座消耗 %d 木材，现有 %d 木材。" % [Village.BUILD_COST, game.stock["木材"]]
		if b:
			hint += "改建会重置等级和配方设置，保留住户。"
	elif dialog == "manage":
		title = (
			"%s  ·  %d 级     /     %s"
			% [b, tier + 1, game.describe(b, tier, game.worker_bonus(plot))]
		)
		hint = "田地需小妖入驻，兔子精额外产 1 粮食。"
		if b in Village.HELPERS:
			hint = (
				"无需派驻。%s 入驻时，%s。"
				% [
					Village.YAO[Village.HELPERS[b]],
					{"住房": "人口上限再加 1", "仓库": "各类物资上限再加 5", "招妖幡": "多一位候选"}[b]
				]
			)
	else:
		title = "美酒招募   /   选择一位进阶小妖" if with_wine else "招妖幡   /   选择一位新伙伴"
	mid(300, 250, 1000, title, 28, GOLD, true)
	for j in choices.size():
		var action = choices[j]
		var r = choice_rect(j)
		var x = r.position.x
		var focus = r.has_point(pointer)
		box(r, "385b50" if focus else "122e33", 13, GOLD if focus else "54736a", 2)
		var name = ""
		var label = ""
		if dialog == "recruit":
			if action >= 4:
				txt(x + 12, 320, 48, "进阶", 16, GOLD)
			portrait(x + 108, 352, action, 36)
			name = Village.YAO[action]
			label = game.specialty(action)
		elif dialog == "build":
			hut(x + 108, 350, row, action)
			name = action
			label = game.describe(action)
			if action in ["厨房", "酿酒坊"]:
				label = "3 种配方 · " + ("熟食" if action == "厨房" else "酒水")
			if b == action:
				label = "当前建筑"
		else:
			name = action
			if action == "升级":
				var cost = Village.UPGRADE_COST[tier]
				mid(x, 350, 216, "%d 木材 + %d 石材" % [cost["木材"], cost["石材"]], 21, GOLD, true)
				label = game.describe(b, tier + 1, game.worker_bonus(plot))
				if b == "招妖幡" and tier == 1:
					label = "保证一位进阶小妖"
			elif action == "改建":
				mid(x, 350, 216, "%d 木材" % Village.BUILD_COST, 25, GOLD, true)
				label = "选择其他村落建筑"
			elif action == "美酒招募":
				hut(x + 108, 350, row, b)
				label = "%d 食物 + %d 酒水 · 全进阶" % [Village.FOOD, Village.WINE]
			else:
				hut(x + 108, 350, row, b)
				label = game.recruitment_error(plot)
				if not label:
					label = game.describe(b, tier, game.worker_bonus(plot))
		mid(x + 8, 410, 200, name, 23, PAPER, true)
		mid(x + 8, 448, 200, label, 17, MUTE)
	if dialog == "recruit":
		var pay = game.payment(fruit_first, with_wine)
		box(PAY, "3a5f54" if PAY.has_point(pointer) else INK, 9, "719586")
		var ingredients = "%d 粮食 + %d 野果" % [pay["粮食"], pay["野果"]]
		if with_wine:
			ingredients += " + %d 酒水" % pay["酒水"]
		mid(570, 526, 460, ingredients + "   /   点击切换优先项", 18, PAPER)
	else:
		mid(315, 525, 970, hint, 18, MUTE)
	if dialog == "manage":
		if b in ["田地", "仓库"]:
			box(EXTRA, "43655c" if EXTRA.has_point(pointer) else INK, 10)
			mid(375, 610, 241, "生产配方" if b == "田地" else "保留量与目标", 18, GOLD)
		box(MOVE, "43655c" if MOVE.has_point(pointer) else INK, 10)
		mid(984, 610, 241, "移动建筑", 18)
	box(BACK, "43655c" if BACK.has_point(pointer) else "2e504d", 10)
	mid(681, 610, 238, "取消    Esc", 18)
