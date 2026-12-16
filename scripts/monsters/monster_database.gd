class_name MonsterDatabase
extends Resource
## 显式资源清单保证导出时打包，不依赖目录扫描。
@export var entries: Array[MonsterData] = []

func find(monster_id: StringName) -> MonsterData:
	for entry in entries:
		if entry.monster_id == monster_id:
			return entry
	return null
