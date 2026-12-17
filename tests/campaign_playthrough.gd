extends SceneTree
## Full campaign sample strategy, no resource or stat cheats; not a balance certification.
const Battle = preload("res://scripts/battle.gd")
var failures := 0

func _initialize() -> void:
	var wins := 0
	for seed_value in range(1,11):
		var battle = Battle.new()
		battle.reset(seed_value,Battle.Data.BULL_PROTECTOR,true)
		for step in range(60):
			if not battle.outcome.is_empty():
				break
			if battle.turn.phase==TurnManager.Phase.REWARD:
				var target_floor: int = (int(battle.round_number/3.0)-1)%3
				var paths := ["guard","attack","capacity"]
				var path: String = "bull_wall" if target_floor==0 else paths[(target_floor+seed_value-1)%paths.size()]
				if not battle.choose_floor_upgrade(target_floor,path):
					battle.choose_upgrade(0)
			# Prioritize recovery and preserve resources for the next offering.
			if battle.campaign.stage==0:
				battle.offer_king()
				battle.choose_cultivation("body")
			elif battle.campaign.can_offer(battle.qi):
				battle.offer_king()
			if battle.round_number<5 and battle.campaign.crystal>=10:
				battle.upgrade_village("mine")
			_deploy_available(battle)
			if battle.can_start_ritual() and battle.round_number>=10:
				battle.start_ritual()
			if battle.king.current_hp<battle.king.data.max_hp-30 and battle.qi>=20:
				battle.invoke()
			while battle.qi>=35 and battle.generate():
				_deploy_available(battle)
				if battle.waiting.size()>=MonsterManager.MAX_WAITING:
					break
			var units: Dictionary = {}
			units[battle.king.instance_id] = battle.king
			for unit in battle.manager.monsters.values():
				units[unit.instance_id] = unit
			for f in range(Battle.FLOOR_COUNT):
				for h in battle.get_enemies(f):
					units[h.instance_id] = h
			var predicted: Dictionary = battle.preview_round()
			var played_round: int = battle.round_number
			battle.resolve_round(true)
			var first: Dictionary = battle.replay_frames.front()
			var last: Dictionary = battle.replay_frames.back()
			if first.round!=played_round or last.round!=played_round or last.king.current_hp!=predicted.king_hp or first.kind!="stage" or last.stage!="结算完成" or last.sealed_floors!=predicted.sealed_floors or battle.manager.sealed_floors!=predicted.sealed_floors:
				failures+=1
				push_error("Replay round mismatch seed %d" % seed_value)
			if predicted.floor_paths!=battle.manager.floor_paths or predicted.floor_levels!=battle.manager.floor_levels:
				failures+=1
				push_error("Floor path preview mismatch seed %d" % seed_value)
			for f in range(Battle.FLOOR_COUNT):
				if last.floors[f].upgrade!=battle.manager.floor_upgrade_state(f):
					failures+=1
					push_error("Floor path replay mismatch seed %d" % seed_value)
			var protector: MonsterInstance=battle.manager.get_protector()
			if last.protector==null or last.protector.instance_id!=protector.instance_id or last.protector.current_hp!=predicted.units[protector.instance_id].hp or battle.skills.armor_attack_bonus(last.protector)!=predicted.units[protector.instance_id].fury:
				failures+=1
				push_error("Protector snapshot mismatch seed %d" % seed_value)
			var viewed: Dictionary = {last.king.instance_id:last.king}
			for unit in last.waiting:
				viewed[unit.instance_id]=unit
			for floor_view in last.floors:
				for unit in floor_view.defenders + floor_view.heroes:
					viewed[unit.instance_id]=unit
			for id in units:
				var expected_view: Dictionary=predicted.units[id]
				if expected_view.alive:
					var snapshot: MonsterInstance=viewed.get(id)
					if snapshot==null or snapshot==units[id] or snapshot.current_hp!=expected_view.hp or snapshot.floor_index!=expected_view.floor or snapshot.armor!=expected_view.armor or snapshot.attack!=expected_view.attack or battle.skills.armor_attack_bonus(snapshot)!=expected_view.fury:
						failures+=1
						push_error("Replay snapshot mismatch seed %d id %d" % [seed_value,id])
				elif viewed.has(id) and id!=last.king.instance_id:
					failures+=1
					push_error("Dead unit shown as active in replay")
			for id in units:
				var u: MonsterInstance = units[id]
				var expected: Dictionary=predicted.units.get(id,{})
				if expected.is_empty() or expected.hp!=u.current_hp or expected.armor!=u.armor or expected.floor!=u.floor_index or expected.alive!=u.alive or expected.attack!=u.attack or expected.fury!=battle.skills.armor_attack_bonus(u):
					failures+=1
					push_error("Preview mismatch seed %d id %d" % [seed_value,id])
			if predicted.outcome!=battle.outcome:
				failures+=1
				push_error("Preview outcome mismatch seed %d" % seed_value)
		if battle.outcome=="won":
			wins+=1
		if battle.outcome.is_empty():
			failures+=1
		print("seed %d: %s round %d, king hp %d, kills %d/%d" % [seed_value,battle.outcome,battle.round_number,battle.king.current_hp,battle.kills,battle.entered])
		print("  stage %d ritual %s" % [battle.campaign.stage,battle.campaign.ritual])
	print("Sample strategy wins %d/10; preview/replay mismatches / unfinished runs %d" % [wins,failures])
	quit(1 if failures>0 or wins==0 else 0)

func _deploy_available(battle) -> void:
	var protector: MonsterInstance=battle.manager.get_protector()
	if protector!=null and protector.alive and protector.floor_index==-1:
		for f in [0,1,2]:
			if battle.deploy(protector.instance_id,f):
				break
	for unit in battle.waiting:
		var preferred: Array[int] = [0,1,2]
		match unit.data.role:
			&"控制": preferred=[1,0,2]
			&"治疗": preferred=[2,0,1]
			&"复生": preferred=[2,1,0]
			&"刺客": preferred=[1,2,0]
		for f in preferred:
			if battle.deploy(unit.instance_id,f):
				break
