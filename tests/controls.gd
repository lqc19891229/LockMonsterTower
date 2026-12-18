extends SceneTree
const Game=preload("res://scenes/Main.tscn")
const C=preload("res://scripts/catalog.gd")
const Store=preload("res://scripts/storage.gd")
var ui
var errors:=0
var checks:=0
func _initialize() -> void:
	run.call_deferred()
func check(ok:bool,what:String) -> void:
	checks+=1
	if not ok:
		errors+=1
		push_error(what)
func motion(p:Vector2,delta:=Vector2.ZERO,held:=0) -> void:
	var e:=InputEventMouseMotion.new()
	e.position=p
	e.relative=delta
	e.button_mask=held
	root.push_input(e,true)
func mouse(p:Vector2,button:int,down:bool) -> void:
	var e:=InputEventMouseButton.new()
	e.position=p
	e.button_index=button
	e.pressed=down
	e.button_mask=1<<(button-1) if down else 0
	root.push_input(e,true)
func click(p:Vector2,button:=1) -> void:
	motion(p)
	mouse(p,button,true)
	mouse(p,button,false)
func hit(n:Control) -> void:
	click(n.get_global_rect().get_center())
func tile(p:Vector2i) -> Vector2:
	return ui.board.global_position+ui.board.screen_at(Vector2(p)+Vector2(0.5,0.5))
func key(code:Key) -> void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.pressed=true
	root.push_input(event,true)

func layout() -> void:
	for n in ui.get_children()+ui.plan_window.get_children()+ui.journal.get_children():
		if not n is Control or not n.is_visible_in_tree(): continue
		check(Rect2(0,0,1440,900).encloses(n.get_rect()),"overflow "+str(n.get_rect()))
		if n is Button or n is Label:
			if n is Label and n.autowrap_mode!=TextServer.AUTOWRAP_OFF: continue
			for line in n.text.split("\n"):
				var w=n.get_theme_font("font").get_string_size(line,0,-1,n.get_theme_font_size("font_size")).x
				check(w<=n.size.x,"text "+line)
func run() -> void:
	seed(42)
	ui=Game.instantiate()
	ui.save_enabled=false
	root.add_child(ui)
	ui.set_process(false)
	await process_frame
	await process_frame
	layout()
	var offers:Array=ui.sim.plans.offer.duplicate()
	check(ui.plan_window.visible and offers.size()==3,"first draft")
	ui._process(0.5)
	hit(ui.speed_controls[3])
	key(KEY_SPACE)
	check(ui.speed==1 and ui.sim.ticks==0,"picker pauses and blocks controls")
	key(KEY_ESCAPE)
	check(not ui.plan_window.visible and ui.speed==1,"escape resumes")
	hit(ui.speed_controls[0])
	check(ui.speed==0,"pause")
	hit(ui.plan_button)
	hit(ui.defer_button)
	check(not ui.plan_window.visible and ui.speed==0,"defer preserves pause")
	hit(ui.plan_button)
	check(ui.sim.plans.offer==offers,"defer does not reroll")
	hit(ui.cards[1].button)
	check(not ui.plan_window.visible and ui.speed==0 and ui.board.tool==offers[1],"choose and place mode")
	check(not ui.plan_button.disabled and ui.plan_tools[0].visible,"earned plan in toolbar")
	click(tile(Vector2i(32,30)))
	check(ui.sim.sites.has(Vector2i(32,30)),"place learned workshop")
	ui.sim.advance(12)
	ui._refresh()
	hit(ui.recipe_buttons[1])
	check(ui.sim.sites[Vector2i(32,30)].enabled==3,"second recipe enabled")
	hit(ui.recipe_buttons[0])
	check(ui.sim.sites[Vector2i(32,30)].enabled==2,"first recipe disabled")
	layout()
	hit(ui.demo)
	hit(ui.plan_tools[0])
	check(ui.board.tool==offers[1],"reuse from toolbar")
	click(tile(C.HOME),2)
	ui._tool(offers[0])
	check(ui.board.tool==-1,"reject locked tool")
	var pos:=Vector2i(27,31)
	hit(ui.tools[C.SAW-1])
	click(tile(pos))
	check(ui.sim.sites.has(pos) and ui.board.tool==-1,"mouse build")
	hit(ui.speed_controls[3])
	check(ui.speed==4,"4x")
	var path:="user://control_test_%d.bin" % Time.get_ticks_usec()
	ui.sim.advance(2)
	check(Store.write(ui.sim,path),"save in construction")
	var saved=Store.read_slot(path)
	check(saved!=null and saved.sites[pos].left>0,"load construction")
	saved.advance(12)
	check(saved.sites[pos].left==0,"resume construction")
	ui.sim.advance(12)
	ui._refresh()
	click(tile(pos))
	hit(ui.add)
	check(ui.sim.assigned(pos)==1,"assign")
	for i in 90:
		ui.sim.advance(0.25)
		if ui.sim.people.any(func(w):return w.cargo==0): break
	check(ui.sim.people.any(func(w):return w.cargo==0),"in transit")
	check(Store.write(ui.sim,path),"save transit")
	saved=Store.read_slot(path)
	var old:int=ui.sim.stock[0]
	saved.advance(25)
	ui.sim.advance(25)
	check(saved.stock==ui.sim.stock and saved.stock[0]>old,"resume delivery")
	var bad:=FileAccess.open(path,FileAccess.WRITE)
	bad.store_string("bad")
	bad.close()
	check(Store.read_slot(path)!=null,"backup restored")
	for suffix in ["",".bak",".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	hit(ui.sub)
	check(ui.sim.builders()==6,"withdraw")
	layout()
	hit(ui.demo)
	check(not ui.sim.sites.has(pos),"demolish")
	hit(ui.tools[C.FARM-1])
	click(tile(pos))
	check(not ui.sim.sites.has(pos),"farm rejected on grass")
	click(tile(pos),2)
	check(ui.board.tool==-1,"cancel")
	var center:=tile(C.HOME)
	click(center,MOUSE_BUTTON_WHEEL_UP)
	check(ui.board.zoom>52 and ui.board.cell_at(center-ui.board.position)==C.HOME,"zoom cursor")
	mouse(center,3,true)
	motion(center+Vector2(120,60),Vector2(120,60),MOUSE_BUTTON_MASK_MIDDLE)
	mouse(center+Vector2(120,60),3,false)
	check(ui.board.focus_point!=Vector2(32.5,32.5),"pan")
	ui.board.center_map()
	ui._new_game()
	check(ui.sim.ticks==0 and ui.sim.sites.size()==2,"restart")
	check(ui.plan_window.visible and not ui.plan_tools[0].visible,"restart clears learned plans")
	hit(ui.defer_button)
	ui.sim.place(Vector2i(27,31),C.SAW)
	ui.sim.place(Vector2i(35,30),C.MINE)
	ui.sim.advance(12)
	ui._refresh()
	check(ui.sim.plans.available()==3 and not ui.plan_button.disabled,"queue three drafts")
	hit(ui.plan_button)
	var old_offer:Array=ui.sim.plans.offer.duplicate()
	hit(ui.reroll)
	check(ui.reroll.disabled and ui.sim.plans.offer!=old_offer,"refresh once")
	hit(ui.cards[2].button)
	hit(ui.plan_button)
	hit(ui.cards[0].button)
	check(ui.plan_tools[1].visible and ui.sim.plans.available()==1,"two successive choices")
	for i in 10: ui.sim.plans.earn(i)
	ui._refresh()
	hit(ui.book_button)
	var now:int=ui.sim.ticks
	ui._process(0.5)
	check(ui.journal.visible and ui.sim.ticks==now,"book pauses")
	layout()
	hit(ui.stock_buttons[C.FOOD])
	check(ui.sim.stock[C.POWER]==3,"convert offerings")
	hit(ui.boon_buttons[0])
	hit(ui.boon_buttons[1])
	check(ui.sim.plans.blessings.size()==2,"take both boons")
	key(KEY_ESCAPE)
	check(not ui.journal.visible,"close book")
	for i in 6:
		hit(ui.plan_button)
		hit(ui.cards[0].button)
	check(ui.plan_button.disabled and ui.plan_tools[8].visible,"seal tool")
	hit(ui.plan_tools[8])
	check(ui.board.tool==C.SEAL,"select seal")
	layout()
	print(checks," UI / save checks, ",errors," errors")
	ui.queue_free()
	await process_frame
	quit(0 if errors==0 else 1)
