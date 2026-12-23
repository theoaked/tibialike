extends Control
## Linha fina de XP ao longo da base da tela (HUD v8). A área do controle é
## um pouco mais alta que a linha desenhada, pra ficar fácil passar o mouse
## e ver o tooltip (nível e XP).

const LINE_H := 5.0
const C_BG := Color(0.04, 0.03, 0.02, 0.8)
const C_EDGE := Color(0.54, 0.38, 0.13, 0.9)
const C_FILL := Color(0.86, 0.66, 0.24)
const C_FILL_HI := Color(1.0, 0.86, 0.45)
const C_TICK := Color(0.04, 0.03, 0.02, 0.7)

var value: float = 0.0
var max_value: float = 1.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS

func set_values(cur: float, mx: float) -> void:
	value = cur
	max_value = maxf(mx, 1.0)
	queue_redraw()

func ratio() -> float:
	return clampf(value / max_value, 0.0, 1.0)

func line_rect() -> Rect2:
	return Rect2(0, size.y - LINE_H, size.x, LINE_H)

func _draw() -> void:
	var r := line_rect()
	draw_rect(r, C_BG)
	var w := floorf(r.size.x * ratio())
	if w > 0.0:
		draw_rect(Rect2(r.position + Vector2(0, 1), Vector2(w, LINE_H - 1)), C_FILL)
		draw_rect(Rect2(r.position + Vector2(0, 1), Vector2(w, 1)), C_FILL_HI)
	draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), C_EDGE)
	# Marcas a cada 10%.
	for i in range(1, 10):
		var x := floorf(r.size.x * i / 10.0)
		draw_rect(Rect2(x, r.position.y + 1, 1, LINE_H - 1), C_TICK)
