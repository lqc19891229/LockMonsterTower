extends RefCounted
const SIDE := 64
const HOME := Vector2i(32,32)
const NONE := Vector2i(-1,-1)
const ITEMS := ["木材","石料","粮食","木板","砖块","炭火"]
const PEOPLE := ["竹团","石头","锦鲤","蛛儿","阿栗","豆包"]
const LAND := ["草地","树林","石矿","沃土","野果丛"]
const FIRE := 0
const DEPOT := 1
const HUT := 2
const SAW := 3
const MINE := 4
const GATHER := 5
const FARM := 6
const MILL := 7
const KILN := 8
const COAL := 9
const ROAD := 10
# 资源编号对应 ITEMS。采集场从邻近的自然地块采集，加工场从仓库领取原料。
const BUILDINGS := [
	{"name":"妖火祭坛","cost":{},"slots":0,"desc":"持续消耗燃料，庇护全村。"},
	{"name":"山货仓库","cost":{0:10,1:6},"slots":0,"desc":"全村共享库存，就近取料和交货。"},
	{"name":"茅草屋","cost":{0:7,1:2},"slots":0,"desc":"提供 3 个床位，安顿小妖。"},
	{"name":"伐木场","cost":{},"slots":3,"land":1,"out":0,"qty":5,"time":12,"desc":"砍伐附近树林，向林后开拓视野。"},
	{"name":"采石场","cost":{0:5},"slots":2,"land":2,"out":1,"qty":4,"time":14,"desc":"开采附近石矿，挖空后露出草地。"},
	{"name":"采集营地","cost":{0:4},"slots":2,"land":4,"out":2,"qty":4,"time":10,"desc":"从附近果丛采集粮食。"},
	{"name":"农田","cost":{0:7,1:3},"slots":2,"out":2,"qty":5,"time":36,"desc":"只能建在沃土上，持续收获粮食。"},
	{"name":"木工坊","cost":{0:6,1:4},"slots":2,"input":0,"need":3,"out":3,"qty":2,"time":16,"desc":"3 木材制成 2 木板。"},
	{"name":"砖窑","cost":{0:6,1:4},"slots":2,"input":1,"need":3,"out":4,"qty":2,"time":16,"desc":"3 石料烧成 2 砖块。"},
	{"name":"炭窑","cost":{0:6,1:5},"slots":2,"input":0,"need":3,"out":5,"qty":2,"time":20,"desc":"3 木材烧成 2 炭火，优先供给祭坛。"},
	{"name":"泥土路","cost":{},"slots":0,"desc":"小妖过路只需一半时间。"}
]
const BUILD_TIME := 16
const RANGE := 7
const STEP := 0.25
const DELIVERY := {3:8,4:6}
const ACTIONS := {"idle":"等待","build":"施工","fetch":"取料","work":"生产","return":"送货"}
static func cost_text(cost:Dictionary) -> String:
	var parts := PackedStringArray()
	for id in cost:
		parts.append("%d %s" % [cost[id],ITEMS[id]])
	return "  ".join(parts) if not parts.is_empty() else "无需材料"
