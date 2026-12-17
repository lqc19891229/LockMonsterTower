extends Control
const C = preload("res://scripts/catalog.gd")
const State = preload("res://scripts/idle_state.gd")
const Save = preload("res://scripts/save_store.gd")
const Art = preload("res://scripts/world_art.gd")
const Assignment = preload("res://scripts/assignment.gd")
const Sprites = preload("res://scripts/card_art.gd")
const INK = Color("402837")
const MUTED = Color("714b38")
const JADE = Color("236759")
const PEACH = Color("ae472e")
const PLUM = Color("75548a")
const WHITE = Color("fffbee")
const DARK = Color("392737")
const SUN = Color("ffda82")
const FIELD = Color("ffedc3")
const BROWN = Color("744335")
const TAN = Color("cf9450")
const CENTERS = [270,570,870,1170]
const HOST_TINT = ["397453","48617b","694588","ae5332"]
var art_key := []
var textures := {}
var modal: Control
var overlay_parent: Control
var summary: Button
var journal: Button
var village: Button
var intro: Label
var goals: Label
var quest_bar: ProgressBar
var signature := []
var dragging := -1
var work_time := 0.0
var petals = preload("res://scripts/petals.gd").new()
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

var hint: Label
var title: Label
var story: Label
var status: Label
var notice: Label
var objective: Label
var tower_label: Label
var meter: ProgressBar
var travel: ProgressBar
var balance: Label
var unlock: Button
var upgrade: Button
var route: Button
var speed_button: Button
var pause_button: Button
var reset_dialog: ConfirmationDialog
var art: TextureRect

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
	box.set_corner_radius_all(mini(2,radius))
	return box

func _place(node: Control, rect: Rect2) -> void:
	if overlay_parent:
		overlay_parent.add_child(node)
	else:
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
	b.add_theme_stylebox_override("normal",_box(bg,edge if edge.a else INK,0,3))
	b.add_theme_stylebox_override("hover",_box(bg.lightened(0.09),SUN,0,3))
	b.add_theme_stylebox_override("pressed",_box(bg.darkened(0.08),SUN,0,3))
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(key,fg)

func _button(rect: Rect2, text: String, cb: Callable, bg := JADE, fg := WHITE, px := 17, drag := false) -> Button:
	var b: Button = Assignment.new() if drag else Button.new()
	b.text = text
	b.clip_text = true
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",px)
	_tint(b,bg,fg)
	b.add_theme_stylebox_override("disabled",_box(Color("dbccad"),Color("ad926d"),0,2))
	b.add_theme_color_override("font_disabled_color",Color("635245"))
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
	art = TextureRect.new()
	art.texture_filter = TEXTURE_FILTER_NEAREST
	art.mouse_filter = MOUSE_FILTER_IGNORE
	_place(art,Rect2(0,0,1440,900))
	_place(petals,Rect2(0,0,1440,900))
	_repaint()

func _repaint() -> void:
	var key := [state.tower,state.stage,state.buildings[2]]
	if key != art_key:
		art_key = key
		art.texture = ImageTexture.create_from_image(Art.new().paint(state.tower,state.stage,state.buildings))

func _sprite(rect:Rect2, id:String) -> TextureRect:
	if not textures.has(id):
		textures[id] = ImageTexture.create_from_image(Sprites.new().draw_sprite(id))
	var pic := TextureRect.new()
	pic.texture = textures[id]
	pic.mouse_filter = MOUSE_FILTER_IGNORE
	pic.texture_filter = TEXTURE_FILTER_NEAREST
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_place(pic,rect)
	return pic

func _wood(r:Rect2) -> void:
	_paper(Rect2(r.position+Vector2(0,5),r.size),INK)
	_paper(r,INK)
	_paper(r.grow(-3),TAN)
	_paper(r.grow(-6),DARK)

func _header() -> void:
	_paper(Rect2(0,0,1440,87),INK)
	_paper(Rect2(0,81,1440,3),TAN)
	_sprite(Rect2(30,10,54,54),"peach")
	_label(Rect2(98,16,175,46),"桃 源 村",30,FIELD)
	for i in 3:
		var x:=272+222*i
		_paper(Rect2(x,15,3,51),BROWN)
		_sprite(Rect2(x+18,12,54,54),["log","ore","soul"][i])
		_label(Rect2(x+82,7,52,35),C.STOCK[i],18,SUN)
		stocks.append(_label(Rect2(x+132,6,89,36),"",22,WHITE))
		yields.append(_label(Rect2(x+82,41,140,29),"",16,Color("edd5ad")))
	pause_button = _button(Rect2(966,16,105,48),"暂停",_pause,BROWN,FIELD)
	speed_button = _button(Rect2(1076,16,105,48),"1 ×",_speed,BROWN,FIELD)
	_button(Rect2(1186,16,105,48),"保存",_save.bind(true),BROWN,FIELD)
	_button(Rect2(1296,16,105,48),"重开",_ask_reset,BROWN,FIELD)
	reset_dialog = ConfirmationDialog.new()
	reset_dialog.title = "重新建村"
	reset_dialog.dialog_text = "要清空本次桃源村的建设与破封进度吗？"
	reset_dialog.ok_button_text = "重新开始"
	reset_dialog.cancel_button_text = "取消"
	reset_dialog.confirmed.connect(_reset_game)
	add_child(reset_dialog)

func _board() -> void:
	_wood(Rect2(30,111,348,129))
	summary = _button(Rect2(36,117,336,117),"",_show_book.bind(0),INK)
	intro = _label(Rect2(54,126,306,31),"",20,SUN)
	quest_bar = _bar(Rect2(54,167,300,10),Color("dfa5f8"),Color("75516b"))
	goals = _label(Rect2(54,185,306,36),"",17,WHITE)
	journal = _button(Rect2(1104,114,147,60),"塔内研究",_show_book.bind(0),BROWN,FIELD,20)
	village = _button(Rect2(1260,114,150,60),"村落建设",_show_book.bind(1),JADE,FIELD,20)
	var tower_hit := _button(Rect2(616,92,208,238),"",_show_book.bind(0))
	tower_hit.tooltip_text = "锁妖塔 · 魔王居所"
	for key in ["normal","hover","pressed","focus"]:
		tower_hit.add_theme_stylebox_override(key,StyleBoxEmpty.new())
	for j in 4:
		_host(j)
	for i in C.WORKERS.size():
		var b = _button(Rect2(0,0,168,189),"",_select.bind(i),FIELD,INK,17,true)
		b.person = i
		b.dragging.connect(_begin_drag)
		b.assigned.connect(_assign)
		var pic := _sprite(Rect2(0,0,108,96),C.WORKERS[i][1])
		b.portrait = pic.texture
		var name_l := _label(Rect2(0,0,130,31),C.WORKERS[i][0],20,INK,true)
		var tag := _label(Rect2(0,0,130,28),"劳动力",15,MUTED,true)
		var under := _paper(Rect2(0,0,100,4),INK)
		workers.append([b,pic,name_l,tag,under])
	_paper(Rect2(0,819,1440,81),INK)
	_paper(Rect2(0,822,1440,3),TAN)
	hint = _label(Rect2(28,837,435,44),"",17,SUN)
	notice = _label(Rect2(462,837,705,44),"",17,WHITE)
	route = _button(Rect2(1176,835,233,48),"",_change_route,PLUM,WHITE,16)

func _host(j:int) -> void:
	var x:int = CENTERS[j]-108
	var r:=Rect2(x,354,216,276)
	var accent:=Color(HOST_TINT[j])
	_paper(Rect2(r.position+Vector2(5,7),r.size),Color("453129aa"))
	var b = _button(r,"",_site.bind(j),FIELD,INK,18,true)
	b.job = j
	b.assigned.connect(_assign)
	_paper(Rect2(x+7,361,202,42),accent)
	var title_l := _label(Rect2(x+13,360,126,42),C.JOBS[j],23,WHITE,true)
	var count_l := _label(Rect2(x+131,362,72,38),"",15,WHITE,true)
	_paper(Rect2(x+9,407,198,138),INK)
	var pic := _sprite(Rect2(x+12,410,192,132),C.SPIRITS[j].sprite if j<2 else ["trip","home"][j-2])
	var rate_l := _label(Rect2(x+4,548,208,32),"",18,INK,true)
	var desc := _label(Rect2(x+4,577,208,27),"",15,MUTED,true)
	var line := _bar(Rect2(x+12,606,192,6),accent,Color("d9c697"))
	sites.append([b,title_l,count_l,rate_l,desc,pic,line])
	if j==2:
		travel=line

func _stack() -> void:
	var key := [state.jobs.duplicate(),selected,dragging]
	if key==signature:
		return
	signature = key
	for j in 4:
		var group := []
		for i in state.jobs.size():
			if state.jobs[i]==j:
				group.append(i)
		var n := group.size()
		var cols := mini(n,3)
		var w := 168 if n==1 else (126 if n==2 else 88)
		var h := 183 if n==1 else (160 if n==2 else (137 if n==3 else 91))
		var zoom := 3 if n==1 else (1 if n>3 else 2)
		for k in n:
			var i:int=group[k]
			var nodes:Array=workers[i]
			var b=nodes[0]
			var y:=618+(k/cols)*(h+4)
			var x:int=CENTERS[j]+(k%cols)*(w+4)-((w+4)*cols-4)/2
			var cx := x+w/2
			b.job=j
			b.position=Vector2(x,y)
			b.size=Vector2(w,h)
			b.tooltip_text="%s  ·  %s\n拖到另一张大卡即可换岗" % [C.WORKERS[i][0],C.JOBS[j]]
			_tint(b,Color("ffce75") if selected==i else FIELD,INK,PEACH if selected==i else INK)
			nodes[1].size=Vector2(36,32)*zoom
			nodes[1].position=Vector2(cx-18*zoom,y+(8 if n>3 else 14))
			nodes[2].position=Vector2(x,y+(44 if n>3 else 17+32*zoom))
			nodes[2].size=Vector2(w,30)
			nodes[3].position=Vector2(x,y+h-36)
			nodes[3].size=Vector2(w,28)
			nodes[4].position=Vector2(x+3,y+h-6)
			nodes[4].size=Vector2(w-6,3)
	for i in workers.size():
		for node in workers[i]:
			node.visible = i < state.jobs.size()
			node.modulate.a = 0.45 if i==dragging else 1.0
		if i<state.jobs.size():
			workers[i][3].visible=state.jobs.count(state.jobs[i])<=2
	for s in sites:
		_tint(s[0],FIELD,INK,SUN if selected>=0 or dragging>=0 else INK)

func _begin_drag(i:int) -> void:
	dragging=i
	selected=-1
	_refresh()

func _tower() -> void:
	modal=Control.new()
	_place(modal,Rect2(0,0,1440,900))
	overlay_parent=modal
	var veil:=_paper(Rect2(0,0,1440,900),Color("20152cc9"))
	veil.mouse_filter=MOUSE_FILTER_STOP
	veil.gui_input.connect(_dismiss)
	_wood(Rect2(232,120,976,660))
	_label(Rect2(270,145,400,50),"锁 妖 塔   /   魔王居所",26,SUN)
	balance = _label(Rect2(698,145,370,48),"",17,FIELD,true)
	_button(Rect2(1084,145,94,48),"返回",_close_book,BROWN)
	_paper(Rect2(268,214,420,234),Color("593747"))
	title = _label(Rect2(285,226,389,44),"",22,WHITE)
	story = _label(Rect2(286,268,389,31),"",16,SUN)
	objective = _label(Rect2(286,305,384,32),"",17,WHITE)
	meter = _bar(Rect2(286,345,384,10),Color("d6abea"),Color("805671"))
	unlock = _button(Rect2(285,373,386,53),"",_action.bind("seal",0),SUN,INK,18)
	_paper(Rect2(268,463,420,90),FIELD)
	tower_label = _label(Rect2(284,471,230,33),"",19)
	status = _label(Rect2(284,508,218,26),"",15,MUTED)
	upgrade = _button(Rect2(519,482,155,50),"升级锁妖塔",_action.bind("tower",0))
	_label(Rect2(274,568,405,39),"桃源村札记",20,SUN)
	_label(Rect2(274,614,405,100),"树精和石精平时也会自己生产木石。\n拖动小妖帮忙，或组队寻回灵能。\n塔里研究咒文，凑齐灵能就能解封。",17,FIELD)
	for i in 2:
		tabs.append(_button(Rect2(716+i*232,214,222,59),["塔内研究","村落建设"][i],_open_tab.bind(i)))
	for i in 4:
		var y := 288+i*112
		_paper(Rect2(716,y,454,98),FIELD)
		var heading := _label(Rect2(731,y+10,271,31),"",19)
		var desc := _label(Rect2(731,y+50,275,28),"",15,MUTED)
		var act := _button(Rect2(1009,y+15,146,68),"",_row_action.bind(i),JADE,WHITE,15)
		rows.append([heading,desc,act])
	overlay_parent=null
	modal.hide()
	_open_tab(0)

func _show_book(i:int) -> void:
	get_viewport().gui_release_focus()
	selected=-1
	modal.show()
	_open_tab(i)

func _close_book() -> void:
	modal.hide()
	get_viewport().gui_release_focus()

func _dismiss(event:InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		_close_book()

func _unhandled_input(event:InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_close_book()
		selected=-1
		_refresh()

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
		"build": _message("%s建好了！新伙伴在小妖居等候。" % C.BUILDINGS[i][0] if i==2 else "%s建好了！" % C.BUILDINGS[i][0])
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
	_repaint()
	_stack()
	var rate: Array = state.rates()
	var trip: Array = C.ROUTES[state.route]
	if not textures.has("mountain"):
		textures["mountain"] = ImageTexture.create_from_image(Sprites.new().draw_sprite("mountain"))
	sites[2][5].texture = textures["mountain" if state.route else "trip"]
	var eta := "尚未出发" if rate[2]==0 else "%d 秒后返回" % ceili((trip[1]-state.progress[state.route])/rate[2])
	for i in 3:
		stocks[i].text = str(floori(state.stock[i])) if state.stock[i]<1000000 else "%.1f 万" % (state.stock[i]/10000.0)
		yields[i].text = "+%.1f / 秒" % rate[i] if i<2 else "+%d / 趟" % state.trip_reward()
	for j in 4:
		var n:int = state.jobs.count(j)
		sites[j][2].text = "资源型" if j<2 else "%d 只" % n
		if j<2:
			sites[j][3].text = "%s  +%.1f / 秒" % [C.STOCK[j],rate[j]]
			sites[j][4].text = "自生 %.1f    帮工 %d 只" % [state.passive(j),n]
			sites[j][6].value = 100*fposmod(state.stock[j],1.0)
		elif j==2:
			sites[j][3].text=trip[0]
			sites[j][4].text=eta
		else:
			sites[j][3].text="休息中" if n else "空闲"
			sites[j][4].text="拖回这里可休息"
			sites[j][6].value=100.0*n/state.jobs.size()
	travel.value = 100*state.progress[state.route]/trip[1]
	route.disabled = not state.known[2]
	route.text = "改道 · %s  (+%d)" % [C.ROUTES[1-state.route][0],C.ROUTES[1-state.route][2]+state.buildings[3]] if state.known[2] else "研究寻脉罗盘后可改道"
	hint.text = "拖动小妖卡，叠到树精、石精或寻灵队上" if selected<0 else "已选 %s，点击目标卡即可派工" % C.WORKERS[selected][0]
	balance.text = "木材  %d      石料  %d" % [state.stock[0],state.stock[1]]
	title.text = "魔王居所   ·   封印已解 %d / 3" % state.stage
	story.text = "「%s」" % C.SPEECH[state.stage]
	summary.tooltip_text = story.text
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
	intro.text = "锁妖塔  ·  %d 级     已解封 %d / 3" % [state.tower,state.stage]
	quest_bar.value = meter.value
	goals.text = unlock.text+"   ›"
	if state.stage<3 and state.known[C.SEALS[state.stage][2]]:
		goals.text = objective.text+"   ›" if why!="" else unlock.text+"   ›"
	if state.research>=0:
		journal.text="研究中  %d 秒" % ceili(state.remaining)
	else:
		journal.text="塔内研究"
	if toast_left<=0:
		if speed==0:
			notice.text = "已暂停。点击「继续」恢复生产与研究。"
		elif state.stage==3:
			notice.text = "大王回到桃源村了。今晚摆宴，谁都不许加班！"
		elif state.research>=0:
			notice.text = "塔内正在研究「%s」，还需 %d 秒。" % [C.TECH[state.research][0],ceili(state.remaining)]
		elif rate[2]==0 and state.stage<3:
			notice.text = "寻灵队缺人。派一只小妖去寻灵，带回解开封印的灵能。"
		else:
			notice.text = "树精和石精会自己生产。派小妖去寻灵，就能帮大王解封。"

func _process(delta: float) -> void:
	toast_left -= delta
	refresh_clock += delta
	save_clock += delta
	if speed>0:
		work_time += delta
		for i in state.jobs.size():
			# Keep the hit rectangle still while a working sprite bobs.
			var offset := 8 if state.jobs.count(state.jobs[i])>3 else 14
			if state.jobs[i]!=3 and sin(work_time*4+i*2)>0.45:
				offset -= 3
			workers[i][1].position.y = workers[i][0].position.y + offset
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
	petals.running = speed>0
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
	if what==NOTIFICATION_DRAG_END and dragging>=0:
		dragging=-1
		_refresh()
	if ready_to_save and save_enabled:
		if what==NOTIFICATION_WM_CLOSE_REQUEST:
			_save()
			get_tree().quit()
		elif what==NOTIFICATION_APPLICATION_FOCUS_OUT:
			_save()
