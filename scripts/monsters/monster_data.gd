class_name MonsterData
extends Resource
## 只读模板；编辑 .tres，不在战斗中修改。
@export var monster_id: StringName
@export var display_name: String
@export var glyph: String
@export var color: Color = Color.WHITE
@export_multiline var description: String
@export var portrait: Texture2D
@export var battle_scene: PackedScene
@export var is_protector: bool = false

@export_group("战斗属性")
@export_range(1, 10000) var max_hp: int = 30
@export_range(0, 10000) var attack: int = 10
@export_range(1, 10) var attack_count: int = 1
@export_range(1, 6) var capacity_cost: int = 1
@export var role: StringName
@export var tags: Array[StringName] = []
@export var skills: Array[StringName] = []
@export_group("生成配置")
@export_range(0.0, 1000.0) var spawn_weight: float = 100.0
