extends RefCounted
## 独立战斗模型：固定步长，不依赖 UI 或场景节点。
const Data = preload("res://scripts/game_data.gd")
const MAX_WAVES = 10
const MAX_WAITING = 6
const STEP = 0.10
var rng = RandomNumberGenerator.new()
var floors: Array = []
var waiting: Array = []
var schedule: Array = []
var logs: Array = []
var upgrades: Array = []
var king: Dictionary = {}
var wave = 1
var state = "ready" # ready / battle / reward / lost / won
var qi = 100.0
var max_qi = 100.0
var regen = 2.5
var spawn_interval = 5.0
var spawn_timer = 5.0
var spawn_cost = 10.0
var capacity = 4
var quality = 0
var skill_bonus = 0.0
var power = 1.0
var elapsed = 0.0
var kills = 0
var spawned = 0
var breakthroughs = 0
var next_id = 1
var focus_species = -1
var auto_spawn = true
var wave_kills = 0
var wave_total = 0
var wave_spawned = 0

func reset(seed_value: int = -1) -> void:
	if seed_value < 0:
		rng.randomize()
	else:
		rng.seed = seed_value
	floors.clear()
	waiting.clear()
	schedule.clear()
	logs.clear()
	upgrades.clear()
	wave = 1
	state = "ready"
	qi = 100.0
	regen = 2.5
	spawn_interval = 5.0
	spawn_timer = spawn_interval
	capacity = 4
	quality = 0
	skill_bonus = 0.0
	power = 1.0
	elapsed = 0.0
	kills = 0
	spawned = 0
	breakthroughs = 0
	next_id = 1
	focus_species = -1
	auto_spawn = true
	wave_kills = 0
	wave_total = 0
	wave_spawned = 0
	for i in range(9):
		floors.append({"allies":[], "heroes":[], "peak":0, "hits":[]})
	king = _base_unit("妖王", "王", "妖王", "核心", 520.0, 14.0, 0.22, 0.0, 1.1, "e6b67c", [], 4, false)
	king.x = 0.07
	# 固定三只起始妖怪保证最低策略空间，其余随机。
	waiting.append(make_demon(1, 0))
	waiting.append(make_demon(2, 0))
	waiting.append(make_demon(0, 1))
	waiting.append(make_demon())
	waiting.append(make_demon())
	spawned = waiting.size()
	_note("妖王苏醒：先部署小妖，再开启第一波入侵。")

func _base_unit(unit_name: String, glyph: String, race: String, role: String, hp: float, atk: float, attack_range: float, move_speed: float, period: float, color: String, skills: Array, rarity: int, is_hero: bool) -> Dictionary:
	var u = {"id":next_id,"name":unit_name,"glyph":glyph,"race":race,"role":role,"hp":hp,"max_hp":hp,"base_hp":hp,"atk":atk,"range":attack_range,"speed":move_speed,"period":period,"color":color,"skills":skills,"rarity":rarity,"hero":is_hero,"x":0.1,"cd":0.0,"poison":0.0,"poison_time":0.0,"curse":0.0,"silence":0.0,"healblock":0.0,"entry":0.0,"flash":0.0,"revived":false,"temporary":false,"killer":{},"slot":0,"age":0.0,"poison_owner":{}}
	next_id += 1
	return u

func roll_rarity() -> int:
	var weights = [maxf(15.0, 60.0-quality*7.0),25.0,10.0+quality*2.0,4.0+quality*3.0,1.0+quality*2.0]
	var sum_weights = 0.0
	for weight in weights:
		sum_weights += weight
	var value = rng.randf() * sum_weights
	for i in range(5):
		value -= weights[i]
		if value < 0.0:
			return i
	return 4

func make_demon(kind: int = -1, forced_rarity: int = -1) -> Dictionary:
	if kind < 0:
		kind = focus_species if focus_species >= 0 and rng.randf() < 0.65 else rng.randi_range(0, Data.SPECIES.size()-1)
	var sp = Data.SPECIES[kind]
	var rarity = roll_rarity() if forced_rarity < 0 else forced_rarity
	var mult = Data.RARITY_MULT[rarity]
	var abilities: Array = []
	if rarity > 0 or rng.randf() < 0.30:
		abilities.append(sp.skill)
	var extra = 0
	if rarity >= 2 or rng.randf() < 0.08 + skill_bonus:
		extra += 1
	if rarity == 4:
		extra += 1
	var pool = Data.SKILLS.duplicate()
	for skill in abilities:
		pool.erase(skill)
	for i in range(extra):
		if not pool.is_empty() and abilities.size() < 3:
			var idx = rng.randi_range(0, pool.size()-1)
			abilities.append(pool.pop_at(idx))
	var u = _base_unit(sp.name, sp.glyph, sp.race, sp.role, roundf(sp.hp*mult*rng.randf_range(0.90,1.10)), roundf(sp.atk*mult*power*rng.randf_range(0.90,1.10)), sp.range, sp.speed, sp.period, sp.color, abilities, rarity, false)
	return u

func generate(manual: bool = true) -> bool:
	if state not in ["ready", "battle"] or waiting.size() >= MAX_WAITING or qi < spawn_cost:
		return false
	qi -= spawn_cost
	var u = make_demon()
	waiting.append(u)
	spawned += 1
	spawn_timer = spawn_interval
	if manual or u.rarity >= 2:
		_note("新生：%s · %s %s" % [Data.RARITY_NAMES[u.rarity], u.name, " / ".join(u.skills)])
	return true

func deploy(index: int, floor_index: int) -> bool:
	if state not in ["ready", "battle"] or index < 0 or index >= waiting.size() or floor_index < 0 or floor_index >= 9:
		return false
	var floor_data = floors[floor_index]
	if floor_data.allies.size() >= capacity:
		return false
	var u = waiting.pop_at(index)
	u.slot = _free_slot(floor_index)
	u.x = 0.19 + float(u.slot % 3)*0.045
	if floor_index == 3 and u.race == "骨族":
		u.max_hp = roundf(u.base_hp*1.25)
		u.hp = u.max_hp
	u.entry = 0.8 if state == "battle" else 0.0
	floor_data.allies.append(u)
	_note("%s 已部署至 %dF。" % [u.name, floor_index+1])
	return true

func _free_slot(floor_index: int) -> int:
	var used: Array = []
	for u in floors[floor_index].allies:
		used.append(u.slot)
	for i in range(capacity):
		if i not in used:
			return i
	return 0

func recycle(index: int) -> bool:
	if state not in ["ready","battle"] or index < 0 or index >= waiting.size():
		return false
	var u = waiting.pop_at(index)
	var value = 4 + u.rarity*2
	qi = minf(max_qi, qi+value)
	_note("炼化 %s，恢复 %d 妖力。" % [u.name,value])
	return true

func start_wave() -> bool:
	if state != "ready":
		return false
	state = "battle"
	elapsed = 0.0
	wave_kills = 0
	wave_spawned = 0
	schedule.clear()
	# 每批 2~4 名勇者，间隔固定；越后期职业越多。
	var count = 4 + wave
	for i in range(count):
		var kind = rng.randi_range(0, mini(4, 1 + int(wave/2.0)))
		if wave == MAX_WAVES and i == count-1:
			kind = 5
		schedule.append({"at":floorf(float(i)/2.0)*3.8, "kind":kind})
	wave_total = schedule.size()
	_note("第 %d 波开始：%d 名修士入侵。" % [wave,wave_total])
	return true

func _spawn_hero(kind: int) -> void:
	var sp = Data.HEROES[kind]
	var scale = 1.0 + (wave-1)*0.095
	var u = _base_unit(sp.name,sp.glyph,"人族",sp.name,roundf(sp.hp*scale),roundf(sp.atk*scale),sp.range,sp.speed,sp.period,sp.color,[],0,true)
	u.x = 0.94
	u.slot = u.id % 6
	floors[0].heroes.append(u)
	wave_spawned += 1

func step(dt: float) -> void:
	if state != "battle":
		return
	elapsed += dt
	qi = minf(max_qi, qi+regen*dt)
	if auto_spawn:
		spawn_timer = maxf(0.0, spawn_timer-dt)
		if spawn_timer <= 0.0:
			generate(false)
	while not schedule.is_empty() and schedule[0].at <= elapsed:
		var order = schedule.pop_front()
		_spawn_hero(order.kind)
	# 从高层往低层更新，保证刚登塔的勇者不会在同一步再次行动。
	for f in range(8,-1,-1):
		_tick_floor(f,dt)
		if king.hp <= 0.0:
			king.hp = 0.0
			state = "lost"
			_note("妖王陨落，锁妖塔失守。")
			return
	if schedule.is_empty() and enemy_count() == 0:
		_finish_wave()

func enemy_count() -> int:
	var n = 0
	for floor_data in floors:
		n += floor_data.heroes.size()
	return n

func _tick_floor(f: int, dt: float) -> void:
	var fd = floors[f]
	for h in fd.hits.duplicate():
		h.life -= dt
		if h.life <= 0.0:
			fd.hits.erase(h)
	for u in fd.allies.duplicate():
		_tick_unit(u,dt)
	for h in fd.heroes.duplicate():
		_tick_unit(h,dt)
	if f == 8:
		_tick_unit(king,dt)
	_resolve_deaths(f)
	var defenders: Array = fd.allies.duplicate()
	if f == 8 and king.hp > 0.0:
		defenders.append(king)
	for u in defenders:
		if u.hp > 0.0 and u.entry <= 0.0:
			_act_demon(u, fd.heroes, f, dt)
	for h in fd.heroes.duplicate():
		if h.hp > 0.0 and h.entry <= 0.0:
			_act_hero(h,defenders,f,dt)
	_resolve_deaths(f)
	# 勇者突破后保持原生命与诅咒、毒素，转移不回血。
	for h in fd.heroes.duplicate():
		if h.hp > 0.0 and h.x <= 0.055 and f < 8 and fd.allies.is_empty():
			fd.heroes.erase(h)
			h.x = 0.94
			h.entry = 1.0
			floors[f+1].heroes.append(h)
			breakthroughs += 1
			_note("%s 突破 %dF → %dF。" % [h.name,f+1,f+2])
	fd.peak = maxi(fd.peak,fd.heroes.size())

func _tick_unit(u: Dictionary, dt: float) -> void:
	if u.hp <= 0.0:
		return
	u.age += dt
	u.cd = maxf(0.0,u.cd-dt)
	u.entry = maxf(0.0,u.entry-dt)
	u.flash = maxf(0.0,u.flash-dt)
	u.silence = maxf(0.0,u.silence-dt)
	u.healblock = maxf(0.0,u.healblock-dt)
	if u.poison_time > 0.0:
		u.poison_time = maxf(0.0,u.poison_time-dt)
		u.hp -= u.poison*dt
		if u.hp <= 0.0:
			u.killer = u.poison_owner
	else:
		u.poison = 0.0
		u.poison_owner = {}

func _nearest(u: Dictionary, targets: Array, assassin: bool = false) -> Dictionary:
	var best: Dictionary = {}
	var distance = 1000.0
	for t in targets:
		if t.hp <= 0.0 or t.entry > 0.0:
			continue
		var d = absf(t.x-u.x)
		if assassin and t.role in ["丹修","符修"]:
			d -= 0.32
		if d < distance:
			distance = d
			best = t
	return best

func _act_demon(u: Dictionary, heroes: Array, f: int, dt: float) -> void:
	var t = _nearest(u,heroes,u.role == "刺客")
	if t.is_empty():
		if u.role != "核心":
			u.x = move_toward(u.x,0.20 + float(u.slot%3)*0.05,u.speed*dt)
		return
	if absf(t.x-u.x) > u.range:
		if u.role != "核心":
			u.x = move_toward(u.x,t.x,u.speed*dt)
		return
	if u.cd > 0.0:
		return
	u.cd = u.period
	var dmg = u.atk
	if f == 1 and u.race == "鬼族":
		dmg *= 1.2
	if f == 8:
		dmg *= 1.15
	if t.role == "体修" and "破甲" not in u.skills:
		dmg *= 0.65
	_hit(u,t,dmg,f)
	if "蛊毒" in u.skills and t.hp > 0.0:
		t.poison = minf(16.0,t.poison+3.0*(1.35 if f == 2 else 1.0))
		t.poison_time = 12.0
		t.poison_owner = {"id":u.id,"hero":false,"role":u.role}
	if "诅咒" in u.skills:
		t.curse = minf(0.45,t.curse+0.08)
	if "禁疗" in u.skills:
		t.healblock = 5.0
	if "嗜血" in u.skills:
		u.hp = minf(u.max_hp,u.hp+dmg*(0.42 if f == 5 else 0.28))
	if "魅惑" in u.skills and t.hp > 0.0 and rng.randf() < 0.35:
		t.silence = maxf(t.silence,1.2)
		var others = heroes.filter(func(h): return h.id != t.id and h.hp > 0.0)
		var other = _nearest(t,others)
		if not other.is_empty():
			_hit(u,other,t.atk*(1.5 if f == 4 else 1.0),f)

func _act_hero(u: Dictionary, defenders: Array, f: int, dt: float) -> void:
	if u.silence > 0.0:
		return
	var t = _nearest(u,defenders)
	if t.is_empty():
		if f < 8:
			u.x = move_toward(u.x,0.045,u.speed*dt*1.7)
		return
	if absf(t.x-u.x) > u.range:
		u.x = move_toward(u.x,t.x,u.speed*dt)
		return
	if u.cd > 0.0:
		return
	u.cd = u.period
	if u.role == "丹修":
		var heal_target: Dictionary = {}
		var ratio = 0.92
		for h in floors[f].heroes:
			if h.hp > 0.0 and h.healblock <= 0.0 and absf(h.x-u.x) <= 0.50 and h.hp/h.max_hp < ratio:
				ratio = h.hp/h.max_hp
				heal_target = h
		if not heal_target.is_empty():
			heal_target.hp = minf(heal_target.max_hp,heal_target.hp+24.0+wave*2.0)
			heal_target.poison = 0.0
			heal_target.poison_time = 0.0
			heal_target.poison_owner = {}
			heal_target.flash = 0.16
			return
	var dmg = u.atk*(1.0-u.curse)
	# 久战狂暴逐步增加压力，避免无限补兵拖延。
	dmg *= 1.0 + maxf(0.0,elapsed-50.0)*0.012
	_hit(u,t,_defense(t,dmg,f),f)
	if u.role in ["符修","镇塔仙人"]:
		for other in defenders:
			if other.id != t.id and other.hp > 0.0 and absf(other.x-t.x) < 0.22:
				_hit(u,other,_defense(other,dmg*0.58,f),f)

func _defense(t: Dictionary, damage: float, f: int) -> float:
	var result = damage
	if (f == 0 and t.role == "守卫") or f == 7:
		result *= 0.8 if f == 0 else 0.85
	if "护体" in t.skills:
		result *= 0.72
	else:
		for u in floors[f].allies:
			if u.hp > 0.0 and u.entry <= 0.0 and "护体" in u.skills and absf(u.x-t.x) < 0.24:
				result *= 0.83
				break
	return result

func _hit(attacker: Dictionary, target: Dictionary, damage: float, f: int) -> void:
	if target.hp <= 0.0:
		return
	target.hp -= damage
	target.flash = 0.16
	# 仅记录 ID，不建立对象引用环；击杀归属通过全局查找处理。
	if target.hp <= 0.0:
		target.killer = {"id":attacker.id,"hero":attacker.hero,"role":attacker.role}
	var fd = floors[f]
	fd.hits.append({"from":attacker.x,"to":target.x,"from_slot":attacker.slot,"to_slot":target.slot,"from_hero":attacker.hero,"to_hero":target.hero,"color":attacker.color,"life":0.18})
	if fd.hits.size() > 20:
		fd.hits.pop_front()

func _find_ally(id: int) -> Dictionary:
	if king.id == id:
		return king
	for fd in floors:
		for u in fd.allies:
			if u.id == id:
				return u
	return {}

func _resolve_deaths(f: int) -> void:
	var fd = floors[f]
	# 多轮清算，使死亡自爆和聚魂在同一固定步内生效。
	for cycle in range(12):
		var changed = false
		for u in fd.allies.duplicate():
			if u.hp > 0.0:
				continue
			if "不灭" in u.skills and not u.revived and u.killer.get("role", "") != "佛修":
				u.revived = true
				u.hp = u.max_hp*0.50
				u.killer = {}
				_note("%dF %s 触发不灭。" % [f+1,u.name])
				continue
			fd.allies.erase(u)
			changed = true
			if not u.temporary:
				qi = minf(max_qi,qi+2.0)
			for layer in [f,f+1]:
				if layer >= 9:
					continue
				for ally in floors[layer].allies:
					if ally.hp > 0.0 and "聚魂" in ally.skills:
						ally.atk += 3.0 if layer == 6 else 2.0
			if "自爆" in u.skills:
				for h in fd.heroes:
					_hit(u,h,30.0+u.atk*0.75,f)
				_note("%dF %s 自爆。" % [f+1,u.name])
			if "分裂" in u.skills and not u.temporary:
				for i in range(2):
					if fd.allies.size() >= capacity:
						break
					var inherited: Array = ["自爆"] if "自爆" in u.skills else []
					var child = _base_unit("小骨灵","骨","骨族","近战",u.max_hp*0.34,u.atk*0.45,0.10,0.17,1.0,u.color,inherited,0,false)
					child.temporary = true
					child.slot = _free_slot(f)
					child.x = u.x
					fd.allies.append(child)
		for h in fd.heroes.duplicate():
			if h.hp > 0.0:
				continue
			fd.heroes.erase(h)
			changed = true
			kills += 1
			wave_kills += 1
			qi = minf(max_qi,qi+7.0)
			var killer = _find_ally(int(h.killer.get("id",-1)))
			if not killer.is_empty() and "吞魂" in killer.skills:
				killer.atk += 4.0
			_note("%dF 击败 %s，获得妖力。" % [f+1,h.name])
		if not changed:
			break

func _finish_wave() -> void:
	for fd in floors:
		for u in fd.allies.duplicate():
			if u.temporary:
				fd.allies.erase(u)
				continue
			u.hp = minf(u.max_hp,u.hp+u.max_hp*0.35)
			u.x = 0.19 + float(u.slot%3)*0.045
			u.cd = 0.0
			u.entry = 0.0
			# 每波复活次数重置。
			u.revived = false
		fd.hits.clear()
	king.hp = minf(king.max_hp,king.hp+60.0)
	qi = minf(max_qi,qi+35.0)
	if wave >= MAX_WAVES:
		state = "won"
		_note("镇塔仙人已败，九层封印破除！")
		return
	state = "reward"
	upgrades.clear()
	var options = Data.UPGRADES.duplicate()
	if capacity >= 6:
		options = options.filter(func(x): return x.id != "capacity")
	if spawn_interval <= 2.01:
		options = options.filter(func(x): return x.id != "speed")
	if quality >= 5:
		options = options.filter(func(x): return x.id != "quality")
	for i in range(3):
		upgrades.append(options.pop_at(rng.randi_range(0,options.size()-1)))
	_note("第 %d 波胜利，选择一次妖王突破。" % wave)

func choose_upgrade(index: int) -> bool:
	if state != "reward" or index < 0 or index >= upgrades.size():
		return false
	var choice = upgrades[index]
	match choice.id:
		"speed":
			spawn_interval = maxf(2.0,spawn_interval-0.4)
		"quality":
			quality += 1
		"skill":
			skill_bonus = minf(0.85,skill_bonus+0.20)
		"regen":
			regen += 0.7
		"power":
			power *= 1.12
			for u in waiting:
				u.atk *= 1.12
			for fd in floors:
				for u in fd.allies:
					u.atk *= 1.12
		"capacity":
			capacity = mini(6,capacity+1)
		"king":
			king.max_hp += 80.0
			king.hp = minf(king.max_hp,king.hp+120.0)
	wave += 1
	state = "ready"
	spawn_timer = spawn_interval
	upgrades.clear()
	_note("突破：%s。准备第 %d 波。" % [choice.name,wave])
	return true

func _note(message: String) -> void:
	logs.push_front(message)
	if logs.size() > 12:
		logs.pop_back()

func recommendation(u: Dictionary, f: int) -> String:
	var skills = u.skills
	var has_match = (f == 0 and u.role == "守卫") or (f == 1 and u.race == "鬼族") or (f == 2 and "蛊毒" in skills) or (f == 3 and u.race == "骨族") or (f == 4 and "魅惑" in skills) or (f == 5 and "嗜血" in skills) or (f == 6 and "聚魂" in skills) or (f == 7 and u.role == "守卫") or (f == 8 and u.rarity >= 2)
	for h in floors[f].heroes:
		if h.role == "佛修" and "不灭" in skills:
			return "复活受克"
		if h.role == "丹修" and "蛊毒" in skills and "禁疗" not in skills:
			return "剧毒受克"
		if (h.role == "体修" and ("蛊毒" in skills or "破甲" in skills)) or (h.role == "丹修" and ("禁疗" in skills or "魅惑" in skills)) or (h.role == "符修" and (u.role == "刺客" or "魅惑" in skills)):
			return "职业克制"
	return "地形契合" if has_match else ""
