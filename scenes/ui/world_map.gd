extends CanvasLayer
class_name WorldMap
## Mapa-múndi (v7 parte 2) — tecla M / R3 (ação `world_map`). Pausa o jogo
## como os outros painéis (UIPause) e fecha com M, Esc ou B.
##
## Mostra o mapa ATUAL inteiro (no overworld, o mundo todo) pré-renderizado
## pelo `MapRender` (1 pixel por célula, cor média do tile — o mesmo cache
## do minimapa), com:
##  - névoa nas áreas ainda não visitadas (`MapFog`, vai no save);
##  - nomes dos biomas (de `data/world_layout.json` → `biomes`, ou, sem o
##    arquivo, calculados das regiões do `data/regions.json`);
##  - cidades/vilarejos/acampamentos/entradas de dungeon de
##    `data/world_layout.json` (só os já visitados; arquivo ausente = sem
##    nomes, nada quebra) — formato em `_load_layout`;
##  - saídas do mapa (escadas), marcadores das quests e a posição do player.
##
## Controles: setas/WASD/d-pad/analógico = mover a vista; + / - (ou roda do
## mouse, PageUp/PageDown, analógico direito para cima/baixo) = zoom;
## Enter/Espaço/A, X ou C = centralizar no player; arrastar com o mouse =
## mover. (v8: LB/RB trocam de aba no menu; o zoom do controle foi para o
## analógico direito.)
##
## v8: é a aba "map" do menu de personagem (CharacterMenu): o conteúdo vai
## para a página da aba e open/close/is_open/toggle passam pelo menu. Sem
## menu, abre sozinho como antes.

const TAB_ID := "map"
const LAYOUT_PATH := "res://data/world_layout.json"
## Zoom pelo analógico direito: fator por segundo com ele todo inclinado.
const STICK_ZOOM_PER_SEC := 3.0
const ZOOM_MIN := 1.0
const ZOOM_MAX := 16.0
const ZOOM_STEP := 1.5
## Velocidade da vista (px de tela por segundo).
const PAN_SPEED := 700.0

const C_FOG := Color(0.06, 0.05, 0.04, 1.0)
const C_BG := Color(0.04, 0.04, 0.05, 1.0)
const C_PLAYER := Color(1, 1, 1)
const C_EXIT := Color(0.3, 1.0, 0.95)
const C_TEXT := Color(0.98, 0.94, 0.82)
const C_BIOME := Color(1.0, 0.96, 0.85, 0.55)
## Ícone por tipo de assentamento.
const KIND_STYLE := {
	"city": {"color": Color(1.0, 0.85, 0.35), "size": 6.0, "font": 17},
	"port": {"color": Color(0.45, 0.8, 1.0), "size": 6.0, "font": 17},
	"ruin": {"color": Color(0.6, 0.6, 0.62), "size": 5.0, "font": 15},
	"village": {"color": Color(0.95, 0.9, 0.75), "size": 4.0, "font": 14},
	"camp": {"color": Color(1.0, 0.35, 0.25), "size": 4.0, "font": 13},
	"dungeon": {"color": Color(0.75, 0.5, 1.0), "size": 4.0, "font": 12},
}
const BIOME_NAMES := {
	"forest": "Floresta", "plains": "Planícies", "desert": "Deserto",
	"snow": "Neve", "cataclysm": "Cataclismo",
}

var zoom: float = 1.0
## Centro da vista em coordenadas da imagem (células a partir de `_origin`).
var view_center := Vector2.ZERO

var _map_id := ""
var _ground: TileMapLayer
var _tex: Texture2D
var _origin := Vector2i.ZERO
var _img_size := Vector2i.ONE
var _fog_tex: ImageTexture
var _fog_origin := Vector2i.ZERO
var _fog_img_size := Vector2i.ONE
## [{name, kind, cell: Vector2}] do world_layout.json (mapa atual)
var _places: Array = []
## [{name, cell: Vector2}]
var _biomes: Array = []
var _markers: Array = []
var _layout_cache: Variant = null
var _drag := false

var _title: Label
var _info: Label
var _view: Control
var _fog: Control
var _overlay: Control
var _content: Control
var _hint: Label
var _menu: Node = null
var _center_pending := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 9
	_build()
	hide()
	add_to_group("character_menu_tab")
	_register_with_menu.call_deferred()

func is_open() -> bool:
	if _menu:
		return _menu.is_tab_open(TAB_ID)
	return visible

# --- Aba do CharacterMenu ----------------------------------------------------

func _register_with_menu() -> void:
	var m := CharacterMenu.instance()
	if m and _menu == null:
		m.register_tab(TAB_ID, self)

func get_tab_content() -> Control:
	return _content

func attach_menu(menu: Node) -> void:
	_menu = menu
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hint.text = "Setas/WASD/analógico: mover   +/- · roda · analógico direito: zoom   Enter/A/X: voltar ao jogador   M/Esc/B: fechar"
	if visible:
		hide()
		UIPause.release(self)

## Sem chão (cena sem mapa): a aba não abre.
func can_show_tab() -> bool:
	var g := QuestTarget.find_ground(get_tree())
	return g != null and g.tile_set != null

func tab_unavailable_reason() -> String:
	return "Sem mapa para mostrar aqui."

func on_tab_shown() -> void:
	_prepare()
	# A página pode ainda não ter tamanho (acabou de aparecer): centraliza
	# de novo quando a vista ganhar o tamanho final (ver _on_view_resized).
	_center_pending = _view.size.x <= 1.0
	center_on_player()
	_view.queue_redraw()

func on_tab_hidden() -> void:
	_drag = false

## Teclas próprias do mapa (o menu já tratou abas, atalhos e Esc).
func tab_input(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_accept"):
		center_on_player()
		return true
	if event is InputEventKey and event.pressed:
		match (event as InputEventKey).physical_keycode:
			KEY_EQUAL, KEY_KP_ADD, KEY_PAGEUP:
				zoom_by(ZOOM_STEP)
				return true
			KEY_MINUS, KEY_KP_SUBTRACT, KEY_PAGEDOWN:
				zoom_by(1.0 / ZOOM_STEP)
				return true
			KEY_C:
				center_on_player()
				return true
			KEY_T:
				_debug_teleport(view_center)
				return true
	elif event is InputEventJoypadButton and event.pressed:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_X:
				center_on_player()
				return true
			JOY_BUTTON_Y:
				_debug_teleport(view_center)
				return true
	return false

# --- Abrir / fechar ----------------------------------------------------------

func open() -> void:
	if _menu:
		_menu.open_tab(TAB_ID)
		return
	if visible or UIPause.is_blocked(self):
		return
	if not _prepare():
		EventBus.toast_requested.emit("Sem mapa para mostrar aqui.")
		return
	show()
	UIPause.acquire(self)
	center_on_player()
	_view.queue_redraw()

func close() -> void:
	if _menu:
		if _menu.is_tab_open(TAB_ID):
			_menu.close()
		return
	if not visible:
		return
	hide()
	_drag = false
	UIPause.release(self)

func toggle() -> void:
	if is_open():
		close()
	else:
		open()

func _unhandled_input(event: InputEvent) -> void:
	if _menu:
		return  # o menu trata atalhos/Esc e repassa o resto (tab_input)
	if event.is_action_pressed("world_map"):
		toggle()
		get_viewport().set_input_as_handled()
		return
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
	else:
		tab_input(event)
	get_viewport().set_input_as_handled()

func _on_view_resized() -> void:
	if not is_open():
		return
	if _center_pending and _view.size.x > 1.0:
		_center_pending = false
		center_on_player()
	else:
		_clamp_center()

## Mouse sobre o mapa: roda = zoom no ponto do cursor; arrastar = mover.
func _on_view_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(1.2, mb.position)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(1.0 / 1.2, mb.position)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			_drag = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			_debug_teleport(view_to_img(mb.position))
		_view.accept_event()
	elif event is InputEventMouseMotion and _drag:
		view_center -= (event as InputEventMouseMotion).relative / scale_px()
		_clamp_center()
		_view.queue_redraw()
		_view.accept_event()

func _process(delta: float) -> void:
	if not is_open():
		return
	var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if v.length() > 0.05:
		view_center += v * PAN_SPEED * delta / scale_px()
	# Zoom no controle: analógico direito para cima aproxima, para baixo afasta.
	var zy := Input.get_axis("aim_down", "aim_up")
	if absf(zy) > 0.3:
		zoom_by(pow(STICK_ZOOM_PER_SEC, zy * delta))
	_clamp_center()
	_view.queue_redraw()

# --- Dados -------------------------------------------------------------------

## Junta tudo o que o mapa precisa (imagem, névoa, nomes). false = sem mapa.
func _prepare() -> bool:
	var tree := get_tree()
	_ground = QuestTarget.find_ground(tree)
	if _ground == null or _ground.tile_set == null:
		return false
	_map_id = QuestTarget.current_map_id(tree)
	var key := _map_id + "|" + str(_ground.get_path())
	var entry := MapRender.get_map(_ground, key)
	_tex = entry["tex"]
	_origin = entry["origin"]
	_img_size = _tex.get_size()
	_refresh_fog()
	_load_places()
	_refresh_markers()
	var map := tree.root.get_node_or_null("WorldManager")
	var cur: Node = map.get_current_map() if map and map.has_method("get_current_map") else null
	var title := String(cur.get("display_name")) if cur and cur.get("display_name") != null else _map_id
	_title.text = "Mapa — %s" % title
	_info.text = "Explorado: %d%%" % int(round(MapFog.revealed_ratio(_map_id) * 100.0))
	return true

func _refresh_fog() -> void:
	var f: Dictionary = MapFog.fog_image(_map_id, _origin, _img_size)
	var img: Image = f["image"]
	_fog_tex = ImageTexture.create_from_image(img)
	_fog_origin = f["origin_cells"]
	_fog_img_size = img.get_size()

func _refresh_markers() -> void:
	_markers.clear()
	var player := _player()
	var from := player.global_position if player else Vector2.ZERO
	var ids: Array = QuestLog.get_active_ids()
	for i in mini(ids.size(), QuestLog.TRACKER_LIMIT):
		var t := QuestTarget.find_target(get_tree(), ids[i], from)
		if t.is_empty():
			continue
		_markers.append({"pos": t["pos"], "color": QuestTarget.color_for_index(i), "focused": i == 0})

## world_layout.json (formato do gerador do overworld, Agente G). Aceita:
##   {"map": "overworld",                      (opcional; padrão "overworld")
##    "settlements": [{"name": "Vila X", "type": "city|village|camp|port|ruin",
##                     "cell": [x, y]  (ou "pos"/"center"/"position", ou
##                     "x"/"y", ou "rect": [x, y, w, h] → centro)}],
##    "dungeon_entrances": [{"name", "cell"...}]   (opcional; também "entrances")
##    "biomes": [{"id": "forest", "name": "Floresta", "cell"/"rect"/"rects"}]}
## Coordenadas em CÉLULAS do mapa (as mesmas do regions.json).
func _load_layout() -> Dictionary:
	if _layout_cache == null:
		_layout_cache = {}
		if FileAccess.file_exists(LAYOUT_PATH):
			var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))
			if data is Dictionary:
				_layout_cache = data
	return _layout_cache

## Força reler o world_layout.json (testes).
func reload_layout() -> void:
	_layout_cache = null

func _load_places() -> void:
	_places.clear()
	_biomes.clear()
	var layout := _load_layout()
	var layout_map := String(layout.get("map", layout.get("map_id", "overworld")))
	if not layout.is_empty() and layout_map == _map_id:
		for key in ["settlements", "towns", "places"]:
			for s in layout.get(key, []):
				_add_place(s, String(s.get("type", s.get("kind", "village"))) if s is Dictionary else "village")
		for key in ["dungeon_entrances", "entrances"]:
			for s in layout.get(key, []):
				_add_place(s, "dungeon")
		for b in layout.get("biomes", []):
			if not (b is Dictionary):
				continue
			var c: Variant = _cell_of_entry(b)
			if c == null:
				continue
			var bname := String(b.get("name", BIOME_NAMES.get(String(b.get("id", "")), "")))
			if not bname.is_empty():
				_biomes.append({"name": bname, "cell": c})
	if _biomes.is_empty():
		_biomes = biomes_from_regions(_map_id)

func _add_place(s: Variant, kind: String) -> void:
	if not (s is Dictionary):
		return
	var c: Variant = _cell_of_entry(s)
	if c == null:
		return
	var n := String(s.get("name", s.get("id", "")))
	if kind in ["town", "big_city", "capital"]:
		kind = "city"
	elif kind in ["tribal_camp", "hostile_camp"]:
		kind = "camp"
	elif kind in ["ruins", "ruined_city"]:
		kind = "ruin"
	elif kind in ["port_city", "harbor"]:
		kind = "port"
	elif not KIND_STYLE.has(kind):
		kind = "village"
	_places.append({"name": n, "kind": kind, "cell": c})

## Centro (células, Vector2) de uma entrada do layout, ou null.
static func _cell_of_entry(e: Dictionary) -> Variant:
	for k in ["cell", "pos", "center", "position"]:
		var v: Variant = e.get(k)
		if v is Array and v.size() >= 2:
			return Vector2(float(v[0]), float(v[1])) + Vector2(0.5, 0.5)
		if v is Dictionary and v.has("x"):
			return Vector2(float(v["x"]), float(v["y"])) + Vector2(0.5, 0.5)
	if e.has("x") and e.has("y"):
		return Vector2(float(e["x"]), float(e["y"])) + Vector2(0.5, 0.5)
	var rects: Array = []
	if e.get("rect") is Array:
		rects = [e["rect"]]
	elif e.get("rects") is Array:
		rects = e["rects"]
	var area := 0.0
	var acc := Vector2.ZERO
	for rc in rects:
		if rc is Array and rc.size() >= 4:
			var a := float(rc[2]) * float(rc[3])
			acc += (Vector2(float(rc[0]), float(rc[1])) + Vector2(float(rc[2]), float(rc[3])) / 2.0) * a
			area += a
	return acc / area if area > 0.0 else null

## Nome de cada bioma no "centro de massa" dos retângulos das regiões do
## mapa com esse bioma (fallback sem world_layout.json). Dungeons e regiões
## seguras (cidades) não contam.
static func biomes_from_regions(map_id: String) -> Array:
	var acc: Dictionary = {}
	for r: Dictionary in WorldRegions.regions:
		if String(r.get("map", "")) != map_id or WorldRegions.is_safe(r):
			continue
		var b := String(r.get("biome", ""))
		if not BIOME_NAMES.has(b):
			continue
		for rc in r.get("rects", []):
			if rc is Array and rc.size() >= 4:
				var a := float(rc[2]) * float(rc[3])
				var c := Vector2(float(rc[0]), float(rc[1])) + Vector2(float(rc[2]), float(rc[3])) / 2.0
				if not acc.has(b):
					acc[b] = [Vector2.ZERO, 0.0]
				acc[b][0] += c * a
				acc[b][1] += a
	var out: Array = []
	for b in acc.keys():
		if float(acc[b][1]) > 0.0:
			out.append({"name": BIOME_NAMES[b], "cell": acc[b][0] / float(acc[b][1])})
	return out

# --- Vista -------------------------------------------------------------------

## Pixels de tela por célula.
func scale_px() -> float:
	var fit := minf(_view.size.x / float(_img_size.x), _view.size.y / float(_img_size.y))
	return maxf(0.05, fit * zoom)

func zoom_by(k: float, pivot: Variant = null) -> void:
	var before := scale_px()
	var anchor_img := view_center
	if pivot is Vector2:
		anchor_img = view_to_img(pivot)
	zoom = clampf(zoom * k, ZOOM_MIN, ZOOM_MAX)
	var after := scale_px()
	if pivot is Vector2 and after != before:
		# Mantém o ponto sob o mouse no mesmo lugar.
		view_center = anchor_img - ((pivot as Vector2) - _view.size / 2.0) / after
	_clamp_center()
	_view.queue_redraw()

func center_on_player() -> void:
	var p := _player()
	view_center = world_to_img(p.global_position) if p else Vector2(_img_size) / 2.0
	_clamp_center()
	if _view:
		_view.queue_redraw()

func _clamp_center() -> void:
	var s := scale_px()
	var half := _view.size / 2.0 / s
	for axis in 2:
		var n := float(_img_size[axis])
		if half[axis] * 2.0 >= n:
			view_center[axis] = n / 2.0
		else:
			view_center[axis] = clampf(view_center[axis], half[axis], n - half[axis])

## Mundo -> imagem (células desde `_origin`, fracionado).
func world_to_img(world: Vector2) -> Vector2:
	if _ground and is_instance_valid(_ground):
		return _ground.to_local(world) / Vector2(_ground.tile_set.tile_size) - Vector2(_origin)
	return world / 32.0 - Vector2(_origin)

## Célula do mapa (fracionada) -> imagem.
func cell_to_img(cell: Vector2) -> Vector2:
	return cell - Vector2(_origin)

func img_to_view(p: Vector2) -> Vector2:
	return _view.size / 2.0 + (p - view_center) * scale_px()

func view_to_img(p: Vector2) -> Vector2:
	return view_center + (p - _view.size / 2.0) / scale_px()

## Modo de teste: teleporta o player para o ponto `img` (pixel da imagem =
## célula) e fecha o mapa. Só com `enabled` no data/debug.json.
func _debug_teleport(img: Vector2) -> void:
	if not DebugMode.enabled():
		return
	var cell := Vector2i(img.floor()) + Vector2i(_origin)
	if DebugMode.teleport_player(get_tree(), cell):
		close()
	else:
		EventBus.toast_requested.emit("Teleporte: sem chão livre ali.")

func _player() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D

# --- Montagem / desenho ------------------------------------------------------

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	add_child(margin)
	var panel := PanelContainer.new()
	margin.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.name = "MapTab"
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)
	_content = vbox
	var header := HBoxContainer.new()
	vbox.add_child(header)
	_title = Label.new()
	_title.theme_type_variation = &"TitleLabel"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	_info = Label.new()
	_info.theme_type_variation = &"HeaderLabel"
	_info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_info)
	_view = Control.new()
	_view.name = "View"
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_view.clip_contents = true
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_view.mouse_filter = Control.MOUSE_FILTER_STOP
	_view.gui_input.connect(_on_view_gui_input)
	_view.draw.connect(_draw_map)
	_view.resized.connect(_on_view_resized)
	vbox.add_child(_view)
	_fog = Control.new()
	_fog.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fog.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_fog.draw.connect(_draw_fog)
	_view.add_child(_fog)
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	_view.add_child(_overlay)
	_hint = Label.new()
	_hint.text = "Setas/WASD/analógico: mover   +/- · roda · analógico direito: zoom   Enter/A: voltar ao jogador   M/Esc/B: fechar"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_hint)

func _draw_map() -> void:
	_fog.queue_redraw()
	_overlay.queue_redraw()
	var r := Rect2(Vector2.ZERO, _view.size)
	_view.draw_rect(r, C_BG)
	if _tex == null:
		return
	var s := scale_px()
	var top_left := img_to_view(Vector2.ZERO)
	var full := Rect2(top_left, Vector2(_img_size) * s)
	var vis := full.intersection(r)
	if vis.size.x > 0.0 and vis.size.y > 0.0:
		_view.draw_texture_rect_region(_tex, vis, Rect2((vis.position - top_left) / s, vis.size / s))

func _draw_fog() -> void:
	if _fog_tex == null:
		return
	var s := scale_px()
	var tl := img_to_view(cell_to_img(Vector2(_fog_origin)))
	_fog.draw_texture_rect(_fog_tex, Rect2(tl, Vector2(_fog_img_size) * MapFog.CELL * s), false, C_FOG)

func _draw_overlay() -> void:
	var font := _overlay.get_theme_default_font()
	var s := scale_px()
	# Biomas: texto grande e translúcido.
	for b in _biomes:
		var p := img_to_view(cell_to_img(b["cell"]))
		_text(font, p, String(b["name"]).to_upper(), 22, C_BIOME, true)
	# Saídas (escadas) já vistas.
	for ex in get_tree().get_nodes_in_group("map_exit"):
		if ex is Node2D and MapFog.is_revealed(_map_id, Grid.world_to_cell(ex.global_position)):
			var p := img_to_view(world_to_img(ex.global_position))
			_overlay.draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), C_EXIT)
	# Assentamentos/entradas já visitados.
	for pl in _places:
		var cell: Vector2 = pl["cell"]
		if not MapFog.is_revealed(_map_id, Vector2i(floori(cell.x), floori(cell.y))):
			continue
		var st: Dictionary = KIND_STYLE.get(pl["kind"], KIND_STYLE["village"])
		var p := img_to_view(cell_to_img(cell))
		var k: float = st["size"] * clampf(s / 2.0, 1.0, 2.0)
		_place_icon(p, String(pl["kind"]), k, st["color"])
		if not String(pl["name"]).is_empty():
			_text(font, p + Vector2(0, -k - 6), pl["name"], int(st["font"]), C_TEXT, false)
	# Quests.
	for m in _markers:
		var p := img_to_view(world_to_img(m["pos"]))
		var k := 7.0 if m["focused"] else 5.0
		var pts := PackedVector2Array([p + Vector2(0, -k), p + Vector2(k, 0), p + Vector2(0, k), p + Vector2(-k, 0)])
		_overlay.draw_colored_polygon(pts, m["color"])
		pts.append(pts[0])
		_overlay.draw_polyline(pts, Color.WHITE if m["focused"] else Color(0, 0, 0, 0.9), 1.5)
	# Player: seta branca pulsando.
	var player := _player()
	if player:
		var c := img_to_view(world_to_img(player.global_position))
		var pulse := 1.0 + 0.25 * sin(Time.get_ticks_msec() / 180.0)
		_overlay.draw_arc(c, 11.0 * pulse, 0, TAU, 24, Color(1, 1, 1, 0.6), 2.0)
		_overlay.draw_circle(c, 5.0, C_PLAYER)
		_overlay.draw_arc(c, 5.0, 0, TAU, 16, Color(0, 0, 0, 0.9), 1.5)

func _place_icon(p: Vector2, kind: String, k: float, col: Color) -> void:
	var outline := Color(0, 0, 0, 0.9)
	match kind:
		"camp":
			var tri := PackedVector2Array([p + Vector2(0, -k), p + Vector2(k, k), p + Vector2(-k, k)])
			_overlay.draw_colored_polygon(tri, col)
			tri.append(tri[0])
			_overlay.draw_polyline(tri, outline, 1.0)
		"dungeon":
			_overlay.draw_circle(p, k, col)
			_overlay.draw_arc(p, k, 0, TAU, 16, outline, 1.0)
		"ruin":
			_overlay.draw_line(p - Vector2(k, k), p + Vector2(k, k), col, 2.5)
			_overlay.draw_line(p + Vector2(-k, k), p + Vector2(k, -k), col, 2.5)
		_:
			var rr := Rect2(p - Vector2(k, k), Vector2(k, k) * 2.0)
			_overlay.draw_rect(rr, col)
			_overlay.draw_rect(rr, outline, false, 1.5)

func _text(font: Font, center: Vector2, txt: String, fsize: int, col: Color, faint: bool) -> void:
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var pos := center + Vector2(-w / 2.0, fsize / 3.0)
	_overlay.draw_string_outline(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 4 if not faint else 3, Color(0, 0, 0, 0.85 if not faint else 0.45))
	_overlay.draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)
