extends SceneTree
const Campaign=preload("res://scripts/strategy/village_campaign.gd")
const Config=preload("res://scripts/strategy/strategy_data.gd")
const Combat=preload("res://scripts/strategy/realtime_battle.gd")
var failures:=0
var checks:=0

func check(value: bool,label: String) -> void:
	checks+=1
	print(("PASS " if value else "FAIL ")+label)
	if not value:
		failures+=1

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var g=Campaign.new()
	g.reset()
	check(g.workers.size()==9 and g.ready_army().size()==5,"persistent villagers and protector")
	var p: Dictionary=g.production()
	check(p.spirit==3 and p.crystal==3 and p.food==3,"job-dependent economy")
	var initial: int=g.resources.crystal
	g.advance(6)
	check(g.resources.crystal==initial+3 and g.production_clock==0,"timed production")
	check(not g.assign_job(1,"food") and not g.assign_job(999,"rest"),"protector and invalid worker constraints")
	var spirit: int=g.resources.spirit
	check(g.start_research("body") and g.resources.spirit==spirit-12 and not g.start_research("poison"),"research deducts once")
	g.advance(9)
	check("body" in g.researched and g.research_id.is_empty(),"technology completion")
	check(not g.set_formation("charge"),"advanced formation initially locked")
	check(not g.launch(1) and not g.launch(3),"locked sites reject launch")
	check(g.offer() and g.stage==1,"manual king recovery")
	check(g.recruit("boar") and g.workers.size()==10 and g.workers.back().job=="rest","recruit persists and begins in rest")
	check(g.assign_job(g.workers.back().id,"army"),"worker can join army")
	check(g.launch(0),"first expedition")
	check(not g.assign_job(2,"crystal") and not g.offer() and not g.recruit("carp"),"battle freezes roster/economic spending")
	var b=g.battle
	var pos: Vector2=b.units[0].pos
	g.advance(1.5)
	check(b.units[0].pos.distance_to(pos)>5 and b.elapsed>1.0,"continuous movement instead of round resolution")
	check(b.issue("hold") and b.issue("attack"),"tactical posture")
	b.units[0].morale=10
	var cmd: float=b.command
	check(b.issue("rally") and b.units[0].morale==35 and b.command==cmd-3,"rally raises morale and consumes command")
	check(not b.issue("divine"),"divine requires technology")
	check(b.issue("retreat") and not b.issue("rally"),"retreat state locks orders")
	for i in range(400):
		if not g.active():
			break
		g.advance(0.5)
	check(g.result=="retreated" and g.workers.size()==10 and g.captured.is_empty(),"retreat returns residents, no capture")
	check(g.get_worker(1).xp==1,"battle experience persists")
	var health: float=g.get_worker(2).health
	g.assign_job(2,"rest")
	g.advance(30)
	check(g.get_worker(2).health>=health and g.get_worker(2).morale>=75,"rest recovers injury and morale")
	# Fixed-step determinism: total elapsed time is independent of update chunk size.
	var crew: Array[Dictionary]=[{"id":1,"kind":"bull_king","level":1,"health":1.0,"morale":75.0},{"id":2,"kind":"boar","level":1,"health":1.0,"morale":75.0}]
	var a=Combat.new()
	var c=Combat.new()
	var empty: Array[String]=[]
	a.setup(crew,[0,1],empty,0,"defense")
	c.setup(crew,[0,1],empty,0,"defense")
	for i in range(15):
		a.advance(0.2)
	for i in range(60):
		c.advance(0.05)
	check(a.units[0].pos.is_equal_approx(c.units[0].pos) and is_equal_approx(a.elapsed,c.elapsed),"fixed-step independence of frame duration")
	a.units[1].morale=10.0
	a.advance(0.05)
	check(a.units[1].fleeing,"low morale triggers escape")
	# Render and exercise real new main scene.
	var view=load("res://scenes/Strategy.tscn").instantiate()
	root.add_child(view)
	await process_frame
	check(view.page=="village" and view.game.workers.size()==9,"new main scene starts in village")
	view._action("select:6")
	view._action("job:food")
	check(view.game.get_worker(6).job=="food","village resident selection and job action")
	view._action("page:tower")
	await process_frame
	await process_frame
	check(view.buttons.any(func(btn): return btn.action=="research:body"),"tower research controls render")
	view._action("research:body")
	view._action("page:map")
	await process_frame
	await process_frame
	check(view.buttons.any(func(btn): return btn.action=="launch:0" and btn.enabled),"campaign map launch control")
	view._action("launch:0")
	await process_frame
	await process_frame
	check(view.page=="battle" and view.game.active(),"real battle view opens")
	view._action("inspect:1")
	await process_frame
	await process_frame
	check(view.inspected_fighter==1 and view.buttons.any(func(btn): return btn.action=="clear_inspect"),"battle unit inspection renders live stats")
	view._action("clear_inspect")
	view._action("pause")
	var before: float=view.game.battle.elapsed
	view._process(2.0)
	check(view.game.battle.elapsed==before,"pause stops continuous time")
	view._action("pause")
	view._action("speed")
	view._process(2.0)
	check(view.game.battle.elapsed>before+3.5,"double speed advances simulation")
	view._action("order:retreat")
	for i in range(400):
		if not view.game.active():
			break
		view._process(0.5)
	await process_frame
	await process_frame
	check(view.buttons.any(func(btn): return btn.action=="return"),"battle result screen provides return")
	view._action("return")
	check(view.page=="village","return to village from battle")
	view._action("restart")
	view._action("reset")
	check(view.game.captured.is_empty() and view.game.workers.size()==9 and view.game.researched.is_empty(),"restart clears new campaign")
	view.queue_free()
	await process_frame
	print("Strategy checks: %d, failures: %d" % [checks,failures])
	quit(1 if failures else 0)
