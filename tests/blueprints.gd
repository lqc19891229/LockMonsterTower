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
	for suffix in ["",".tmp",".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print(checks," blueprint checks, ",errors," errors")
	quit(1 if errors else 0)

func drafts() -> void:
	var variants:={}
	for seed_value in 100:
		var plans:=Plans.new(seed_value)
		var first:=plans.offer.duplicate()
		var same:=Plans.new(seed_value)
		check(first==same.offer,"seeded first draft")
		variants[str(first)]=true
		for k in [C.SAW,C.MINE,C.HUT,C.FARM]: plans.record(k)
		check(plans.available()==3 and plans.offer==first,"queued rewards preserve choices")
		check(not plans.choose(C.MILL),"cannot choose outside offer")
		for i in 3:
			var offer:=plans.offer.duplicate()
			check(offer.size()==3 and offer[0]!=offer[1] and offer[0]!=offer[2] and offer[1]!=offer[2],"three distinct choices")
			for k in offer: check(not plans.is_open(k),"no repeat")
			var chosen:int=offer[2] # exhaust the housing / food group twice
			check(plans.choose(chosen) and not plans.choose(chosen),"exactly one pick")
		check(plans.offer.is_empty() and plans.available()==0,"three rounds only")
	check(variants.size()>5,"varied villages")

func milestones() -> void:
	var s:=Village.new(85)
	var a:=Vector2i(27,31)
	var b:=Vector2i(35,30)
	var first:=s.plans.offer.duplicate()
	var before:=s.stock.duplicate()
	check(not s.place(a,first[0]) and s.stock==before,"reject locked before spending")
	check(s.place(a,C.SAW) and s.place(b,C.MINE),"start first sites")
	check(s.plans.completed.is_empty() and s.plans.available()==1,"no credit before completion")
	s.advance(12)
	check(s.plans.available()==2 and s.plans.offer==first,"second reward on completion")
	check(s.demolish(a) and s.place(a,C.SAW),"rebuild")
	s.advance(12)
	check(s.plans.completed.size()==2 and s.plans.available()==2,"no duplicate credit")
	check(s.place(Vector2i(32,35),C.HUT) and s.place(Vector2i(35,35),C.FARM),"third and fourth sites")
	s.advance(12)
	check(s.plans.available()==3,"third reward")
	check(Store.write(s,path),"save outstanding choices")
	var f:=FileAccess.open(path,FileAccess.READ)
	var d:Dictionary=f.get_var(false)
	f.close()
	d.format=1
	d.erase("plans")
	f=FileAccess.open(path,FileAccess.WRITE)
	f.store_var(d)
	f.close()
	var old=Store.read_slot(path)
	check(old!=null and old.plans.available()==3 and old.plans.offer==first,"v0.4 migration credits existing sites")
	check(s.plans.choose(first[0]),"take first plan")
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
	for seed_value in 100:
		for kind in Plans.new(seed_value).offer:
			if kind in tested: continue
			var s:=Village.new(seed_value)
			var b:Dictionary=C.BUILDINGS[kind]
			var p:=Vector2i(32,30)
			var start:=s.stock.duplicate()
			check(s.plans.choose(kind) and s.stock==start,"learning is free")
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
			else:
				check(s.assign(p,1),"staff "+b.name)
				var stock:=s.stock.duplicate()
				for tick in 100:
					s.advance(0.25)
					if s.stock[b.out]!=stock[b.out]: break
				check(s.stock[b.out]==stock[b.out]+b.qty,"deliver one batch "+b.name)
				if b.has("input"): check(s.stock[b.input]==stock[b.input]-b.need,"correct input "+b.name)
			check(s.demolish(p) and s.beds()==0 and s.plans.is_open(kind),"retain plan after demolition")
			tested.append(kind)
		if tested.size()==8: break
	check(tested.size()==8,"every plan reachable")
