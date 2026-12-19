extends RefCounted

const BADGE = Rect2(1210, 160, 354, 100)
const CLOSE = Rect2(1120, 154, 120, 43)
const METHODS = [Rect2(363, 588, 427, 91), Rect2(810, 588, 427, 91)]
const COLORS = ["9fdbbc", "dcc98a", "ffb677", "ff976d", "ff836f", "ff7766"]
const RULES = ["每季末 +2", "每只小妖 +1", "每座 +1", "二级 +1，三级 +2", "依次 +3、4、5、8", "每年一次 −5"]


func bar(ui, x, y, width, alert):
	ui.box(Rect2(x, y, width, 10), "102529", 5)
	if alert.value:
		ui.box(Rect2(x, y, width * alert.value / 100.0, 10), COLORS[alert.stage()], 5)
	for j in range(1, 5):
		var dx = x + width * j / 5
		ui.line(dx, y, dx, y + 10, "102529", 2)


func badge(ui, preview):
	var g = ui.game
	var a = g.alert
	var tone = COLORS[a.stage()]
	var focus = ui.hovered(BADGE) and not g.locked()
	var bg = "512f32" if a.besieged() else "243d40"
	ui.box(BADGE, bg, 13, ui.PAPER if focus else tone)
	ui.txt(1226, 184, 98, "天界警戒", 21, ui.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui.mid(1323, 184, 101, "%d / 100" % a.value, 20, ui.PAPER)
	ui.mid(1431, 184, 118, a.STAGES[a.stage()], 20, tone, true)
	bar(ui, 1227, 203, 320, a)
	var note = ""
	var action = "隐匿妖气 ›" if not a.hide_error(preview.calendar.year) else "警戒详情 ›"
	if a.besieged():
		note = "围剿还剩 %d 个月" % a.left(g.turns)
	elif preview.alert_gain:
		note = "本月季末 +%d，警戒将达 %d" % [preview.alert_gain, a.value + preview.alert_gain]
	else:
		var next = a.stage() + 1
		note = "距%s %d 点" % [a.STAGES[next], next * a.STEP - a.value]
	if g.locked():
		ui.mid(1226, 235, 322, "大王归来" if g.won() else "围剿期限已到", 18, tone)
		return
	ui.txt(1227, 235, 196, note, 17, tone if a.besieged() else ui.PAPER)
	ui.box(Rect2(1431, 220, 118, 30), "47605a" if focus else ui.INK, 7)
	ui.mid(1431, 235, 118, action, 17, ui.GOLD)


func draw(ui):
	var g = ui.game
	var a = g.alert
	var tone = COLORS[a.stage()]
	ui.draw_rect(Rect2(0, 0, 1600, 900), Color("071a20de"))
	ui.box(Rect2(320, 120, 960, 660), "193b3d", 20, "987e55", 2)
	ui.txt(362, 175, 735, "天界警戒   /   %d 点  ·  %s" % [a.value, a.STAGES[a.stage()]], 30, tone, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui.box(CLOSE, "426860" if CLOSE.has_point(ui.pointer) else "27484a", 9, "50746d")
	ui.mid(1120, 175, 120, "关闭", 19)
	bar(ui, 365, 225, 870, a)
	for j in 6:
		var x = 365 + j * 174
		ui.mid(x - 62, 257, 124, str(j * a.STEP), 16, ui.MUTE)
		ui.mid(x - 62, 282, 124, a.STAGES[j], 18, tone if j == a.stage() else ui.MUTE, j == a.stage())
	for j in 6:
		var x = 363 + (j % 2) * 447
		var y = 333 + (j / 2) * 48
		var source = a.totals.keys()[j]
		ui.box(Rect2(x, y - 20, 427, 40), ui.INK, 7)
		ui.txt(x + 18, y, 71, source, 19, ui.PAPER)
		ui.txt(x + 94, y, 209, RULES[j], 17, ui.MUTE)
		ui.mid(x + 306, y, 108, "累计 %+d" % a.totals[source], 17, ui.GOLD)
	ui.txt(364, 478, 872, "移建和改建不增加警戒，拆除不返还。等候的小妖在入村时计入。", 17, ui.MUTE)
	ui.line(364, 506, 1236, 506, "47655e")
	if a.besieged():
		ui.mid(360, 557, 880, "天兵已经出发  ·  剩余 %d 个月" % a.left(g.turns), 30, tone, true)
		ui.mid(360, 619, 880, "解开余下 %d 层还差 %d 灵力" % [5 - g.level, maxi(0, g.remaining_spirit() - g.stock["灵力"])], 24)
		ui.mid(360, 695, 880, "围剿期间无法隐匿。最后一个月结算后若灵力足够，仍可手动解封。", 19, ui.MUTE)
		return
	var reason = a.hide_error(g.calendar().year)
	ui.txt(363, 548, 220, "隐匿妖气", 25, ui.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	var hint = "本年可用一次，选择一种消耗后警戒降至 %d。" % maxi(0, a.value - a.REDUCTION)
	ui.txt(553, 548, 684, reason if reason else hint, 19, ui.PAPER)
	for j in 2:
		var rect = METHODS[j]
		var cost = a.COSTS[j]
		var can = not g.hide_error(j)
		var hover = can and rect.has_point(ui.pointer)
		var fill = "426860" if hover else "29534f"
		ui.box(rect, fill if can else ui.INK, 12, ui.GOLD if can else "42605b")
		var label = "消耗 " + g.material_label(cost)
		ui.mid(rect.position.x, 615, 427, label, 21, ui.GOLD if can else ui.MUTE, true)
		var stock = "现有 " + g.material_label(cost, g.stock)
		ui.mid(rect.position.x, 652, 427, stock, 17, ui.MUTE if g.can_afford(cost) else "ffab89")
	ui.mid(360, 731, 880, "警戒达到 100 点立即触发最终围剿。此后无法隐匿，须在 3 个月内救出大王。", 18, "ffac88")


func click(ui, point):
	if CLOSE.has_point(point):
		ui.dismiss()
		return
	for j in METHODS.size():
		if METHODS[j].has_point(point) and not ui.game.hide_error(j):
			ui.spend(ui.game.alert.COSTS[j], ui.game.hide_aura.bind(j))
			return
