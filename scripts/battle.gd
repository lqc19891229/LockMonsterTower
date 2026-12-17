extends RefCounted
## 独立离散回合模型：UI 不参与随机、伤害或敌人推进。
const Data = preload("res://scripts/game_data.gd")
const Campaign = preload("res://scripts/campaign.gd")
const FLOOR_COUNT = Data.FLOOR_COUNT
const KING_FLOOR = Data.KING_FLOOR
const MAX_BATCHES = 10
const MAX_WAITING = MonsterManager.MAX_WAITING
const MAX_QI = 100
const RECYCLE_VALUE = 4
const BASE_RELOCATION_RATE = 3
const MIN_RELOCATION_RATE = 1
# 保护自定义数值下的无伤/无限治疗僵持；正常战斗直至一方结束。
const MAX_DUEL_CYCLES = 32
const BOSS_KIND = 5

var campaign := Campaign.new()
var manager := MonsterManager.new()
var turn := TurnManager.new()
var skills := SkillExecutor.new()
var enemies: Array[Array] = []
var enemy_plan: Array[Array] = []
var formation_plan: Array[Dictionary] = []
var remains: Array[int] = [0, 0, 0, 0]
var king: MonsterInstance
var qi: int = 30
var regen: int = 8
var spawn_cost: int = 10
var relocation_rate: int = BASE_RELOCATION_RATE
var spawned: int = 0
var kills: int = 0
var entered: int = 0
var breakthroughs: int = 0
var logs: Array[String] = []
var upgrades: Array = []
var outcome: String = ""
# 只在真实回合按需捕获独立快照。预演与普通无演出测试不会产生这些帧。
var replay_frames: Array[Dictionary] = []
var _capture_replay := false
var _replay_stage := ""
var waiting: Array[MonsterInstance]:
	get:
		return manager.get_waiting_monsters()
var round_number: int:
	get:
		return turn.round_number
var can_act: bool:
	get:
		return turn.phase == TurnManager.Phase.PLAYER_ACTION and outcome.is_empty()

func reset(seed_value: int = -1, protector_template: MonsterData = Data.BULL_PROTECTOR, use_campaign: bool = false) -> void:
	campaign.reset(use_campaign)
	manager.reset(Data.CATALOG, seed_value)
	turn.reset()
	enemies = [[], [], [], []]
	_build_enemy_plan()
	remains = [0, 0, 0, 0]
	qi = 30
	regen = 8
	spawn_cost = 10
	relocation_rate = BASE_RELOCATION_RATE
	spawned = 0
	kills = 0
	entered = 0
	breakthroughs = 0
	logs.clear()
	replay_frames.clear()
	_capture_replay = false
	_replay_stage = ""
	upgrades.clear()
	outcome = ""
	var template := MonsterData.new()
	template.monster_id = &"king"
	template.display_name = "妖王"
	template.glyph = "王"
	template.color = Color("e6b67c")
	template.role = &"核心"
	template.max_hp = Campaign.KING_HP[0] if campaign.enabled else 240
	template.attack = Campaign.KING_ATK[0] if campaign.enabled else 24
	king = manager.factory.create(template, manager.allocate_id())
	king.floor_index = KING_FLOOR
	# 保证初始具备攻防选择，再由每回合免费生成补齐候补。
	for id in [&"black_bear", &"tiger", &"spider", &"carp"]:
		if manager.generate(id) != null:
			spawned += 1
	var protector := manager.install_protector(protector_template)
	if protector!=null:
		_note("护法%s入塔。部署后可指挥同层妖怪。" % protector.data.display_name)
	_note("妖王尚在沉眠。发展妖村，供奉灵物，直至破封。" if campaign.enabled else "妖王苏醒。部署小妖，然后点击结算回合。")
	_begin_round()

func _note(message: String) -> void:
	logs.push_front(message)
	if logs.size() > 40:
		logs.pop_back()

func get_enemies(floor_index: int) -> Array[MonsterInstance]:
	var result: Array[MonsterInstance] = []
	if floor_index < 0 or floor_index >= FLOOR_COUNT:
		return result
	for hero in enemies[floor_index]:
		if hero.alive:
			result.append(hero)
	return result

## 只查找存活首领，不缓存对象，预演复制后也能得到正确状态。
func get_boss() -> MonsterInstance:
	for f in range(FLOOR_COUNT):
		for hero in get_enemies(f):
			if hero.data.monster_id == &"boss":
				return hero
	return null

func is_floor_sealed(floor_index: int) -> bool:
	return manager.is_floor_sealed(floor_index)

func _defenders(floor_index: int) -> Array[MonsterInstance]:
	var result: Array[MonsterInstance] = []
	if floor_index == KING_FLOOR:
		if king.alive:
			result.append(king)
	elif not is_floor_sealed(floor_index):
		result = manager.get_floor_monsters(floor_index)
	return result

func _begin_round() -> void:
	turn.set_phase(TurnManager.Phase.ROUND_START)
	for unit in manager.monsters.values():
		skills.reset_round(unit)
	for f in range(FLOOR_COUNT):
		for hero in get_enemies(f):
			skills.reset_round(hero)
	skills.reset_round(king)
	var village_qi := campaign.collect() if campaign.enabled else 0
	qi = mini(MAX_QI, qi + regen + village_qi)
	var free_unit := manager.generate() if not campaign.enabled or campaign.food >= 1 else null
	if free_unit != null:
		if campaign.enabled:
			campaign.food -= 1
		spawned += 1
		_note(("第%d波 · 妖村送来 %s" if campaign.enabled else "第%d回合 · 免费生成 %s") % [round_number, free_unit.data.display_name])
	else:
		_note("候补已满，本回合免费生成跳过。")
	if campaign.enabled:
		if not campaign.ritual:
			_spawn_campaign_batch()
	elif round_number <= MAX_BATCHES:
		_spawn_batch()
	if not campaign.enabled and round_number == MAX_BATCHES-1:
		_note("封塔预兆：镇塔仙人将在下一批登塔，提前加固防线！")
	turn.set_phase(TurnManager.Phase.PLAYER_ACTION)

## 战前规划所有编队；独立 RNG 避免催生、强化改变已公布的勇者阵容。
func _build_enemy_plan() -> void:
	enemy_plan.clear()
	formation_plan.clear()
	var batch_rng := RandomNumberGenerator.new()
	batch_rng.seed = hash(str(manager.factory.rng.seed)+":hero_batches")
	var previous := -1
	for batch in range(1, MAX_BATCHES+1):
		var candidates: Array[int] = []
		match batch:
			1: candidates = [0]
			2: candidates = [1]
			3: candidates = [0,1,2]
			4: candidates = [0,1,2,3]
			5,6,7: candidates = [4,5,6]
			_: candidates = [4,6,7,8,9]
		if candidates.size() > 1:
			candidates.erase(previous)
		var index := candidates[batch_rng.randi_range(0,candidates.size()-1)]
		previous = index
		var formation: Dictionary = Data.HERO_FORMATIONS[index].duplicate(true)
		var kinds: Array[int] = []
		kinds.assign(formation.kinds)
		if batch == MAX_BATCHES:
			kinds.append(BOSS_KIND)
			formation.name = "仙人降临 · " + formation.name
			formation.threat += "；仙人破阵封层"
		formation.kinds = kinds.duplicate()
		enemy_plan.append(kinds)
		formation_plan.append(formation)

## 公告严格来自既定入侵计划。返回副本避免 UI 修改未来批次。
func get_next_batch_info() -> Dictionary:
	if campaign.enabled:
		if campaign.ritual:
			return {}
		return _campaign_batch_info(round_number + 1)
	if round_number >= MAX_BATCHES:
		return {}
	var result: Dictionary = formation_plan[round_number].duplicate(true)
	result["batch"] = round_number+1
	result["names"] = get_next_batch_names()
	return result

func get_next_batch_names() -> Array[String]:
	var result: Array[String] = []
	if campaign.enabled:
		result.assign(get_next_batch_info().get("names",[]))
		return result
	if round_number < MAX_BATCHES:
		for kind in enemy_plan[round_number]:
			result.append(Data.HEROES[kind].name)
	return result

func _spawn_batch() -> void:
	for kind in enemy_plan[round_number-1]:
		spawn_hero(kind)
	_note("第%d批 · %s进入山门。" % [round_number,formation_plan[round_number-1].name])

## 复苏阶决定编队强度；同阶下一波预告固定，供奉后立即重新预告。
func _campaign_batch_info(batch: int) -> Dictionary:
	var pressure := mini(3, campaign.stage + int((batch-1)/5.0))
	var index := (batch-1) % 4 if pressure < 2 else 4 + (batch-1) % 6
	var formation: Dictionary = Data.HERO_FORMATIONS[index].duplicate(true)
	if pressure == 3 and batch % 3 == 0:
		formation.kinds.append(0)
	var names: Array[String] = []
	for kind in formation.kinds:
		names.append(Data.HEROES[kind].name)
	formation["batch"] = batch
	formation["names"] = names
	return formation

func _spawn_campaign_batch() -> void:
	var formation := _campaign_batch_info(round_number)
	for kind in formation.kinds:
		spawn_hero(kind)
	_note("第%d波 · %s进入山门。" % [round_number, formation.name])

func spawn_hero(kind: int) -> MonsterInstance:
	if kind < 0 or kind >= Data.HEROES.size():
		return null
	var info: Dictionary = Data.HEROES[kind]
	var template := MonsterData.new()
	template.monster_id = StringName(info.id)
	template.display_name = info.name
	template.glyph = info.glyph
	template.color = Color(info.color)
	template.role = StringName(info.name)
	template.max_hp = info.hp
	template.attack = info.atk
	if campaign.enabled:
		template.max_hp = roundi(info.hp * (1.0 + campaign.stage*0.1))
		template.attack = maxi(1, roundi(info.atk * (1.0 + campaign.stage*0.05)))
	var hero := manager.factory.create(template, manager.allocate_id(), true)
	hero.floor_index = 0
	enemies[0].append(hero)
	entered += 1
	if kind == BOSS_KIND:
		_note("镇塔仙人降临！将逐层连战并封印战败楼层。")
	return hero

func generate() -> bool:
	if not can_act or qi < spawn_cost or (campaign.enabled and campaign.food < Campaign.RECRUIT_FOOD):
		return false
	var unit := manager.generate()
	if unit == null:
		return false
	qi -= spawn_cost
	if campaign.enabled:
		campaign.food -= Campaign.RECRUIT_FOOD
	spawned += 1
	_note("催生 %s，消耗%d妖力。" % [unit.data.display_name, spawn_cost])
	return true

## 候补初次布防免费；战场中调防或召回按个体容量收费，避免无代价跟随勇者。
func upgrade_village(id: String) -> bool:
	if not can_act or not campaign.upgrade(id):
		return false
	_note("妖村建筑升至%d级。" % campaign.buildings[id])
	return true

func offer_king() -> bool:
	if not can_act:
		return false
	var paid := campaign.offer(qi)
	if paid < 0:
		return false
	qi -= paid
	var old_max := king.data.max_hp
	# 每次替换模板，已记录的战斗快照不会被后续供奉改写。
	king.data = king.data.duplicate()
	king.data.max_hp = Campaign.KING_HP[campaign.stage]
	king.data.attack = Campaign.KING_ATK[campaign.stage]
	king.heal(king.data.max_hp-old_max+20)
	_note("妖王进入%s阶段，天庭警戒提高！" % Campaign.STAGES[campaign.stage])
	return true

func choose_cultivation(id: String) -> bool:
	if not can_act or not campaign.can_choose_path(id):
		return false
	campaign.path = id
	_note("妖王选定修炼方向。")
	return true

func can_invoke() -> bool:
	return can_act and campaign.enabled and campaign.stage >= 1 and not campaign.spell_queued and qi >= Campaign.SPELL_COST

func invoke() -> bool:
	if not can_invoke():
		return false
	qi -= Campaign.SPELL_COST
	campaign.spell_queued = true
	_note("妖王神通已准备，本波交锋开始时发动。")
	return true

func can_start_ritual() -> bool:
	return can_act and campaign.enabled and campaign.stage == 3 and not campaign.ritual and not campaign.path.is_empty()

func start_ritual() -> bool:
	if not can_start_ritual():
		return false
	campaign.ritual = true
	spawn_hero(BOSS_KIND)
	_note("破封仪式开始！击败镇塔仙人与残余敌人方能破封。")
	return true

func _victory_ready() -> bool:
	return (campaign.ritual if campaign.enabled else round_number >= MAX_BATCHES) and enemy_count() == 0

func relocation_cost(unit: MonsterInstance) -> int:
	if unit == null or unit.floor_index < 0:
		return 0
	return unit.data.capacity_cost * relocation_rate

## UI 与实际操作共享校验；失败不改变妖力、位置或阵型。
func deployment_issue(id: int, floor_index: int) -> String:
	if not can_act:
		return "当前不能布防"
	var unit := manager.get_monster(id)
	if unit == null or not unit.alive:
		return "妖怪不可用"
	if floor_index < 0 or floor_index >= KING_FLOOR:
		return "妖王殿禁止布防"
	if is_floor_sealed(floor_index) or is_floor_sealed(unit.floor_index):
		return "永久封印"
	if unit.floor_index == floor_index:
		return "已驻守本层"
	if manager.used_capacity(floor_index) + unit.data.capacity_cost > manager.floor_capacity(floor_index):
		return "容量不足"
	if qi < relocation_cost(unit):
		return "妖力不足"
	return ""

func deploy(id: int, floor_index: int) -> bool:
	if not deployment_issue(id,floor_index).is_empty():
		return false
	var unit := manager.get_monster(id)
	var cost := relocation_cost(unit)
	var moving := unit.floor_index >= 0
	var ok := manager.move_monster(id, floor_index) if moving else manager.deploy_monster(id, floor_index)
	if ok:
		qi -= cost
		skills.on_deployed(unit,_defenders(floor_index))
		_note("%s 调防至%dF，消耗%d妖力。" % [unit.data.display_name, floor_index+1, cost] if moving else "%s 驻守%dF。" % [unit.data.display_name, floor_index+1])
	return ok

func shift(id: int, direction: int) -> bool:
	if not can_act or not manager.shift_monster(id,direction):
		return false
	_note("%s 调整至%s。" % [manager.get_monster(id).data.display_name,"前方" if direction < 0 else "后方"])
	return true

func can_recall(id: int) -> bool:
	var unit := manager.get_monster(id)
	return can_act and unit != null and unit.alive and unit.floor_index >= 0 and not is_floor_sealed(unit.floor_index) and waiting.size() < MAX_WAITING and qi >= relocation_cost(unit)

func recall(id: int) -> bool:
	if not can_recall(id):
		return false
	var unit := manager.get_monster(id)
	var cost := relocation_cost(unit)
	if not manager.recall_monster(id):
		return false
	qi -= cost
	_note("%s 召回候补，消耗%d妖力。" % [unit.data.display_name,cost])
	return true

func recycle(id: int) -> bool:
	if not can_act or not manager.recycle_monster(id):
		return false
	qi = mini(MAX_QI, qi + RECYCLE_VALUE)
	_note("炼化候补妖怪，恢复%d妖力。" % RECYCLE_VALUE)
	return true

func _copy_units(units: Array[MonsterInstance]) -> Array[MonsterInstance]:
	var result: Array[MonsterInstance] = []
	for unit in units:
		result.append(unit.copy_state())
	return result

## 快照是展示层数据，绝不参与战斗计算。每帧为该事件完成后的真实状态。
func _record_replay(message: String, kind: String = "stage", actor: MonsterInstance = null, target: MonsterInstance = null, hp_loss: int = 0, shield_loss: int = 0) -> void:
	if not _capture_replay:
		return
	var floor_views: Array[Dictionary] = []
	for f in range(FLOOR_COUNT):
		floor_views.append({"defenders":_copy_units(_defenders(f)), "heroes":_copy_units(get_enemies(f)),
			"used":manager.used_capacity(f), "remains":remains[f], "sealed":is_floor_sealed(f),
			"upgrade":manager.floor_upgrade_state(f)})
	replay_frames.append({"round":round_number, "stage":_replay_stage, "message":message, "kind":kind,
		"actor":actor.instance_id if actor != null else -1, "target":target.instance_id if target != null else -1,
		"hp_loss":hp_loss, "shield_loss":shield_loss, "target_dead":target != null and not target.alive,
		"floors":floor_views, "waiting":_copy_units(waiting), "king":king.copy_state(), "qi":qi,
		"kills":kills, "breakthroughs":breakthroughs, "sealed_floors":manager.sealed_floors.duplicate(),
		"campaign":campaign.snapshot(),
		"protector":manager.get_protector().copy_state() if manager.get_protector()!=null else null})

func _stage_replay(stage: String, message: String) -> void:
	_replay_stage = stage
	_record_replay(message)

func resolve_round(capture_replay: bool = false) -> bool:
	if not can_act:
		return false
	replay_frames.clear()
	_capture_replay = capture_replay
	_stage_replay("布阵结束", "阵型锁定，开始本回合战斗。")
	_resolve_current_round()
	_stage_replay("结算完成", "妖王陨落。" if not king.alive else "本回合战斗结束。")
	_capture_replay = false
	if not outcome.is_empty():
		return true
	if _victory_ready():
		_finish("won")
	elif (campaign.enabled and round_number % 3 == 0 and not campaign.ritual) or (not campaign.enabled and round_number in [3, 6, 9]):
		if campaign.enabled:
			campaign.relic += 1
			_note("守塔里程碑：获得破封灵物×1。")
		_prepare_rewards()
	else:
		_next_round()
	return true

## 每次交锋共享原有的本命技能路径，避免首领阶段另写数值逻辑。
func _start_floor_skills(f: int) -> void:
	for unit in _defenders(f):
		skills.on_round_start(unit, _defenders(f))
		if skills.has_event(unit,"clash_start"):
			_record_replay("%dF %s发动回合技能。" % [f+1, unit.data.display_name], "skill", unit)

## 每个大回合只执行一次护法光环与专属阵印；首领的追加交锋不会重复触发。
func _start_protector_effects() -> void:
	for f in range(KING_FLOOR):
		for unit in _defenders(f):
			for result in skills.dispatch("round_start",unit,{},_defenders(f)):
				_record_replay("%dF %s：%s。" % [f+1,skills.catalog.description(result.skill).get_slice("：",0),result.target.data.display_name],"skill",result.owner,result.target)
	for f in range(KING_FLOOR):
		var level := manager.path_level(f,"bull_wall")
		var allies := _defenders(f)
		if level>0 and not allies.is_empty():
			var front: MonsterInstance=allies.front()
			var granted := skills.grant_armor(front,4*level,24,allies)
			if granted>0:
				_record_replay("%dF 玄牛铁壁阵：%s护甲+%d。" % [f+1,front.data.display_name,granted],"skill",null,front)

func _first_strike_on_floor(f: int, local_only: bool = false) -> void:
	for unit in _defenders(f):
		if unit.alive and bool(skills.trait_value(unit,"initiative",false)):
			# 首领的追加交锋只作用于决战楼层，不追加跨层支援。
			if not local_only or not get_enemies(f).is_empty():
				_act_defender(unit,f)

func _exchange_floor(f: int, show_stages: bool = true) -> void:
	if show_stages and not get_enemies(f).is_empty() and not _defenders(f).is_empty():
		_stage_replay("%dF 勇者先攻" % (f+1), "勇者向前排发动攻击。")
	for hero in get_enemies(f):
		if hero.alive:
			_act_hero(hero, f)
	if show_stages and not get_enemies(f).is_empty() and not _defenders(f).is_empty():
		_stage_replay("%dF 妖怪反击" % (f+1), "存活妖怪依次反击。")
	for unit in _defenders(f):
		if unit.alive and not bool(skills.trait_value(unit,"initiative",false)):
			_act_defender(unit, f)

func _resolve_floor_effects(f: int) -> void:
	for hero in get_enemies(f):
		var stacks := int(hero.statuses.get("poison", 0))
		if stacks > 0:
			var owner := manager.get_monster(int(hero.statuses.get("poison_owner", -1)))
			var old_hp := hero.current_hp
			_raw_damage(owner, hero, stacks, f, true)
			hero.statuses["poison"] = maxi(0, stacks-1)
			_note("%dF %s受到%d毒素伤害。" % [f+1, hero.data.display_name, stacks])
			_record_replay("%dF %s毒发。" % [f+1,hero.data.display_name],"poison",null,hero,old_hp-hero.current_hp)
	if f < KING_FLOOR and not is_floor_sealed(f):
		for unit in _defenders(f):
			var result := skills.resolve_round_end(unit, manager, remains[f])
			var revived: MonsterInstance = result.get("revived")
			if revived != null:
				remains[f] = int(result.remains)
				_note("%dF %s复生%s。" % [f+1,unit.data.display_name,revived.data.display_name])
				_record_replay("%dF %s复生%s。" % [f+1,unit.data.display_name,revived.data.display_name],"skill",unit,revived)

## 首领连战只作用于所在楼层，每次交锋均触发技能，其他楼层仍只交锋一次。
func _boss_floor_clash(f: int) -> void:
	var boss := get_boss()
	# 疾袭巡天可能在相邻层提前杀掉首领；此时该层保持一次常规交锋。
	if boss == null or boss.floor_index != f:
		_first_strike_on_floor(f)
		_exchange_floor(f)
		_resolve_floor_effects(f)
		return
	_note("%dF 镇塔仙人开启破阵连战。" % (f+1))
	if _defenders(f).is_empty():
		_stage_replay("%dF 破阵" % (f+1), "本层无人驻守，仙人即将封印。")
		_resolve_floor_effects(f)
		return
	for cycle in range(1, MAX_DUEL_CYCLES+1):
		_stage_replay("%dF 仙人决战 · %d" % [f+1,cycle], "连战期间只结算本层，护体、治疗、疾袭、反击与效果依次触发。")
		# 第一次交锋已经在全塔阶段触发回合开始技能。
		if cycle > 1:
			_start_floor_skills(f)
		_first_strike_on_floor(f,true)
		_exchange_floor(f,false)
		_resolve_floor_effects(f)
		if not boss.alive:
			_note("镇塔仙人被击败，连战结束。")
			_stage_replay("仙人败退", "首领已被击败；残余勇者仍须清除。")
			return
		if _defenders(f).is_empty():
			_stage_replay("%dF 防线告破" % (f+1), "镇塔仙人将封印该层并向上推进。")
			return
	_stage_replay("%dF 连战暂歇" % (f+1), "达到%s次交锋保护上限，双方便在这里留到下一回合。" % MAX_DUEL_CYCLES)
	_note("%dF 连战达到保护上限；首领未突破，不封印。" % (f+1))

## 真实战斗和预演共用同一条结算路径；不负责新回合生成或奖励抽取。
func _campaign_blessings() -> void:
	if not campaign.enabled:
		return
	for f in range(KING_FLOOR):
		var allies := _defenders(f)
		if allies.is_empty():
			continue
		var front: MonsterInstance = allies.front()
		if campaign.path == "body":
			skills.grant_armor(front, 2*campaign.stage, 24, allies)
		if campaign.path == "soul" and f == Data.SOUL_FLOOR:
			front.heal(4*campaign.stage)
		if campaign.spell_queued:
			skills.grant_armor(front, 6+2*campaign.stage, 24, allies)
	if campaign.path == "magic":
		for hero in get_enemies(0):
			_raw_damage(king, hero, 2*campaign.stage, 0, true)
			_record_replay("通天妖术：山门敌人受创。", "skill", king, hero)
	if campaign.spell_queued:
		king.heal(12+8*campaign.stage)
		campaign.spell_queued = false
		_stage_replay("妖王神通", "护佑各层前排并恢复妖王生命。")

func _resolve_current_round() -> void:
	turn.set_phase(TurnManager.Phase.COMBAT)
	_campaign_blessings()
	var boss := get_boss()
	var boss_floor := boss.floor_index if boss != null and boss.floor_index < KING_FLOOR else -1
	_stage_replay("护体与治疗", "回合开始技能触发。")
	for f in range(KING_FLOOR):
		_start_floor_skills(f)
	_start_protector_effects()
	_stage_replay("疾袭", "普通楼层的疾袭妖怪先行动。")
	for f in range(KING_FLOOR):
		if f != boss_floor:
			_first_strike_on_floor(f)
	for f in range(KING_FLOOR):
		if f == boss_floor:
			turn.set_phase(TurnManager.Phase.BOSS_DUEL)
			_boss_floor_clash(f)
			turn.set_phase(TurnManager.Phase.COMBAT)
		else:
			_exchange_floor(f)
	turn.set_phase(TurnManager.Phase.EFFECT_RESOLUTION)
	_stage_replay("效果结算", "处理普通楼层毒素伤害与聚骨重生。")
	for f in range(FLOOR_COUNT):
		if f != boss_floor:
			_resolve_floor_effects(f)
	turn.set_phase(TurnManager.Phase.ENEMY_ADVANCE)
	_stage_replay("勇者推进", "存活勇者逐层上行；仙人只能在击空守军后突破。")
	var before_seals := manager.sealed_floors.duplicate()
	_advance_enemies()
	_record_replay("楼层推进完毕。","advance")
	for f in range(KING_FLOOR):
		if not before_seals[f] and is_floor_sealed(f):
			_stage_replay("%dF 镇塔封印" % (f+1), "该层永久失去布防能力，残余勇者仍可通过。")
	turn.set_phase(TurnManager.Phase.CORE_DUEL)
	_king_gate_clash()
	if not king.alive:
		_finish("lost")
		return
	turn.set_phase(TurnManager.Phase.ROUND_END)
	turn.round_ended.emit(round_number)

## 计算本回合预计结局。仅复制局内状态，模板只读共享，绝不生成新单位、推进 RNG 或抽取奖励。
func preview_round() -> Dictionary:
	if not can_act:
		return {}
	var simulation = get_script().new()
	simulation.skills.catalog = skills.catalog
	simulation.manager.protector_id = manager.protector_id
	simulation.manager.floor_paths.assign(manager.floor_paths)
	simulation.manager.floor_levels.assign(manager.floor_levels)
	simulation.manager.sealed_floors.assign(manager.sealed_floors)
	simulation.manager.next_id = manager.next_id
	simulation.manager.factory.database = manager.factory.database
	simulation.turn.round_number = turn.round_number
	simulation.turn.set_phase(TurnManager.Phase.PLAYER_ACTION)
	simulation.qi = qi
	simulation.campaign = campaign.copy_state()
	simulation.kills = kills
	simulation.entered = entered
	simulation.breakthroughs = breakthroughs
	simulation.remains.assign(remains)
	var floors: Array[Array] = [[], [], [], []]
	simulation.enemies = floors
	simulation.king = king.copy_state()
	var tracked: Dictionary[int, MonsterInstance] = {}
	tracked[king.instance_id] = simulation.king
	for unit in manager.monsters.values():
		var copy: MonsterInstance = unit.copy_state()
		simulation.manager.monsters[copy.instance_id] = copy
		tracked[copy.instance_id] = copy
	for f in range(FLOOR_COUNT):
		for hero in get_enemies(f):
			var copy: MonsterInstance = hero.copy_state()
			simulation.enemies[f].append(copy)
			tracked[copy.instance_id] = copy
	simulation._resolve_current_round()
	if simulation.outcome.is_empty() and simulation._victory_ready():
		simulation.outcome = "won"
	var results: Dictionary = {}
	for id in tracked:
		var unit := tracked[id]
		results[id] = {"hp":unit.current_hp,"armor":unit.armor,"alive":unit.alive,"floor":unit.floor_index,"attack":unit.attack,"fury":simulation.skills.armor_attack_bonus(unit)}
	var revived: Array[int] = []
	for unit in manager.monsters.values():
		if not unit.alive and tracked[unit.instance_id].alive:
			revived.append(unit.instance_id)
	return {"units":results,"king_hp":simulation.king.current_hp,"outcome":simulation.outcome,"kills":simulation.kills-kills,"revived":revived,"sealed_floors":simulation.manager.sealed_floors.duplicate(),
		"floor_paths":simulation.manager.floor_paths.duplicate(),"floor_levels":simulation.manager.floor_levels.duplicate()}

## 阵印是楼层效果，不写入个体基础攻击或永久攻击成长；巡天支援使用驻守层倍率。
func effective_attack(unit: MonsterInstance) -> int:
	if unit.is_hero or unit==king:
		return unit.attack
	return unit.attack + manager.path_level(unit.floor_index,"attack")*2 + skills.armor_attack_bonus(unit) + (campaign.stage if campaign.enabled and campaign.path == "blood" and unit.floor_index >= 0 else 0)

func _act_defender(unit: MonsterInstance, f: int) -> void:
	var targets := get_enemies(f)
	var target_floor := f
	var attacks := unit.data.attack_count
	# 巡天只在本层无敌时支援相邻楼层；不改变驻守位置。
	if targets.is_empty() and bool(skills.trait_value(unit,"patrol",false)):
		for neighbor in [f+1, f-1]:
			if neighbor >= 0 and neighbor < FLOOR_COUNT and not is_floor_sealed(neighbor) and not get_enemies(neighbor).is_empty():
				target_floor = neighbor
				targets = get_enemies(neighbor)
				attacks = 1
				_note("%s巡天支援%dF。" % [unit.data.display_name,neighbor+1])
				break
	for i in range(attacks):
		targets = get_enemies(target_floor)
		var target := skills.pick_target(unit, targets)
		if target == null:
			break
		var damage := roundi(unit.attack * 1.15) if unit == king else effective_attack(unit)
		skills.consume_armor_attack_bonus(unit,_defenders(unit.floor_index),target)
		_direct_attack(unit, target, damage, target_floor, true, true)

func _act_hero(hero: MonsterInstance, f: int) -> void:
	var defenders := _defenders(f)
	if defenders.is_empty():
		return
	if hero.data.role == &"丹修":
		for ally in get_enemies(f):
			if ally.current_hp < ally.data.max_hp or int(ally.statuses.get("poison", 0)) > 0:
				ally.heal(8)
				ally.statuses["poison"] = 0
				_note("%dF 丹修治疗并净化%s。" % [f+1, ally.data.display_name])
				_record_replay("%dF 丹修治疗并净化%s。" % [f+1,ally.data.display_name],"skill",hero,ally)
				return
	if hero.data.role in [&"符修", &"镇塔仙人"]:
		for target in defenders:
			if target.alive:
				_direct_attack(hero, target, hero.attack, f, false)
	else:
		_direct_attack(hero, defenders.front(), hero.attack, f)

func _direct_attack(attacker: MonsterInstance, target: MonsterInstance, amount: int, f: int, allow_guard: bool = true, apply_hit_skill: bool = false) -> void:
	if not target.alive:
		return
	var old_hp := target.current_hp
	var guarded := ""
	# 单体攻击可由黑熊分担，群体攻击不能重复分摊。
	if allow_guard and not target.is_hero and target != king:
		for guard in _defenders(f):
			if guard != target and float(skills.trait_value(guard,"guard_fraction",0.0))>0.0:
				var share := ceili(amount*clampf(float(skills.trait_value(guard,"guard_fraction",0.0)),0.0,1.0))
				_raw_damage(attacker, guard, share, f)
				guarded = "（%s分担）" % guard.data.display_name
				amount -= share
				break
	var absorbed := _raw_damage(attacker, target, amount, f)
	if apply_hit_skill:
		skills.on_hit(attacker,target,f,_defenders(attacker.floor_index))
	_record_replay("%dF %s → %s%s" % [f+1,attacker.data.display_name,target.data.display_name,guarded],
		"attack",attacker,target,old_hp-target.current_hp,absorbed)

func _raw_damage(attacker: MonsterInstance, target: MonsterInstance, amount: int, f: int, poison: bool = false) -> int:
	if not target.alive or amount <= 0:
		return 0
	var absorbed := 0
	if not poison:
		if target.data.role == &"体修":
			amount = ceili(amount * 0.75)
		if f == Data.GUARD_FLOOR and target.data.role == &"坦克":
			amount = ceili(amount * 0.8)
		# 铁壁阵仅保护当前存活前排。先处理原有百分比减伤，再处理阵印，最后扣护甲。
		if not target.is_hero and target!=king and target.floor_index==f:
			var guard_level := manager.path_level(f,"guard")
			if guard_level>0:
				var formation := _defenders(f)
				if not formation.is_empty() and formation.front()==target:
					amount = maxi(1,amount-guard_level*2)
		absorbed = mini(target.armor, amount)
		target.armor -= absorbed
		skills.on_armor_absorbed(target,absorbed,target.armor==0,get_enemies(f) if target.is_hero else _defenders(f),attacker)
		amount -= absorbed
	if amount <= 0:
		return absorbed
	target.last_attacker_id = attacker.instance_id if attacker != null else -1
	target.last_attacker_role = attacker.data.role if attacker != null else &""
	target.current_hp = maxi(0, target.current_hp - amount)
	if not target.alive and not target.death_processed:
		target.death_processed = true
		if target.is_hero:
			kills += 1
			campaign.on_kill(target.data.monster_id in [&"body", &"monk", &"boss"])
			qi = mini(MAX_QI, qi+4)
			if attacker != null:
				skills.on_kill(attacker,target,_defenders(attacker.floor_index))
			_note("%dF 击败%s，妖力+4。" % [f+1, target.data.display_name])
		elif target != king:
			if not target.revival_used:
				remains[f] += 1
			_note("%dF %s阵亡。" % [f+1, target.data.display_name])
			manager.roster_changed.emit()
	return absorbed

func _advance_enemies() -> Array[MonsterInstance]:
	var arrivals: Array[MonsterInstance] = []
	# 倒序推进：本回合移入上一层的勇者不会再次处理。
	for f in range(KING_FLOOR, -1, -1):
		var survivors := get_enemies(f)
		enemies[f] = []
		for hero in survivors:
			var is_boss := hero.data.monster_id == &"boss"
			if f == KING_FLOOR:
				enemies[f].append(hero)
			elif is_boss and not _defenders(f).is_empty():
				# 连战保护上限后仍有守军时，首领不得绕过。
				enemies[f].append(hero)
			elif not is_boss and hero.statuses.get("rooted", false):
				hero.statuses["rooted"] = false
				enemies[f].append(hero)
			else:
				if is_boss:
					hero.statuses["rooted"] = false
					if manager.seal_floor(f):
						_note("%dF 被镇塔仙人封印，本局禁止再次布防。" % (f+1))
				hero.floor_index = f+1
				enemies[f+1].append(hero)
				if f+1 == KING_FLOOR:
					breakthroughs += 1
					arrivals.append(hero)
	return arrivals

## 妖王殿为独立终局：所有在4F的勇者同一批连续攻击，然后妖王震波扫击所有存活者。
## 比照旧迎击规则，丹修等在妖王殿也直接攻击，不施放普通楼层的支援技能。
func _king_gate_clash() -> void:
	if get_enemies(KING_FLOOR).is_empty() or not king.alive:
		return
	_note("妖王殿开启连续迎击！")
	for cycle in range(1, MAX_DUEL_CYCLES+1):
		_stage_replay("妖王迎敌 · %d" % cycle, "勇者轮番攻击，妖王存活则发动全体震波。")
		for hero in get_enemies(KING_FLOOR):
			if not king.alive:
				break
			if hero.alive:
				_direct_attack(hero,king,hero.attack,KING_FLOOR)
		if not king.alive:
			return
		for hero in get_enemies(KING_FLOOR):
			if hero.alive:
				_direct_attack(king,hero,roundi(king.attack*1.15),KING_FLOOR)
		if get_enemies(KING_FLOOR).is_empty():
			_note("妖王击退本次闯入者。")
			_stage_replay("妖王守关成功", "殿内勇者全部被击败。")
			return
	_stage_replay("妖王殿暂歇", "达到连战保护上限，幸存勇者留至下一回合。")
	_note("妖王殿达到连战保护上限。")

func enemy_count() -> int:
	var count := 0
	for f in range(FLOOR_COUNT):
		count += get_enemies(f).size()
	return count

func _next_round() -> void:
	turn.next_round()
	_begin_round()

func _prepare_rewards() -> void:
	upgrades.clear()
	var pool := Data.UPGRADES.duplicate()
	pool = pool.filter(func(item): return (item.id != "summon" or spawn_cost > 4) and (item.id != "transport" or relocation_rate > MIN_RELOCATION_RATE))
	for i in range(mini(3, pool.size())):
		upgrades.append(pool.pop_at(manager.factory.rng.randi_range(0, pool.size()-1)))
	turn.set_phase(TurnManager.Phase.REWARD)

## 一次奖励只可投资一层一次，或领取一项妖王支援。禁止战斗时选择。
func get_floor_upgrade_options() -> Array:
	var options := Data.FLOOR_UPGRADES.duplicate(true)
	if manager.has_protector(&"bull_king"):
		options.append(Data.BULL_FLOOR_UPGRADE.duplicate(true))
	return options

func can_choose_floor_upgrade(floor_index: int, path: String) -> bool:
	return turn.phase==TurnManager.Phase.REWARD and outcome.is_empty() and manager.can_specialize_floor(floor_index,path)

func choose_floor_upgrade(floor_index: int, path: String) -> bool:
	if not can_choose_floor_upgrade(floor_index,path) or not manager.specialize_floor(floor_index,path):
		return false
	_note("强化：%dF %s升至%d阶（%s）。" % [floor_index+1,Data.floor_specialization_name(path),manager.get_floor_level(floor_index),Data.floor_specialization_effect(path,manager.get_floor_level(floor_index))])
	upgrades.clear()
	_next_round()
	return true

func choose_upgrade(index: int) -> bool:
	if turn.phase != TurnManager.Phase.REWARD or index < 0 or index >= upgrades.size():
		return false
	var choice: Dictionary = upgrades[index]
	match choice.id:
		"regen": regen += 4
		"king": king.heal(60)
		"summon": spawn_cost = maxi(4, spawn_cost-2)
		"transport": relocation_rate = maxi(MIN_RELOCATION_RATE,relocation_rate-1)
		_: return false
	_note("强化：%s。" % choice.name)
	upgrades.clear()
	_next_round()
	return true

func _finish(result: String) -> void:
	outcome = result
	turn.set_phase(TurnManager.Phase.FINISHED)
	_note("妖王陨落。" if result == "lost" else ("破封仪式完成，妖王重获自由！" if campaign.enabled else "十批勇者全部击败，四层封印破除！"))
