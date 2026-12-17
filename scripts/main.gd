extends Control
const Catalog=preload("res://scripts/catalog.gd")
const State=preload("res://scripts/idle_state.gd")
const SaveStore=preload("res://scripts/save_store.gd")
const Art=preload("res://scripts/world_art.gd")
const PAPER=Color("f1e8d3")
const CREAM=Color("fbf4e2")
const INK=Color("423e31")
const MUTED=Color("7c7565")
const GREEN=Color("597e63")
const EDGE=Color("cfc2a5")
const GOLD=Color("a87e43")
const PURPLE=Color("81728f")
var state=State.new()
var store=SaveStore.new()
# Tests can instantiate the real interface without using the player's save slot.
var save_enabled:=true
var loaded_ready:=false
var page:="village"
var selected_worker:=-1
var refresh_timer:=0.0
var save_timer:=0.0
var resource_labels: Dictionary={}
var resource_rates: Dictionary={}
var resource_bars: Dictionary={}
var building_ui: Dictionary={}
var research_ui: Dictionary={}
var worker_buttons: Dictionary={}
var recruit_buttons: Dictionary={}
var job_buttons: Dictionary={}
var worker_grid: GridContainer
var worker_detail: Label
var population_label: Label
var village_view: HBoxContainer
var tower_view: HBoxContainer
var village_tab: Button
var tower_tab: Button
var stage_label: Label
var stage_progress: ProgressBar
var offer_label: Label
var offer_cost: Label
var offer_button: Button
var research_status: Label
var log_label: Label
var save_label: Label
var reset_dialog: ConfirmationDialog
var offline_dialog: AcceptDialog
var art_village: Control
var art_tower: Control

func _ready() -> void:
	var report: Dictionary={}
	if save_enabled:
		report=store.load_and_settle(state)
	else:
		state.reset()
	_create_theme()
	_build_ui()
	_rebuild_workers()
	_refresh()
	loaded_ready=true
	if save_enabled:
		get_tree().auto_accept_quit=false
		if not report.get("loaded",false):
			_save()
		elif not report.get("saved",false):
			save_label.text="存档写入失败"
		if float(report.get("credited",0.0))>=5.0 or bool(report.get("damaged",false)):
			_show_offline.call_deferred(report)

func _style(fill: Color,border: Color=EDGE,radius: int=9,margin: float=8.0) -> StyleBoxFlat:
	var box:=StyleBoxFlat.new()
	box.bg_color=fill
	box.border_color=border
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.content_margin_left=margin
	box.content_margin_right=margin
	box.content_margin_top=margin
	box.content_margin_bottom=margin
	return box

func _create_theme() -> void:
	var t:=Theme.new()
	var font:=SystemFont.new()
	font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","PingFang SC","Noto Sans CJK SC","Source Han Sans SC","WenQuanYi Zen Hei","Arial"])
	font.allow_system_fallback=true
	t.default_font=font
	t.default_font_size=17
	t.set_color("font_color","Label",INK)
	t.set_color("font_color","Button",INK)
	t.set_color("font_hover_color","Button",INK)
	t.set_color("font_pressed_color","Button",Color("fff7e7"))
	t.set_color("font_disabled_color","Button",Color("9b9585"))
	t.set_stylebox("panel","PanelContainer",_style(CREAM))
	t.set_stylebox("normal","Button",_style(Color("e9dfc6"),EDGE,8,5))
	t.set_stylebox("hover","Button",_style(Color("dfd9b4"),GREEN,8,5))
	t.set_stylebox("pressed","Button",_style(GREEN,GREEN,8,5))
	t.set_stylebox("disabled","Button",_style(Color("e5dfcc"),Color("d8ceba"),8,5))
	t.set_stylebox("focus","Button",_style(Color(0,0,0,0),GREEN,8,2))
	t.set_stylebox("background","ProgressBar",_style(Color("e2d8bd"),Color("e2d8bd"),3,0))
	t.set_stylebox("fill","ProgressBar",_style(GREEN,GREEN,3,0))
	t.set_constant("separation","VBoxContainer",8)
	t.set_constant("separation","HBoxContainer",10)
	t.set_constant("h_separation","GridContainer",7)
	t.set_constant("v_separation","GridContainer",7)
	theme=t

func _label(value: String,px: int=17,color: Color=INK) -> Label:
	var l:=Label.new()
	l.text=value
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",color)
	return l

func _button(value: String,callback: Callable,min_size: Vector2=Vector2(110,36),primary: bool=false) -> Button:
	var b:=Button.new()
	b.text=value
	b.custom_minimum_size=min_size
	b.pressed.connect(callback)
	if primary:
		b.add_theme_stylebox_override("normal",_style(GREEN,GREEN,8,5))
		b.add_theme_stylebox_override("hover",_style(Color("729478"),GREEN,8,5))
		b.add_theme_color_override("font_color",Color("fff7e7"))
		b.add_theme_color_override("font_hover_color",Color("fff7e7"))
	return b

func _panel(parent: Node, min_size: Vector2=Vector2.ZERO, expand: bool=false, color: Color=CREAM,margin: float=9.0) -> VBoxContainer:
	var panel:=PanelContainer.new()
	panel.custom_minimum_size=min_size
	panel.add_theme_stylebox_override("panel",_style(color,EDGE,10,margin))
	parent.add_child(panel)
	if expand:
		panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var box:=VBoxContainer.new()
	box.add_theme_constant_override("separation",5)
	panel.add_child(box)
	return box

func _bar() -> ProgressBar:
	var bar:=ProgressBar.new()
	bar.show_percentage=false
	bar.max_value=1
	bar.custom_minimum_size=Vector2(0,8)
	return bar

func _grow(parent: Node) -> void:
	var spacer:=Control.new()
	if parent is HBoxContainer:
		spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	else:
		spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL
	parent.add_child(spacer)

func _build_ui() -> void:
	var bg:=ColorRect.new()
	bg.color=PAPER
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var outer:=MarginContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:
		outer.add_theme_constant_override("margin_"+side,22 if side in ["left","right"] else 16)
	add_child(outer)
	var root:=VBoxContainer.new()
	root.add_theme_constant_override("separation",9)
	outer.add_child(root)
	var header:=HBoxContainer.new()
	root.add_child(header)
	header.add_child(_label("锁妖塔 · 小妖当家",31))
	header.add_child(_label("妖村经营  /  科技修行",16,MUTED))
	_grow(header)
	save_label=_label("本地存档",14,MUTED)
	header.add_child(save_label)
	header.add_child(_button("保存",_save,Vector2(90,36)))
	header.add_child(_button("重开",_confirm_reset,Vector2(90,36)))
	var resource_row:=HBoxContainer.new()
	root.add_child(resource_row)
	for key in Catalog.RESOURCE_IDS:
		var item:=_panel(resource_row,Vector2(0,66),true,CREAM,8)
		var row:=HBoxContainer.new()
		item.add_child(row)
		row.add_child(_label(Catalog.RESOURCE_NAMES[key],18,INK))
		var value:=_label("",24,INK)
		resource_labels[key]=value
		row.add_child(value)
		_grow(row)
		var rate:=_label("",15,GREEN)
		resource_rates[key]=rate
		row.add_child(rate)
		var bar:=_bar()
		resource_bars[key]=bar
		item.add_child(bar)
	var tabs:=HBoxContainer.new()
	root.add_child(tabs)
	village_tab=_button("妖村 · 小妖当家",func(): _set_page("village"),Vector2(200,38),true)
	tabs.add_child(village_tab)
	tower_tab=_button("锁妖塔 · 科技研究",func(): _set_page("tower"),Vector2(200,38))
	tabs.add_child(tower_tab)
	_grow(tabs)
	research_status=_label("",15,PURPLE)
	tabs.add_child(research_status)
	var content:=Control.new()
	content.size_flags_vertical=Control.SIZE_EXPAND_FILL
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	root.add_child(content)
	village_view=HBoxContainer.new()
	village_view.add_theme_constant_override("separation",12)
	village_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.add_child(village_view)
	_build_village(village_view)
	tower_view=HBoxContainer.new()
	tower_view.add_theme_constant_override("separation",12)
	tower_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.add_child(tower_view)
	_build_tower(tower_view)
	var footer:=HBoxContainer.new()
	root.add_child(footer)
	log_label=_label("",15,MUTED)
	log_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	log_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	footer.add_child(log_label)
	footer.add_child(_label("放置原型 · Godot 4.6",14,MUTED))
	reset_dialog=ConfirmationDialog.new()
	reset_dialog.title="重新开始"
	reset_dialog.dialog_text="确定让小妖们重新安家？当前存档将被替换。"
	reset_dialog.ok_button_text="确认重开"
	reset_dialog.cancel_button_text="取消"
	reset_dialog.confirmed.connect(_reset)
	add_child(reset_dialog)
	offline_dialog=AcceptDialog.new()
	offline_dialog.title="小妖们等你回来"
	offline_dialog.ok_button_text="收下"
	add_child(offline_dialog)
	_set_page("village")

func _build_village(parent: HBoxContainer) -> void:
	var left:=_panel(parent,Vector2(710,0),true,CREAM,10)
	var heading:=HBoxContainer.new()
	left.add_child(heading)
	heading.add_child(_label("山脚下的小妖村",24))
	_grow(heading)
	population_label=_label("",16,MUTED)
	heading.add_child(population_label)
	art_village=Art.new()
	art_village.state=state
	art_village.custom_minimum_size=Vector2(0,306)
	art_village.size_flags_vertical=Control.SIZE_EXPAND_FILL
	left.add_child(art_village)
	var residents_header:=HBoxContainer.new()
	left.add_child(residents_header)
	residents_header.add_child(_label("小妖居民",21))
	residents_header.add_child(_label("选中小妖，安排岗位",14,MUTED))
	var scroll:=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(0,145)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	worker_grid=GridContainer.new()
	worker_grid.columns=3
	worker_grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(worker_grid)
	worker_detail=_label("尚未选择小妖。",15,MUTED)
	left.add_child(worker_detail)
	var jobs:=HBoxContainer.new()
	left.add_child(jobs)
	for job in ["spirit","crystal","food","rest"]:
		var id: String=job
		var name: String="休息" if id=="rest" else Catalog.building(id).job
		var btn:=_button(name,func(): _assign(id),Vector2(130,36))
		btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		jobs.add_child(btn)
		job_buttons[id]=btn

	var right:=_panel(parent,Vector2(610,0),true,CREAM,10)
	var head:=HBoxContainer.new()
	right.add_child(head)
	head.add_child(_label("村庄建设",24))
	_grow(head)
	head.add_child(_label("产量按分钟显示",14,MUTED))
	for definition in Catalog.BUILDINGS:
		var id: String=definition.id
		var card:=_panel(right,Vector2(0,83),false,Color("f4ecd7"),7)
		var line:=HBoxContainer.new()
		card.add_child(line)
		var info:=VBoxContainer.new()
		info.add_theme_constant_override("separation",1)
		info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		line.add_child(info)
		var title_l:=_label("",19)
		info.add_child(title_l)
		info.add_child(_label(definition.desc,14,MUTED))
		var detail:=_label("",15,GREEN)
		info.add_child(detail)
		var actions:=VBoxContainer.new()
		actions.add_theme_constant_override("separation",3)
		line.add_child(actions)
		var cost:=_label("",13,GOLD)
		actions.add_child(cost)
		var button:=_button("升级",func(): _upgrade(id),Vector2(166,35),true)
		actions.add_child(button)
		building_ui[id]={"title":title_l,"detail":detail,"cost":cost,"button":button}
	var recruit_title:=HBoxContainer.new()
	right.add_child(recruit_title)
	recruit_title.add_child(_label("招募小妖",20))
	_grow(recruit_title)
	recruit_title.add_child(_label(Catalog.cost_text(state.recruit_cost())+" / 只",14,MUTED))
	var recruits:=GridContainer.new()
	recruits.columns=2
	right.add_child(recruits)
	for species in Catalog.SPECIES:
		var id: String=species.id
		var btn:=_button(species.name+"  +",func(): _recruit(id),Vector2(0,36))
		btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		recruits.add_child(btn)
		recruit_buttons[id]=btn

func _build_tower(parent: HBoxContainer) -> void:
	var left:=_panel(parent,Vector2(805,0),true,CREAM,10)
	left.add_child(_label("锁妖塔 · 五层研究殿",24))
	left.add_child(_label("一次研究一项；在线、离线都会继续研究。",15,MUTED))
	for tech in Catalog.TECHS:
		var id: String=tech.id
		var card:=_panel(left,Vector2(0,98),false,Color("f4ecd7"),8)
		var line:=HBoxContainer.new()
		card.add_child(line)
		var info:=VBoxContainer.new()
		info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation",2)
		line.add_child(info)
		info.add_child(_label(tech.floor+"  ·  "+tech.name,20))
		info.add_child(_label(tech.desc,15,MUTED))
		info.add_child(_label(Catalog.cost_text(tech.cost)+"  /  %ds" % int(tech.duration),14,GOLD))
		var actions:=VBoxContainer.new()
		actions.add_theme_constant_override("separation",4)
		line.add_child(actions)
		var btn:=_button("开始研究",func(): _research(id),Vector2(164,36),true)
		actions.add_child(btn)
		var detail:=_label("",13,MUTED)
		detail.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		actions.add_child(detail)
		var bar:=_bar()
		actions.add_child(bar)
		research_ui[id]={"button":btn,"detail":detail,"bar":bar}
	var right:=_panel(parent,Vector2(480,0),true,CREAM,12)
	right.add_child(_label("妖王封印殿",25,PURPLE))
	art_tower=Art.new()
	art_tower.state=state
	art_tower.mode="tower"
	art_tower.custom_minimum_size=Vector2(0,242)
	right.add_child(art_tower)
	stage_label=_label("",24,PURPLE)
	right.add_child(stage_label)
	stage_progress=_bar()
	stage_progress.custom_minimum_size=Vector2(0,12)
	stage_progress.add_theme_stylebox_override("fill",_style(PURPLE,PURPLE,3,0))
	right.add_child(stage_progress)
	right.add_child(_label("每次复苏使全村采集基础倍率提高 10%。",15,MUTED))
	right.add_child(HSeparator.new())
	offer_label=_label("",18,INK)
	offer_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	right.add_child(offer_label)
	offer_cost=_label("",15,GOLD)
	offer_cost.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	right.add_child(offer_cost)
	offer_button=_button("供奉妖王",_offer,Vector2(0,45),true)
	right.add_child(offer_button)
	_grow(right)
	right.add_child(_label("本版目标：恢复妖王修为，让封印松动。",15,MUTED))

func _set_page(value: String) -> void:
	page=value
	village_view.visible=page=="village"
	tower_view.visible=page=="tower"
	_mark_selected(village_tab,page=="village")
	_mark_selected(tower_tab,page=="tower")

func _mark_selected(button: Button,active: bool) -> void:
	button.add_theme_stylebox_override("normal",_style(GREEN if active else Color("e9dfc6"),GREEN if active else EDGE,8,5))
	button.add_theme_stylebox_override("hover",_style(Color("729478") if active else Color("dfd9b4"),GREEN,8,5))
	button.add_theme_color_override("font_color",Color("fff7e7") if active else INK)
	button.add_theme_color_override("font_hover_color",Color("fff7e7") if active else INK)

func _rebuild_workers() -> void:
	for child in worker_grid.get_children():
		worker_grid.remove_child(child)
		child.queue_free()
	worker_buttons.clear()
	for worker in state.workers:
		var id: int=worker.id
		var btn:=_button("",func(): _select(id),Vector2(0,39))
		btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		worker_grid.add_child(btn)
		worker_buttons[id]=btn

func _select(id: int) -> void:
	selected_worker=id
	_refresh()

func _assign(job: String) -> void:
	if state.assign(selected_worker,job):
		_after_action()

func _recruit(kind: String) -> void:
	if state.recruit(kind):
		selected_worker=int(state.workers.back().id)
		_rebuild_workers()
		_after_action()

func _upgrade(id: String) -> void:
	if state.upgrade(id):
		_after_action()

func _research(id: String) -> void:
	if state.start_research(id):
		_after_action()

func _offer() -> void:
	if state.offer():
		_after_action()

func _after_action() -> void:
	_refresh()
	_save()

func _refresh() -> void:
	var rate: Dictionary=state.rate_per_minute()
	for key in Catalog.RESOURCE_IDS:
		resource_labels[key].text="%d / %d" % [floori(state.resources[key]),int(state.capacity())]
		resource_rates[key].text="已满" if state.resources[key]>=state.capacity()-0.0001 else "+%.1f / 分" % rate[key]
		resource_bars[key].value=state.resources[key]/state.capacity()
	population_label.text="居民 %d/%d  ·  休息 %d" % [state.workers.size(),state.population_limit(),state.count_job("rest")]
	for worker in state.workers:
		var btn: Button=worker_buttons.get(worker.id)
		if btn!=null:
			var job: String="休息" if worker.job=="rest" else Catalog.building(worker.job).job
			btn.text="%s #%02d · %s" % [Catalog.species(worker.kind).name,worker.id,job]
			_mark_selected(btn,worker.id==selected_worker)
	var selected: Dictionary=state.worker(selected_worker)
	worker_detail.text="请选择一只小妖。" if selected.is_empty() else "%s #%02d  ·  %s" % [Catalog.species(selected.kind).name,selected.id,Catalog.species(selected.kind).trait]
	for job in job_buttons:
		var btn: Button=job_buttons[job]
		btn.disabled=not state.can_assign(selected_worker,job)
		btn.text="休息" if job=="rest" else "%s %d/%d" % [Catalog.building(job).job,state.count_job(job),state.slots(job)]
	for definition in Catalog.BUILDINGS:
		var id: String=definition.id
		var ui: Dictionary=building_ui[id]
		ui.title.text="%s  ·  Lv.%d" % [definition.name,state.buildings[id]]
		if id in Catalog.RESOURCE_IDS:
			ui.detail.text="小妖 %d/%d  ·  %.1f / 分" % [state.count_job(id),state.slots(id),rate[id]]
		elif id=="storage":
			ui.detail.text="每种资源上限 %d" % int(state.capacity())
		else:
			ui.detail.text="人口上限 %d" % state.population_limit()
		var maxed: bool=state.buildings[id]>=Catalog.MAX_LEVEL
		ui.cost.text="已达最高等级" if maxed else Catalog.cost_text(state.upgrade_cost(id))
		ui.button.text="已满级" if maxed else "升级到 Lv.%d" % (state.buildings[id]+1)
		ui.button.disabled=not state.can_upgrade(id)
	for kind in recruit_buttons:
		recruit_buttons[kind].disabled=not state.can_recruit(kind)
	for tech in Catalog.TECHS:
		var id: String=tech.id
		var ui: Dictionary=research_ui[id]
		var done: bool=id in state.researched
		var active: bool=state.research_id==id
		ui.button.text="研究完成" if done else ("研究中" if active else "开始研究")
		ui.button.disabled=not state.can_research(id)
		var needs: PackedStringArray=[]
		for requirement in tech.requires:
			if requirement not in state.researched:
				needs.append(Catalog.tech_name(requirement))
		ui.detail.text="已解锁" if done else ("剩余 %.1f 秒" % state.research_left if active else ("需 "+"/".join(needs) if not needs.is_empty() else ("研究队列占用" if not state.research_id.is_empty() else "等待研究")))
		ui.bar.visible=active or done
		ui.bar.value=1.0 if done else (1.0-state.research_left/float(tech.duration) if active else 0)
	research_status.text="研究：%s  %.1fs" % [Catalog.tech_name(state.research_id),state.research_left] if not state.research_id.is_empty() else "研究队列空闲"
	stage_label.text="妖王%s · %d%%" % [Catalog.STAGES[state.stage],Catalog.PROGRESS[state.stage]]
	stage_progress.value=float(Catalog.PROGRESS[state.stage])/100.0
	if state.stage>=Catalog.OFFERINGS.size():
		offer_label.text="修为已经恢复，封印开始松动！"
		offer_cost.text="暂不破封；征战功能留待后续版本。"
		offer_button.text="本版目标已达成"
	else:
		var offering: Dictionary=Catalog.OFFERINGS[state.stage]
		offer_label.text="下一阶段：%s\n研究前置：%s" % [Catalog.STAGES[state.stage+1],Catalog.tech_name(offering.requires)]
		offer_cost.text="供奉需要："+Catalog.cost_text(offering.cost)
		offer_button.text="供奉妖王"
	offer_button.disabled=not state.can_offer()
	log_label.text=state.logs[0] if not state.logs.is_empty() else ""

func _process(delta: float) -> void:
	if not loaded_ready:
		return
	var result: Dictionary=state.advance(delta)
	refresh_timer+=delta
	save_timer+=delta
	if refresh_timer>=0.2 or not result.finished.is_empty():
		refresh_timer=0
		_refresh()
	if save_timer>=10.0 or not result.finished.is_empty():
		_save()

func _save() -> void:
	save_timer=0
	if not loaded_ready and state.resources.is_empty():
		return
	if save_enabled:
		save_label.text="已保存" if store.save(state) else "保存失败，请检查本地存档"
	else:
		save_label.text="测试模式"

func _show_offline(report: Dictionary) -> void:
	var gained: Dictionary=report.get("gained",{})
	var duration:=int(report.get("credited",0.0))
	var parts: PackedStringArray=[]
	for key in Catalog.RESOURCE_IDS:
		parts.append("%s +%d" % [Catalog.RESOURCE_NAMES[key],floori(gained.get(key,0))])
	var intro: String="离线 %dh %dm（最多结算 8 小时）\n%s" % [floori(duration/3600.0),floori(fmod(duration,3600)/60.0),"  ·  ".join(parts)]
	for id in report.get("finished",[]):
		intro+="\n完成研究："+Catalog.tech_name(id)
	if report.get("damaged",false):
		intro+="\n发现异常存档，已尝试备用存档；无有效备份时新建村庄。"
	if report.get("loaded",false) and not report.get("saved",false):
		intro+="\n写入失败：请检查存档后手动保存。"
	offline_dialog.dialog_text=intro
	offline_dialog.popup_centered(Vector2i(550,230))

func _confirm_reset() -> void:
	reset_dialog.popup_centered(Vector2i(470,165))

func _reset() -> void:
	state.reset()
	selected_worker=-1
	_rebuild_workers()
	_set_page("village")
	_refresh()
	_save()

func _notification(what: int) -> void:
	if not loaded_ready or not save_enabled:
		return
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		_save()
		get_tree().quit()
	elif what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		_save()
