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


func test_fallback():
	var g = Village.new()
	var p = g.production
	g.move_unit(2, 10)
	g.stock["野果"] = 3
	g.stock["粮食"] = 5
	var before = g.stock.duplicate()
	var result = g.simulate(2)
	check(
		result.stock["香火"] == 4 and result.details[10].key == "木香", "base first, fallback to wood"
	)
	check(result.details[10].reasons["果香"] == "缺1野果", "reason uses post-base stock")
	check(g.stock == before and g.turns == 0, "non-mutating preview")
	p.reserve["木材"] = 1
	p.reserve["野果"] = 2
	result = g.simulate(2)
	check(
		result.stock["野果"] == 3 and result.stock["木材"] == 3 and result.stock["粮食"] == 2,
		"reserve protects both basic and plants"
	)
	check(result.details[10].key == "谷香", "third recipe")
	p.pin(10, "木香")
	check(
		not g.simulate(2).possible and g.simulate(2).details[10].status == "保留木材",
		"pinned no fallback"
	)
	p.pin(10, "木香")
	p.toggle(10, "谷香")
	check(not g.simulate(2).possible, "disabled recipe skipped")
	p.reserve["野果"] = 0
	p.basic[2] = false
	p.reserve["木材"] = 0
	check(g.simulate(2).details[10].key == "果香", "basic off")
	p.shift(10, "木香", -1)
	check(g.simulate(2).details[10].key == "木香", "priority")
	p.plans[10].paused = true
	g.act(2)
	check(g.turns == 0 and g.stock == before, "paused preserves inventory and turn")
	p.plans[10].paused = false
	p.toggle(10, "木香")
	p.toggle(10, "果香")
	check(g.simulate(2).details[10].status == "全部禁用", "none enabled")
	p.pin(10, "谷香")
	g.act(2)
	check(g.turns == 1 and g.stock == result.stock, "preview and execution match")
	g.move_unit(3, 15)
	p.basic[3] = false
	g.stock["粮食"] = 4
	g.stock["野果"] = 4
	p.reserve["香火"] = 3
	check(g.simulate(3).details[15].key == "献果聚灵", "offering fruit")
	p.reserve["野果"] = 1
	g.act(3)
	check(g.stock["灵力"] == 3 and g.stock["粮食"] == 0 and g.stock["香火"] == 3, "offering grain")


func test_caps():
	var g = Village.new()
	var p = g.production
	g.move_unit(2, 10)
	p.basic[2] = false
	g.stock["香火"] = 8
	g.stock["野果"] = 6
	g.act(2)
	check(
		g.stock["香火"] == 8 and g.stock["野果"] == 6 and g.turns == 0,
		"cannot split batch including specialty"
	)
	g.stock["香火"] = 7
	p.targets["香火"] = 9
	check(g.simulate(2).details[10].status == "超出目标", "full batch exceeds target")
	p.targets["香火"] = 10
	p.plans[10].limit = 7
	check(g.simulate(2).details[10].status == "已达目标", "lower local limit")
	p.plans[10].limit = 0
	g.act(2)
	check(g.stock["香火"] == 10 and g.stock["野果"] == 4, "exact fit")
	p.targets["香火"] = 0
	p.basic[2] = true
	check(g.simulate(2).details[10].status == "仓库已满", "full warehouse")
	p.targets["木材"] = 4
	g.act(0)
	check(g.stock["木材"] == 4, "gathering fits available space")
	p.targets["灵力"] = 1
	check(not g.simulate(3).possible, "basic obeys spirit cap")
	p.targets["灵力"] = 0
	check(g.simulate(3).possible, "unlimited")


func test_swap():
	var g = Village.new()
	var p = g.production
	g.build(11, "制香坊")
	p.basic[2] = false
	p.pin(10, "果香")
	p.pin(11, "果香")
	p.plans[10].limit = 6
	g.move_unit(2, 10)
	g.move_unit(0, 11)
	g.stock["野果"] = 2
	var result = g.simulate(2)
	check(
		result.stock["香火"] == 3 and result.details[11].status == "缺2野果",
		"leftmost gets scarce input"
	)
	check(not g.move_building(10, 16), "reject different area")
	check(
		g.move_building(10, 11) and g.slots[11] == 2 and p.plans[11].limit == 6,
		"swap plan and worker"
	)
	check(g.simulate(2).stock["香火"] == 2, "new order changes production")
	check(g.move_building(11, 14) and g.buildings[11] == "" and not p.plans[11], "move to land")
	p.toggle(14, "果香")
	check(p.plans[10].disabled.is_empty(), "independent state")
	g.stock["木材"] = 10
	g.upgrade(5)
	g.move_unit(1, 5)
	p.plans[5].paused = true
	g.move_building(5, 8)
	check(g.tiers[8] == 1 and g.slots[8] == 1 and p.plans[8].paused, "field retains tier and pause")
	g.build(8, "仓库")
	check(not p.plans[8] and g.store_limit() == 20, "rebuild removes stale plan")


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
	check(ui.dialog == "production", "occupied footer")
	press(ui, ["shift", "木香", -1])
	await redraw(ui)
	check(p.plans[10].order[0] == "木香", "move recipe")
	press(ui, ["pin", "木香"])
	await redraw(ui)
	check(p.plans[10].fixed == "木香", "pin")
	press(ui, ["enable", "木香"])
	await redraw(ui)
	check(not p.plans[10].fixed and "木香" in p.plans[10].disabled, "disable pinned")
	press(ui, ["pause"])
	await redraw(ui)
	press(ui, ["limit", "香火", 5])
	await redraw(ui)
	check(p.plans[10].paused and p.plans[10].limit == 5, "pause and limit")
	press(ui, ["move"])
	ui.click(ui.tile(13).get_center())
	check(g.buildings[13] == "制香坊" and p.plans[13].paused, "relocate via panel")
	ui.click(ui.INVENTORY.get_center())
	await redraw(ui)
	press(ui, ["reserve", "木材", 1])
	await redraw(ui)
	press(ui, ["target", "野果", 5])
	await redraw(ui)
	press(ui, ["basic", 2])
	await redraw(ui)
	press(ui, ["done"])
	check(p.reserve["木材"] == 1 and p.targets["野果"] == 5 and not p.basic[2], "stock policy")
	ui.click(ui.tile(11).get_center())
	check(ui.dialog == "spend" and g.stock["木材"] == 3, "protected spend confirm")
	ui.click(ui.CANCEL.get_center())
	check(g.stock["木材"] == 3 and not g.buildings[11], "cancel without side effects")
	ui.click(ui.tile(11).get_center())
	ui.click(ui.CONFIRM.get_center())
	check(g.stock["木材"] == 0 and g.buildings[11] == "制香坊", "manual spend confirmed")
	ui.click(ui.tile(5).get_center())
	ui.click(ui.EXTRA.get_center())
	check(ui.dialog == "production" and ui.plot == 5, "field access")
	ui.dismiss()
	g.stock["木材"] = 10
	g.build(6, "仓库")
	ui.click(ui.tile(6).get_center())
	ui.click(ui.EXTRA.get_center())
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
	check(ui.game.production.reserve["木材"] == 0 and ui.game.production.basic[2], "clean restart")
	ui.queue_free()


func run():
	test_fallback()
	test_caps()
	test_swap()
	await test_panel()
	print("Production checks: %d, failures: %d" % [assertions, failures])
	quit(failures)
