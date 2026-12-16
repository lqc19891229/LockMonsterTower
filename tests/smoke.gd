extends SceneTree
## godot --headless --path . --script res://tests/smoke.gd
const Battle = preload("res://scripts/battle.gd")
const Data = preload("res://scripts/game_data.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	_test_templates()
	_test_roster()
	_test_relocation()
	_test_formations()
	_test_floor_specialization()
	_test_bull_protector()
	_test_rounds()
	_test_skills()
	_test_keyword_system()
	_test_formation_and_initiative()
	_test_gate_and_prediction()
	_test_boss_duel()
	_test_outcomes()
	print("Smoke checks complete. Total: %d Failures: %d" % [checks, failures])
	quit(1 if failures>0 else 0)

func check(condition: bool, description: String) -> void:
	checks += 1
	if condition:
		print("PASS: ",description)
	else:
		push_error("FAIL: "+description)
		failures += 1

func fresh(seed_value: int = 42) -> RefCounted:
	var battle = Battle.new()
	battle.reset(seed_value)
	return battle

func clear_setup(b) -> void:
	b.manager.monsters.clear()
	for f in range(4):
		b.enemies[f].clear()
		b.remains[f] = 0

func demon(b, id: StringName, f: int) -> MonsterInstance:
	var u: MonsterInstance = b.manager.generate(id)
	if u == null or not b.deploy(u.instance_id,f):
		push_error("Test setup failed for "+String(id))
		failures += 1
	return u

func hero(b, kind: int, f: int) -> MonsterInstance:
	var h: MonsterInstance = b.spawn_hero(kind)
	if f!=0:
		b.enemies[0].erase(h)
		b.enemies[f].append(h)
		h.floor_index = f
	return h

func _test_templates() -> void:
	var database: MonsterDatabase = Data.CATALOG
	check(database.entries.size()==6,"six explicit resource templates")
	var ids: Dictionary = {}
	for template in database.entries:
		ids[template.monster_id] = true
		check(template.max_hp>0 and template.attack>0 and not template.skills.is_empty(),"valid template: "+template.display_name)
	check(ids.size()==6,"all template IDs unique")
	var b = fresh()
	var a: MonsterInstance = b.manager.factory.create(database.find(&"black_bear"),900)
	var c: MonsterInstance = b.manager.factory.create(database.find(&"black_bear"),901)
	check(a.current_hp==80 and c.current_hp==80 and a.attack==8 and c.attack==8,"fixed stats, no individual variance")
	a.current_hp=3
	a.attack_bonus=50
	check(c.current_hp==80 and c.attack==8 and a.data.max_hp==80,"runtime state independent of shared template")
	var names: Array[String] = []
	var other: Array[String] = []
	var b2 = fresh(42)
	for i in range(20):
		names.append(String(b.manager.factory.random_template().monster_id))
		other.append(String(b2.manager.factory.random_template().monster_id))
	check(names==other,"seeded template selection deterministic")
	check(not ("rarity" in a) and not ("rarity" in a.data),"no quality fields in runtime or template")

func _test_roster() -> void:
	var b = fresh()
	check(b.can_act and b.round_number==1 and b.waiting.size()==6 and b.enemy_count()==1,"round 1 has initial roster plus free generation and enemy")
	var first: MonsterInstance = b.waiting[0]
	var second: MonsterInstance = b.waiting[1]
	var third: MonsterInstance = b.waiting[2]
	check(not b.deploy(first.instance_id,3) and not b.deploy(first.instance_id,-1) and first.floor_index==-1,"forbid invalid and king floors")
	check(b.deploy(first.instance_id,0) and b.deploy(second.instance_id,0),"first floor accepts two 2-capacity units")
	check(b.manager.used_capacity(0)==4,"capacity is weighted, not number of units")
	check(not b.deploy(third.instance_id,0) and third.floor_index==-1,"full floor rejected atomically")
	check(b.deploy(third.instance_id,1),"deploy to second floor")
	check(not b.deploy(third.instance_id,0) and third.floor_index==1,"cannot move to full floor")
	check(b.deploy(second.instance_id,2) and b.manager.used_capacity(0)==2,"move retains instance and frees capacity")
	check(b.recall(second.instance_id) and second.floor_index==-1,"recall to waiting")
	var qi_before: int = b.qi
	check(b.generate() and b.qi==qi_before-b.spawn_cost,"paid generation consumes exact cost")
	var new_unit: MonsterInstance = b.waiting.back()
	check(b.recycle(new_unit.instance_id) and b.manager.get_monster(new_unit.instance_id)==null,"recycle removes candidate")
	check(not b.recycle(first.instance_id),"cannot recycle deployed unit")
	b.qi=100
	while b.waiting.size()<Battle.MAX_WAITING:
		b.generate()
	qi_before=b.qi
	check(not b.generate() and b.qi==qi_before,"full waiting pool does not consume energy")
	check(not b.recall(first.instance_id) and first.floor_index==0,"full waiting pool rejects recall")
	b.turn.set_phase(TurnManager.Phase.COMBAT)
	check(not b.generate() and not b.deploy(first.instance_id,2) and not b.recall(first.instance_id),"combat phase blocks player mutations")

func _test_relocation() -> void:
	var b = fresh()
	clear_setup(b)
	var bear: MonsterInstance = b.manager.generate(&"black_bear")
	var spider: MonsterInstance = b.manager.generate(&"spider")
	b.qi=0
	check(b.deploy(bear.instance_id,0) and b.deploy(spider.instance_id,0) and b.qi==0,"initial placement is free even with zero qi")
	check(b.relocation_cost(bear)==6 and b.relocation_cost(spider)==3,"relocation is priced by capacity")
	check(b.deployment_issue(bear.instance_id,1)=="妖力不足" and not b.deploy(bear.instance_id,1) and b.qi==0 and bear.floor_index==0,"unaffordable movement is atomic")
	check(not b.can_recall(bear.instance_id) and not b.recall(bear.instance_id) and bear.floor_index==0,"recall cannot bypass cross-floor cost")
	check(b.shift(spider.instance_id,-1) and b.qi==0,"same-floor rearrangement is free")
	b.qi=6
	check(b.deploy(bear.instance_id,1) and b.qi==0 and bear.floor_index==1,"affordable movement spends exact cost")
	check(not b.deploy(bear.instance_id,1) and b.qi==0,"same-floor deploy cannot consume qi")
	b.qi=6
	check(b.can_recall(bear.instance_id) and b.recall(bear.instance_id) and b.qi==0,"recall spends the same capacity-based cost")
	check(b.deploy(bear.instance_id,2) and b.qi==0 and bear.armor==10,"recalled unit redeploys for free without repeated on-deploy bonus")
	b.qi=10
	var blocker:=demon(b,&"tiger",0)
	var blocker2:=demon(b,&"black_bear",1)
	demon(b,&"tiger",1)
	check(not b.deploy(bear.instance_id,1) and b.qi==10 and bear.floor_index==2,"full destination does not charge qi")
	check(not b.deploy(blocker.instance_id,3) and b.qi==10,"king floor does not charge qi")
	check(not b.deploy(blocker2.instance_id,-1) and b.qi==10,"invalid destination does not charge qi")
	b.turn.set_phase(TurnManager.Phase.REWARD)
	b.upgrades.assign([{"id":"transport","name":"缩地阵"}])
	check(b.choose_upgrade(0) and b.relocation_rate==2 and b.relocation_cost(bear)==4,"transport reward reduces price per capacity point")
	b.relocation_rate=1
	b._prepare_rewards()
	var capped := true
	for option in b.upgrades:
		if option.id=="transport":
			capped=false
	check(capped,"capped transport upgrade is filtered")
	b.reset(42)
	check(b.relocation_rate==3,"new run restores relocation price")

func _test_formations() -> void:
	var b = fresh(42)
	var same = fresh(42)
	check(b.enemy_plan==same.enemy_plan and b.formation_plan==same.formation_plan,"formations deterministic by seed")
	var valid := true
	var distinct := true
	for i in range(Battle.MAX_BATCHES):
		var kinds: Array = b.enemy_plan[i]
		var formation: Dictionary = b.formation_plan[i]
		var expected_count := 1 if i<4 else (3 if i==9 else 2)
		if kinds.size()!=expected_count or kinds!=formation.kinds or formation.threat.is_empty():
			valid=false
		if i>0 and formation.name==b.formation_plan[i-1].name:
			distinct=false
		if (Battle.BOSS_KIND in kinds)!=(i==9):
			valid=false
	check(valid and b.enemy_plan.back().back()==Battle.BOSS_KIND,"wave counts and final boss preserved with named squads")
	check(distinct,"consecutive waves do not repeat the same formation")
	var forecast: Dictionary = b.get_next_batch_info()
	check(forecast.batch==2 and forecast.names==b.get_next_batch_names(),"forecast exposes batch number and exact ordered names")
	forecast.kinds.clear()
	forecast.names.clear()
	check(not b.get_next_batch_info().kinds.is_empty() and not b.get_next_batch_names().is_empty(),"forecast is a defensive copy")
	var before: Array = b.enemy_plan.duplicate(true)
	b.generate()
	check(b.enemy_plan==before,"summoning cannot reroll formations")
	for i in range(1,Battle.MAX_BATCHES):
		b.enemies[0].clear()
		b.turn.round_number=i
		var announcement: Dictionary=b.get_next_batch_info()
		b.turn.round_number=i+1
		b._spawn_batch()
		var actual: Array[String]=[]
		for h in b.get_enemies(0):
			actual.append(h.data.display_name)
		check(actual==announcement.names,"batch %d spawn follows announced front-to-back order" % (i+1))
	check(b.get_next_batch_info().is_empty(),"no forecast after last batch")

func _test_floor_specialization() -> void:
	var b = fresh()
	clear_setup(b)
	check(not b.choose_floor_upgrade(0,"capacity") and b.manager.floor_capacity(0)==4,"floor upgrade unavailable outside reward phase")
	b._prepare_rewards()
	check(not b.choose_floor_upgrade(-1,"capacity") and not b.choose_floor_upgrade(3,"capacity") and not b.choose_floor_upgrade(0,"invalid"),"invalid floor/path cannot spend reward")
	check(b.turn.phase==TurnManager.Phase.REWARD,"invalid choice keeps reward open")
	check(b.choose_floor_upgrade(0,"capacity") and b.round_number==2 and b.manager.floor_capacity(0)==5,"capacity path affects selected floor and advances once")
	check(b.manager.floor_capacity(1)==4 and b.manager.floor_capacity(2)==4 and b.manager.floor_capacity(3)==0,"other floor capacities untouched")
	check(not b.choose_floor_upgrade(1,"guard"),"cannot spend same reward twice")
	clear_setup(b)
	var bear:=demon(b,&"black_bear",0)
	demon(b,&"tiger",0)
	var spider:=demon(b,&"spider",0)
	check(b.manager.used_capacity(0)==5,"expanded floor accepts fifth capacity point")
	demon(b,&"black_bear",1)
	demon(b,&"tiger",1)
	var qi_before: int=b.qi
	check(not b.deploy(spider.instance_id,1) and b.qi==qi_before and spider.floor_index==0,"movement respects destination's independent capacity")
	b._prepare_rewards()
	check(not b.choose_floor_upgrade(0,"attack") and b.manager.get_floor_level(0)==1,"selected development route is locked")
	check(b.choose_floor_upgrade(0,"capacity") and b.manager.floor_capacity(0)==6,"second tier increases only local capacity")
	b._prepare_rewards()
	check(not b.choose_floor_upgrade(0,"capacity"),"third tier rejected")
	check(b.choose_floor_upgrade(1,"guard") and b.manager.get_floor_path(1)=="guard" and b.manager.get_floor_level(1)==1,"another floor can follow different route")
	# Local capacity applies to resurrection as well as manual deployment.
	var revived: MonsterInstance=b.manager.generate(&"carp")
	revived.floor_index=0
	revived.current_hp=0
	revived.death_processed=true
	check(b.manager.revive(revived,0.3) and b.manager.used_capacity(0)==6,"revival uses expanded local capacity")
	var blocked: MonsterInstance=b.manager.generate(&"carp")
	blocked.floor_index=1
	blocked.current_hp=0
	blocked.death_processed=true
	check(not b.manager.revive(blocked,0.3),"unexpanded full floor rejects revival")
	b._prepare_rewards()
	check(b.choose_floor_upgrade(2,"attack") and b.manager.floor_paths==["capacity","guard","attack"],"three distinct floor paths coexist")
	clear_setup(b)
	var front:=demon(b,&"tiger",1)
	var rear:=demon(b,&"spider",1)
	var foe:=hero(b,0,1)
	var front_hp:=front.current_hp
	var rear_hp:=rear.current_hp
	b._raw_damage(foe,front,9,1)
	b._raw_damage(foe,rear,9,1)
	check(front.current_hp==front_hp-7 and rear.current_hp==rear_hp-9,"iron wall protects only current front")
	b._raw_damage(foe,front,3,1,true)
	check(front.current_hp==front_hp-10,"guard specialization cannot reduce poison")
	b._raw_damage(foe,front,1,1)
	check(front.current_hp==front_hp-11,"guard cannot cancel positive incoming hit")
	var dps:=demon(b,&"tiger",2)
	var target:=hero(b,0,2)
	check(b.effective_attack(dps)==dps.attack+2 and b.effective_attack(foe)==foe.attack and b.effective_attack(b.king)==b.king.attack,"attack specialization affects resident minions only")
	var target_hp:=target.current_hp
	b._act_defender(dps,2)
	check(target.current_hp==target_hp-dps.attack-2,"local attack bonus actually affects hit damage")
	b.qi=100
	check(b.deploy(dps.instance_id,0) and b.effective_attack(dps)==dps.attack,"moving out removes temporary floor attack bonus")
	check(b.deploy(dps.instance_id,2) and b.effective_attack(dps)==dps.attack+2,"moving back restores floor bonus without permanent stacking")
	var prediction: Dictionary=b.preview_round()
	check(prediction.floor_paths==b.manager.floor_paths and prediction.floor_levels==b.manager.floor_levels,"preview copies specialization state")
	check(b.resolve_round(true),"specialized battle resolves")
	var frame: Dictionary=b.replay_frames.back()
	check(frame.floors[0].upgrade.capacity==6 and frame.floors[1].upgrade.path=="guard" and frame.floors[2].upgrade.path=="attack","replay retains per-floor upgrade snapshots")
	check(prediction.units[front.instance_id].hp==front.current_hp and prediction.units[target.instance_id].hp==target.current_hp,"specialized preview matches real damage")
	b=fresh()
	clear_setup(b)
	b._prepare_rewards()
	b.choose_floor_upgrade(0,"attack")
	clear_setup(b)
	check(b.manager.seal_floor(0) and b.manager.floor_capacity(0)==0 and b.manager.path_level(0,"attack")==0,"sealed floor retains history but disables specialization effects")
	b._prepare_rewards()
	check(not b.choose_floor_upgrade(0,"attack") and b.turn.phase==TurnManager.Phase.REWARD,"sealed floor cannot consume upgrade")
	check(b.choose_upgrade(0),"king support remains available instead of investing sealed floor")
	b.reset(42)
	check(b.manager.floor_paths==["","",""] and b.manager.floor_levels==[0,0,0] and b.manager.floor_capacity(0)==4,"new run resets all specializations")
	check(bear.data.attack==8,"shared templates unchanged")

func _test_bull_protector() -> void:
	var b = fresh()
	var bull: MonsterInstance=b.manager.get_protector()
	check(bull!=null and bull.data.is_protector and bull.data.monster_id==&"bull_king" and bull.current_hp==100 and bull.attack==12 and bull.data.capacity_cost==3,"default run has one resource-defined bull protector")
	var count:=0
	for unit in b.waiting:
		if unit.data.is_protector:
			count+=1
	check(count==1 and Data.CATALOG.find(&"bull_king")==null,"protector independent of normal generation catalog")
	var qi_before: int=b.qi
	check(not b.recycle(bull.instance_id) and b.qi==qi_before,"unique protector cannot be recycled")
	# Keep the installed protector, clear only the ordinary setup.
	clear_setup(b)
	b.manager.monsters[bull.instance_id]=bull
	check(not b.manager.install_protector(Data.BULL_PROTECTOR) and b.manager.generate(&"bull_king")==null,"cannot install or generate another bull")
	check(b.deploy(bull.instance_id,1) and bull.armor==15,"protector initial deployment grants 15 armor")
	var carp:=demon(b,&"carp",1)
	var other:=demon(b,&"spider",2)
	check(b.manager.used_capacity(1)==4 and not b.deploy(other.instance_id,1),"protector consumes three ordinary floor capacity points")
	var enemy:=hero(b,0,1)
	b._raw_damage(enemy,bull,8,1)
	check(bull.current_hp==100 and bull.armor==7 and b.skills.armor_attack_bonus(bull)==8,"fully absorbed damage builds fury up to eight")
	check(b.effective_attack(bull)==20 and bull.attack==12,"fury boosts next attack without changing base attack")
	var hp_before:=enemy.current_hp
	b._act_defender(bull,1)
	check(enemy.current_hp==hp_before-20 and b.skills.armor_attack_bonus(bull)==0,"actual attack consumes accumulated fury")
	b._raw_damage(enemy,bull,1,1,true)
	check(bull.current_hp==99 and bull.armor==7 and b.skills.armor_attack_bonus(bull)==0,"poison ignores armor and cannot generate fury")
	b._direct_attack(enemy,carp,8,1)
	check(bull.armor==3 and carp.current_hp==26 and b.skills.armor_attack_bonus(bull)==4,"bull shares direct hits and gains fury from absorbed share")
	b.enemies[1].clear()
	b._act_defender(bull,1)
	check(b.skills.armor_attack_bonus(bull)==4,"without an enemy no fury is spent")
	bull.armor=20
	b.skills.on_round_start(bull,b.manager.get_floor_monsters(1))
	check(bull.armor==24,"bull armor regeneration respects armor cap")
	b.qi=100
	check(b.recall(bull.instance_id) and b.deploy(bull.instance_id,1) and bull.armor==24,"recall and deployment cannot retrigger initial armor")
	check(b.shift(bull.instance_id,-1),"protector can be placed back at front after redeployment")
	check(b.get_floor_upgrade_options().size()==4,"selected protector unlocks fourth floor upgrade")
	b._prepare_rewards()
	check(b.choose_floor_upgrade(1,"bull_wall") and b.manager.get_floor_path(1)=="bull_wall","select exclusive bull formation on target floor")
	bull.armor=0
	carp.armor=0
	b._start_protector_effects()
	check(bull.armor==4 and carp.armor==3 and other.armor==0,"exclusive floor shield and same-floor ally aura have distinct targets")
	b._prepare_rewards()
	check(b.choose_floor_upgrade(1,"bull_wall") and b.manager.get_floor_level(1)==2,"bull formation may upgrade to second tier")
	bull.armor=0
	b._start_protector_effects()
	check(bull.armor==8,"second tier grants eight shield")
	bull.armor=23
	b._start_protector_effects()
	check(bull.armor==24,"exclusive formation shield cannot exceed cap")
	b._prepare_rewards()
	check(not b.choose_floor_upgrade(1,"bull_wall") and not b.choose_floor_upgrade(1,"guard"),"exclusive formation respects cap and path lock")
	check(b.choose_upgrade(0),"ordinary king reward remains available")
	# The run identity persists after death, while the ally aura stops.
	bull.current_hp=0
	bull.death_processed=true
	carp.armor=0
	b._start_protector_effects()
	check(carp.armor==8 and other.armor==0 and b.manager.has_protector(&"bull_king"),"dead protector loses aura but selected formation remains active")
	check(b.manager.revive(bull,0.3) and bull.current_hp==30 and b.skills.armor_attack_bonus(bull)==0,"standard once-per-unit rebirth can revive same protector with cleared fury")
	# A real boss duel uses the same preview/replay logic and only a single initial aura.
	b=fresh()
	bull=b.manager.get_protector()
	clear_setup(b)
	b.manager.monsters[bull.instance_id]=bull
	b.deploy(bull.instance_id,1)
	carp=demon(b,&"carp",1)
	b.manager.specialize_floor(1,"bull_wall")
	bull.armor=0
	b.turn.round_number=10
	var boss:=hero(b,5,1)
	var preview: Dictionary=b.preview_round()
	check(bull.armor==0 and b.skills.armor_attack_bonus(bull)==0 and boss.current_hp==170,"protector preview is side-effect free")
	b.resolve_round(true)
	var last: Dictionary=b.replay_frames.back()
	check(last.protector!=bull and last.protector.instance_id==bull.instance_id and last.protector.current_hp==preview.units[bull.instance_id].hp and last.protector.armor==preview.units[bull.instance_id].armor and b.skills.armor_attack_bonus(last.protector)==preview.units[bull.instance_id].fury,"protector preview and replay match exact hp armor and fury")
	var aura_count:=0
	var formation_count:=0
	for frame in b.replay_frames:
		if "平天威势" in frame.message:
			aura_count+=1
		if "玄牛铁壁阵" in frame.message:
			formation_count+=1
	check(aura_count==1 and formation_count==1,"protector aura and exclusive formation do not repeat during boss duel")
	b.reset(42,null)
	check(b.get_floor_upgrade_options().size()==3 and not b.manager.has_protector(&"bull_king") and not b.manager.can_specialize_floor(1,"bull_wall"),"non-bull setup cannot buy exclusive path")
	b.reset(42)
	check(b.manager.get_protector()!=bull and b.manager.get_protector().current_hp==100 and b.manager.get_floor_path(1)=="" and b.skills.armor_attack_bonus(b.manager.get_protector())==0,"restart creates fresh protector and removes build state")

func _test_rounds() -> void:
	var b = fresh()
	clear_setup(b)
	var target:=hero(b,1,0)
	target.current_hp=60
	var round_events: Array[int] = []
	b.turn.phase_changed.connect(func(phase): round_events.append(phase))
	var old_count: int=b.waiting.size()
	check(b.resolve_round() and b.round_number==2,"one explicit resolve advances exactly one round")
	check(target.floor_index==1 and b.get_enemies(1).has(target),"survivor moves only one floor")
	check(b.waiting.size()==old_count+1,"next round auto-generates one candidate")
	check(TurnManager.Phase.COMBAT in round_events and TurnManager.Phase.EFFECT_RESOLUTION in round_events and TurnManager.Phase.ENEMY_ADVANCE in round_events,"combat/effects/advance phase events")
	b.resolve_round()
	check(target.floor_index==2,"second resolve moves one more floor")
	b.resolve_round()
	check(target.floor_index==3 and not target.alive and b.turn.phase==TurnManager.Phase.REWARD,"third round reaches 4F, resolves continuous duel, then opens reward")
	check(not b.resolve_round() and b.round_number==3,"cannot skip reward with round button")
	check(b.choose_upgrade(0) and b.round_number==4,"reward advances to next round once")
	var old_king_hp: int=b.king.current_hp
	b.resolve_round()
	check(target.floor_index==3 and not target.alive and b.king.alive and b.king.current_hp<=old_king_hp,"defeated intruder cannot act again next round")
	check(b.enemies.size()==4 and b.manager.get_floor_monsters(3).is_empty(),"no fifth floor or minions in king floor")
	b=fresh()
	clear_setup(b)
	b.qi=100
	while b.waiting.size()<Battle.MAX_WAITING:
		b.generate()
	b.qi=100
	b.resolve_round()
	check(b.waiting.size()==Battle.MAX_WAITING,"free generation respects waiting cap")
	check(b.qi==100,"round energy capped at maximum")

func _test_skills() -> void:
	var b = fresh()
	clear_setup(b)
	var bear:=demon(b,&"black_bear",0)
	check(bear.armor==10,"bear first deploy armor")
	check(b.recall(bear.instance_id) and b.deploy(bear.instance_id,1) and bear.armor==10,"moving does not re-trigger deploy armor")
	bear.armor=0
	var carp:=demon(b,&"carp",1)
	var h:=hero(b,0,1)
	# Direct attack to rear should share damage with bear.
	var old_hp:=bear.current_hp
	b._direct_attack(h,carp,10,1)
	check(bear.current_hp==old_hp-5 and carp.current_hp==25,"bear splits targeted damage with ally")
	b.skills.on_round_start(carp,b.manager.get_floor_monsters(1))
	check(carp.current_hp==30 and carp.armor==3,"carp heals and converts overheal into shield")
	b.skills.on_round_start(bear,b.manager.get_floor_monsters(1))
	check(bear.armor==5,"bear replenishes per-round armor")

	b=fresh()
	clear_setup(b)
	var tiger:=demon(b,&"tiger",0)
	var weak:=hero(b,0,0)
	weak.current_hp=1
	b._act_defender(tiger,0)
	check(not weak.alive and tiger.attack==18 and tiger.kills==1,"tiger gains attack on actual kill")
	b._raw_damage(tiger,weak,99,0)
	check(tiger.attack==18 and b.kills==1,"death cannot be counted twice")

	b=fresh()
	clear_setup(b)
	var spider:=demon(b,&"spider",1)
	var victim:=hero(b,1,1)
	b._act_defender(spider,1)
	check(int(victim.statuses.get("poison",0))==3 and victim.statuses.get("rooted",false),"2F spider stronger poison and first root")
	b._advance_enemies()
	check(victim.floor_index==1 and not victim.statuses.get("rooted",false),"first root prevents exactly one movement")
	b._act_defender(spider,1)
	b._advance_enemies()
	check(victim.floor_index==2 and int(victim.statuses.get("poison",0))==6,"root cannot repeat; poison persists across floors")
	var previous_hp:=victim.current_hp
	# Stay on 3F to isolate poison damage from the new palace entry clash.
	victim.statuses["rooted"]=true
	b.resolve_round()
	check(victim.current_hp==previous_hp-6 and int(victim.statuses.get("poison",0))==5,"end round poison damages and decays one stack")

	b=fresh()
	clear_setup(b)
	var bone:=demon(b,&"skeleton",2)
	var dead:=demon(b,&"spider",2)
	var dead2:=demon(b,&"carp",2)
	var attacker:=hero(b,0,2)
	b._raw_damage(attacker,dead,100,2)
	b._raw_damage(attacker,dead2,100,2)
	check(b.remains[2]==2 and not dead.alive,"death produces remains")
	var revived: MonsterInstance = b.skills.on_round_end(bone,b.manager,b.remains[2])
	check(revived==dead and dead.alive and dead.current_hp==11 and bone.rebirth_cast,"3F enhanced revival restores same instance")
	check(b.skills.on_round_end(bone,b.manager,2)==null,"reviver cannot cast twice")
	b._raw_damage(attacker,dead,100,2)
	check(b.remains[2]==2 and not b.manager.revive(dead,0.45),"revived unit cannot create repeat remains or revive twice")
	var blocked:=demon(b,&"spider",1)
	var necro:=demon(b,&"skeleton",1)
	var monk:=hero(b,3,1)
	b._raw_damage(monk,blocked,100,1)
	check(b.skills.on_round_end(necro,b.manager,2)==null,"monk prevents revival")

	b=fresh()
	clear_setup(b)
	var eagle:=demon(b,&"golden_eagle",0)
	var front:=hero(b,0,0)
	var rear:=hero(b,1,0)
	b._act_defender(eagle,0)
	check(front.current_hp==front.data.max_hp and rear.current_hp==42,"eagle attacks rear twice")
	b.enemies[0].clear()
	var neighbor:=hero(b,0,1)
	b._act_defender(eagle,0)
	check(neighbor.current_hp==20 and eagle.floor_index==0,"eagle supports adjacent floor once without moving")

func _test_outcomes() -> void:
	var b = fresh()
	clear_setup(b)
	b.turn.round_number=10
	var strong:=demon(b,&"tiger",0)
	strong.attack_bonus=1000
	hero(b,5,0)
	check(b.resolve_round() and b.outcome=="won" and b.enemy_count()==0,"win only after final batch and no enemy")
	check(not b.resolve_round() and not b.generate(),"finished state rejects actions")
	b=fresh()
	clear_setup(b)
	b.king.current_hp=1
	hero(b,1,3)
	check(b.resolve_round() and b.outcome=="lost","king death ends run")


func _test_formation_and_initiative() -> void:
	var b = fresh()
	clear_setup(b)
	var spider := demon(b,&"spider",1)
	var carp := demon(b,&"carp",1)
	check(b.manager.get_floor_monsters(1)==[spider,carp],"new unit appends to back")
	check(b.shift(carp.instance_id,-1) and b.manager.get_floor_monsters(1)==[carp,spider],"reorder exchanges actual front and rear")
	check(not b.shift(carp.instance_id,-1),"cannot shift beyond front")
	var enemy := hero(b,0,1)
	b._act_hero(enemy,1)
	check(carp.current_hp==21 and spider.current_hp==25,"ordinary attack hits the new front unit")
	check(b.shift(carp.instance_id,1) and b.recall(spider.instance_id),"rear shift and recall")
	var new_unit := demon(b,&"skeleton",1)
	check(b.manager.get_floor_monsters(1)==[carp,new_unit],"new deployment appends after previous front removed")
	b.turn.set_phase(TurnManager.Phase.COMBAT)
	check(not b.shift(new_unit.instance_id,-1),"formation change blocked outside player action")

	b=fresh()
	clear_setup(b)
	spider=demon(b,&"spider",0)
	spider.current_hp=1
	enemy=hero(b,0,0)
	b.resolve_round()
	check(not spider.alive and enemy.current_hp==32 and int(enemy.statuses.get("poison",0))==0,"ordinary defender killed before counterattack cannot poison")

	b=fresh()
	clear_setup(b)
	var eagle := demon(b,&"golden_eagle",0)
	eagle.current_hp=1
	enemy=hero(b,0,0)
	enemy.current_hp=2
	b.resolve_round()
	check(eagle.alive and not enemy.alive,"first strike kills enemy before its attack")
	b=fresh()
	clear_setup(b)
	eagle=demon(b,&"golden_eagle",0)
	enemy=hero(b,1,0)
	b.resolve_round()
	check(enemy.current_hp==42 and eagle.current_hp==33,"first strike acts only once with its own two attacks")

func _test_gate_and_prediction() -> void:
	var b=fresh()
	clear_setup(b)
	var old_enemy:=hero(b,1,3)
	var arrival:=hero(b,0,2)
	var pre_king: int=b.king.current_hp
	var pre_rng: int=b.manager.factory.rng.state
	var pre_logs: Array=b.logs.duplicate()
	var pre_qi: int=b.qi
	var preview: Dictionary=b.preview_round()
	var again: Dictionary=b.preview_round()
	check(preview==again,"repeated preview deterministic")
	check(b.king.current_hp==pre_king and old_enemy.current_hp==60 and arrival.floor_index==2 and b.qi==pre_qi,"preview cannot modify actual combat state")
	check(b.manager.factory.rng.state==pre_rng and b.logs==pre_logs and b.can_act and b.round_number==1,"preview leaves RNG, logs, phase untouched")
	check(preview.king_hp==pre_king-39,"preview includes all three core exchanges and each surviving attacker")
	b.resolve_round(true)
	check(b.king.current_hp==pre_king-39 and not old_enemy.alive and not arrival.alive,"old and new intruders are defeated by continuous core shockwaves")
	check(arrival.floor_index==3 and old_enemy.floor_index==3 and b.get_enemies(3).is_empty(),"defeated palace intruders cannot act again")
	var core_cycles := 0
	for event in b.replay_frames:
		if event.kind=="stage" and event.stage.begins_with("妖王迎敌 ·"):
			core_cycles += 1
	check(core_cycles==3,"core replay exposes each of three actual exchanges")
	check(preview.units[arrival.instance_id].hp==arrival.current_hp and preview.units[old_enemy.instance_id].hp==old_enemy.current_hp and preview.king_hp==b.king.current_hp,"preview matches actual gate resolution")
	b=fresh()
	clear_setup(b)
	b.king.current_hp=1
	arrival=hero(b,0,2)
	preview=b.preview_round()
	check(preview.outcome=="lost" and b.king.alive,"forecast warns of lethal gate entry without applying it")
	b.resolve_round()
	check(b.outcome=="lost" and b.king.current_hp==0,"actual lethal entry ends run immediately")
	b=fresh()
	var forecast_batch: Array[String]=b.get_next_batch_names()
	b.generate()
	check(b.get_next_batch_names()==forecast_batch,"spawning a monster cannot alter announced enemy wave")
	b.resolve_round()
	var actual: Array[String]=[]
	for newcomer in b.get_enemies(0):
		actual.append(newcomer.data.display_name)
	check(actual==forecast_batch,"next batch announcement exactly matches actual wave")


func _test_boss_duel() -> void:
	var b=fresh()
	clear_setup(b)
	b.turn.round_number=10
	var bear:=demon(b,&"black_bear",0)
	var tiger:=demon(b,&"tiger",1)
	var boss:=hero(b,5,0)
	var body:=hero(b,1,1)
	var preview: Dictionary=b.preview_round()
	check(b.get_boss()==boss and boss.data.max_hp==170 and boss.attack==20,"boss instance and base stats preserved")
	check(not b.is_floor_sealed(0) and preview.sealed_floors[0],"forecast predicts a seal without mutating actual floor")
	check(b.resolve_round(true),"boss round resolves")
	check(not bear.alive and boss.alive and boss.current_hp<170 and boss.floor_index==1,"boss fights repeatedly until all defenders fall then advances exactly one floor")
	check(body.current_hp==48 and tiger.current_hp==38,"other floor performs only one normal exchange")
	check(b.is_floor_sealed(0) and not b.is_floor_sealed(1),"only breached boss floor permanently sealed")
	check(b.manager.sealed_floors==preview.sealed_floors and b.replay_frames.back().sealed_floors==preview.sealed_floors and not b.replay_frames.front().floors[0].sealed,"preview and replay agree on actual seals")
	var boss_cycles:=0
	var seals:=0
	for event in b.replay_frames:
		if event.kind=="stage" and event.stage.begins_with("1F 仙人决战 ·"):
			boss_cycles+=1
		if event.kind=="stage" and event.stage=="1F 镇塔封印":
			seals+=1
	check(boss_cycles>1 and seals==1,"replay contains multiple boss strikes and exactly one breach seal")
	var candidate: MonsterInstance=b.waiting[0]
	check(not b.deploy(candidate.instance_id,0) and candidate.floor_index==-1,"sealed floor rejects new deployment")
	check(not b.deploy(tiger.instance_id,0) and tiger.floor_index==1,"sealed floor rejects cross-floor movement")
	check(not b.manager.revive(bear,0.5),"sealed floor rejects revival")
	check(not b.manager.seal_floor(1),"cannot seal an occupied friendly floor")
	var passer:=hero(b,0,0)
	b._advance_enemies()
	check(passer.floor_index==1,"normal hero passes through sealed floor instead of being trapped")
	b.reset(42)
	check(not b.is_floor_sealed(0) and not b.is_floor_sealed(1),"new run resets all seals")

	b=fresh()
	clear_setup(b)
	b.turn.round_number=10
	var spider:=demon(b,&"spider",1)
	boss=hero(b,5,1)
	b.skills.on_hit(spider,boss,1)
	check(not boss.statuses.get("rooted",false) and boss.statuses.poison==3,"boss immune to web but still vulnerable to poison")

	b=fresh()
	clear_setup(b)
	b.turn.round_number=10
	tiger=demon(b,&"tiger",0)
	tiger.attack_bonus=1000
	boss=hero(b,5,0)
	body=hero(b,1,0)
	b.resolve_round()
	check(not boss.alive and not b.is_floor_sealed(0) and tiger.alive,"defeating boss preserves defended floor")
	check(body.alive and body.floor_index==1 and b.outcome.is_empty(),"defeating boss does not auto-clear remaining ordinary enemies")

	b=fresh()
	clear_setup(b)
	b.turn.round_number=10
	boss=hero(b,5,0)
	boss.statuses["rooted"]=true
	b.resolve_round()
	check(boss.alive and boss.floor_index==1 and b.is_floor_sealed(0),"empty floor is sealed and boss ignores even a preexisting root")

	b=fresh()
	clear_setup(b)
	b.turn.round_number=10
	bear=demon(b,&"black_bear",0)
	bear.attack_bonus=-bear.data.attack
	boss=hero(b,5,0)
	boss.attack_bonus=-boss.data.attack
	b.resolve_round(true)
	check(boss.alive and boss.floor_index==0 and bear.alive and not b.is_floor_sealed(0),"bounded zero-damage boss duel does not seal occupied floor")
	boss_cycles=0
	for event in b.replay_frames:
		if event.kind=="stage" and event.stage.begins_with("1F 仙人决战 ·"):
			boss_cycles+=1
	check(boss_cycles==Battle.MAX_DUEL_CYCLES,"stalled boss duel uses explicit safety cap")

	b=fresh()
	clear_setup(b)
	b.turn.round_number=10
	b.king.attack_bonus=-b.king.data.attack
	var stuck:=hero(b,0,3)
	stuck.attack_bonus=-stuck.data.attack
	b.resolve_round(true)
	check(stuck.alive and b.king.alive and b.outcome.is_empty(),"zero-damage core duel pauses safely without false defeat or victory")

	b=fresh()
	clear_setup(b)
	b.turn.round_number=10
	boss=hero(b,5,2)
	b.king.current_hp=1
	preview=b.preview_round()
	check(preview.outcome=="lost" and preview.sealed_floors[2] and not b.is_floor_sealed(2),"forecast includes breach seal and lethal final core duel")
	b.resolve_round(true)
	check(b.outcome=="lost" and not b.king.alive and b.is_floor_sealed(2),"boss reaches core and loses no extra action after king dies")

## 仅注入词条数据，不修改解释器或正式生成池，验证可组合的护甲流联动。
func _test_keyword_system() -> void:
	check(Data.KEYWORDS.validation_errors().is_empty(),"production keyword catalog validates")
	var all_templates: Array = Data.CATALOG.entries.duplicate()
	all_templates.append(Data.BULL_PROTECTOR)
	for template in all_templates:
		for id in template.skills:
			check(not Data.KEYWORDS.definition(id).is_empty(),"template references registered keyword: "+String(id))
	var b = fresh()
	clear_setup(b)
	var test_catalog := KeywordCatalog.new()
	test_catalog.definitions = Data.KEYWORDS.definitions.duplicate(true)
	test_catalog.definitions["test_forge"] = {"text":"锻甲：同层获得护甲时攻击+2，每回合一次。", "rules":[
		{"event":"armor_gained","scope":"same_floor","effect":"add_attack","amount":2,"min_event_amount":2,"limit_per_round":1}]}
	test_catalog.definitions["test_repair"] = {"text":"回甲：自身护甲击破时获得3护甲，每局一次。", "rules":[
		{"event":"armor_broken","effect":"grant_armor","amount":3,"cap":8,"limit_per_run":1}]}
	test_catalog.definitions["test_chain"] = {"text":"护甲联动循环测试", "rules":[
		{"event":"armor_gained","scope":"same_floor","effect":"grant_armor","target":"self","amount":1,"cap":10000}]}
	check(test_catalog.validation_errors().is_empty(),"new keyword combinations validate without changing code")
	test_catalog.definitions["typo"]={"text":"invalid","rules":[{"event":"typo","effect":"typo"}]}
	check(not test_catalog.validation_errors().is_empty(),"invalid event/effect rejected by validation")
	test_catalog.definitions.erase("typo")
	b.skills.catalog=test_catalog
	var shield:=demon(b,&"black_bear",1)
	var forge:=demon(b,&"carp",1)
	var remote:=demon(b,&"carp",2)
	shield.data=shield.data.duplicate()
	forge.data=forge.data.duplicate()
	remote.data=remote.data.duplicate()
	shield.data.skills.assign([&"test_repair"])
	forge.data.skills.assign([&"test_forge"])
	remote.data.skills.assign([&"test_forge"])
	shield.armor=0
	var allies: Array[MonsterInstance]=[shield,forge,remote]
	check(b.skills.grant_armor(shield,1,8,allies)==1 and forge.attack_bonus==0,"minimum actual event amount condition")
	check(b.skills.grant_armor(shield,20,8,allies)==7 and forge.attack_bonus==2 and remote.attack_bonus==0,"gain event exposes actual amount and same-floor listener excludes other floors")
	check(b.skills.grant_armor(shield,1,8,allies)==0 and forge.attack_bonus==2,"capped armor gives no gain event")
	shield.armor=0
	b.skills.grant_armor(shield,3,8,allies)
	check(forge.attack_bonus==2,"once-per-round limits subsequent events")
	var snapshot := forge.copy_state()
	b.skills.reset_round(forge)
	check(not snapshot.keyword_round_counts.is_empty() and forge.keyword_round_counts.is_empty(),"round counters copy independently")
	shield.armor=0
	b.skills.grant_armor(shield,4,8,allies)
	check(forge.attack_bonus==4,"round reset permits next trigger")
	var foe:=hero(b,0,1)
	var hp := shield.current_hp
	b._raw_damage(foe,shield,1,1,true)
	check(shield.armor==4 and shield.current_hp==hp-1 and int(shield.keyword_run_counts.get("test_repair:0",0))==0,"poison bypasses armor and produces no break")
	b._raw_damage(foe,shield,2,1)
	check(shield.armor==2 and int(shield.keyword_run_counts.get("test_repair:0",0))==0,"partial absorb is not break")
	b._raw_damage(foe,shield,4,1)
	check(shield.armor==3 and shield.current_hp==hp-3,"break fires exactly once and cannot retroactively absorb same hit")
	b.skills.reset_round(shield)
	b._raw_damage(foe,shield,3,1)
	check(shield.armor==0,"per-run limit survives round reset")
	var shield_copy := shield.copy_state()
	shield_copy.keyword_run_counts.clear()
	check(int(shield.keyword_run_counts.get("test_repair:0",0))>0,"run counter snapshot independent")
	# Recursive armor-gain rules are bounded even when designer supplies a very high cap.
	forge.data.skills.assign([&"test_chain"])
	b.skills.grant_armor(forge,1,10000,allies)
	check(forge.armor>1 and forge.armor<=SkillExecutor.MAX_EVENT_DEPTH+1,"recursive event chain has finite depth")
	# User-defined resource catalog also runs inside the cloned battle simulation.
	forge.data.skills.assign([&"test_forge"])
	shield.data.skills.assign([&"armor_up",&"test_repair"])
	shield.armor=0
	b.skills.reset_round(forge)
	var before_bonus:=forge.attack_bonus
	var before_counts:=forge.keyword_round_counts.duplicate(true)
	var preview: Dictionary=b.preview_round()
	check(forge.attack_bonus==before_bonus and forge.keyword_round_counts==before_counts,"custom rules and counters do not mutate during preview")
	b.resolve_round(true)
	check(preview.units[forge.instance_id].attack==forge.attack and preview.units[shield.instance_id].armor==shield.armor,"custom keyword preview agrees with real battle")
	check(forge.attack_bonus==before_bonus+2,"custom catalog affects real gameplay through existing events")
