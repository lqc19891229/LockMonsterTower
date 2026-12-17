extends SceneTree
const State=preload("res://scripts/idle_state.gd")
const Store=preload("res://scripts/save_store.gd")
const Catalog=preload("res://scripts/catalog.gd")
var failures:=0
var checks:=0

func check(condition: bool,label: String) -> void:
	checks+=1
	print(("PASS " if condition else "FAIL ")+label)
	if not condition:
		failures+=1

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var g=State.new()
	g.reset()
	check(g.workers.size()==6 and g.population_limit()==9,"initial persistent residents")
	var initial: Dictionary=g.rate_per_minute()
	check(is_equal_approx(initial.spirit,18.0) and initial.crystal==15.0 and initial.food==21.0,"species-dependent production")
	check(g.assign(4,"crystal") and not g.assign(5,"crystal") and not g.assign(999,"spirit"),"job capacity and invalid resident guard")
	check(g.assign(5,"food") and g.assign(6,"spirit") and g.count_job("rest")==0,"assign all idle residents")
	var before:float=g.resources.crystal
	g.advance(60)
	check(is_equal_approx(g.resources.crystal,before+30.0),"timed production matches actual staffing")
	var rate:float=g.rate_per_minute().crystal
	check(g.upgrade("crystal") and g.slots("crystal")==3 and is_equal_approx(g.rate_per_minute().crystal,rate*1.5),"production building upgrades rate and slots")
	var previous_cap:float=g.capacity()
	check(g.upgrade("storage") and g.capacity()==previous_cap*2,"warehouse upgrades storage")
	check(g.upgrade("housing") and g.population_limit()==12,"housing upgrades population")
	check(g.recruit("spider") and g.workers.back().job=="rest" and g.workers.back().id==7,"new residents unique identity and idle")
	check(not g.recruit("imaginary") and not g.upgrade("imaginary"),"invalid actions do not spend")
	check(not g.start_research("logistics") and not g.offer(),"technology and offering prerequisites")
	var before_invalid: Dictionary=g.resources.duplicate()
	check(not g.start_research("no") and g.resources==before_invalid,"invalid tech transactional")
	var a=State.new()
	a.reset()
	check(a.start_research("spirit_flow") and not a.start_research("herbalism"),"single paid research slot")
	a.advance(60)
	# 25 remaining + 20sec at18/min + 40sec at22.5/min.
	check(a.researched==["spirit_flow"] and a.research_id=="" and is_equal_approx(a.resources.spirit,46.0),"offline interval splits at research completion")
	var b=State.new()
	b.reset()
	b.start_research("spirit_flow")
	for i in range(60):
		b.advance(1)
	check(is_equal_approx(b.resources.spirit,a.resources.spirit),"online and offline settlement consistent")
	check(a.offer() and a.stage==1 and not a.offer(),"offering stage gated by tech and cost")
	check(is_equal_approx(a.rate_per_minute().spirit,24.75),"king recovery affects production")
	var copy=a.snapshot(1000)
	var restored=State.new()
	restored.reset()
	check(restored.restore(copy) and restored.snapshot(1000)==copy,"save snapshot round-trip")
	var wrong: Dictionary=copy.duplicate(true)
	wrong.workers.append(wrong.workers[0].duplicate())
	check(not restored.restore(wrong) and restored.snapshot(1000)==copy,"invalid duplicate resident leaves state unchanged")
	a.advance(100000)
	check(a.resources.spirit==a.capacity() and a.resources.crystal==a.capacity(),"production respects storage cap")
	# Check disk saves, offline cap and backup recovery in isolated save file.
	var path: String="user://idle46_smoke.json"
	_cleanup(path)
	var store=Store.new()
	var saving=State.new()
	saving.reset()
	saving.start_research("spirit_flow")
	check(store.save(saving,path,1000.0),"atomic save")
	var loaded=State.new()
	var report: Dictionary=Store.new().load_and_settle(loaded,path,1060.0)
	check(report.loaded and report.saved and report.credited==60.0 and report.finished==["spirit_flow"] and is_equal_approx(loaded.resources.spirit,46.0),"offline load completes research and persists gains")
	var second=State.new()
	var second_report: Dictionary=Store.new().load_and_settle(second,path,1060.0)
	check(second_report.credited==0 and is_equal_approx(second.resources.spirit,loaded.resources.spirit),"no repeated offline claim")
	var rollback=State.new()
	var rollback_report: Dictionary=Store.new().load_and_settle(rollback,path,1000.0)
	check(rollback_report.credited==0,"negative clock grants no offline reward")
	var later=State.new()
	var later_report: Dictionary=Store.new().load_and_settle(later,path,1060.0)
	check(later_report.credited==0,"clock rollback does not lower saved high-water time")
	var capped=State.new()
	var cap_report: Dictionary=Store.new().load_and_settle(capped,path,70000.0)
	check(cap_report.credited==Catalog.OFFLINE_LIMIT and capped.resources.spirit==capped.capacity(),"offline time and storage both capped")
	var corrupt:=FileAccess.open(path,FileAccess.WRITE)
	corrupt.store_string('{"version":1,"bad":"valid JSON, invalid save"}')
	corrupt.close()
	var recover=State.new()
	var fallback: Dictionary=Store.new().load_and_settle(recover,path,70000.0)
	check(fallback.loaded and fallback.damaged and fallback.saved and FileAccess.file_exists(path+".corrupt"),"backup recovery preserves invalid primary")
	_cleanup(path)

	# Real UI: no player disk writes.
	var main=load("res://scenes/Main.tscn").instantiate()
	main.save_enabled=false
	root.add_child(main)
	await process_frame
	await process_frame
	check(main.page=="village" and main.state.workers.size()==6 and main.worker_buttons.size()==6,"real village scene starts")
	main._select(4)
	main._assign("crystal")
	check(main.state.worker(4).job=="crystal" and main.job_buttons.crystal.disabled,"resident job UI")
	main._upgrade("storage")
	check(main.state.buildings.storage==2,"building UI")
	main._recruit("spider")
	check(main.worker_buttons.size()==7 and main.selected_worker==7,"recruit UI refresh")
	main._set_page("tower")
	await process_frame
	await process_frame
	check(main.tower_view.visible and not main.village_view.visible and main.research_ui.size()==5,"tower only has five research controls")
	main._research("spirit_flow")
	main.state.advance(20)
	main._refresh()
	check("spirit_flow" in main.state.researched and main.research_ui.spirit_flow.button.disabled,"research UI completed")
	# Confirm both screens fit within logical viewport; no combat/squad elements.
	var logical: Vector2=main.get_viewport_rect().size
	print("Viewport: ",logical,"  tower rect: ",main.tower_view.get_global_rect())
	check(_inside(main.tower_view,logical) and _visible_inside(main.tower_view,logical),"tower layout within viewport")
	main._set_page("village")
	await process_frame
	await process_frame
	check(_inside(main.village_view,logical) and _visible_inside(main.village_view,logical),"village layout within viewport")
	main._reset()
	check(main.state.stage==0 and main.state.workers.size()==6 and main.page=="village","reset clears new game")
	main.queue_free()
	await process_frame
	print("Idle checks: %d, failures: %d" % [checks,failures])
	quit(1 if failures else 0)

func _inside(control: Control,viewport_size: Vector2) -> bool:
	var rect:=control.get_global_rect()
	return rect.position.x>=0 and rect.position.y>=0 and rect.end.x<=viewport_size.x+1 and rect.end.y<=viewport_size.y+1

func _visible_inside(node: Node,viewport_size: Vector2) -> bool:
	if node is Control and node.is_visible_in_tree() and not _inside(node,viewport_size):
		print("Out of bounds: ",node.name," ",node.get_global_rect())
		return false
	# Scrollable residents are intentionally clipped.
	if node is ScrollContainer:
		return true
	for child in node.get_children():
		if not _visible_inside(child,viewport_size):
			return false
	return true

func _cleanup(path: String) -> void:
	for suffix in ["",".bak",".tmp",".corrupt"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
