extends RefCounted
const Config = preload("res://scripts/strategy/strategy_data.gd")
const Combat = preload("res://scripts/strategy/realtime_battle.gd")
const PRODUCTION_TIME = 6.0
const RESEARCH_TIME = 9.0
const MAX_POPULATION = 15
var resources: Dictionary
var workers: Array[Dictionary] = []
var researched: Array[String] = []
var captured: Array[String] = []
var stage := 0
var formation := "defense"
var next_id := 1
var production_clock := 0.0
var research_id := ""
var research_clock := 0.0
var battle
var site_index := -1
var result := ""
var won := false
var logs: Array[String] = []
var last_reward: Dictionary = {}

func reset() -> void:
	resources = {"spirit":35,"crystal":12,"food":14,"soul":0,"relic":0}
	workers.clear()
	researched.clear()
	captured.clear()
	logs.clear()
	stage=0
	formation="defense"
	next_id=1
	production_clock=0.0
	research_id=""
	research_clock=0.0
	battle=null
	site_index=-1
	result=""
	won=false
	last_reward={}
	_add_worker("bull_king","army")
	_add_worker("black_bear","army")
	_add_worker("boar","army")
	_add_worker("spider","army")
	_add_worker("carp","army")
	_add_worker("black_bear","crystal")
	_add_worker("carp","spirit")
	_add_worker("skeleton","food")
	_add_worker("tiger","rest")
	_note("小妖们先安家，再帮妖王想办法破封。")

func _note(message: String) -> void:
	logs.push_front(message)
	if logs.size()>9:
		logs.pop_back()

func _add_worker(kind: String, job: String) -> void:
	workers.append({"id":next_id,"kind":kind,"job":job,"health":1.0,"morale":75.0,"xp":0})
	next_id+=1

func get_worker(id: int) -> Dictionary:
	for unit in workers:
		if unit.id==id:
			return unit
	return {}

func active() -> bool:
	return battle!=null and result.is_empty()

func level(unit: Dictionary) -> int:
	return mini(3,1+int(unit.xp/3.0))

func count_job(job: String) -> int:
	var count:=0
	for unit in workers:
		if unit.job==job:
			count+=1
	return count

func army_cap() -> int:
	return 10 if "formation" in researched else 7

func ready_army() -> Array[Dictionary]:
	var army: Array[Dictionary] = []
	for unit in workers:
		if unit.job=="army" and unit.health>=0.4 and unit.morale>=25:
			army.append(unit)
	return army

func can_assign(id: int, job: String) -> bool:
	var unit:=get_worker(id)
	if active() or won or unit.is_empty() or unit.job==job or job not in ["spirit","crystal","food","rest","army"]:
		return false
	if unit.kind=="bull_king" and job not in ["army","rest"]:
		return false
	return job!="army" or count_job("army")<army_cap()

func assign_job(id: int, job: String) -> bool:
	if not can_assign(id,job):
		return false
	get_worker(id).job=job
	return true

func can_pay(cost: Dictionary) -> bool:
	for key in cost:
		if int(resources.get(key,0))<int(cost[key]):
			return false
	return true

func _pay(cost: Dictionary) -> void:
	for key in cost:
		resources[key]-=cost[key]

func _gain(amounts: Dictionary) -> void:
	for key in amounts:
		resources[key]=mini(200, int(resources.get(key,0))+int(amounts[key]))

func recruit_cost(kind: String) -> Dictionary:
	return {"spirit":6,"food":4} if kind in ["black_bear","boar","tiger","golden_eagle"] else {"spirit":5,"food":3}

func can_recruit(kind: String) -> bool:
	return not active() and not won and workers.size()<MAX_POPULATION and kind in Config.recruit_ids() and can_pay(recruit_cost(kind))

func recruit(kind: String) -> bool:
	if not can_recruit(kind):
		return false
	_pay(recruit_cost(kind))
	_add_worker(kind,"rest")
	_note("%s搬进了妖村。" % Config.monster(kind).display_name)
	return true

func production() -> Dictionary:
	var amount={"spirit":0,"crystal":0,"food":0}
	for worker in workers:
		var job: String = worker.job
		if not amount.has(job) or worker.health<0.4:
			continue
		var bonus: bool = (worker.kind=="carp" and job=="spirit") or (worker.kind=="black_bear" and job=="crystal") or (worker.kind=="skeleton" and job=="food")
		amount[job]+=3 if bonus else 2
	for i in range(3):
		if Config.SITES[i].id in captured:
			amount[["spirit","crystal","food"][i]]+=3
	return amount

func _produce() -> void:
	_gain(production())
	for unit in workers:
		if unit.job=="rest":
			unit.health=minf(1.0,unit.health+0.25)
			unit.morale=maxf(unit.morale,minf(90.0,unit.morale+12.0))

func can_research(id: String) -> bool:
	if active() or won or not research_id.is_empty() or id in researched:
		return false
	for tech in Config.TECHS:
		if tech.id==id:
			return can_pay(tech.cost)
	return false

func start_research(id: String) -> bool:
	if not can_research(id):
		return false
	for tech in Config.TECHS:
		if tech.id==id:
			_pay(tech.cost)
			research_id=id
			research_clock=0.0
			_note("塔里开始研究%s。" % tech.name)
			return true
	return false

func can_offer() -> bool:
	return not active() and not won and stage<Config.OFFERINGS.size() and can_pay(Config.OFFERINGS[stage])

func offer() -> bool:
	if not can_offer():
		return false
	_pay(Config.OFFERINGS[stage])
	stage+=1
	_note("%s！妖王赐福：全军基础攻击与初始士气提高。" % Config.STAGES[stage])
	return true

func can_formation(value: String) -> bool:
	return not active() and not won and value in ["defense","charge","trap"] and (value=="defense" or "formation" in researched)

func set_formation(value: String) -> bool:
	if not can_formation(value):
		return false
	formation=value
	return true

func site_unlocked(index: int) -> bool:
	return index>=0 and index<Config.SITES.size() and (index==0 or (index<3 and Config.SITES[index-1].id in captured) or (index==3 and captured.size()==3 and stage==3))

func can_launch(index: int) -> bool:
	return not active() and not won and site_unlocked(index) and ready_army().size()>=3 and can_pay({"food":2})

func launch(index: int) -> bool:
	if not can_launch(index):
		return false
	_pay({"food":2})
	site_index=index
	result=""
	last_reward={}
	battle=Combat.new()
	var crew: Array[Dictionary] = []
	for unit in ready_army():
		var copy:=unit.duplicate()
		copy["level"]=level(unit)
		crew.append(copy)
	battle.setup(crew,Config.SITES[index].squad,researched,stage,formation)
	_note("军团出征：%s。" % Config.SITES[index].name)
	return true

func advance(delta: float) -> void:
	if won:
		return
	# 工人仍在后方劳动；休养中的出征者不会同时生产。
	production_clock+=maxf(0.0,delta)
	while production_clock>=PRODUCTION_TIME:
		production_clock-=PRODUCTION_TIME
		_produce()
	if not research_id.is_empty():
		research_clock+=delta
		if research_clock>=RESEARCH_TIME:
			researched.append(research_id)
			_note("研究完成，新的战斗能力已解锁！")
			research_id=""
			research_clock=0.0
	if active():
		battle.advance(delta)
		if not battle.outcome.is_empty():
			_finish_battle()

func _finish_battle() -> void:
	if not result.is_empty() or battle==null:
		return
	result=battle.outcome
	for fighter in battle.units:
		if fighter.side!=0:
			continue
		var unit:=get_worker(fighter.resident_id)
		if unit.is_empty():
			continue
		unit.health=clampf(fighter.hp/fighter.max_hp,0.15,1.0)
		unit.morale=clampf(fighter.morale + (8 if result=="won" else -8),15,100)
		unit.xp+=(2 if result=="won" else 1)
		if unit.health<0.65 or unit.morale<40:
			unit.job="rest"
	if result=="won":
		var site: Dictionary=Config.SITES[site_index]
		if site_index==3:
			won=true
			_note("妖王破封！小妖们终于可以安心回家吃饭。")
		elif site.id not in captured:
			captured.append(site.id)
			last_reward=site.reward.duplicate()
			_gain(last_reward)
			_note("占领%s，获得长期资源和破封灵物。" % site.name)
		else:
			last_reward={"soul":2,"crystal":2}
			_gain(last_reward)
	else:
		_note("小妖们撤回妖村，伤员进入食堂休养。")
