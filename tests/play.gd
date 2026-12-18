extends SceneTree

const Village = preload("res://game/village.gd")
const Main = preload("res://ui/main.gd")
var failures = 0


func check(ok, label):
	if not ok:
		failures += 1
		push_error("Failed: " + label)


func mouse(screen, point, down, button = MOUSE_BUTTON_LEFT):
	var e = InputEventMouseButton.new()
	e.button_index = button
	e.position = point
	e.pressed = down
	screen._input(e)


func drag(screen, start, end):
	mouse(screen, start, true)
	var motion = InputEventMouseMotion.new()
	motion.position = end
	screen._input(motion)
	mouse(screen, end, false)


func _initialize():
	call_deferred("run")


func test_board():
	var g = Village.new()
	check(g.buildings.size() == 20 and g.kinds.size() == 4, "opening")
	check(g.buildings[1] == "果园" and g.buildings[5] == "田地", "separate orchard and field")
	g.act(3)
	g.unseal()
	check(g.turns == 0 and g.level == 0, "no negative resources")
	check(not g.build(6, "果园") and not g.build(0, "田地"), "no cross-row buildings")
	check(g.build(2, "伐木场") and not g.build(3, "伐木场"), "construction cost")
	g.move_unit(0, 3)
	check(0 in g.hand, "no units on land")
	g.move_unit(0, 0)
	g.move_unit(1, 2)
	g.move_unit(0, 2)
	check(g.slots[0] == 1 and g.slots[2] == 0, "swap")
	g.act(0)
	check(g.stock["木材"] == 9 and g.stock["野果"] == 1, "worker bonus")
	g.move_unit(0, -1)
	g.move_unit(2, 0)
	check(1 in g.hand and 0 in g.hand and 2 not in g.hand, "replace")
	g.move_unit(0, 1)
	g.act(0)
	check(g.stock["木材"] == 10 and g.stock["野果"] == 5, "independent caps and orchard")
	g.stock["熟食"] = 10
	g.move_unit(2, 10)
	var count = g.turns
	g.act(2)
	check(g.turns == count and g.stock["野果"] == 5, "full inventory preserves input")
	g.stock["灵力"] = 100
	g.move_unit(0, 15)
	g.act(3)
	check(g.stock["灵力"] == 104 and g.stock["熟食"] == 7, "uncapped spirit from cooked food")
	check(g.build(6, "仓库") and g.store_limit() == 20, "passive warehouse")
	check(not g.upgrade(6) and g.stock["木材"] == 7, "stone required, wood retained")
	g.stock["石材"] = 6
	check(g.upgrade(6) and g.store_limit() == 30, "upgrade warehouse")
	g.add_unit(5)
	g.move_unit(4, 6)
	check(g.store_limit() == 35, "squirrel bonus")
	g.stock["木材"] = 35
	g.move_unit(4, -1)
	check(g.slots[6] == 4 and g.stock["木材"] == 35, "protect stock on recall")
	check(not g.build(6, "招妖幡") and g.tiers[6] == 1, "protect on rebuild")
	check(g.upgrade(6) and g.store_limit() == 55 and not g.upgrade(6), "max level")
	g.move_unit(4, -1)
	check(g.store_limit() == 50 and 4 in g.hand, "recall after expansion")
	g.move_unit(1, 5)
	g.act(1)
	check(g.stock["粮食"] == 6, "field")
	g.upgrade(5)
	g.upgrade(5)
	g.act(1)
	check(g.stock["粮食"] == 15 and g.stock["石材"] == 0, "field upgrades")


func test_recruit():
	var g = Village.new()
	check(g.build(6, "招妖幡"), "banner")
	check(g.offer(6).is_empty(), "not enough food")
	g.stock["野果"] = 6
	g.stock["粮食"] = 7
	check(g.payment(true)["野果"] == 5 and g.payment(false)["粮食"] == 5, "choose priority")
	g.stock["野果"] = 3
	g.stock["粮食"] = 3
	var offer = g.offer(6)
	check(offer.size() == 2 and offer == g.offer(6), "stable choices")
	check(not g.recruit(6, 7) and g.stock["粮食"] == 3, "reject forged choice")
	check(g.recruit(6, offer[0]) and g.stock["粮食"] == 0 and g.stock["野果"] == 1, "mixed cost")
	var kind = g.kinds[4]
	g.move_unit(4, 0)
	g.move_unit(kind, 1)
	check(g.slots[0] == 4 and g.slots[1] == kind, "duplicates are independent")
	g.stock["野果"] = 8
	g.stock["木材"] = 10
	g.stock["石材"] = 4
	g.upgrade(6)
	check(g.offer(6).size() == 3, "banner level 2")
	g.stock["木材"] = 10
	g.upgrade(6)
	g.move_unit(3, 6)
	offer = g.offer(6)
	check(offer.size() == 4 and offer[-1] >= 4, "fox and tier 3")
	g.recruit(6, offer[-1], true)
	check(g.kinds.size() == 6 and g.stock["野果"] == 3, "population counts workers and hand")
	g.stock["粮食"] = 10
	check(not g.recruit(6, 1) and g.stock["粮食"] == 10, "housing limit")
	g.stock["灵力"] = 100
	for i in 3:
		g.unseal()
	check(g.waiting.size() == 3 and g.kinds.size() == 6, "seals at full pop")
	g.stock["木材"] = 10
	g.build(7, "住房")
	check(g.kinds.size() == 8 and g.waiting.size() == 1, "fill beds")
	g.move_unit(1, 7)
	check(g.kinds.size() == 9 and not g.waiting, "rabbit bonus")
	g.move_unit(1, -1)
	check(g.slots[7] == 1, "protect occupied beds")
	g.upgrade(7)
	g.move_unit(1, -1)
	check(g.pop_limit() == 10 and 1 in g.hand, "recall after upgrade")
	check(not g.build(7, "田地") and g.buildings[7] == "住房", "keep enough housing")


func run():
	test_board()
	test_recruit()
	var ui = Main.new()
	root.add_child(ui)
	await process_frame
	drag(ui, ui.card(0).get_center(), ui.tile(0).get_center())
	check(ui.game.slots[0] == 0, "drag")
	mouse(ui, ui.tile(0).get_center(), true, MOUSE_BUTTON_RIGHT)
	check(ui.game.hand.has(0), "recall")
	ui.click(ui.tile(6).get_center())
	ui.queue_redraw()
	await process_frame
	check(ui.choices.size() == 4, "village build menu")
	ui.click(ui.choice_rect(3).get_center())
	check(ui.game.buildings[6] == "招妖幡", "build via board")
	ui.click(ui.card(ui.game.hand.find(1)).get_center())
	ui.click(ui.tile(5).get_center())
	ui.click(ui.row_button(1).get_center())
	ui.click(ui.tile(6).get_center())
	ui.queue_redraw()
	await process_frame
	ui.click(ui.choice_rect(0).get_center())
	ui.queue_redraw()
	await process_frame
	check(ui.dialog == "recruit", "open candidates")
	var offered = ui.choices
	ui.click(ui.BACK.get_center())
	check(ui.game.stock["粮食"] == 6 and not ui.dialog, "free cancel")
	ui.click(ui.tile(6).get_center())
	ui.click(ui.choice_rect(0).get_center())
	check(ui.choices == offered, "retained candidates")
	ui.click(ui.choice_rect(0).get_center())
	check(ui.game.stock["粮食"] == 1 and ui.game.kinds.size() == 5, "recruit from board")
	ui.game.stock["野果"] = 5
	ui.game.stock["酒水"] = 2
	ui.game.production.reserve["酒水"] = 1
	ui.click(ui.tile(6).get_center())
	ui.click(ui.choice_rect(ui.choices.find("美酒招募")).get_center())
	check(ui.choices.size() == 2 and ui.choices.min() >= 4, "wine attracts advanced candidates")
	var advanced = ui.choices
	ui.click(ui.choice_rect(0).get_center())
	check(ui.dialog == "spend", "wine reserve warning")
	ui.click(ui.CANCEL.get_center())
	check(ui.game.stock["酒水"] == 2 and ui.game.kinds.size() == 5, "cancel wine")
	ui.click(ui.tile(6).get_center())
	ui.click(ui.choice_rect(ui.choices.find("美酒招募")).get_center())
	check(ui.choices == advanced, "stable advanced candidates")
	ui.click(ui.PAY.get_center())
	ui.click(ui.choice_rect(0).get_center())
	ui.click(ui.CONFIRM.get_center())
	check(
		(
			ui.game.kinds[-1] == advanced[0]
			and ui.game.stock["酒水"] == 0
			and ui.game.stock["野果"] == 0
			and ui.game.stock["粮食"] == 1
		),
		"wine with fruit first"
	)
	ui.game.stock["木材"] = 10
	ui.game.stock["石材"] = 1
	ui.click(ui.tile(7).get_center())
	ui.click(ui.choice_rect(2).get_center())
	ui.click(ui.tile(7).get_center())
	ui.click(ui.choice_rect(ui.choices.find("升级")).get_center())
	check(ui.game.pop_limit() == 10, "upgrade via board")
	for i in 4:
		ui.game.add_unit(0)
	ui.click(ui.PAGE_RIGHT.get_center())
	check(ui.unit_at(ui.card(0).get_center()) == 9, "paginated hand")
	ui.click(ui.RESET.get_center())
	ui.click(ui.CONFIRM.get_center())
	check(ui.page == 0 and ui.game.kinds.size() == 4, "reset page")
	ui.click(ui.tile(2).get_center())
	check(ui.choices == ["伐木场", "果园", "采石场", "采药棚"], "mountain choices")
	ui.click(ui.choice_rect(1).get_center())
	check(ui.game.buildings[2] == "果园", "orchard via menu")
	ui.game.act(0)
	ui.game.act(0)
	ui.click(ui.tile(5).get_center())
	ui.click(ui.choice_rect(ui.choices.find("改建")).get_center())
	ui.click(ui.choice_rect(ui.choices.find("仓库")).get_center())
	check(ui.game.store_limit() == 20 and ui.game.stock["木材"] == 1, "rebuild via menu")
	ui.click(ui.RESET.get_center())
	ui.click(ui.CONFIRM.get_center())
	for i in 4:
		ui.click(ui.card(ui.game.hand.find(i)).get_center())
		ui.click(ui.tile([0, 5, 10, 15][i]).get_center())
	check(ui.game.hand.is_empty(), "click to assign")
	for i in 10:
		for r in [0, 1, 2, 3, 3]:
			var expected = ui.game.simulate(r).stock
			ui.click(ui.row_button(r).get_center())
			check(expected == ui.game.stock, "preview")
		if not ui.game.won() and ui.game.stock["灵力"] >= Village.COSTS[ui.game.level]:
			ui.click(ui.SEAL.get_center())
		if ui.game.won():
			break
	ui.queue_redraw()
	await process_frame
	check(
		ui.game.won() and ui.game.hand.size() == 2 and ui.game.waiting.size() == 2,
		"win at full capacity"
	)
	check(ui.game.stock["灵力"] == 0 and ui.game.turns == 50, "carry and consume all five costs")
	var old = ui.game.turns
	ui.click(ui.row_button(0).get_center())
	check(old == ui.game.turns, "win lock")
	ui.click(ui.RESET.get_center())
	ui.queue_redraw()
	await process_frame
	ui.click(ui.CANCEL.get_center())
	check(ui.game.won(), "cancel restart")
	ui.click(ui.RESET.get_center())
	ui.click(ui.CONFIRM.get_center())
	check(ui.game.turns == 0 and ui.game.level == 0, "restart")
	print("Village smoke test failures: ", failures)
	quit(failures)
