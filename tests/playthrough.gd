extends SceneTree
## Unmodified stats; simple sample strategy, not a balance certification.
const Battle = preload("res://scripts/battle.gd")
var failures := 0

func _initialize() -> void:
	var wins := 0
	for seed_value in range(1,11):
		var battle = Battle.new()
		battle.reset(seed_value)
		for step in range(60):
			if not battle.outcome.is_empty():
				break
			if battle.turn.phase==TurnManager.Phase.REWARD:
				var choice := 0
				for i in range(battle.upgrades.size()):
					if battle.upgrades[i].id=="capacity":
						choice=i
						break
				battle.choose_upgrade(choice)
			_deploy_available(battle)
			while battle.generate():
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
			battle.resolve_round()
			for id in units:
				var u: MonsterInstance = units[id]
				var expected: Dictionary=predicted.units.get(id,{})
				if expected.is_empty() or expected.hp!=u.current_hp or expected.armor!=u.armor or expected.floor!=u.floor_index or expected.alive!=u.alive or expected.attack!=u.attack:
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
	print("Sample strategy wins %d/10; preview mismatches / unfinished runs %d" % [wins,failures])
	quit(1 if failures>0 or wins==0 else 0)

func _deploy_available(battle) -> void:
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
