extends Control
const Campaign=preload("res://scripts/strategy/village_campaign.gd")
const Config=preload("res://scripts/strategy/strategy_data.gd")
const Combat=preload("res://scripts/strategy/realtime_battle.gd")
const PAPER=Color("f2e7cb")
const CARD=Color("fbf2dc")
const INK=Color("413d31")
const MUTE=Color("827862")
const EDGE=Color("cbbd9c")
const GREEN=Color("567e62")
const RED=Color("b56f55")
const GOLD=Color("ad8349")
const PURPLE=Color("867491")
var game=Campaign.new()
var font: Font
var page:="village"
var selected:=-1
var inspected_fighter:=-1
var buttons: Array[Dictionary]=[]
var notice:=""
var notice_timer:=0.0
var paused:=false
var rate:=1.0
var confirm_restart:=false
var styles: Dictionary={}

func _ready() -> void:
	var f:=SystemFont.new()
	f.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","PingFang SC","Noto Sans CJK SC","Source Han Sans SC","WenQuanYi Zen Hei","Arial"])
	f.allow_system_fallback=true
	font=f
	game.reset()
	queue_redraw()

func _process(delta: float) -> void:
	notice_timer=maxf(0,notice_timer-delta)
	if not confirm_restart and not (paused and game.active()):
		game.advance(delta*rate if game.active() else delta)
	queue_redraw()

func _rect(r: Rect2, fill: Color, border: Color=Color.TRANSPARENT, roundness: int=9) -> void:
	var key:="%s:%s:%d" % [str(fill),str(border),roundness]
	if not styles.has(key):
		var s:=StyleBoxFlat.new()
		s.bg_color=fill
		s.border_color=border
		s.set_border_width_all(1 if border.a>0 else 0)
		s.set_corner_radius_all(roundness)
		styles[key]=s
	draw_style_box(styles[key],r)

func _text(p: Vector2, value: String, px: int=16, color: Color=INK, max_width: float=-1) -> void:
	var out:=value
	if max_width>0 and font.get_string_size(out,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>max_width:
		while out.length()>0 and font.get_string_size(out+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>max_width:
			out=out.left(out.length()-1)
		out+="…"
	draw_string(font,p,out,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _center(r: Rect2, value: String, px: int=16, color: Color=INK) -> void:
	var size:=font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px)
	_text(r.position+Vector2((r.size.x-size.x)*0.5,r.size.y*0.5+px*0.33),value,px,color,r.size.x-8)

func _button(r: Rect2, value: String, action: String, enabled: bool=true, primary: bool=false) -> void:
	var bg:=GREEN if primary else Color("e5d9ba")
	var fg:=Color("fff8e6") if primary else INK
	if not enabled:
		bg=Color("e4dfc9")
		fg=Color("a59c86")
	elif r.has_point(get_local_mouse_position()):
		bg=bg.lightened(0.12)
	_rect(r,bg,EDGE,7)
	_center(r,value,16,fg)
	buttons.append({"rect":r,"action":action,"enabled":enabled})

func _bar(r: Rect2, ratio: float, fill: Color) -> void:
	_rect(r,Color("d9cfb3"),Color.TRANSPARENT,3)
	if ratio>0.0:
		_rect(Rect2(r.position,Vector2(r.size.x*clampf(ratio,0,1),r.size.y)),fill,Color.TRANSPARENT,3)

func _draw() -> void:
	if font==null:
		return
	buttons.clear()
	draw_rect(Rect2(0,0,1440,900),PAPER)
	_header()
	match page:
		"village": _village()
		"tower": _tower()
		"map": _map()
		"battle": _battle()
	_footer()
	if confirm_restart:
		buttons.clear()
		draw_rect(Rect2(0,0,1440,900),Color(0.2,0.17,0.1,0.55))
		_rect(Rect2(455,320,530,235),CARD,GOLD)
		_center(Rect2(475,340,490,55),"再开一座妖村？",28)
		_center(Rect2(475,400,490,42),"当前居民、科技和征战进度将被清空。",17,MUTE)
		_button(Rect2(485,477,205,49),"继续本局","cancel")
		_button(Rect2(748,477,205,49),"确认重开","reset",true,true)

func _header() -> void:
	draw_rect(Rect2(0,0,1440,122),Color("ded5b5"))
	draw_line(Vector2(0,121),Vector2(1440,121),EDGE,2.0)
	_text(Vector2(28,34),"锁妖塔 · 小妖当家",28,INK)
	_text(Vector2(30,57),"%s  /  居民 %d/%d" % [Config.STAGES[game.stage],game.workers.size(),Campaign.MAX_POPULATION],14,MUTE)
	var tabs=[["village","妖村"],["tower","锁妖塔"],["map","山头地图"],["battle","战场"]]
	for i in range(tabs.size()):
		var tab: Array=tabs[i]
		_button(Rect2(28+i*133,72,124,36),tab[1],"page:"+tab[0],not game.active() and (tab[0]!="battle" or game.battle!=null),page==tab[0])
	var keys=["spirit","crystal","food","soul","relic"]
	var colors=[GREEN,GOLD,Color("81905b"),PURPLE,RED]
	for i in range(keys.size()):
		var key: String=keys[i]
		var x:=545.0+i*166
		_rect(Rect2(x,14,154,51),CARD,EDGE)
		draw_circle(Vector2(x+15,29),5,colors[i])
		_text(Vector2(x+27,34),Config.RESOURCE_NAMES[key],14,MUTE)
		_text(Vector2(x+12,57),str(game.resources[key]),21,INK)
	_text(Vector2(550,91),"下一次采集 %.1fs" % maxf(0,Campaign.PRODUCTION_TIME-game.production_clock),15,MUTE)
	_bar(Rect2(718,81,210,10),game.production_clock/Campaign.PRODUCTION_TIME,GREEN)
	_button(Rect2(1268,76,140,32),"重新开始","restart",not game.active())

func _job_name(id: String) -> String:
	for job in Config.JOBS:
		if job.id==id:
			return job.verb
	return id

func _village() -> void:
	_text(Vector2(32,157),"山脚下的小妖村",28)
	_text(Vector2(316,155),"安排小妖劳动、出征与休养。每6秒收取资源。",15,MUTE)
	var production: Dictionary=game.production()
	for i in range(Config.JOBS.size()):
		var job: Dictionary=Config.JOBS[i]
		var x:=32.0+i*278
		var r:=Rect2(x,173,266,100)
		_rect(r,CARD,EDGE)
		_hut(Vector2(x+44,231),Color(job.color),i)
		_text(Vector2(x+88,200),job.name,19)
		_text(Vector2(x+88,224),"%d 名小妖" % game.count_job(job.id),15,MUTE)
		var status: String="每轮 +%d" % production[job.id] if production.has(job.id) else ("恢复生命与士气" if job.id=="rest" else "%d/%d 可出征" % [game.ready_army().size(),game.army_cap()])
		_text(Vector2(x+88,252),status,15,GREEN,170)
	_text(Vector2(32,303),"妖村居民",23)
	_text(Vector2(172,301),"点击居民查看详情与安排工作",14,MUTE)
	for i in range(game.workers.size()):
		var unit: Dictionary=game.workers[i]
		var template: MonsterData=Config.monster(unit.kind)
		var x:=32.0+float(i%2)*453
		var y:=317.0+float(floori(i/2.0))*57
		var r:=Rect2(x,y,442,50)
		_rect(r,Color("e9e9cd") if selected==unit.id else CARD,GREEN if selected==unit.id else EDGE)
		_portrait(Vector2(x+29,y+25),template.monster_id,template.color,14,0)
		_text(Vector2(x+57,y+21),"%s #%d" % [template.display_name,unit.id],16,INK,155)
		_text(Vector2(x+57,y+40),"Lv.%d  ·  %s" % [game.level(unit),_job_name(unit.job)],12,MUTE)
		_text(Vector2(x+229,y+17),"生命",11,MUTE)
		_bar(Rect2(x+265,y+8,92,7),unit.health,GREEN)
		_text(Vector2(x+229,y+36),"士气",11,MUTE)
		_bar(Rect2(x+265,y+27,92,7),unit.morale/100.0,GOLD)
		_text(Vector2(x+368,y+30),"伤员" if unit.health<0.4 else ("出征" if unit.job=="army" else "在村"),12,RED if unit.health<0.4 else MUTE)
		buttons.append({"rect":r,"action":"select:%d" % unit.id,"enabled":true})
	_rect(Rect2(952,294,456,491),CARD,EDGE)
	var unit: Dictionary=game.get_worker(selected)
	_text(Vector2(970,326),"安排工作",21)
	if unit.is_empty():
		_text(Vector2(970,356),"选择一名小妖，安排它今天的任务。",15,MUTE)
	else:
		var template: MonsterData=Config.monster(unit.kind)
		_portrait(Vector2(1005,365),template.monster_id,template.color,24,0)
		_text(Vector2(1043,356),"%s · Lv.%d" % [template.display_name,game.level(unit)],22)
		_text(Vector2(1043,379),"历练 %d · 目前%s" % [unit.xp,_job_name(unit.job)],14,MUTE)
		for i in range(Config.JOBS.size()):
			var job: Dictionary=Config.JOBS[i]
			_button(Rect2(968+(i%3)*143,393+floori(i/3.0)*39,135,32),job.verb,"job:"+job.id,game.can_assign(selected,job.id),unit.job==job.id)
	_text(Vector2(970,496),"招募小妖",21)
	_text(Vector2(1103,496),"新成员先在食堂休整",13,MUTE)
	var ids:=Config.recruit_ids()
	for i in range(ids.size()):
		var kind:=ids[i]
		var template: MonsterData=Config.monster(kind)
		var x:=968.0+float(i%2)*216
		var y:=512.0+float(floori(i/2.0))*62
		var r:=Rect2(x,y,207,56)
		_rect(r,Color("eee2c7"),EDGE)
		_portrait(Vector2(x+22,y+28),template.monster_id,template.color,12,0)
		_text(Vector2(x+42,y+19),template.display_name,15)
		_text(Vector2(x+42,y+41),Config.cost_text(game.recruit_cost(kind)),12,MUTE,100)
		_button(Rect2(x+144,y+13,57,30),"+","recruit:"+kind,game.can_recruit(kind),true)

func _hut(p: Vector2, color: Color, kind: int) -> void:
	draw_circle(p+Vector2(0,17),30,Color("d4c8a5"))
	if kind==1:
		draw_colored_polygon(PackedVector2Array([p+Vector2(-28,15),p+Vector2(-19,-22),p+Vector2(0,-34),p+Vector2(21,-16),p+Vector2(29,15)]),color)
		draw_circle(p+Vector2(0,4),15,Color("5c5549"))
		draw_line(p+Vector2(-19,15),p+Vector2(18,15),INK,2)
		return
	if kind==2:
		for j in range(3):
			draw_line(p+Vector2(-23,8+j*8),p+Vector2(23,8+j*8),color.darkened(0.15),4)
		for j in range(4):
			draw_circle(p+Vector2(-18+j*12,0),7,color)
		return
	_rect(Rect2(p+Vector2(-25,-13),Vector2(50,36)),Color("cfae80"),Color("8c775a"),3)
	draw_colored_polygon(PackedVector2Array([p+Vector2(-34,-11),p+Vector2(0,-39),p+Vector2(34,-11)]),color)
	_rect(Rect2(p+Vector2(-6,4),Vector2(12,19)),Color("765b45"),Color.TRANSPARENT,1)
	_rect(Rect2(p+Vector2(-20,-3),Vector2(9,9)),Color("f6db94"),Color.TRANSPARENT,1)
	_rect(Rect2(p+Vector2(11,-3),Vector2(9,9)),Color("f6db94"),Color.TRANSPARENT,1)

func _tower() -> void:
	_text(Vector2(32,155),"锁妖塔 · 妖术研究所",28)
	_text(Vector2(380,154),"小妖们翻书、炼丹、修阵，研究新战斗机制。",16,MUTE)
	for i in range(Config.TECHS.size()):
		var tech: Dictionary=Config.TECHS[i]
		var y:=177.0+i*112.0
		_rect(Rect2(32,y,878,100),CARD,EDGE)
		_hut(Vector2(79,y+60),[GREEN,PURPLE,GOLD,Color("83a6a5"),RED][i],0)
		_text(Vector2(128,y+25),tech.floor,15,MUTE)
		_text(Vector2(128,y+55),tech.name,23)
		_text(Vector2(340,y+31),tech.desc,16,INK,350)
		_text(Vector2(340,y+60),Config.cost_text(tech.cost),14,MUTE,340)
		var active: bool=game.research_id==tech.id
		var done: bool=tech.id in game.researched
		if active:
			_bar(Rect2(340,y+75,341,8),game.research_clock/Campaign.RESEARCH_TIME,GREEN)
		_button(Rect2(705,y+25,186,45),"已完成" if done else ("研究中 %.1fs" % (Campaign.RESEARCH_TIME-game.research_clock) if active else "开始研究"),"research:"+tech.id,game.can_research(tech.id),true)
	_rect(Rect2(935,177,473,659),CARD,EDGE)
	_text(Vector2(958,211),"妖王封印殿",25)
	# 小型封印殿：木制塔檐、三道彩绳、被封印的小妖王剪影。
	draw_circle(Vector2(1171,325),112,Color("e7dbc2"))
	for i in range(3):
		var y:=248.0+i*37
		draw_colored_polygon(PackedVector2Array([Vector2(1088-i*20,y+23),Vector2(1171,y-13),Vector2(1254+i*20,y+23)]),[PURPLE,GREEN,RED][i])
		_rect(Rect2(1108-i*14,y+23,126+i*28,26),Color("cda980"),EDGE,2)
	_portrait(Vector2(1171,392),"king",Color("a497ad"),34,0)
	for i in range(3-game.stage):
		draw_line(Vector2(1121,365+i*18),Vector2(1221,402-i*7),GOLD,5,true)
	_center(Rect2(958,436,427,43),Config.STAGES[game.stage],23,PURPLE)
	_bar(Rect2(970,486,405,13),float(game.stage)/3.0,PURPLE)
	_text(Vector2(970,527),"复苏 %d/3  ·  全军攻击 +%.1f" % [game.stage,game.stage*1.5],17)
	if game.stage<3:
		_text(Vector2(970,572),"下一重封印需要：",16,MUTE)
		_text(Vector2(970,601),Config.cost_text(Config.OFFERINGS[game.stage]),17,INK,405)
		_button(Rect2(970,621,405,47),"供奉妖王 · 解除封印","offer",game.can_offer(),true)
	else:
		_center(Rect2(958,570,427,75),"修为已恢复！前往山头地图开启决战。",18,GREEN)
	_text(Vector2(970,709),"破封条件",19)
	_text(Vector2(970,741),"占领三处据点 · 完成三次供奉",16,MUTE)
	_text(Vector2(970,771),"击退最终讨伐军，妖王即重获自由。",16,MUTE,407)

func _map() -> void:
	_text(Vector2(32,155),"山头地图",28)
	_text(Vector2(205,153),"护法带队出门办事。占领据点反哺妖村，最后完成破封。",16,MUTE)
	for i in range(Config.SITES.size()):
		var site: Dictionary=Config.SITES[i]
		var x:=32.0+i*347
		var y:=180.0
		_rect(Rect2(x,y,332,397),CARD,EDGE)
		_site_art(Rect2(x+12,y+12,308,133),i,Color(site.color))
		_text(Vector2(x+16,y+180),site.name,24)
		var status: String="已占领" if site.id in game.captured else ("可出征" if game.site_unlocked(i) else "尚未解锁")
		_text(Vector2(x+16,y+207),status,15,GREEN if game.site_unlocked(i) else MUTE)
		_text(Vector2(x+16,y+237),"守军 %d 名" % site.squad.size(),15,RED)
		var desc: String=site.desc
		var split_at:=mini(18,desc.length())
		_text(Vector2(x+16,y+263),desc.left(split_at),15,INK)
		_text(Vector2(x+16,y+284),desc.substr(split_at),15,INK,300)
		if not site.reward.is_empty():
			_text(Vector2(x+16,y+315),"首胜: "+Config.cost_text(site.reward),12,MUTE,300)
		else:
			_text(Vector2(x+16,y+315),"目标：击退镇塔仙人",14,MUTE)
		_button(Rect2(x+16,y+341,300,43),"出征 · 2血食" if i<3 else "开始破封决战","launch:%d" % i,game.can_launch(i),true)
	_rect(Rect2(32,600,1376,235),CARD,EDGE)
	_text(Vector2(51,632),"护法军团 · %d/%d 可出征" % [game.ready_army().size(),game.army_cap()],24)
	_text(Vector2(51,658),"至少3名状态良好的小妖。生命低于40%或士气低于25无法出征。",14,MUTE)
	var ready: Array=game.ready_army()
	for i in range(ready.size()):
		var u: Dictionary=ready[i]
		var template: MonsterData=Config.monster(u.kind)
		var x:=53.0+i*83
		_portrait(Vector2(x+32,711),template.monster_id,template.color,23,0)
		_center(Rect2(x,742,68,25),template.display_name,13)
		_bar(Rect2(x+5,773,59,6),u.health,GREEN)
	_text(Vector2(950,635),"战前阵型",21)
	var formations=[["defense","铁桶阵"],["charge","冲锋阵"],["trap","口袋阵"]]
	for i in range(3):
		_button(Rect2(950+i*142,657,133,44),formations[i][1],"formation:"+formations[i][0],game.can_formation(formations[i][0]),game.formation==formations[i][0])
	_text(Vector2(950,730),"研究百妖军阵解锁其他阵型。",14,MUTE)
	_button(Rect2(950,756,417,45),"返回妖村 · 调整军团","page:village",true,true)

func _site_art(r: Rect2, index: int, color: Color) -> void:
	_rect(r,Color("e0dfbe"),EDGE)
	for i in range(4):
		var x:=r.position.x+45+i*75
		var y:=r.position.y+100
		draw_colored_polygon(PackedVector2Array([Vector2(x-45,y),Vector2(x,y-65-i%2*15),Vector2(x+48,y)]),color.darkened(i*0.03))
	draw_line(r.position+Vector2(12,118),r.position+Vector2(r.size.x-12,118),Color("c6b88f"),8,true)
	_hut(r.get_center()+Vector2(0,25),color,1 if index==1 else 0)
	for i in range(3):
		var p:=r.position+Vector2(27+i*30,109)
		draw_circle(p,8,GREEN)
		draw_line(p,p+Vector2(0,9),INK,2)

func _battle() -> void:
	var b=game.battle
	if b==null:
		_text(Vector2(32,158),"还没有出征。",24)
		return
	_text(Vector2(32,158),Config.SITES[game.site_index].name+" · 实时战斗",27)
	_text(Vector2(440,155)," %.1fs / %ds" % [b.elapsed,int(Combat.LIMIT)],18,MUTE)
	_text(Vector2(700,155),"指挥值 %.1f / 8" % b.command,18,GOLD)
	_bar(Rect2(875,140,150,12),b.command/8.0,GOLD)
	_button(Rect2(1077,132,153,39),"继续" if paused else "暂停","pause",game.active())
	_button(Rect2(1240,132,168,39),"速度 ×%d" % int(rate),"speed",game.active())
	var field:=Rect2(32,185,1000,390)
	_rect(field,Color("a9b788"),EDGE)
	# 山野草丛、营地和蜿蜒道路；不使用固定战斗轨道。
	for i in range(46):
		var p:=field.position+Vector2(10+(i*137)%980,14+(i*71)%360)
		draw_line(p,p+Vector2(-3,-6),Color("829567"),1.5,true)
		draw_line(p,p+Vector2(4,-5),Color("829567"),1.5,true)
	draw_line(field.position+Vector2(8,195),field.position+Vector2(992,195),Color("c8ac7b"),63,true)
	_hut(field.position+Vector2(42,90),GREEN,0)
	_hut(field.position+Vector2(955,295),RED,0)
	for u in b.units:
		var p: Vector2=field.position+u.pos
		if u.escaped:
			continue
		if u.down:
			draw_ellipse_like(p,Color("797d67"))
			continue
		var bob:=sin(b.elapsed*6.5+u.id)*1.8
		p.y+=bob
		_portrait(p,u.kind,u.color,19,u.side)
		if inspected_fighter==u.id:
			draw_arc(p,27,0,TAU,24,GOLD,3,true)
		buttons.append({"rect":Rect2(p-Vector2(23,23),Vector2(46,46)),"action":"inspect:%d" % u.id,"enabled":true})
		if u.hit_flash>0:
			draw_arc(p,23,0,TAU,24,RED,2.5,true)
		if u.root>0:
			draw_arc(p,26,0,TAU,20,PURPLE,2,true)
		if u.fleeing:
			_text(p+Vector2(-18,-34),"快跑!",12,RED)
		_bar(Rect2(p+Vector2(-24,25),Vector2(48,5)),u.hp/u.max_hp,GREEN if u.side==0 else RED)
		_bar(Rect2(p+Vector2(-24,32),Vector2(48,4)),u.morale/100.0,GOLD)
		if u.armor>0:
			_text(p+Vector2(19,-13),str(ceili(u.armor)),11,Color("4a6a94"))
		_center(Rect2(p+Vector2(-38,38),Vector2(76,18)),u.name,11)
	for e in b.effects:
		var a: Vector2=field.position+e.from
		var target: Vector2=field.position+e.to
		if e.life>0.5:
			draw_line(a,target,e.color,2.0,true)
		_text(target+Vector2(-12,-18-(0.65-e.life)*35),e.text,15,e.color)
	_rect(Rect2(1052,185,356,390),CARD,EDGE)
	var inspected=null
	for u in b.units:
		if u.id==inspected_fighter:
			inspected=u
			break
	if inspected!=null:
		_portrait(Vector2(1094,231),inspected.kind,inspected.color,22,inspected.side)
		_text(Vector2(1132,228),inspected.name,23)
		_text(Vector2(1132,251),"Lv.%d · %s" % [inspected.level,inspected.role],14,MUTE)
		_text(Vector2(1070,289),"生命 %d/%d · 护甲 %d" % [ceili(inspected.hp),ceili(inspected.max_hp),ceili(inspected.armor)],16)
		_bar(Rect2(1070,302,318,8),inspected.hp/inspected.max_hp,GREEN)
		_text(Vector2(1070,335),"士气 %d · %s" % [roundi(inspected.morale),"逃跑" if inspected.fleeing else "倒地" if inspected.down else "作战中"],16)
		_bar(Rect2(1070,347,318,8),inspected.morale/100.0,GOLD)
		_text(Vector2(1070,385),"攻击 %.1f × %d · 每击 %.1f 秒" % [inspected.attack*0.85,inspected.attack_count,inspected.interval],15)
		_text(Vector2(1070,412),"移速 %.1f · 攻击距离 %.0f" % [inspected.speed,inspected.reach],15)
		var description: String=Config.monster(inspected.kind).description if inspected.side==0 else "天庭讨伐军"
		_text(Vector2(1070,445),description.left(20),14,MUTE,318)
		_text(Vector2(1070,467),description.substr(20),14,MUTE,318)
		_button(Rect2(1070,512,318,40),"返回战场消息","clear_inspect")
	else:
		_text(Vector2(1070,218),"战场消息",22)
		for i in range(b.logs.size()):
			_text(Vector2(1070,247+i*35),b.logs[i],14,MUTE,320)
		_text(Vector2(1070,519),"倒地 %d · 敌方倒地 %d" % [b.ally_down,b.enemy_down],15,INK)
		_text(Vector2(1070,549),"点击角色查看实时属性",13,MUTE)
	_text(Vector2(32,607),"实时指挥",23)
	_text(Vector2(192,605),"当前：%s" % ("向营地撤退" if b.retreating else ("结成防御阵" if b.order=="hold" else "主动进攻")),16,GREEN)
	for i in range(Combat.ORDERS.size()):
		var option: Dictionary=Combat.ORDERS[i]
		var x:=32.0+float(i%3)*462
		var y:=624.0+floori(i/3.0)*96
		_rect(Rect2(x,y,446,86),CARD,EDGE)
		_button(Rect2(x+10,y+9,198,39),option.name,"order:"+option.id,b.can_order(option.id),true)
		_text(Vector2(x+222,y+34),"指挥值 %d" % option.cost,14,GOLD)
		_text(Vector2(x+13,y+70),option.desc,14,MUTE,421)
	if not game.result.is_empty():
		buttons.clear()
		draw_rect(Rect2(0,122,1440,720),Color(0.18,0.16,0.12,0.58))
		_rect(Rect2(428,280,584,384),CARD,GOLD)
		var victory: bool=game.result=="won"
		_center(Rect2(448,302,544,60),"妖王破封！" if game.won else ("小妖们赢啦！" if victory else "回村吃饭，下次再来"),34,GREEN if victory else RED)
		_center(Rect2(448,375,544,42),"出征者已返回妖村，伤员会自动休养。",17,MUTE)
		_center(Rect2(448,431,544,42),"奖励： "+Config.cost_text(game.last_reward) if not game.last_reward.is_empty() else ("妖王已重获自由" if game.won else "没有新增据点收益"),18,INK)
		_button(Rect2(485,525,470,54),"回妖村","return",true,true)

func draw_ellipse_like(p: Vector2,color: Color) -> void:
	draw_circle(p,12,color)
	draw_line(p+Vector2(-16,3),p+Vector2(16,3),Color("f0e5ca"),3,true)

func _portrait(p: Vector2, kind: StringName, color: Color, r: float, side: int) -> void:
	# 原创几何手绘占位角色，头部轮廓和耳角表现妖种，不照搬影视角色。
	draw_circle(p+Vector2(0,r*0.9),r*0.8,Color("796f59",0.3))
	var face:=color.lightened(0.28)
	var dark:=color.darkened(0.32)
	draw_circle(p+Vector2(0,r*0.42),r*0.76,dark)
	if String(kind) in ["bull_king","king"]:
		for sign_v in [-1,1]:
			draw_colored_polygon(PackedVector2Array([p+Vector2(sign_v*r*0.45,-r*0.55),p+Vector2(sign_v*r*1.08,-r*1.24),p+Vector2(sign_v*r*0.95,-r*0.2)]),Color("e7cb8e"))
	elif String(kind) in ["black_bear","tiger","boar"]:
		for sign_v in [-1,1]:
			draw_circle(p+Vector2(sign_v*r*0.69,-r*0.76),r*0.4,dark)
			draw_circle(p+Vector2(sign_v*r*0.69,-r*0.76),r*0.25,face)
	elif String(kind)=="spider":
		for sign_v in [-1,1]:
			for j in range(3):
				draw_line(p+Vector2(sign_v*r*0.4,j*5-3),p+Vector2(sign_v*r*1.14,j*6-9),dark,3,true)
	elif String(kind) in ["carp","golden_eagle"]:
		draw_colored_polygon(PackedVector2Array([p+Vector2(-r*0.4,-r*0.5),p+Vector2(0,-r*1.45),p+Vector2(r*0.4,-r*0.5)]),dark)
	draw_circle(p,r*0.91,dark)
	draw_circle(p,r*0.84,face)
	for sign_v in [-1,1]:
		draw_circle(p+Vector2(sign_v*r*0.32,-r*0.12),maxf(1.8,r*0.09),INK)
		draw_circle(p+Vector2(sign_v*r*0.49,r*0.31),r*0.13,Color("d68f7b",0.85))
	if String(kind) in ["boar","bull_king"]:
		draw_circle(p+Vector2(0,r*0.28),r*0.3,Color("cd9b7f"))
		draw_circle(p+Vector2(-r*0.11,r*0.28),1.4,INK)
		draw_circle(p+Vector2(r*0.11,r*0.28),1.4,INK)
	else:
		draw_arc(p+Vector2(0,r*0.14),r*0.23,0,PI,10,INK,1.6,true)
	if side==1:
		_rect(Rect2(p+Vector2(-r*0.72,-r*0.92),Vector2(r*1.44,r*0.32)),Color("e4d6b0"),RED,3)

func _footer() -> void:
	draw_rect(Rect2(0,848,1440,52),Color("ded5b5"))
	var status: String=notice if notice_timer>0 else (game.logs[0] if not game.logs.is_empty() else "")
	_text(Vector2(30,879),status,16,INK,1378)

func _show(message: String) -> void:
	notice=message
	notice_timer=3.0

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		for button in buttons:
			if button.rect.has_point(event.position):
				if button.enabled:
					_action(button.action)
				accept_event()
				queue_redraw()
				return

func _action(action: String) -> void:
	if confirm_restart and action not in ["reset","cancel"]:
		return
	if action.begins_with("page:"):
		if not game.active():
			var destination:=action.get_slice(":",1)
			if not (destination=="battle" and game.battle==null):
				page=destination
		return
	if action.begins_with("select:") and not game.active():
		selected=int(action.get_slice(":",1))
	elif action.begins_with("job:"):
		if not game.assign_job(selected,action.get_slice(":",1)):
			_show("当前无法调整工作。")
	elif action.begins_with("recruit:"):
		if game.recruit(action.get_slice(":",1)):
			selected=game.workers.back().id
	elif action.begins_with("research:"):
		game.start_research(action.get_slice(":",1))
	elif action=="offer":
		game.offer()
	elif action.begins_with("formation:"):
		game.set_formation(action.get_slice(":",1))
	elif action.begins_with("launch:"):
		if game.launch(int(action.get_slice(":",1))):
			page="battle"
			inspected_fighter=-1
			paused=false
			rate=1.0
	elif action.begins_with("inspect:"):
		inspected_fighter=int(action.get_slice(":",1))
	elif action=="clear_inspect":
		inspected_fighter=-1
	elif action.begins_with("order:"):
		if game.active():
			game.battle.issue(action.get_slice(":",1))
	elif action=="pause" and game.active():
		paused=not paused
	elif action=="speed" and game.active():
		rate=1.0 if rate>=2.0 else 2.0
	elif action=="return" and not game.active():
		page="village"
		paused=false
		rate=1.0
	elif action=="restart" and not game.active():
		confirm_restart=true
	elif action=="cancel":
		confirm_restart=false
	elif action=="reset":
		game.reset()
		page="village"
		selected=-1
		confirm_restart=false
		paused=false
		rate=1.0
	queue_redraw()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if game.active() and event.keycode==KEY_SPACE:
			_action("pause")
		elif not game.active() and not confirm_restart:
			match event.keycode:
				KEY_1: _action("page:village")
				KEY_2: _action("page:tower")
				KEY_3: _action("page:map")
