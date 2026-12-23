extends RefCounted
## Habilidade: PORTAL de viagem (v9, Agente T2). Magia `"type": "ability"`,
## `"script": "res://scripts/abilities/portal.gd"`, bloco `portal`:
##
##   "portal": {"kinds": ["city", "village", "port"], "return_time": 60}
##
## Destinos = cidades/vilarejos/porto do `data/world_layout.json`
## (`settlements`) já VISITADOS — `MapFog.is_revealed("overworld", célula)`.
## Abre o seletor (`scenes/ui/portal_picker.gd`, teclado/gamepad); escolher
## leva o player para o tile livre mais perto do centro do lugar (de uma
## dungeon: troca para o overworld primeiro). Cancelar ou nenhum destino:
## devolve a mana (a recarga fica). Melhoria: mod `portal_return` > 0 deixa
## um portal de volta (`portal_gate.gd`) ao lado da chegada por
## `return_time` s, que leva de volta ao ponto de partida (mesmo mapa ou não).

const U := preload("res://scripts/abilities/ability_util.gd")
const LAYOUT := "res://data/world_layout.json"
const OVERWORLD := "overworld"
const PICKER := "res://scenes/ui/portal_picker.gd"
const GATE := "res://scripts/abilities/portal_gate.gd"

static func cast(caster: Node, spell: Dictionary, stats: Node, _dir: Vector2, _target: Vector2) -> void:
	var p: Dictionary = spell.get("portal", {})
	var dests := destinations(p.get("kinds", ["city", "village", "port"]))
	var visited: Array = dests.filter(func(d): return bool(d["visited"]))
	if visited.is_empty():
		U.refund(caster, stats, spell)
		U.toast("Nenhuma cidade ou vilarejo visitado ainda.")
		return
	var picker: Node = load(PICKER).new()
	picker.name = "PortalPicker"
	caster.get_tree().root.add_child(picker)
	picker.call("open", visited)
	picker.connect("chosen", func(d: Dictionary): travel(caster, d, float(stats.call("get_mod", "portal_return")) > 0.0, float(p.get("return_time", 60.0))))
	picker.connect("cancelled", func(): U.refund(caster, stats, spell))

## Todos os lugares do layout com `visited` (MapFog): [{id, name, type, cell: Vector2i, visited}].
static func destinations(kinds: Array = ["city", "village", "port"]) -> Array:
	var out: Array = []
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT)) if FileAccess.file_exists(LAYOUT) else null
	if not (data is Dictionary):
		return out
	var fog := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("MapFog")
	for s in data.get("settlements", []):
		if not (s is Dictionary) or not kinds.has(String(s.get("type", ""))):
			continue
		var c: Array = s.get("cell", [0, 0])
		var cell := Vector2i(int(c[0]), int(c[1]))
		out.append({"id": String(s.get("id", "")), "name": String(s.get("name", "?")), "type": String(s.get("type", "")),
			"cell": cell, "visited": fog != null and bool(fog.call("is_revealed", OVERWORLD, cell))})
	return out

## Lugar por id ({} se não existe).
static func find(id: String) -> Dictionary:
	for d in destinations(["city", "village", "port", "ruin"]):
		if d["id"] == id:
			return d
	return {}

## Leva o player ao destino. Recusa (false) lugar não visitado.
static func travel(player: Node, dest: Dictionary, with_return := false, return_time := 60.0) -> bool:
	if dest.is_empty() or not bool(dest.get("visited", false)) or not (player is Node2D):
		U.toast("Você ainda não visitou esse lugar.")
		return false
	var from_map := _current_map()
	var from_pos := (player as Node2D).global_position
	U.spawn_fx("portal_open", from_pos)
	U.toast("Portal: %s" % String(dest.get("name", "")))
	var arrive := func():
		var pos := place_player(player, dest["cell"])
		if with_return:
			var gate: Node2D = load(GATE).new()
			gate.call("setup", from_map, from_pos, return_time, "Voltar")
			var gc := Grid.nearest_free(Grid.world_to_cell(pos) + Vector2i(1, 0), gate, 4)
			gate.global_position = Grid.cell_to_world(gc)
			U.world_parent(player.get_tree()).add_child(gate)
	go_to_map(player, OVERWORLD, arrive)
	return true

## Troca para `map_id` se preciso e chama `then` com o mapa pronto.
static func go_to_map(player: Node, map_id: String, then: Callable) -> void:
	var wm := player.get_tree().root.get_node_or_null("WorldManager")
	if wm == null or _current_map() == map_id or not bool(wm.call("has_map", map_id)):
		then.call()
		return
	var bus := player.get_tree().root.get_node_or_null("EventBus")
	bus.map_changed.connect(func(_id): then.call_deferred(), CONNECT_ONE_SHOT)
	wm.call("change_map", map_id, "PlayerSpawn")

## Põe o player no tile livre mais perto de `cell` (centro do lugar).
static func place_player(player: Node, cell: Vector2i) -> Vector2:
	var free: Vector2i = Grid.nearest_free(cell, player, 16)
	var pos := Grid.cell_to_world(free)
	var mover: Variant = player.get("_mover")
	if mover != null:
		mover.call("teleport", pos)
	else:
		(player as Node2D).global_position = pos
	var cam := player.get_node_or_null("Camera2D") as Camera2D
	if cam:
		cam.reset_smoothing()
	U.spawn_fx("portal_open", pos)
	return pos

static func _current_map() -> String:
	var wm := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("WorldManager")
	return String(wm.get("current_map_id")) if wm else ""
