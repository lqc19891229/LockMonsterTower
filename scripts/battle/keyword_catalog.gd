class_name KeywordCatalog
extends Resource
## 词条定义只读；所有可变状态存于 MonsterInstance，资源可被预演安全共享。
@export var definitions: Dictionary = {}

const EVENTS = ["deploy", "round_start", "clash_start", "hit", "kill", "clash_end", "attack_commit", "armor_gained", "armor_absorbed", "armor_broken"]
const TARGETS = ["self", "event_target", "event_actor", "lowest_hp_ally", "front_ally", "other_allies", "all_allies"]
const EFFECTS = ["min_armor", "grant_armor", "heal_overflow_armor", "heal", "add_attack", "add_status", "set_statuses", "revive"]
const TRAITS = ["initiative", "target_order", "patrol", "guard_fraction", "attack_charge"]

func definition(id: StringName) -> Dictionary:
	return definitions.get(String(id), {})

func description(id: StringName) -> String:
	return String(definition(id).get("text", String(id)))

## 加载/测试时检查拼写和结构，避免无效触发器静默失效。
func validation_errors() -> Array[String]:
	var errors: Array[String] = []
	for id in definitions:
		var entry: Dictionary = definitions[id]
		if String(id).is_empty() or String(entry.get("text", "")).is_empty():
			errors.append("%s: missing ID/text" % id)
		for key in entry.get("traits", {}):
			if key not in TRAITS:
				errors.append("%s: unknown trait %s" % [id,key])
		for rule in entry.get("rules", []):
			if rule.get("event") not in EVENTS or rule.get("effect") not in EFFECTS or rule.get("target", "self") not in TARGETS or rule.get("scope", "self") not in ["self", "same_floor"]:
				errors.append("%s: invalid event/effect/target/scope" % id)
			if int(rule.get("limit_per_round", 1)) < 1 or int(rule.get("limit_per_run", 1)) < 1:
				errors.append("%s: invalid trigger limit" % id)
			if rule.get("once_flag", "") not in ["", "armor_initialized", "rebirth_cast"]:
				errors.append("%s: invalid legacy once flag" % id)
			if rule.get("effect") == "add_status" and String(rule.get("status", "")).is_empty():
				errors.append("%s: missing status key" % id)
	return errors
