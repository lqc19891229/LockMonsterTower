extends SceneTree
## 用真实主场景、鼠标事件和按钮验证操作路径。测试不访问玩家存档。
const Main = preload("res://scenes/Main.tscn")
var ui
var failures := 0
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _motion(p: Vector2, old: Vector2, held: bool) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.relative = p-old
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(e,true)

func _mouse(p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = p
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(e,true)

func _click(node: Control) -> void:
	var p := node.get_global_rect().get_center()
	_motion(p,p,false)
	_mouse(p,true)
	_mouse(p,false)

func _layout(parent: Node = null) -> void:
	if parent==null:
		parent=ui
	for node in parent.get_children():
		if not node is Control or not node.visible:
			continue
		if node==ui.modal:
			_layout(node)
		var area: Rect2 = node.get_global_rect()
		check(Rect2(0,0,1440,900).encloses(area), "超出界面 "+str(area))
		if node is Label or node is Button:
			var font: Font = node.get_theme_font("font")
			var px: int = node.get_theme_font_size("font_size")
			for line in node.text.split("\n"):
				var width := font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
				check(width<=area.size.x,"文字超宽 %s / %s  %s" % [width,area.size.x,line])

func _run() -> void:
	ui = Main.instantiate()
	ui.save_enabled = false
	root.add_child(ui)
	ui.set_process(false)
	await process_frame
	await process_frame
	_layout()
	_click(ui.workers[3][0])
	_click(ui.sites[2][0])
	check(ui.state.jobs[3]==2, "选卡派工")
	var a: Vector2 = ui.workers[3][0].get_global_rect().get_center()
	var b: Vector2 = ui.sites[0][0].get_global_rect().get_center()
	_motion(a,a,false)
	_mouse(a,true)
	_motion(a+Vector2(28,0),a,true)
	_motion(b,a+Vector2(28,0),true)
	_mouse(b,false)
	check(ui.state.jobs[3]==0, "拖动派工")
	check(ui.dragging == -1, "拖放结束恢复卡面")
	check(ui.workers[3][0].position.x<400 and ui.workers[3][0].job==0, "换岗卡片移动到树精下")
	_click(ui.journal)
	check(ui.modal.visible and ui.tab==0,"打开塔内研究")
	_layout()
	_click(ui.rows[0][2])
	check(ui.state.research==0, "研究")
	ui._process(36)
	check(not ui.unlock.disabled,"第一道印可解")
	_click(ui.unlock)
	check(ui.state.stage==1,"解除第一道印")
	_click(ui.tabs[1])
	check(ui.tab==1, "切换村落")
	ui._process(60)
	_click(ui.rows[2][2])
	check(ui.workers[4][0].visible, "新增伙伴")
	_layout()
	_click(ui.upgrade)
	_click(ui.tabs[0])
	_click(ui.rows[2][2])
	ui._process(28)
	ui._close_book()
	_click(ui.route)
	check(ui.state.route==1,"深山探索")
	check(ui.state.stage==1 and ui.unlock.disabled,"灵能不足时仍保持封印")
	ui._process(40)
	_click(ui.summary)
	_click(ui.unlock)
	check(ui.state.stage==2,"解除第二道印")
	ui._process(240)
	_click(ui.upgrade)
	_click(ui.rows[3][2])
	ui._process(30)
	_click(ui.unlock)
	check(ui.state.stage==3 and ui.unlock.disabled, "救出大王")
	_layout()
	_click(ui.tabs[1])
	_click(ui.rows[2][2])
	check(ui.state.jobs.size()==6,"六只小妖加入")
	ui._close_book()
	for i in 6:
		_click(ui.workers[i][0])
		_click(ui.sites[1][0])
		check(ui.state.jobs[i]==1, "叠卡到石精")
		_layout()
	for i in 6:
		for j in i:
			check(not ui.workers[i][0].get_rect().intersects(ui.workers[j][0].get_rect()), "每张叠卡均可单独拿起")
	_click(ui.workers[0][0])
	_click(ui.sites[3][0])
	check(ui.state.jobs[0]==3,"拆下工人回小妖居")
	_click(ui.pause_button)
	var previous = ui.state.stock.duplicate()
	ui._process(4)
	check(ui.state.stock==previous,"暂停")
	_click(ui.pause_button)
	_click(ui.speed_button)
	check(ui.speed==4,"四倍速")
	ui._reset_game()
	check(ui.state.stage==0 and ui.state.jobs.size()==4 and ui.speed==1, "重开")
	print("UI: ",checks," checks, ",failures," failures")
	ui.queue_free()
	await process_frame
	quit(1 if failures else 0)
