extends RefCounted

const Weather = preload("res://data/weather.gd")
const NAMES = ["春", "夏", "秋", "冬"]
const WINTER = 3
const MONTHS = 3
const YEAR = MONTHS * 4
const FUEL = [1, 1, 1, 3]
# 每栋建筑每批主产品的固定修正，顺序为春、夏、秋、冬。
const OUTPUT = {
	"伐木场": [0, 1, 0, -1],
	"采石场": [0, 1, 0, -1],
	"果园": [0, 2, 1, -2],
	"稻田": [1, 0, 2, -2],
	"采药棚": [2, 1, 0, -1],
	"厨房": [0, 0, 1, 0],
	"酿酒坊": [0, 0, 1, 0]
}


static func bonus(building, season):
	return OUTPUT[building][season] if building in OUTPUT else 0


# 以已结算月数作为唯一时钟。第一回合的 elapsed 为 0。
static func calendar(elapsed: int, map_seed):
	var month = elapsed % YEAR + 1
	var season = (month - 1) / MONTHS
	var year = elapsed / YEAR + 1
	var until_winter = WINTER * MONTHS + 1 - month
	var winter_months = mini(MONTHS, YEAR + 1 - month)
	var index = elapsed / MONTHS
	var following = (season + 1) % NAMES.size()
	var weather = Weather.forecast(map_seed, index, season, FUEL[season])
	var forecast = Weather.forecast(map_seed, index + 1, following, FUEL[following])
	# 春夏只显示常规估算，秋季起按已知的冬季天气计算。
	var winter_rate = FUEL[WINTER]
	if season == WINTER:
		winter_rate = weather.fuel
	elif following == WINTER:
		winter_rate = forecast.fuel
	return {
		"year": year, "month": month, "season": season,
		"date": "第 %d 年 · %d 月" % [year, month],
		"name": NAMES[season] + "季",
		"weather": weather, "forecast": forecast,
		"remaining": MONTHS - elapsed % MONTHS,
		"fuel": weather.fuel, "winter_known": until_winter <= MONTHS,
		"until_winter": maxi(0, until_winter),
		"winter_months": winter_months,
		"winter_fuel": winter_months * winter_rate
	}
