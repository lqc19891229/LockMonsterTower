extends RefCounted

const Battle = preload("res://game/battle.gd")
const Data = preload("res://data/combat.gd")
const EXIT = Rect2(1393, 23, 174, 51)
const ACTION = Rect2(1280, 589, 272, 60)
const SECONDARY = Rect2(1280, 524, 131, 47)
const EXTRA = Rect2(1421, 524, 131, 47)
const ROSTER = Rect2(32, 686, 1536, 194)
const PREV = Rect2(1358, 696, 56, 36)
const NEXT = Rect2(1497, 696, 56, 36)
const PAGE_SIZE = 8
const BEAT = 0.52
const JADE = "85e2bb"
const CORAL = "ffab83"
const CAPTAINS = ["土地公", "千里眼", "雷公", "天将", "托塔天王"]

var battle
var selected = -1
var page = 0
var paused = false
var speed = 1
var time = 0.0
var impact = 0.0
var forecast = {}


func open(kinds):
	if battle == null:
		battle = Battle.new(kinds)
	else:
		# 村民编号只增不减，保留本局上次布阵。
		battle.roster = kinds.duplicate()
		battle.reset()
	selected = -1
	paused = false
	page = 0
	impact = 0.0


func setup():
	return battle.phase == Battle.Phase.SETUP


func running():
	return battle.phase == Battle.Phase.RUNNING


func update(delta):
	if paused or (not running() and impact <= 0):
		return false
	impact = maxf(0, impact - delta * speed)
	if running():
		time += delta * speed
		while time >= BEAT and running():
			time -= BEAT
			battle.step()
			impact = BEAT
	return true


func trial_rect(i):
	return Rect2(47, 166 + i * 97, 254, 86)


func slot_rect(side, i):
	var row = 1 - i / 3 if side == 1 else 2 + i / 3
	return Rect2(403 + i % 3 * 275, [119, 241, 419, 541][row], 262, 110)


func reserve_rect(id):
	return Rect2(47 + (id % PAGE_SIZE) * 190, 743, 180, 121)


func visible():
	return range(page * PAGE_SIZE, mini((page + 1) * PAGE_SIZE, battle.roster.size()))


func slot_at(p):
	for i in 6:
		if slot_rect(0, i).has_point(p):
			return i
	return -1


func unit_at(p):
	if not setup():
		return -1
	var slot = slot_at(p)
	if slot >= 0:
		return battle.formation[slot]
	for id in visible():
		if reserve_rect(id).has_point(p):
			return id
	return -1


func remove(p):
	var id = unit_at(p)
	if id >= 0:
		battle.place(id, -1)
	selected = -1


func drop(id, p):
	if not setup():
		return
	var slot = slot_at(p)
	if slot >= 0 or ROSTER.has_point(p):
		battle.place(id, slot)
	selected = -1


func click(ui, p):
	if EXIT.has_point(p):
		ui.dismiss()
		return
	if ACTION.has_point(p):
		if setup():
			if battle.start():
				selected = -1
				time = BEAT * 0.65
				paused = false
		elif running():
			battle.resolve()
			impact = 0.0
			paused = false
		else:
			battle.reset()
			impact = 0.0
		return
	if running():
		if SECONDARY.has_point(p):
			paused = not paused
		if EXTRA.has_point(p):
			speed = 3 if speed == 1 else 1
		return
	if not setup():
		return
	if SECONDARY.has_point(p):
		battle.recommend()
		selected = -1
		return
	if EXTRA.has_point(p):
		battle.formation.fill(-1)
		battle.reset()
		selected = -1
		return
	if PREV.has_point(p) or NEXT.has_point(p):
		page = clampi(page + (1 if NEXT.has_point(p) else -1), 0, (battle.roster.size() - 1) / PAGE_SIZE)
		return
	for i in Data.TRIALS.size():
		if trial_rect(i).has_point(p):
			battle.choose(i)
			selected = -1
			return
	var slot = slot_at(p)
	if slot >= 0 and selected >= 0:
		battle.place(selected, slot)
		selected = -1
	else:
		var id = unit_at(p)
		selected = id if id != selected else -1


func button(ui, rect, label, main = false, active = true):
	var hover = active and rect.has_point(ui.pointer)
	var bg = "41645c" if hover else "25474a"
	if main:
		bg = "ffe2a6" if hover else ui.GOLD
	var color = ui.INK if main else ui.PAPER
	ui.box(rect, bg if active else "1c383c", 10, ui.GOLD if hover else "496763")
	ui.mid(rect.position.x + 3, rect.get_center().y, rect.size.x - 6, label, 23 if main else 18, color if active else ui.MUTE, main)


func hover_hit(point):
	if setup():
		for side in 2:
			for i in 6:
				if slot_rect(side, i).has_point(point):
					return battle.preview_hit(side, i)
	return {}


func draw(ui):
	forecast = hover_hit(ui.pointer) if not ui.dragging and selected < 0 else {}
	ui.draw_rect(Rect2(0, 0, 1600, 900), Color("0e262b"))
	ui.box(Rect2(0, 0, 1600, 94), "18373a", 0)
	ui.txt(38, 46, 181, "演武场", 37, ui.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui.line(206, 28, 206, 67, "54706a")
	ui.txt(234, 47, 320, "试战   /   " + Data.TRIALS[battle.trial].name, 24, ui.PAPER, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui.txt(648, 47, 697, "试战不推进月份，不改变岗位、库存或天界警戒。", 18, ui.MUTE, HORIZONTAL_ALIGNMENT_RIGHT)
	button(ui, EXIT, "返回妖村   Esc")
	draw_trials(ui)
	ui.box(Rect2(333, 105, 914, 563), "15363a", 16, "48625c")
	for side in [1, 0]:
		for i in 6:
			draw_slot(ui, side, i)
	var message = "布阵中" if setup() else ("准备交手" if not battle.round_no else "第 %d 轮" % battle.round_no)
	var tint = ui.GOLD
	if running() and paused:
		message += "  ·  暂停"
	elif not running() and not setup():
		var win = battle.phase == Battle.Phase.VICTORY
		message = "试战胜利" if win else "试战落败"
		tint = JADE if win else CORAL
	ui.line(369, 385, 658, 385, "58726a")
	ui.line(922, 385, 1212, 385, "58726a")
	for x in [662, 918]:
		ui.poly(x, 385, [-6, 0, 0, -5, 6, 0, 0, 5], ui.GOLD)
	ui.mid(675, 385, 230, message, 26, tint, true)
	draw_sidebar(ui)
	if setup():
		draw_roster(ui)
	else:
		draw_scores(ui)
	if impact > 0:
		draw_hit(ui)
	if ui.dragging and ui.pressed >= 0 and setup():
		ui.portrait(ui.pointer.x, ui.pointer.y, battle.roster[ui.pressed], 34)


func draw_trials(ui):
	ui.box(Rect2(32, 105, 284, 563), "183539", 16, "395854")
	ui.txt(54, 135, 236, "选择对手" if setup() else "本场对手", 23, ui.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	for i in Data.TRIALS.size():
		var r = trial_rect(i)
		var x = r.position.x
		var y = r.position.y
		var active = i == battle.trial
		var hover = setup() and r.has_point(ui.pointer)
		ui.box(r, "3d4b41" if active or hover else "102d31", 11, ui.GOLD if active else "365652", 2 if active else 1)
		enemy_icon(ui, x + 42, y + 44, CAPTAINS[i])
		ui.txt(x + 86, y + 28, 159, Data.TRIALS[i].name, 21, ui.PAPER if active or setup() else ui.MUTE, HORIZONTAL_ALIGNMENT_LEFT, true)
		for j in 5:
			ui.poly(x + 94 + 18 * j, y + 60, [0, -7, 6, 0, 0, 7, -6, 0], ui.GOLD if j <= i else "495f5c")
		ui.mid(x + 185, y + 60, 59, "%d 人" % (6 - Data.TRIALS[i].slots.count("")), 16, ui.MUTE)


func draw_slot(ui, side, i):
	var r = slot_rect(side, i)
	var x = r.position.x
	var y = r.position.y
	var unit = battle.teams[side][i]
	var color = CORAL if side else JADE
	if i % 3 == 0:
		ui.mid(338, y + 40, 59, "天界" if side else "妖村", 17, color, true)
		ui.mid(338, y + 69, 59, "前排" if i < 3 else "后排", 16, ui.MUTE)
	var focus = not side and setup() and r.has_point(ui.pointer)
	var edge = "805140" if side else "44776d"
	var fill = "472f31" if side else "214743"
	if not unit:
		ui.box(r, "29504c" if focus else "102a30", 12, ui.GOLD if focus else "304f50")
		var empty = "＋  布阵" if not side and setup() else "—"
		ui.mid(x, y + 54, 262, empty, 19, ui.GOLD if focus else "597975")
		return
	var down = unit.hp == 0
	var hot = focus or (not side and selected == unit.id)
	if forecast:
		if forecast.side == side and forecast.source == i:
			hot = true
		elif forecast.side != side and forecast.dest == i:
			hot = true
			fill = "67413b"
	if impact > 0:
		var last = battle.history.back()
		if last.side == side and last.source == i:
			hot = true
		elif last.side != side and last.dest == i:
			fill = "75453f"
			edge = "ff896d"
	ui.box(r, "1b2c31" if down else fill, 12, ui.GOLD if hot else edge, 2 if hot else 1)
	if side:
		enemy_icon(ui, x + 43, y + 51, unit.name)
	else:
		ui.portrait(x + 43, y + 51, unit.kind, 30)
	ui.txt(x + 84, y + 23, 110, unit.name, 21, ui.MUTE if down else ui.PAPER, HORIZONTAL_ALIGNMENT_LEFT, true)
	var hp = "%d/%d" % [unit.hp, unit.max_hp]
	ui.txt(x + 179, y + 23, 67, hp, 18, color, HORIZONTAL_ALIGNMENT_RIGHT)
	ui.box(Rect2(x + 84, y + 43, 162, 9), ui.INK, 4)
	if unit.hp:
		ui.box(Rect2(x + 84, y + 43, 162.0 * unit.hp / unit.max_hp, 9), color, 4)
	var stats = "攻 %d    防 %d" % [unit.atk, unit.defense]
	ui.txt(x + 84, y + 78, 160, "已倒下" if down else stats, 18, ui.MUTE if down else ui.PAPER)
	var tag = "天%d" % (i + 1) if side else "%02d" % (unit.id + 1)
	ui.mid(x + 8, y + 94, 70, tag, 14, ui.MUTE)


func draw_sidebar(ui):
	ui.box(Rect2(1264, 105, 304, 563), "183539", 16, "395854")
	if setup():
		ui.txt(1286, 139, 256, "出战   %d / 6" % battle.alive(0).size(), 25, ui.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
		var lines = [
			"布阵", "点击小妖再点格子，或直接拖动。", "场内可交换，右键撤下。",
			"交手顺序", "双方交替攻击，每轮轮换先手。", "优先前排，同排优先同列。",
			"伤害", "攻击减防御，每击至少 1 点。", "生命归零后退出本场试战。"
		]
		for j in lines.size():
			var title = j % 3 == 0
			ui.txt(1286, 194 + (j / 3) * 110 + j % 3 * 31, 261, lines[j], 19 if title else 17, JADE if title else ui.PAPER)
		button(ui, SECONDARY, "推荐布阵")
		button(ui, EXTRA, "全部撤下")
		button(ui, ACTION, "开始试战", true, not battle.alive(0).is_empty())
		return
	ui.txt(1285, 137, 260, "战报    /    第 %d 轮" % battle.round_no, 23, ui.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	var count = battle.history.size()
	for j in mini(count, 6):
		var hit = battle.history[count - 1 - j]
		var src = unit_label(hit.side, hit.source)
		var dest = unit_label(1 - hit.side, hit.dest)
		var y = 189 + j * 55
		ui.line(1283, y - 26, 1549, y - 26, "345555")
		ui.txt(1286, y, 199, "%s → %s" % [src, dest], 17, CORAL if hit.side else JADE)
		ui.mid(1488, y, 64, "击倒" if hit.down else "−%d" % hit.damage, 17, ui.GOLD if hit.down else ui.PAPER)
	if running():
		button(ui, SECONDARY, "继续" if paused else "暂停")
		button(ui, EXTRA, "%d 倍速" % speed)
		button(ui, ACTION, "直接结算", true)
	else:
		ui.mid(1280, 546, 272, "我方存活 %d    敌方存活 %d" % [battle.alive(0).size(), battle.alive(1).size()], 18, ui.PAPER)
		button(ui, ACTION, "重新布阵", true)


func unit_label(side, slot):
	var unit = battle.teams[side][slot]
	var number = slot + 1 if side else unit.id + 1
	return "%s%d" % [unit.name, number]


func draw_roster(ui):
	ui.box(ROSTER, "17393a", 15, "47655e")
	ui.txt(52, 714, 205, "全村小妖", 22, ui.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	var prompt = "在岗小妖也可参战。悬停场上单位，查看按当前阵型会攻击谁。"
	if forecast:
		var src = unit_label(forecast.side, forecast.source)
		var dest = unit_label(1 - forecast.side, forecast.dest)
		prompt = "按当前站位，%s 将优先攻击 %s，造成 %d 点伤害。" % [src, dest, forecast.damage]
	elif selected >= 0:
		prompt = "已选 %02d 号%s，点击妖村前排或后排放置。" % [selected + 1, battle.Village.YAO[battle.roster[selected]]]
	ui.txt(240, 714, 990, prompt, 18, ui.PAPER)
	if battle.roster.size() > PAGE_SIZE:
		button(ui, PREV, "‹", false, page > 0)
		button(ui, NEXT, "›", false, (page + 1) * PAGE_SIZE < battle.roster.size())
		ui.mid(1414, 714, 83, "%d / %d" % [page + 1, 1 + (battle.roster.size() - 1) / PAGE_SIZE], 16)
	for id in visible():
		var r = reserve_rect(id)
		var kind = battle.roster[id]
		var slot = battle.formation.find(id)
		var stats = Data.ALLIES[kind]
		var x = r.position.x
		var y = r.position.y
		var active = id == selected or r.has_point(ui.pointer)
		ui.box(r, "fff1d1" if active else "ead9b6", 11, ui.GOLD if active else "94794d", 2)
		ui.portrait(x + 35, y + 38, kind, 25)
		ui.txt(x + 70, y + 25, 105, battle.Village.YAO[kind], 21, ui.INK, HORIZONTAL_ALIGNMENT_LEFT, true)
		var state = "候选" if slot < 0 else ("前排" if slot < 3 else "后排")
		ui.txt(x + 70, y + 54, 100, "%02d  ·  %s" % [id + 1, state], 16, "236356" if slot >= 0 else "725938")
		ui.box(Rect2(x + 8, y + 78, 164, 33), ui.INK, 7)
		ui.mid(x + 8, y + 94, 164, "命 %d  攻 %d  防 %d" % stats, 16, JADE if slot >= 0 else ui.PAPER)


func draw_scores(ui):
	ui.box(ROSTER, "17393a", 15, "47655e")
	ui.txt(51, 719, 350, "妖村战绩    /    本场累计", 21, ui.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui.txt(800, 719, 740, "实际伤害不计入超出目标生命的部分。", 17, ui.MUTE, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 6:
		var unit = battle.teams[0][i]
		if not unit:
			continue
		var x = 49 + i * 252
		ui.box(Rect2(x, 748, 242, 110), ui.INK, 10)
		ui.portrait(x + 42, 800, unit.kind, 29)
		ui.txt(x + 83, 782, 145, "%02d  %s" % [unit.id + 1, unit.name], 19, ui.PAPER)
		ui.txt(x + 83, 823, 149, "伤害 %d    击倒 %d" % [unit.damage, unit.kills], 17, JADE)


func draw_hit(ui):
	var hit = battle.history.back()
	var src = slot_rect(hit.side, hit.source).position + Vector2(43, 51)
	var dest = slot_rect(1 - hit.side, hit.dest).position + Vector2(43, 51)
	var t = 1.0 - impact / BEAT
	var tint = CORAL if hit.side else JADE
	if t < 0.46:
		var tail = src.lerp(dest, t / 0.46)
		ui.line(tail.x, tail.y, dest.x, dest.y, tint, 3)
		for d in [-1, 1]:
			ui.line(dest.x - 13, dest.y + d * 13, dest.x + 13, dest.y - d * 13, ui.PAPER, 4)
	var y = dest.y - 27 - t * 16
	ui.box(Rect2(dest.x - 29, y - 17, 58, 34), "8c372e", 9, CORAL)
	ui.mid(dest.x - 29, y, 58, "−%d" % hit.damage, 22, ui.PAPER, true)


# 敌方头像使用与小妖相同尺寸的圆形徽章，以冠饰、盔缨和面纹区分兵种。
func enemy_icon(ui, x, y, name):
	var leader = name in CAPTAINS
	var metal = ui.GOLD if leader else "a8c5cd"
	var cloth = "bc5140" if leader else "3e6a7e"
	var beast = name in ["雷兽", "雷公"]
	var face = "a499d5" if beast else "efbc92"
	ui.dot(x, y, 32, ui.INK)
	ui.dot(x, y, 30, metal)
	ui.dot(x, y, 27, "463346" if beast else "522f2e")
	ui.dot(x, y + 4, 20, face)
	if name == "土地公":
		ui.dot(x, y + 16, 13, "fff2db")
		for d in [-1, 1]:
			ui.dot(x + d * 17, y + 1, 7, "fff2db")
			ui.line(x, y + 10, x + d * 16, y + 15, "fff2db", 6)
		ui.dot(x, y - 14, 15, cloth)
		ui.line(x - 21, y - 9, x + 21, y - 9, metal, 5)
		ui.dot(x, y - 26, 4, ui.GOLD)
	elif beast:
		for d in [-1, 1]:
			ui.poly(x, y, [d * 7, -11, d * 25, -26, d * 21, -3], ui.GOLD)
			ui.poly(x, y, [d * 4, 10, d * 15, 8, d * 9, 19], "fff1d6")
		ui.poly(x, y, [-2, -22, 7, -22, 2, -14, 7, -14, -4, -4, -1, -12, -6, -12], ui.GOLD)
		if name == "雷公":
			ui.poly(x, y, [-7, 7, 7, 7, 0, 17], "e8a446")
	else:
		if name in ["天将", "托塔天王"]:
			ui.poly(x, y, [-20, -5, -24, -26, -10, -19, 0, -32, 10, -19, 24, -26, 20, -5], metal)
			ui.line(x - 21, y - 10, x + 21, y - 10, cloth, 4)
			ui.poly(x, y, [-14, 12, 0, 16, 14, 12, 0, 29], "492e2a")
			ui.dot(x, y - 17, 5, "d04c42" if name == "托塔天王" else JADE)
		else:
			ui.dot(x, y - 12, 15, cloth)
			ui.poly(x, y, [-5, -22, -6, -30, 12, -33, 4, -23], "d56b4c")
			ui.line(x - 21, y - 7, x + 21, y - 7, metal, 6)
			for d in [-1, 1]:
				ui.line(x + 19 * d, y - 7, x + 21 * d, y + 11, cloth, 7)
		if name == "千里眼":
			ui.dot(x, y - 10, 7, ui.PAPER)
			ui.dot(x, y - 10, 4, ui.INK)
		if name in ["天界斥候", "神射手"]:
			ui.poly(x, y, [-18, 9, 0, 6, 18, 9, 0, 26], "813849" if name == "神射手" else "294e60")
	for d in [-1, 1]:
		ui.dot(x + d * 8, y + 4, 3, "352524")
		ui.line(x + d * 4, y, x + d * 14, y - 4, "fff2db" if name == "土地公" else "54312e", 3)
