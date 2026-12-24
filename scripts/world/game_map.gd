extends Node2D
class_name GameMap
## Raiz de um mapa (`scenes/world/world_<map_id>.tscn`). O WorldManager
## instancia a cena como nó `World` dentro de `main.tscn` e troca quando o
## player passa por um `MapExit`.
##
## Contrato (ver docs/roadmap_v3.md → "Mapas"):
##  - `map_id` estável ("overworld", "crypt", "cave") — é o que vai no save.
##    ("town" = mapa antigo, hoje apelido de "overworld" no WorldManager.)
##  - um `TileMapLayer` de chão no grupo `"minimap_ground"` (minimapa).
##  - spawn points = `Marker2D` no grupo `"spawn_point"` (nome do nó é o id).
##  - saídas = `MapExit` no grupo `"map_exit"`.

@export var map_id: String = "overworld"
## Nome mostrado ao jogador na troca de mapa (toast).
@export var display_name: String = "Cidade"
## Dungeon? (o WorldManager manda o player de volta à cidade ao morrer
## lá dentro.)
@export var is_dungeon: bool = false

func _ready() -> void:
	add_to_group("game_map")
	var tiles := get_node_or_null("OverworldTiles")
	if tiles and tiles.has_node("Ground") and tiles.has_node("Objects"):
		# As fileiras do cenário e os NPCs compartilham a ordenação por Y.
		y_sort_enabled = true
		tiles.z_index = -2
		var relief := preload("res://scripts/world/overworld_relief.gd").new()
		relief.name = "OverworldRelief"
		relief.setup(tiles)
		add_child(relief)
		move_child(relief, tiles.get_index() + 1)
		if map_id == "overworld":
			WorldManager.place_exploration_chests(self)

## TileMapLayer de chão (primeiro do grupo `minimap_ground` dentro do mapa).
func get_ground() -> TileMapLayer:
	if not is_inside_tree():
		return null
	for n in get_tree().get_nodes_in_group("minimap_ground"):
		if n is TileMapLayer and is_ancestor_of(n):
			return n
	return null

## Retângulo do mapa em pixels globais (área pintada do chão). Usado pra
## limitar a câmera.
func get_world_rect() -> Rect2:
	var ground := get_ground()
	if ground == null:
		return Rect2()
	var used := ground.get_used_rect()
	var ts := ground.tile_set.tile_size if ground.tile_set else Vector2i(32, 32)
	var top_left := ground.to_global(Vector2(used.position * ts))
	return Rect2(top_left, Vector2(used.size * ts))

## Spawn point pelo nome (ou null).
func get_spawn_point(spawn_name: String) -> Node2D:
	if not is_inside_tree():
		return null
	for n in get_tree().get_nodes_in_group("spawn_point"):
		if n is Node2D and is_ancestor_of(n) and String(n.name) == spawn_name:
			return n
	return null
