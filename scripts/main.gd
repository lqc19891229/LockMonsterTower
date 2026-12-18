extends Control
const C=preload("res://scripts/catalog.gd")
const Plans=preload("res://scripts/blueprints.gd")
const Model=preload("res://scripts/village.gd")
const Store=preload("res://scripts/storage.gd")
const Art=preload("res://scripts/art.gd")
const Board=preload("res://scripts/board.gd")
const INK=Color("202b32")
const PINE=Color("27564d")
const LIGHT=Color("ffefc4")
const GOLD=Color("ffd17e")
const PALE=Color("ccdebb")
const LINE=Color("99734c")
const PLUM=Color("894435")
const BROWN=Color("624239")
var sim
var board=Board.new()
var art=Art.new()
var save_enabled:=true
var speed:=1
var previous:=1
var timer:=0.0
var autosave:=0.0
var stock_labels:=[]
var speed_controls:=[]
var tools:=[]
var plan_tools:=[]
var plan_button:Button
var layout_parent:Control
var plan_window:Control
var plan_status:Label
var defer_button:Button
var cards:=[]
var time_l:Label
var stats:Label
var fire:Label
var quest:Button
var detail:Label
var desc:Label
var extra:Label
var hint:Label
var note:Label
var crew:Label
var add:Button
var sub:Button
var reset:ConfirmationDialog
var selection_pic:TextureRect
var demo:Button
var zoom_label:Label
var tooltip_l:Label
var reset_speed:=1
var selected_icon:=-1
var shown_note:=""
var notice_time:=0.0

func _ready() -> void:
	var f:=SystemFont.new()
	f.font_names=PackedStringArray(["Microsoft YaHei UI","PingFang SC","Noto Sans CJK SC","WenQuanYi Zen Hei"])
	f.allow_system_fallback=true
	theme=Theme.new()
	theme.default_font=f
	theme.default_font_size=17
	texture_filter=TEXTURE_FILTER_NEAREST
	if save_enabled: sim=Store.read_slot()
	var fresh:bool=sim==null
	if fresh: sim=Model.new(randi_range(1,999999))
	layout_parent=self
	_place(board,Rect2(0,81,1104,639))
	board.setup(sim,art)
	board.chosen.connect(_pick)
	board.cancelled.connect(_cancel)
	_header()
	_sidebar()
	_dock()
	reset=ConfirmationDialog.new()
	reset.title="重新开村"
	reset.dialog_text="新地图会覆盖本次村落进度，确定重新开始吗？"
	reset.ok_button_text="新村落"
	reset.cancel_button_text="继续本局"
	add_child(reset)
	reset.confirmed.connect(_new_game)
	reset.canceled.connect(func():speed=reset_speed)
	_plan_window()
	if save_enabled: get_tree().auto_accept_quit=false
	_refresh()
	if fresh: _open_plans()

func _place(node:Control,r:Rect2) -> void:
	layout_parent.add_child(node)
	node.position=r.position
	node.size=r.size

func _panel(x:int,y:int,w:int,h:int,color:Color) -> void:
	var n:=ColorRect.new()
	n.color=color
	n.mouse_filter=MOUSE_FILTER_IGNORE
	_place(n,Rect2(x,y,w,h))

func _text(x:int,y:int,w:int,h:int,line:String,px:=17,color:=LIGHT,center:=false) -> Label:
	var n:=Label.new()
	n.mouse_filter=MOUSE_FILTER_IGNORE
	n.clip_text=true
	n.text=line
	n.add_theme_font_size_override("font_size",px)
	n.add_theme_color_override("font_color",color)
	n.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	n.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	_place(n,Rect2(x,y,w,h))
	return n

func _style(bg:Color,border:Color) -> StyleBoxFlat:
	var st:=StyleBoxFlat.new()
	st.bg_color=bg
	st.border_color=border
	st.set_border_width_all(2)
	return st

func _button(x:int,y:int,w:int,h:int,line:String,fn:Callable,color:=PINE,px:=17) -> Button:
	var b:=Button.new()
	b.clip_text=true
	b.focus_mode=Control.FOCUS_NONE
	b.text=line
	b.add_theme_font_size_override("font_size",px)
	b.add_theme_stylebox_override("normal",_style(color,color.lightened(0.2)))
	b.add_theme_stylebox_override("hover",_style(color.lightened(0.12),GOLD))
	b.add_theme_stylebox_override("pressed",_style(PLUM,GOLD))
	b.add_theme_stylebox_override("disabled",_style(Color("313d41"),Color("49504a")))
	b.add_theme_color_override("font_color",LIGHT)
	b.add_theme_color_override("font_disabled_color",Color("c1c6ad"))
	b.pressed.connect(fn)
	b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	_place(b,Rect2(x,y,w,h))
	return b

func _pic(x:int,y:int,w:int,h:int,tex:Texture2D) -> TextureRect:
	var n:=TextureRect.new()
	n.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	n.mouse_filter=MOUSE_FILTER_IGNORE
	n.texture=tex
	_place(n,Rect2(x,y,w,h))
	return n

func _header() -> void:
	_panel(0,0,1440,81,INK)
	_panel(0,78,1440,3,LINE)
	_panel(19,15,47,48,PLUM)
	_text(19,14,47,48,"妖",28,GOLD,true)
	_text(80,8,139,37,"桃 源 村",24,LIGHT)
	time_l=_text(81,43,132,24,"",15,PALE)
	for i in 6:
		var x:=213+i*134
		_panel(x,17,2,44,Color("4d5146"))
		_pic(x+10,21,36,36,art.icons[i])
		_text(x+54,8,76,26,C.ITEMS[i],15,PALE)
		stock_labels.append(_text(x+54,32,80,35,"",22,GOLD))
	for i in 4:
		var v:int=[0,1,2,4][i]
		speed_controls.append(_button(1028+i*59,18,54,42,["暂停","1×","2×","4×"][i],_speed.bind(v),PINE,16))
	_button(1274,18,66,42,"保存",_save.bind(true),BROWN,16)
	_button(1348,18,72,42,"重开",_ask,BROWN,16)

func _sidebar() -> void:
	_panel(1104,81,336,819,INK)
	_panel(1104,81,3,819,LINE)
	_text(1129,98,285,34,"山中小报",22,GOLD)
	stats=_text(1129,140,295,57,"",17)
	fire=_text(1129,200,298,31,"",16,GOLD)
	_panel(1128,244,288,2,LINE)
	_text(1129,254,282,37,"接通灵脉",20,GOLD)
	hint=_text(1129,292,295,32,"",16,PALE)
	quest=_button(1128,338,288,46,"",_offer,PLUM)
	_panel(1128,405,288,2,LINE)
	selection_pic=_pic(1128,419,66,77,null)
	detail=_text(1204,434,215,50,"",22,GOLD)
	desc=_text(1129,503,290,82,"",16,LIGHT)
	desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	extra=_text(1129,592,290,82,"",16,PALE)
	sub=_button(1128,688,62,46,"−",_assign.bind(-1),PINE,24)
	add=_button(1353,688,62,46,"＋",_assign.bind(1),PINE,23)
	crew=_text(1190,686,162,49,"",17,LIGHT,true)
	demo=_button(1128,751,288,44,"拆除并退还建材",_remove,PLUM,16)
	_button(1128,822,136,47,"回到祭坛",board.center_map,BROWN,16)
	zoom_label=_text(1271,824,145,42,"",15,PALE,true)

func _dock() -> void:
	_panel(0,720,1104,180,INK)
	_panel(0,720,1104,3,LINE)
	note=_text(17,726,528,33,"",16,GOLD)
	for i in Plans.MILESTONES.size():
		plan_tools.append(_button(549+i*124,726,118,33,"",_use_plan.bind(i),BROWN,16))
	plan_button=_button(922,726,170,33,"",_open_plans,PLUM,16)
	plan_button.tooltip_text="开村、首次建成 2 种和 4 种建筑时各选一次。仓库、祭坛和道路除外。"
	for i in range(1,C.ROAD+1):
		var x:=13+(i-1)*99
		var b:=_button(x,763,94,101,"",_tool.bind(i),PINE)
		b.tooltip_text=C.BUILDINGS[i].desc+"\n"+C.cost_text(C.BUILDINGS[i].cost)
		tools.append(b)
		_pic(x+18,765,57,66,ImageTexture.create_from_image(art.buildings[i]))
		_text(x,831,94,28,C.BUILDINGS[i].name,16,LIGHT,true)
	tools.append(_button(1003,763,89,101,"拆除",_tool.bind(0),PLUM,17))
	tooltip_l=_text(13,866,1081,31,"中键拖动地图   ·   滚轮缩放   ·   左键放置或查看   ·   右键取消   ·   空格暂停",15,PALE)

func _plan_window() -> void:
	plan_window=Control.new()
	_place(plan_window,Rect2(0,0,1440,900))
	layout_parent=plan_window
	_panel(0,0,1440,900,Color("0e1926a8"))
	_panel(178,148,1092,620,Color("141d23"))
	_panel(174,140,1092,620,LINE)
	_panel(177,143,1086,614,INK)
	_panel(204,168,52,52,PLUM)
	_text(204,168,52,52,"图",29,GOLD,true)
	_text(274,160,410,44,"桃源村 · 营造图纸",28,GOLD)
	plan_status=_text(275,201,750,28,"",16,PALE)
	defer_button=_button(1090,170,144,44,"稍后再选  Esc",_close_plans,BROWN,16)
	for i in 3:
		var x:=204+i*350
		var button:=_button(x,251,330,409,"",_choose_plan.bind(i),Color("2c4645"))
		var label:=_text(x+13,267,304,28,"",16,PALE,true)
		_panel(x+88,307,154,130,Color("24393b"))
		_panel(x+88,435,154,2,LINE)
		var icon:=_pic(x+117,313,96,112,null)
		var title:=_text(x+10,448,310,42,"",25,GOLD,true)
		var desc_l:=_text(x+5,493,320,36,"",16,LIGHT,true)
		var cost:=_text(x+7,540,316,28,"",16,PALE,true)
		_panel(x+39,593,252,46,PLUM)
		_text(x+39,593,252,46,"习得图纸",18,LIGHT,true)
		cards.append({"button":button,"title":title,"icon":icon,"label":label,"desc":desc_l,"cost":cost})
	_text(204,676,1030,31,"三选一  ·  习得后可在本局反复建造，选址时才扣除建材。",17,GOLD,true)
	_text(204,711,1030,28,"开村、首次建成 2 种和 4 种建筑时各获得一次机会。仓库、祭坛和道路不计入。",15,PALE,true)
	plan_window.hide()
	layout_parent=self

func _open_plans() -> void:
	if sim.plans.available()<=0 or reset.visible: return
	board.dragging=false
	board.hover=C.NONE
	plan_status.text="第 %d / %d 轮     ·     剩余 %d 次选择     ·     村落已暂停" % [
		sim.plans.learned.size()+1,Plans.MILESTONES.size(),sim.plans.available()]
	for i in cards.size():
		var k:int=sim.plans.offer[i]
		var b:Dictionary=C.BUILDINGS[k]
		var card:Dictionary=cards[i]
		for j in Plans.GROUPS.size():
			if k in Plans.GROUPS[j]:
				card.label.text=Plans.LABELS[j]+("   ·   %d 岗位" % b.slots if b.slots else "   ·   无需派工")
		card.icon.texture=ImageTexture.create_from_image(art.buildings[k])
		card.title.text=b.name
		card.desc.text=b.desc
		card.cost.text="造价    "+C.cost_text(b.cost)
	plan_window.show()
	_refresh()

func _close_plans() -> void:
	plan_window.hide()
	_refresh()

func _choose_plan(index:int) -> void:
	if not plan_window.visible or index<0 or index>=sim.plans.offer.size(): return
	var kind:int=sim.plans.offer[index]
	if not sim.plans.choose(kind): return
	plan_window.hide()
	board.tool=kind
	sim.last_event="习得%s，点击地图建造，右键可稍后再建。" % C.BUILDINGS[kind].name
	_refresh()
	_save()

func _use_plan(index:int) -> void:
	if index<sim.plans.learned.size(): _tool(sim.plans.learned[index])

func _refresh_plans() -> void:
	var count:int=sim.plans.available()
	var known:int=sim.plans.learned.size()
	plan_button.disabled=count==0
	if count>0:
		plan_button.text="选图纸  ·  %d 次" % count
	elif known<Plans.MILESTONES.size():
		plan_button.text="下轮图纸  %d / %d 种" % [sim.plans.completed.size(),Plans.MILESTONES[known]]
	else:
		plan_button.text="图纸已选齐"
	for i in plan_tools.size():
		var button:Button=plan_tools[i]
		button.visible=i<known
		if i<known:
			var kind:int=sim.plans.learned[i]
			var b:Dictionary=C.BUILDINGS[kind]
			if button.text!=b.name:
				button.text=b.name
				button.tooltip_text=b.desc+"\n"+C.cost_text(b.cost)
			button.disabled=board.tool==kind

func _speed(v:int) -> void:
	speed=v
	if v>0: previous=v
	_refresh()

func _tool(k:int) -> void:
	if not sim.plans.is_open(k): return
	board.tool=k if board.tool!=k else -1
	sim.last_event=""
	_refresh()

func _pick(p:Vector2i) -> void:
	if not sim.map.inside(p): return
	var t:int=board.tool
	shown_note=""
	if t>0:
		if sim.place(p,t):
			board.selected=p
			if t!=C.ROAD and not Input.is_key_pressed(KEY_SHIFT): board.tool=-1
	elif t==0:
		if sim.demolish(p):
			board.selected=C.NONE
			board.tool=-1
		else:
			sim.last_event="这里没有可拆除的建筑"
	else:
		board.selected=p
		sim.last_event=""
	_refresh()

func _cancel() -> void:
	board.tool=-1
	sim.last_event=""
	_refresh()

func _remove() -> void:
	if sim.demolish(board.selected): board.selected=C.NONE
	_refresh()

func _assign(n:int) -> void:
	sim.assign(board.selected,n)
	_refresh()

func _offer() -> void:
	sim.deliver()
	_refresh()

func _icon(k:int) -> void:
	if k!=selected_icon:
		selected_icon=k
		selection_pic.texture=ImageTexture.create_from_image(art.buildings[k]) if k!=-1 else null

func _inspect() -> void:
	var p:Vector2i=board.selected
	var t:int=board.tool
	add.hide()
	sub.hide()
	crew.text=""
	extra.text=""
	demo.hide()
	if t>=0:
		_icon(t if t else C.SCAFFOLD)
		detail.text="建造 · "+C.BUILDINGS[t].name if t else "拆除"
		desc.text=C.BUILDINGS[t].desc if t else "点击要拆除的建筑或道路。已投入的建材将退还。"
		extra.text=C.cost_text(C.BUILDINGS[t].cost)+"\n按住 Shift 可连续建造" if t else "保留祭坛和最后一座仓库"
		return
	if not sim.sites.has(p):
		var has_road:bool=sim.map.roads.has(p)
		_icon(C.ROAD if has_road else -1)
		if not sim.map.known(p):
			detail.text="未知山林" if p!=C.NONE else "村落营造"
			desc.text="在林地边缘建造伐木场，分派小妖。砍倒树木会揭开附近迷雾。"
			return
		var k:int=sim.map.tile(p)
		detail.text="泥土路" if has_road else C.LAND[k]
		desc.text=C.BUILDINGS[C.ROAD].desc if has_road else ["可以在这里营造建筑。","在 7 格内建伐木场，派小妖砍树。","在 7 格内建采石场，派小妖开矿。","可建农田，持续种植粮食。","在 7 格内建采集营地，收获野果。"][k]
		if k in [1,2,4]: extra.text="剩余采集次数  %d" % sim.map.amount[sim.map.index(p)]
		demo.visible=has_road
		return
	var b:Dictionary=sim.sites[p]
	var k:int=b.kind
	var data:Dictionary=C.BUILDINGS[k]
	_icon(k)
	detail.text=data.name
	desc.text=data.desc
	demo.visible=k!=C.FIRE and (k!=C.DEPOT or sim.depots().size()>1 or b.left>0)
	if b.left>0:
		extra.text="正在建造  %d%%\n空闲小妖会自动前来施工" % ((C.BUILD_TIME-b.left)*100/C.BUILD_TIME)
		if sim.builders()==0: extra.text="没有营造工，请先从其他岗位撤人"
		return
	if data.slots==0:
		if k==C.FIRE: extra.text="1 炭火可燃 40 秒\n无炭火时自动用 1 木材燃 10 秒"
		if data.has("beds"): extra.text="全村床位  %d / 6" % sim.beds()
		if k==C.DEPOT: extra.text="已启用仓库  %d 座" % sim.depots().size()
		return
	var n:int=sim.assigned(p)
	crew.text="在岗  %d / %d" % [n,data.slots]
	add.show()
	sub.show()
	add.disabled=n==data.slots or sim.builders()==0
	sub.disabled=n==0
	var details:=[]
	for i in sim.people.size():
		var w:Dictionary=sim.people[i]
		if w.job==p:
			details.append(C.PEOPLE[i]+"  ·  "+("赶路" if not w.route.is_empty() else w.note))
	extra.text="点 + 分派小妖" if n==0 else "\n".join(details)

func _refresh() -> void:
	board.refresh()
	_refresh_plans()
	var elapsed:int=sim.ticks/4
	time_l.text="%02d:%02d  ·  %s" % [elapsed/60,elapsed%60,"暂停" if speed==0 or plan_window.visible else "%d×" % speed]
	for i in 6:
		stock_labels[i].text=str(sim.stock[i])
	for i in 4:
		speed_controls[i].disabled=speed==[0,1,2,4][i]
	for i in tools.size():
		var k:int=(i+1)%(C.ROAD+1)
		tools[i].disabled=board.tool==k
	stats.text="小妖  6     营造队  %d     在岗  %d\n床位  %d / 6          饥饿  %d" % [sim.builders(),6-sim.builders(),sim.beds(),sim.hungry]
	fire.text="妖火可燃 %d 秒    ·    %d 秒后开饭" % [ceili(sim.heat/4.0),60-elapsed%60]
	hint.text="木板 %d / 8       砖块 %d / 6" % [sim.stock[3],sim.stock[4]]
	var goal:String=sim.objective()
	quest.disabled=goal!="点亮灵脉"
	quest.text="灵脉已接通" if sim.restored else ("点亮灵脉" if not quest.disabled else "等待供奉条件")
	zoom_label.text="视野  %d%%" % roundi(board.zoom/52.0*100)
	if sim.last_event!=shown_note:
		shown_note=sim.last_event
		notice_time=5.0
	if notice_time>0 and shown_note!="":
		note.text=shown_note
	elif sim.sites.size()<=2:
		note.text="先建伐木场和采石场，完工后点选建筑分派小妖。"
	elif sim.builders()==0:
		note.text="营造队无人。要建新房，可先点工作建筑的减号，撤回一只小妖。"
	else:
		note.text="建筑完工后，点选建筑，用右侧的加减号安排小妖。"

	if board.tool>0 and sim.map.inside(board.hover) and notice_time<4.25:
		var why:String=sim.allowed(board.hover,board.tool)
		note.text=why if why else "此处可以建造"+C.BUILDINGS[board.tool].name
	tooltip_l.text="目标  ·  "+goal+"      ｜      中键平移    滚轮缩放    右键取消    空格暂停"
	_inspect()

func _process(delta:float) -> void:
	if plan_window.visible: return
	var scroll:=Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	if scroll!=Vector2.ZERO and not reset.visible:
		board.focus_point+=scroll*delta*500/board.zoom
		board.hover=C.NONE
	if speed>0: sim.advance(minf(0.5,delta)*speed)
	timer+=delta
	notice_time-=delta
	autosave+=delta
	if timer>=0.12:
		timer=0
		_refresh()
	else:
		board.refresh()
	if autosave>20: _save()

func _unhandled_key_input(e:InputEvent) -> void:
	if not e.pressed or e.echo: return
	if plan_window.visible:
		if e.keycode==KEY_ESCAPE: _close_plans()
		return
	if e.keycode==KEY_SPACE: _speed(previous if not speed else 0)
	if e.keycode==KEY_ESCAPE: _cancel()
	if e.keycode==KEY_HOME: board.center_map()

func _ask() -> void:
	reset_speed=speed
	speed=0
	reset.popup_centered()

func _new_game() -> void:
	sim=Model.new(randi_range(1,999999))
	speed=1
	previous=1
	board.sim=sim
	board.selected=C.HOME
	board.last_revision=-1
	art.revision=-1
	board.center_map()
	_cancel()
	_open_plans()
	_save()

func _save(manual:=false) -> void:
	autosave=0
	if not save_enabled: return
	if not Store.write(sim): sim.last_event="存档写入失败"
	elif manual: sim.last_event="已保存当前村落"
	_refresh()

func _notification(what:int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and save_enabled and sim!=null:
		_save()
		get_tree().quit()
