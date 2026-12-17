extends Control
const C = preload("res://scripts/catalog.gd")
const State = preload("res://scripts/idle_state.gd")
const Save = preload("res://scripts/save_store.gd")
const Art = preload("res://scripts/world_art.gd")
const Assignment = preload("res://scripts/assignment.gd")
const INK = Color("203f3e")
const MUTED = Color("566e63")
const PARCHMENT = Color("faf3df")
const JADE = Color("236759")
const PEACH = Color("ae472e")
const PLUM = Color("75548a")
const LIME = Color("dbe9bb")
const WHITE = Color("fffbee")
const RIM = Color("d8cfad")
const DARK = Color("143c3a")
var state = State.new()
var store = Save.new()
var save_enabled := true
var selected := -1
var tab := 0
var speed := 1
var save_clock := 0.0
var refresh_clock := 0.0
var toast_left := 0.0
var ready_to_save := false
var stocks := []
var yields := []
var workers := []
var sites := []
var tabs := []
var rows := []
var prologue: Label
var hint: Label
var title: Label
var story: Label
var status: Label
var notice: Label
var objective: Label
var tower_label: Label
var meter: ProgressBar
var travel: ProgressBar
var unlock: Button
var upgrade: Button
var route: Button
var speed_button: Button
var pause_button: Button
var reset_dialog: ConfirmationDialog
var art: Control

func _ready() -> void:
	var report: Dictionary = {}
	if save_enabled:
		report = store.load_and_settle(state)
		get_tree().auto_accept_quit = false
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","PingFang SC","Noto Sans CJK SC","Source Han Sans SC","WenQuanYi Zen Hei"])
	font.allow_system_fallback = true
	theme = Theme.new()
	theme.default_font = font
	theme.default_font_size = 17
	_background()
	_header()
	_board()
	_tower()
	_refresh()
	ready_to_save = true
	if save_enabled:
		if not report.loaded:
			_save()
		if report.damaged:
			_message("主存档损坏，已恢复备份。" if report.loaded else "存档损坏，已重新开局。")
		elif report.loaded and report.credited >= 5:
			var g: Array = report.gained
			_message("离线收获    木材 +%d     石料 +%d     灵能 +%d" % g, 10)
		if report.loaded and not report.saved:
			_message("离线结算后保存失败，请检查存档目录。")

func _box(fill: Color, edge: Color, radius: int, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	return box

func _place(node: Control, rect: Rect2) -> void:
	add_child(node)
	node.position = rect.position
	node.size = rect.size

func _paper(rect: Rect2, bg: Color, radius := 0, edge := Color.TRANSPARENT) -> Panel:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel",_box(bg,edge,radius,1 if edge.a else 0))
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	_place(panel,rect)
	return panel

func _label(rect: Rect2, line: String, px := 17, color := INK, centered := false) -> Label:
	var l := Label.new()
	l.text = line
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.clip_text = true
	_place(l,rect)
	return l

func _tint(b: Button, bg: Color, fg: Color, edge := Color.TRANSPARENT) -> void:
	b.add_theme_stylebox_override("normal",_box(bg,edge,11,2 if edge.a else 0))
	b.add_theme_stylebox_override("hover",_box(bg.lightened(0.09),Color("d49454"),11,2))
	b.add_theme_stylebox_override("pressed",_box(bg.darkened(0.08),Color("d49454"),11,2))
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(key,fg)

func _button(rect: Rect2, text: String, cb: Callable, bg := JADE, fg := WHITE, px := 17, drag := false) -> Button:
	var b: Button = Assignment.new() if drag else Button.new()
	b.text = text
	b.clip_text = true
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",px)
	_tint(b,bg,fg)
	b.add_theme_stylebox_override("disabled",_box(Color("e1dfcf"),Color.TRANSPARENT,11,0))
	b.add_theme_color_override("font_disabled_color",Color("68736a"))
	b.pressed.connect(cb)
	_place(b,rect)
	return b

func _bar(rect: Rect2, color: Color, bg: Color) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("background",_box(bg,bg,5,0))
	p.add_theme_stylebox_override("fill",_box(color,color,5,0))
	_place(p,rect)
	return p

func _background() -> void:
	_paper(Rect2(0,0,1440,900),PARCHMENT)
	art = Art.new()
	art.state = state
	_place(art,Rect2(0,94,948,398))
	_paper(Rect2(948,94,492,806),Color("efe6cc"))
	_paper(Rect2(947,94,2,806),RIM)

func _header() -> void:
	_paper(Rect2(0,0,1440,94),DARK)
	_paper(Rect2(26,21,53,53),Color("d96145"),14)
	_label(Rect2(26,19,53,54),"桃",32,WHITE,true)
	_label(Rect2(95,12,195,40),"桃 源 村",27,WHITE)
	_label(Rect2(96,50,212,28),"锁妖塔  ·  小妖当家",15,LIME)
	for i in 3:
		var x := 299 + i * 223
		_paper(Rect2(x,19,1,55),Color("45665a"))
		_label(Rect2(x+21,14,52,33),C.STOCK[i],18,[Color("ffd17f"),Color("c1dcd9"),Color("e5bcff")][i])
		stocks.append(_label(Rect2(x+78,9,143,41),"",25,WHITE))
		yields.append(_label(Rect2(x+22,48,195,30),"",15,Color("c8dcc9")))
	pause_button = _button(Rect2(988,26,88,42),"暂停",_pause,Color("315954"))
	speed_button = _button(Rect2(1085,26,92,42),"1 ×",_speed,Color("315954"))
	_button(Rect2(1186,26,104,42),"保存",_save.bind(true),Color("315954"))
	_button(Rect2(1299,26,110,42),"重开",_ask_reset,Color("315954"))
	reset_dialog = ConfirmationDialog.new()
	reset_dialog.title = "重新建村"
	reset_dialog.dialog_text = "要清空本次桃源村的建设与破封进度吗？"
	reset_dialog.ok_button_text = "重新开始"
	reset_dialog.cancel_button_text = "取消"
	reset_dialog.confirmed.connect(_reset_game)
	add_child(reset_dialog)

func _board() -> void:
	_paper(Rect2(25,114,429,49),Color("163e39e8"),14)
	prologue = _label(Rect2(42,115,404,45),"",17,WHITE)
	for j in 3:
		var x := 24+304*j
		var b = _button(Rect2(x,471,292,110),"",_site.bind(j),WHITE,INK,18,true)
		b.job = j
		b.assigned.connect(_assign)
		_tint(b,WHITE,INK,RIM)
		var name_l := _label(Rect2(x+17,480,190,30),C.JOBS[j],20,INK)
		var count_l := _label(Rect2(x+201,481,79,29),"",16,JADE,true)
		var rate_l := _label(Rect2(x+17,512,267,31),"",16,MUTED)
		var desc := _label(Rect2(x+17,542,260,28),"",15,PEACH)
		sites.append([b,name_l,count_l,rate_l,desc])
	travel = _bar(Rect2(648,562,257,7),PLUM,Color("e1d9e7"))
	route = _button(Rect2(631,598,292,42),"",_change_route,PLUM,WHITE,16)
	_label(Rect2(27,593,130,45),"小妖分工",23)
	hint = _label(Rect2(160,594,467,43),"",16,MUTED)
	for i in C.WORKERS.size():
		var x := 24 + 152*i
		_paper(Rect2(x,653,140,157),Color("eee4c9"),12,RIM)
		_label(Rect2(x,692,140,66),"扩建小妖居\n迎接伙伴",16,MUTED,true)
		var b = _button(Rect2(x,653,140,157),"",_select.bind(i),WHITE,INK,16,true)
		b.person = i
		var face = Art.new()
		face.portrait = i
		_place(face,Rect2(x+36,659,68,65))
		var name_l := _label(Rect2(x,724,140,27),C.WORKERS[i][0],19,INK,true)
		var talent := _label(Rect2(x,752,140,23),["伐木","采石","寻灵"][C.WORKERS[i][2]]+" +50%",14,MUTED,true)
		var task := _label(Rect2(x,774,140,30),"",16,JADE,true)
		workers.append([b,face,name_l,talent,task])
	var rest = _button(Rect2(24,828,140,46),"歇脚处",_site.bind(3),Color("e8daba"),INK,16,true)
	rest.job = 3
	rest.assigned.connect(_assign)
	notice = _label(Rect2(183,824,749,53),"",17,JADE)

func _tower() -> void:
	_paper(Rect2(970,114,448,234),DARK,18)
	title = _label(Rect2(991,124,406,44),"",23,WHITE)
	story = _label(Rect2(992,168,409,31),"",16,Color("f6d398"))
	objective = _label(Rect2(992,205,404,32),"",17,WHITE)
	meter = _bar(Rect2(992,245,404,10),Color("d6abea"),Color("406460"))
	unlock = _button(Rect2(991,273,406,53),"",_action.bind("seal",0),Color("f4cb7c"),INK,18)
	_paper(Rect2(970,360,448,77),WHITE,13)
	tower_label = _label(Rect2(987,366,260,33),"",19)
	status = _label(Rect2(987,400,259,26),"",15,MUTED)
	upgrade = _button(Rect2(1247,375,155,47),"升级锁妖塔",_action.bind("tower",0))
	for i in 2:
		tabs.append(_button(Rect2(970+i*227,451,221,49),["塔内研究","村落建设"][i],_open_tab.bind(i)))
	for i in 4:
		var y := 514 + i*91
		_paper(Rect2(970,y,448,81),WHITE,12)
		var heading := _label(Rect2(985,y+5,271,31),"",18)
		var desc := _label(Rect2(985,y+39,275,28),"",15,MUTED)
		var act := _button(Rect2(1260,y+12,143,57),"",_row_action.bind(i),JADE,WHITE,15)
		rows.append([heading,desc,act])
	_open_tab(0)

func _open_tab(i: int) -> void:
	tab = i
	for n in tabs.size():
		_tint(tabs[n],JADE if i==n else Color("e1d6b7"),WHITE if i==n else INK)
	_refresh()

func _row_action(i: int) -> void:
	_action("tech" if tab==0 else "build",i)

func _action(kind: String, i: int) -> void:
	if not state.perform(kind,i):
		_message(state.blocked(kind,i))
		return
	match kind:
		"tech": _message("魔王开始研究「%s」，小妖们继续干活。" % C.TECH[i][0])
		"build": _message("%s建好了！新伙伴在歇脚处等候。" % C.BUILDINGS[i][0] if i==2 else "%s建好了！" % C.BUILDINGS[i][0])
		"tower": _message("锁妖塔升至 %d 级，塔内开放了新研究。" % state.tower)
		"seal": _message("魔王重获自由，桃源村迎来第一顿团圆饭！" if state.stage==3 else "「%s」已解开！" % C.SEALS[state.stage-1][0])
	_refresh()
	_save()

func _select(i: int) -> void:
	selected = -1 if selected==i else i
	_refresh()

func _site(j: int) -> void:
	if selected >= 0:
		_assign(selected,j)
	else:
		_message("先点一张小妖卡，再点「%s」派工。也可以直接拖过去。" % C.JOBS[j])

func _assign(i: int, j: int) -> void:
	if state.assign(i,j):
		selected = -1
		_message("%s去了%s。" % [C.WORKERS[i][0],C.JOBS[j]])
		_refresh()
		_save()

func _change_route() -> void:
	if state.switch_route():
		_message("寻灵队已改道，原路线的进度会保留。")
		_refresh()
		_save()

func _message(line: String, seconds := 5.0) -> void:
	notice.text = line
	toast_left = seconds

func _cost(p: Array) -> String:
	return "木 %d   石 %d" % p if not p.is_empty() else ""

func _refresh() -> void:
	art.queue_redraw()
	prologue.text = "大王回来了！桃源村今晚摆宴，谁都不许加班。" if state.stage==3 else "小妖们在塔旁建起桃源村，寻找灵能救出大王。"
	var rate: Array = state.rates()
	var trip: Array = C.ROUTES[state.route]
	var eta := "等待派工" if rate[2]==0 else "%d 秒后返回" % ceili((trip[1]-state.progress[state.route])/rate[2])
	for i in 3:
		stocks[i].text = str(floori(state.stock[i]))
		yields[i].text = "+%.1f / 秒" % rate[i] if i<2 else "+%d / 趟   %s" % [trip[2],eta]
		sites[i][2].text = "%d 只" % state.jobs.count(i)
		if i < 2:
			sites[i][3].text = "每秒采集 %.1f %s" % [rate[i],C.STOCK[i]]
			sites[i][4].text = "%s  ·  %s" % [C.BUILDINGS[i][0],"未建" if state.buildings[i]==0 else "%d 级" % state.buildings[i]]
		else:
			sites[i][3].text = "%s  ·  %s" % [trip[0],eta]
		_tint(sites[i][0],WHITE,INK,Color("c5884e") if selected>=0 else RIM)
	travel.value = 100*state.progress[state.route]/trip[1]
	route.disabled = not state.known[2]
	route.text = "前往%s  ·  每趟 %d 灵能" % [C.ROUTES[1-state.route][0],C.ROUTES[1-state.route][2]] if state.known[2] else "研究「寻脉罗盘」解锁深山"
	hint.text = "拖动小妖到上方岗位，或先选小妖再点岗位" if selected<0 else "已选 %s，点岗位派工或送去歇脚" % C.WORKERS[selected][0]
	for i in workers.size():
		for node in workers[i]:
			node.visible = i < state.jobs.size()
		if i < state.jobs.size():
			var chosen: bool = selected==i
			_tint(workers[i][0],Color("ffdfaa") if chosen else WHITE,INK,PEACH if chosen else RIM)
			workers[i][0].tooltip_text = "%s  ·  %s" % [C.WORKERS[i][0],C.JOBS[state.jobs[i]]]
			workers[i][4].text = C.JOBS[state.jobs[i]]
	title.text = "魔王居所   ·   封印已解 %d / 3" % state.stage
	story.text = "「%s」" % C.SPEECH[state.stage]
	var why: String = state.blocked("seal")
	unlock.disabled = why != ""
	if state.stage == 3:
		objective.text = "三道封印已解，仍可继续建设桃源村。"
		meter.value = 100
		unlock.text = "大王回家了"
	else:
		var seal: Array = C.SEALS[state.stage]
		objective.text = "%s      灵能  %d / %d" % [seal[0],state.stock[2],seal[3]]
		meter.value = 100.0*state.stock[2]/seal[3]
		if state.research == seal[2]:
			unlock.text = "正在研究%s   ·   剩余 %d 秒" % [C.TECH[seal[2]][0],ceili(state.remaining)]
		elif why=="":
			unlock.text = "解开%s  ·  消耗 %d 灵能" % [seal[0],seal[3]]
		else:
			unlock.text = "下一步   "+why
	tower_label.text = "锁妖塔   ·   %d 级" % state.tower
	status.text = _cost(state.price("tower")) if state.tower<3 else "已开放全部科技"
	upgrade.text = "升级锁妖塔" if state.tower<3 else "已满级"
	upgrade.disabled = state.blocked("tower")!=""
	for i in 4:
		var line: Array = rows[i]
		var info: Array = C.TECH[i] if tab==0 else C.BUILDINGS[i]
		var kind := "tech" if tab==0 else "build"
		var p: Array = state.price(kind,i)
		var reason: String = state.blocked(kind,i)
		var verb := "研究" if tab==0 else ("建造" if state.buildings[i]==0 else "扩建")
		line[0].text = info[0] + ("   ·   %d 秒" % info[4] if tab==0 else "   ·   %d / 2 级" % state.buildings[i])
		line[1].text = info[1]
		line[2].disabled = reason != ""
		if tab==0 and i==state.research:
			line[2].text = "研究中  %d 秒" % ceili(state.remaining)
		elif p.is_empty():
			line[2].text = "已掌握" if tab==0 else "已满级"
		else:
			line[2].text = (verb if reason=="" else reason) + "\n" + _cost(p)
	if toast_left<=0:
		if speed==0:
			notice.text = "已暂停。点击「继续」恢复生产与研究。"
		elif state.research>=0:
			notice.text = "塔内正在研究「%s」，还需 %d 秒。" % [C.TECH[state.research][0],ceili(state.remaining)]
		elif rate[2]==0 and state.stage<3:
			notice.text = "寻灵队缺人。派一只小妖去寻灵，带回解开封印的灵能。"
		else:
			notice.text = "小妖们自动采集。木石用于营建和研究，灵能留给大王解封。"

func _process(delta: float) -> void:
	toast_left -= delta
	refresh_clock += delta
	save_clock += delta
	if speed>0:
		var result = state.advance(delta*speed)
		if not result.finished.is_empty():
			_message("「%s」研究完成！" % C.TECH[result.finished[0]][0])
			_save()
	if refresh_clock>=0.2:
		refresh_clock = 0
		_refresh()
	if save_clock>=10:
		_save()

func _pause() -> void:
	speed = 1 if speed==0 else 0
	_sync_speed()

func _speed() -> void:
	speed = 4 if speed==1 else 1
	_sync_speed()

func _sync_speed() -> void:
	art.running = speed>0
	speed_button.text = "%d ×" % maxi(1,speed)
	pause_button.text = "继续" if speed==0 else "暂停"
	toast_left = 0
	_refresh()

func _ask_reset() -> void:
	reset_dialog.popup_centered()

func _reset_game() -> void:
	state.reset()
	speed = 1
	selected = -1
	_open_tab(0)
	_sync_speed()
	_message("桃源村重新开张了。")
	_save()

func _save(manual := false) -> void:
	save_clock = 0
	if not save_enabled or not ready_to_save:
		return
	if not store.save(state):
		_message("保存失败，请检查存档目录。")
	elif manual:
		_message("进度已保存。")

func _notification(what: int) -> void:
	if ready_to_save and save_enabled:
		if what==NOTIFICATION_WM_CLOSE_REQUEST:
			_save()
			get_tree().quit()
		elif what==NOTIFICATION_APPLICATION_FOCUS_OUT:
			_save()
