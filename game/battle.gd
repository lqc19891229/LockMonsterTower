extends RefCounted

const Village = preload("res://game/village.gd")
const Data = preload("res://data/combat.gd")
const SLOTS = 6
const COLS = 3
enum Phase { SETUP, RUNNING, VICTORY, DEFEAT }

var roster = []
var formation = [-1, -1, -1, -1, -1, -1]
var trial = 0
var phase = Phase.SETUP
var teams = [[], []]
var round_no = 0
var history = []
var order = []


# 仅接收村民种类快照。以村民编号区分同种小妖，不持有村庄、岗位或库存引用。
func _init(kinds):
	roster = kinds.duplicate()
	recommend()


func choose(index):
	if phase != Phase.SETUP or index < 0 or index >= Data.TRIALS.size():
		return false
	trial = index
	reset()
	return true


func recommend():
	if phase != Phase.SETUP:
		return
	var ids = range(roster.size())
	ids.sort_custom(func(a, b):
		var x = Data.ALLIES[roster[a]]
		var y = Data.ALLIES[roster[b]]
		var diff = (x[0] + x[2] * 4) - (y[0] + y[2] * 4)
		return diff > 0 if diff else a < b
	)
	formation.fill(-1)
	var front = mini(3, (ids.size() + 1) / 2)
	for i in front:
		formation[[1, 0, 2][i]] = ids.pop_front()
	ids.sort_custom(func(a, b):
		var diff = Data.ALLIES[roster[a]][1] - Data.ALLIES[roster[b]][1]
		return diff > 0 if diff else a < b
	)
	for i in mini(3, ids.size()):
		formation[[4, 3, 5][i]] = ids[i]
	reset()


# 从候选区换入时，被替换的小妖退回候选区。场内拖动可交换。
func place(id, slot):
	if phase != Phase.SETUP or id < 0 or id >= roster.size() or slot < -1 or slot >= SLOTS:
		return false
	var old = formation.find(id)
	if old == slot:
		return false
	if old >= 0:
		formation[old] = formation[slot] if slot >= 0 else -1
	if slot >= 0:
		formation[slot] = id
	reset()
	return true


func fighter(label, stats, id = -1, kind = -1):
	return {
		"name": label, "id": id, "kind": kind, "hp": stats[0], "max_hp": stats[0],
		"atk": stats[1], "defense": stats[2], "damage": 0, "kills": 0
	}


func reset():
	phase = Phase.SETUP
	round_no = 0
	history.clear()
	order.clear()
	teams = [[], []]
	for i in SLOTS:
		var id = formation[i]
		var ally = {}
		if id >= 0:
			var kind = roster[id]
			ally = fighter(Village.YAO[kind], Data.ALLIES[kind], id, kind)
		teams[0].append(ally)
		var name = Data.TRIALS[trial].slots[i]
		teams[1].append(fighter(name, Data.ENEMIES[name]) if name else {})


func alive(side):
	var units = []
	for i in SLOTS:
		var unit = teams[side][i]
		if unit and unit.hp > 0:
			units.append(i)
	return units


func start():
	if phase != Phase.SETUP or not alive(0):
		return false
	phase = Phase.RUNNING
	return true


func next_round():
	round_no += 1
	var first = (round_no - 1) % 2
	var living = [alive(0), alive(1)]
	for i in maxi(living[0].size(), living[1].size()):
		for side in [first, 1 - first]:
			if i < living[side].size():
				order.append([side, living[side][i]])


func target(side, column):
	# 同排优先同列，其次最近列，平距优先左侧。前排全部倒下后才可打后排。
	var best = -1
	var score = SLOTS
	for i in alive(side):
		var distance = (i / COLS) * COLS + absi(i % COLS - column)
		if distance < score:
			score = distance
			best = i
	return best


# 布阵悬停预览和战斗共用同一套选敌、护甲与伤害上限规则。
func preview_hit(side, slot):
	var src = teams[side][slot]
	if not src or src.hp <= 0:
		return {}
	var dest = target(1 - side, slot % COLS)
	if dest < 0:
		return {}
	var unit = teams[1 - side][dest]
	var damage = mini(unit.hp, maxi(1, src.atk - unit.defense))
	return {
		"round": round_no, "side": side, "source": slot, "dest": dest,
		"damage": damage, "down": unit.hp == damage
	}


func step():
	if phase != Phase.RUNNING:
		return {}
	while true:
		if order.is_empty():
			next_round()
		var move = order.pop_front()
		var side = move[0]
		var slot = move[1]
		var attacker = teams[side][slot]
		if attacker.hp == 0:
			continue
		var hit = preview_hit(side, slot)
		var defender = teams[1 - side][hit.dest]
		defender.hp -= hit.damage
		attacker.damage += hit.damage
		if hit.down:
			attacker.kills += 1
			if not alive(1 - side):
				phase = Phase.VICTORY if side == 0 else Phase.DEFEAT
		history.append(hit)
		return hit


func resolve():
	while phase == Phase.RUNNING:
		step()
