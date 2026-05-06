extends Control
## Crosshair customizado. Segue o mouse e desenha uma cruzinha + ponto
## central via _draw. Esconde o cursor do sistema enquanto o jogo está
## focado. Top-level pra ignorar transformações da árvore.

@export var color: Color = Color(1, 1, 1, 0.85)
@export var size_px: float = 12.0
@export var thickness: float = 2.0
@export var gap: float = 3.0
@export var dot_radius: float = 1.5

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_level = true
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func _process(_delta: float) -> void:
	global_position = get_viewport().get_mouse_position()
	queue_redraw()

func _draw() -> void:
	var s := size_px
	var g := gap
	# 4 segmentos formando a cruz com gap no centro.
	draw_line(Vector2(-s, 0), Vector2(-g, 0), color, thickness)
	draw_line(Vector2(g, 0), Vector2(s, 0), color, thickness)
	draw_line(Vector2(0, -s), Vector2(0, -g), color, thickness)
	draw_line(Vector2(0, g), Vector2(0, s), color, thickness)
	draw_circle(Vector2.ZERO, dot_radius, color)
