extends Control
class_name NameplateLayer
## Gerenciador das placas de inimigos (Nameplate) e dos ícones "!"/"?" sobre
## NPCs. Fica dentro do HUD (primeiro filho de Root, pra ficar POR BAIXO dos
## painéis do HUD).
##
## Como funciona: observa `SceneTree.node_added`; quando um nó entra na
## árvore e (no frame seguinte, depois do `_ready` dele) está no grupo
## "enemy", cria um `Nameplate` pra ele. Nenhuma edição em enemy.tscn /
## enemy.gd é necessária — qualquer mob novo ganha placa automaticamente.
##
## Ícones de NPC:
##  - "!" amarelo: o NPC tem quest disponível pra oferecer;
##  - "?" dourado: o NPC é quem recebe uma quest pronta pra entregar
##    (completable) ou é o alvo de uma quest `talk` ativa.

const NAMEPLATE_SCRIPT := preload("res://scenes/ui/nameplate.gd")
const ICON_AVAILABLE := Color(1.0, 0.9, 0.2)
const ICON_TURN_IN := Color(1.0, 0.75, 0.15)

# instance_id do enemy -> Nameplate
var _plates: Dictionary = {}
var _player: Node2D
var _player_stats: Node

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	get_tree().node_added.connect(_on_node_added)
	for e in get_tree().get_nodes_in_group("enemy"):
		attach(e)

func _on_node_added(node: Node) -> void:
	# Grupo "enemy" é adicionado no _ready do Enemy, que roda depois de
	# node_added — checa no próximo idle.
	if node is CharacterBody2D:
		_try_attach.call_deferred(node)

func _try_attach(node: Node) -> void:
	if is_instance_valid(node) and node.is_inside_tree() and node.is_in_group("enemy"):
		attach(node)

## Cria a placa de um inimigo (idempotente). Retorna a placa.
func attach(enemy: Node) -> Nameplate:
	var key := enemy.get_instance_id()
	if _plates.has(key) and is_instance_valid(_plates[key]):
		return _plates[key]
	var plate: Nameplate = NAMEPLATE_SCRIPT.new()
	plate.name = "Nameplate_%d" % key
	add_child(plate)
	plate.setup(enemy as Node2D)
	_plates[key] = plate
	plate.tree_exited.connect(func() -> void: _plates.erase(key))
	return plate

func get_plate(enemy: Node) -> Nameplate:
	var p = _plates.get(enemy.get_instance_id())
	return p if is_instance_valid(p) else null

func get_plates() -> Array:
	var out: Array = []
	for p in _plates.values():
		if is_instance_valid(p):
			out.append(p)
	return out

## Chefe "em combate": vivo e (dentro do aggro dele ou ferido e por perto).
## Usado pela barra de chefe do HUD. null se nenhum.
func get_engaged_boss() -> Nameplate:
	var best: Nameplate = null
	for p: Nameplate in get_plates():
		if not p.is_boss() or p.dead or not is_instance_valid(p.enemy):
			continue
		var aggro := float(p.enemy.get("aggro_range")) if p.enemy.get("aggro_range") != null else 300.0
		var engaged := p.player_distance <= aggro + 40.0 or (p.hp < p.max_hp and p.player_distance <= 700.0)
		if engaged and (best == null or p.player_distance < best.player_distance):
			best = p
	return best

func _process(_delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		_player_stats = _player.get_node_or_null("Stats") if _player else null
	var plevel := int(_player_stats.get("level")) if _player_stats else 1
	for p: Nameplate in get_plates():
		p.player_level = plevel
		if _player and is_instance_valid(p.enemy):
			p.player_distance = _player.global_position.distance_to(p.enemy.global_position)
	queue_redraw()

# --- Ícones de quest sobre NPCs -------------------------------------------

## "!" / "?" / "" para um npc_id, conforme o estado das quests.
static func npc_quest_icon(npc_id: String) -> String:
	if npc_id.is_empty():
		return ""
	for qid in QuestLog.get_active_ids():
		var q := QuestDB.get_quest(qid)
		var obj: Dictionary = q.get("objective", {})
		if QuestLog.get_status_string(qid) == "completable" and String(q.get("giver_npc_id", "")) == npc_id:
			return "?"
		if QuestLog.get_status_string(qid) == "active" and String(obj.get("type", "")) == "talk" \
				and String(obj.get("target", "")) == npc_id:
			return "?"
	for qid in QuestDB.all_ids():
		if String(QuestDB.get_quest(String(qid)).get("giver_npc_id", "")) == npc_id \
				and QuestLog.is_available(String(qid)):
			return "!"
	return ""

func _draw() -> void:
	var font := ThemeDB.fallback_font
	for npc in get_tree().get_nodes_in_group("npc"):
		if not (npc is Node2D) or not npc.is_visible_in_tree():
			continue
		var icon := npc_quest_icon(str(npc.get("npc_id")))
		if icon.is_empty():
			continue
		# Acima do NameLabel do NPC (~ -40 px de mundo).
		var pos: Vector2 = (npc as Node2D).get_global_transform_with_canvas() * Vector2(0, -44)
		var bob := sin(Time.get_ticks_msec() / 250.0) * 2.0
		var fsize := 22
		var w := font.get_string_size(icon, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var p := pos + Vector2(-w / 2.0, bob)
		var col := ICON_AVAILABLE if icon == "!" else ICON_TURN_IN
		draw_string_outline(font, p, icon, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 5, Color(0, 0, 0, 0.9))
		draw_string(font, p, icon, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)
