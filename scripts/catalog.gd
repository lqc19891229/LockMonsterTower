extends RefCounted
const SIDE := 64
const HOME := Vector2i(32,32)
const NONE := Vector2i(-1,-1)
const ITEMS := ["木材", "石料", "粮食", "木板", "砖块", "炭火", "树脂", "灵木", "黏土", "铁矿", "草药", "蘑菇", "灵芝", "兽肉", "兽皮", "骨头", "鲜鱼", "水草", "珍珠", "稻谷", "蔬菜", "桃子", "饭团", "肉汤", "肉干", "妖酒", "果酒", "工具", "家具", "陶器", "石雕", "布匹", "衣服", "绳索", "铁锭", "铜钱", "灵能", "丹药", "灵石", "欢悦"]
const WOOD := 0
const STONE := 1
const FOOD := 2
const BOARD := 3
const BRICK := 4
const FUEL := 5
const RESIN := 6
const MAGICWOOD := 7
const CLAY := 8
const ORE := 9
const HERB := 10
const CAP := 11
const REISHI := 12
const MEAT := 13
const HIDE := 14
const BONE := 15
const FISH := 16
const WEED := 17
const PEARL := 18
const RICE := 19
const VEG := 20
const PEACH := 21
const BALL := 22
const SOUP := 23
const JERKY := 24
const WINE := 25
const CIDER := 26
const TOOL := 27
const CHAIR := 28
const POT := 29
const STATUE := 30
const CLOTH := 31
const COAT := 32
const ROPE := 33
const IRON := 34
const COIN := 35
const POWER := 36
const PILL := 37
const GEM := 38
const JOY := 39
const EDIBLE := [BALL,SOUP,JERKY,FOOD,RICE,VEG,PEACH,CAP,FISH,MEAT]
const PEOPLE := ["竹团","石头","锦鲤","蛛儿","阿栗","豆包","小青","阿福"]
const LAND := ["草地","树林","石矿","沃土","野果丛","鱼塘"]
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
const FORESTER := 11
const QUARRY := 12
const FORAGER := 13
const JOINERY := 14
const BRICKWORKS := 15
const CHARCOAL := 16
const MUSHROOM := 17
const LODGE := 18
const HERBAL := 19
const HUNTER := 20
const FISHERY := 21
const PADDY := 22
const ORCHARD := 23
const KITCHEN := 24
const BREW := 25
const WEAVER := 26
const SMITH := 27
const TAVERN := 28
const SPRING := 29
const STAGE := 30
const TEMPLE := 31
const CIRCLE := 32
const ALCHEMY := 33
const LAPIDARY := 34
const BANNER := 35
const SEAL := 36
# 资源编号对应 ITEMS。采集场从邻近的自然地块采集，加工场从仓库领取原料。
const BUILDINGS := [
	{"name":"妖火祭坛","cost":{},"slots":0,"desc":"持续消耗燃料，庇护全村。"},
	{"name":"山货仓库","cost":{0:10,1:6},"slots":0,"desc":"全村共享库存，就近取料和交货。"},
	{"name":"茅草屋","beds":3,"cost":{0:7,1:2},"slots":0,"desc":"提供 3 个床位，安顿小妖。"},
	{"name":"伐木场","cost":{},"slots":3,"land":1,"desc":"砍伐附近树林，向林后开拓视野。"},
	{"name":"采石场","cost":{0:5},"slots":2,"land":2,"desc":"开采附近石矿，挖空后露出草地。"},
	{"name":"采集营地","cost":{0:4},"slots":2,"land":4,"desc":"从附近果丛采集粮食。"},
	{"name":"农田","cost":{0:7,1:3},"slots":2,"desc":"只能建在沃土上，持续收获粮食。"},
	{"name":"木工坊","cost":{0:6,1:4},"slots":2,"desc":"3 木材制成 2 木板。"},
	{"name":"砖窑","cost":{0:6,1:4},"slots":2,"desc":"3 石料烧成 2 砖块。"},
	{"name":"炭窑","cost":{0:6,1:5},"slots":2,"desc":"3 木材烧成 2 炭火，优先供给祭坛。"},
	{"name":"泥土路","cost":{},"slots":0,"desc":"小妖过路只需一半时间。"},
	{"name":"深林木场","cost":{0:6,1:3},"slots":3,"land":1,"radius":11,"desc":"采伐 11 格内的树林，每批 7 木材。"},
	{"name":"开山矿场","cost":{0:8,1:2},"slots":2,"land":2,"radius":11,"desc":"开采 11 格内的石矿，每批 6 石料。"},
	{"name":"寻果小筑","cost":{0:6,1:2},"slots":2,"land":4,"radius":11,"desc":"采摘 11 格内的野果，每批 7 粮食。"},
	{"name":"榫卯坊","cost":{0:9,1:5},"slots":2,"desc":"2 木材制成 3 木板。"},
	{"name":"青砖坊","cost":{0:8,1:6},"slots":2,"desc":"2 石料烧成 3 砖块。"},
	{"name":"松烟窑","cost":{0:8,1:6},"slots":2,"desc":"2 木材烧成 3 炭火，供祭坛使用。"},
	{"name":"菌菇棚","cost":{0:8,1:3},"slots":2,"desc":"草地也能种植蘑菇和草药。"},
	{"name":"翠竹楼","cost":{0:11,1:3},"slots":0,"beds":6,"desc":"一座提供 6 个床位，住下全村小妖。"},
	{"name":"百草堂","cost":{0:6,1:3},"slots":2,"land":4,"radius":11,"desc":"在果丛采药、采菇或寻灵芝。"},
	{"name":"狩猎营地","cost":{0:7,1:2},"slots":2,"land":1,"radius":11,"desc":"在树林猎取兽肉、兽皮或骨头。"},
	{"name":"渔妖小屋","cost":{0:6,1:3},"slots":2,"land":5,"radius":11,"desc":"从鱼塘捕捞鲜鱼、水草或珍珠。"},
	{"name":"灵田","cost":{0:6,1:3},"slots":2,"desc":"在沃土种稻谷或蔬菜。"},
	{"name":"桃花果园","cost":{0:7,1:4},"slots":2,"desc":"在空地栽桃树，产桃子或树脂。"},
	{"name":"妖怪厨房","cost":{0:7,1:3},"slots":2,"desc":"把粗粮、鲜鱼和肉制成饭食。"},
	{"name":"酿酒坊","cost":{0:8,1:4},"slots":2,"desc":"粮食或桃子酿酒，供酒馆或献祭。"},
	{"name":"织造坊","cost":{0:8,1:4},"slots":2,"desc":"织布、裁衣或搓绳，可献祭换灵能。"},
	{"name":"铁匠铺","cost":{0:9,1:5},"slots":2,"desc":"制作工具、铁锭或铜钱。"},
	{"name":"妖怪酒馆","cost":{0:7,1:4},"slots":2,"desc":"供应酒水或粮食，增加欢悦。"},
	{"name":"温泉屋","cost":{0:6,1:6},"slots":1,"desc":"烧水泡汤，欢悦能延长妖火。"},
	{"name":"百妖戏台","cost":{0:9,1:4},"slots":2,"desc":"搭台演戏，消耗木材或衣服。"},
	{"name":"山神庙","cost":{0:7,1:6},"slots":1,"desc":"以香火守护村庄，额外延长燃烧。"},
	{"name":"聚灵阵","cost":{0:8,1:6},"slots":2,"desc":"引山中灵气入阵，持续产出灵能。"},
	{"name":"炼丹炉","cost":{0:7,1:6},"slots":2,"desc":"炼制丹药，献祭时每颗得 4 灵能。"},
	{"name":"灵石工坊","cost":{0:8,1:5},"slots":2,"desc":"雕琢灵石，献祭时每颗得 3 灵能。"},
	{"name":"招妖幡","cost":{0:9,1:4},"slots":0,"desc":"前两座各招来一只永久留村的小妖。"},
	{"name":"破封祭坛","cost":{0:7,1:5},"slots":0,"desc":"接通灵脉后献上 30 灵能，救出大王。"}
]
const SCAFFOLD := -2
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

# A batch has one cargo slot. Keep the first recipe compatible with old jobs.
static func batch(out:int,stars:int,qty:int,time:int,input:int=-1,need:int=0) -> Dictionary:
	return {"out":out,"stars":stars,"qty":qty,"time":time,"input":input,"need":need}

static func craft(input:int,out:int,stars:int) -> Dictionary:
	return batch(out,stars,3,16,input,5-stars)

static var RECIPES := {
	SAW:[batch(WOOD,1,5,12)],
	MINE:[batch(STONE,1,4,14)],
	GATHER:[batch(FOOD,1,4,10)],
	FARM:[batch(FOOD,1,5,36)],
	MILL:[batch(BOARD,1,2,16,WOOD,3)],
	KILN:[batch(BRICK,1,2,16,STONE,3)],
	COAL:[batch(FUEL,1,2,20,WOOD,3)],
	FORESTER:[batch(WOOD,3,7,12),batch(RESIN,2,4,12),batch(MAGICWOOD,1,2,12)],
	QUARRY:[batch(STONE,3,6,14),batch(CLAY,2,5,14),batch(ORE,1,3,14)],
	FORAGER:[batch(FOOD,3,7,10),batch(PEACH,2,5,10),batch(HERB,1,3,10)],
	JOINERY:[craft(WOOD,BOARD,3),craft(STONE,TOOL,1),craft(BOARD,CHAIR,1)],
	BRICKWORKS:[craft(STONE,BRICK,3),craft(CLAY,POT,2),craft(STONE,STATUE,1)],
	CHARCOAL:[batch(FUEL,3,3,20,WOOD,2),craft(STONE,BRICK,1),craft(MEAT,JERKY,1)],
	MUSHROOM:[batch(CAP,2,4,28),batch(HERB,2,4,28)],
	HERBAL:[batch(HERB,3,6,12),batch(CAP,2,5,12),batch(REISHI,1,2,12)],
	HUNTER:[batch(MEAT,3,6,12),batch(HIDE,2,4,12),batch(BONE,1,3,12)],
	FISHERY:[batch(FISH,3,7,12),batch(WEED,2,5,12),batch(PEARL,1,2,12)],
	PADDY:[batch(RICE,2,7,32),batch(VEG,1,5,32)],
	ORCHARD:[batch(PEACH,3,6,30),batch(RESIN,1,3,30)],
	KITCHEN:[batch(BALL,2,6,16,FOOD,3),batch(SOUP,2,6,16,FISH,3),batch(JERKY,1,6,16,MEAT,4)],
	BREW:[craft(FOOD,WINE,3),craft(PEACH,CIDER,2)],
	WEAVER:[craft(WEED,CLOTH,3),craft(CLOTH,COAT,2),craft(WOOD,ROPE,1)],
	SMITH:[craft(STONE,TOOL,3),craft(ORE,IRON,2),craft(IRON,COIN,1)],
	TAVERN:[batch(JOY,3,8,16,WINE,1),batch(JOY,2,6,16,CIDER,1),batch(JOY,1,2,16,FOOD,3)],
	SPRING:[batch(JOY,2,4,20,FUEL,1),batch(JOY,1,2,20,WOOD,2)],
	STAGE:[batch(JOY,1,2,16,WOOD,2),batch(JOY,3,10,16,COAT,1)],
	TEMPLE:[batch(JOY,2,4,16,FOOD,2),batch(JOY,3,8,16,STATUE,1)],
	CIRCLE:[batch(POWER,2,2,24),batch(POWER,3,6,16,MAGICWOOD,1)],
	ALCHEMY:[batch(PILL,1,1,24,FOOD,3),craft(HERB,PILL,2),craft(REISHI,PILL,3)],
	LAPIDARY:[craft(STONE,GEM,2),craft(PEARL,GEM,3)]
}

static func recipe_text(r:Dictionary) -> String:
	var source:="" if r.input<0 else "%d%s → " % [r.need,ITEMS[r.input]]
	return "%s  %s%d%s" % ["★".repeat(r.stars),source,r.qty,ITEMS[r.out]]

static func summary(kind:int) -> String:
	var lines:=PackedStringArray()
	for r in RECIPES.get(kind,[]): lines.append(recipe_text(r))
	return "\n".join(lines) if lines.size() else BUILDINGS[kind].desc

static func value(id:int) -> int:
	if id==PILL: return 4
	if id in [GEM,COIN,CHAIR,COAT,STATUE,POT,IRON,PEARL,MAGICWOOD,REISHI]: return 3
	if id in [WINE,CIDER,TOOL,CLOTH,ROPE,BALL,SOUP,JERKY]: return 2
	return 1
