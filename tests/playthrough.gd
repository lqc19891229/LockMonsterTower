extends SceneTree
const State = preload("res://scripts/idle_state.gd")
const Save = preload("res://scripts/save_store.gd")
var failures := 0
var count := 0

func check(ok: bool, context: String) -> void:
	count += 1
	if not ok:
		push_error(context)
		failures += 1

func _initialize() -> void:
	var s = State.new()
	for i in s.jobs.size():
		s.assign(i,3)
	s.advance(20)
	check(s.stock==[26.0,22.0,0], "无人叠卡时树精石精自动产出，灵能不增加")
	for i in s.jobs.size():
		for job in 3:
			s.assign(i,job)
			var expected := [0.5,0.5,0]
			expected[job] += 1
			check(s.rates()==expected, "不同妖种的劳动贡献一致")
		s.assign(i,3)
	s.reset()
	check(not s.perform("seal"), "不能跳过科技")
	check(not s.perform("tech",2), "塔级不足")
	check(not s.switch_route(), "锁定深山")
	check(not s.assign(4,0) and not s.assign(-1,0) and not s.assign(2,4), "拒绝越界分工")
	check(s.perform("tech",0), "研究听泉术")
	check(not s.perform("tech",0) and s.stock == [8.0,6.0,0], "不能重复扣费")
	s.advance(8)
	check(s.known[0] and not s.perform("seal"), "无灵能不能破封")
	s.advance(10)
	check(s.stock == [35.0,33.0,3], "采集与寻灵并行")
	check(s.perform("build",2) and s.jobs.size()==5, "小妖居迎新")
	check(s.assign(3,2) and s.assign(4,0), "分派新人")
	s.advance(9)
	check(s.perform("seal") and s.stage==1 and s.stock[2]==0, "第一道印")
	s.advance(24)
	check(s.perform("tower") and s.tower==2, "升塔")
	s.advance(20)
	check(s.perform("tech",2), "研究罗盘")
	s.advance(16)
	var old = s.progress[0]
	check(s.switch_route(), "解锁深山")
	var before = s.stock[2]
	s.advance(20)
	check(s.stock[2]==before+10 and s.progress[0]==old, "深山奖励及独立进度")
	check(s.perform("seal") and s.stage==2, "第二道印")
	s.advance(40)
	check(s.perform("tower") and not s.perform("tower"), "塔级上限")
	s.advance(40)
	check(s.perform("tech",3) and not s.perform("seal"), "第三道印前置")
	s.advance(24)
	check(s.perform("seal") and s.stage==3 and not s.perform("seal"), "解救且不能重复扣费")
	for i in 4:
		s.advance(100)
		while s.buildings[i]<2:
			if not s.perform("build",i):
				check(false,"营建失败")
				break
		check(not s.perform("build",i), "建筑等级上限")
	check(s.jobs.size()==6 and s.trip_reward()==12 and s.rates()[2]==2, "引灵灯及小妖居")
	var b = State.new()
	check(b.restore(JSON.parse_string(JSON.stringify(s.snapshot(1000)))) and b.snapshot(1000)==s.snapshot(1000),"终局存读档")
	var bad = s.snapshot(1000)
	bad.jobs[0] = 100
	check(not b.restore(bad) and b.jobs==s.jobs, "坏档不改变状态")
	s.reset()
	s.advance(4)
	check(s.perform("tech",1), "巧作术可选")
	check(not s.perform("tech",0),"研究互斥")
	var store = Save.new()
	var path = "user://test_taoyuan_%s.json" % Time.get_ticks_usec()
	check(store.save(s,path,1000), "保存")
	var report = store.load_and_settle(b,path,1020)
	check(report.loaded and b.known[1] and is_equal_approx(report.gained[0],34.0), "离线跨越科技完成")
	for i in 200:
		s.advance(0.1)
	check(is_equal_approx(s.stock[1],b.stock[1]) and s.stock[2]==b.stock[2], "线上离线一致")
	check(store.load_and_settle(b,path,1020).credited==0,"重复读取不刷收益")
	check(store.load_and_settle(b,path,990).credited==0,"时钟回拨")
	check(store.load_and_settle(b,path,100000).credited==28800,"八小时上限")
	var file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string("bad")
	file.close()
	check(store.load_and_settle(b,path,100001).damaged and b.known[1],"备份恢复")
	for suffix in ["",".bak",".tmp",".corrupt"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("Taoyuan: ",count," checks, ", failures, " failures")
	quit(1 if failures else 0)
