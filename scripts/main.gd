extends Control
## 回合制原型的交互视图。_process 只刷新显示，不推进战斗。
const Data = preload("res://scripts/game_data.gd")
const Battle = preload("res://scripts/battle.gd")
const BG = Color("111720")
const PANEL = Color("1a2430")
const EDGE = Color("344351")
const TEXT = Color("e8e4da")
const MUTED = Color("9caabb")
const GOLD = Color("e5bd81")
const GREEN = Color("8fc6a1")
const RED = Color("e58a83")
const VIOLET = Color("bc9cde")
const ROW_Y = 121.0
const ROW_H = 140.0
var game = Battle.new()
var font: Font
var selected_floor := 0
var selected_id := -1
var drag_id := -1
var drag_start := Vector2.ZERO
var dragging := false
var buttons: Array = []
var unit_hits: Array = []
var notice := ""
var notice_time := 0.0
var confirm_restart := false
var prediction: Dictionary = {}

func _ready() -> void:
	var system_font := SystemFont.new()
	system_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "Source Han Sans SC", "WenQuanYi Zen Hei", "Arial Unicode MS", "Arial"])
	system_font.allow_system_fallback = true
	font = system_font
	game.reset()
	_refresh_prediction()
	queue_redraw()

func _refresh_prediction() -> void:
	prediction = game.preview_round()

func _predicted(unit: MonsterInstance) -> Dictionary:
	return prediction.get("units",{}).get(unit.instance_id,{})

func _process(delta: float) -> void:
	notice_time = maxf(0, notice_time-delta)
	queue_redraw()

func _box(rect: Rect2, color: Color, border: Color = Color.TRANSPARENT) -> void:
	draw_rect(rect, color)
	if border.a > 0.0:
		draw_rect(rect, border, false, 1.0)

func _label(pos: Vector2, value: String, px: int = 16, color: Color = TEXT, max_width: float = -1.0) -> void:
	var output := value
	if max_width > 0.0 and font.get_string_size(output, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > max_width:
		while output.length() > 0 and font.get_string_size(output + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > max_width:
			output = output.left(output.length()-1)
		output += "…"
	draw_string(font, pos, output, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

func _center(rect: Rect2, value: String, px: int = 16, color: Color = TEXT) -> void:
	var w := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	_label(Vector2(rect.position.x + (rect.size.x-w)*0.5, rect.position.y+rect.size.y*0.5+px*0.33), value, px, color)

func _bar(rect: Rect2, ratio: float, color: Color) -> void:
	_box(rect, Color("101820"))
	_box(Rect2(rect.position, Vector2(rect.size.x*clampf(ratio,0,1), rect.size.y)), color)

func _button(rect: Rect2, label: String, action: String, enabled: bool = true, accent: bool = false) -> void:
	var fill := Color("3c514b") if accent else Color("253541")
	if enabled and rect.has_point(get_local_mouse_position()):
		fill = fill.lightened(0.16)
	if not enabled:
		fill = Color("202a34")
	_box(rect, fill, GREEN if accent and enabled else EDGE)
	_center(rect, label, 15, TEXT if enabled else Color("63707b"))
	buttons.append({"rect":rect, "action":action, "enabled":enabled})

func _draw() -> void:
	if font == null:
		return
	buttons.clear()
	unit_hits.clear()
	_box(Rect2(0,0,1440,900), BG)
	_header()
	for f in range(Battle.KING_FLOOR, -1, -1):
		_draw_floor(f)
	_inspector()
	_roster()
	if notice_time > 0:
		_box(Rect2(430,91,570,28),Color("45394c"),VIOLET)
		_label(Vector2(443,111), notice, 14, TEXT, 542)
	if game.turn.phase == TurnManager.Phase.REWARD:
		_rewards()
	elif not game.outcome.is_empty():
		_end_screen()
	if confirm_restart:
		_restart_dialog()
	if dragging and drag_id >= 0 and game.can_act and not confirm_restart:
		var u: MonsterInstance = game.manager.get_monster(drag_id)
		if u != null and u.alive:
			var pos := get_local_mouse_position()+Vector2(10,12)
			_box(Rect2(pos,Vector2(146,48)),PANEL,u.data.color)
			_label(pos+Vector2(8,19),u.data.display_name,16,TEXT)
			_label(pos+Vector2(8,38),"容量 %d" % u.data.capacity_cost,12,MUTED)

func _header() -> void:
	_box(Rect2(0,0,1440,89),Color("18212c"))
	_box(Rect2(0,87,1440,2),Color("826b51"))
	_label(Vector2(24,34),"锁妖塔",30,GOLD)
	_label(Vector2(26,62),"万妖之劫 · 回合制",14,MUTED)
	_label(Vector2(260,30),"第 %02d 回合" % game.round_number,23,TEXT)
	_label(Vector2(260,61),"入侵批次 %d/%d · %s" % [mini(game.round_number,Battle.MAX_BATCHES),Battle.MAX_BATCHES,"布阵" if game.can_act else "结算"],14,MUTED)
	_label(Vector2(505,27),"妖王生命 %d/%d" % [game.king.current_hp,game.king.data.max_hp],15,GOLD)
	_bar(Rect2(505,39,190,11),float(game.king.current_hp)/game.king.data.max_hp,RED)
	var predicted_hp: int = prediction.get("king_hp", game.king.current_hp)
	_label(Vector2(505,69),"结算预演：妖王 %d HP" % predicted_hp,13,RED if predicted_hp < game.king.current_hp else MUTED)
	_label(Vector2(722,27),"妖力 %d / %d" % [game.qi,Battle.MAX_QI],15,VIOLET)
	_bar(Rect2(722,39,166,11),float(game.qi)/Battle.MAX_QI,VIOLET)
	_label(Vector2(722,69),"每回合恢复 %d" % game.regen,13,MUTED)
	_button(Rect2(923,20,221,46),"结算回合 [Space]","end_turn",game.can_act,true)
	_button(Rect2(1160,20,255,46),"重新开始 [R]","restart",true)
	_label(Vector2(24,110),"四层防线 · 勇者每回合最多推进一层",15,MUTED,395)

func _floor_rect(f: int) -> Rect2:
	return Rect2(24,ROW_Y+float(Battle.KING_FLOOR-f)*ROW_H,956,ROW_H-6)

func _floor_at(pos: Vector2) -> int:
	for f in range(Battle.FLOOR_COUNT):
		if _floor_rect(f).has_point(pos):
			return f
	return -1

func _draw_floor(f: int) -> void:
	var r := _floor_rect(f)
	var y := r.position.y
	var fc := Color(Data.FLOOR_COLORS[f])
	var defenders: Array[MonsterInstance] = game.manager.get_floor_monsters(f)
	var heroes: Array[MonsterInstance] = game.get_enemies(f)
	var is_core := f == Battle.KING_FLOOR
	if is_core and game.king.alive:
		defenders.append(game.king)
	var bg := Color("302a2b") if is_core else (Color("252b38") if not heroes.is_empty() else Color("19232d"))
	if r.has_point(get_local_mouse_position()):
		bg = bg.lightened(0.06)
	_box(r,bg,GOLD if f==selected_floor else EDGE)
	_box(Rect2(r.position,Vector2(4,r.size.y)),fc)
	_label(Vector2(39,y+29),"%dF · %s" % [f+1,Data.FLOOR_NAMES[f]],23,fc)
	_label(Vector2(39,y+54),Data.FLOOR_RULES[f],13,MUTED,193)
	_label(Vector2(39,y+84),"妖王专属" if is_core else "容量 %d / %d" % [game.manager.used_capacity(f),game.manager.capacity],16,GOLD if is_core else GREEN)
	_label(Vector2(39,y+108),"勇者 %d" % heroes.size() if is_core else "勇者 %d · 遗骸 %d" % [heroes.size(),game.remains[f]],13,RED if not heroes.is_empty() else MUTED)
	_box(Rect2(242,y+6,726,122),Color("151c25"))
	_label(Vector2(252,y+21),"驻守",11,GREEN)
	_label(Vector2(252,y+36),"前 → 后",10,MUTED)
	_label(Vector2(252,y+82),"入侵",11,RED)
	_label(Vector2(252,y+97),"前 → 后",10,MUTED)
	draw_line(Vector2(244,y+68),Vector2(967,y+68),EDGE,1)
	for i in range(mini(defenders.size(),6)):
		var u := defenders[i]
		var token := Rect2(302+i*108,y+12,102,50)
		_unit_token(u,token)
		if not is_core:
			unit_hits.append({"rect":token,"id":u.instance_id})
	for i in range(mini(heroes.size(),6)):
		var h := heroes[i]
		_unit_token(h,Rect2(302+i*108,y+73,102,49))
	if heroes.size()>6:
		_label(Vector2(251,y+112),"+%d" % (heroes.size()-6),13,RED)

func _unit_token(u: MonsterInstance, r: Rect2) -> void:
	var selected := not u.is_hero and u.instance_id == selected_id
	_box(r,Color("2f3a32") if selected else Color("202d36"),GOLD if selected else u.data.color.darkened(0.35))
	_label(r.position+Vector2(5,14),u.data.display_name,12,u.data.color,94)
	_label(r.position+Vector2(5,29),"HP %d  攻 %d" % [u.current_hp,u.attack],11,TEXT,94)
	_bar(Rect2(r.position+Vector2(5,34),Vector2(92,4)),float(u.current_hp)/u.data.max_hp,RED if u.is_hero else GREEN)
	var result := _predicted(u)
	var forecast := ""
	var tint := MUTED
	if not result.is_empty():
		if not result.get("alive",true):
			forecast = "预计阵亡"
			tint = RED if not u.is_hero else GREEN
		else:
			forecast = "预HP%d" % result.hp
			tint = RED if result.hp < u.current_hp else (GREEN if result.hp > u.current_hp else MUTED)
			if result.floor != u.floor_index:
				forecast += " →%dF" % (result.floor+1)
			elif result.armor > 0:
				forecast += " 盾%d" % result.armor
	else:
		forecast = "盾%d" % u.armor if u.armor>0 else ""
	if int(u.statuses.get("poison",0))>0 and forecast.length()<10:
		forecast += " 毒%d" % int(u.statuses.get("poison",0))
	_label(r.position+Vector2(5,47),forecast,10,tint,94)

func _inspector() -> void:
	_box(Rect2(995,121,421,554),PANEL,EDGE)
	var u: MonsterInstance = game.manager.get_monster(selected_id)
	if u != null and u.alive:
		_label(Vector2(1010,150),u.data.display_name,25,u.data.color)
		_label(Vector2(1010,174),"%s · 容量%d · %s" % [u.data.role,u.data.capacity_cost,"候补" if u.floor_index<0 else "%dF" % (u.floor_index+1)],14,MUTED)
		_label(Vector2(1010,202),"生命 %d/%d · 攻击 %d × %d · 护甲 %d" % [u.current_hp,u.data.max_hp,u.attack,u.data.attack_count,u.armor],14,TEXT,392)
		_bar(Rect2(1010,210,391,8),float(u.current_hp)/u.data.max_hp,GREEN)
		var y := 237.0
		for id in u.data.skills:
			_label(Vector2(1010,y),Data.SKILL_INFO.get(id,String(id)),12,TEXT,392)
			y += 18
		var forecast := _predicted(u)
		var desc := "候补可重新部署" if u.floor_index < 0 else "站位 %d · 结算后 %s" % [game.manager.get_floor_monsters(u.floor_index).find(u)+1, "阵亡" if not forecast.get("alive",true) else "HP %d · 护甲 %d" % [forecast.get("hp",u.current_hp),forecast.get("armor",u.armor)]]
		_label(Vector2(1010,294),desc,13,RED if not forecast.get("alive",true) else MUTED,392)
		# 候补没有阵型；使用显式类型化空数组，避免三元表达式产生普通 Array。
		var formation: Array[MonsterInstance] = []
		if u.floor_index >= 0:
			formation = game.manager.get_floor_monsters(u.floor_index)
		var order := formation.find(u)
		_button(Rect2(1010,310,94,34),"前移 [←]","shift_front",game.can_act and order>0)
		_button(Rect2(1109,310,94,34),"后移 [→]","shift_back",game.can_act and order>=0 and order<formation.size()-1)
		_button(Rect2(1208,310,94,34),"召回","recall",game.can_act and u.floor_index>=0 and game.waiting.size()<Battle.MAX_WAITING)
		_button(Rect2(1307,310,94,34),"炼化 +4","recycle",game.can_act and u.floor_index<0)
	else:
		var f := selected_floor
		_label(Vector2(1010,150),"%dF · %s" % [f+1,Data.FLOOR_NAMES[f]],25,Color(Data.FLOOR_COLORS[f]))
		_label(Vector2(1010,176),Data.FLOOR_RULES[f],15,MUTED)
		_label(Vector2(1010,208),"当前敌情",17,RED)
		var enemy_rows: Dictionary = {}
		for hero in game.get_enemies(f):
			enemy_rows[hero.data.display_name] = enemy_rows.get(hero.data.display_name,0)+1
		var y := 233.0
		if enemy_rows.is_empty():
			_label(Vector2(1010,y),"暂无入侵勇者",14,MUTED)
		for name_key in enemy_rows:
			if y>295:
				break
			var detail := ""
			for info in Data.HEROES:
				if info.name==name_key:
					detail=info.info
			_label(Vector2(1010,y),"%s ×%d · %s" % [name_key,enemy_rows[name_key],detail],13,TEXT,392)
			y += 21
		_label(Vector2(1010,332),"点击候补或已部署妖怪查看详情。",13,MUTED)
	_box(Rect2(1010,359,391,1),EDGE)
	_label(Vector2(1010,385),"战报",17,GOLD)
	for i in range(mini(10,game.logs.size())):
		_label(Vector2(1010,409+i*21),game.logs[i],12,TEXT if i==0 else MUTED,390)
	var next_names: Array[String] = game.get_next_batch_names()
	_label(Vector2(1010,635),"下一批：" + ("、".join(next_names) if not next_names.is_empty() else "无新增勇者"),13,GOLD,391)
	_label(Vector2(1010,660),"击败 %d · 已生成 %d · 到达4F %d" % [game.kills,game.spawned,game.breakthroughs],13,MUTED,391)

func _roster() -> void:
	_box(Rect2(0,688,1440,212),Color("17212c"))
	draw_line(Vector2(0,688),Vector2(1440,688),EDGE,1)
	_label(Vector2(24,715),"候补妖怪 %d/%d" % [game.waiting.size(),Battle.MAX_WAITING],20,TEXT)
	_label(Vector2(240,715),"每回合免费生成1只 · 同种妖怪固定基础属性",14,MUTED)
	var waiting: Array[MonsterInstance] = game.waiting
	for i in range(Battle.MAX_WAITING):
		var r := Rect2(24+i*160,729,150,130)
		if i>=waiting.size():
			_box(r,Color("121c25"),EDGE)
			_center(r,"空位",14,Color("52626e"))
			continue
		var u := waiting[i]
		_box(r,Color("343244") if selected_id==u.instance_id else PANEL,GOLD if selected_id==u.instance_id else EDGE)
		_box(Rect2(r.position,Vector2(r.size.x,3)),u.data.color)
		_label(r.position+Vector2(8,21),"%s · 容量%d" % [u.data.role,u.data.capacity_cost],12,MUTED,134)
		_label(r.position+Vector2(8,45),u.data.display_name,19,u.data.color,134)
		_label(r.position+Vector2(8,67),"生命 %d/%d" % [u.current_hp,u.data.max_hp],13,TEXT)
		_label(r.position+Vector2(8,89),"攻击 %d × %d" % [u.attack,u.data.attack_count],13,TEXT)
		_label(r.position+Vector2(8,113),"个体 #%d" % u.instance_id,11,MUTED)
		unit_hits.append({"rect":r,"id":u.instance_id})
	_button(Rect2(995,729,421,48),"催生妖怪 · %d妖力 [G]" % game.spawn_cost,"generate",game.can_act and game.qi>=game.spawn_cost and waiting.size()<Battle.MAX_WAITING,true)
	_label(Vector2(995,804),"点击或拖动妖怪到1–3F，4F仅供妖王。",14,MUTED,421)
	_label(Vector2(995,828),"1–4 选层 · Space 结算 · ←→ 调整站位",13,MUTED,421)
	_label(Vector2(995,851),"疾袭 → 勇者先攻 → 妖怪反击 → 推进。",13,MUTED,421)
	_label(Vector2(24,886),"棋子下方显示本回合预计生命、阵亡和去向（含妖王迎击）；第3、6、9回合可强化防线。",12,MUTED)

func _rewards() -> void:
	buttons.clear()
	unit_hits.clear()
	_box(Rect2(0,0,1440,900),Color(0.04,0.06,0.08,0.80))
	_box(Rect2(285,270,870,345),PANEL,GOLD)
	_center(Rect2(285,286,870,55),"回合 %d · 防线强化" % game.round_number,29,GOLD)
	_center(Rect2(285,342,870,28),"选择一项，随后进入下一回合。",16,MUTED)
	for i in range(game.upgrades.size()):
		var x := 305.0+i*278.0
		var option: Dictionary = game.upgrades[i]
		_box(Rect2(x,387,267,171),Color("263442"),EDGE)
		_center(Rect2(x,401,267,46),option.name,23,TEXT)
		_center(Rect2(x,448,267,27),option.desc,14,MUTED)
		_button(Rect2(x+15,495,237,43),"选择强化","upgrade:%d" % i,true,true)

func _end_screen() -> void:
	buttons.clear()
	unit_hits.clear()
	_box(Rect2(0,0,1440,900),Color(0.04,0.06,0.08,0.8))
	_box(Rect2(420,250,600,360),PANEL,GOLD)
	var won: bool = game.outcome=="won"
	_center(Rect2(420,275,600,68),"四层封印破除" if won else "妖王陨落",37,GOLD if won else RED)
	_center(Rect2(420,356,600,45),"回合 %d / 击败勇者 %d" % [game.round_number,game.kills],22,TEXT)
	_center(Rect2(420,408,600,43),"生成妖怪 %d · 突入4F %d" % [game.spawned,game.breakthroughs],17,MUTED)
	_button(Rect2(560,500,320,56),"再启妖塔","reset_now",true,true)

func _restart_dialog() -> void:
	buttons.clear()
	unit_hits.clear()
	_box(Rect2(0,0,1440,900),Color(0.04,0.06,0.08,0.8))
	_box(Rect2(450,310,540,240),PANEL,GOLD)
	_center(Rect2(450,330,540,50),"重新开始本局？",26,TEXT)
	_center(Rect2(450,389,540,40),"当前妖怪和进度将丢失。",16,MUTED)
	_button(Rect2(478,470,231,45),"取消","cancel_restart")
	_button(Rect2(729,470,231,45),"确认重开","reset_now",true,true)

func _show(message: String) -> void:
	notice = message
	notice_time = 2.5

func _deploy(f: int) -> void:
	selected_floor = f
	if f == Battle.KING_FLOOR:
		_show("妖王殿仅供妖王驻守。")
		return
	if selected_id < 0:
		return
	var u: MonsterInstance = game.manager.get_monster(selected_id)
	if u != null and u.floor_index == f:
		return
	if game.deploy(selected_id,f):
		_show("部署成功 · %dF" % (f+1))
		_refresh_prediction()
	else:
		_show("无法部署：容量不足或非玩家行动阶段。")

func _action(action: String) -> void:
	if action.begins_with("upgrade:"):
		game.choose_upgrade(int(action.get_slice(":",1)))
		_refresh_prediction()
		return
	match action:
		"end_turn":
			if game.resolve_round():
				var u: MonsterInstance = game.manager.get_monster(selected_id)
				if u == null or not u.alive:
					selected_id = -1
		"generate":
			if game.generate():
				selected_id = game.waiting.back().instance_id
			else:
				_show("妖力不足、候补已满或当前阶段不可生成。")
		"shift_front":
			game.shift(selected_id,-1)
		"shift_back":
			game.shift(selected_id,1)
		"recall":
			if not game.recall(selected_id):
				_show("无法召回，检查候补容量。")
		"recycle":
			if game.recycle(selected_id):
				selected_id = -1
		"restart": confirm_restart = true
		"cancel_restart": confirm_restart = false
		"reset_now":
			game.reset()
			confirm_restart = false
			selected_id = -1
			selected_floor = 0
			drag_id = -1
			dragging = false
			notice_time = 0
	_refresh_prediction()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and drag_id>=0:
		if event.position.distance_to(drag_start)>7:
			dragging = true
		return
	if not event is InputEventMouseButton:
		return
	if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
		selected_id = -1
		drag_id = -1
		dragging = false
		return
	if event.button_index!=MOUSE_BUTTON_LEFT:
		return
	if not event.pressed:
		if dragging and drag_id>=0 and game.can_act and not confirm_restart:
			var f := _floor_at(event.position)
			if f>=0:
				selected_id = drag_id
				_deploy(f)
		drag_id = -1
		dragging = false
		return
	for button in buttons:
		if button.rect.has_point(event.position):
			if button.enabled:
				_action(button.action)
			accept_event()
			return
	if confirm_restart or not game.can_act:
		return
	for hit in unit_hits:
		if hit.rect.has_point(event.position):
			selected_id = hit.id
			drag_id = selected_id
			drag_start = event.position
			dragging = false
			accept_event()
			return
	var f := _floor_at(event.position)
	if f>=0:
		_deploy(f)
		accept_event()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if confirm_restart:
		if event.keycode==KEY_ESCAPE:
			confirm_restart = false
		return
	if event.keycode==KEY_R:
		confirm_restart = true
		return
	if not game.can_act:
		return
	match event.keycode:
		KEY_SPACE: _action("end_turn")
		KEY_G: _action("generate")
		KEY_LEFT: _action("shift_front")
		KEY_RIGHT: _action("shift_back")
		KEY_ESCAPE: selected_id = -1
		_:
			if event.keycode>=KEY_1 and event.keycode<=KEY_4:
				_deploy(event.keycode-KEY_1)
