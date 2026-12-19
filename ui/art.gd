extends Control

const Village = preload("res://game/village.gd")
const GOLD = "efc67e"
const INK = "152f33"
const PAPER = "fff1ce"
const MUTE = "a6c1b7"
const GREEN = "9fd3a0"
const TONES = ["92c6a3", "f2b57b", "bdb2e6", "7cdbda"]
var font = SystemFont.new()
var title_font = SystemFont.new()
var styles = {}


func setup_fonts():
	font.font_names = PackedStringArray(
		["Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "WenQuanYi Micro Hei"]
	)
	title_font.font_names = PackedStringArray(
		["STKaiti", "KaiTi", "Noto Serif CJK SC", "Songti SC"]
	)
	title_font.font_weight = 700


func box(r, fill, radius = 12, border = "", width = 1):
	var key = [fill, radius, border, width]
	if not styles.has(key):
		var style = StyleBoxFlat.new()
		style.bg_color = Color(fill)
		style.set_corner_radius_all(radius)
		if border != "":
			style.border_color = Color(border)
			style.set_border_width_all(width)
		styles[key] = style
	draw_style_box(styles[key], r)


func txt(
	x, y, w, value, size_px = 20, color = PAPER, align = HORIZONTAL_ALIGNMENT_LEFT, heading = false
):
	var f = title_font if heading else font
	var s = str(value)
	var px = size_px
	while px > 11 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w:
		px -= 1
	var baseline = y + (f.get_ascent(px) - f.get_descent(px)) * 0.5
	draw_string(f, Vector2(x, baseline), s, align, w, px, Color(color))


func mid(x, y, w, value, px = 20, color = PAPER, heading = false):
	txt(x, y, w, value, px, color, HORIZONTAL_ALIGNMENT_CENTER, heading)


func dot(x, y, r, c):
	draw_circle(Vector2(x, y), r, Color(c), true, -1, true)


func line(x, y, u, v, c, w = 2):
	draw_line(Vector2(x, y), Vector2(u, v), Color(c), w, true)


func poly(x, y, coords, c, scale_factor = 1.0):
	var points = PackedVector2Array()
	for i in range(0, coords.size(), 2):
		points.append(Vector2(x + coords[i] * scale_factor, y + coords[i + 1] * scale_factor))
	draw_colored_polygon(points, Color(c))


func portrait(x, y, id, r):
	var c = Village.FUR[id]
	var s = r / 30.0
	dot(x, y, r + 2, "112d2f")
	dot(x, y, r, "e0b879")
	dot(x, y, r - 2, "f7e3b6")
	for d in [-1, 1]:
		if id == 1:
			line(x + d * 8 * s, y - 10 * s, x + d * 12 * s, y - 30 * s, c, 10 * s)
			line(x + d * 8 * s, y - 11 * s, x + d * 12 * s, y - 29 * s, "e59d86", 4 * s)
		elif id in [2, 3, 5]:
			poly(x, y, [d * 22, -4, d * 24, -28, d * 4, -16], c, s)
			poly(x, y, [d * 18, -10, d * 21, -22, d * 11, -15], "904e39", s)
		elif id != 7:
			dot(x + d * 16 * s, y - 14 * s, 10 * s, c)
			dot(x + d * 16 * s, y - 14 * s, 6 * s, "9b6151")
	dot(x, y + 2 * s, 22 * s, c)
	if id == 7:
		poly(x, y, [0, -19, 6, -12, 0, -6, -6, -12], "dc654a", s)
	for d in [-1, 1]:
		dot(x + d * 8 * s, y + 8 * s, 12 * s, "fff1d4" if id != 2 else "774931")
		dot(x + d * 10 * s, y + 2 * s, 3 * s, "2b2823")
		dot(x + d * 11 * s, y + 1 * s, 1 * s, "ffffff")
		dot(x + d * 15 * s, y + 8 * s, 2.2 * s, "ef9984")
	if id == 0:
		dot(x, y + 10 * s, 8 * s, "e9a98c")
		for d in [-1, 1]:
			dot(x + d * 3 * s, y + 10 * s, 1.5 * s, "894c43")
	else:
		poly(x, y, [-4, 7, 4, 7, 0, 12], "3a2b27", s)


func symbol(x, y, resource):
	match resource:
		"木材":
			for i in range(2):
				line(x - 9, y + i * 10 - 2, x + 8, y + i * 10 - 9, "b9774b", 10)
				dot(x - 9, y + i * 10 - 2, 5, "f1c688")
				dot(x - 9, y + i * 10 - 2, 2, "ad6a42")
		"野果":
			dot(x - 4, y + 2, 10, "f19051")
			dot(x + 5, y + 5, 8, "d85838")
			line(x, y - 6, x + 3, y - 14, "a9c875", 3)
			poly(x, y, [0, -9, -11, -14, -8, -6, 0, -5], "9aba66")
			dot(x - 7, y - 1, 2, "fff0b3")
		"粮食":
			wheat(x, y)
		"石材":
			poly(x, y, [-15, 6, -9, -8, 4, -13, 14, -3, 12, 10, -5, 13], "899ba6")
			poly(x, y, [-15, 6, -9, -8, 4, -13, 0, 3], "d4dcd6")
			poly(x, y, [0, 3, 14, -3, 12, 10, -5, 13], "63768a")
		"灵草":
			line(x - 3, y + 14, x + 4, y - 10, "ace387", 3)
			poly(x, y, [0, 6, -11, 1, -14, -10, -4, -6], "65be86")
			poly(x, y, [0, 7, 5, -3, 15, -5, 10, 4], "a6d767")
			poly(x, y, [2, -4, 0, -11, 8, -16, 7, -8], "cff7a1")
		"熟食":
			for d in [-1, 0, 1]:
				dot(x + d * 6, y - 3 + abs(d) * 2, 7, "fff0cb")
			dot(x + 4, y - 6, 3, "de7842")
			poly(x, y, [-14, 0, 14, 0, 8, 11, -8, 11], "c5684a")
			line(x - 13, y, x + 13, y, "fbc879", 3)
			line(x - 7, y + 12, x + 7, y + 12, "e8b67e", 3)
		"酒水":
			dot(x, y + 3, 12, "b07653")
			box(Rect2(x - 6, y - 12, 12, 9), "cb9062", 2)
			line(x - 8, y - 12, x + 8, y - 12, "e85746", 5)
			poly(x, y, [-7, 3, 0, -4, 7, 3, 0, 10], "ffcc73")
			dot(x, y + 3, 3, "b54a37")
		"贡品":
			box(Rect2(x - 12, y - 5, 24, 17), "b74e36", 3, "ec975a")
			box(Rect2(x - 14, y - 9, 28, 7), "ed7954", 2)
			line(x, y - 9, x, y + 11, "ffda8c", 4)
			for side in [-1, 1]:
				poly(x, y, [0, -8, side * 6, -15, side * 11, -11, side * 9, -7], "ffd689")
			dot(x, y - 9, 3, "ffe8a6")
		"灵力":
			poly(x, y, [0, -17, 11, 0, 6, 12, 0, 15, -9, 10, -11, 1], "5ccfc7")
			poly(x, y, [0, -13, 5, 2, -1, 9, -5, 3], "e7fff0")


func wheat(x, y):
	line(x - 7, y + 14, x + 6, y - 12, "f7cd6f", 2)
	for j in 3:
		var a = x - 5 + j * 4
		var b = y + 8 - j * 8
		line(a, b, a - 4, b - 7, "d69e48", 5)
		line(a, b, a + 8, b - 2, "f7cf76", 5)


func hut(x, y, row, building):
	if building == "招妖幡":
		line(x - 19, y + 23, x - 19, y - 27, GOLD, 4)
		line(x - 23, y - 20, x + 23, y - 20, GOLD, 3)
		poly(x, y, [-14, -18, 18, -18, 18, 23, 2, 14, -14, 23], "cc6240")
		mid(x - 14, y - 2, 32, "妖", 20, PAPER, true)
		dot(x - 19, y - 28, 4, GOLD)
		return
	if building == "稻田":
		poly(x, y, [-32, 12, 0, -4, 32, 12, 0, 26], "a66b40")
		for j in [-1, 0, 1]:
			wheat(x + j * 15, y - 5 + abs(j) * 6)
		return
	if building == "果园":
		line(x, y + 21, x, y - 9, "ad704a", 8)
		for j in [-1, 1]:
			dot(x + 11 * j, y - 6, 15, "71994d")
		dot(x, y - 16, 15, "92b862")
		symbol(x, y - 6, "野果")
		return
	var accent = TONES[row]
	box(Rect2(x - 22, y - 6, 44, 29), "c58050", 3)
	box(Rect2(x - 8, y + 1, 16, 22), "553b34", 2)
	for d in [-1, 1]:
		box(Rect2(x + d * 15 - 4, y, 8, 11), "ffd488", 1)
	poly(x, y, [-34, -5, -22, -11, 0, -26, 22, -11, 34, -5, 26, -2, -26, -2], "20383b")
	line(x - 32, y - 5, x, y - 26, accent, 3)
	line(x, y - 26, x + 32, y - 5, accent, 3)
	line(x - 25, y + 23, x + 25, y + 23, "88634c", 4)
	if building == "仓库":
		for j in [-1, 0, 1]:
			box(Rect2(x + 15 * j - 7, y + 2, 14, 18), "d9a35f", 1, "643f29", 2)
	elif building != "住房":
		var recipe = Village.Recipes.BUILDINGS[building][0]
		symbol(x, y - 7, Village.Recipes.BOOK[recipe].product)


func tower(x, y, level):
	box(Rect2(x, y, 354, 224), "2a5459", 16)
	dot(x + 221, y + 74, 55, "e1bf83")
	dot(x + 221, y + 74, 48, "ffe3a7")
	for i in range(27):
		var sx = x + 12 + (i * 73) % 322
		var sy = y + 11 + (i * 37) % 98
		dot(sx, sy, 0.7 + i % 3 * 0.36, "ffe5ae")
	poly(
		x,
		y,
		[0, 134, 52, 69, 106, 121, 130, 105, 214, 165, 303, 94, 354, 149, 354, 194, 0, 194],
		"457070"
	)
	poly(
		x,
		y,
		[0, 123, 51, 147, 86, 113, 160, 171, 238, 155, 304, 128, 354, 101, 354, 200, 0, 200],
		"204349"
	)
	for i in range(6):
		var sx = x + [25, 52, 78, 278, 310, 330][i]
		var sy = y + 131 + i % 3 * 11
		line(sx, sy, sx, y + 195, INK, 4)
		for t in range(3):
			var w = 10 + 5 * t
			poly(sx, sy + 12 * t, [0, -19, w, 9, -w, 9], INK)
	box(Rect2(x, y + 178, 354, 32), INK, 0)
	box(Rect2(x, y + 187, 354, 37), INK, 14)
	var cx = x + 173
	line(cx, y + 20, cx, y + 73, GOLD, 3)
	dot(cx, y + 19, 4, GOLD)
	for i in range(5):
		var cy = y + 154 - i * 25
		var w = 43 - i * 4
		box(Rect2(cx - w, cy, w * 2, 25), "8f4736", 1)
		for j in [-1, 0, 1]:
			box(Rect2(cx + j * (w - 10) - 4, cy + 5, 8, 16), "ffda77" if i < level else "432e2b", 1)
		poly(cx, cy, [-w - 21, -4, -w, 0, 0, -20, w, 0, w + 21, -4, w + 8, 6, -w - 8, 6], "112b32")
		line(cx - w - 12, cy + 5, cx + w + 12, cy + 5, GOLD, 2)
		for d in [-1, 1]:
			dot(cx + d * (w + 10), cy + 11, 3, "ff9464")
	mid(x + 8, y + 201, 338, Village.VOICE[level], 18, PAPER, true)
