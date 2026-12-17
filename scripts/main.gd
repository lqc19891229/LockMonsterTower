extends Control
## 战斗视图：布阵、精确预演及真实战斗快照的逐事件播放。
const Data = preload("res://scripts/game_data.gd")
const Battle = preload("res://scripts/battle.gd")
const BG = Color("111817")
const PANEL = Color("1d2825")
const EDGE = Color("3e514a")
const TEXT = Color("e8e4da")
const MUTED = Color("9caabb")
const GOLD = Color("e5bd81")
const GREEN = Color("8fc6a1")
const RED = Color("e58a83")
const VIOLET = Color("bc9cde")
const ROW_Y = 121.0
const ROW_H = 140.0
var game = Battle.new()
# 默认进入新战役。旧版测试仍可初始化经典模式。
var campaign_mode := true
var village_open := false
var auto_paused := false
var preparation_left := 25.0
const PREPARATION_TIME = 18.0
var font: Font
var selected_floor := 0
var reward_floor := 0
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
var selected_hero_id := -1
var replay_index := -1
var replay_clock := 0.0
var replay_speed := 1.0
var unit_rects: Dictionary = {}

func _replaying() -> bool:
	return replay_index >= 0

func _frame() -> Dictionary:
	return game.replay_frames[replay_index] if _replaying() else {}

func _can_act() -> bool:
	return game.can_act and not _replaying() and not village_open and not confirm_restart

func _start_replay() -> void:
	if not _can_act() or not game.resolve_round(true):
		return
	selected_hero_id = -1
	drag_id = -1
	dragging = false
	notice_time = 0.0
	replay_index = 0
	replay_clock = 0.0
	prediction.clear()

func _finish_replay() -> void:
	replay_index = -1
	replay_clock = 0.0
	preparation_left = PREPARATION_TIME
	game.replay_frames.clear()
	if game.turn.phase==TurnManager.Phase.REWARD:
		reward_floor=-1
		for f in range(Battle.KING_FLOOR):
			if not game.is_floor_sealed(f) and game.manager.get_floor_level(f)<MonsterManager.MAX_PATH_LEVEL:
				reward_floor=f
				break
	var u: MonsterInstance = game.manager.get_monster(selected_id)
	if u == null or not u.alive:
		selected_id = -1
	_refresh_prediction()

func _frame_duration() -> float:
	var kind: String = _frame().get("kind","stage")
	return 0.55 if kind in ["attack","poison","skill","advance"] else 0.32

func _ready() -> void:
	var system_font := SystemFont.new()
	system_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "Source Han Sans SC", "WenQuanYi Zen Hei", "Arial Unicode MS", "Arial"])
	system_font.allow_system_fallback = true
	font = system_font
	game.reset(-1, Data.BULL_PROTECTOR, campaign_mode)
	_refresh_prediction()
	queue_redraw()

func _refresh_prediction() -> void:
	prediction = game.preview_round()

func _predicted(unit: MonsterInstance) -> Dictionary:
	if _replaying():
		return {}
	return prediction.get("units",{}).get(unit.instance_id,{})

func _process(delta: float) -> void:
	notice_time = maxf(0, notice_time-delta)
	if _replaying():
		replay_clock += delta * replay_speed
		while _replaying() and replay_clock >= _frame_duration():
			replay_clock -= _frame_duration()
			replay_index += 1
			if replay_index >= game.replay_frames.size():
				_finish_replay()
	elif game.campaign.enabled and _can_act() and not auto_paused and drag_id < 0:
		preparation_left = maxf(0.0, preparation_left-delta)
		if preparation_left <= 0:
			_start_replay()
	queue_redraw()

func _box(rect: Rect2, color: Color, border: Color = Color.TRANSPARENT) -> void:
	draw_rect(rect, color)
	if border.a > 0.0:
		draw_rect(rect, border, false, 1.0)

func _label(pos: Vector2, value: String, px: int = 16, color: Color = TEXT, max_width: float = -1.0) -> void:
	var output := value.replace("妖力","灵气") if game.campaign.enabled else value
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
	unit_rects.clear()
	_box(Rect2(0,0,1440,900), BG)
	_header()
	for f in range(Battle.KING_FLOOR, -1, -1):
		_draw_floor(f)
	if _replaying():
		_replay_effect()
		_replay_inspector()
	else:
		_inspector()
	_roster()
	if notice_time > 0:
		_box(Rect2(430,91,570,28),Color("45394c"),VIOLET)
		_label(Vector2(443,111), notice, 14, TEXT, 542)
	if not _replaying() and game.turn.phase == TurnManager.Phase.REWARD:
		_rewards()
	elif not _replaying() and not game.outcome.is_empty():
		_end_screen()
	if village_open and not _replaying() and game.can_act:
		_village_panel()
	if confirm_restart:
		_restart_dialog()
	if dragging and drag_id >= 0 and _can_act() and not confirm_restart:
		var u: MonsterInstance = game.manager.get_monster(drag_id)
		if u != null and u.alive:
			var pos := get_local_mouse_position()+Vector2(10,12)
			_box(Rect2(pos,Vector2(146,48)),PANEL,u.data.color)
			_label(pos+Vector2(8,19),u.data.display_name,16,TEXT)
			_label(pos+Vector2(8,38),"容量 %d" % u.data.capacity_cost,12,MUTED)

func _header() -> void:
	var frame := _frame()
	var displayed_king: MonsterInstance = frame.get("king",game.king)
	var displayed_round: int = frame.get("round",game.round_number)
	var displayed_qi: int = frame.get("qi",game.qi)
	_box(Rect2(0,0,1440,89),Color("202c28"))
	draw_line(Vector2(0,87),Vector2(1440,87),GOLD.darkened(0.45),2)
	_label(Vector2(24,34),"锁妖塔",30,GOLD)
	var protector: MonsterInstance = frame.get("protector",game.manager.get_protector())
	var subtitle := "万妖之劫"
	if protector!=null:
		subtitle = "护法：%s · %s" % [protector.data.display_name,"阵亡" if not protector.alive else ("候补" if protector.floor_index<0 else "%dF" % (protector.floor_index+1))]
	_label(Vector2(26,62),subtitle,14,GOLD if protector!=null and protector.alive else MUTED,226)
	_label(Vector2(260,30),"第 %02d 波" % displayed_round if game.campaign.enabled else "第 %02d 回合" % displayed_round,23,TEXT)
	if game.campaign.enabled:
		var campaign_view: Dictionary = frame.get("campaign",game.campaign.snapshot())
		_label(Vector2(260,61),"破封仪式" if campaign_view.ritual else "%s · 复苏 %d%%" % [Battle.Campaign.STAGES[campaign_view.stage],Battle.Campaign.PROGRESS[campaign_view.stage]],14,GOLD,235)
	else:
		_label(Vector2(260,61),"入侵批次 %d/%d · %s" % [mini(displayed_round,Battle.MAX_BATCHES),Battle.MAX_BATCHES,"交锋" if _replaying() else "布阵" if _can_act() else "结算"],14,MUTED)
	_label(Vector2(505,27),"妖王生命 %d/%d" % [displayed_king.current_hp,displayed_king.data.max_hp],15,GOLD)
	_bar(Rect2(505,39,190,11),float(displayed_king.current_hp)/displayed_king.data.max_hp,RED)
	var predicted_hp: int = prediction.get("king_hp", displayed_king.current_hp)
	_label(Vector2(505,69),frame.get("stage","预演：妖王 %d 生命" % predicted_hp),13,RED if predicted_hp < displayed_king.current_hp else MUTED,190)
	_label(Vector2(722,27),("灵气" if game.campaign.enabled else "妖力")+" %d / %d" % [displayed_qi,Battle.MAX_QI],15,VIOLET)
	_bar(Rect2(722,39,166,11),float(displayed_qi)/Battle.MAX_QI,VIOLET)
	_label(Vector2(722,69),"每波生产 %d" % (game.regen+game.campaign.production("spring")) if game.campaign.enabled else "每回合恢复 %d" % game.regen,13,MUTED)
	if _replaying():
		_button(Rect2(923,20,147,46),"速度 ×%d" % int(replay_speed),"replay_speed",true)
		_button(Rect2(1081,20,334,46),"跳过演出 [Space]","skip_replay",true,true)
	else:
		if game.campaign.enabled:
			_button(Rect2(923,20,200,46),"迎敌 · %ds [Space]" % ceili(preparation_left),"end_turn",_can_act(),true)
			_button(Rect2(1133,20,130,46),"继续计时" if auto_paused else "暂停计时","pause_auto",_can_act())
			_button(Rect2(1273,20,142,46),"重开 [R]","restart",true)
		else:
			_button(Rect2(923,20,221,46),"开始战斗 [Space]","end_turn",_can_act(),true)
			_button(Rect2(1160,20,255,46),"重新开始 [R]","restart",true)
	var boss := _displayed_boss()
	var phase_text := "妖塔防线 · 生还勇者逐层上行"
	if boss != null:
		phase_text = "镇塔仙人 · %dF · 生命 %d/%d" % [boss.floor_index+1,boss.current_hp,boss.data.max_hp]
	elif game.campaign.enabled:
		phase_text = "目标：供奉妖王并完成破封仪式"
	elif displayed_round == Battle.MAX_BATCHES-1:
		phase_text = "封塔预兆 · 镇塔仙人下一批降临"
	elif displayed_round >= Battle.MAX_BATCHES:
		phase_text = "末批勇者 · 清除残余入侵者"
	_label(Vector2(24,110),phase_text,15,GOLD if boss!=null or displayed_round>=Battle.MAX_BATCHES-1 else MUTED,400)
	if game.campaign.enabled:
		var cv: Dictionary = frame.get("campaign",game.campaign.snapshot())
		_label(Vector2(680,110),"妖晶 %d   血食 %d   魂魄 %d   灵物 %d" % [cv.crystal,cv.food,cv.soul,cv.relic],13,GOLD,310)
	else:
		_label(Vector2(680,110),"妖阵守关 ↔ 勇者进攻",14,GOLD,290)

func _displayed_boss() -> MonsterInstance:
	if _replaying():
		for floor_view in _frame().floors:
			for hero in floor_view.heroes:
				if hero.data.monster_id==&"boss":
					return hero
		return null
	return game.get_boss()

func _displayed_sealed(f: int) -> bool:
	return _frame().floors[f].sealed if _replaying() else game.is_floor_sealed(f)

func _displayed_upgrade(f: int) -> Dictionary:
	return _frame().floors[f].upgrade if _replaying() else game.manager.floor_upgrade_state(f)

func _displayed_attack(unit: MonsterInstance) -> int:
	if not _replaying():
		return game.effective_attack(unit)
	var bonus: int = game.skills.armor_attack_bonus(unit)
	if not unit.is_hero and unit.floor_index>=0 and unit.floor_index<Battle.KING_FLOOR:
		var state := _displayed_upgrade(unit.floor_index)
		if state.path=="attack" and not _displayed_sealed(unit.floor_index):
			bonus += state.level*2
	if game.campaign.enabled and not unit.is_hero and unit.floor_index>=0 and unit.floor_index<Battle.KING_FLOOR:
		var cv: Dictionary = _frame().get("campaign",{})
		if cv.get("path","")=="blood":
			bonus += int(cv.get("stage",0))
	return unit.attack+bonus

func _visible_units(units: Array, heroes: bool) -> Array:
	var result: Array = units.slice(0,6)
	# 多于6名勇者时首领仍可见、可选；其余普通勇者以 +N 标记。
	if heroes and units.size()>6:
		for i in range(6,units.size()):
			if units[i].data.monster_id==&"boss":
				result[5]=units[i]
				break
	return result

func _floor_rect(f: int) -> Rect2:
	return Rect2(24,ROW_Y+float(Battle.KING_FLOOR-f)*ROW_H,956,ROW_H-6)

func _units_on_floor(f: int, heroes: bool) -> Array[MonsterInstance]:
	if _replaying():
		var frame := _frame()
		var result: Array[MonsterInstance] = []
		result.assign(frame.floors[f].heroes if heroes else frame.floors[f].defenders)
		return result
	if heroes:
		return game.get_enemies(f)
	var result: Array[MonsterInstance] = game.manager.get_floor_monsters(f)
	if f == Battle.KING_FLOOR and game.king.alive:
		result.append(game.king)
	return result

func _token_rect(f: int, hero: bool, i: int, count: int) -> Rect2:
	var width := minf(108.0, 336.0 / float(maxi(1,mini(count,6))) - 4.0)
	var x := 627.0 + float(i)*(width+4.0) if hero else 595.0-width-float(i)*(width+4.0)
	return Rect2(x,_floor_rect(f).position.y+31,width,86)

func _floor_at(pos: Vector2) -> int:
	for f in range(Battle.FLOOR_COUNT):
		if _floor_rect(f).has_point(pos):
			return f
	return -1

func _draw_floor(f: int) -> void:
	var r := _floor_rect(f)
	var y := r.position.y
	var fc := Color(Data.FLOOR_COLORS[f])
	var defenders := _units_on_floor(f,false)
	var heroes := _units_on_floor(f,true)
	var is_core := f == Battle.KING_FLOOR
	var sealed := _displayed_sealed(f)
	var predicted_seals: Array = prediction.get("sealed_floors",[])
	var predicted_seal: bool = not _replaying() and not sealed and f<predicted_seals.size() and predicted_seals[f]
	var boss := _displayed_boss()
	var boss_here := boss!=null and boss.floor_index==f
	var bg := Color("302a21") if is_core else (Color("302b2b") if not heroes.is_empty() else Color("1b2925"))
	if sealed:
		bg=Color("33272b")
		fc=VIOLET.darkened(0.15)
	elif boss_here:
		bg=Color("493629")
		fc=GOLD
	if not _replaying() and r.has_point(get_local_mouse_position()):
		bg = bg.lightened(0.06)
	_box(r,bg,GOLD if (f==selected_floor and not _replaying()) or boss_here else (VIOLET if sealed or predicted_seal else EDGE))
	_box(Rect2(r.position,Vector2(5,r.size.y)),fc)
	# 独立中式塔檐与柱梁，以几何图形表现建筑层级。
	_box(Rect2(30,y+4,944,5),fc.darkened(0.60))
	draw_line(Vector2(35,y+11),Vector2(968,y+11),fc.darkened(0.38),1)
	_box(Rect2(229,y+12,9,112),Color("614839"))
	_box(Rect2(233,y+12,2,112),GOLD.darkened(0.60))
	_label(Vector2(40,y+36),"%dF · %s" % [f+1,Data.FLOOR_NAMES[f]],23,fc,185)
	var rule: String = "永久封印 · 禁止布防" if sealed else ("预计本回合封印" if predicted_seal else ("首领连战 · 破阵封印" if boss_here and not is_core else ("妖王连续震波迎击" if is_core else Data.FLOOR_RULES[f])))
	_label(Vector2(40,y+58),rule,13,VIOLET if sealed or predicted_seal else (GOLD if boss_here else MUTED),182)
	var frame := _frame()
	var used: int = frame.floors[f].used if _replaying() else game.manager.used_capacity(f)
	var upgrade := _displayed_upgrade(f)
	var capacity: int = upgrade.capacity
	var bones: int = frame.floors[f].remains if _replaying() else game.remains[f]
	_label(Vector2(40,y+81),"妖王专属" if is_core else ("封印锁定" if sealed else "容量 %d / %d" % [used,capacity]),14,VIOLET if sealed else (GOLD if is_core else GREEN))
	if not is_core and not sealed:
		for i in range(capacity):
			_box(Rect2(40+i*23,y+88,18,7),GREEN if i<used else Color("35443b"),EDGE)
	if not is_core:
		var upgrade_text := Data.floor_specialization_name(upgrade.path)
		if upgrade.level>0:
			upgrade_text += " · %d阶" % upgrade.level
		_label(Vector2(40,y+110),upgrade_text,12,MUTED if sealed or upgrade.level==0 else GOLD,182)
	_label(Vector2(40,y+126 if not is_core else y+115),"勇者 %d" % heroes.size() if is_core else "勇者 %d · 遗骸 %d" % [heroes.size(),bones],12,RED if not heroes.is_empty() else MUTED)
	_box(Rect2(243,y+12,726,112),Color("281f2b") if sealed else Color("141f1c"))
	_box(Rect2(617,y+12,352,112),Color("282021"))
	var formation_label := "镇塔封印" if sealed else "妖阵 · 后 → 前"
	var formation_color := VIOLET if sealed else GREEN
	if _can_act() and selected_id >= 0 and not is_core and not sealed:
		var selected_unit: MonsterInstance = game.manager.get_monster(selected_id)
		if selected_unit != null and selected_unit.alive:
			var issue: String = game.deployment_issue(selected_id,f)
			if issue.is_empty():
				var cost: int = game.relocation_cost(selected_unit)
				formation_label = "可调防 · %d妖力" % cost if cost > 0 else "可部署 · 免费"
				formation_color = GREEN
			else:
				formation_label = issue
				formation_color = MUTED if selected_unit.floor_index == f else RED
	_label(Vector2(253,y+25),formation_label,11,formation_color,342)
	_label(Vector2(627,y+25),"仙人连战" if boss_here else "勇者 · 前 → 后",11,GOLD if boss_here else RED)
	if sealed:
		for i in range(7):
			var x := 252.0+i*47.0
			draw_line(Vector2(x,y+38),Vector2(minf(595.0,x+36),y+112),Color(VIOLET,0.18),2.0,true)
	draw_line(Vector2(611,y+18),Vector2(611,y+119),GOLD.darkened(0.58),1)
	_center(Rect2(597,y+60,28,27),"×",18,GOLD.darkened(0.22))
	if defenders.is_empty():
		_center(Rect2(244,y+34,350,80),"封印 · 该层永久失守" if sealed else ("拖入妖怪布防" if not is_core and not _replaying() else "无人驻守"),16,VIOLET if sealed else MUTED)
	if heroes.is_empty():
		_center(Rect2(627,y+34,332,80),"暂无勇者",16,MUTED)
	for i in range(mini(defenders.size(),6)):
		var u := defenders[i]
		var token := _token_rect(f,false,i,defenders.size())
		_unit_token(u,token)
		if not is_core:
			unit_hits.append({"rect":token,"id":u.instance_id,"hero":false,"floor":f})
	var visible_heroes := _visible_units(heroes,true)
	for i in range(visible_heroes.size()):
		var h: MonsterInstance = visible_heroes[i]
		var token := _token_rect(f,true,i,heroes.size())
		_unit_token(h,token)
		unit_hits.append({"rect":token,"id":h.instance_id,"hero":true,"floor":f})
	if heroes.size()>6:
		_label(Vector2(915,y+25),"+%d" % (heroes.size()-6),12,RED,50)
	if f < Battle.KING_FLOOR:
		draw_line(Vector2(964,y-6),Vector2(964,y+8),GOLD.darkened(0.45),2)
		draw_line(Vector2(958,y+2),Vector2(964,y-5),GOLD.darkened(0.45),2)
		draw_line(Vector2(970,y+2),Vector2(964,y-5),GOLD.darkened(0.45),2)

func _unit_token(u: MonsterInstance, r: Rect2) -> void:
	var frame := _frame()
	var selected := not _replaying() and ((not u.is_hero and u.instance_id == selected_id) or (u.is_hero and u.instance_id == selected_hero_id))
	var active: bool = frame.get("actor",-1) == u.instance_id or frame.get("target",-1) == u.instance_id
	var fill := Color("392c2c") if u.is_hero else Color("263a32")
	if selected or active:
		fill = fill.lightened(0.16)
	var is_boss := u.data.monster_id==&"boss"
	if is_boss or u.data.is_protector:
		fill=Color("554229")
	_box(r,fill,GOLD if selected or active or is_boss or u.data.is_protector else u.data.color.darkened(0.36))
	var medallion := r.position+Vector2(r.size.x*0.5,17)
	draw_circle(medallion,14,u.data.color.darkened(0.63))
	draw_arc(medallion,14,0,TAU,24,u.data.color,1.2,true)
	_center(Rect2(medallion-Vector2(13,12),Vector2(26,24)),u.data.glyph,19,u.data.color)
	if u.armor>0 and r.size.x>=72:
		_label(r.position+Vector2(4,12),"盾%d" % u.armor,10,VIOLET,30)
	var name_text: String = u.data.display_name
	var name_width := r.size.x-6
	_label(r.position+Vector2(3,42),name_text,11,u.data.color,name_width)
	var attack := _displayed_attack(u)
	var stats := "%d生 %d攻" % [u.current_hp,attack]
	if u.data.attack_count > 1:
		stats = "%d生 %d×%d" % [u.current_hp,attack,u.data.attack_count]
	_label(r.position+Vector2(3,55),stats,10,GOLD if attack>u.attack else TEXT,name_width)
	_bar(Rect2(r.position+Vector2(3,59),Vector2(name_width,5)),float(u.current_hp)/u.data.max_hp,RED if u.is_hero else GREEN)
	var result := _predicted(u)
	var forecast := ""
	var tint := MUTED
	if not result.is_empty():
		if not result.get("alive",true):
			forecast = "将阵亡"
			tint = GREEN if u.is_hero else RED
		else:
			forecast = "预%d" % result.hp
			tint = RED if result.hp < u.current_hp else (GREEN if result.hp > u.current_hp else MUTED)
			if result.floor != u.floor_index:
				forecast += " →%dF" % (result.floor+1)
	else:
		forecast = "盾%d" % u.armor if u.armor>0 else ""
	if u.statuses.get("rooted",false):
		forecast += " 缚"
	if int(u.statuses.get("poison",0)) > 0:
		forecast += " 毒%d" % int(u.statuses.get("poison",0))
	if int(u.statuses.get("bull_fury",0)) > 0:
		forecast += " 怒%d" % int(u.statuses.get("bull_fury",0))
	_label(r.position+Vector2(3,79),forecast,10,tint,name_width)
	unit_rects[u.instance_id] = r

# 死亡单位已经移除；通过前一帧原位置展示最后一次命中。
func _replay_position(id: int, previous_only: bool = false) -> Vector2:
	if not previous_only and unit_rects.has(id):
		var rect: Rect2 = unit_rects[id]
		return rect.get_center()
	if replay_index > 0:
		var previous: Dictionary = game.replay_frames[replay_index-1]
		for f in range(Battle.FLOOR_COUNT):
			for hero in [false,true]:
				var units: Array = previous.floors[f].heroes if hero else previous.floors[f].defenders
				var visible := _visible_units(units,hero)
				for i in range(visible.size()):
					if visible[i].instance_id == id:
						return _token_rect(f,hero,i,units.size()).get_center()
	return Vector2(-1,-1)

func _replay_effect() -> void:
	var frame := _frame()
	var kind: String = frame.kind
	var actor := _replay_position(frame.actor)
	var target := _replay_position(frame.target)
	var progress := clampf(replay_clock / _frame_duration(),0.0,1.0)
	if kind == "attack" and actor.x>=0 and target.x>=0:
		draw_line(actor,target,Color(GOLD,0.50*(1.0-progress)),4.0,true)
		var impact := actor.lerp(target,clampf(progress*3.0,0,1))
		draw_circle(impact,8.0,Color(GOLD,0.85))
	if kind == "advance":
		for f in range(1,Battle.FLOOR_COUNT):
			for hero in frame.floors[f].heroes:
				var now := _replay_position(hero.instance_id)
				var previous := _replay_position(hero.instance_id,true)
				if now.x>=0 and previous.x>=0 and previous.y>now.y+ROW_H*0.5:
					draw_line(previous,now,Color(GOLD,0.35),2.0,true)
					draw_circle(previous.lerp(now,progress),6.0,GOLD)
					_label(now+Vector2(-12,-42),"↑",19,GOLD)
	if kind=="skill" and target.x<0:
		target=actor
	if target.x>=0 and kind in ["attack","poison","skill"]:
		var tint := GREEN if kind=="skill" else (VIOLET if kind=="poison" else RED)
		draw_arc(target,23+progress*18,0,TAU,28,Color(tint,1-progress),3,true)
		var label := "技能" if kind=="skill" else "-%d" % frame.hp_loss
		if frame.shield_loss>0:
			label += " 盾-%d" % frame.shield_loss
		if frame.target_dead:
			label += " 阵亡"
		var pt := target+Vector2(-30,-28-progress*18)
		_box(Rect2(pt-Vector2(3,16),Vector2(115,22)),Color("161b1a"))
		_label(pt,label,14,tint,110)

func _replay_inspector() -> void:
	var frame := _frame()
	_box(Rect2(995,121,421,554),PANEL,EDGE)
	_label(Vector2(1010,154),"战斗进行中",24,GOLD)
	_label(Vector2(1010,186),frame.stage,20,TEXT,391)
	_label(Vector2(1010,216),frame.message,15,TEXT,391)
	_bar(Rect2(1010,237,391,9),float(replay_index+1)/game.replay_frames.size(),GOLD)
	_label(Vector2(1010,267),"事件 %d / %d" % [replay_index+1,game.replay_frames.size()],13,MUTED)
	_label(Vector2(1010,300),"战斗记录",16,GOLD)
	var shown := 0
	for i in range(replay_index,-1,-1):
		if shown>=12:
			break
		var recorded: Dictionary = game.replay_frames[i]
		_label(Vector2(1010,326+shown*24),recorded.message,13,TEXT if shown==0 else MUTED,391)
		shown += 1
	_label(Vector2(1010,649),"布阵已锁定 · 演出结束后继续行动",14,MUTED,391)

func _inspector() -> void:
	_box(Rect2(995,121,421,554),PANEL,EDGE)
	var hero: MonsterInstance = null
	if selected_hero_id>=0:
		for h in game.get_enemies(selected_floor):
			if h.instance_id==selected_hero_id:
				hero=h
				break
	var u: MonsterInstance = game.manager.get_monster(selected_id)
	if hero != null:
		_label(Vector2(1010,150),hero.data.display_name,25,hero.data.color)
		var hero_type := "首领 · %dF · 破阵连战 · 免疫束缚" % (hero.floor_index+1) if hero.data.monster_id==&"boss" else "勇者 · %dF · 前排优先（特殊能力除外）" % (hero.floor_index+1)
		_label(Vector2(1010,174),hero_type,14,GOLD if hero.data.monster_id==&"boss" else RED,392)
		_label(Vector2(1010,202),"生命 %d/%d · 攻击 %d · 护甲 %d" % [hero.current_hp,hero.data.max_hp,hero.attack,hero.armor],14,TEXT)
		_bar(Rect2(1010,210,391,8),float(hero.current_hp)/hero.data.max_hp,RED)
		for info in Data.HEROES:
			if info.id==String(hero.data.monster_id):
				_label(Vector2(1010,243),info.info,13,TEXT,391)
		var result := _predicted(hero)
		var forecast := "预计阵亡" if not result.get("alive",true) else "预计生命 %d · 停留/前往 %dF" % [result.get("hp",hero.current_hp),result.get("floor",hero.floor_index)+1]
		_label(Vector2(1010,282),forecast,14,GOLD,391)
		_label(Vector2(1010,332),"选择妖怪后再部署。",13,MUTED)
	elif u != null and u.alive:
		_label(Vector2(1010,150),u.data.display_name,25,u.data.color)
		_label(Vector2(1010,174),"%s · 容量%d · %s" % ["护法/坦克" if u.data.is_protector else u.data.role,u.data.capacity_cost,"候补" if u.floor_index<0 else "%dF" % (u.floor_index+1)],14,MUTED)
		var attack := _displayed_attack(u)
		var attack_text := "%d(+%d)" % [attack,attack-u.attack] if attack>u.attack else str(attack)
		_label(Vector2(1010,202),"生命 %d/%d · 攻击 %s × %d · 护甲 %d" % [u.current_hp,u.data.max_hp,attack_text,u.data.attack_count,u.armor],14,TEXT,392)
		_bar(Rect2(1010,210,391,8),float(u.current_hp)/u.data.max_hp,GREEN)
		var y := 232.0
		for id in u.data.skills:
			_label(Vector2(1010,y),game.skills.catalog.description(id),12,TEXT,392)
			y += 16
		var forecast := _predicted(u)
		var desc := "候补可重新部署" if u.floor_index < 0 else "站位 %d · 结算后 %s" % [game.manager.get_floor_monsters(u.floor_index).find(u)+1, "阵亡" if not forecast.get("alive",true) else "HP %d · 护甲 %d" % [forecast.get("hp",u.current_hp),forecast.get("armor",u.armor)]]
		if u.data.is_protector:
			desc += " · 牛怒 %d/8" % game.skills.armor_attack_bonus(u)
		_label(Vector2(1010,300),desc,13,RED if not forecast.get("alive",true) else MUTED,392)
		# 候补没有阵型；使用显式类型化空数组，避免三元表达式产生普通 Array。
		var formation: Array[MonsterInstance] = []
		if u.floor_index >= 0:
			formation = game.manager.get_floor_monsters(u.floor_index)
		var order := formation.find(u)
		_button(Rect2(1010,310,94,34),"前移 [→]","shift_front",game.can_act and order>0)
		_button(Rect2(1109,310,94,34),"后移 [←]","shift_back",game.can_act and order>=0 and order<formation.size()-1)
		var recall_label := "召回 -%d" % game.relocation_cost(u) if u.floor_index>=0 else "召回"
		_button(Rect2(1208,310,94,34),recall_label,"recall",game.can_recall(u.instance_id))
		_button(Rect2(1307,310,94,34),"不可炼化" if u.data.is_protector else "炼化 +4","recycle",game.can_act and u.floor_index<0 and not u.data.is_protector)
	else:
		var f := selected_floor
		_label(Vector2(1010,150),"%dF · %s" % [f+1,Data.FLOOR_NAMES[f]],25,Color(Data.FLOOR_COLORS[f]))
		_label(Vector2(1010,176),"永久封印：无法部署、移入或复生" if game.is_floor_sealed(f) else ("妖王连续迎击·全体震波" if f==Battle.KING_FLOOR else Data.FLOOR_RULES[f]),15,VIOLET if game.is_floor_sealed(f) else MUTED,391)
		if f<Battle.KING_FLOOR:
			var state := _displayed_upgrade(f)
			var effect := Data.floor_specialization_effect(state.path,state.level)
			_label(Vector2(1010,198),"%s · %s" % [Data.floor_specialization_name(state.path),effect] if not game.is_floor_sealed(f) else "本层阵印已失效",13,GOLD if state.level>0 else MUTED,391)
		_label(Vector2(1010,222),"当前敌情",17,RED)
		var enemy_rows: Dictionary = {}
		for enemy in game.get_enemies(f):
			enemy_rows[enemy.data.display_name] = enemy_rows.get(enemy.data.display_name,0)+1
		var y := 245.0
		if enemy_rows.is_empty():
			_label(Vector2(1010,y),"暂无入侵勇者",14,MUTED)
		for name_key in enemy_rows:
			if y>309:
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
	for i in range(mini(8,game.logs.size())):
		_label(Vector2(1010,409+i*21),game.logs[i],12,TEXT if i==0 else MUTED,390)
	var next_batch: Dictionary = game.get_next_batch_info()
	if next_batch.is_empty():
		_label(Vector2(1010,635),"下一批：无新增勇者",13,GOLD,391)
	else:
		_label(Vector2(1010,598),"第%d批 · %s" % [next_batch.batch,next_batch.name],14,GOLD,391)
		_label(Vector2(1010,618),"前→后：%s" % " / ".join(next_batch.names),13,TEXT,391)
		_label(Vector2(1010,638),next_batch.threat,13,RED,391)
	_label(Vector2(1010,660),"击败 %d · 已生成 %d · 到达4F %d" % [game.kills,game.spawned,game.breakthroughs],13,MUTED,391)

func _roster() -> void:
	_box(Rect2(0,688,1440,212),Color("17212c"))
	draw_line(Vector2(0,688),Vector2(1440,688),EDGE,1)
	var waiting: Array[MonsterInstance] = []
	waiting.assign(_frame().waiting if _replaying() else game.waiting)
	_label(Vector2(24,715),"候补妖怪 %d/%d" % [waiting.size(),Battle.MAX_WAITING],20,TEXT)
	_label(Vector2(240,715),"每回合免费生成1只 · 同种妖怪固定基础属性",14,MUTED)
	for i in range(Battle.MAX_WAITING):
		var r := Rect2(24+i*160,729,150,130)
		if i>=waiting.size():
			_box(r,Color("121c25"),EDGE)
			_center(r,"空位",14,Color("52626e"))
			continue
		var u := waiting[i]
		_box(r,Color("343244") if selected_id==u.instance_id else (Color("493a29") if u.data.is_protector else PANEL),GOLD if selected_id==u.instance_id or u.data.is_protector else EDGE)
		_box(Rect2(r.position,Vector2(r.size.x,3)),u.data.color)
		_label(r.position+Vector2(8,21),"%s · 容量%d" % ["护法" if u.data.is_protector else u.data.role,u.data.capacity_cost],12,MUTED,134)
		_label(r.position+Vector2(8,45),u.data.display_name,19,u.data.color,134)
		_label(r.position+Vector2(8,67),"生命 %d/%d" % [u.current_hp,u.data.max_hp],13,TEXT)
		_label(r.position+Vector2(8,89),"攻击 %d × %d" % [u.attack,u.data.attack_count],13,TEXT)
		_label(r.position+Vector2(8,113),"唯一护法 · 不可炼化" if u.data.is_protector else "个体 #%d" % u.instance_id,11,GOLD if u.data.is_protector else MUTED,134)
		unit_hits.append({"rect":r,"id":u.instance_id,"hero":false,"floor":-1})
	if game.campaign.enabled:
		_button(Rect2(995,729,421,43),"招募 · %d灵气 / %d血食 [G]" % [game.spawn_cost,Battle.Campaign.RECRUIT_FOOD],"generate",_can_act() and game.qi>=game.spawn_cost and game.campaign.food>=Battle.Campaign.RECRUIT_FOOD and waiting.size()<Battle.MAX_WAITING,true)
		_button(Rect2(995,780,421,43),"妖村经营 / 妖王封印殿 [V]","open_village",_can_act(),true)
		_label(Vector2(995,851),"自动迎战 · V 管理资源 · 暂停可自由布阵",13,MUTED,421)
	else:
		_button(Rect2(995,729,421,48),"催生妖怪 · %d妖力 [G]" % game.spawn_cost,"generate",_can_act() and game.qi>=game.spawn_cost and waiting.size()<Battle.MAX_WAITING,true)
		_label(Vector2(995,804),"1–3F 部署免费 · 调防/召回 %d妖力/容量。" % game.relocation_rate,14,MUTED,421)
		_label(Vector2(995,828),"1–4 选层 · Space 结算 · ←→ 调整站位",13,MUTED,421)
		_label(Vector2(995,851),"疾袭 → 勇者先攻 → 妖怪反击 → 推进。",13,MUTED,421)
	_label(Vector2(24,886),"站位靠近交锋线为前排；棋子下方显示预演结果。点击勇者可查看敌方技能。",12,MUTED)

func _village_panel() -> void:
	buttons.clear()
	unit_hits.clear()
	var c = game.campaign
	_box(Rect2(0,0,1440,900),Color(0.04,0.06,0.08,0.88))
	_box(Rect2(115,75,1210,750),PANEL,GOLD)
	_label(Vector2(145,119),"妖村 · 封印殿",30,GOLD)
	_label(Vector2(145,152),"布阵计时已暂停。分配资源，帮助妖王破封。",16,MUTED)
	_button(Rect2(1125,94,173,45),"返回战场 [V]","close_village",true)
	var values := ["灵气 %d" % game.qi, "妖晶 %d" % c.crystal, "血食 %d" % c.food, "魂魄 %d" % c.soul, "破封灵物 %d" % c.relic]
	for i in range(values.size()):
		var box := Rect2(145+i*233,175,221,43)
		_box(box,Color("293a32"),EDGE)
		_center(box,values[i],17,GOLD)
	_box(Rect2(145,238,555,349),Color("242a2a"),EDGE)
	_label(Vector2(165,270),"妖王复苏 · %s" % Battle.Campaign.STAGES[c.stage],23,GOLD)
	_label(Vector2(165,299),"生命 %d/%d · 攻击 %d · 天庭警戒 %d/3" % [game.king.current_hp,game.king.data.max_hp,game.king.attack,c.stage],15,TEXT)
	_bar(Rect2(165,313,514,13),float(Battle.Campaign.PROGRESS[c.stage])/100.0,VIOLET)
	for i in range(4):
		_center(Rect2(165+i*129,334,126,30),Battle.Campaign.STAGES[i],14,GOLD if i<=c.stage else MUTED)
	if c.stage < 3:
		var cost: Dictionary = Battle.Campaign.OFFERINGS[c.stage]
		_label(Vector2(165,400),"下一阶段：%s" % Battle.Campaign.STAGES[c.stage+1],20,TEXT)
		_label(Vector2(165,430),"灵气 %d · 妖晶 %d · 魂魄 %d · 灵物 %d" % [cost.qi,cost.crystal,cost.soul,cost.relic],16,MUTED)
		_label(Vector2(165,458),"恢复生命与攻击；下一波敌军将增强。",15,RED)
		_button(Rect2(165,476,514,44),"供奉灵物 · 恢复修为","offer",c.can_offer(game.qi),true)
	else:
		_label(Vector2(165,400),"修为已恢复 · 等待最终破封",20,GOLD)
		_label(Vector2(165,430),"仪式将立即召来镇塔仙人，击败全体残敌即胜利。",14,RED,514)
		_button(Rect2(165,476,514,44),"仪式进行中" if c.ritual else "开启破封仪式","ritual",game.can_start_ritual(),true)
	_label(Vector2(165,550),"神通：前排护甲 / 妖王治疗",14,MUTED)
	_button(Rect2(483,531,196,39),"已准备" if c.spell_queued else "神通 · 8灵气","invoke",game.can_invoke())
	_box(Rect2(722,238,573,349),Color("242a2a"),EDGE)
	_label(Vector2(742,270),"妖村生产",23,GOLD)
	_label(Vector2(742,298),"每波开始采集资源；每3波守塔获得1破封灵物。",14,MUTED)
	for i in range(Battle.Campaign.BUILDINGS.size()):
		var building: Dictionary = Battle.Campaign.BUILDINGS[i]
		var y := 318+i*77
		_box(Rect2(742,y,532,67),Color("293a32"),EDGE)
		_label(Vector2(755,y+25),"%s · Lv.%d" % [building.name,c.buildings[building.id]],18,TEXT)
		_label(Vector2(755,y+50),"每波 +%d %s" % [c.production(building.id),building.output],14,MUTED)
		_button(Rect2(1082,y+15,177,37),"已满级" if c.buildings[building.id]>=3 else "升级 · %d妖晶" % c.upgrade_cost(building.id),"build:"+building.id,c.can_upgrade(building.id))
	_label(Vector2(742,568),"击败勇者获得魂魄、妖晶与灵气；招募消耗血食。",13,MUTED)
	_label(Vector2(145,625),"修炼方向 · 苏醒后选择一种，本局锁定",22,GOLD)
	for i in range(Battle.Campaign.PATHS.size()):
		var option: Dictionary = Battle.Campaign.PATHS[i]
		var x := 145+i*289
		_box(Rect2(x,645,277,143),Color("34402e") if c.path==option.id else Color("26332f"),GOLD if c.path==option.id else EDGE)
		_label(Vector2(x+13,674),option.name,20,GOLD)
		var effect_lines: PackedStringArray = option.effect.split("；")
		_label(Vector2(x+13,700),effect_lines[0],13,TEXT,251)
		if effect_lines.size()>1:
			_label(Vector2(x+13,718),effect_lines[1],13,TEXT,251)
		_button(Rect2(x+13,735,251,38),"已选定" if c.path==option.id else "选择功法","path:"+option.id,c.can_choose_path(option.id),true)

func _rewards() -> void:
	buttons.clear()
	unit_hits.clear()
	_box(Rect2(0,0,1440,900),Color(0.04,0.06,0.08,0.80))
	_box(Rect2(205,190,1030,510),PANEL,GOLD)
	_center(Rect2(205,205,1030,50),"回合 %d · 塔阵强化" % game.round_number,29,GOLD)
	_center(Rect2(205,259,1030,30),"选择楼层与发展方向，或领取妖王支援。本次只能选择一项。",16,MUTED)
	for f in range(Battle.KING_FLOOR):
		var x := 225.0+f*249.0
		var state := _displayed_upgrade(f)
		_button(Rect2(x,308,239,45),"%dF · %s" % [f+1,Data.FLOOR_NAMES[f]],"reward_floor:%d" % f,not game.is_floor_sealed(f),reward_floor==f)
		var caption_text := "封印" if game.is_floor_sealed(f) else Data.floor_specialization_name(state.path)
		if state.level>0 and not game.is_floor_sealed(f):
			caption_text += " · %d阶" % state.level
		_center(Rect2(x,358,239,27),caption_text,14,GOLD if reward_floor==f else MUTED)
	_button(Rect2(972,308,239,45),"妖王支援","reward_floor:-1",not game.upgrades.is_empty(),reward_floor==-1)
	_center(Rect2(972,358,239,27),"经济 / 妖王恢复",14,GOLD if reward_floor==-1 else MUTED)
	var support := reward_floor<0
	var options: Array = game.upgrades if support else game.get_floor_upgrade_options()
	var state: Dictionary = {} if support else game.manager.floor_upgrade_state(reward_floor)
	var card_width := minf(320.0,(986.0-12.0*maxi(0,options.size()-1))/maxi(1,options.size()))
	for i in range(options.size()):
		var x := 225.0+i*(card_width+12.0)
		var option: Dictionary = options[i]
		var enabled: bool = support or game.can_choose_floor_upgrade(reward_floor,option.id)
		_box(Rect2(x,405,card_width,253),Color("263442") if enabled else Color("202a30"),GOLD.darkened(0.4) if enabled else EDGE)
		_center(Rect2(x,418,card_width,45),option.name,25,TEXT if enabled else MUTED)
		_center(Rect2(x,469,card_width,28),option.desc,13,MUTED)
		var detail: String = ""
		if not support:
			var current_level: int = state.level if state.path==option.id else 0
			if enabled:
				detail = "选择后：%s" % Data.floor_specialization_effect(option.id,current_level+1)
			elif game.is_floor_sealed(reward_floor):
				detail="本层已经封印"
			elif state.path==option.id:
				detail="已达二阶上限"
			else:
				detail="本层已锁定其他方向"
			_center(Rect2(x,503,card_width,30),detail,13,GOLD if enabled else MUTED)
			_center(Rect2(x,540,card_width,27),option.hint,13,MUTED)
		else:
			_center(Rect2(x,521,card_width,30),"本次不强化楼层",14,MUTED)
		var action := "upgrade:%d" % i if support else "floor_upgrade:%d:%s" % [reward_floor,option.id]
		_button(Rect2(x+12,595,card_width-24,43),"选择强化" if enabled else "不可选择",action,enabled,enabled)
	_center(Rect2(205,666,1030,25),"阵印首选锁定路线，最多二阶 · 只对所在楼层生效 · 封印后失效",13,MUTED)

func _end_screen() -> void:
	buttons.clear()
	unit_hits.clear()
	_box(Rect2(0,0,1440,900),Color(0.04,0.06,0.08,0.8))
	_box(Rect2(420,250,600,360),PANEL,GOLD)
	var won: bool = game.outcome=="won"
	_center(Rect2(420,275,600,68),("妖王破封 · 重获自由" if game.campaign.enabled else "四层封印破除") if won else "妖王陨落",37,GOLD if won else RED)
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
	if not _can_act():
		return
	selected_hero_id = -1
	selected_floor = f
	if f == Battle.KING_FLOOR:
		_show("妖王殿仅供妖王驻守。")
		return
	if game.is_floor_sealed(f):
		_show("该楼层已被镇塔仙人封印，本局无法布防。")
		return
	if selected_id < 0:
		return
	var u: MonsterInstance = game.manager.get_monster(selected_id)
	if u != null and u.floor_index == f:
		return
	var issue: String = game.deployment_issue(selected_id,f)
	if not issue.is_empty():
		_show("无法布防：" + issue)
		return
	var cost: int = game.relocation_cost(u)
	if game.deploy(selected_id,f):
		_show("调防至%dF · -%d妖力" % [f+1,cost] if cost>0 else "部署成功 · %dF · 免费" % (f+1))
		_refresh_prediction()

func _action(action: String) -> void:
	if _replaying():
		if action=="skip_replay":
			_finish_replay()
		elif action=="replay_speed":
			replay_speed=1.0 if replay_speed>=4.0 else replay_speed*2.0
		return
	if action == "open_village" and _can_act() and game.campaign.enabled:
		village_open = true
		drag_id = -1
		dragging = false
		return
	if village_open:
		if action == "close_village":
			village_open = false
		elif action == "offer":
			game.offer_king()
		elif action == "ritual":
			if game.start_ritual():
				village_open = false
		elif action == "invoke":
			game.invoke()
		elif action.begins_with("build:"):
			game.upgrade_village(action.get_slice(":",1))
		elif action.begins_with("path:"):
			game.choose_cultivation(action.get_slice(":",1))
		_refresh_prediction()
		return
	if action.begins_with("reward_floor:"):
		var f := int(action.get_slice(":",1))
		if game.turn.phase==TurnManager.Phase.REWARD and (f==-1 or (f>=0 and f<Battle.KING_FLOOR and not game.is_floor_sealed(f))):
			reward_floor=f
		return
	if action.begins_with("floor_upgrade:"):
		var f := int(action.get_slice(":",1))
		if game.choose_floor_upgrade(f,action.get_slice(":",2)):
			selected_floor=f
			_refresh_prediction()
		return
	if action.begins_with("upgrade:"):
		game.choose_upgrade(int(action.get_slice(":",1)))
		_refresh_prediction()
		return
	match action:
		"end_turn":
			_start_replay()
			return
		"generate":
			selected_hero_id = -1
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
				_show("无法召回：候补已满、妖力不足或当前不可布防。")
		"recycle":
			if game.recycle(selected_id):
				selected_id = -1
			else:
				var unit: MonsterInstance=game.manager.get_monster(selected_id)
				if unit!=null and unit.data.is_protector:
					_show("护法是本局唯一核心，不能炼化。")
		"pause_auto": auto_paused = not auto_paused
		"restart": confirm_restart = true
		"cancel_restart": confirm_restart = false
		"reset_now":
			game.reset(-1, Data.BULL_PROTECTOR, campaign_mode)
			village_open = false
			auto_paused = false
			preparation_left = 25.0
			confirm_restart = false
			selected_id = -1
			selected_floor = 0
			reward_floor = 0
			selected_hero_id = -1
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
		if _replaying():
			return
		selected_id = -1
		selected_hero_id = -1
		drag_id = -1
		dragging = false
		return
	if event.button_index!=MOUSE_BUTTON_LEFT:
		return
	if not event.pressed:
		if dragging and drag_id>=0 and _can_act() and not confirm_restart:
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
	if confirm_restart or not _can_act():
		return
	for hit in unit_hits:
		if hit.rect.has_point(event.position):
			if hit.hero:
				selected_id = -1
				selected_hero_id = hit.id
				selected_floor = hit.floor
				drag_id = -1
				dragging = false
				accept_event()
				return
			selected_hero_id = -1
			selected_id = hit.id
			if hit.floor>=0:
				selected_floor = hit.floor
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
	if _replaying():
		if event.keycode==KEY_SPACE:
			_finish_replay()
		return
	if confirm_restart:
		if event.keycode==KEY_ESCAPE:
			confirm_restart = false
		return
	if village_open:
		if event.keycode in [KEY_V,KEY_ESCAPE]:
			_action("close_village")
		return
	if event.keycode==KEY_R:
		confirm_restart = true
		return
	if not _can_act():
		return
	match event.keycode:
		KEY_SPACE: _action("end_turn")
		KEY_G: _action("generate")
		KEY_V: _action("open_village")
		KEY_LEFT: _action("shift_back")
		KEY_RIGHT: _action("shift_front")
		KEY_ESCAPE:
			selected_id = -1
			selected_hero_id = -1
		_:
			if event.keycode>=KEY_1 and event.keycode<=KEY_4:
				_deploy(event.keycode-KEY_1)
