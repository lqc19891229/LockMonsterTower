extends RefCounted
const Catalog=preload("res://scripts/catalog.gd")
const DEFAULT_PATH="user://taoyuan_v2.json"
const State=preload("res://scripts/idle_state.gd")
var last_saved_at: float=0.0

func save(state, path: String=DEFAULT_PATH, now: float=-1.0) -> bool:
	if now<0:
		now=Time.get_unix_time_from_system()
	now=maxf(now,last_saved_at)
	var temp:=path+".tmp"
	var file:=FileAccess.open(temp,FileAccess.WRITE)
	if file==null:
		return false
	file.store_string(JSON.stringify(state.snapshot(now)))
	file.flush()
	file.close()
	# Rotate the valid previous save before atomic replacement. A failed write leaves backup.
	var target_abs:=ProjectSettings.globalize_path(path)
	var temp_abs:=ProjectSettings.globalize_path(temp)
	var backup_abs:=target_abs+".bak"
	if FileAccess.file_exists(path):
		var previous:=_read(path)
		var validator=State.new()
		if not previous.is_empty() and validator.restore(previous):
			if FileAccess.file_exists(path+".bak"):
				DirAccess.remove_absolute(backup_abs)
			if DirAccess.rename_absolute(target_abs,backup_abs)!=OK:
				return false
		else:
			# Preserve an unreadable file rather than destroying it.
			var corrupt_abs:=target_abs+".corrupt"
			if FileAccess.file_exists(path+".corrupt"):
				DirAccess.remove_absolute(corrupt_abs)
			if DirAccess.rename_absolute(target_abs,corrupt_abs)!=OK:
				return false
	var ok:=DirAccess.rename_absolute(temp_abs,target_abs)==OK
	if ok:
		last_saved_at=now
	return ok

func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file:=FileAccess.open(path,FileAccess.READ)
	if file==null:
		return {}
	var json := JSON.new()
	var status := json.parse(file.get_as_text())
	file.close()
	return json.data if status == OK and json.data is Dictionary else {}

## 读取后立即把已结算状态写回，并以本次打开时间作为新基准，避免重复领取。
## 无效或倒退时钟不产生离线收益。离线最多 8 小时，研究完成后不自动购买下一项。
func load_and_settle(state, path: String=DEFAULT_PATH, now: float=-1.0) -> Dictionary:
	if now<0:
		now=Time.get_unix_time_from_system()
	var data:=_read(path)
	var exists:=FileAccess.file_exists(path) or FileAccess.file_exists(path+".bak")
	var restored: bool=not data.is_empty() and state.restore(data)
	var used_backup:=false
	if not restored:
		data=_read(path+".bak")
		restored=not data.is_empty() and state.restore(data)
		used_backup=restored
	if not restored:
		state.reset()
		return {"loaded":false,"damaged":exists,"saved":false,"elapsed":0.0,"credited":0.0,"gained":{},"finished":[]}
	last_saved_at=float(data.timestamp)
	var elapsed:=maxf(0.0,now-float(data.timestamp))
	var credited:=minf(elapsed,float(Catalog.OFFLINE_LIMIT))
	var result: Dictionary=state.advance(credited)
	result["loaded"]=true
	result["damaged"]=used_backup
	result["elapsed"]=elapsed
	result["credited"]=credited
	# Do not award the same time twice after moving the wall clock backwards.
	result["saved"]=save(state,path,maxf(now,float(data.timestamp)))
	return result
