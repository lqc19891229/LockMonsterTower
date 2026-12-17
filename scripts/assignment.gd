extends Button
## 正常点击由主界面处理。拖放仅传递小妖编号，始终复用同一个分工入口。
signal assigned(person: int, job: int)
var person := -1
var job := -1

func _get_drag_data(_pos: Vector2) -> Variant:
	if person == -1:
		return null
	var ghost := Button.new()
	ghost.text = tooltip_text
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.modulate = Color(1,1,1,0.92)
	ghost.size = Vector2(126,68)
	set_drag_preview(ghost)
	return {"worker":person}

func _can_drop_data(_pos: Vector2, data: Variant) -> bool:
	return job >= 0 and data is Dictionary and data.get("worker") is int

func _drop_data(_pos: Vector2, data: Variant) -> void:
	assigned.emit(data.worker,job)
