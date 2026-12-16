class_name SkillExecutor
extends RefCounted
## 技能只处理触发规则；伤害、死亡、复生和战斗阶段由 Battle 控制。

const BULL_FURY_CAP = 8

func grant_armor(unit: MonsterInstance, amount: int, cap: int) -> int:
	if not unit.alive or amount<=0:
		return 0
	var old := unit.armor
	unit.armor = maxi(old,mini(cap,old+amount))
	return unit.armor-old

func on_deployed(unit: MonsterInstance) -> void:
	if unit.armor_initialized:
		return
	if unit.has_skill(&"bull_armor") or unit.has_skill(&"armor_up"):
		unit.armor = maxi(unit.armor,15 if unit.has_skill(&"bull_armor") else 10)
		unit.armor_initialized = true

## 只记录真实吸收的护甲，不将生命、毒素或零伤害折算为怒。
func on_armor_absorbed(unit: MonsterInstance, absorbed: int) -> void:
	if absorbed>0 and unit.has_skill(&"bull_fury"):
		unit.statuses["bull_fury"] = mini(BULL_FURY_CAP,armor_attack_bonus(unit)+absorbed)

func armor_attack_bonus(unit: MonsterInstance) -> int:
	return clampi(int(unit.statuses.get("bull_fury",0)),0,BULL_FURY_CAP) if unit.has_skill(&"bull_fury") else 0

func consume_armor_attack_bonus(unit: MonsterInstance) -> void:
	if unit.has_skill(&"bull_fury"):
		unit.statuses["bull_fury"]=0

func on_round_start(unit: MonsterInstance, allies: Array[MonsterInstance]) -> void:
	if not unit.alive:
		return
	if unit.has_skill(&"bull_armor"):
		grant_armor(unit,6,24)
	elif unit.has_skill(&"armor_up"):
		grant_armor(unit,5,20)
	if unit.has_skill(&"spring") and not allies.is_empty():
		var target := allies[0]
		for ally in allies:
			if float(ally.current_hp) / ally.data.max_hp < float(target.current_hp) / target.data.max_hp:
				target = ally
		var healed := target.heal(8)
		target.armor = maxi(target.armor, mini(12, target.armor + 8 - healed))

func pick_target(attacker: MonsterInstance, targets: Array[MonsterInstance]) -> MonsterInstance:
	if targets.is_empty():
		return null
	return targets.back() if attacker.has_skill(&"dive") else targets.front()

func on_hit(attacker: MonsterInstance, target: MonsterInstance, floor_index: int) -> void:
	if not target.alive:
		return
	if attacker.has_skill(&"poison"):
		target.statuses["poison"] = int(target.statuses.get("poison", 0)) + (3 if floor_index == 1 else 2)
		target.statuses["poison_owner"] = attacker.instance_id
	if attacker.has_skill(&"web") and target.data.monster_id != &"boss" and not target.statuses.get("web_used", false):
		target.statuses["web_used"] = true
		target.statuses["rooted"] = true

func on_kill(attacker: MonsterInstance) -> void:
	attacker.kills += 1
	if attacker.alive and attacker.has_skill(&"hunt"):
		attacker.attack_bonus += 3

func on_round_end(caster: MonsterInstance, manager: MonsterManager, remains: int) -> MonsterInstance:
	if not caster.alive or not caster.has_skill(&"bone_rebirth") or caster.rebirth_cast or remains < 2:
		return null
	for dead in manager.monsters.values():
		if dead.alive or dead.floor_index != caster.floor_index or dead.last_attacker_role == &"佛修":
			continue
		if manager.revive(dead, 0.45 if caster.floor_index == 2 else 0.30):
			caster.rebirth_cast = true
			return dead
	return null
