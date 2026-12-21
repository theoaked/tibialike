extends Node2D
class_name AreaFX
## Efeito visual de magia em área (ex: Redemoinho). Um anel que expande de
## 30% até `radius` enquanto some, e depois se remove sozinho. Criado em
## runtime pelo SpellCaster (`AreaFX.new()`), sem cena própria.

var radius: float = 64.0
var color: Color = Color(1, 1, 1)
var duration: float = 0.25

var _t: float = 0.0

func _ready() -> void:
	z_index = 1

func _process(delta: float) -> void:
	_t += delta
	if _t >= duration:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var k := clampf(_t / duration, 0.0, 1.0)
	var r := radius * lerpf(0.3, 1.0, k)
	var c := Color(color.r, color.g, color.b, 0.9 * (1.0 - k))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, c, 3.0)
	draw_circle(Vector2.ZERO, r, Color(c.r, c.g, c.b, c.a * 0.15))
