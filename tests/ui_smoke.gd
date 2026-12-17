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
	main.campaign_mode = false
	root.add_child(main)
	await process_frame
	check(main.game.can_act and main.game.round_number==1,"scene initializes in player phase")
	check(not main.prediction.is_empty(),"scene displays cached preview")
	var bull: MonsterInstance=main.game.manager.get_protector()
	check(bull!=null and bull.data.is_protector,"scene starts with unique bull protector")
	main.selected_id=bull.instance_id
	main.queue_redraw()
	await process_frame
	await process_frame
	check(_button_state(main,"recycle")==0,"protector inspector disables recycle")
	main._action("recycle")
	check(main.game.manager.get_protector()==bull and "不能炼化" in main.notice,"protector recycle action safely rejects")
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
	var qi_before_move: int = main.game.qi
	main._deploy(1)
	check(u.floor_index==1 and main.game.qi==qi_before_move-6,"move unit charges qi")
	var saved_qi: int = main.game.qi
	main.game.qi=0
	main.queue_redraw()
	await process_frame
	await process_frame
	check(_button_state(main,"recall")==0,"unaffordable recall button disabled")
	main._deploy(2)
	check(u.floor_index==1 and main.game.qi==0 and "妖力不足" in main.notice,"unaffordable UI movement preserves unit and shows reason")
	main._action("recall")
	check(u.floor_index==1 and main.game.qi==0,"unaffordable recall action blocked")
	main.game.qi=saved_qi
	main._action("recall")
	check(u.floor_index==-1 and main.game.qi==saved_qi-6,"recall charges qi")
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
	# 点击敌方棋子，不应选中或拖动为己方妖怪。
	var enemy: MonsterInstance = main.game.get_enemies(0).front()
	var hit_rect: Rect2 = main.unit_rects[enemy.instance_id]
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = hit_rect.get_center()
	main._gui_input(click)
	check(main.selected_hero_id==enemy.instance_id and main.selected_id==-1 and main.drag_id==-1,"enemy token opens read-only inspect")
	main._action("end_turn")
	check(main._replaying() and not main._can_act(),"replay locks player actions")
	var round_after: int = main.game.round_number
	var qi_after: int = main.game.qi
	var frames: int = main.game.replay_frames.size()
	check(frames>4 and main._frame().round==1,"replay shows source round before new wave")
	main._action("generate")
	main._action("end_turn")
	main._action("reset_now")
	check(main.game.round_number==round_after and main.game.qi==qi_after,"playback rejects gameplay and reset actions")
	main._action("replay_speed")
	check(main.replay_speed==2.0,"replay speed controls")
	# 每一帧实际绘制，包括进攻、推进和已死亡单位的命中位置。
	for i in range(frames):
		main.replay_index=i
		main.replay_clock=0.0
		main.queue_redraw()
		await process_frame
		await process_frame
	check(_button_state(main,"skip_replay")==1 and _button_state(main,"generate")==0,"playback displays skip and disables summon")
	main._action("skip_replay")
	check(not main._replaying() and main.game.round_number==2 and main._can_act() and not main.prediction.is_empty(),"skip reveals next round and refreshes preview")
	main._action("end_turn")
	check(main._replaying(),"next round can start its own replay")
	# 时间流逝只推动显示，直到结束并显示正式状态。
	main._process(1000.0)
	check(not main._replaying() and main.game.round_number==3,"automatic replay completion")

	main._action("restart")
	check(main.confirm_restart,"restart confirmation")
	main._action("cancel_restart")
	check(not main.confirm_restart and main.game.round_number==3,"cancel keeps run")
	main._action("reset_now")
	check(main.game.round_number==1,"reset starts new run")
	# 让一次实际命中击杀勇者，检查死亡事件的位置回退和完整绘制。
	main.game.reset(5)
	var tiger: MonsterInstance = main.game.waiting[1]
	main.selected_id=tiger.instance_id
	main._deploy(0)
	var doomed: MonsterInstance = main.game.get_enemies(0).front()
	doomed.current_hp=1
	main._refresh_prediction()
	main._action("end_turn")
	var death_index := -1
	for i in range(main.game.replay_frames.size()):
		var event: Dictionary=main.game.replay_frames[i]
		if event.target==doomed.instance_id and event.target_dead:
			death_index=i
			break
	check(death_index>=0,"replay captures actual fatal attack")
	if death_index>=0:
		main.replay_index=death_index
		main.replay_clock=0.0
		main.queue_redraw()
		await process_frame
		await process_frame
		check(main._replay_position(doomed.instance_id).x>=0,"death feedback locates removed unit in prior snapshot")
	main._action("skip_replay")
	main._action("end_turn")
	main._action("skip_replay")
	main._action("end_turn")
	main.queue_redraw()
	await process_frame
	await process_frame
	check(main._replaying() and main.game.turn.phase==TurnManager.Phase.REWARD and _button_state(main,"floor_upgrade:0:capacity")==-1,"reward modal waits for playback")
	main._action("skip_replay")
	main.queue_redraw()
	await process_frame
	await process_frame
	check(_button_state(main,"floor_upgrade:0:capacity")==1,"floor reward revealed at replay completion")
	check(_button_state(main,"floor_upgrade:0:bull_wall")==1,"bull run displays exclusive fourth reward")
	var reward_bounds_ok:=true
	for button in main.buttons:
		if button.rect.position.x<0 or button.rect.end.x>1440:
			reward_bounds_ok=false
	check(reward_bounds_ok,"all four reward cards fit within the logical canvas")
	main._action("reward_floor:-1")
	main.queue_redraw()
	await process_frame
	await process_frame
	check(_button_state(main,"upgrade:0")==1,"king support tab shows retained economy options")
	main._action("reward_floor:1")
	main.queue_redraw()
	await process_frame
	await process_frame
	check(_button_state(main,"floor_upgrade:1:guard")==1 and _button_state(main,"floor_upgrade:0:capacity")==-1,"reward floor switch displays target-specific choices")
	main._action("floor_upgrade:1:guard")
	check(main.game.round_number==4 and main.game.manager.get_floor_path(1)=="guard" and main.game.manager.get_floor_path(0)=="","floor upgrade applies selected floor only and enters next round")
	main.game._prepare_rewards()
	main._action("reward_floor:1")
	main.queue_redraw()
	await process_frame
	await process_frame
	check(_button_state(main,"floor_upgrade:1:attack")==0 and _button_state(main,"floor_upgrade:1:guard")==1,"chosen floor route locks alternative cards but allows second tier")
	main._action("floor_upgrade:1:attack")
	check(main.game.turn.phase==TurnManager.Phase.REWARD and main.game.manager.get_floor_level(1)==1,"invalid floor action cannot spend reward")
	main._action("floor_upgrade:1:guard")
	check(main.game.manager.get_floor_level(1)==2,"UI can upgrade selected path to second tier")
	main.game._prepare_rewards()
	main._action("reward_floor:2")
	main.queue_redraw()
	await process_frame
	await process_frame
	check(_button_state(main,"floor_upgrade:2:bull_wall")==1,"exclusive choice available for another floor")
	main._action("floor_upgrade:2:bull_wall")
	check(main.game.manager.get_floor_path(2)=="bull_wall" and main.game.manager.get_floor_level(2)==1,"UI selects bull formation on chosen floor")
	# 新首领阶段：检查封印预判、回放到正式状态的切换及封印后的部署拒绝。
	main._action("reset_now")
	main.game.turn.round_number=10
	for f in range(4):
		main.game.enemies[f].clear()
	var boss: MonsterInstance=main.game.spawn_hero(5)
	main._refresh_prediction()
	check(main.prediction.sealed_floors[0] and not main._displayed_sealed(0),"UI sees predicted seal separately from live seal")
	main._action("end_turn")
	check(main._replaying() and not main._displayed_sealed(0) and main._displayed_boss().floor_index==0,"replay starts with unsealed source floor and boss")
	var seal_frame: int=-1
	for i in range(main.game.replay_frames.size()):
		if main.game.replay_frames[i].floors[0].sealed:
			seal_frame=i
			break
	check(seal_frame>=0,"replay includes sealed floor snapshot")
	if seal_frame>=0:
		main.replay_index=seal_frame
		main.replay_clock=0.0
		main.queue_redraw()
		await process_frame
		await process_frame
		check(main._displayed_sealed(0) and main._displayed_boss().floor_index==1,"sealed floor and moved boss are drawn together")
	main._action("skip_replay")
	var waiting_unit: MonsterInstance=main.game.waiting[0]
	main.selected_id=waiting_unit.instance_id
	main._deploy(0)
	check(main._displayed_sealed(0) and waiting_unit.floor_index==-1 and "封印" in main.notice,"prior seal blocks deployment with notice")
	main._action("reset_now")
	check(not main._displayed_sealed(0) and main._displayed_boss()==null,"reset restores all tower floors and clears boss")
	await process_frame
	quit(1 if failures>0 else 0)
