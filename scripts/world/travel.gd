class_name Travel
extends RefCounted
## Viagem rápida (v7 parte 5): CARROÇA entre as cidades grandes e BARCO
## saindo do cais do Porto da Bruma.
##
## Dados: bloco `travel` de data/world_layout.json (redes `cart` e `boat`:
## paradas, preço base, preço por célula, paradas sempre abertas). As
## paradas são NPCs do overworld (cocheiros/barqueiros) gerados por
## tools/build_overworld.gd com os metadados:
##   travel_net   = "cart" | "boat"   (rede que ESTE NPC atende)
##   travel_stop  = id da parada (id do assentamento ou do desembarque)
##   arrive_cell  = Vector2i — célula andável ao lado do NPC onde o player chega
## Um NPC pode atender as duas redes no mesmo lugar (Porto: cocheira e
## barqueiro são NPCs diferentes, cada um com a sua rede).
##
## Regras:
##  - preço = base + distância (células, linha reta entre as paradas) ×
##    per_cell, arredondado para múltiplo de 5;
##  - só leva para paradas JÁ VISITADAS (MapFog: a célula de chegada já foi
##    descoberta no mapa-múndi), menos as `always_open` da rede (o barco
##    conhece a rota da Enseada desde o começo);
##  - cobra o ouro, escurece a tela, põe o player na célula livre mais
##    próxima da chegada (Grid.nearest_free) e clareia.
##
## A UI é o DialoguePanel: a escolha `{"action": "travel_menu"}` no diálogo
## do cocheiro lista `options()`; cada destino chama `go()`.

const LAYOUT_PATH := "res://data/world_layout.json"
const MAP_ID := "overworld"
const FADE_TIME := 0.3

static var _cfg: Dictionary = {}

## Bloco `travel` do world_layout.json (cacheado).
static func config() -> Dictionary:
	if _cfg.is_empty():
		var f := FileAccess.open(LAYOUT_PATH, FileAccess.READ)
		if f:
			var data: Variant = JSON.parse_string(f.get_as_text())
			if data is Dictionary:
				_cfg = data.get("travel", {})
	return _cfg

static func net(net_id: String) -> Dictionary:
	return config().get(net_id, {})

static func net_name(net_id: String) -> String:
	return String(net(net_id).get("name", net_id))

## Nome exibido da parada (assentamento ou desembarque).
static func stop_name(stop_id: String) -> String:
	return String(config().get("names", {}).get(stop_id, stop_id))

## NPC da parada `stop_id` na rede `net_id` no mapa atual (ou null).
static func stop_npc(tree: SceneTree, net_id: String, stop_id: String) -> Node:
	for n in tree.get_nodes_in_group("npc"):
		if n.has_meta("travel_stop") and String(n.get_meta("travel_stop")) == stop_id \
				and String(n.get_meta("travel_net", "")) == net_id:
			return n
	return null

## Célula de chegada da parada (Vector2i(-99999, -99999) se não existe).
static func stop_cell(tree: SceneTree, net_id: String, stop_id: String) -> Vector2i:
	var n := stop_npc(tree, net_id, stop_id)
	if n == null:
		return Vector2i(-99999, -99999)
	return n.get_meta("arrive_cell", Grid.world_to_cell((n as Node2D).global_position))

static func price(tree: SceneTree, net_id: String, from_id: String, to_id: String) -> int:
	var cfg := net(net_id)
	var a := stop_cell(tree, net_id, from_id)
	var b := stop_cell(tree, net_id, to_id)
	var raw := float(cfg.get("base", 10)) + Vector2(a).distance_to(Vector2(b)) * float(cfg.get("per_cell", 0.3))
	return maxi(5, int(round(raw / 5.0)) * 5)

## Destino liberado: sempre aberto na rede ou já visitado (MapFog).
static func is_open(tree: SceneTree, net_id: String, to_id: String) -> bool:
	if to_id in net(net_id).get("always_open", []):
		return true
	var fog := tree.root.get_node_or_null("MapFog")
	return fog != null and fog.is_revealed(MAP_ID, stop_cell(tree, net_id, to_id))

## Destinos a partir de `from_id`: [{id, name, price, open}], na ordem do JSON.
static func options(tree: SceneTree, net_id: String, from_id: String) -> Array:
	var out: Array = []
	for s in net(net_id).get("stops", []):
		var sid := String(s)
		if sid == from_id or stop_npc(tree, net_id, sid) == null:
			continue
		out.append({"id": sid, "name": stop_name(sid), "price": price(tree, net_id, from_id, sid),
			"open": is_open(tree, net_id, sid)})
	return out

static func _player_inventory(tree: SceneTree) -> Inventory:
	var player := tree.get_first_node_in_group("player")
	return player.get_node_or_null("Inventory") as Inventory if player else null

## Viaja. Retorna "" se partiu, ou o motivo da recusa ("closed", "gold",
## "unknown", "busy"). A troca de posição acontece no meio do fade (assíncrono);
## `instant` = sem fade (testes).
static func go(tree: SceneTree, net_id: String, from_id: String, to_id: String, instant: bool = false) -> String:
	if from_id == to_id or stop_npc(tree, net_id, to_id) == null or not (to_id in net(net_id).get("stops", [])):
		return "unknown"
	if not is_open(tree, net_id, to_id):
		EventBus.toast_requested.emit("Você ainda não conhece o caminho para %s." % stop_name(to_id))
		return "closed"
	var inv := _player_inventory(tree)
	var cost := price(tree, net_id, from_id, to_id)
	if inv == null or not inv.spend_gold(cost):
		EventBus.toast_requested.emit("Ouro insuficiente: a viagem custa %d." % cost)
		return "gold"
	var dest := stop_cell(tree, net_id, to_id)
	if instant:
		_arrive(tree, dest, to_id)
	else:
		_fade_and_arrive(tree, dest, to_id)
	return ""

static func _fade_and_arrive(tree: SceneTree, dest: Vector2i, to_id: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 99
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var rect := ColorRect.new()
	rect.color = Color(0, 0, 0, 0)
	rect.mouse_filter = Control.MOUSE_FILTER_STOP
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(rect)
	tree.root.add_child(layer)
	UIPause.acquire(layer)
	var tw := layer.create_tween()
	tw.tween_property(rect, "color:a", 1.0, FADE_TIME)
	await tw.finished
	_arrive(tree, dest, to_id)
	var tw2 := layer.create_tween()
	tw2.tween_interval(0.15)
	tw2.tween_property(rect, "color:a", 0.0, FADE_TIME)
	await tw2.finished
	UIPause.release(layer)
	layer.queue_free()

## Põe o player na célula livre mais próxima de `dest`.
static func _arrive(tree: SceneTree, dest: Vector2i, to_id: String) -> void:
	var player := tree.get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var free: Vector2i = Grid.nearest_free(dest, player, 10)
	var pos := Grid.cell_to_world(free)
	if player.get("_mover") != null:
		player._mover.teleport(pos)
	else:
		player.global_position = pos
	if player is CharacterBody2D:
		(player as CharacterBody2D).velocity = Vector2.ZERO
	var cam := player.get_node_or_null("Camera2D") as Camera2D
	if cam:
		cam.reset_smoothing()
	EventBus.toast_requested.emit("Você chegou: %s" % stop_name(to_id))
