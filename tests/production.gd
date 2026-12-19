extends SceneTree

const Village = preload("res://game/village.gd")
const Main = preload("res://ui/main.gd")
var failures = 0
var assertions = 0


func check(ok, label):
	assertions += 1
	if not ok:
		failures += 1
		push_error("Failed: " + label)


func _initialize():
	call_deferred("run")


func test_offerings():
	var cases = {
		"山果贡品": [{"野果": 4}, 1],
		"五谷贡品": [{"粮食": 4}, 1],
		"灵草贡品": [{"灵草": 3}, 2],
		"美食贡品": [{"熟食": 3}, 2],
		"美酒贡品": [{"酒水": 2}, 3],
		"酒肉贡品": [{"熟食": 2, "酒水": 1}, 4],
		"丰盛贡品": [{"熟食": 3, "酒水": 2, "野果": 2}, 6]
	}
	for key in cases:
		var g = Village.new()
		var inputs = cases[key][0]
		g.move_unit(0, 15)
		g.production.pin(15, key)
		var expected = g.stock.duplicate()
		expected["贡品"] = cases[key][1]
		for ingredient in inputs:
			g.stock[ingredient] = inputs[ingredient]
		for ingredient in inputs:
			g.stock[ingredient] -= 1
			var before = g.stock.duplicate()
			g.end_turn()
			check(g.stock == before and g.turns == 0, key + " missing " + ingredient)
			g.stock[ingredient] += 1
		check(g.simulate().stock == expected, key + " preview")
		g.end_turn()
		check(g.stock == expected and g.turns == 1, key + " settlement")
	var g = Village.new()
	g.move_unit(3, 16)
	g.stock["熟食"] = 3
	g.stock["酒水"] = 2
	g.stock["野果"] = 4
	var p = g.production
	check(not g.simulate().possible, "altar cannot consume food or wine")
	g.move_unit(0, 15)
	check(g.simulate().stock["贡品"] == 5 and g.simulate().stock["灵力"] == 3, "richest first with fox")
	p.reserve["野果"] = 3
	check(g.simulate().details[15].key == "酒肉贡品", "fallback to combo")
	p.reserve["熟食"] = 2
	check(g.simulate().details[15].key == "美酒贡品", "fallback to wine")
	p.pin(15, "丰盛贡品")
	g.end_turn()
	check(g.turns == 0 and g.stock["酒水"] == 2 and g.stock["熟食"] == 3, "protected combo")
	p.reserve["熟食"] = 0
	p.reserve["野果"] = 0
	p.targets["贡品"] = 5
	check(not g.simulate().possible, "target protects ingredients")
	p.targets["贡品"] = 0
	p.reserve["贡品"] = 6
	check(g.simulate().details[16].status == "保留贡品", "protect tribute from altar")
	p.reserve["贡品"] = 0
	p.targets["灵力"] = 2
	check(g.simulate().stock["贡品"] == 6 and g.simulate().stock["灵力"] == 0, "target includes specialty")


func test_materials():
	var g = Village.new()
	check(g.stock.size() == 9 and g.build(3, "采石场"), "new mountain")
	g.move_unit(0, 0)
	g.move_unit(1, 3)
	g.end_turn()
	g.end_turn()
	check(g.stock["石材"] == 4 and g.build(4, "采药棚"), "stone")
	g.move_unit(2, 4)
	g.end_turn()
	check(g.stock["灵草"] == 2 and g.build(17, "祭坛") and g.stock["石材"] == 4, "herbs and altar")
	g.move_unit(3, 16)
	g.move_unit(0, 17)
	g.move_unit(1, -1)
	g.move_unit(2, -1)
	g.stock["贡品"] = 1
	var step = g.simulate()
	check(step.stock["灵力"] == 3 and step.active == [16], "one tribute for two altars")
	g.move_building(16, 17)
	check(g.simulate().stock["灵力"] == 2, "altar order")
	g.stock["木材"] = 3
	g.build(11, "酿酒坊")
	g.move_unit(2, 11)
	g.stock["粮食"] = 5
	g.stock["野果"] = 4
	g.end_turn()
	check(g.stock["酒水"] == 4 and g.stock["粮食"] == 3 and g.stock["灵草"] == 1, "herb wine")
	g.production.toggle(11, "灵草酒")
	g.end_turn()
	check(g.stock["酒水"] == 7 and g.stock["野果"] == 1, "fruit wine")
	g.end_turn()
	check(g.stock["酒水"] == 10 and g.stock["粮食"] == 0, "rice wine")


func test_village_turn():
	var g = Village.new()
	check(not g.end_turn() and g.turns == 0 and g.stock["木材"] == 3, "no passive output")
	g.move_unit(0, 10)
	g.move_unit(1, 2)
	g.move_unit(2, 15)
	g.move_unit(3, 16)
	var before = g.stock.duplicate()
	var result = g.simulate()
	check(result.active == [2, 10, 15, 16], "whole chain in one turn")
	check(result.delta["粮食"] == 1 and result.delta["熟食"] == 3, "same-turn grain and meals")
	check(result.outputs[3]["贡品"] == 2 and result.delta["贡品"] == 1, "gross versus net")
	check(result.stock["灵力"] == 3 and result.stock["木材"] == 2, "fox and fuel")
	g.move_building(15, 16)
	check(g.simulate().active == [2, 10, 16, 15], "altar on left still last")
	check(g.simulate().stock == result.stock and g.stock == before, "pure and order-independent")
	g.end_turn()
	check(g.stock == result.stock and g.turns == 1, "commit full turn once")

	g = Village.new()
	g.stock["木材"] = 10
	g.stock["石材"] = 3
	g.upgrade(16)
	g.stock["木材"] = 8
	g.upgrade(16)
	g.move_unit(0, 16)
	for count in [1, 2, 3]:
		g.stock["贡品"] = count
		var offer = g.simulate()
		check(offer.stock["贡品"] == 0, "one offering per altar")
		check(offer.stock["灵力"] == [2, 5, 9][count - 1], "altar auto fallback")
	g.production.pin(16, "三份供奉")
	g.stock["贡品"] = 2
	check(not g.simulate().possible, "no fallback when pinned")
	g.production.pin(16, "单份供奉")
	check(g.simulate().stock["贡品"] == 1, "retained smaller recipe")
	g.stock["贡品"] = 10
	g.stock["粮食"] = 4
	g.move_unit(1, 15)
	g.end_turn()
	check(g.stock["贡品"] == 9 and g.stock["粮食"] == 4, "full tribute bin, no retroactive crafting")
	g.end_turn()
	check(g.stock["贡品"] == 9 and g.stock["粮食"] == 0, "use room on next turn")
	g = Village.new()
	g.stock["木材"] = 6
	check(g.build(17, "贡品坊"), "second tribute hall")
	g.move_unit(0, 15)
	g.move_unit(1, 17)
	g.move_unit(3, 16)
	g.stock["粮食"] = 8
	check(g.simulate().active == [15, 17, 16], "all halls run before any altar")
	g.production.plans[15].paused = true
	check(g.simulate().active == [17, 16], "paused halls skipped")
	g.production.reserve["粮食"] = 5
	check(not g.simulate().possible, "reserves protect across stages")


func test_emergency():
	var g = Village.new()
	g.build(5, "招妖幡")
	g.demolish(0)
	for i in 4:
		g.move_unit(i, [1, 2, 15, 16][i])
	check(not g.simulate().gathered, "no emergency without a free worker")
	g.move_unit(0, -1)
	g.production.targets["木材"] = 1
	g.end_turn()
	check(g.stock["木材"] == 1 and not g.simulate().gathered, "emergency respects global target")
	g.production.targets["木材"] = 0
	g.end_turn()
	g.end_turn()
	check(g.stock["木材"] == 3 and not g.simulate().gathered, "stop at recovery cost")
	check(g.build(0, "伐木场") and not g.simulate().gathered, "no free wood with camp")
	g = Village.new()
	g.demolish(1)
	check(not g.simulate().gathered, "rice field still available")
	g.demolish(2)
	for i in 5:
		g.end_turn()
	check(g.stock["野果"] == 5 and not g.simulate().gathered, "forage up to recruitment cost")


func test_fallback():
	var g = Village.new()
	var p = g.production
	g.move_unit(2, 10)
	g.stock["野果"] = 3
	g.stock["粮食"] = 5
	g.stock["灵草"] = 1
	var before = g.stock.duplicate()
	var result = g.simulate()
	check(result.stock["熟食"] == 7 and result.details[10].key == "灵草饭", "herbal meal")
	check(g.stock == before and g.turns == 0, "non-mutating preview")
	p.reserve["灵草"] = 1
	check(g.simulate().details[10].key == "炊饭", "second recipe")
	p.reserve["粮食"] = 4
	result = g.simulate()
	check(
		(
			result.stock["野果"] == 0
			and result.stock["木材"] == 2
			and result.stock["粮食"] == 5
			and result.stock["熟食"] == 5
		),
		"fruit meal"
	)
	check(result.details[10].key == "烤山果", "third recipe")
	p.pin(10, "炊饭")
	check(
		not g.simulate().possible and g.simulate().details[10].status == "保留粮食",
		"pinned no fallback"
	)
	p.pin(10, "炊饭")
	p.toggle(10, "烤山果")
	check(not g.simulate().possible, "disabled recipe skipped")
	p.reserve["粮食"] = 0
	p.reserve["灵草"] = 0

	check(g.simulate().stock["熟食"] == 7, "only kitchen")

	p.shift(10, "炊饭", -1)
	check(g.simulate().details[10].key == "炊饭", "priority")
	p.plans[10].paused = true
	g.end_turn()
	check(g.turns == 0 and g.stock == before, "paused preserves inventory and turn")
	p.plans[10].paused = false
	p.toggle(10, "炊饭")
	p.toggle(10, "灵草饭")
	check(g.simulate().details[10].status == "全部禁用", "none enabled")
	p.pin(10, "烤山果")
	g.end_turn()
	check(g.turns == 1 and g.stock == result.stock, "preview and execution match")


func test_caps():
	var g = Village.new()
	var p = g.production
	g.add_unit(6)
	g.move_unit(4, 10)

	g.stock["熟食"] = 5
	g.stock["野果"] = 6
	g.end_turn()
	check(
		g.stock["熟食"] == 5 and g.stock["野果"] == 6 and g.turns == 0,
		"cannot split batch including specialty"
	)
	g.stock["熟食"] = 4
	p.targets["熟食"] = 9
	check(g.simulate().details[10].status == "超出目标", "full batch exceeds target")
	p.targets["熟食"] = 10
	p.plans[10].limit = 4
	check(g.simulate().details[10].status == "已达目标", "lower local limit")
	p.plans[10].limit = 0
	g.end_turn()
	check(g.stock["熟食"] == 10 and g.stock["野果"] == 3, "exact fit")
	p.targets["熟食"] = 0

	check(g.simulate().details[10].status == "仓库已满", "full warehouse")
	g.move_unit(0, 0)
	p.targets["木材"] = 4
	g.end_turn()
	check(g.stock["木材"] == 4, "gathering fits available space")

	g.move_unit(0, 16)
	g.stock["贡品"] = 1
	p.targets["灵力"] = 1
	check(not g.simulate().possible, "altar obeys spirit cap")
	p.targets["灵力"] = 0
	check(g.simulate().possible, "unlimited")


func test_swap():
	var g = Village.new()
	var p = g.production
	g.build(11, "厨房")
	g.stock["木材"] = 3
	g.build(6, "仓库")

	p.pin(10, "烤山果")
	p.pin(11, "烤山果")
	p.plans[10].limit = 6
	g.add_unit(6)
	g.move_unit(4, 10)
	g.move_unit(0, 11)
	g.stock["野果"] = 3
	g.stock["木材"] = 1
	var result = g.simulate()
	check(
		result.stock["熟食"] == 6 and result.details[11].status == "缺3野果",
		"leftmost gets scarce input"
	)
	check(not g.move_building(10, 16), "reject different area")
	check(
		g.move_building(10, 11) and g.slots[11] == 4 and p.plans[11].limit == 6,
		"swap plan and worker"
	)
	check(g.simulate().stock["熟食"] == 5, "new order changes production")
	check(g.move_building(11, 14) and g.buildings[11] == "" and not p.plans[11], "move to land")
	p.toggle(14, "烤山果")
	check(p.plans[10].disabled.is_empty(), "independent state")
	g.stock["木材"] = 10
	g.stock["石材"] = 1
	g.upgrade(2)
	g.move_unit(1, 2)
	p.plans[2].paused = true
	g.move_building(2, 4)
	check(g.tiers[4] == 1 and g.slots[4] == 1 and p.plans[4].paused, "field retains tier and pause")
	g.build(4, "采石场")
	check(p.plans[4].order == ["采石"] and not p.plans[4].paused, "rebuild removes stale plan")


func redraw(ui):
	ui.queue_redraw()
	await process_frame
	await process_frame


func press(ui, key):
	if not ui.panel.controls.has(key):
		check(false, "missing button " + str(key))
		return
	var pos = ui.panel.controls[key].get_center()
	for down in [true, false]:
		var event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = pos
		event.pressed = down
		ui._input(event)


func test_panel():
	var ui = Main.new()
	root.add_child(ui)
	var g = ui.game
	var p = g.production
	g.move_unit(2, 10)
	ui.click(ui.tile(10).position + Vector2(55, 94))
	await redraw(ui)
	check(ui.dialog == "manage", "occupied footer")
	ui.click(ui.choice_rect(ui.choices.find("生产配方")).get_center())
	await redraw(ui)
	press(ui, ["shift", "炊饭", -1])
	await redraw(ui)
	check(p.plans[10].order[0] == "炊饭", "move recipe")
	press(ui, ["pin", "炊饭"])
	await redraw(ui)
	check(p.plans[10].fixed == "炊饭", "pin")
	press(ui, ["enable", "炊饭"])
	await redraw(ui)
	check(not p.plans[10].fixed and "炊饭" in p.plans[10].disabled, "disable pinned")
	press(ui, ["pause"])
	await redraw(ui)
	press(ui, ["limit", "熟食", 5])
	await redraw(ui)
	check(p.plans[10].paused and p.plans[10].limit == 5, "pause and limit")
	press(ui, ["move"])
	ui.click(ui.tile(13).get_center())
	check(g.buildings[13] == "厨房" and p.plans[13].paused, "relocate via panel")
	ui.click(ui.tile(15).get_center())
	ui.click(ui.choice_rect(ui.choices.find("生产配方")).get_center())
	await redraw(ui)
	press(ui, ["pin", "五谷贡品"])
	await redraw(ui)
	check(p.plans[15].fixed == "五谷贡品", "last tribute recipe clickable")
	ui.dismiss()
	ui.click(ui.INVENTORY.get_center())
	await redraw(ui)
	press(ui, ["reserve", "木材", 1])
	await redraw(ui)
	press(ui, ["target", "野果", 5])
	await redraw(ui)
	press(ui, ["reserve", "贡品", 1])
	await redraw(ui)
	press(ui, ["done"])
	check(p.reserve["木材"] == 1 and p.targets["野果"] == 5 and p.reserve["贡品"] == 1, "stock policy")
	ui.click(ui.tile(11).get_center())
	ui.click(ui.choice_rect(0).get_center())
	check(ui.dialog == "spend" and g.stock["木材"] == 3, "protected spend confirm")
	ui.click(ui.CANCEL.get_center())
	check(g.stock["木材"] == 3 and not g.buildings[11], "cancel without side effects")
	ui.click(ui.tile(11).get_center())
	ui.click(ui.choice_rect(0).get_center())
	ui.click(ui.CONFIRM.get_center())
	check(g.stock["木材"] == 0 and g.buildings[11] == "厨房", "manual spend confirmed")
	g.stock["木材"] = 3
	ui.click(ui.tile(11).get_center())
	await redraw(ui)
	ui.click(ui.choice_rect(ui.choices.find("改建")).get_center())
	ui.click(ui.choice_rect(1).get_center())
	ui.click(ui.CONFIRM.get_center())
	check(g.buildings[11] == "酿酒坊" and "果酒" in p.plans[11].order, "convert kitchen")
	ui.click(ui.tile(2).get_center())
	ui.click(ui.choice_rect(ui.choices.find("生产配方")).get_center())
	check(ui.dialog == "production" and ui.plot == 2, "field access")
	ui.dismiss()
	g.stock["木材"] = 10
	g.build(6, "仓库")
	ui.click(ui.tile(6).get_center())
	ui.click(ui.choice_rect(ui.choices.find("保留量与目标")).get_center())
	check(ui.dialog == "inventory", "warehouse access")
	ui.dismiss()
	g.stock["灵力"] = 10
	p.reserve["灵力"] = 1
	ui.click(ui.SEAL.get_center())
	check(ui.dialog == "spend" and g.level == 0, "protected spirit")
	ui.click(ui.CONFIRM.get_center())
	check(g.level == 1 and g.stock["灵力"] == 0, "confirmed seal")
	ui.click(ui.RESET.get_center())
	ui.click(ui.CONFIRM.get_center())
	check(
		ui.game.production.reserve["木材"] == 0 and ui.game.production.reserve["贡品"] == 0, "clean restart"
	)
	ui.queue_free()


func run():
	test_village_turn()
	test_emergency()
	test_offerings()
	test_materials()
	test_fallback()
	test_caps()
	test_swap()
	await test_panel()
	print("Production checks: %d, failures: %d" % [assertions, failures])
	quit(failures)
