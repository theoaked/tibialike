extends RefCounted
class_name QuestTarget
## Resolve PARA ONDE o marcador de uma quest deve apontar (minimapa). Sem
## campo novo de JSON — regra do contrato (docs/roadmap_v3.md):
##  - status `completable`     → NPC `giver_npc_id` (grupo "npc");
##  - objetivo `talk`          → NPC `objective.target`;
##  - objetivo `kill`          → spawner mais próximo com `mob_id` alvo
##                               (sem spawner: inimigo vivo mais próximo);
##  - objetivo `collect`       → item no chão com `item_id` alvo OU spawner
##                               de mob que dropa o item (o mais próximo);
##  - alvo em outro mapa       → `MapExit` (grupo "map_exit") cujo
##                               `target_map` leva até lá. Usa o campo
##                               opcional `marker_map` da quest; se o alvo
##                               (NPC etc.) não existe no mapa atual e não há
##                               `marker_map`, aponta para a saída rumo à
##                               cidade (overworld; era "town").
## Tudo estático pra poder ser chamado pelo minimapa e por testes.

const HOME_MAP := "overworld"

## Cores por posição no tracker (a 1ª = quest focada).
const COLORS := [
	Color(1.0, 0.85, 0.2),   # dourado
	Color(0.35, 0.85, 1.0),  # ciano
	Color(1.0, 0.45, 0.85),  # rosa
	Color(0.55, 1.0, 0.45),  # verde-lima
	Color(1.0, 0.6, 0.3),    # laranja
]

static func color_for_index(i: int) -> Color:
	return COLORS[i % COLORS.size()]

## Retorna {pos: Vector2, kind: String, node: Node} ou {} se nada encontrado.
## `kind`: "npc" | "spawner" | "enemy" | "item" | "exit".
static func find_target(tree: SceneTree, quest_id: String, from: Vector2) -> Dictionary:
	var q := QuestDB.get_quest(quest_id)
	if q.is_empty():
		return {}
	var status := QuestLog.get_status_string(quest_id)
	var obj: Dictionary = q.get("objective", {})
	var otype := String(obj.get("type", ""))
	var target := String(obj.get("target", ""))
	var cur_map := current_map_id(tree)
	var marker_map := String(q.get("marker_map", ""))
	var found := {}
	if status == "completable":
		found = _npc(tree, String(q.get("giver_npc_id", "")))
		if found.is_empty():
			return _exit_to(tree, HOME_MAP, from) if cur_map != HOME_MAP else {}
		return found
	if status != "active":
		return {}
	# Objetivo em outro mapa (dica explícita na quest).
	if not marker_map.is_empty() and marker_map != cur_map:
		var ex := _exit_to(tree, marker_map, from)
		if not ex.is_empty():
			return ex
	match otype:
		"talk":
			found = _npc(tree, target)
		"kill":
			found = _nearest(from, _spawners_for(tree, func(mob_id: String) -> bool: return mob_id == target), "spawner")
			if found.is_empty():
				found = _nearest(from, _enemies_of(tree, target), "enemy")
		"collect":
			var items := _nearest(from, _ground_items(tree, target), "item")
			var spawners := _nearest(from, _spawners_for(tree, func(mob_id: String) -> bool: return _drops_item(mob_id, target)), "spawner")
			found = _closer(from, items, spawners)
	if found.is_empty() and cur_map != HOME_MAP and marker_map != cur_map:
		found = _exit_to(tree, HOME_MAP, from)
	return found

# --- Mapa atual / chão -----------------------------------------------------

## TileMapLayer de chão do mapa atual: grupo "minimap_ground" (contrato B);
## fallback: TileMapLayer chamado "Ground" na cena (town_tiles.tscn).
static func find_ground(tree: SceneTree) -> TileMapLayer:
	for n in tree.get_nodes_in_group("minimap_ground"):
		if n is TileMapLayer and n.is_inside_tree():
			return n
	var root: Node = tree.current_scene if tree.current_scene else tree.root
	var g := root.find_child("Ground", true, false)
	if g is TileMapLayer:
		return g
	return null

## map_id atual: WorldManager (se existir) → ancestral do chão com `map_id`
## → "overworld".
static func current_map_id(tree: SceneTree) -> String:
	var wm := tree.root.get_node_or_null("WorldManager")
	if wm:
		for prop in ["current_map_id", "map_id", "current_map"]:
			var v = wm.get(prop)
			if v is String and not String(v).is_empty():
				return v
			if v is StringName and not String(v).is_empty():
				return String(v)
	var n: Node = find_ground(tree)
	while n:
		var v = n.get("map_id")
		if v != null and not String(v).is_empty():
			return String(v)
		n = n.get_parent()
	return HOME_MAP

## Nó raiz do mapa atual (pai do chão subindo até o filho direto da cena).
static func map_root(tree: SceneTree) -> Node:
	var g := find_ground(tree)
	var scene: Node = tree.current_scene if tree.current_scene else tree.root
	if g == null:
		return scene
	var n: Node = g
	while n.get_parent() and n.get_parent() != scene and n.get_parent() != tree.root:
		n = n.get_parent()
	return n

# --- Buscas ------------------------------------------------------------------

static func _npc(tree: SceneTree, npc_id: String) -> Dictionary:
	if npc_id.is_empty():
		return {}
	for n in tree.get_nodes_in_group("npc"):
		if n is Node2D and str(n.get("npc_id")) == npc_id:
			return {"pos": (n as Node2D).global_position, "kind": "npc", "node": n}
	return {}

static func _exit_to(tree: SceneTree, map_id: String, from: Vector2) -> Dictionary:
	var exits: Array = []
	for n in tree.get_nodes_in_group("map_exit"):
		if n is Node2D and str(n.get("target_map")) == map_id:
			exits.append(n)
	return _nearest(from, exits, "exit")

static func _spawners_for(tree: SceneTree, pred: Callable) -> Array:
	var out: Array = []
	for n in map_root(tree).find_children("*", "Node2D", true, false):
		if (n is EnemySpawner or n.is_in_group("enemy_spawner")) and n.get("mob_id") != null:
			if pred.call(str(n.get("mob_id"))):
				out.append(n)
	return out

static func _drops_item(mob_id: String, item_id: String) -> bool:
	for entry in MobDB.get_loot(mob_id):
		if String(entry.get("item_id", "")) == item_id:
			return true
	return false

static func _enemies_of(tree: SceneTree, mob_id: String) -> Array:
	var out: Array = []
	for n in tree.get_nodes_in_group("enemy"):
		if n is Node2D and str(n.get("enemy_id")) == mob_id:
			out.append(n)
	return out

## Itens no chão: Area2D com propriedade `item_id` (ItemPickup).
static func _ground_items(tree: SceneTree, item_id: String) -> Array:
	var out: Array = []
	for n in map_root(tree).find_children("*", "Area2D", true, false):
		# Pickup já coletado esperando respawn fica escondido (ItemPickup).
		if n.get("item_id") != null and str(n.get("item_id")) == item_id and (n as CanvasItem).visible:
			out.append(n)
	return out

static func _nearest(from: Vector2, nodes: Array, kind: String) -> Dictionary:
	var best: Node2D = null
	var best_d := INF
	for n in nodes:
		if not is_instance_valid(n):
			continue
		var d := from.distance_squared_to((n as Node2D).global_position)
		if d < best_d:
			best_d = d
			best = n
	if best == null:
		return {}
	return {"pos": best.global_position, "kind": kind, "node": best}

static func _closer(from: Vector2, a: Dictionary, b: Dictionary) -> Dictionary:
	if a.is_empty():
		return b
	if b.is_empty():
		return a
	return a if from.distance_squared_to(a["pos"]) <= from.distance_squared_to(b["pos"]) else b
