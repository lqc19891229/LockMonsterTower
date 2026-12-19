extends "res://ui/art.gd"

const HAND = Rect2(32, 718, 1536, 156)
const SEAL = Rect2(1232, 487, 310, 55)
const END_TURN = Rect2(1232, 555, 310, 70)
const STOCK_BAR = Rect2(280, 6, 1095, 94)
const RESET = Rect2(1418, 36, 119, 47)
const CONFIRM = Rect2(810, 479, 154, 52)
const CANCEL = Rect2(636, 479, 154, 52)
const BACK = Rect2(681, 587, 238, 47)
const PAY = Rect2(570, 500, 460, 52)
const PAGE_LEFT = Rect2(1300, 661, 64, 48)
const PAGE_RIGHT = Rect2(1465, 661, 64, 48)
const PAGE_SIZE = 8
const INVENTORY = Rect2(36, 65, 226, 32)
var management = preload("res://ui/management.gd").new()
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


func row_summary(row):
	if row == 0:
		return Rect2(32, 120, 182, 204)
	return Rect2(32, 120 + (row + 1) * 106, 182, 98)


func tile(i):
	var row = Village.row_of(i)
	if row == 0:
		return Rect2(226 + (i % 4) * 244, 120 + (i / 4) * 106, 234, 98)
	return Rect2(226 + (i - Village.row_start(row)) * 195, row_summary(row).position.y, 185, 98)


func card(i):
	return Rect2(44 + (i % PAGE_SIZE) * 190, 732, 181, 128)


func visible_cards():
	page = clampi(page, 0, maxi(0, game.hand.size() - 1) / PAGE_SIZE)
	return range(page * PAGE_SIZE, mini(game.hand.size(), (page + 1) * PAGE_SIZE))


func choice_rect(index):
	if dialog == "manage":
		return management.buttons[choices[index]]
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
	choices = game.options_at(i).duplicate()
	clear_selection()


func manage(i):
	show_panel("manage", i)
	choices = management.layout(game, i)


func pick(index):
	var action = choices[index]
	match dialog:
		"build":
			if game.buildings[plot] == action:
				return
			spend(game.build_cost(action), game.build.bind(plot, action))
			return
		"manage":
			match action:
				"改建":
					open_build(plot)
					return
				"移动建筑":
					start_move(plot)
					return
				"拆除":
					show_panel("demolish", plot)
					return
				"生产配方", "保留量与目标":
					show_panel("production" if action == "生产配方" else "inventory", plot)
					return
				"升级":
					spend(Village.UPGRADE_COST[game.tiers[plot]], game.upgrade.bind(plot))
					return
			if action in ["招募", "美酒招募"]:
				with_wine = action == "美酒招募"
				choices = game.offer(plot, with_wine)
				if choices:
					fruit_first = false
					dialog = "recruit"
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
	if dialog in ["production", "inventory", "upkeep"]:
		panel.click(self, p)
		return
	if dialog == "demolish":
		if CANCEL.has_point(p):
			manage(plot)
		elif CONFIRM.has_point(p) and game.demolish(plot):
			dismiss()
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
		if dialog != "manage" and BACK.has_point(p):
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
	if row_summary(1).has_point(p):
		show_panel("upkeep")
		return
	if INVENTORY.has_point(p) or STOCK_BAR.has_point(p):
		show_panel("inventory")
		return
	if SEAL.has_point(p):
		spend({"灵力": Village.COSTS[game.level]}, game.unseal)
		return
	if END_TURN.has_point(p):
		flash = 0.65 if game.end_turn() else 0.0
		clear_selection()
		return
	if game.hand.size() > PAGE_SIZE and (PAGE_LEFT.has_point(p) or PAGE_RIGHT.has_point(p)):
		page += -1 if PAGE_LEFT.has_point(p) else 1
		page = clampi(page, 0, (game.hand.size() - 1) / PAGE_SIZE)
		selected = -1
		return
	for i in game.slots.size():
		var r = tile(i)
		if r.has_point(p):
			if not game.buildings[i]:
				open_build(i)
			elif selected >= 0 and selected != game.slots[i]:
				drop(selected, p)
			elif p.y >= r.position.y + 62 or game.slots[i] < 0:
				manage(i)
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
	mid(36, 81, 226, "全村仓库  ·  口粮与篝火  ›", 16, PAPER)
	var preview = game.simulate()
	var limit = game.store_limit()
	for k in Village.RESOURCES.size():
		var key = Village.RESOURCES[k]
		var x = 280 + (k % 5) * 220
		var y = 29 + (k / 5) * 48
		var capped = key != "灵力"
		var full = capped and game.stock[key] >= limit
		box(Rect2(x, y - 21, 212, 42), "102c30", 10, GOLD if full else "385753")
		symbol(x + 22, y, key)
		txt(x + 44, y, 44, key, 18, MUTE)
		var value = str(game.stock[key]) + ("/%d" % limit if capped else "")
		txt(x + 88, y, 64, value, 20, GOLD if full else PAPER, HORIZONTAL_ALIGNMENT_RIGHT, true)
		var change = preview.delta[key]
		if change and not game.won():
			var tint = "90e0bc" if change > 0 else "ffb187"
			mid(x + 156, y, 52, "%+d" % change, 17, tint)
	var pop = game.kinds.size()
	var beds = game.pop_limit()
	var waiting = "  ·  等候 %d" % game.waiting.size() if game.waiting else ""
	mid(1160, 77, 212, "人口 %d / %d" % [pop, beds] + waiting, 20, GOLD if pop >= beds else PAPER)
	mid(1380, 20, 194, "第 %d 回合" % (game.turns + int(not game.won())), 18, MUTE)
	box(RESET, "426059" if hovered(RESET) else "1e4042", 10, "62817a")
	mid(RESET.position.x, 59, 119, "重新开始", 18)
	for row in Village.ROWS.size():
		draw_row(row, preview)
	draw_seals(preview)
	draw_hand()
	if dragging:
		portrait(pointer.x, pointer.y, game.kinds[pressed], 34)
	if dialog in ["production", "inventory", "upkeep"]:
		panel.draw(self)
	elif dialog == "manage":
		management.draw(self)
	elif dialog == "demolish":
		management.draw_demolition(self)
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
		mid(555, 380, 490, "重新生成地图？", 32, GOLD, true)
		mid(555, 430, 490, "后山会重新随机生成，当前村庄与进度将清空。", 20)
		box(CANCEL, "34585b" if CANCEL.has_point(pointer) else INK)
		box(CONFIRM, PAPER if CONFIRM.has_point(pointer) else GOLD)
		mid(636, 505, 154, "继续游戏")
		mid(810, 505, 154, "重新开始", 20, INK)


func draw_mountain(i, preview):
	var t = tile(i)
	var x = t.position.x
	var y = t.position.y
	var b = game.buildings[i]
	var id = game.slots[i]
	var land = game.terrain[i]
	var special = game.site_bonus(i) > 0
	var moving_here = moving >= 0 and Village.row_of(moving) == 0
	var valid = not moving_here or moving == i or not game.move_error(moving, i)
	var focus = (hovered(t) and valid) or (selected >= 0 and selected == id) or moving == i
	var glow = flash > 0 and i in game.active
	var border = GOLD if special else ("89bc99" if b else "416a62")
	var fill = "284b44" if b else ("2e4740" if special else "1a3939")
	box(t, "416451" if glow or focus else fill, 12, GOLD if focus else border, 2 if focus else 1)
	landscape_icon(x + 36, y + 33, land)
	txt(x + 73, y + 20, 114, land, 20, GOLD if special else PAPER, HORIZONTAL_ALIGNMENT_LEFT, true)
	if id >= 0:
		portrait(x + 205, y + 32, game.kinds[id], 21)
	elif special:
		mid(x + 169, y + 20, 57, "+%d" % game.site_bonus(i), 18, GOLD, true)
	var label = "  /  ".join(game.options_at(i))
	var bottom = "＋ 开发  ·  %d 木材" % Village.BUILD_COST
	var ink = MUTE
	if special:
		bottom = "＋ 开发  ·  " + game.site_effect(i)
		ink = GOLD
	if b:
		label = "%s · %d 级" % [b, game.tiers[i] + 1]
		var step = preview.details[i]
		bottom = step.status
		if step.key:
			bottom = "%s  ·  %s +%d" % [Village.YAO[game.kinds[id]], Village.Recipes.BOOK[step.key].product, step.amount]
			if step.extra:
				bottom += "  %s +1" % step.extra
			ink = "90e0bc"
		elif step.status == "待入驻":
			bottom = "待入驻  ·  " + game.describe(b, game.tiers[i], game.site_bonus(i))
			if game.extra_product(i):
				bottom += " + 1灵草"
		else:
			ink = "ffb187"
	if moving_here:
		bottom = "取消移动" if moving == i else ("交换建筑" if b else "移到这里")
		if not valid:
			bottom = "地形不符"
		ink = GOLD if valid else "bd9484"
	txt(x + 73, y + 47, 123 if id >= 0 else 151, label, 16, MUTE)
	box(Rect2(x + 7, y + 63, 220, 29), "163236" if valid else "383434", 7)
	mid(x + 10, y + 77, 214, bottom + "  ›", 16, ink)


func draw_row(row, preview):
	var data = Village.ROWS[row]
	var r = row_summary(row)
	var y = r.position.y
	var tone = TONES[row]
	box(r, "183539", 13, "355652")
	box(Rect2(32, y + 14, 4, r.size.y - 28), tone, 2)
	if row == 1:
		var needs = preview.needs
		var weather = "寒潮" if not needs.cold_in else "晴天"
		if needs.cold_in == 1:
			weather = "下回合寒潮"
		box(r.grow(-2), "365855" if hovered(r) else "234444", 11, tone)
		mid(40, y + 20, 166, "村落 · " + weather + "  ›", 19, tone, true)
		var food = "口粮需 %d 份" % needs.need
		var fire = "篝火需 %d 木" % needs.due
		if preview.possible:
			food = "口粮  %d / %d" % [needs.fed, needs.need]
			fire = "篝火  %d / %d 木" % [needs.fuel, needs.due]
		mid(40, y + 50, 166, food, 18, "ff956d" if preview.possible and needs.fed < needs.need else PAPER)
		mid(40, y + 76, 166, fire, 18, "ff956d" if preview.possible and needs.fuel < needs.due else PAPER)
	else:
		mid(34, y + 21, 178, data[0] + " · " + data[1], 22, tone, true)
	if row == 0:
		mid(40, y + 51, 166, "八处资源  ·  两处特殊", 15, GOLD)
		line(53, y + 71, 192, y + 71, "41655c")
		mid(40, y + 90, 166, "预计采集", 16, MUTE)
		var outputs = preview.outputs[0]
		var j = 0
		for key in outputs:
			mid(41 + (j % 2) * 82, y + 116 + (j / 2) * 23, 82, "%s +%d" % [key, outputs[key]], 16, PAPER)
			j += 1
		if not outputs:
			mid(40, y + 128, 166, "暂无产出", 17, MUTE)
		var tip = "金边地块有额外产出"
		if preview.emergency:
			tip = "应急采集" + preview.emergency if preview.gathered else ("需要手牌小妖" if not game.hand else "已达目标")
		mid(40, y + 184, 166, tip, 15, tone)
		for i in Village.MOUNTAIN_SIZE:
			draw_mountain(i, preview)
		return
	if row > 1:
		var produced = []
		for k in preview.outputs[row]:
			produced.append("%s +%d" % [k, preview.outputs[row][k]])
		var cut = game.production.penalty
		mid(40, y + 50, 166, "本回合每批 −%d" % cut if cut else "本行产出", 15, "ff956d" if cut else MUTE)
		mid(40, y + 76, 166, "  ".join(produced) if produced else "暂无产出", 17, MUTE)
	var first_plot = true
	for col in Village.row_size(row):
		var i = Village.row_start(row) + col
		var t = tile(i)
		var x = t.position.x
		var id = game.slots[i]
		var glow = flash > 0 and i in game.active
		var movable = moving >= 0 and Village.row_of(moving) == row
		var focus = (
			(hovered(t) and (moving < 0 or movable))
			or (selected >= 0 and selected == id)
			or moving == i
		)
		var b = game.buildings[i]
		if not b:
			box(t, "274747" if focus else "173238", 12, GOLD if focus else "315052")
			if movable:
				mid(x, y + 48, 185, "移到这里", 19, GOLD)
			elif focus or first_plot:
				mid(x, y + 21, 185, "＋", 26, GOLD if focus else "76968b")
				mid(x, y + 49, 185, ["建设采集点", "建设村落", "厨房 / 酿酒坊", "贡品坊 / 祭坛"][row], 18, MUTE)
				var price = "%d 木材" % Village.BUILD_COST + (" 起" if row == 3 else "")
				mid(x, y + 76, 185, price, 16, GOLD if game.stock["木材"] >= Village.BUILD_COST else MUTE)
			else:
				mid(x, y + 44, 185, "＋", 32, "597c73")
				for j in 4:
					var px = x + 15 + (i * 27 + j * 41) % 151
					var py = y + 73 + (i * 11 + j * 7) % 14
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
			hut(x + 40, y + 31, row, b)
		else:
			portrait(x + 40, y + 32, game.kinds[id], 24)
		var caption = "%s · %d" % [b, game.tiers[i] + 1]
		txt(x + 78, y + 19, 100, caption, 20, PAPER, HORIZONTAL_ALIGNMENT_LEFT, true)
		var status = "待入驻"
		if b in Village.HELPERS:
			status = "主动招募" if b == "招妖幡" else "持续生效"
		if id >= 0:
			status = Village.YAO[game.kinds[id]]
		txt(x + 78, y + 45, 100, status, 17, MUTE if id < 0 else tone)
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
		box(Rect2(x + 9, y + 63, 167, 29), "405c54" if focus or row == 1 else "163236", 7)
		mid(x + 9, y + 77, 167, label + "  ›", 16, color)


func draw_seals(preview):
	var x = 1210
	var level = game.level
	box(Rect2(x, 135, 354, 508), "1e4142", 16, "816f4d")
	tower(x, 135, level)
	mid(x, 381, 354, "锁妖塔   ·   %d / 5" % level, 24, GOLD, true)
	for j in 5:
		var dx = x + 28 + j * 62
		var on = level == j
		box(Rect2(dx, 401, 51, 32), GOLD if level > j else INK, 8, GOLD if on else "47635c")
		mid(dx, 417, 51, Village.SEALS[j], 17, INK if level > j else PAPER if on else MUTE)
	if game.won():
		mid(x, 459, 354, "大王重获自由！", 26, GOLD, true)
		box(SEAL, GOLD)
		mid(x, SEAL.get_center().y, 354, "再建一座村庄", 23, INK, true)
		return
	var cost = Village.COSTS[level]
	var got = game.stock["灵力"]
	mid(x, 452, 354, "灵力   %d / %d" % [got, cost], 20)
	box(Rect2(x + 24, 469, 306, 8), INK, 4)
	if got > 0:
		box(Rect2(x + 24, 469, 306 * minf(float(got) / cost, 1), 8), "7cdbcb", 4)
	var ready = got >= cost
	box(SEAL, "69ceae" if ready else "315557", 10, PAPER if hovered(SEAL) else "52716b")
	var label = "解开「%s」" % Village.SEALS[level]
	if ready:
		label += "  ·  " + ("大王回家" if level == 4 else ("伙伴等候" if game.kinds.size() >= game.pop_limit() else "迎来伙伴"))
	mid(x, SEAL.get_center().y, 354, label, 20, INK if ready else MUTE, true)
	var tint = INK if preview.possible else MUTE
	box(END_TURN, (PAPER if hovered(END_TURN) else GOLD) if preview.possible else "294946", 12, GOLD)
	mid(x, 577, 354, "结束回合", 25, tint, true)
	var summary = "%d 座开工  ·  净变化  贡品 %+d  灵力 %+d" % [
		preview.active.size(), preview.delta["贡品"], preview.delta["灵力"]
	]
	if not preview.possible:
		summary = "暂无产出，请检查岗位与配方"
		if preview.emergency and not game.hand:
			summary = "召回一只小妖应急采集" + preview.emergency
	elif preview.gathered:
		summary = "%d 座开工  ·  应急采集%s +1" % [preview.active.size(), preview.emergency]
	if preview.possible and preview.needs.next_penalty:
		var n = preview.needs
		var missing = []
		if n.fed < n.need:
			missing.append("缺 %d 口粮" % (n.need - n.fed))
		if n.fuel < n.due:
			missing.append("缺 %d 木" % (n.due - n.fuel))
		summary = "、".join(missing) + "  ·  下回合每批 −%d" % n.next_penalty
		tint = "883a26"
	mid(x, 607, 354, summary, 16, tint)


func draw_hand():
	var cards = visible_cards()
	var info = game.message
	if moving >= 0:
		info = "移动「%s」 ·  点同一行的建筑交换位置，或点空地搬迁。Esc 取消。" % game.buildings[moving]
		if Village.row_of(moving) == 0:
			info = "移动「%s」 ·  选择兼容地块。交换时双方都须符合地形，地形加成留在原地。" % game.buildings[moving]
			for target in Village.MOUNTAIN_SIZE:
				if not hovered(tile(target)) or target == moving:
					continue
				var reason = game.move_error(moving, target)
				if reason:
					info = reason + "  请选择其他资源点。"
				else:
					info = "迁入%s  ·  %s  →  %s" % [
						game.terrain[target], game.site_effect(moving), game.site_effect(target)
					]
				break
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
		txt(1198, 771, 343, "原料 → 贡品坊 → 祭坛 → 灵力", 18, PAPER)
		txt(1198, 812, 343, "点左侧「村落」调整口粮，查看寒潮。", 17, MUTE)


func draw_dialog():
	draw_rect(Rect2(0, 0, 1600, 900), Color("081a20d9"))
	box(Rect2(198, 201, 1204, 459), "1c3c3d", 20, "967b50", 2)
	var b = game.buildings[plot]
	var title = ""
	var hint = ""
	var row = Village.row_of(plot)
	if dialog == "build":
		title = Village.ROWS[row][0] + "   /   选择建筑"
		if b:
			title = "改建「%s」  /  选择新建筑" % b
		if row == 0:
			title = "%s  /  %s  ·  %s" % [game.terrain[plot], "改建" if b else "选择建筑", game.site_effect(plot)]
		hint = "现有 %d 木材、%d 石材。" % [game.stock["木材"], game.stock["石材"]]
		if b:
			hint += "保留住户，重置为一级和默认配方，原建筑不返还材料。"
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
			hut(x + 108, 338, row, action)
			var cost = game.build_cost(action)
			var price = "%d 木材" % cost["木材"]
			if cost.has("石材"):
				price += " + %d 石材" % cost["石材"]
			mid(x, 379, 216, "建造  " + price, 16, GOLD)
			name = action
			label = game.describe(action, 0, game.site_bonus(plot))
			if game.extra_product(plot):
				label += " + 1灵草"
			if action in ["厨房", "酿酒坊", "贡品坊"]:
				var recipes = Village.Recipes.BUILDINGS[action]
				label = "%d 种配方 · %s" % [recipes.size(), Village.Recipes.BOOK[recipes[0]].product]
			if b == action:
				label = "当前建筑"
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
	box(BACK, "43655c" if BACK.has_point(pointer) else "2e504d", 10)
	mid(681, 610, 238, "取消    Esc", 18)
