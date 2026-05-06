extends Node2D
## Efeito visual do swing melee. Filho de qualquer entidade que ataque
## em melee. Quando `play(direction)` é chamado, gira pra direção e
## desenha um arco que aparece por `duration` segundos com fade.

@export var duration: float = 0.15
@export var arc_radius: float = 38.0
@export var arc_half_angle_deg: float = 60.0
@export var arc_thickness: float = 4.0
@export var arc_color: Color = Color(1, 1, 1, 0.85)

var _alpha: float = 0.0

func _ready() -> void:
	visible = false
	z_index = 1

func play(direction: Vector2) -> void:
	if direction.length() < 0.001:
		return
	rotation = direction.angle()
	visible = true
	_alpha = 1.0
	queue_redraw()
	var tw := create_tween()
	tw.tween_method(_set_alpha, 1.0, 0.0, duration)
	tw.tween_callback(func(): visible = false)

func _set_alpha(value: float) -> void:
	_alpha = value
	queue_redraw()

func _draw() -> void:
	if not visible:
		return
	var color := Color(arc_color.r, arc_color.g, arc_color.b, arc_color.a * _alpha)
	# Arco aproximado por linha discretizada — em rotação local, o "frente"
	# é +X. Desenhamos no semi-plano direito.
	var half_angle := deg_to_rad(arc_half_angle_deg)
	var segments := 18
	var start := -half_angle
	var step := (half_angle * 2.0) / segments
	var prev := Vector2(cos(start), sin(start)) * arc_radius
	for i in range(1, segments + 1):
		var a := start + step * i
		var cur := Vector2(cos(a), sin(a)) * arc_radius
		draw_line(prev, cur, color, arc_thickness)
		prev = cur
