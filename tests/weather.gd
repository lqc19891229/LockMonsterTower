extends SceneTree

const Fixture = preload("res://tests/fixture.gd")
const Village = preload("res://game/village.gd")
const Weather = preload("res://data/weather.gd")
const Management = preload("res://ui/management.gd")
var checks = 0
var failures = 0


func check(ok, label):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _initialize():
	test_rates()
	test_forecasts()
	test_batches()
	test_winter()
	print("Weather checks: ", checks, ", failures: ", failures)
	quit(1 if failures else 0)


func test_rates():
	for season in 4:
		var counts = {}
		for roll in 200:
			var name = Weather.pick(season, roll)
			counts[name] = counts.get(name, 0) + 1
		check(counts.size() == 4 and counts["普通天气"] == 80, "normal 40%")
		var pool = Weather.POOLS[season]
		check(counts[pool[0]] == 35 and counts[pool[1]] == 35, "each benefit 17.5%")
		check(counts[pool[2]] == 50, "adverse 25%")


func test_forecasts():
	var seen = {}
	for n in 32:
		var g = Village.new(n)
		var same = Village.new(n)
		var before = g.calendar()
		check(not g.end_turn() and g.calendar() == before, "idle forecast")
		g.move_unit(0, g.buildings.find("伐木场"))
		g.stock["熟食"] = 200
		g.stock["木材"] = 200
		for month in 36:
			var cal = g.calendar()
			same.turns = month
			check(cal == same.calendar(), "same seed despite different actions")
			check(cal.remaining == 3 - month % 3, "time until forecast")
			check(cal.winter_known == (month % 12 >= 6), "winter forecast horizon")
			check(cal.forecast.season == (cal.season + 1) % 4, "next season")
			seen[cal.weather.name] = true
			var preview = g.simulate()
			check(preview.calendar == cal and g.simulate() == preview, "stable preview")
			check(g.end_turn() and g.stock == preview.stock, "commit preview")
			var after = g.calendar()
			if cal.remaining == 1:
				check(cal.forecast == after.weather, "forecast becomes current, including new year")
			else:
				check(cal.weather == after.weather and cal.forecast == after.forecast, "stable quarter")
	check(seen.size() == 13, "ordinary and all twelve seasonal conditions")


func test_batches():
	# 格号与该天气下的实际产量。狐狸精只在祭坛有专长。
	var cases = {
		"春雨绵绵": {2: 5}, "百花齐放": {1: 4, 4: 5}, "山间迷雾": {3: 1},
		"雨水充沛": {1: 6, 2: 4}, "草木繁茂": {0: 5}, "烈日炎炎": {2: 2},
		"五谷丰登": {2: 7}, "蝗灾": {1: 3, 2: 4},
		"秋高气爽": {13: 8, 14: 4, 15: 3, 16: 3, 17: 4, 18: 2},
		"灵气涌动": {19: 4}
	}
	var management = Management.new()
	var g = Fixture.village()
	for key in ["木材", "石材", "木板", "石砖", "熟食", "粮食", "贡品"]:
		g.stock[key] = 50
	var buildings = {3: "采石场", 4: "采药棚", 14: "酿酒坊", 15: "锯木坊", 16: "石匠坊", 17: "木器坊"}
	for i in buildings:
		check(g.build(i, buildings[i]), "build " + buildings[i])
	for season in 4:
		g.turns = 3 * season
		for n in 128:
			g.map_seed = n
			var name = g.calendar().weather.name
			if not cases.has(name):
				continue
			for i in cases[name]:
				g.move_unit(3, i)
				var step = g.simulate().details[i]
				var amount = cases[name][i]
				check(step.amount == amount, name + " " + g.buildings[i])
				var label = management.effect(g, g.buildings[i], step.key, 0, g.worker_bonus(i))
				check(label.ends_with("%d%s" % [amount, g.Recipes.BOOK[step.key].product]), "upgrade panel")
				if i == 13:
					g.production.penalty = 2
					check(g.simulate().details[i].amount == 6, "season + weather − shortage")
					g.production.penalty = 0
				if i == 1 and name == "百花齐放":
					g.terrain[i] = "灵桃林"
					var fruit = g.simulate()
					check(fruit.details[i].amount == 5 and fruit.delta["灵草"] == 1, "fixed byproduct")
					g.terrain[i] = "野果丛"
			cases.erase(name)
	check(cases.is_empty(), "tested all weather output rules")


func test_winter():
	var rates = {"暖冬": 2, "普通天气": 3, "灵气涌动": 3, "暴雪": 5}
	for n in 128:
		var g = Fixture.village()
		g.map_seed = n
		g.turns = 8
		var autumn = g.calendar()
		var name = autumn.forecast.name
		if not rates.has(name):
			continue
		var rate = rates[name]
		check(autumn.fuel == 1 and autumn.winter_fuel == rate * 3, "September estimate")
		g.stock["木材"] = rate * 3  # 九月烧 1 木，十二月恰好缺 1 木。
		g.stock["熟食"] = 16
		g.move_unit(1, 2)
		g.end_turn()
		for month in 3:
			var preview = g.simulate()
			check(preview.calendar.winter_fuel == (3 - month) * rate, "remaining winter fuel")
			check(preview.needs.due == rate, "monthly firewood")
			check(g.end_turn() and g.stock == preview.stock, "winter settlement")
			check(g.production.penalty == int(month == 2), "shortage only in December")
		check(g.stock["木材"] == 0 and g.calendar().fuel == 1, "January reset")
		rates.erase(name)
	check(rates.is_empty(), "all winter forecasts")
