extends Node2D
## Portal de volta (v9, Agente T2): aparece ao lado da chegada do Portal
## quando o player tem o passivo `portal_return`. Interagível (E / A /
## clique, contrato `interactable`): leva de volta ao ponto de partida
## (troca de mapa se a partida foi em outro mapa). Some depois de
## `life_left` s ou ao ser usado; filho do mapa atual (some na troca).

const PortalScript := preload("res://scripts/abilities/portal.gd")
const U := preload("res://scripts/abilities/ability_util.gd")

var back_map := ""
var back_pos := Vector2.ZERO
var life_left := 60.0
var label := "Voltar"
var interact_range := 48.0
var _t := 0.0

func setup(map_id: String, pos: Vector2, seconds: float, text := "Voltar") -> void:
	back_map = map_id
	back_pos = pos
	life_left = seconds
	label = text

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("portal_gate")
	z_index = 1

func get_interact_label() -> String:
	return "%s (%ds)" % ["Portal de volta", int(ceil(life_left))]

func interact(player: Node) -> void:
	if is_queued_for_deletion():
		return
	var map_id := back_map
	var pos := back_pos
	U.toast("Portal de volta")
	PortalScript.go_to_map(player, map_id, func():
		PortalScript.place_player(player, Grid.world_to_cell(pos)))
	queue_free()

func _process(delta: float) -> void:
	_t += delta
	life_left -= delta
	if life_left <= 0.0:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 3.0)
	var c := Color(0.55, 0.75, 1.0)
	draw_set_transform(Vector2(0, 2), 0.0, Vector2(1.0, 1.35))
	draw_circle(Vector2.ZERO, 11.0, Color(0.1, 0.15, 0.35, 0.75))
	draw_arc(Vector2.ZERO, 11.0, 0, TAU, 28, Color(c.r, c.g, c.b, 0.9), 2.0)
	draw_arc(Vector2.ZERO, 7.0 + pulse * 2.0, _t * 2.0, _t * 2.0 + PI * 1.4, 18, Color(0.9, 0.95, 1.0, 0.8), 1.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
