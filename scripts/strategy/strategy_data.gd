extends RefCounted
## 新战役的配置。经典回合制资源、测试与词条解释器保持独立。
const Data = preload("res://scripts/game_data.gd")
const BOAR = preload("res://data/strategy/boar.tres")
const RESOURCE_NAMES = {"spirit":"灵气","crystal":"妖晶","food":"血食","soul":"魂魄","relic":"破封灵物"}
const JOBS = [
	{"id":"spirit","name":"聚灵阵","verb":"采灵","color":"7e9b8b"},
	{"id":"crystal","name":"灵石矿","verb":"挖矿","color":"ad9675"},
	{"id":"food","name":"百草田","verb":"种菜","color":"9fa96c"},
	{"id":"rest","name":"小妖食堂","verb":"休养","color":"d5a66f"},
	{"id":"army","name":"护法军团","verb":"出征","color":"ad6f58"}
]
const TECHS = [
	{"id":"body","floor":"一层 · 炼体殿","name":"玄铁妖甲","desc":"全军生命 +15%，前排初始护甲 +5","cost":{"spirit":12,"crystal":5}},
	{"id":"poison","floor":"二层 · 万毒窟","name":"千丝毒网","desc":"蜘蛛精毒伤 +2，束缚时长 +1秒","cost":{"spirit":12,"crystal":4}},
	{"id":"soul","floor":"三层 · 聚魂台","name":"聚骨归魂","desc":"白骨精的复生生命由35%升至60%","cost":{"spirit":10,"soul":3}},
	{"id":"spell","floor":"四层 · 天妖阁","name":"灵泉护佑","desc":"治疗 +4，解锁妖王显灵指令","cost":{"spirit":18,"crystal":5}},
	{"id":"formation","floor":"五层 · 阵法殿","name":"百妖军阵","desc":"军团容量7→10，解锁冲锋阵与口袋阵","cost":{"spirit":14,"crystal":8}}
]
const STAGES = ["妖王沉眠","妖王苏醒","凝聚妖丹","封印松动"]
const OFFERINGS = [
	{"spirit":20,"crystal":4},
	{"spirit":30,"crystal":6,"soul":3,"relic":1},
	{"spirit":40,"crystal":8,"soul":5,"relic":2}
]
const SITES = [
	{"id":"spring","name":"青竹灵脉","desc":"赶走巡山小队，占领后每次生产额外 +3 灵气","squad":[0,0,1,2],"reward":{"spirit":12,"crystal":5,"soul":3,"relic":1},"color":"8caa72"},
	{"id":"mine","name":"石头岭矿场","desc":"赶走矿场守军，占领后每次生产额外 +3 妖晶","squad":[1,1,0,2,4],"reward":{"spirit":8,"crystal":12,"soul":4,"relic":1},"color":"b69c70"},
	{"id":"cave","name":"葫芦洞府","desc":"夺取灵泉，占领后每次生产额外 +3 血食","squad":[1,3,0,2,4,0],"reward":{"spirit":15,"food":12,"soul":5,"relic":1},"color":"9788ab"},
	{"id":"final","name":"破封决战","desc":"天庭前来镇压封印；击退镇塔仙人并夺回自由","squad":[1,1,2,4,3,0,5],"reward":{},"color":"c1975a"}
]
# 实时速度 / 距离 / 间隔，单位：逻辑像素 / 秒。
const PROFILES = {
	"black_bear":[48.0,55.0,1.45],
	"bull_king":[49.0,62.0,1.5],
	"boar":[92.0,50.0,1.25],
	"tiger":[72.0,54.0,1.1],
	"spider":[62.0,135.0,1.55],
	"carp":[52.0,170.0,1.5],
	"skeleton":[60.0,55.0,1.3],
	"golden_eagle":[94.0,55.0,1.25],
	"sword":[67.0,52.0,1.2],
	"body":[45.0,55.0,1.55],
	"talisman":[54.0,145.0,1.65],
	"monk":[58.0,60.0,1.45],
	"healer":[48.0,160.0,1.6],
	"boss":[49.0,85.0,1.6]
}
static func monster(id: String) -> MonsterData:
	if id=="bull_king":
		return Data.BULL_PROTECTOR
	if id=="boar":
		return BOAR
	return Data.CATALOG.find(StringName(id))

static func recruit_ids() -> Array[String]:
	return ["black_bear","boar","tiger","spider","carp","skeleton","golden_eagle"]

static func cost_text(cost: Dictionary) -> String:
	var parts: PackedStringArray=[]
	for key in cost:
		if cost[key]>0:
			parts.append("%s%d" % [RESOURCE_NAMES.get(key,key),cost[key]])
	return " · ".join(parts)
