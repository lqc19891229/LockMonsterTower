extends SceneTree
## Run: godot --headless --path . --script res://tests/smoke.gd
const Battle = preload("res://scripts/battle.gd")
var failures = 0

func _initialize() -> void:
	_test_deployment()
	_test_transfer()
	_test_skills()
	_test_wave()
	_test_defeat()
	print("Smoke checks complete. Failures: ", failures)
	quit(1 if failures > 0 else 0)

func check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: ", label)
	else:
		push_error("FAIL: " + label)
		failures += 1

func _test_deployment() -> void:
	var b = Battle.new()
	b.reset(17)
	check(b.floors.size() == 9 and b.waiting.size() == 5,"initial nine floors and five demons")
	for i in range(4):
		check(b.deploy(0,0),"deploy within capacity")
	check(not b.deploy(0,0) and b.waiting.size() == 1,"reject full floor without consuming demon")
	check(not b.deploy(0,9),"reject invalid floor")
	var qi = b.qi
	check(b.generate() and b.qi == qi-b.spawn_cost,"generate consumes energy")
	check(b.recycle(0),"recycle restores energy")

func _test_transfer() -> void:
	var b = Battle.new()
	b.reset(23)
	b.start_wave()
	b.schedule.clear()
	b.auto_spawn = false
	b._spawn_hero(1)
	var hero = b.floors[0].heroes[0]
	hero.x = 0.06
	hero.hp = 160.0
	hero.poison = 2.0
	hero.poison_time = 8.0
	hero.curse = 0.15
	b.step(0.1)
	check(b.floors[0].heroes.is_empty() and b.floors[1].heroes.size() == 1,"hero moves from 1F to 2F")
	check(hero.hp < 160.0 and hero.hp > 150.0 and hero.poison_time > 0.0 and is_equal_approx(hero.curse,0.15),"health, poison and curse preserved")
	check(hero.entry > 0.0,"new floor entry delay")

func _test_skills() -> void:
	var b = Battle.new()
	b.reset(34)
	b.waiting.clear()
	var dead = b.make_demon(0,0)
	dead.skills = ["自爆","分裂"]
	var ghost = b.make_demon(4,1)
	ghost.skills = ["聚魂"]
	b.waiting = [dead,ghost]
	b.deploy(0,0)
	b.deploy(0,1)
	b._spawn_hero(0)
	var hero = b.floors[0].heroes[0]
	var initial_hp = hero.hp
	var initial_attack = ghost.atk
	dead.hp = 0.0
	b._resolve_deaths(0)
	check(b.floors[0].allies.size() == 2,"split on death")
	check("分裂" not in b.floors[0].allies[0].skills,"split cannot recurse")
	check(hero.hp < initial_hp,"death explosion deals damage")
	check(ghost.atk > initial_attack,"cross-floor soul gain")
	var revived = b.make_demon(0,1)
	revived.skills = ["不灭"]
	b.waiting.append(revived)
	b.deploy(0,3)
	revived.hp = 0.0
	b._resolve_deaths(3)
	check(revived.hp > 0.0 and revived.revived,"first revival")
	var blocked = b.make_demon(0,1)
	blocked.skills = ["不灭"]
	b.waiting.append(blocked)
	b.deploy(0,3)
	blocked.hp = 0.0
	blocked.killer = {"role":"佛修"}
	b._resolve_deaths(3)
	check(not b.floors[3].allies.has(blocked),"monk blocks revival")

func _test_wave() -> void:
	var b = Battle.new()
	b.reset(45)
	b.waiting.clear()
	for i in range(4):
		var u = b.make_demon(4,4)
		u.atk = 10000.0
		u.range = 1.0
		b.waiting.append(u)
		b.deploy(0,0)
	b.start_wave()
	for i in range(500):
		b.step(Battle.STEP)
		if b.state != "battle":
			break
	check(b.state == "reward" and b.wave_kills == b.wave_total and b.upgrades.size() == 3,"wave clears and offers three choices")
	check(b.choose_upgrade(0) and b.wave == 2 and b.state == "ready","upgrade advances wave")
	b.wave = Battle.MAX_WAVES
	b.start_wave()
	for i in range(1000):
		b.step(Battle.STEP)
		if b.state != "battle":
			break
	check(b.state == "won","final wave victory")

func _test_defeat() -> void:
	var b = Battle.new()
	b.reset(56)
	b.start_wave()
	b.king.hp = 0.0
	b.step(Battle.STEP)
	check(b.state == "lost","king death loses run")
