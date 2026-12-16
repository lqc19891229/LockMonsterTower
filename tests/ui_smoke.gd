extends SceneTree
## Run the real scene and exercise its UI actions headlessly.
var failures := 0
func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool,label: String) -> void:
	print("UI "+("PASS: " if condition else "FAIL: ")+label)
	if not condition:
		failures+=1

func _button_state(main: Control, action: String) -> int:
	for button in main.buttons:
		if button.action == action:
			return 1 if button.enabled else 0
	return -1

func _run() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	check(main.game.can_act and main.game.round_number==1,"scene initializes in player phase")
	check(not main.prediction.is_empty(),"scene displays cached preview")
	var u: MonsterInstance = main.game.waiting[0]
	main.selected_id=u.instance_id
	main.queue_redraw()
	await process_frame
	await process_frame
	check(_button_state(main, "shift_front") == 0 and _button_state(main, "shift_back") == 0 and _button_state(main, "recall") == 0 and _button_state(main, "recycle") == 1,"waiting selection draws inspector with formation controls disabled")
	main._deploy(0)
	check(u.floor_index==0,"select and deploy")
	main.queue_redraw()
	await process_frame
	await process_frame
	check(_button_state(main, "shift_front") == 0 and _button_state(main, "shift_back") == 0 and _button_state(main, "recall") == 1 and _button_state(main, "recycle") == 0,"deployed selection draws inspector with recall enabled")
	var second: MonsterInstance=main.game.waiting[0]
	main.selected_id=second.instance_id
	main._deploy(0)
	main._action("shift_front")
	check(main.game.manager.get_floor_monsters(0).front()==second,"UI frontward shift changes actual order")
	check(main.prediction.units.has(second.instance_id),"preview refreshes on formation change")
	main.selected_id=u.instance_id
	main._deploy(1)
	check(u.floor_index==1,"move unit")
	main._action("recall")
	check(u.floor_index==-1,"recall")
	main.queue_redraw()
	await process_frame
	await process_frame
	check(_button_state(main, "recycle") == 1 and _button_state(main, "recall") == 0,"recalled selection draws waiting inspector")
	main._action("generate")
	check(main.selected_id==main.game.waiting.back().instance_id,"generate selects new candidate")
	main.queue_redraw()
	await process_frame
	await process_frame
	check(_button_state(main, "recycle") == 1 and _button_state(main, "recall") == 0,"newly generated selection draws inspector")
	var old_id: int=main.selected_id
	main._action("recycle")
	check(main.game.manager.get_monster(old_id)==null,"recycle")
	main._action("end_turn")
	check(main.game.round_number==2,"end-turn action advances")
	main._action("restart")
	check(main.confirm_restart,"restart confirmation")
	main._action("cancel_restart")
	check(not main.confirm_restart and main.game.round_number==2,"cancel keeps run")
	main._action("reset_now")
	check(main.game.round_number==1,"reset starts new run")
	await process_frame
	quit(1 if failures>0 else 0)
