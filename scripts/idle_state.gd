extends RefCounted
## 独立玩法模型。时间结算、资源、居民、研究和供奉不依赖界面。
const Catalog = preload("res://scripts/catalog.gd")
var resources: Dictionary = {}
var buildings: Dictionary = {}
var workers: Array[Dictionary] = []
var next_id := 1
var researched: Array[String] = []
var research_id := ""
var research_left := 0.0
var stage := 0
var logs: Array[String] = []

func reset() -> void:
	resources = {"spirit":45.0,"crystal":35.0,"food":30.0}
	buildings = {"spirit":1,"crystal":1,"food":1,"storage":1,"housing":1}
	workers.clear()
	next_id=1
	researched.clear()
	research_id=""
	research_left=0
	stage=0
	logs.clear()
	_add_worker("bear","crystal")
	_add_worker("boar","food")
	_add_worker("carp","spirit")
	_add_worker("bear","rest")
	_add_worker("boar","rest")
	_add_worker("spider","rest")
	note("小妖们安了家，想办法帮妖王恢复修为。")

func note(message: String) -> void:
	logs.push_front(message)
	if logs.size()>8:
		logs.pop_back()

func _add_worker(kind: String, job: String) -> void:
	workers.append({"id":next_id,"kind":kind,"job":job})
	next_id+=1

func worker(id: int) -> Dictionary:
	for resident in workers:
		if resident.id==id:
			return resident
	return {}

func count_job(job: String) -> int:
	var count:=0
	for resident in workers:
		if resident.job==job:
			count+=1
	return count

func slots(job: String) -> int:
	return int(buildings.get(job,0))+1 if job in Catalog.RESOURCE_IDS else population_limit()

func population_limit() -> int:
	return 6+3*int(buildings.get("housing",1))

func capacity() -> float:
	return 300.0*int(buildings.get("storage",1))

func can_pay(cost: Dictionary) -> bool:
	for key in cost:
		if not resources.has(key) or float(resources[key])+0.000001<float(cost[key]):
			return false
	return true

func _pay(cost: Dictionary) -> void:
	for key in cost:
		resources[key]=maxf(0.0,float(resources[key])-float(cost[key]))

func recruit_cost() -> Dictionary:
	return {"spirit":10,"food":12}

func can_recruit(kind: String) -> bool:
	return not Catalog.species(kind).is_empty() and workers.size()<population_limit() and can_pay(recruit_cost())

func recruit(kind: String) -> bool:
	if not can_recruit(kind):
		return false
	_pay(recruit_cost())
	_add_worker(kind,"rest")
	note("%s搬到妖村，正在休息。" % Catalog.species(kind).name)
	return true

func can_assign(id: int, job: String) -> bool:
	var resident:=worker(id)
	return not resident.is_empty() and resident.job!=job and (job=="rest" or (job in Catalog.RESOURCE_IDS and count_job(job)<slots(job)))

func assign(id: int, job: String) -> bool:
	if not can_assign(id,job):
		return false
	worker(id).job=job
	return true

func upgrade_cost(id: String) -> Dictionary:
	var definition:=Catalog.building(id)
	if definition.is_empty():
		return {}
	var cost: Dictionary={}
	for key in definition.cost:
		cost[key]=ceili(float(definition.cost[key])*pow(1.65,int(buildings[id])-1))
	return cost

func can_upgrade(id: String) -> bool:
	return buildings.has(id) and int(buildings[id])<Catalog.MAX_LEVEL and can_pay(upgrade_cost(id))

func upgrade(id: String) -> bool:
	if not can_upgrade(id):
		return false
	_pay(upgrade_cost(id))
	buildings[id]+=1
	note("%s升级至 Lv.%d。" % [Catalog.building(id).name,buildings[id]])
	return true

func rate_per_minute() -> Dictionary:
	var result={"spirit":0.0,"crystal":0.0,"food":0.0}
	for resident in workers:
		var job: String=resident.job
		if not result.has(job):
			continue
		var species:=Catalog.species(resident.kind)
		var affinity:=1.5 if species.job==job else (1.15 if resident.kind=="spider" else 1.0)
		var tech_multiplier:=1.0
		if (job=="spirit" and "spirit_flow" in researched) or (job=="crystal" and "ore_tools" in researched) or (job=="food" and "herbalism" in researched):
			tech_multiplier*=1.25
		if "logistics" in researched:
			tech_multiplier*=1.2
		result[job]+=float(Catalog.building(job).rate)*affinity*(1.0+0.5*(int(buildings[job])-1))*tech_multiplier*(1.0+0.1*stage)
	return result

func requirements_met(id: String) -> bool:
	var tech:=Catalog.tech(id)
	if tech.is_empty():
		return false
	for dependency in tech.requires:
		if dependency not in researched:
			return false
	return true

func can_research(id: String) -> bool:
	var tech:=Catalog.tech(id)
	return not tech.is_empty() and research_id.is_empty() and id not in researched and requirements_met(id) and can_pay(tech.cost)

func start_research(id: String) -> bool:
	if not can_research(id):
		return false
	var tech:=Catalog.tech(id)
	_pay(tech.cost)
	research_id=id
	research_left=float(tech.duration)
	note("开始研究：%s。" % tech.name)
	return true

func can_offer() -> bool:
	if stage>=Catalog.OFFERINGS.size():
		return false
	var offering: Dictionary=Catalog.OFFERINGS[stage]
	return offering.requires in researched and can_pay(offering.cost)

func offer() -> bool:
	if not can_offer():
		return false
	_pay(Catalog.OFFERINGS[stage].cost)
	stage+=1
	note("妖王%s！全村基础采集倍率提高。" % Catalog.STAGES[stage])
	return true

## 统一结算在线与离线时间。在研究完成处切分时间，后半段使用新产量。
## 返回实际入库差额（上限溢出不计入收益）与完成研究。
func advance(seconds: float) -> Dictionary:
	var duration:=maxf(0.0,seconds) if is_finite(seconds) else 0.0
	var before:=resources.duplicate()
	var finished: Array[String]=[]
	while duration>0.000001:
		var step:=minf(duration,research_left) if not research_id.is_empty() else duration
		if step>0:
			var rates:=rate_per_minute()
			for key in Catalog.RESOURCE_IDS:
				resources[key]=minf(capacity(),float(resources[key])+float(rates[key])*step/60.0)
			duration-=step
		if not research_id.is_empty():
			research_left=maxf(0.0,research_left-step)
			if research_left<=0.000001:
				var done:=research_id
				researched.append(done)
				finished.append(done)
				research_id=""
				research_left=0
				note("研究完成：%s。" % Catalog.tech_name(done))
		else:
			break
		if step<=0.0 and not research_id.is_empty():
			break
	var gained: Dictionary={}
	for key in Catalog.RESOURCE_IDS:
		gained[key]=maxf(0,float(resources[key])-float(before[key]))
	return {"gained":gained,"finished":finished}

func snapshot(timestamp: float) -> Dictionary:
	return {"version":Catalog.VERSION,"timestamp":timestamp,"resources":resources.duplicate(true),"buildings":buildings.duplicate(true),"workers":workers.duplicate(true),"next_id":next_id,"researched":researched.duplicate(),"research_id":research_id,"research_left":research_left,"stage":stage}

## 严格校验必须字段，再一次性替换。损坏存档不造成部分状态写入。
func restore(data: Dictionary) -> bool:
	if not _valid_number(data.get("version")) or int(data.version)!=Catalog.VERSION:
		return false
	if not _valid_number(data.get("timestamp")) or not data.get("resources") is Dictionary or not data.get("buildings") is Dictionary or not data.get("workers") is Array or not data.get("researched") is Array:
		return false
	if not _valid_number(data.get("next_id")) or not _valid_number(data.get("stage")) or not _valid_number(data.get("research_left")) or not data.get("research_id") is String:
		return false
	var restored_buildings: Dictionary={}
	for definition in Catalog.BUILDINGS:
		var value: Variant=data.buildings.get(definition.id)
		if not _valid_integer(value) or int(value)<1 or int(value)>Catalog.MAX_LEVEL:
			return false
		restored_buildings[definition.id]=int(value)
	var restored_resources: Dictionary={}
	for key in Catalog.RESOURCE_IDS:
		var value: Variant=data.resources.get(key)
		if not _valid_number(value) or float(value)<0 or float(value)>300.0*int(restored_buildings.storage)+0.001:
			return false
		restored_resources[key]=float(value)
	var restored_workers: Array[Dictionary]=[]
	var ids: Dictionary={}
	var counts={"spirit":0,"crystal":0,"food":0}
	var max_id:=0
	if data.workers.size()>6+3*int(restored_buildings.housing) or data.workers.is_empty():
		return false
	for entry in data.workers:
		if not entry is Dictionary or not _valid_integer(entry.get("id")) or not entry.get("kind") is String or not entry.get("job") is String:
			return false
		var id:=int(entry.id)
		if id<=0 or ids.has(id) or Catalog.species(entry.kind).is_empty() or (entry.job!="rest" and not counts.has(entry.job)):
			return false
		ids[id]=true
		max_id=maxi(max_id,id)
		if counts.has(entry.job):
			counts[entry.job]+=1
			if counts[entry.job]>int(restored_buildings[entry.job])+1:
				return false
		restored_workers.append({"id":id,"kind":entry.kind,"job":entry.job})
	var restored_tech: Array[String]=[]
	for id in data.researched:
		if not id is String or Catalog.tech(id).is_empty() or id in restored_tech:
			return false
		restored_tech.append(id)
	for id in restored_tech:
		for dependency in Catalog.tech(id).requires:
			if dependency not in restored_tech:
				return false
	if not _valid_integer(data.stage) or int(data.stage)<0 or int(data.stage)>Catalog.OFFERINGS.size() or not _valid_integer(data.next_id) or int(data.next_id)<=max_id:
		return false
	for i in range(int(data.stage)):
		if Catalog.OFFERINGS[i].requires not in restored_tech:
			return false
	var pending: String=data.research_id
	var left:=float(data.research_left)
	if pending.is_empty():
		if left!=0:
			return false
	else:
		var tech:=Catalog.tech(pending)
		if tech.is_empty() or pending in restored_tech or left<=0 or left>float(tech.duration):
			return false
		for dependency in tech.requires:
			if dependency not in restored_tech:
				return false
	resources=restored_resources
	buildings=restored_buildings
	workers=restored_workers
	researched=restored_tech
	next_id=int(data.next_id)
	stage=int(data.stage)
	research_id=pending
	research_left=left
	logs.clear()
	note("小妖们回到了自己的岗位。")
	return true

func _valid_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

func _valid_integer(value: Variant) -> bool:
	return _valid_number(value) and float(value)==floor(float(value))
