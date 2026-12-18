extends SceneTree
const C=preload("res://scripts/catalog.gd")
const Plans=preload("res://scripts/blueprints.gd")
const Village=preload("res://scripts/village.gd")
const Store=preload("res://scripts/storage.gd")
var checks:=0
var errors:=0
var path:="user://draft_test_%d.save" % Time.get_ticks_usec()

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		push_error(label)
		errors+=1

func _initialize() -> void:
	drafts()
	milestones()
	production()
	orders_and_batches()
	for suffix in ["",".tmp",".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print(checks," blueprint checks, ",errors," errors")
	quit(1 if errors else 0)

func drafts() -> void:
	var variants:={}
	var reachable:={}
	for seed_value in 100:
		var plans:=Plans.new(seed_value)
		var first:=plans.offer.duplicate()
		check(first==Plans.new(seed_value).offer and plans.available()==2,"seeded opening")
		variants[str(first)]=true
		check(plans.blessing_offer().is_empty(),"no early cornerstone")
		for id in 10: plans.earn(id)
		check(plans.available()==8 and plans.offer==first,"queued rewards preserve choices")
		check(not plans.choose(C.MILL),"cannot choose outside offer")
		for i in 8:
			var offer:=plans.offer.duplicate()
			for k in offer: reachable[k]=true
			check(offer.size()==3 and offer[0]!=offer[1] and offer[0]!=offer[2] and offer[1]!=offer[2],"three distinct choices")
			for k in offer: check(not plans.is_open(k),"no repeat")
			if i<2: check(offer[0] in Plans.GROUPS[0] and offer[1] in Plans.GROUPS[1] and offer[2] in Plans.GROUPS[2],"early needs")
			if i>=6: check(offer.all(func(k):return k>=C.TAVERN),"advanced only")
			check(plans.refresh() and not plans.refresh(),"one refresh")
			check(plans.offer.all(func(k):return k not in offer and not plans.is_open(k)),"replacement options")
			var chosen:int=plans.offer[2]
			check(plans.choose(chosen) and not plans.choose(chosen),"exactly one pick")
		check(plans.offer.is_empty() and plans.available()==0 and not plans.refresh(),"eight rounds only")
		for i in 2:
			var boon:int=plans.blessing_offer()[0]
			check(plans.bless(boon) and not plans.bless(boon),"two unique boons")
		check(plans.blessing_offer().is_empty(),"no further boons")
	check(variants.size()>5 and reachable.size()==25,"all plans offered")

func milestones() -> void:
	var s:=Village.new(85)
	var a:=Vector2i(27,31)
	var b:=Vector2i(35,30)
	var first:=s.plans.offer.duplicate()
	var before:=s.stock.duplicate()
	check(not s.place(a,first[0]) and s.stock==before,"reject locked before spending")
	check(s.place(a,C.SAW) and s.place(b,C.MINE),"start first sites")
	check(s.plans.completed.is_empty() and s.plans.available()==2,"no credit before completion")
	s.advance(12)
	check(s.plans.available()==3 and s.plans.offer==first,"second reward on completion")
	check(s.demolish(a) and s.place(a,C.SAW),"rebuild")
	s.advance(12)
	check(s.plans.completed.size()==2 and s.plans.available()==3,"no duplicate credit")
	check(s.place(Vector2i(32,35),C.HUT) and s.place(Vector2i(35,35),C.FARM),"third and fourth sites")
	s.advance(12)
	check(s.plans.available()==4,"fourth reward")
	check(Store.write(s,path),"save outstanding choices")
	var f:=FileAccess.open(path,FileAccess.READ)
	var d:Dictionary=f.get_var(false)
	f.close()
	d.stock=d.stock.slice(0,6)
	d.format=1
	d.erase("plans")
	f=FileAccess.open(path,FileAccess.WRITE)
	f.store_var(d)
	f.close()
	var old=Store.read_slot(path)
	check(old!=null and old.plans.available()==4 and old.plans.offer==first,"v0.4 migration credits existing sites")
	d.format=2
	d.plans={"learned":[C.FORESTER],"completed":[C.SAW,C.MINE,C.HUT,C.FARM],"offer":[C.QUARRY,C.CHARCOAL,C.LODGE]}
	f=FileAccess.open(path,FileAccess.WRITE)
	f.store_var(d)
	f.close()
	old=Store.read_slot(path)
	check(old!=null and old.plans.learned==d.plans.learned and old.plans.offer==d.plans.offer,"v0.5 keep learned and pending")
	check(s.plans.choose(first[0]) and s.plans.refresh(),"take first plan and reroll")
	var pos:=Vector2i(32,30)
	check(s.place(pos,first[0]) and s.demolish(b),"save construction and remembered milestone")
	check(Store.write(s,path),"save plans")
	var saved=Store.read_slot(path)
	check(saved.plans.snapshot()==s.plans.snapshot() and saved.sites.has(pos),"restore learned and pending")
	saved.advance(14)
	check(saved.sites[pos].left==0 and saved.plans.completed.size()==5,"finish saved special building")
	var next:int=s.plans.offer[1]
	check(saved.plans.choose(next) and s.plans.choose(next) and saved.plans.offer==s.plans.offer,"same next round after loading")
	f=FileAccess.open(path,FileAccess.READ)
	d=f.get_var(false)
	f.close()
	d.plans.offer[1]=d.plans.offer[0]
	f=FileAccess.open(path,FileAccess.WRITE)
	f.store_var(d)
	f.close()
	check(Store._read(path)==null and Store.read_slot(path)!=null,"reject corrupt draft and use backup")

func production() -> void:
	var tested:=[]
	for kind in range(C.ROAD+1,C.SEAL):
		var b:Dictionary=C.BUILDINGS[kind]
		var recipes:Array=C.RECIPES.get(kind,[])
		for index in maxi(1,recipes.size()):
			var s:=Village.new(42)
			var p:=Vector2i(35,35) if kind==C.PADDY else Vector2i(32,30)
			s.plans.learned.append(kind)
			s.stock.fill(50)
			s.heat=1000
			if b.has("land"):
				# The only target is 8 tiles away, beyond the basic camp's reach.
				for y in range(-7,8):
					for x in range(-7,8):
						var cell:=p+Vector2i(x,y)
						if s.map.tile(cell)==b.land: s.map.put(cell,0)
				s.map.put(p+Vector2i(8,0),b.land)
				s.map.rebuild(s.sites)
			check(s.place(p,kind) and s.beds()==0,"no benefit while building "+b.name)
			s.advance(12)
			check(s.sites[p].left==0,"built "+b.name)
			if kind==C.LODGE:
				check(s.beds()==6 and not s.assign(p,1),"housing with no jobs")
			elif kind==C.BANNER:
				check(s.people.size()==7,"new worker")
				s.demolish(p)
				check(s.place(p,kind),"rebuild banner")
				s.advance(12)
				check(s.people.size()==7,"no repeat recruit")
			else:
				var r:Dictionary=recipes[index]
				if index>0: check(s.toggle(p,0) and s.toggle(p,index),"switch")
				check(s.assign(p,1),"staff "+b.name)
				var stock:=s.stock.duplicate()
				for tick in 140:
					s.advance(0.25)
					if s.stock[r.out]!=stock[r.out]: break
				check(s.stock[r.out]==stock[r.out]+r.qty,"deliver one batch "+b.name+str(index))
				if r.input>=0: check(s.stock[r.input]==stock[r.input]-r.need,"correct input "+b.name)
			check(s.demolish(p) and s.beds()==0 and s.plans.is_open(kind),"retain plan after demolition")
			tested.append(kind)
	print("Checked ",tested.size()," production and passive building cases")

func orders_and_batches() -> void:
	var s:=Village.new(12)
	var p:=Vector2i(32,30)
	s.plans.offer=[C.FORESTER,C.CHARCOAL,C.MUSHROOM]
	check(s.plans.choose(C.CHARCOAL) and s.place(p,C.CHARCOAL),"select and place kiln")
	s.advance(12)
	s.heat=1000
	check(s.assign(p,1),"kiln staffed")
	s.toggle(p,0)
	s.toggle(p,1)
	var stone:int=s.stock[C.STONE]
	for i in 50:
		s.advance(0.25)
		if s.stock[C.STONE]<stone: break
	check(s.stock[C.STONE]==stone-4,"in flight alternate recipe")
	s.toggle(p,1)
	check(Store.write(s,path),"save disabled batch")
	var saved=Store.read_slot(path)
	check(saved!=null and saved.sites[p].enabled==0,"persist switch")
	saved.advance(20)
	check(saved.stock[C.BRICK]==3 and saved.stock[C.STONE]==stone-4,"finish exactly one disabled batch")
	check(s.assign(p,-1) and s.stock[C.STONE]==stone,"interrupted batch refunds its own input")
	s.toggle(p,0)
	s.toggle(p,1)
	s.assign(p,1)
	s.advance(25)
	check(s.stock[C.FUEL]>2 and s.stock[C.BRICK]>0,"round robin multiple outputs")
	s.stock[C.WOOD]=0
	var bricks:int=s.stock[C.BRICK]
	s.advance(15)
	check(s.stock[C.BRICK]>bricks,"skip missing input")
	s.stock[C.MEAT]=3
	check(s.sacrifice(C.MEAT) and not s.sacrifice(C.MEAT) and not s.sacrifice(C.POWER),"sacrifice once")
	s.plans.blessings=[2,5]
	s.stock[C.TOOL]=3
	check(s.sacrifice(C.TOOL) and s.stock[C.POWER]==11,"power boon")
	s.heat=1
	s.stock[C.JOY]=1
	s.advance(0.25)
	check(s.heat==280 and s.stock[C.JOY]==0,"fuel boon and joy")
	s.stock[C.FOOD]=0
	s.stock[C.CAP]=6
	s.hungry=6
	s.advance(0.25)
	check(s.hungry==0 and s.stock[C.CAP]==0,"alternative meal")
