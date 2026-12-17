extends RefCounted
## 固定步长实时模拟：UI 只读状态。原回合制引擎保留在 battle.gd。
const Config = preload("res://scripts/strategy/strategy_data.gd")
const STEP = 0.05
const WIDTH = 1000.0
const HEIGHT = 390.0
const LIMIT = 150.0
const ORDERS = [
	{"id":"attack","name":"小的们，上！","cost":0,"desc":"恢复主动进攻"},
	{"id":"hold","name":"抱紧大腿！","cost":0,"desc":"向护法集结，防御减伤"},
	{"id":"rally","name":"给爷撑住！","cost":3,"desc":"全军士气 +25"},
	{"id":"retreat","name":"风紧，扯呼！","cost":0,"desc":"全军撤离，结束征战"},
	{"id":"focus","name":"揍那个大的！","cost":2,"desc":"集火当前最强敌人 8秒"},
	{"id":"divine","name":"妖王显灵！","cost":4,"desc":"全军治疗、护甲；需妖术科技"}
]
class Fighter extends RefCounted:
	var id:=0
	var resident_id:=-1
	var kind:=""
	var name:=""
	var glyph:=""
	var side:=0
	var color:=Color.WHITE
	var role:=""
	var skills: Array[StringName]=[]
	var level:=1
	var max_hp:=1.0
	var hp:=1.0
	var attack:=1.0
	var attack_count:=1
	var armor:=0.0
	var fury:=0.0
	var speed:=50.0
	var reach:=55.0
	var interval:=1.0
	var cooldown:=0.0
	var support_cd:=3.0
	var pos:=Vector2.ZERO
	var home:=Vector2.ZERO
	var morale:=75.0
	var root:=0.0
	var poison:=0.0
	var poison_time:=0.0
	var poison_clock:=0.0
	var charged:=false
	var revived:=false
	var revived_ally:=false
	var down:=false
	var escaped:=false
	var fleeing:=false
	var hit_flash:=0.0

	func standing() -> bool:
		return not down and not escaped and hp>0.0

var units: Array[Fighter]=[]
var effects: Array[Dictionary]=[]
var techs: Array[String]=[]
var recovery:=0
var outcome:=""
var elapsed:=0.0
var accumulator:=0.0
var command:=5.0
var order:="attack"
var order_clock:=0.0
var focus_id:=-1
var retreating:=false
var logs: Array[String]=[]
var ally_down:=0
var enemy_down:=0

func setup(crew: Array[Dictionary], enemies: Array, researched: Array[String], stage: int, formation: String) -> void:
	units.clear()
	effects.clear()
	logs.clear()
	techs=researched.duplicate()
	recovery=stage
	outcome=""
	elapsed=0.0
	accumulator=0.0
	command=5.0
	order="attack"
	order_clock=0.0
	focus_id=-1
	retreating=false
	ally_down=0
	enemy_down=0
	var ordered:=crew.duplicate()
	# 将重甲放在最前方，不同阵型改变开局位置而非固定轨道。
	ordered.sort_custom(func(a,b): return _rank(a.kind)<_rank(b.kind))
	for i in range(ordered.size()):
		var resident: Dictionary=ordered[i]
		var template: MonsterData=Config.monster(resident.kind)
		var u:=Fighter.new()
		u.id=units.size()+1
		u.resident_id=resident.id
		u.kind=resident.kind
		u.name=template.display_name
		u.glyph=template.glyph
		u.role=String(template.role)
		u.skills.assign(template.skills)
		u.color=template.color
		u.level=resident.level
		u.max_hp=template.max_hp*(1.0+0.1*(u.level-1))*(1.15 if "body" in techs else 1.0)
		u.hp=maxf(1.0,u.max_hp*float(resident.health))
		u.attack=template.attack+(u.level-1)*1.5+stage*1.5
		u.attack_count=template.attack_count
		u.morale=clampf(float(resident.morale)+stage*5.0,10,100)
		if u.role=="坦克":
			u.armor=15.0 if u.kind=="bull_king" else 8.0
			if "body" in techs:
				u.armor+=5.0
		_apply_profile(u)
		var y:=HEIGHT*0.5+(float(i%5)-float(mini(5,ordered.size())-1)*0.5)*66.0
		var x:=200.0-float(i/5)*45.0 if _rank(u.kind)==0 else 145.0-float(i/5)*40.0
		if formation=="charge" and u.kind in ["boar","tiger","golden_eagle"]:
			x=245.0
		if formation=="trap" and u.role=="坦克":
			y=55.0 if i%2==0 else HEIGHT-55.0
		if formation=="trap" and u.kind=="spider":
			x=180.0
		u.pos=Vector2(x,clampf(y,28,HEIGHT-28))
		u.home=u.pos
		units.append(u)
	for i in range(enemies.size()):
		var info: Dictionary=Config.Data.HEROES[int(enemies[i])]
		var u:=Fighter.new()
		u.id=units.size()+1
		u.side=1
		u.kind=info.id
		u.name=info.name
		u.glyph=info.glyph
		u.role=info.name
		u.color=Color(info.color)
		u.max_hp=float(info.hp)*(1.0+stage*0.08)
		u.hp=u.max_hp
		u.attack=float(info.atk)*(1.0+stage*0.04)
		u.morale=78.0
		if u.kind=="boss":
			u.morale=100
			u.armor=18
		_apply_profile(u)
		var x:=805.0+float(i/5)*45.0
		if u.kind in ["healer","talisman"]:
			x+=55.0
		u.pos=Vector2(x,clampf(HEIGHT*0.5+(float(i%5)-float(mini(5,enemies.size())-1)*0.5)*66.0,30,HEIGHT-30))
		u.home=u.pos
		units.append(u)
	_note("妖族与天庭相遇，双方自动交战。")

func _rank(kind: String) -> int:
	if kind in ["bull_king","black_bear"]:
		return 0
	if kind in ["boar","tiger","golden_eagle","skeleton"]:
		return 1
	return 2

func _apply_profile(u: Fighter) -> void:
	var profile: Array=Config.PROFILES[u.kind]
	u.speed=profile[0]*0.47
	u.reach=profile[1]
	u.interval=profile[2]*2.8
	u.cooldown=0.15+float(u.id%4)*0.09

func _note(message: String) -> void:
	logs.push_front(message)
	if logs.size()>7:
		logs.pop_back()

func can_order(id: String) -> bool:
	if not outcome.is_empty() or retreating:
		return false
	for option in ORDERS:
		if option.id==id:
			return command>=float(option.cost) and (id!="divine" or ("spell" in techs and recovery>=1))
	return false

func issue(id: String) -> bool:
	if not can_order(id):
		return false
	for option in ORDERS:
		if option.id!=id:
			continue
		command-=float(option.cost)
		_note(option.name)
		match id:
			"attack","hold":
				order=id
			"rally":
				for u in units:
					if u.side==0 and u.standing():
						u.morale=minf(100,u.morale+25)
						if u.morale>=25:
							u.fleeing=false
			"retreat":
				retreating=true
				for u in units:
					if u.side==0 and u.standing():
						u.fleeing=true
			"focus":
				var strongest: Fighter=null
				for u in units:
					if u.side==1 and u.standing() and not u.fleeing and (strongest==null or u.max_hp>strongest.max_hp):
						strongest=u
				if strongest!=null:
					focus_id=strongest.id
					order_clock=8.0
					order="attack"
			"divine":
				for u in units:
					if u.side==0 and u.standing():
						u.hp=minf(u.max_hp,u.hp+12+recovery*3)
						u.armor=minf(24,u.armor+8)
						_fx(u,u,"+祝福","6d9a74")
		return true
	return false

func advance(delta: float) -> void:
	if not outcome.is_empty():
		return
	accumulator+=maxf(0.0,delta)
	while accumulator+0.00001>=STEP and outcome.is_empty():
		accumulator-=STEP
		_tick(STEP)

func _tick(delta: float) -> void:
	elapsed+=delta
	command=minf(8.0,command+delta*0.10)
	order_clock=maxf(0.0,order_clock-delta)
	for effect in effects:
		effect.life-=delta
	effects=effects.filter(func(e): return e.life>0.0)
	# 先更新状态，后执行动作，避免画面帧率影响结算。
	for u in units:
		u.hit_flash=maxf(0.0,u.hit_flash-delta)
		if not u.standing():
			continue
		u.cooldown=maxf(0,u.cooldown-delta)
		u.support_cd=maxf(0,u.support_cd-delta)
		u.root=maxf(0,u.root-delta)
		if u.poison_time>0:
			u.poison_time-=delta
			u.poison_clock+=delta
			if u.poison_clock>=2.0:
				u.poison_clock-=2.0
				_hurt(null,u,u.poison,true)
		if u.morale<18.0 and u.kind!="boss" and not u.fleeing:
			u.fleeing=true
			_note("%s慌了神，往营地跑！" % u.name)
	for u in units:
		if u.standing():
			_act(u,delta)
	_separate(delta)
	var allies:=0
	var enemies:=0
	for u in units:
		if u.standing() and (not u.fleeing or (u.side==0 and retreating)):
			if u.side==0:
				allies+=1
			else:
				enemies+=1
	if retreating and allies==0:
		outcome="retreated"
	elif not retreating and allies==0:
		outcome="lost"
	elif not retreating and enemies==0:
		outcome="won"
	elif elapsed>=LIMIT:
		outcome="retreated" if retreating else "lost"
	if not outcome.is_empty():
		_note("战斗结束：%s。" % ("大获全胜" if outcome=="won" else "回家休养"))

func _nearest_enemy(u: Fighter) -> Fighter:
	var target: Fighter=null
	var distance:=INF
	for other in units:
		if other.side==u.side or not other.standing() or other.fleeing:
			continue
		if u.side==0 and order_clock>0 and other.id==focus_id:
			return other
		var d:=u.pos.distance_squared_to(other.pos)
		# 疾袭优先寻找敌方后排；其余单位取最近目标。
		if &"dive" in u.skills and other.kind in ["healer","talisman"]:
			d*=0.35
		if d<distance:
			distance=d
			target=other
	return target

func _protector(u: Fighter) -> Fighter:
	for ally in units:
		if ally.side==u.side and ally.kind=="bull_king" and ally.standing() and not ally.fleeing:
			return ally
	return null

func _act(u: Fighter, delta: float) -> void:
	if u.fleeing:
		if u.root<=0:
			u.pos.x+=(-1.0 if u.side==0 else 1.0)*u.speed*1.65*delta
		if u.pos.x<22 or u.pos.x>WIDTH-22:
			u.escaped=true
		return
	var protector:=_protector(u)
	if protector!=null and protector!=u and protector.pos.distance_to(u.pos)<145:
		u.morale=minf(100,u.morale+delta*0.8)
	if u.support_cd<=0:
		u.support_cd=9.0
		if &"bull_armor" in u.skills:
			u.armor=minf(24,u.armor+5)
			for ally in units:
				if ally!=u and ally.side==0 and ally.standing() and u.pos.distance_to(ally.pos)<145:
					ally.armor=minf(20,ally.armor+3)
		if &"bone_rebirth" in u.skills and not u.revived_ally:
			for ally in units:
				if ally!=u and ally.side==u.side and ally.down and not ally.revived and ally.pos.distance_to(u.pos)<170:
					ally.down=false
					ally.revived=true
					ally.hp=ally.max_hp*(0.6 if "soul" in techs else 0.35)
					ally.morale=50
					ally.fleeing=false
					u.revived_ally=true
					_fx(u,ally,"复生","8874a6")
					_note("白骨精把队友重新拼了起来。")
					break
	if &"spring" in u.skills or u.kind=="healer":
		var wounded: Fighter=null
		for ally in units:
			if ally.side==u.side and ally.standing() and not ally.fleeing and ally.hp<ally.max_hp-1.0:
				if wounded==null or ally.hp/ally.max_hp<wounded.hp/wounded.max_hp:
					wounded=ally
		if wounded!=null:
			if u.pos.distance_to(wounded.pos)<=u.reach:
				if u.cooldown<=0:
					var healed:=8.0+(4.0 if u.side==0 and "spell" in techs else 0.0)
					wounded.hp=minf(wounded.max_hp,wounded.hp+healed)
					u.cooldown=u.interval
					_fx(u,wounded,"+%d" % roundi(healed),"61976c")
				return
			_move(u,wounded.pos,u.reach*0.8,delta)
			return
	var target:=_nearest_enemy(u)
	if target==null:
		return
	if u.side==0 and order=="hold":
		var anchor:=protector.pos if protector!=null and protector!=u else u.home
		if u.pos.distance_to(anchor)>115.0:
			_move(u,anchor,86,delta)
			return
		if u.pos.distance_to(target.pos)>u.reach:
			return
	if u.pos.distance_to(target.pos)>u.reach:
		_move(u,target.pos,u.reach*0.87,delta)
		return
	if u.cooldown>0:
		return
	var damage:=u.attack*0.85+u.fury
	u.fury=0
	u.cooldown=u.interval*(0.85 if u.morale>=85 else (1.3 if u.morale<40 else 1.0))
	if u.kind=="boar" and not u.charged:
		u.charged=true
		damage+=8
		target.pos.x=minf(WIDTH-25,target.pos.x+25)
		target.root=maxf(target.root,0.5)
		_fx(u,target,"冲撞","d89851")
	for i in range(u.attack_count):
		if target.standing():
			_attack(u,target,damage)
	if target.standing() and &"poison" in u.skills:
		target.poison=3.0+(2.0 if "poison" in techs else 0.0)
		target.poison_time=4.0
		if &"web" in u.skills:
			target.root=maxf(target.root,0.8+(1.0 if "poison" in techs else 0.0))

func _move(u: Fighter, dest: Vector2, distance: float, delta: float) -> void:
	if u.root>0:
		return
	var offset:=dest-u.pos
	if offset.length()<=distance:
		return
	var speed:=u.speed*(0.75 if u.morale<40 else 1.0)
	var step:=minf(speed*delta,offset.length()-distance)
	u.pos+=offset.normalized()*step
	u.pos=u.pos.clamp(Vector2(23,23),Vector2(WIDTH-23,HEIGHT-23))

func _separate(delta: float) -> void:
	for i in range(units.size()):
		var a:=units[i]
		if not a.standing() or a.fleeing:
			continue
		for j in range(i+1,units.size()):
			var b:=units[j]
			if not b.standing() or b.fleeing:
				continue
			var offset:=a.pos-b.pos
			var d:=offset.length()
			if d<29:
				var normal:=offset.normalized() if d>0.01 else Vector2(0,1)
				var push:=normal*minf(10.0,(29.0-d)*delta*4.0)
				a.pos=(a.pos+push).clamp(Vector2(23,23),Vector2(WIDTH-23,HEIGHT-23))
				b.pos=(b.pos-push).clamp(Vector2(23,23),Vector2(WIDTH-23,HEIGHT-23))

func _attack(attacker: Fighter, target: Fighter, damage: float) -> void:
	var actual:=damage*(0.8 if target.side==0 and order=="hold" else 1.0)
	if target.kind=="body":
		actual*=0.8
	for guard in units:
		if guard!=target and guard.side==target.side and guard.standing() and not guard.fleeing and &"guard_ally" in guard.skills and guard.pos.distance_to(target.pos)<78:
			var share:=actual*0.4
			actual-=share
			_hurt(attacker,guard,share)
			break
	_hurt(attacker,target,actual)

func _hurt(attacker: Fighter, target: Fighter, damage: float, true_damage: bool=false) -> void:
	if not target.standing():
		return
	var absorbed:=minf(target.armor,damage) if not true_damage else 0.0
	target.armor-=absorbed
	if &"bull_fury" in target.skills:
		target.fury=minf(8,target.fury+absorbed)
	var hp_loss:=maxf(0,damage-absorbed)
	target.hp=maxf(0,target.hp-hp_loss)
	target.morale=maxf(0,target.morale-hp_loss/target.max_hp*19.0)
	target.hit_flash=0.13
	_fx(attacker,target,("护甲" if hp_loss<=0 else "-%d" % ceili(hp_loss)),"b56855" if hp_loss>0 else "7d90a5")
	if target.hp<=0:
		target.down=true
		if target.side==0:
			ally_down+=1
		else:
			enemy_down+=1
		for ally in units:
			if ally.side==target.side and ally.standing() and ally.pos.distance_to(target.pos)<180:
				ally.morale=maxf(0,ally.morale-12)
		if attacker!=null and &"hunt" in attacker.skills:
			attacker.attack+=2.0

func _fx(actor: Fighter, target: Fighter, label: String, color: String) -> void:
	effects.append({"from":actor.pos if actor!=null else target.pos,"to":target.pos,"text":label,"color":Color(color),"life":0.65})
	if effects.size()>70:
		effects.pop_front()
