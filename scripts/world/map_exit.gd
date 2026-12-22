extends Area2D
class_name MapExit
## Saída de mapa (escada / passagem). Quando o player entra na área:
##  - `auto_trigger = true`  → troca de mapa na hora;
##  - `auto_trigger = false` → mostra o prompt (ex: "E para descer") e espera
##    a ação `interact`.
## O destino é `target_map` + `target_spawn` (nome de um Marker2D no grupo
## `spawn_point` do mapa destino). Desenha a própria escada (não depende de
## tile no atlas).
## v7: se `target_map` ainda não existe no WorldManager (entrada de dungeon
## reservada para a parte 4), a escada aparece fechada por grades e ativar
## só mostra o aviso "Em breve" — basta registrar o mapa em
## WorldManager.MAPS para ela abrir.

@export var target_map: String = "overworld"
@export var target_spawn: String = "PlayerSpawn"
@export var prompt: String = "E para descer"
@export var auto_trigger: bool = false
## "down" desenha escada descendo (entrada de dungeon), "up" subindo,
## "none" não desenha nada (passagem invisível).
@export_enum("down", "up", "none") var stairs_style: String = "down"
@export var area_size: Vector2 = Vector2(32, 32)

var _player_inside: bool = false
var _label: Label

func _ready() -> void:
	add_to_group("map_exit")
	add_to_group("interactable")
	collision_layer = 8  # Interactable
	collision_mask = 2   # Player
	monitorable = false
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = area_size
	shape.shape = rect
	add_child(shape)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_label = Label.new()
	_label.text = prompt
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-60, -area_size.y / 2.0 - 22)
	_label.size = Vector2(120, 16)
	_label.add_theme_font_size_override("font_size", 10)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 3)
	_label.visible = false
	add_child(_label)
	queue_redraw()

func _draw() -> void:
	if stairs_style == "none":
		return
	var w := area_size.x
	var h := area_size.y
	var r := Rect2(-w / 2.0, -h / 2.0, w, h)
	draw_rect(r, Color(0.08, 0.07, 0.07))
	# Degraus: claros em cima (escada descendo) ou embaixo (subindo).
	var steps := 5
	for i in steps:
		var t := float(i) / float(steps - 1)
		if stairs_style == "up":
			t = 1.0 - t
		var shade := lerpf(0.62, 0.18, t)
		var inset := lerpf(1.0, 6.0, t)
		var y := r.position.y + i * h / steps
		draw_rect(Rect2(r.position.x + inset, y + 1, w - inset * 2.0, h / steps - 2),
			Color(shade, shade * 0.95, shade * 0.88))
	draw_rect(r, Color(0.35, 0.3, 0.25), false, 1.0)
	if not is_open():
		# Grades de ferro: entrada reservada (ainda sem mapa).
		for i in 4:
			var x := r.position.x + 4.0 + i * (w - 8.0) / 3.0
			draw_line(Vector2(x, r.position.y + 1), Vector2(x, r.end.y - 1), Color(0.55, 0.55, 0.6), 2.0)
		draw_line(Vector2(r.position.x + 1, 0), Vector2(r.end.x - 1, 0), Color(0.55, 0.55, 0.6), 2.0)

## O mapa de destino existe? (false = entrada reservada, "Em breve".)
func is_open() -> bool:
	var wm := get_node_or_null("/root/WorldManager")
	return wm == null or not wm.has_method("has_map") or wm.has_map(target_map)

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	_player_inside = true
	if auto_trigger:
		activate()
	else:
		_label.visible = true

func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		_player_inside = false
		_label.visible = false

## Interface `interactable` (Player._try_interact): só vale com o player
## dentro da área e sem auto_trigger.
var interact_range: float = 64.0

func can_interact(_player: Node = null) -> bool:
	return _player_inside and not auto_trigger

func interact(_player: Node = null) -> void:
	activate()

## Dispara a troca de mapa (também usado pelos testes).
func activate() -> void:
	if WorldManager.is_changing():
		return
	if not is_open():
		EventBus.toast_requested.emit("Em breve: %s" % prompt.trim_prefix("E: "))
		return
	_label.visible = false
	WorldManager.change_map(target_map, target_spawn)
