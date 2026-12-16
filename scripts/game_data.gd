extends RefCounted
## 回合制原型配置，索引 0~3 对应 1~4F。
const FLOOR_COUNT = 4
const KING_FLOOR = 3
const GUARD_FLOOR = 0
const POISON_FLOOR = 1
const SOUL_FLOOR = 2
const FLOOR_NAMES = ["山门", "毒雾窟", "聚魂台", "妖王殿"]
const FLOOR_RULES = ["坦克承伤 -20%", "毒素叠加 +1", "复生生命 +50%", "妖王攻击 +15%"]
const FLOOR_COLORS = ["8c9fac", "8ab88c", "ad92d3", "dab275"]
const CATALOG = preload("res://data/monster_catalog.tres")
const BULL_PROTECTOR = preload("res://data/protectors/bull_king.tres")
const SKILL_INFO = {
	&"armor_up": "护体：首次部署获得10护甲，每回合补充5（至多20）",
	&"bull_armor": "大圣铁甲：初次部署15盾，交锋补6（最高24）",
	&"bull_fury": "撼山：护甲每抵消1伤害+1怒（最多8），下次攻击释放",
	&"bull_banner": "平天威势：每回合其他同层友军+3盾（最高20）",
	&"guard_ally": "护主：分担其他友军一半攻击伤害",
	&"hunt": "猎杀：击杀勇者，本局攻击+3",
	&"poison": "毒牙：命中附加2层毒素，2F额外1层",
	&"web": "盘丝：普通勇者首次被束缚，跳过一次推进；首领免疫",
	&"bone_rebirth": "聚骨重生：消耗2遗骸，复活一名友军（每只限一次）",
	&"spring": "灵泉：每回合治疗最虚弱友军8，溢出转护甲（至多12）",
	&"first_strike": "疾袭：交锋先手，每次交锋仅行动一次",
	&"dive": "俯冲：优先攻击后排",
	&"patrol": "巡天：本层无敌时对邻层进行一次支援攻击"
}
# kind/role/name 保留原型的六种勇者身份与针对性。
const HEROES = [
	{"id":"sword","name":"剑修","glyph":"剑","hp":32,"atk":9,"color":"b1c6e4","info":"单体攻击"},
	{"id":"body","name":"体修","glyph":"体","hp":60,"atk":7,"color":"dfbd95","info":"受到直接攻击伤害 -25%"},
	{"id":"talisman","name":"符修","glyph":"符","hp":35,"atk":8,"color":"e4c078","info":"对同层所有妖怪造成伤害"},
	{"id":"monk","name":"佛修","glyph":"佛","hp":50,"atk":10,"color":"e3d2a0","info":"由其击杀的妖怪不可复生"},
	{"id":"healer","name":"丹修","glyph":"丹","hp":34,"atk":5,"color":"96d4c0","info":"优先治疗受伤友军并清除其毒素，满血时攻击"},
	{"id":"boss","name":"镇塔仙人","glyph":"仙","hp":170,"atk":20,"color":"f0d39c","info":"范围攻击、免疫束缚、连战破层后永久封印"}
]
# 编队按前排至后排排列；使用现有勇者类型和属性，不引入新的单位。
# 中期强调针对性，后期加入辅助与群攻压力；随机选择一组而非独立抽取成员。
const HERO_FORMATIONS = [
	{"name":"剑修先锋", "kinds":[0], "threat":"单体攻击"},
	{"name":"体修试阵", "kinds":[1], "threat":"前排减伤"},
	{"name":"符法探路", "kinds":[2], "threat":"群攻压制"},
	{"name":"佛门巡塔", "kinds":[3], "threat":"阻断复生"},
	{"name":"剑盾合击", "kinds":[1,0], "threat":"体修护住后排输出"},
	{"name":"符剑双锋", "kinds":[0,2], "threat":"单体与群攻并进"},
	{"name":"金刚破阵", "kinds":[1,3], "threat":"减伤前排、阻断复生"},
	{"name":"灵丹铁卫", "kinds":[1,4], "threat":"耐久前排、后排净化治疗"},
	{"name":"焚符阵", "kinds":[1,2], "threat":"耐久前排、后排群攻"},
	{"name":"佛门护丹", "kinds":[3,4], "threat":"阻断复生、后排净化治疗"}
]
# 独立楼层发展路线。每层只能选中一条，本局最多二阶。
const FLOOR_UPGRADES = [
	{"id":"capacity", "name":"洞府阵", "desc":"本层容量每阶 +1", "hint":"适合多单位协作"},
	{"id":"guard", "name":"铁壁阵", "desc":"前排承伤每阶 -2（至少1）", "hint":"适合保护后排输出"},
	{"id":"attack", "name":"破军阵", "desc":"驻守妖怪每击每阶 +2", "hint":"适合连击与疾袭"}
]
const BULL_FLOOR_UPGRADE = {"id":"bull_wall","name":"玄牛铁壁阵","desc":"回合初前排护甲 +4/阶","hint":"牛魔王专属 · 护甲上限24"}
# 妖王支援：保留经济与核心恢复选项，移除旧的全塔容量/护甲强化。
const UPGRADES = [
	{"id":"regen", "name":"聚气成海", "desc":"每回合额外恢复4妖力"},
	{"id":"king", "name":"妖王复苏", "desc":"妖王恢复60生命"},
	{"id":"summon", "name":"催生之术", "desc":"手动催生消耗-2（最低4）"},
	{"id":"transport", "name":"缩地阵", "desc":"每点容量调防/召回费 -1"}
]

static func floor_specialization_name(path: String) -> String:
	if path==BULL_FLOOR_UPGRADE.id:
		return BULL_FLOOR_UPGRADE.name
	for option in FLOOR_UPGRADES:
		if option.id==path:
			return option.name
	return "未强化"

static func floor_specialization_effect(path: String, level: int) -> String:
	if level<=0:
		return "尚未选择发展方向"
	match path:
		"capacity": return "容量 +%d" % level
		"guard": return "前排直接承伤 -%d" % (level*2)
		"attack": return "每击攻击 +%d" % (level*2)
		"bull_wall": return "回合初前排 +%d 护甲" % (level*4)
	return "尚未选择发展方向"
