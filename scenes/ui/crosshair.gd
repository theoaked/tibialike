extends Control
## Crosshair customizado. Segue o mouse (ou a mira do gamepad) e desenha uma cruzinha + ponto
## central via _draw. Esconde o cursor do sistema enquanto o jogo está
## rodando; com o jogo pausado (menus, diálogos, loja, mapa-múndi — todos
## pausam via UIPause) some e devolve o cursor do sistema, para clicar na UI.
## Top-level pra ignorar transformações da árvore.

@export var color: Color = Color(1, 1, 1, 0.85)
@export var size_px: float = 12.0
@export var thickness: float = 2.0
@export var gap: float = 3.0
@export var dot_radius: float = 1.5

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_level = true
	# Roda mesmo pausado: é quem troca crosshair <-> cursor do sistema.
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

## Distância (px de tela) da crosshair ao player quando a mira é o gamepad.
@export var pad_distance: float = 90.0

func _process(_delta: float) -> void:
	var paused := get_tree().paused
	visible = not paused
	var want := Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_HIDDEN
	if Input.mouse_mode != want:
		Input.mouse_mode = want
	if paused:
		return
	global_position = _target_position()
	queue_redraw()

## Mouse por padrão; se o player está mirando com o gamepad (analógico
## direito / última direção de movimento), fica à frente dele na direção
## da mira (`player.get_aim_direction()`).
func _target_position() -> Vector2:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	# v8: mira travada — a crosshair fica em cima do alvo (e muda de cor).
	_locked = false
	if player and player.has_method("get_locked_target"):
		var locked: Variant = player.get_locked_target()
		if is_instance_valid(locked) and locked is Node2D:
			_locked = true
			return locked.get_global_transform_with_canvas().origin + Vector2(0, -6)
	if player and player.has_method("is_aiming_with_mouse") and not player.is_aiming_with_mouse():
		var screen_pos := player.get_global_transform_with_canvas().origin
		var dir: Vector2 = player.get_aim_direction()
		return screen_pos + dir * pad_distance
	return get_viewport().get_mouse_position()

var _locked := false
const LOCKED_COLOR := Color(1.0, 0.45, 0.25, 0.95)

func _draw() -> void:
	var s := size_px
	var g := gap
	var col := LOCKED_COLOR if _locked else color
	if _locked:
		s *= 1.3
		g *= 2.0
	# 4 segmentos formando a cruz com gap no centro.
	draw_line(Vector2(-s, 0), Vector2(-g, 0), col, thickness)
	draw_line(Vector2(g, 0), Vector2(s, 0), col, thickness)
	draw_line(Vector2(0, -s), Vector2(0, -g), col, thickness)
	draw_line(Vector2(0, g), Vector2(0, s), col, thickness)
	draw_circle(Vector2.ZERO, dot_radius, col)
