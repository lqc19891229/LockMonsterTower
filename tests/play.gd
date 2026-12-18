extends SceneTree
const Village=preload("res://scripts/village.gd")
const C=preload("res://scripts/catalog.gd")
var s=Village.new(42)
var count:=0
var failed:=0
func check(ok:bool,label:String) -> void:
	count+=1
	if not ok:
		push_error(label)
		failed+=1

func _initialize() -> void:
	var seen=s.map.seen.count(1)
	print("initial cells ",seen)
	check(seen>200 and seen<4096,"visible area")
	check(not s.place(Vector2i.ZERO,C.HUT),"block fog")
	check(not s.place(C.HOME,C.HUT),"block overlap")
	check(not s.place(Vector2i(32,35),C.FARM),"need soil")
	var wood:=Vector2i(27,31)
	var stone:=Vector2i(35,30)
	var farm:=Vector2i(35,35)
	for pair in [[wood,C.SAW],[stone,C.MINE],[farm,C.FARM],[Vector2i(32,35),C.HUT],[Vector2i(30,35),C.HUT]]:
		check(s.place(pair[0],pair[1]),"build "+str(pair))
	s.advance(12)
	check(s.beds()==6,"housing")
	for p in [wood,wood,stone,stone,farm]: check(s.assign(p,1),"assign "+str(p))
	s.advance(75)
	print(s.stock.slice(0,6))
	check(s.stock[0]>10 and s.stock[1]>8 and s.stock[2]>24,"raw goods")
	check(s.map.seen.count(1)>seen,"open forest")
	check(s.hungry==0,"feed villagers")
	check(s.heat>0 and s.stock[5]<2,"automatic fuel")
	var mill:=Vector2i(30,30)
	var kiln:=Vector2i(32,30)
	var coal:=Vector2i(34,30)
	for pair in [[mill,C.MILL],[kiln,C.KILN],[coal,C.COAL]]:
		check(s.place(pair[0],pair[1]),"processing plant")
	s.advance(40)
	for p in [stone,wood,stone]: check(s.assign(p,-1),"return to construction")
	for p in [mill,kiln,coal]: check(s.assign(p,1),"process")
	s.advance(110)
	print(s.stock.slice(0,6))
	check(s.stock[3]>=8 and s.stock[4]>=6 and s.stock[5]>0,"processed goods")
	check(s.deliver() and not s.deliver(),"complete once")
	check(not s.demolish(C.HOME) and not s.demolish(Vector2i(35,32)),"protected buildings")
	check(s.demolish(mill) and s.builders()==2,"release staff")
	check(s.place(Vector2i(33,34),C.ROAD) and s.demolish(Vector2i(33,34)),"road")
	check(s.plans.learned.is_empty() and not s.rescue(),"no draft required to connect")
	for i in 10: check(s.sacrifice(C.STONE),"convert basic supplies")
	check(s.plans.fame()==10 and s.plans.is_open(C.SEAL),"reach level ten with base buildings")
	check(s.place(Vector2i(34,35),C.SEAL) and not s.rescue(),"must finish altar")
	s.advance(20)
	check(s.rescue() and not s.rescue() and s.stock[C.POWER]==0,"complete without drafting a single plan")
	s=Village.new()
	s.stock.fill(0)
	s.advance(75)
	check(s.heat==0 and s.hungry==6,"shortages")
	s.stock[0]=1
	s.stock[2]=6
	s.advance(1)
	check(s.heat>0 and s.hungry==0,"recovery")
	print(count," checks, ",failed," errors")
	quit(1 if failed else 0)
