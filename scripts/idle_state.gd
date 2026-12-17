extends RefCounted
## 规则与时间推进不依赖场景。界面、离线补算和自动测试使用同一套操作。
const C = preload("res://scripts/catalog.gd")
var stock := [16.0, 12.0, 0]
var jobs := [0, 1, 2, 3]
var buildings := [0, 0, 0, 0]
var tower := 1
var known := [false, false, false, false]
var research := -1
var remaining := 0.0
var route := 0
var progress := [0.0, 0.0]
var stage := 0

func reset() -> void:
	stock = [16.0, 12.0, 0]
	jobs = [0, 1, 2, 3]
	buildings = [0, 0, 0, 0]
	tower = 1
	known = [false, false, false, false]
	research = -1
	remaining = 0.0
	route = 0
	progress = [0.0, 0.0]
	stage = 0

func assign(person: int, job: int) -> bool:
	if person < 0 or person >= jobs.size() or job < 0 or job >= C.JOBS.size():
		return false
	jobs[person] = job
	return true

func switch_route() -> bool:
	if not known[2]:
		return false
	route = 1 - route
	return true

func passive(j: int) -> float:
	return C.SPIRITS[j].base + 0.5 * buildings[j] + (0.5 if known[1] else 0.0)

func rates() -> Array:
	# 无个人效率、职业倍率或偏好。每只在岗小妖固定贡献 1 单位工作量。
	return [passive(0) + jobs.count(0), passive(1) + jobs.count(1), jobs.count(2)]

func trip_reward() -> int:
	return C.ROUTES[route][2] + buildings[3]

func price(kind: String, i: int = 0) -> Array:
	match kind:
		"build":
			if i >= 0 and i < buildings.size() and buildings[i] < C.BUILDINGS[i][2].size():
				return C.BUILDINGS[i][2][buildings[i]]
		"tower":
			if tower <= C.TOWER_PRICES.size():
				return C.TOWER_PRICES[tower - 1]
		"tech":
			if i >= 0 and i < known.size() and not known[i]:
				return C.TECH[i][3]
	return []

func blocked(kind: String, i: int = 0) -> String:
	if kind == "seal":
		if stage >= C.SEALS.size():
			return "魔王已自由"
		var seal: Array = C.SEALS[stage]
		if tower < seal[1]:
			return "将锁妖塔升至 %d 级" % seal[1]
		if not known[seal[2]]:
			return "研究「%s」" % C.TECH[seal[2]][0]
		if stock[2] < seal[3]:
			return "再寻 %d 灵能" % (seal[3] - stock[2])
		return ""
	var p := price(kind, i)
	if p.is_empty():
		return "已完成"
	if kind == "tech":
		if tower < C.TECH[i][2]:
			return "需塔 %d 级" % C.TECH[i][2]
		if research != -1:
			return "研究中" if research == i else "研究占用"
	if stock[0] < p[0] or stock[1] < p[1]:
		return "材料不足"
	return ""

func perform(kind: String, i: int = 0) -> bool:
	if blocked(kind, i) != "":
		return false
	if kind == "seal":
		stock[2] -= C.SEALS[stage][3]
		stage += 1
		return true
	var p := price(kind, i)
	stock[0] -= p[0]
	stock[1] -= p[1]
	match kind:
		"build":
			buildings[i] += 1
			if i == 2:
				jobs.append(3)
		"tower":
			tower += 1
		"tech":
			research = i
			remaining = C.TECH[i][4]
	return true

func advance(seconds: float) -> Dictionary:
	var start := stock.duplicate()
	var finished := []
	if seconds > 0 and is_finite(seconds):
		# 先按旧效率算到研究完成的瞬间，再用新效率结算剩余时间。
		if research != -1:
			var part := minf(remaining, seconds)
			_produce(part)
			seconds -= part
			remaining -= part
			if remaining <= 0:
				known[research] = true
				finished.append(research)
				research = -1
		if seconds > 0:
			_produce(seconds)
	return {"gained": [stock[0]-start[0],stock[1]-start[1],stock[2]-start[2]], "finished": finished}

func _produce(seconds: float) -> void:
	var rate := rates()
	for j in 2:
		stock[j] += rate[j] * seconds
	var trip: Array = C.ROUTES[route]
	var work: float = progress[route] + rate[2] * seconds
	var trips := floori((work + 1e-9) / trip[1])
	progress[route] = maxf(0, work - trips * trip[1])
	stock[2] += trips * trip_reward()

func snapshot(now: float) -> Dictionary:
	return {"schema":2, "timestamp":now, "stock":stock.duplicate(), "jobs":jobs.duplicate(),
		"buildings":buildings.duplicate(), "tower":tower, "known":known.duplicate(),
		"research":research, "remaining":remaining, "route":route,
		"progress":progress.duplicate(), "stage":stage}

func _number(v: Variant, high: float, low: float = 0.0, whole: bool = true) -> bool:
	return (v is int or v is float) and is_finite(v) and v >= low and v <= high and (not whole or v == floor(v))

func restore(d: Dictionary) -> bool:
	# 先校验所有字段，坏档不得部分覆盖现有游戏。
	if d.get("schema") != 2 or not _number(d.get("timestamp"), 1e12, 0, false):
		return false
	for key in ["stock","jobs","buildings","known","progress"]:
		if not d.get(key) is Array:
			return false
	if d.stock.size()!=3 or d.buildings.size()!=4 or d.known.size()!=4 or d.progress.size()!=2:
		return false
	if not _number(d.get("tower"),3,1) or not _number(d.get("stage"),3) or not _number(d.get("route"),1):
		return false
	if not _number(d.get("research"),3,-1) or not _number(d.get("remaining"),24,0,false):
		return false
	for i in 4:
		if not _number(d.buildings[i],2) or not d.known[i] is bool:
			return false
		if d.known[i] and d.tower < C.TECH[i][2]:
			return false
	if d.jobs.size() != 4 + d.buildings[2] or (d.route == 1 and not d.known[2]):
		return false
	for j in d.jobs:
		if not _number(j,3):
			return false
	for i in 3:
		if not _number(d.stock[i],1e15,0,i==2):
			return false
	for i in 2:
		if not _number(d.progress[i],C.ROUTES[i][1],0,false) or d.progress[i] >= C.ROUTES[i][1]:
			return false
	for i in int(d.stage):
		if not d.known[C.SEALS[i][2]] or d.tower < C.SEALS[i][1]:
			return false
	var r := int(d.research)
	if r == -1:
		if d.remaining != 0:
			return false
	elif d.known[r] or d.tower < C.TECH[r][2] or d.remaining <= 0 or d.remaining > C.TECH[r][4]:
		return false
	stock = [float(d.stock[0]), float(d.stock[1]), int(d.stock[2])]
	jobs = d.jobs.map(func(v): return int(v))
	buildings = d.buildings.map(func(v): return int(v))
	tower = int(d.tower)
	stage = int(d.stage)
	route = int(d.route)
	known = d.known.duplicate()
	research = r
	remaining = float(d.remaining)
	progress = d.progress.duplicate()
	return true
