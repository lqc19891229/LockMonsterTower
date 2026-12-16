class_name MonsterFactory
extends RefCounted

var rng := RandomNumberGenerator.new()
var database: MonsterDatabase

func create(data: MonsterData, uid: int, hero: bool = false) -> MonsterInstance:
	if data == null:
		return null
	var unit := MonsterInstance.new()
	unit.instance_id = uid
	unit.data = data
	unit.current_hp = data.max_hp
	unit.is_hero = hero
	return unit

func random_template() -> MonsterData:
	if database == null or database.entries.is_empty():
		return null
	var weights := PackedFloat32Array()
	var total := 0.0
	for data in database.entries:
		var weight := 0.0 if data.is_protector else maxf(0.0, data.spawn_weight)
		weights.append(weight)
		total += weight
	if total <= 0.0:
		return null
	var index := rng.rand_weighted(weights)
	return database.entries[index] if index >= 0 else null
