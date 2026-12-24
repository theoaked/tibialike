extends Control
class_name Minimap
## Minimapa (canto superior direito do HUD).
##
## Fundo: o TileMapLayer de chão do mapa atual (grupo "minimap_ground";
## fallback: TileMapLayer "Ground" da cena) vira uma Image com 1 pixel por
## tile (v7 parte 2: cor MÉDIA do tile, via `MapRender` — o mesmo pré-render
## do mapa-múndi; as camadas irmãs, ex. "Objects", são misturadas por cima).
## Fica em cache por mapa, então trocar de mapa e voltar é grátis. Sem a
## imagem do atlas, cai nas cores por tipo (`classify_tile`: custom data
## "name" do tileset; sem custom data, tile com colisão = parede).
##
## Desempenho (mapa grande, ex. overworld 600 × 450): o pré-render é feito
## uma vez; a cada frame só o pedaço visível da imagem é desenhado
## (`draw_texture_rect_region`) e só os mobs dentro da moldura viram ponto.
##
## Pontos: player (seta na direção do movimento), NPCs (grupo "npc"),
## inimigos (grupo "enemy", cor por rank), saídas (grupo "map_exit") e os
## marcadores de quest (QuestTarget; losango, ou seta presa na borda quando o
## alvo está fora da área visível). Quest focada = 1ª do tracker (maior).
##
## Modos (tecla N / L3, ação "toggle_minimap"): MINI (zoom fixo centrado no
## player) → BIG (mapa inteiro no centro da tela) → HIDDEN → MINI...
## (v7 parte 2: a tecla M passou para o mapa-múndi, `scenes/ui/world_map.*`.)
## No modo BIG a névoa do MapFog cobre o que ainda não foi visitado (como no
## mapa-múndi) e as saídas escondidas na névoa não aparecem.

enum Mode { MINI, BIG, HIDDEN }

const MINI_SIZE := Vector2(200, 200)
const MINI_PX_PER_TILE := 5.0
const BIG_SIZE := Vector2(760, 520)
const TARGET_REFRESH := 0.25

const C_BG := Color(0.05, 0.06, 0.08, 0.85)
const C_BORDER := Color(0.85, 0.78, 0.55, 0.95)
const C_PLAYER := Color(1, 1, 1)
const C_NPC := Color(0.35, 0.75, 1.0)
const C_EXIT := Color(0.3, 1.0, 0.95)
const C_FOG := Color(0.06, 0.05, 0.04, 1.0)
const C_ENEMY := {
	"normal": Color(0.95, 0.25, 0.2),
	"elite": Color(0.85, 0.88, 0.95),
	"boss": Color(1.0, 0.75, 0.1),
}

## Cores do terreno por categoria (ver classify_tile).
const TILE_COLORS := {
	"grass": Color(0.27, 0.46, 0.22),
	"bush": Color(0.2, 0.38, 0.17),
	"dirt": Color(0.47, 0.37, 0.24),
	"road": Color(0.62, 0.6, 0.53),
	"floor": Color(0.36, 0.34, 0.31),
	"shallow_water": Color(0.32, 0.58, 0.82),
	"water": Color(0.14, 0.3, 0.66),
	"wall": Color(0.16, 0.14, 0.13),
	"house": Color(0.5, 0.33, 0.22),
	"tree": Color(0.1, 0.27, 0.1),
	"object": Color(0.42, 0.32, 0.22),
}

# Cache de imagens por mapa: chave -> {tex: ImageTexture, origin: Vector2i}
static var _cache: Dictionary = {}

var mode: int = Mode.MINI
## v8: retângulo do modo BIG (coordenadas da tela do HUD), calculado pelo
## HUD para não cobrir orbes, barra de magias, tracker etc. Vazio = o antigo
## BIG_SIZE centralizado.
var big_rect := Rect2()
var ground: TileMapLayer
var map_key: String = ""
var texture: ImageTexture
var _origin := Vector2i.ZERO        # célula do canto superior esquerdo da imagem
var _tile_size := Vector2(32, 32)
var _player: Node2D
var _facing := Vector2.DOWN
## [{quest_id, pos: Vector2, color: Color, focused: bool, kind}]
var markers: Array = []
var _refresh_t: float = 0.0
var _mini_offsets: Array = []
## Névoa do modo BIG (MapFog.fog_image), refeita quando algo é descoberto.
var _fog_tex: ImageTexture
var _fog_origin := Vector2i.ZERO
var _fog_size := Vector2i.ZERO
var _fog_dirty := true
var _fog_map := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	custom_minimum_size = MINI_SIZE
	_mini_offsets = [offset_left, offset_top, offset_right, offset_bottom]
	if EventBus.has_signal("map_changed"):
		EventBus.connect("map_changed", _on_map_changed)
	reload.call_deferred()
	MapFog.revealed.connect(func(_m: String) -> void: _fog_dirty = true)
	if EventBus.has_signal("game_loaded"):
		EventBus.connect("game_loaded", func() -> void: _fog_dirty = true)

func _on_map_changed(_map_id: Variant = null) -> void:
	# O mapa novo entra na árvore no mesmo frame; espera ele montar.
	reload.call_deferred()

## (Re)carrega o fundo do mapa atual (usa o cache se já gerado).
func reload() -> void:
	ground = QuestTarget.find_ground(get_tree())
	if ground == null or ground.tile_set == null:
		texture = null
		map_key = ""
		return
	_tile_size = Vector2(ground.tile_set.tile_size)
	map_key = QuestTarget.current_map_id(get_tree()) + "|" + str(ground.get_path())
	if not _cache.has(map_key):
		_cache[map_key] = MapRender.get_map(ground, map_key)
	var entry: Dictionary = _cache[map_key]
	texture = entry["tex"]
	_origin = entry["origin"]
	_fog_dirty = true
	queue_redraw()

static func clear_cache() -> void:
	_cache.clear()
	MapRender.clear_cache()

## Gera {tex, origin} com 1 px por tile a partir do chão + camadas irmãs
## (ver MapRender).
static func build_map_image(ground_layer: TileMapLayer) -> Dictionary:
	return MapRender.build(ground_layer)

## Categoria do tile: pelo custom data "name" (se o tileset tiver), senão
## pela colisão (sólido = parede).
static func classify_tile(td: TileData, ts: TileSet) -> String:
	var tile_name := ""
	if ts and ts.get_custom_data_layers_count() > 0 and ts.get_custom_data_layer_by_name("name") >= 0:
		tile_name = str(td.get_custom_data("name"))
	if not tile_name.is_empty() and tile_name != "<null>":
		return classify_name(tile_name)
	if ts and ts.get_physics_layers_count() > 0 and td.get_collision_polygons_count(0) > 0:
		return "wall"
	return "floor"

static func classify_name(n: String) -> String:
	if n.begins_with("deep_water"):
		return "water"
	if n.contains("water"):
		return "shallow_water"
	if n.begins_with("house_wall"):
		return "house"
	if n.contains("wall") or n == "door_closed":
		return "wall"
	if n.contains("tree") or n == "stump":
		return "tree"
	if n.begins_with("bush"):
		return "bush"
	if n in ["fountain"]:
		return "shallow_water"
	if n in ["statue", "crate", "chest"]:
		return "object"
	if n.begins_with("paving") or n.begins_with("wood") or n == "limestone" or n == "door_open":
		return "road"
	if n.begins_with("dirt"):
		return "dirt"
	if n.begins_with("grass"):
		return "grass"
	if n.contains("floor"):
		return "floor"
	if n == "torch":
		return ""
	return "floor"

# --- Modos -------------------------------------------------------------------

func cycle_mode() -> void:
	set_mode((mode + 1) % 3)

func set_mode(m: int) -> void:
	mode = m
	visible = mode != Mode.HIDDEN
	_fog_dirty = true  # load/partida nova trocam a névoa sem sinal
	if mode == Mode.BIG and big_rect.has_area():
		set_anchors_preset(Control.PRESET_TOP_LEFT)
		offset_left = big_rect.position.x
		offset_top = big_rect.position.y
		offset_right = big_rect.end.x
		offset_bottom = big_rect.end.y
	elif mode == Mode.BIG:
		set_anchors_preset(Control.PRESET_CENTER)
		offset_left = -BIG_SIZE.x / 2.0
		offset_right = BIG_SIZE.x / 2.0
		offset_top = -BIG_SIZE.y / 2.0
		offset_bottom = BIG_SIZE.y / 2.0
	else:
		set_anchors_preset(Control.PRESET_TOP_RIGHT)
		offset_left = _mini_offsets[0]
		offset_top = _mini_offsets[1]
		offset_right = _mini_offsets[2]
		offset_bottom = _mini_offsets[3]
	queue_redraw()

# --- Atualização -------------------------------------------------------------

func _process(delta: float) -> void:
	if not visible:
		return
	if ground == null or not is_instance_valid(ground) or not ground.is_inside_tree():
		reload()
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player:
		var v = _player.get("velocity")
		if v is Vector2 and (v as Vector2).length() > 1.0:
			_facing = (v as Vector2).normalized()
	_refresh_t -= delta
	if _refresh_t <= 0.0:
		_refresh_t = TARGET_REFRESH
		refresh_markers()
	queue_redraw()

## Recalcula os alvos das quests ativas (ordem do tracker).
func refresh_markers() -> void:
	markers.clear()
	var from := _player.global_position if _player else Vector2.ZERO
	var ids := QuestLog.get_active_ids()
	for i in mini(ids.size(), QuestLog.TRACKER_LIMIT):
		var t := QuestTarget.find_target(get_tree(), ids[i], from)
		if t.is_empty():
			continue
		markers.append({
			"quest_id": ids[i], "pos": t["pos"], "kind": t["kind"],
			"color": QuestTarget.color_for_index(i), "focused": i == 0,
		})

## Pixels de tela por tile no modo atual.
func px_per_tile() -> float:
	if mode == Mode.BIG and texture:
		var ts := Vector2(texture.get_size())
		return maxf(1.0, minf((size.x - 16.0) / ts.x, (size.y - 16.0) / ts.y))
	return MINI_PX_PER_TILE

## Mundo -> coordenada na imagem (em tiles, fracionado).
func world_to_img(world: Vector2) -> Vector2:
	if ground == null or not is_instance_valid(ground):
		return world / _tile_size
	return ground.to_local(world) / _tile_size - Vector2(_origin)

## Mundo -> posição local do minimapa.
func world_to_map(world: Vector2) -> Vector2:
	var s := px_per_tile()
	return size / 2.0 + (world_to_img(world) - _view_center_img()) * s

func _view_center_img() -> Vector2:
	if mode == Mode.BIG and texture:
		return Vector2(texture.get_size()) / 2.0
	return world_to_img(_player.global_position) if _player else Vector2.ZERO

# --- Desenho ---------------------------------------------------------------

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, C_BG)
	var s := px_per_tile()
	if texture:
		# Só o pedaço da imagem que cabe na moldura (mapa grande).
		var top_left := size / 2.0 - _view_center_img() * s
		var full := Rect2(top_left, Vector2(texture.get_size()) * s)
		var vis := full.intersection(r)
		if vis.size.x > 0.0 and vis.size.y > 0.0:
			var src := Rect2((vis.position - top_left) / s, vis.size / s)
			draw_texture_rect_region(texture, vis, src)
		if mode == Mode.BIG:
			_update_fog()
			if _fog_tex:
				var fog_tl := top_left + Vector2(_fog_origin - _origin) * s
				draw_texture_rect(_fog_tex, Rect2(fog_tl, Vector2(_fog_size) * MapFog.CELL * s), false, C_FOG)
	var dot := 2.5 if mode == Mode.MINI else 3.5
	var fog_map := QuestTarget.current_map_id(get_tree()) if mode == Mode.BIG else ""
	for ex in get_tree().get_nodes_in_group("map_exit"):
		if ex is Node2D:
			if not fog_map.is_empty() and not MapFog.is_revealed(fog_map, Vector2i((ex.global_position / _tile_size).floor())):
				continue
			var p := world_to_map(ex.global_position)
			draw_rect(Rect2(p - Vector2(dot + 1, dot + 1), Vector2(dot + 1, dot + 1) * 2.0), C_EXIT)
	for npc in get_tree().get_nodes_in_group("npc"):
		if npc is Node2D:
			draw_circle(world_to_map(npc.global_position), dot, C_NPC)
	for e in get_tree().get_nodes_in_group("enemy"):
		if not (e is Node2D):
			continue
		var p := world_to_map(e.global_position)
		if not r.grow(4).has_point(p):
			continue
		if not fog_map.is_empty() and not MapFog.is_revealed(fog_map, Vector2i((e.global_position / _tile_size).floor())):
			continue
		var rank := String(MobDB.get_mob(str(e.get("enemy_id"))).get("rank", "normal"))
		var col: Color = C_ENEMY.get(rank, C_ENEMY["normal"])
		var rad := dot * (1.6 if rank == "boss" else (1.25 if rank == "elite" else 1.0))
		draw_circle(p, rad, col)
		if rank != "normal":
			draw_arc(p, rad + 1.0, 0, TAU, 12, Color(0, 0, 0, 0.8), 1.0)
	_draw_player()
	# Marcadores: os não-focados primeiro, focado por cima.
	for m in markers:
		if not m["focused"]:
			_draw_marker(m)
	for m in markers:
		if m["focused"]:
			_draw_marker(m)
	# Moldura de madeira do tema do HUD (assets/ui/medieval_hud_theme.tres);
	# sem tema, a borda simples de antes.
	if has_theme_stylebox("frame", "Minimap"):
		draw_style_box(get_theme_stylebox("frame", "Minimap"), r.grow(4))
	else:
		draw_rect(r, C_BORDER, false, 2.0)

## Refaz a textura da névoa (só no modo BIG, quando algo mudou).
func _update_fog() -> void:
	var map_id := QuestTarget.current_map_id(get_tree())
	if not _fog_dirty and map_id == _fog_map and _fog_tex != null:
		return
	_fog_dirty = false
	_fog_map = map_id
	if texture == null or map_id.is_empty():
		_fog_tex = null
		return
	var f: Dictionary = MapFog.fog_image(map_id, _origin, texture.get_size())
	var img: Image = f["image"]
	_fog_tex = ImageTexture.create_from_image(img)
	_fog_origin = f["origin_cells"]
	_fog_size = img.get_size()

func _draw_player() -> void:
	if _player == null:
		return
	var c := world_to_map(_player.global_position)
	var f := _facing
	var side := Vector2(-f.y, f.x)
	var k := 6.0 if mode == Mode.MINI else 8.0
	var pts := PackedVector2Array([c + f * k, c - f * k * 0.6 + side * k * 0.6, c - f * k * 0.3, c - f * k * 0.6 - side * k * 0.6])
	draw_colored_polygon(pts, C_PLAYER)
	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, Color(0, 0, 0, 0.9), 1.0)

func _draw_marker(m: Dictionary) -> void:
	var p := world_to_map(m["pos"])
	var col: Color = m["color"]
	var focused: bool = m["focused"]
	var inner := Rect2(Vector2.ZERO, size).grow(-8.0)
	var k := 6.0 if focused else 4.5
	if inner.has_point(p):
		var pts := PackedVector2Array([p + Vector2(0, -k), p + Vector2(k, 0), p + Vector2(0, k), p + Vector2(-k, 0)])
		draw_colored_polygon(pts, col)
		var outline := pts.duplicate()
		outline.append(pts[0])
		draw_polyline(outline, Color.WHITE if focused else Color(0, 0, 0, 0.9), 1.5 if focused else 1.0)
		return
	# Fora da área: seta na borda apontando pro alvo.
	var center := size / 2.0
	var dir := (p - center)
	if dir.length() < 0.001:
		return
	dir = dir.normalized()
	var edge := _clamp_to_rect(center, dir, inner)
	var side := Vector2(-dir.y, dir.x)
	var a := k + 2.0
	var tri := PackedVector2Array([edge + dir * a, edge - dir * a * 0.5 + side * a * 0.8, edge - dir * a * 0.5 - side * a * 0.8])
	draw_colored_polygon(tri, col)
	var tri_o := tri.duplicate()
	tri_o.append(tri[0])
	draw_polyline(tri_o, Color.WHITE if focused else Color(0, 0, 0, 0.9), 1.0)

## Ponto onde o raio center+dir*t sai do retângulo.
static func _clamp_to_rect(center: Vector2, dir: Vector2, rect: Rect2) -> Vector2:
	var t := INF
	if dir.x > 0.0001:
		t = minf(t, (rect.end.x - center.x) / dir.x)
	elif dir.x < -0.0001:
		t = minf(t, (rect.position.x - center.x) / dir.x)
	if dir.y > 0.0001:
		t = minf(t, (rect.end.y - center.y) / dir.y)
	elif dir.y < -0.0001:
		t = minf(t, (rect.position.y - center.y) / dir.y)
	return center + dir * t

## Posição (local do minimapa) do marcador da quest, ou null. Para testes.
func marker_for(quest_id: String) -> Variant:
	for m in markers:
		if m["quest_id"] == quest_id:
			return m
	return null
