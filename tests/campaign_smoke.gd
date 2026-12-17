extends SceneTree
const Battle = preload("res://scripts/battle.gd")
const Data = preload("res://scripts/game_data.gd")
var failures := 0

func check(condition: bool, label: String) -> void:
	print("CAMPAIGN " + ("PASS: " if condition else "FAIL: ") + label)
	if not condition:
		failures += 1

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var b = Battle.new()
	b.reset(42,Data.BULL_PROTECTOR,true)
	check(b.campaign.stage==0 and b.king.attack==14 and b.king.current_hp==180,"sealed king starts weak")
	check(b.qi==42 and b.campaign.crystal==9 and b.campaign.food==8,"village collects first wave and feeds free recruit")
	var supply: int = b.campaign.crystal
	check(b.upgrade_village("mine") and b.campaign.crystal==supply-5 and b.campaign.production("mine")==6,"mine upgrade costs crystal and improves output")
	check(not b.upgrade_village("missing") and not b.choose_cultivation("body") and not b.start_ritual(),"unavailable actions rejected")
	var previous: Dictionary = b.campaign.snapshot()
	b.qi = 0
	check(not b.offer_king() and b.campaign.snapshot()==previous,"failed offering does not change village")
	b.qi = 100
	var old_king: MonsterInstance = b.king.copy_state()
	check(b.offer_king() and b.campaign.stage==1 and b.king.attack==20 and b.king.data.max_hp==220 and b.qi==80,"offering restores first seal")
	check(old_king.data.max_hp==180,"old king snapshot remains immutable")
	check(b.choose_cultivation("body") and not b.choose_cultivation("blood"),"cultivation locks choice")
	check(b.invoke() and not b.invoke(),"神通 payable once each wave")
	var before_forecast: Dictionary = b.campaign.snapshot()
	var hp: int = b.king.current_hp
	var predicted: Dictionary = b.preview_round()
	check(b.campaign.snapshot()==before_forecast and b.campaign.spell_queued and b.king.current_hp==hp,"preview never consumes resources or queued spell")
	b.resolve_round(true)
	check(b.replay_frames.back().king.current_hp==predicted.king_hp and not b.campaign.spell_queued,"preview matches spell replay")
	var stronger: MonsterInstance = b.spawn_hero(0)
	check(stronger.data.max_hp>Data.HEROES[0].hp,"new invasion scales with recovery")
	b.turn.round_number=10
	b.enemies.assign([[],[],[],[]])
	check(not b._victory_ready(),"clearing ten waves is not campaign victory")
	b.qi=100
	b.campaign.crystal=100
	b.campaign.soul=100
	b.campaign.relic=10
	check(b.offer_king() and b.offer_king() and b.campaign.stage==3,"three offerings unlock ritual")
	check(b.start_ritual() and not b.start_ritual() and b.get_boss()!=null,"ritual starts only once and summons boss")
	check(not b._victory_ready() and b.get_next_batch_info().is_empty(),"ritual waits for boss and existing invaders, stops reinforcements")
	b.enemies.assign([[],[],[],[]])
	check(b.preview_round().outcome=="won","final preview sees victory only after cleanup")
	b.resolve_round()
	check(b.outcome=="won" and not b.offer_king(),"ritual completion wins and disables actions")
	b.reset(42,Data.BULL_PROTECTOR,true)
	check(b.campaign.stage==0 and b.campaign.path=="" and not b.campaign.ritual and b.campaign.production("mine")==3,"restart resets entire campaign")
	# Real scene: new mode default, village modal and automatic preparation timer.
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	check(main.game.campaign.enabled,"scene starts in campaign mode")
	main._action("open_village")
	main.queue_redraw()
	await process_frame
	await process_frame
	check(main.village_open and main.buttons.any(func(button): return button.action=="offer"),"village screen renders offering control")
	var t: float = main.preparation_left
	main._process(30.0)
	check(main.preparation_left==t and not main._replaying(),"village pauses combat timer")
	main._action("offer")
	check(main.game.campaign.stage==1,"village offer action restores seal")
	main._action("path:magic")
	check(main.game.campaign.path=="magic","village cultivation action")
	main._action("close_village")
	main._action("pause_auto")
	main._process(30.0)
	check(not main._replaying(),"manual pause holds preparation")
	main._action("pause_auto")
	main._process(30.0)
	check(main._replaying(),"countdown automatically starts combat")
	main._action("skip_replay")
	check(not main._replaying() and main.preparation_left==main.PREPARATION_TIME,"next preparation timer reset")
	main.queue_free()
	await process_frame
	print("Campaign checks complete. Failures: %d" % failures)
	quit(1 if failures else 0)
