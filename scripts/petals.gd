extends Control
## Slow, stepped motion on the village's 3 px grid. Decorative only.
var elapsed := 0.0
var running := true
var last := 0.0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE

func _process(delta:float) -> void:
	if not running:
		return
	elapsed += delta
	if elapsed-last >= 0.08:
		last = elapsed
		queue_redraw()

func _draw() -> void:
	for i in 40:
		var x:=fposmod(i*113+elapsed*7+sin(elapsed*1.3+i)*5,480)
		var y:=fposmod(i*79+elapsed*(7+i%4),194)+77
		var p:=Vector2(floor(x),floor(y))*3
		draw_rect(Rect2(p,Vector2(6,3)),Color("ed8580"))
		draw_rect(Rect2(p+Vector2(3,-3 if sin(i+elapsed*3)>0 else 3),Vector2(3,3)),Color("ffd0af"))
