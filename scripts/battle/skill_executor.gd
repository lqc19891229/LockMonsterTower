class_name SkillExecutor
extends RefCounted
## 通用词条解释器。只认识事件、选择器与原子效果，不根据妖怪/词条 ID 编写分支。
const DEFAULT_CATALOG = preload("res://data/keyword_catalog.tres")
const MAX_EVENT_DEPTH = 12
const MAX_CHAIN_EFFECTS = 128
var catalog: KeywordCatalog = DEFAULT_CATALOG
var _depth := 0
var _budget := MAX_CHAIN_EFFECTS

func trait_value(unit: MonsterInstance, key: String, fallback: Variant) -> Variant:
	for id in unit.data.skills:
		var traits: Dictionary = catalog.definition(id).get("traits", {})
		if traits.has(key):
			return traits[key]
	return fallback

func has_event(unit: MonsterInstance, event: String) -> bool:
	for id in unit.data.skills:
		for rule in catalog.definition(id).get("rules", []):
			if rule.event == event:
				return true
	return false

func reset_round(unit: MonsterInstance) -> void:
	unit.keyword_round_counts.clear()

## 事件主体优先，其次同层友军按阵型顺序；词条和规则按配置顺序。
## context 可携带 event_target、source、amount、floor、manager、remains。
## scope 默认 self；same_floor 监听其他同阵营、同楼层存活单位的事件（含自身）。
func dispatch(event: String, actor: MonsterInstance, context: Dictionary = {}, allies: Array[MonsterInstance] = []) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if actor == null:
		return results
	if _depth == 0:
		_budget = MAX_CHAIN_EFFECTS
	if _depth >= MAX_EVENT_DEPTH or _budget <= 0:
		return results
	_depth += 1
	var listeners: Array[MonsterInstance] = [actor]
	for ally in allies:
		if ally not in listeners and ally.is_hero == actor.is_hero and actor.floor_index >= 0 and ally.floor_index == actor.floor_index:
			listeners.append(ally)
	for owner in listeners:
		if not owner.alive:
			continue
		for id in owner.data.skills:
			var rules: Array = catalog.definition(id).get("rules", [])
			for i in range(rules.size()):
				var rule: Dictionary = rules[i]
				if rule.get("event") != event or (owner != actor and rule.get("scope", "self") != "same_floor"):
					continue
				var key := "%s:%d" % [id,i]
				var flag: String = rule.get("once_flag", "")
				if (not flag.is_empty() and bool(owner.get(flag))) or (rule.has("limit_per_round") and int(owner.keyword_round_counts.get(key,0)) >= int(rule.limit_per_round)) or (rule.has("limit_per_run") and int(owner.keyword_run_counts.get(key,0)) >= int(rule.limit_per_run)):
					continue
				if int(context.get("amount",0)) < int(rule.get("min_event_amount",0)) or (rule.has("requires_owner_status") and not owner.statuses.get(rule.requires_owner_status,false)) or (rule.has("owner_floors") and owner.floor_index not in rule.owner_floors):
					continue
				if _budget <= 0:
					break
				# 先预留限次，防止护甲联动在嵌套事件中重复触发自身。
				# 一条规则对多人施放算一次；未产生效果时释放预留次数。
				owner.keyword_round_counts[key] = int(owner.keyword_round_counts.get(key,0))+1
				owner.keyword_run_counts[key] = int(owner.keyword_run_counts.get(key,0))+1
				if not flag.is_empty():
					owner.set(flag,true)
				var changed := false
				for target in _targets(owner, actor, rule.get("target","self"), context, allies):
					if _budget <= 0:
						break
					if not target.alive or (rule.has("requires_target_tag") and StringName(rule.requires_target_tag) not in target.data.tags) or String(target.data.monster_id) in rule.get("exclude_ids", []) or (rule.has("unless_status") and target.statuses.get(rule.unless_status,false)):
						continue
					_budget -= 1
					var result := _apply(rule, owner, target, context, allies)
					if not result.is_empty():
						changed = true
						result["owner"] = owner
						result["skill"] = id
						results.append(result)
				if not changed:
					owner.keyword_round_counts[key] -= 1
					owner.keyword_run_counts[key] -= 1
					if not flag.is_empty():
						owner.set(flag,false)
	_depth -= 1
	return results

func _targets(owner: MonsterInstance, actor: MonsterInstance, selector: String, context: Dictionary, allies: Array[MonsterInstance]) -> Array[MonsterInstance]:
	var result: Array[MonsterInstance] = []
	if selector in ["self", "event_actor", "event_target"]:
		var selected: MonsterInstance = owner if selector=="self" else (actor if selector=="event_actor" else context.get("event_target"))
		if selected != null:
			result.append(selected)
		return result
	for ally in allies:
		if ally.alive and ally.floor_index == owner.floor_index and ally.is_hero == owner.is_hero and (selector != "other_allies" or ally != owner):
			result.append(ally)
	if selector == "front_ally" and not result.is_empty():
		result.resize(1)
	elif selector == "lowest_hp_ally" and not result.is_empty():
		var lowest := result[0]
		for ally in result:
			if float(ally.current_hp)/ally.data.max_hp < float(lowest.current_hp)/lowest.data.max_hp:
				lowest = ally
		result.assign([lowest])
	return result

func _apply(rule: Dictionary, owner: MonsterInstance, target: MonsterInstance, context: Dictionary, allies: Array[MonsterInstance]) -> Dictionary:
	var f := str(context.get("floor", owner.floor_index))
	var amount := int(rule.get("amount_by_floor",{}).get(f,rule.get("amount",0)))
	if rule.has("amount_from"):
		amount = int(context.get(rule.amount_from,0))
	var cap := int(rule.get("cap", 2147483647))
	var delta := 0
	match String(rule.effect):
		"min_armor":
			# 首次部署标记即便已满足最低护甲也应保留。
			grant_armor(target,maxi(0,amount-target.armor),cap,allies,owner)
			return {"target":target,"amount":amount}
		"grant_armor":
			delta = grant_armor(target,amount,cap,allies,owner)
		"heal":
			delta = target.heal(amount)
		"heal_overflow_armor":
			var healed := target.heal(amount)
			delta = healed + grant_armor(target,amount-healed,cap,allies,owner)
		"add_attack":
			target.attack_bonus += amount
			delta = amount
		"add_status":
			var old := int(target.statuses.get(rule.status,0))
			target.statuses[rule.status] = maxi(old,mini(cap,old+amount))
			delta = int(target.statuses[rule.status])-old
			if rule.has("source_status"):
				target.statuses[rule.source_status] = owner.instance_id
		"set_statuses":
			for status in rule.get("values",{}):
				target.statuses[status] = rule.values[status]
			return {"target":target}
		"revive":
			var manager: MonsterManager = context.get("manager")
			var cost := int(rule.get("cost",0))
			if manager == null or int(context.get("remains",0)) < cost or context.has("revived"):
				return {}
			var ratio := float(rule.get("ratio_by_floor",{}).get(f,rule.get("ratio",0.3)))
			for dead in manager.monsters.values():
				if dead.alive or dead.floor_index != owner.floor_index or String(dead.last_attacker_role) in rule.get("exclude_killer_roles",[]):
					continue
				if manager.revive(dead,ratio):
					context["revived"] = dead
					context["remains"] -= cost
					return {"target":dead,"cost":cost}
	return {"target":target,"amount":delta} if delta != 0 else {}

## 统一护甲写入口。返回此次真实获得量，不含后续联动产生的额外护甲。
func grant_armor(unit: MonsterInstance, amount: int, cap: int, allies: Array[MonsterInstance] = [], source: MonsterInstance = null) -> int:
	if not unit.alive or amount <= 0:
		return 0
	var old := unit.armor
	unit.armor = maxi(old,mini(cap,old+amount))
	var gained := unit.armor-old
	if gained > 0:
		dispatch("armor_gained",unit,{"amount":gained,"source":source,"event_target":unit},allies)
	return gained

func on_deployed(unit: MonsterInstance, allies: Array[MonsterInstance] = []) -> void:
	dispatch("deploy",unit,{},allies)

func on_armor_absorbed(unit: MonsterInstance, absorbed: int, broken: bool = false, allies: Array[MonsterInstance] = [], source: MonsterInstance = null) -> void:
	if absorbed <= 0:
		return
	var context := {"amount":absorbed,"source":source,"event_target":unit}
	dispatch("armor_absorbed",unit,context,allies)
	# 击破判断由伤害入口在反应前捕获，不受触发后重新获得护甲影响。
	if broken:
		dispatch("armor_broken",unit,context,allies)

func armor_attack_bonus(unit: MonsterInstance) -> int:
	var bonus := 0
	for id in unit.data.skills:
		var charge: Dictionary = catalog.definition(id).get("traits",{}).get("attack_charge",{})
		if not charge.is_empty():
			bonus += clampi(int(unit.statuses.get(charge.status,0)),0,int(charge.cap))
	return bonus

func consume_armor_attack_bonus(unit: MonsterInstance, allies: Array[MonsterInstance] = [], target: MonsterInstance = null) -> void:
	dispatch("attack_commit",unit,{"event_target":target},allies)

func on_round_start(unit: MonsterInstance, allies: Array[MonsterInstance]) -> void:
	dispatch("clash_start",unit,{},allies)

func pick_target(attacker: MonsterInstance, targets: Array[MonsterInstance]) -> MonsterInstance:
	if targets.is_empty():
		return null
	return targets.back() if trait_value(attacker,"target_order","front")=="back" else targets.front()

func on_hit(attacker: MonsterInstance, target: MonsterInstance, floor_index: int, allies: Array[MonsterInstance] = []) -> void:
	if target.alive:
		dispatch("hit",attacker,{"event_target":target,"floor":floor_index},allies)

func on_kill(attacker: MonsterInstance, target: MonsterInstance = null, allies: Array[MonsterInstance] = []) -> void:
	attacker.kills += 1
	dispatch("kill",attacker,{"event_target":target},allies)

func resolve_round_end(caster: MonsterInstance, manager: MonsterManager, remains: int) -> Dictionary:
	var context := {"manager":manager,"remains":remains}
	dispatch("clash_end",caster,context,manager.get_floor_monsters(caster.floor_index))
	return context

func on_round_end(caster: MonsterInstance, manager: MonsterManager, remains: int) -> MonsterInstance:
	return resolve_round_end(caster,manager,remains).get("revived")
