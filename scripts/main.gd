extends Control
## 绘制独立于战斗模型；所有坐标使用 1440×900 基准画布。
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
const ROW_Y = 142.0
const ROW_H = 139.0
var game = Battle.new()
var font: Font
var paused = false
var speed = 1.0
var accumulator = 0.0
var selected_floor = 0
var selected_id = -1
var hover_floor = -1
var drag_id = -1
var drag_start = Vector2.ZERO
var dragging = false
var buttons: Array = []
var notice = ""
var notice_time = 0.0
var confirm_restart = false

func _ready() -> void:
	var system_font = SystemFont.new()
	system_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "Source Han Sans SC", "WenQuanYi Zen Hei", "Arial Unicode MS", "Arial"])
	system_font.allow_system_fallback = true
	font = system_font
	game.reset()
	queue_redraw()

func _process(delta: float) -> void:
	if not paused and not confirm_restart and game.state == "battle":
		accumulator += minf(delta,0.20)*speed
		while accumulator >= Battle.STEP:
			game.step(Battle.STEP)
			accumulator -= Battle.STEP
			if game.state != "battle":
				accumulator = 0.0
				break
	if notice_time > 0.0:
		notice_time -= delta
	hover_floor = _floor_at(get_local_mouse_position())
	queue_redraw()

func _draw() -> void:
	if font == null:
		return
	buttons.clear()
	_box(Rect2(0,0,1440,900),BG)
	# 细线装饰，使用纯矢量占位美术。
	for i in range(0,1440,36):
		draw_line(Vector2(i,0),Vector2(i+300,900),Color(0.25,0.31,0.38,0.045),1.0)
	_header()
	_tower()
	_inspector()
	_roster()
	if notice_time > 0.0:
		_box(Rect2(395,105,550,28),Color("45394c"),VIOLET)
		_label(Vector2(409,125),notice,15,TEXT,520)
	if game.state == "reward":
		_rewards()
	elif game.state in ["won","lost"]:
		_end_screen()
	if confirm_restart:
		_restart_dialog()
	if dragging and drag_id >= 0 and not confirm_restart:
		var u = _waiting_unit(drag_id)
		if not u.is_empty():
			var pos = get_local_mouse_position()+Vector2(12,12)
			_box(Rect2(pos,Vector2(130,46)),PANEL,Color(Data.RARITY_COLORS[u.rarity]))
			_label(pos+Vector2(9,19),u.name,16,TEXT)
			_label(pos+Vector2(9,37),Data.RARITY_NAMES[u.rarity],12,Color(Data.RARITY_COLORS[u.rarity]))

func _box(rect: Rect2, color: Color, border: Color = Color.TRANSPARENT) -> void:
	draw_rect(rect,color)
	if border.a > 0.0:
		draw_rect(rect,border,false,1.0)

func _label(pos: Vector2, value: String, px: int = 16, color: Color = TEXT, max_width: float = -1.0) -> void:
	var output = value
	if max_width > 0.0 and font.get_string_size(output,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > max_width:
		while output.length() > 0 and font.get_string_size(output+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > max_width:
			output = output.left(output.length()-1)
		output += "…"
	draw_string(font,pos,output,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _center(rect: Rect2, value: String, px: int, color: Color = TEXT) -> void:
	var text_width = font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	_label(Vector2(rect.position.x+(rect.size.x-text_width)*0.5,rect.position.y+rect.size.y*0.5+px*0.33),value,px,color)

func _bar(rect: Rect2, ratio: float, color: Color) -> void:
	_box(rect,Color("101820"))
	if ratio > 0.0:
		_box(Rect2(rect.position,Vector2(rect.size.x*clampf(ratio,0.0,1.0),rect.size.y)),color)

func _button(rect: Rect2, label: String, action: String, enabled: bool = true, accent: bool = false) -> void:
	var hot = rect.has_point(get_local_mouse_position()) and enabled
	var fill = Color("3c514b") if accent else Color("253541")
	if hot:
		fill = fill.lightened(0.16)
	if not enabled:
		fill = Color("202a34")
	_box(rect,fill,GREEN if accent and enabled else EDGE)
	_center(rect,label,15,TEXT if enabled else Color("63707b"))
	buttons.append({"rect":rect,"action":action,"enabled":enabled})

func _header() -> void:
	_box(Rect2(0,0,1440,91),Color("18212c"))
	_box(Rect2(0,89,1440,2),Color("826b51"))
	_label(Vector2(24,35),"锁妖塔",30,GOLD)
	_label(Vector2(26,61),"万妖之劫 / DEMON SIEGE",13,MUTED)
	_label(Vector2(276,29),"第 %02d / %02d 波" % [game.wave,Battle.MAX_WAVES],21,TEXT)
	var status = {"ready":"备战", "battle":"已暂停" if paused else "交战中", "reward":"突破选择", "lost":"失守", "won":"破封成功"}.get(game.state,"备战")
	_label(Vector2(278,56),"%s  ·  击败 %d" % [status,game.kills],15,MUTED)
	_label(Vector2(488,27),"妖王生命  %d / %d" % [ceil(game.king.hp),game.king.max_hp],15,GOLD)
	_bar(Rect2(488,39,202,11),game.king.hp/game.king.max_hp,RED)
	_label(Vector2(716,27),"妖力  %d / %d" % [floor(game.qi),game.max_qi],15,VIOLET)
	_bar(Rect2(716,39,165,11),game.qi/game.max_qi,VIOLET)
	_label(Vector2(716,69),"恢复 %.1f / 秒" % game.regen,13,MUTED)
	_button(Rect2(908,20,108,40),"开始入侵" if game.state == "ready" else ("继续" if paused else "暂停"),"start_pause",game.state in ["ready","battle"],true)
	_button(Rect2(1024,20,85,40),"%d× 速度" % int(speed),"speed",true)
	_button(Rect2(1117,20,128,40),"自动生成：开" if game.auto_spawn else "自动生成：关","auto",game.state in ["ready","battle"])
	_button(Rect2(1253,20,161,40),"重新开始 [R]","restart",true)

func _tower() -> void:
	_label(Vector2(24,122),"四层战场",21,TEXT)
	_label(Vector2(175,122),"点击查看楼层 · 选择或拖拽新生妖怪部署 · 勇者由 1F 向 4F 推进",14,MUTED)
	for f in range(Battle.KING_FLOOR,-1,-1):
		_draw_floor(f)

func _floor_rect(f: int) -> Rect2:
	return Rect2(24,ROW_Y+float(Battle.KING_FLOOR-f)*ROW_H,934,ROW_H-5)

func _floor_at(pos: Vector2) -> int:
	for f in range(Battle.FLOOR_COUNT):
		if _floor_rect(f).has_point(pos):
			return f
	return -1

func _draw_floor(f: int) -> void:
	var fd = game.floors[f]
	var r = _floor_rect(f)
	var y = r.position.y
	var fc = Color(Data.FLOOR_COLORS[f])
	var active = not fd.heroes.is_empty()
	var is_core = f == Battle.KING_FLOOR
	var bg = Color("302a2b") if is_core else (Color("252b38") if active else Color("19232d"))
	if f == hover_floor:
		bg = bg.lightened(0.08)
	_box(r,bg,GOLD if f == selected_floor else EDGE)
	_box(Rect2(24,y,4,r.size.y),fc)
	_label(Vector2(40,y+31),"%dF" % (f+1),26,fc)
	_label(Vector2(40,y+61),Data.FLOOR_NAMES[f],22,TEXT)
	_label(Vector2(40,y+85),Data.FLOOR_RULES[f],14,MUTED,198)
	_label(Vector2(40,y+111),"妖王专属" if is_core else "防守楼层 · 可部署",13,fc)
	var field = Rect2(248,y+8,527,118)
	_box(field,Color("151c25") if not is_core else Color("211b22"))
	for i in range(1,11):
		var x = field.position.x+field.size.x*i/11.0
		draw_line(Vector2(x,field.position.y),Vector2(x,field.end.y),Color(0.4,0.5,0.6,0.085))
	draw_line(Vector2(field.position.x,field.position.y+59),Vector2(field.end.x,field.position.y+59),Color("2c3945"),1)
	# 两条视觉轨道显示妖怪、勇者，位置逻辑保持独立。
	for hit in fd.hits:
		var a = _unit_pos(field,hit.from,hit.from_slot,hit.from_hero)
		var b = _unit_pos(field,hit.to,hit.to_slot,hit.to_hero)
		if is_core:
			if not hit.from_hero:
				a.y = field.position.y+59.0
			if not hit.to_hero:
				b.y = field.position.y+59.0
		var c = Color(hit.color)
		c.a = clampf(hit.life/0.18,0.05,1.0)*0.8
		draw_line(a,b,c,1.8,true)
	if is_core:
		_draw_token(game.king,field,true)
	for u in fd.allies:
		_draw_token(u,field,false)
	for h in fd.heroes:
		_draw_token(h,field,false)
	_label(Vector2(788,y+29),"妖王" if is_core else "妖 %d/%d" % [fd.allies.size(),game.capacity],16,GOLD if is_core else GREEN)
	_label(Vector2(868,y+29),"勇 %d" % fd.heroes.size(),15,RED if active else MUTED)
	var status = "交战中" if active else "驻守" if not fd.allies.is_empty() else "空层"
	var color = RED if active else MUTED
	if active and fd.allies.is_empty() and not is_core:
		status = "突破中"
	if is_core:
		status = "妖王告急" if active else "安全 · 不可部署"
		_label(Vector2(788,y+82),"HP %d/%d" % [ceil(game.king.hp),game.king.max_hp],13,GOLD,160)
		_bar(Rect2(788,y+92,150,8),game.king.hp/game.king.max_hp,RED)
	var u = _waiting_unit(selected_id)
	if not u.is_empty() and not is_core:
		var hint = game.recommendation(u,f)
		if fd.allies.size() >= game.capacity:
			status = "容量已满"
			color = MUTED
		elif hint != "":
			status = hint
			color = RED if hint.ends_with("受克") else GREEN
	if is_core:
		color = RED if active else GOLD
	_label(Vector2(788,y+54),status,14,color,160)

func _unit_pos(field: Rect2, unit_x: float, slot: int, is_hero: bool) -> Vector2:
	var y = 87.0 if is_hero else 31.0
	y += float(slot%3-1)*10.0
	# 单位位置略微偏移，防止同 x 的相邻槽位完全覆盖。
	return field.position+Vector2(clampf(22.0+clampf(unit_x,0.0,1.0)*(field.size.x-44.0)+float(slot/3)*6.0,22.0,field.size.x-22.0),y)

func _draw_token(u: Dictionary, field: Rect2, is_king: bool) -> void:
	var p = _unit_pos(field,u.x,u.slot,u.hero)
	if is_king:
		p.y = field.position.y+59.0
	var color = Color(u.color)
	var radius = 23.0 if is_king else 15.0
	if u.entry > 0.0:
		color.a = 0.5
	var interior = Color("182735") if u.hero else Color("26342e")
	if u.flash > 0.0:
		interior = color.darkened(0.15)
	if is_king:
		draw_circle(p,radius+3,Color("4f414e"))
	draw_circle(p,radius,interior)
	draw_arc(p,radius,0.0,TAU,24,color,1.4,true)
	if not u.hero and u.rarity >= 2 and not is_king:
		draw_arc(p,radius+2,0.0,TAU,24,Color(Data.RARITY_COLORS[u.rarity]),1.0,true)
	_center(Rect2(p-Vector2(radius,radius),Vector2(radius*2,radius*2)),u.glyph,23 if is_king else 16,color)
	_bar(Rect2(p.x-radius,p.y-radius-4,radius*2,3),u.hp/u.max_hp,RED if u.hero else GREEN)
	if u.poison_time > 0.0:
		draw_circle(p+Vector2(8,7),3,Color("a7da72"))
	if u.curse > 0.0:
		draw_circle(p+Vector2(-8,7),3,VIOLET)

func _inspector() -> void:
	var f = selected_floor
	var fd = game.floors[f]
	_box(Rect2(975,104,441,594),PANEL,EDGE)
	_label(Vector2(991,134),"%dF  %s" % [f+1,Data.FLOOR_NAMES[f]],24,Color(Data.FLOOR_COLORS[f]))
	_label(Vector2(992,159),Data.FLOOR_RULES[f],15,MUTED)
	var is_core = f == Battle.KING_FLOOR
	_label(Vector2(992,187),"妖王核心 · 最终防线" if is_core else "驻守妖怪  %d / %d" % [fd.allies.size(),game.capacity],17,GOLD if is_core else GREEN)
	var y = 209.0
	if is_core:
		_label(Vector2(992,y+7),"生命 %d / %d" % [ceil(game.king.hp),game.king.max_hp],17,TEXT)
		_bar(Rect2(992,y+21,405,10),game.king.hp/game.king.max_hp,RED)
		_label(Vector2(992,y+58),"攻击 %d · 只由妖王镇守" % game.king.atk,15,GOLD)
		_label(Vector2(992,y+84),"无法部署小妖，妖王陨落则失败。",14,MUTED)
	elif fd.allies.is_empty():
		_label(Vector2(992,y),"尚无驻守妖怪。",14,MUTED)
		y += 25
	for u in fd.allies:
		_label(Vector2(992,y),"%s  %s" % [Data.RARITY_NAMES[u.rarity],u.name],14,Color(Data.RARITY_COLORS[u.rarity]),177)
		_label(Vector2(1177,y),"HP %d/%d · 攻 %d" % [ceil(u.hp),u.max_hp,u.atk],13,TEXT,219)
		_label(Vector2(1006,y+17)," / ".join(u.skills) if not u.skills.is_empty() else "无神通",12,MUTED,388)
		y += 34
	# 固定敌情区位置，避免信息在战斗中跳动。
	var enemy_y = 430.0
	_label(Vector2(992,enemy_y),"入侵勇者  %d" % fd.heroes.size(),17,RED)
	if fd.heroes.is_empty():
		_label(Vector2(992,enemy_y+23),"当前安全，观察下层的勇者。",14,MUTED)
	else:
		var seen: Dictionary = {}
		for h in fd.heroes:
			seen[h.role] = seen.get(h.role,0)+1
		var row = 0
		for role in seen:
			if row >= 3:
				break
			var info = ""
			for data in Data.HEROES:
				if data.name == role:
					info = data.info
			_label(Vector2(992,enemy_y+23+row*35),"%s ×%d" % [role,seen[role]],14,TEXT)
			_label(Vector2(1004,enemy_y+40+row*35),info,12,MUTED,390)
			row += 1
		if seen.size() > 3:
			_label(Vector2(1290,enemy_y),"另有 %d 类" % (seen.size()-3),12,MUTED)
	draw_line(Vector2(991,554),Vector2(1400,554),EDGE)
	_label(Vector2(992,577),"战报",16,GOLD)
	for i in range(mini(5,game.logs.size())):
		_label(Vector2(992,599+i*18),game.logs[i],12,TEXT if i == 0 else MUTED,408)
	_label(Vector2(992,691),"击杀 %d/%d  ·  突破次数 %d  ·  %.0f 秒" % [game.wave_kills,game.wave_total,game.breakthroughs,game.elapsed],13,MUTED,405)

func _roster() -> void:
	_box(Rect2(0,711,1440,189),Color("17212c"))
	draw_line(Vector2(0,711),Vector2(1440,711),EDGE,1)
	_label(Vector2(24,739),"新生妖怪  %d / %d" % [game.waiting.size(),Battle.MAX_WAITING],19,TEXT)
	var timer_info = "备战：手动催生" if game.state == "ready" else ("待命区已满" if game.waiting.size() >= Battle.MAX_WAITING else "下次生成 %.1f 秒" % game.spawn_timer)
	_label(Vector2(227,739),timer_info,14,VIOLET)
	var sel = _waiting_unit(selected_id)
	if not sel.is_empty():
		var hints = []
		for skill in sel.skills:
			hints.append(skill+"："+Data.SKILL_INFO[skill])
		_label(Vector2(420,739),"；".join(hints) if not hints.is_empty() else "普通攻击，无特殊神通",13,GOLD,730)
	else:
		_label(Vector2(420,739),"选择后点击楼层，或直接拖拽。右键取消选择。",13,MUTED,730)
	for i in range(Battle.MAX_WAITING):
		var r = _card_rect(i)
		if i >= game.waiting.size():
			_box(r,Color("121c25"),EDGE)
			_center(r,"空位",14,Color("52626e"))
			continue
		var u = game.waiting[i]
		var rc = Color(Data.RARITY_COLORS[u.rarity])
		var is_sel = u.id == selected_id
		_box(r,Color("343244") if is_sel else PANEL,GOLD if is_sel else rc)
		_box(Rect2(r.position,Vector2(r.size.x,3)),rc)
		_label(r.position+Vector2(9,21),Data.RARITY_NAMES[u.rarity]+" · "+u.role,12,rc,140)
		_label(r.position+Vector2(9,43),u.name,19,TEXT,141)
		_label(r.position+Vector2(9,64),"生命 %d  攻 %d" % [u.hp,u.atk],13,MUTED,140)
		_label(r.position+Vector2(9,84)," / ".join(u.skills) if not u.skills.is_empty() else "无特殊神通",12,rc,140)
		_label(r.position+Vector2(9,104),"%s  ·  %d号" % [u.race,u.id],11,MUTED,140)
	var allowed = game.state in ["ready","battle"]
	_button(Rect2(1018,751,190,37),"催生小妖 · 10妖力","generate",allowed and game.qi >= game.spawn_cost and game.waiting.size()<Battle.MAX_WAITING,true)
	_button(Rect2(1217,751,199,37),"炼化所选妖怪","recycle",allowed and not sel.is_empty())
	var focus = "全种族" if game.focus_species < 0 else Data.SPECIES[game.focus_species].name
	_button(Rect2(1018,795,398,31),"生成倾向：%s  ▸" % focus,"focus",allowed)
	_label(Vector2(1019,848),"Space 开始/暂停 · 1-3 部署 · 4 查看 · G 催生",12,MUTED,398)
	_label(Vector2(1019,870),"选择倾向后，65%直接选中该种，其余仍随机。",12,MUTED,398)
	_label(Vector2(24,888),"原型规则：低层失守不等于失败。利用毒素、诅咒、聚魂等跨层效果逐步削弱勇者。",12,MUTED)

func _card_rect(i: int) -> Rect2:
	return Rect2(24+i*165,751,155,113)

func _rewards() -> void:
	# 遮罩打开时移除下面的交互区域。
	buttons.clear()
	_box(Rect2(0,0,1440,900),Color(0.04,0.06,0.08,0.78))
	_box(Rect2(306,235,828,405),Color("232a39"),GOLD)
	_center(Rect2(306,255,828,57),"第 %d 波胜利 · 妖王突破" % game.wave,30,GOLD)
	_center(Rect2(306,317,828,35),"击败全部勇者，幸存小妖恢复35%最大生命。选择一项强化。",16,MUTED)
	for i in range(game.upgrades.size()):
		var u = game.upgrades[i]
		var x = 330.0+i*264.0
		_box(Rect2(x,373,252,171),PANEL,EDGE)
		_center(Rect2(x,389,252,45),u.name,23,VIOLET)
		_center(Rect2(x,437,252,28),u.desc,14,TEXT)
		_button(Rect2(x+15,483,222,41),"选择突破","upgrade:%d" % i,true,true)
	_center(Rect2(306,570,828,34),"突破后回到备战，可重新催生并部署新妖怪。",14,MUTED)

func _end_screen() -> void:
	buttons.clear()
	_box(Rect2(0,0,1440,900),Color(0.04,0.06,0.08,0.80))
	_box(Rect2(420,245,600,386),PANEL,GOLD)
	var won = game.state == "won"
	_center(Rect2(420,268,600,70),"四层封印破除" if won else "妖王陨落",38,GOLD if won else RED)
	_center(Rect2(420,344,600,45),"抵御至第 %d 波  /  击败勇者 %d" % [game.wave,game.kills],21,TEXT)
	_center(Rect2(420,394,600,40),"诞生小妖 %d  ·  防线被突破 %d 次" % [game.spawned,game.breakthroughs],17,MUTED)
	_button(Rect2(560,485,320,56),"再启妖塔","reset_now",true,true)
	_center(Rect2(420,557,600,35),"重新挑战将产生新的随机妖怪与强化。",14,MUTED)

func _restart_dialog() -> void:
	buttons.clear()
	_box(Rect2(0,0,1440,900),Color(0.04,0.06,0.08,0.8))
	_box(Rect2(450,310,540,240),PANEL,GOLD)
	_center(Rect2(450,330,540,50),"重新开始本局？",26,TEXT)
	_center(Rect2(450,389,540,40),"当前妖怪和进度将丢失。",16,MUTED)
	_button(Rect2(478,470,231,45),"取消","cancel_restart")
	_button(Rect2(729,470,231,45),"确认重开","reset_now",true,true)

func _waiting_unit(id: int) -> Dictionary:
	for u in game.waiting:
		if u.id == id:
			return u
	return {}

func _waiting_index(id: int) -> int:
	for i in range(game.waiting.size()):
		if game.waiting[i].id == id:
			return i
	return -1

func _show(message: String) -> void:
	notice = message
	notice_time = 2.8

func _deploy(f: int) -> void:
	selected_floor = f
	if selected_id >= 0:
		if f == Battle.KING_FLOOR:
			_show("4F 妖王专属，仅可查看；请部署到1–3F。")
			return
		var index = _waiting_index(selected_id)
		if game.deploy(index,f):
			selected_id = -1
			_show("部署成功 · %dF" % (f+1))
		else:
			_show("无法部署：楼层已满或当前阶段不可部署。")

func _action(action: String) -> void:
	if action.begins_with("upgrade:"):
		game.choose_upgrade(int(action.get_slice(":",1)))
		paused = false
		return
	match action:
		"start_pause":
			if game.state == "ready":
				game.start_wave()
				paused = false
			elif game.state == "battle":
				paused = not paused
		"speed":
			speed = 2.0 if speed == 1.0 else 1.0
		"auto":
			game.auto_spawn = not game.auto_spawn
		"generate":
			if game.generate():
				selected_id = game.waiting.back().id
			else:
				_show("妖力不足、待命区已满或不可生成。")
		"recycle":
			if game.recycle(_waiting_index(selected_id)):
				selected_id = -1
		"focus":
			game.focus_species += 1
			if game.focus_species >= Data.SPECIES.size():
				game.focus_species = -1
		"restart":
			confirm_restart = true
		"cancel_restart":
			confirm_restart = false
		"reset_now":
			game.reset()
			confirm_restart = false
			paused = false
			speed = 1.0
			accumulator = 0.0
			selected_id = -1
			selected_floor = 0
			drag_id = -1
			dragging = false
			notice_time = 0.0

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and drag_id >= 0:
		if event.position.distance_to(drag_start) > 7.0:
			dragging = true
		return
	if not event is InputEventMouseButton:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		selected_id = -1
		drag_id = -1
		dragging = false
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	if not event.pressed:
		if drag_id >= 0 and dragging and game.state in ["ready","battle"] and not confirm_restart:
			var f = _floor_at(event.position)
			if f >= 0:
				selected_id = drag_id
				_deploy(f)
		drag_id = -1
		dragging = false
		return
	for b in buttons:
		if b.rect.has_point(event.position):
			if b.enabled:
				_action(b.action)
			accept_event()
			return
	if confirm_restart or game.state not in ["ready","battle"]:
		return
	for i in range(game.waiting.size()):
		if _card_rect(i).has_point(event.position):
			selected_id = game.waiting[i].id
			drag_id = selected_id
			drag_start = event.position
			dragging = false
			accept_event()
			return
	var floor_index = _floor_at(event.position)
	if floor_index >= 0:
		_deploy(floor_index)
		accept_event()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if confirm_restart:
		if event.keycode == KEY_ESCAPE:
			confirm_restart = false
		return
	if event.keycode == KEY_R:
		confirm_restart = true
		return
	if game.state == "reward" or game.state in ["won","lost"]:
		return
	match event.keycode:
		KEY_SPACE:
			_action("start_pause")
		KEY_G:
			_action("generate")
		KEY_ESCAPE:
			selected_id = -1
			if game.state == "battle":
				paused = true
		_:
			if event.keycode >= KEY_1 and event.keycode <= KEY_4:
				_deploy(event.keycode-KEY_1)
