extends Button
## Worker cards and the four host cards share the same drop contract.
signal assigned(person:int, job:int)
signal dragging(person:int)
var person := -1
var job := -1
var portrait: Texture2D

func _get_drag_data(_pos: Vector2) -> Variant:
	if person == -1:
		return null
	var ghost := TextureRect.new()
	ghost.texture = portrait
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ghost.size = Vector2(108,96)
	ghost.position = -ghost.size/2
	var holder := Control.new()
	holder.add_child(ghost)
	set_drag_preview(holder)
	dragging.emit(person)
	return {"worker":person}

func _can_drop_data(_pos: Vector2, data: Variant) -> bool:
	return job >= 0 and data is Dictionary and data.get("worker") is int

func _drop_data(_pos: Vector2, data: Variant) -> void:
	assigned.emit(data.worker,job)
