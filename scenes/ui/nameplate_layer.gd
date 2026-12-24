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

## v9 (Agente P) — placas sem sobreposição: depois que cada placa calcula a
## âncora (process_priority maior = roda depois delas), `_layout()` ordena
## as visíveis por prioridade (alvo travado > mouse em cima > chefe > mais
## perto do player) e empilha para cima as que colidem com uma já posta.
## A que precisaria subir mais que `MAX_STACK_PX` fica `suppressed` (some
## com fade) — exceto o alvo travado, que é sempre o primeiro e fica no
## lugar. `layout_overlaps()` serve às checagens.

const NAMEPLATE_SCRIPT := preload("res://scenes/ui/nameplate.gd")
const STACK_GAP := 2.0
## Até ~3 andares de placa acima da própria cabeça.
const MAX_STACK_PX := 84.0
const ICON_AVAILABLE := Color(1.0, 0.9, 0.2)
const ICON_TURN_IN := Color(1.0, 0.75, 0.15)

## false = comportamento antigo (sem empilhar/esconder) — só para comparar.
var declutter: bool = true

# instance_id do enemy -> Nameplate
var _plates: Dictionary = {}
var _player: Node2D
var _player_stats: Node

func _ready() -> void:
	process_priority = 10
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
	_layout()
	queue_redraw()

static func _priority_less(a: Nameplate, b: Nameplate) -> bool:
	var ka := [0 if a.is_locked() else 1, 0 if a.hovered else 1, 0 if a.is_boss() else 1]
	var kb := [0 if b.is_locked() else 1, 0 if b.hovered else 1, 0 if b.is_boss() else 1]
	for i in ka.size():
		if ka[i] != kb[i]:
			return ka[i] < kb[i]
	if a.player_distance != b.player_distance:
		return a.player_distance < b.player_distance
	return a.get_instance_id() < b.get_instance_id()

## Empilha/esconde as placas que se sobrepõem (ver cabeçalho).
func _layout() -> void:
	if not declutter:
		for p: Nameplate in get_plates():
			p.stack_target = 0.0
			p.suppressed = false
		return
	var cands: Array = []
	for p: Nameplate in get_plates():
		if p.dead or not is_instance_valid(p.enemy):
			continue
		# Placa apagada (fora do alcance) não ocupa lugar — mas uma escondida
		# pelo layout volta a disputar (pode ter aberto espaço).
		if p.is_shown() or p.suppressed or p.is_locked():
			cands.append(p)
		else:
			p.stack_target = 0.0
	cands.sort_custom(_priority_less)
	var placed: Array[Rect2] = []
	for p: Nameplate in cands:
		var lr := p.local_rect()
		var off := 0.0
		var r := Rect2(p.anchor + lr.position, lr.size)
		var fits := true
		if not p.is_locked():
			var guard := 0
			var hit := true
			while hit and guard < 16:
				hit = false
				guard += 1
				for q in placed:
					if r.intersects(q):
						off = (p.anchor.y + lr.end.y) - q.position.y + STACK_GAP
						r.position.y = p.anchor.y + lr.position.y - off
						hit = true
						break
			fits = not hit and off <= MAX_STACK_PX
		p.suppressed = not fits
		if fits:
			p.stack_target = off
			placed.append(r.grow(STACK_GAP / 2.0))

## Pares de placas visíveis (e assentadas) que se sobrepõem — checagens.
func layout_overlaps() -> int:
	var rects: Array[Rect2] = []
	for p: Nameplate in get_plates():
		if p.is_shown() and not p.suppressed:
			var lr := p.local_rect()
			rects.append(Rect2(p.position + lr.position, lr.size))
	var n := 0
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			if rects[i].intersects(rects[j]):
				n += 1
	return n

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
	var bounds := get_viewport_rect().grow(32)
	for npc in get_tree().get_nodes_in_group("npc"):
		if not (npc is Node2D) or not npc.is_visible_in_tree():
			continue
		var pos: Vector2 = (npc as Node2D).get_global_transform_with_canvas() * Vector2(0, -44)
		if not bounds.has_point(pos):
			continue
		var icon := npc_quest_icon(str(npc.get("npc_id")))
		if icon.is_empty():
			continue
		# Acima do NameLabel do NPC (~ -40 px de mundo).
		var bob := sin(Time.get_ticks_msec() / 250.0) * 2.0
		var fsize := 22
		var w := font.get_string_size(icon, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var p := pos + Vector2(-w / 2.0, bob)
		var col := ICON_AVAILABLE if icon == "!" else ICON_TURN_IN
		draw_string_outline(font, p, icon, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 5, Color(0, 0, 0, 0.9))
		draw_string(font, p, icon, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)
