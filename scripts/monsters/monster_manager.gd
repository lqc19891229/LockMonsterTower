class_name MonsterManager
extends RefCounted
## 唯一的妖怪位置和生命状态来源，候补/楼层列表均为派生视图。
signal roster_changed
signal monster_deployed(id: int, floor_index: int)

const MAX_WAITING = 6
const DEPLOYABLE_FLOORS = 3
const BASE_CAPACITY = 4
const MAX_PATH_LEVEL = 2
const FLOOR_PATHS = ["capacity", "guard", "attack"]
var monsters: Dictionary[int, MonsterInstance] = {}
var protector_id: int = -1
var floor_paths: Array[String] = ["", "", ""]
var floor_levels: Array[int] = [0, 0, 0]
var sealed_floors: Array[bool] = [false, false, false]
var next_id: int = 1
var factory := MonsterFactory.new()

func allocate_id() -> int:
	var result := next_id
	next_id += 1
	return result

func reset(database: MonsterDatabase, seed_value: int) -> void:
	monsters.clear()
	protector_id = -1
	sealed_floors.assign([false, false, false])
	floor_paths.assign(["", "", ""])
	floor_levels.assign([0, 0, 0])
	next_id = 1
	factory.database = database
	if seed_value < 0:
		factory.rng.randomize()
	else:
		factory.rng.seed = seed_value
	roster_changed.emit()

## 封印仅在首领击穿且没有存活守军时成立，持续到本局结束。
func is_floor_sealed(floor_index: int) -> bool:
	return floor_index >= 0 and floor_index < DEPLOYABLE_FLOORS and sealed_floors[floor_index]

func seal_floor(floor_index: int) -> bool:
	if floor_index < 0 or floor_index >= DEPLOYABLE_FLOORS or is_floor_sealed(floor_index) or not get_floor_monsters(floor_index).is_empty():
		return false
	sealed_floors[floor_index] = true
	roster_changed.emit()
	return true

func get_monster(id: int) -> MonsterInstance:
	return monsters.get(id)

func get_waiting_monsters() -> Array[MonsterInstance]:
	var result: Array[MonsterInstance] = []
	for unit in monsters.values():
		if unit.alive and unit.floor_index == -1:
			result.append(unit)
	return result

func get_floor_monsters(floor_index: int) -> Array[MonsterInstance]:
	var result: Array[MonsterInstance] = []
	for unit in monsters.values():
		if unit.alive and unit.floor_index == floor_index:
			result.append(unit)
	result.sort_custom(func(a: MonsterInstance, b: MonsterInstance): return a.slot_index < b.slot_index)
	return result

func generate(monster_id: StringName = &"") -> MonsterInstance:
	if get_waiting_monsters().size() >= MAX_WAITING:
		return null
	var data := factory.random_template() if monster_id == &"" else factory.database.find(monster_id)
	if data == null or data.is_protector:
		return null
	var unit := factory.create(data, allocate_id())
	monsters[unit.instance_id] = unit
	roster_changed.emit()
	return unit

## 护法独立于随机妖怪池，在本局只创建一次；阵亡依旧保留身份记录。
func install_protector(data: MonsterData) -> MonsterInstance:
	if data==null or not data.is_protector or protector_id>=0 or get_waiting_monsters().size()>=MAX_WAITING:
		return null
	var unit := factory.create(data,allocate_id())
	protector_id=unit.instance_id
	monsters[unit.instance_id]=unit
	roster_changed.emit()
	return unit

func get_protector() -> MonsterInstance:
	return get_monster(protector_id)

func has_protector(monster_id: StringName) -> bool:
	var unit := get_protector()
	return unit!=null and unit.data.monster_id==monster_id

func floor_paths_available() -> Array:
	var result := FLOOR_PATHS.duplicate()
	if has_protector(&"bull_king"):
		result.append("bull_wall")
	return result

## 每层阵印独立存放，首选锁定路线，可升至二阶；封印后失效。
func get_floor_path(floor_index: int) -> String:
	return floor_paths[floor_index] if floor_index >= 0 and floor_index < DEPLOYABLE_FLOORS else ""

func get_floor_level(floor_index: int) -> int:
	return floor_levels[floor_index] if floor_index >= 0 and floor_index < DEPLOYABLE_FLOORS else 0

func path_level(floor_index: int, path: String) -> int:
	return get_floor_level(floor_index) if not is_floor_sealed(floor_index) and get_floor_path(floor_index)==path else 0

func floor_capacity(floor_index: int) -> int:
	if floor_index < 0 or floor_index >= DEPLOYABLE_FLOORS or is_floor_sealed(floor_index):
		return 0
	return BASE_CAPACITY + path_level(floor_index,"capacity")

func floor_upgrade_state(floor_index: int) -> Dictionary:
	return {"path":get_floor_path(floor_index),"level":get_floor_level(floor_index),"capacity":floor_capacity(floor_index)}

func can_specialize_floor(floor_index: int, path: String) -> bool:
	if floor_index < 0 or floor_index >= DEPLOYABLE_FLOORS or is_floor_sealed(floor_index) or path not in floor_paths_available():
		return false
	var current := get_floor_path(floor_index)
	return (current.is_empty() or current==path) and get_floor_level(floor_index)<MAX_PATH_LEVEL

func specialize_floor(floor_index: int, path: String) -> bool:
	if not can_specialize_floor(floor_index,path):
		return false
	floor_paths[floor_index]=path
	floor_levels[floor_index]+=1
	roster_changed.emit()
	return true

func used_capacity(floor_index: int) -> int:
	var used := 0
	for unit in get_floor_monsters(floor_index):
		used += unit.data.capacity_cost
	return used

## 部署/复生默认追加到队尾；死亡和移除留下的空槽不决定下一只妖怪的站位。
func _compact_floor(floor_index: int) -> void:
	var formation := get_floor_monsters(floor_index)
	for i in range(formation.size()):
		formation[i].slot_index = i

func _free_slot(floor_index: int) -> int:
	_compact_floor(floor_index)
	return get_floor_monsters(floor_index).size()

func shift_monster(id: int, direction: int) -> bool:
	if direction not in [-1, 1]:
		return false
	var unit := get_monster(id)
	if unit == null or not unit.alive or unit.floor_index < 0 or is_floor_sealed(unit.floor_index):
		return false
	var formation := get_floor_monsters(unit.floor_index)
	var index := formation.find(unit)
	var next_index := index + direction
	if index < 0 or next_index < 0 or next_index >= formation.size():
		return false
	_compact_floor(unit.floor_index)
	var other := formation[next_index]
	var old_slot := unit.slot_index
	unit.slot_index = other.slot_index
	other.slot_index = old_slot
	roster_changed.emit()
	return true

func deploy_monster(id: int, floor_index: int) -> bool:
	var unit := get_monster(id)
	if unit == null or not unit.alive or unit.floor_index != -1:
		return false
	return _place(unit, floor_index)

func move_monster(id: int, floor_index: int) -> bool:
	var unit := get_monster(id)
	if unit == null or not unit.alive or unit.floor_index < 0 or floor_index == unit.floor_index:
		return false
	return _place(unit, floor_index)

func _place(unit: MonsterInstance, floor_index: int) -> bool:
	if floor_index < 0 or floor_index >= DEPLOYABLE_FLOORS or is_floor_sealed(floor_index) or is_floor_sealed(unit.floor_index):
		return false
	if used_capacity(floor_index) + unit.data.capacity_cost > floor_capacity(floor_index):
		return false
	var slot := _free_slot(floor_index)
	if slot < 0:
		return false
	var previous_floor := unit.floor_index
	unit.floor_index = floor_index
	unit.slot_index = slot
	if previous_floor >= 0:
		_compact_floor(previous_floor)
	monster_deployed.emit(unit.instance_id, floor_index)
	roster_changed.emit()
	return true

func recall_monster(id: int) -> bool:
	var unit := get_monster(id)
	if unit == null or not unit.alive or unit.floor_index < 0 or is_floor_sealed(unit.floor_index) or get_waiting_monsters().size() >= MAX_WAITING:
		return false
	var previous_floor := unit.floor_index
	unit.floor_index = -1
	unit.slot_index = -1
	_compact_floor(previous_floor)
	roster_changed.emit()
	return true

func recycle_monster(id: int) -> bool:
	var unit := get_monster(id)
	if unit == null or not unit.alive or unit.floor_index != -1 or unit.data.is_protector:
		return false
	monsters.erase(id)
	roster_changed.emit()
	return true

func revive(unit: MonsterInstance, ratio: float) -> bool:
	if not monsters.has(unit.instance_id) or unit.alive or not unit.death_processed or unit.revival_used:
		return false
	if unit.floor_index < 0 or unit.floor_index >= DEPLOYABLE_FLOORS or is_floor_sealed(unit.floor_index):
		return false
	if used_capacity(unit.floor_index) + unit.data.capacity_cost > floor_capacity(unit.floor_index):
		return false
	var slot := _free_slot(unit.floor_index)
	if slot < 0:
		return false
	unit.slot_index = slot
	unit.current_hp = maxi(1, roundi(unit.data.max_hp * ratio))
	unit.armor = 0
	unit.statuses.clear()
	unit.death_processed = false
	unit.revival_used = true
	roster_changed.emit()
	return true
