extends SceneTree
## Complete prototype milestone using only production, research, building and offering public actions.
const State=preload("res://scripts/idle_state.gd")
var failed:=false
func _initialize() -> void:
	var g=State.new()
	g.reset()
	_expect(g.assign(4,"crystal") and g.assign(5,"food") and g.assign(6,"spirit"),"assign jobs")
	g.advance(180)
	for id in ["spirit","crystal","food","storage","housing"]:
		_expect(g.upgrade(id),"upgrade "+id)
	g.advance(180)
	_expect(g.recruit("carp"),"recruit")
	_expect(g.assign(7,"spirit"),"new resident gets a job")
	for id in ["spirit_flow","ore_tools","herbalism","logistics","seal_lore"]:
		g.advance(180)
		_expect(g.start_research(id),"research "+id)
		g.advance(60)
		while g.can_offer():
			_expect(g.offer(),"restore king")
	g.advance(600)
	while g.can_offer():
		_expect(g.offer(),"restore king")
	_expect(g.stage==3,"seal loosened without combat")
	print("Final stage: %d | research: %s | workers: %d | resources: %s" % [g.stage,str(g.researched),g.workers.size(),str(g.resources)])
	quit(1 if failed else 0)

func _expect(ok: bool,label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:
		failed=true
