extends RefCounted
## 所有原型数值在这里配置。楼层索引从 0 开始，对应 1F。
const FLOOR_NAMES = ["山门", "阴风道", "毒雾窟", "白骨殿", "幻梦境", "血池", "聚魂台", "镇守殿", "妖王殿"]
const FLOOR_RULES = ["守卫承伤 -20%", "鬼族伤害 +20%", "毒素伤害 +35%", "骨族生命 +25%", "魅惑伤害 +50%", "吸血效果 +50%", "献祭成长 +50%", "全体承伤 -15%", "全体攻击 +15%"]
const FLOOR_COLORS = ["8c9fac", "998bc3", "8ab88c", "bdb19b", "bb8fb8", "c27f87", "ad92d3", "83b7c4", "dab275"]
const SPECIES = [
	{"name":"白骨妖", "glyph":"骨", "race":"骨族", "role":"近战", "hp":95.0, "atk":16.0, "range":0.105, "speed":0.15, "period":0.95, "color":"c4b8a4", "skill":"分裂"},
	{"name":"玄甲石妖", "glyph":"石", "race":"精怪", "role":"守卫", "hp":200.0, "atk":12.0, "range":0.10, "speed":0.10, "period":1.15, "color":"91a9a1", "skill":"护体"},
	{"name":"腐毒蜘蛛", "glyph":"蛛", "race":"虫族", "role":"远程", "hp":78.0, "atk":14.0, "range":0.38, "speed":0.12, "period":1.05, "color":"83b980", "skill":"蛊毒"},
	{"name":"幻梦狐妖", "glyph":"狐", "race":"妖族", "role":"远程", "hp":90.0, "atk":15.0, "range":0.33, "speed":0.13, "period":1.05, "color":"d49dbd", "skill":"魅惑"},
	{"name":"噬魂厉鬼", "glyph":"鬼", "race":"鬼族", "role":"刺客", "hp":82.0, "atk":23.0, "range":0.12, "speed":0.21, "period":0.8, "color":"ae98db", "skill":"聚魂"},
	{"name":"赤血狼妖", "glyph":"狼", "race":"妖族", "role":"近战", "hp":115.0, "atk":20.0, "range":0.11, "speed":0.19, "period":0.85, "color":"d29276", "skill":"嗜血"}
]
const SKILLS = ["自爆", "分裂", "不灭", "蛊毒", "魅惑", "嗜血", "聚魂", "诅咒", "护体", "禁疗", "吞魂", "破甲"]
const SKILL_INFO = {"自爆":"死亡对同层敌人造成范围伤害", "分裂":"首次死亡分裂成两只临时小妖", "不灭":"死亡后复活一次（佛修可阻止）", "蛊毒":"攻击附加可跨层保留的毒素", "魅惑":"概率打断敌人并使其攻击同伴", "嗜血":"攻击时恢复自身生命", "聚魂":"同层及下一低层友军死亡时提升攻击", "诅咒":"攻击削弱勇者后续输出，可跨层", "护体":"自身与附近友军受到的伤害降低", "禁疗":"攻击短暂禁止目标受到治疗", "吞魂":"每次击杀永久增加本局攻击", "破甲":"攻击无视体修物理减伤"}
const RARITY_NAMES = ["普通", "精英", "稀有", "传说", "上古"]
const RARITY_COLORS = ["a7adb9", "82c19a", "80aee7", "c39ae9", "e7be78"]
const RARITY_MULT = [1.0, 1.18, 1.38, 1.65, 1.95]
const HEROES = [
	{"name":"剑修", "glyph":"剑", "hp":120.0, "atk":22.0, "range":0.10, "speed":0.13, "period":1.0, "color":"b1c6e4", "info":"高单体伤害；用分裂、护体消耗"},
	{"name":"体修", "glyph":"体", "hp":220.0, "atk":16.0, "range":0.10, "speed":0.10, "period":1.15, "color":"dfbd95", "info":"物理减伤35%；用蛊毒、破甲"},
	{"name":"符修", "glyph":"符", "hp":100.0, "atk":17.0, "range":0.38, "speed":0.11, "period":1.5, "color":"e4c078", "info":"范围攻击；用魅惑、刺客"},
	{"name":"佛修", "glyph":"佛", "hp":160.0, "atk":18.0, "range":0.23, "speed":0.11, "period":1.2, "color":"e3d2a0", "info":"阻止复活；用嗜血、破甲等非复活妖"},
	{"name":"丹修", "glyph":"丹", "hp":100.0, "atk":12.0, "range":0.32, "speed":0.12, "period":1.35, "color":"96d4c0", "info":"治疗并净化友军毒素；用禁疗、魅惑"},
	{"name":"镇塔仙人", "glyph":"仙", "hp":460.0, "atk":32.0, "range":0.27, "speed":0.10, "period":1.3, "color":"f0d39c", "info":"范围斩击与高生命；多层消耗"}
]
const UPGRADES = [
	{"id":"speed", "name":"万妖繁衍", "desc":"生成间隔 -0.4 秒（最低2秒）"},
	{"id":"quality", "name":"返祖血脉", "desc":"高品质生成权重提高"},
	{"id":"skill", "name":"神通异变", "desc":"额外神通概率 +20%"},
	{"id":"regen", "name":"聚气成海", "desc":"妖力恢复 +0.7 / 秒"},
	{"id":"power", "name":"万妖之威", "desc":"所有现有和未来小妖攻击 +12%"},
	{"id":"capacity", "name":"扩张洞府", "desc":"每层容量 +1（最高6）"},
	{"id":"king", "name":"妖王复苏", "desc":"妖王最大生命 +80，并恢复120"}
]
