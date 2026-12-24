class_name DebugMode
extends RefCounted
## Modo de teste (data/debug.json). Só funciona com `"enabled": true`.
##  - godmode (F12): player não perde vida, mana nem vigor, e qualquer golpe
##    dele mata o alvo na hora. Não vai para o save (desliga ao reiniciar).
##  - teleporte: no mapa-múndi (M), clique com o botão DIREITO num ponto ou
##    aperte T / Y do gamepad para ir ao centro da vista.

const DEBUG_PATH := "res://data/debug.json"

static var godmode := false

static func toggle_godmode() -> void:
	godmode = not godmode

## Lê data/debug.json. Arquivo ausente/inválido = modo de teste desligado.
static func config() -> Dictionary:
	var f := FileAccess.open(DEBUG_PATH, FileAccess.READ)
	if f == null:
		return {}
	var data: Variant = JSON.parse_string(f.get_as_text())
	return data if data is Dictionary else {}

static func enabled() -> bool:
	return bool(config().get("enabled", false))

## `node` é o player (ou um nó filho dele, ex.: Stats)?
static func is_player(node: Node) -> bool:
	while node != null:
		if node.is_in_group("player"):
			return true
		node = node.get_parent()
	return false

## Teleporta o player para a célula livre mais próxima de `cell` no mapa
## atual. Retorna false se não houver chão livre por perto.
static func teleport_player(tree: SceneTree, cell: Vector2i) -> bool:
	var player := tree.get_first_node_in_group("player") as Node2D
	if player == null:
		return false
	var free: Vector2i = Grid.nearest_free(cell, player, 12)
	if not Grid.can_enter(free, player):
		return false
	var pos := Grid.cell_to_world(free)
	if player.get("_mover") != null:
		player._mover.teleport(pos)
	else:
		player.global_position = pos
	EventBus.toast_requested.emit("Teleporte: célula (%d, %d)" % [free.x, free.y])
	return true
