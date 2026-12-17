extends SceneTree
## Sample full campaign uses only public actions, production, research and real battle.
const Campaign=preload("res://scripts/strategy/village_campaign.gd")
const Config=preload("res://scripts/strategy/strategy_data.gd")
var failed:=false
func _initialize() -> void:
	var g=Campaign.new()
	g.reset()
	# Grow a resource surplus, unlock formations and protection.
	g.advance(60)
	for id in ["body","poison","formation","spell"]:
		if not g.start_research(id):
			push_error("research failed: "+id)
			failed=true
		g.advance(12)
	g.offer()
	for kind in ["black_bear","boar","carp","tiger","skeleton","golden_eagle"]:
		g.recruit(kind)
	# Reassign the strongest rested residents before departure. Do not edit HP or money.
	g.advance(36)
	for u in g.workers:
		if u.job=="rest":
			g.assign_job(u.id,"army")
	g.set_formation("defense")
	for site in range(4):
		if site==2:
			g.start_research("soul")
		var attempt:=0
		while attempt<3 and not (site==3 and g.won) and (site==3 or Config.SITES[site].id not in g.captured):
			attempt+=1
			g.advance(30)
			for u in g.workers:
				if u.job=="rest":
					g.assign_job(u.id,"army")
			if not g.launch(site):
				push_error("launch refused site %d; stage %d crew %d" % [site,g.stage,g.ready_army().size()])
				failed=true
				break
			for t in range(400):
				if not g.active():
					break
				var b=g.battle
				if b.command>=4 and b.can_order("divine") and b.elapsed>8:
					var hurt=false
					for u in b.units:
						if u.side==0 and u.standing() and u.hp<u.max_hp*0.65:
							hurt=true
					if hurt:
						b.issue("divine")
				if b.command>=3 and b.units.any(func(u): return u.side==0 and u.standing() and u.morale<40):
					b.issue("rally")
				g.advance(0.5)
			print("site %d attempt %d: %s, %.1fs; resources %s" % [site,attempt,g.result,g.battle.elapsed,str(g.resources)])
		if site<3 and Config.SITES[site].id not in g.captured:
			failed=true
			break
		while g.can_offer():
			g.offer()
	if not g.won:
		failed=true
	print("Complete campaign won: %s, sites %s, stage %d" % [g.won,str(g.captured),g.stage])
	quit(1 if failed else 0)
