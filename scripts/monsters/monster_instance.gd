class_name MonsterInstance
extends RefCounted
## 个体状态和模板分离；同一模板的个体互不影响。
var instance_id: int
var data: MonsterData
var current_hp: int
var attack_bonus: int = 0
var armor: int = 0
var floor_index: int = -1
var slot_index: int = -1
var is_hero: bool = false
var statuses: Dictionary = {}
var keyword_round_counts: Dictionary = {}
var keyword_run_counts: Dictionary = {}
var death_processed: bool = false
var revival_used: bool = false
var rebirth_cast: bool = false
var armor_initialized: bool = false
var kills: int = 0
var last_attacker_id: int = -1
var last_attacker_role: StringName = &""
var alive: bool:
	get:
		return current_hp > 0
var attack: int:
	get:
		return maxi(0, data.attack + attack_bonus)

func has_skill(skill_id: StringName) -> bool:
	return skill_id in data.skills

func heal(amount: int) -> int:
	if not alive:
		return 0
	var old := current_hp
	current_hp = mini(data.max_hp, current_hp + maxi(0, amount))
	return current_hp - old

## 完整复制运行状态、共享只读模板。预演不会写回正式战斗。
func copy_state() -> MonsterInstance:
	var copy := MonsterInstance.new()
	copy.instance_id = instance_id
	copy.data = data
	copy.current_hp = current_hp
	copy.attack_bonus = attack_bonus
	copy.armor = armor
	copy.floor_index = floor_index
	copy.slot_index = slot_index
	copy.is_hero = is_hero
	copy.statuses = statuses.duplicate(true)
	copy.keyword_round_counts = keyword_round_counts.duplicate(true)
	copy.keyword_run_counts = keyword_run_counts.duplicate(true)
	copy.death_processed = death_processed
	copy.revival_used = revival_used
	copy.rebirth_cast = rebirth_cast
	copy.armor_initialized = armor_initialized
	copy.kills = kills
	copy.last_attacker_id = last_attacker_id
	copy.last_attacker_role = last_attacker_role
	return copy
