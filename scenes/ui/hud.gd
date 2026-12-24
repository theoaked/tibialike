extends CanvasLayer
## HUD do player. Encontra o player via grupo "player" e se conecta aos
## signals do componente Stats dele. Bind manual via `bind()` também é OK
## se for instanciar de forma diferente no futuro.

@onready var root_ctl: Control = $Root
## HUD v8 (estilo Diablo): orbes de vida e mana nos cantos de baixo, vigor
## como arco fino em volta do orbe de vida, XP numa linha na base da tela.
## Números pequenos dentro dos orbes; texto completo no tooltip (mouse).
@onready var hp_orb: Control = $Root/HPOrb
@onready var mana_orb: Control = $Root/ManaOrb
@onready var xp_line: Control = $Root/XPLine
@onready var level_badge: TextureRect = $Root/LevelBadge
@onready var level_label: Label = $Root/LevelBadge/LevelNum
@onready var gold_box: HBoxContainer = $Root/Gold
@onready var gold_label: Label = $Root/Gold/GoldLabel
## Selo de pontos de talento não gastos (some com 0 pontos). Clique ou P
## abre os talentos (aba "talents" do CharacterMenu, se existir).
@onready var talent_seal: TextureButton = $Root/TalentSeal
@onready var talent_count: Label = $Root/TalentSeal/Count
@onready var talent_hint: Label = $Root/TalentSeal/Hint
## Mensagem de level-up ("Nível N"): aparece e some sozinha, não pausa.
@onready var level_banner: Control = $Root/LevelBanner
@onready var level_banner_title: Label = $Root/LevelBanner/VBox/Title
@onready var level_banner_sub: Label = $Root/LevelBanner/VBox/Sub
@onready var spell_bar: Control = $Root/SpellBar
@onready var quest_tracker: PanelContainer = $Root/QuestTracker
@onready var quest_name_label: Label = $Root/QuestTracker/Margin/VBox/QuestName
@onready var quest_progress_label: Label = $Root/QuestTracker/Margin/VBox/QuestProgress
@onready var toast: Label = $Root/Toast
@onready var nameplates: NameplateLayer = $Root/Nameplates
@onready var minimap: Minimap = $Root/Minimap
@onready var boss_bar: PanelContainer = $Root/BossBar
@onready var boss_name_label: Label = $Root/BossBar/Margin/VBox/BossName
@onready var boss_hp_bar: ProgressBar = $Root/BossBar/Margin/VBox/BossHP

## Ação que alterna o minimapa (MINI → mapa grande → oculto). Se não existir
## no project.godot, é registrada em runtime com a tecla M (ver _ensure_input).
const TOGGLE_MINIMAP_ACTION := "toggle_minimap"

## Folga (px) entre o mapa grande e o resto do HUD.
const BIG_MAP_MARGIN := 8.0

var _toast_tween: Tween
var _banner_tween: Tween
var _relayout_queued := false
var _hp := Vector2(1, 1)
var _stamina := Vector2(1, 1)
var _mana := Vector2(0, 0)
var _xp_tip := ""
var _seal_t := 0.0

var stats: Stats
var inventory: Inventory

func _ready() -> void:
	_ensure_input()
	_style_tooltips()
	# v9 (Agente P): orbes e linha de XP são decorativos e grandes (cantos e
	# base da tela) — com PASS (o script deles liga no _ready) o player
	# trata "mouse sobre Control" como "não atacar". Agora deixam o clique
	# passar (IGNORE); o resumo completo (vida, vigor, mana, XP) fica no
	# tooltip do selo de nível, pequeno, em cima do orbe de vida.
	for c: Control in [hp_orb, mana_orb, xp_line]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		push_warning("HUD: nenhum nó no grupo 'player' encontrado")
		return
	if player.has_node("Stats"):
		bind(player.get_node("Stats") as Stats)
	if player.has_node("Inventory"):
		bind_inventory(player.get_node("Inventory") as Inventory)
	EventBus.quest_started.connect(_on_quest_event)
	EventBus.quest_progress.connect(_on_quest_progress)
	EventBus.quest_completable.connect(_on_quest_event)
	EventBus.quest_completed.connect(_on_quest_completed)
	QuestLog.tracking_changed.connect(_refresh_tracker)
	EventBus.game_saved.connect(_on_game_saved)
	EventBus.game_loaded.connect(_on_game_loaded)
	EventBus.toast_requested.connect(show_toast)
	# Os dois labels do .tscn mostram a missão em destaque.
	quest_progress_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Level-up sem janela modal (v8): mensagem + selo de pontos.
	EventBus.player_leveled_up.connect(_on_leveled_up)
	EventBus.class_applied.connect(_refresh_talent_seal)
	PerkSystem.points_changed.connect(_refresh_talent_seal)
	talent_seal.pressed.connect(open_talents)
	_refresh_talent_seal()
	# Mapa grande: recalcula quando a tela ou algo do HUD muda de tamanho.
	get_viewport().size_changed.connect(_queue_relayout)
	for c: Control in [spell_bar, quest_tracker, gold_box, boss_bar]:
		c.item_rect_changed.connect(_queue_relayout)
	_queue_relayout()

## Registra `toggle_minimap` (tecla N; M é o mapa-múndi desde a v7) em runtime se o project.godot não
## tiver a ação — assim não disputamos a seção [input] (dono: Agente C).
## Para mapear no gamepad, basta criar a ação no project.godot.
func _ensure_input() -> void:
	if InputMap.has_action(TOGGLE_MINIMAP_ACTION):
		return
	InputMap.add_action(TOGGLE_MINIMAP_ACTION)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_N
	InputMap.action_add_event(TOGGLE_MINIMAP_ACTION, ev)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(TOGGLE_MINIMAP_ACTION):
		relayout_big_map()
		minimap.cycle_mode()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	_update_boss_bar()
	# Selo de talentos "respira" (brilho suave) enquanto houver pontos.
	if talent_seal.visible:
		_seal_t += delta
		var k := 0.5 + 0.5 * sin(_seal_t * 3.0)
		talent_seal.self_modulate = Color(1, 1, 1).lerp(Color(1.35, 1.2, 0.9), k)

## O tema do HUD não tem tooltip: copia o de pergaminho do tema principal.
func _style_tooltips() -> void:
	var main_theme := load("res://assets/ui/medieval_theme.tres") as Theme
	if main_theme == null or root_ctl.theme == null:
		return
	var t := root_ctl.theme.duplicate() as Theme
	for type in ["TooltipPanel", "TooltipLabel"]:
		for dt in [Theme.DATA_TYPE_STYLEBOX, Theme.DATA_TYPE_COLOR, Theme.DATA_TYPE_FONT_SIZE, Theme.DATA_TYPE_CONSTANT]:
			for item in main_theme.get_theme_item_list(dt, type):
				t.set_theme_item(dt, item, type, main_theme.get_theme_item(dt, item, type))
	root_ctl.theme = t

## Barra grande no topo enquanto um chefe (rank "boss") está em combate.
func _update_boss_bar() -> void:
	var boss := nameplates.get_engaged_boss()
	if boss == null:
		boss_bar.visible = false
		return
	boss_bar.visible = true
	boss_name_label.text = "%s  —  Nv %d" % [boss.mob_name, boss.level]
	boss_hp_bar.max_value = boss.max_hp
	boss_hp_bar.value = boss.hp

func bind(player_stats: Stats) -> void:
	stats = player_stats
	stats.hp_changed.connect(_on_hp)
	stats.mana_changed.connect(_on_mana)
	stats.stamina_changed.connect(_on_stamina)
	stats.xp_changed.connect(_on_xp)
	GameOptions.changed.connect(func(): _on_xp(stats.xp, stats.level))
	# v9: pontos de skill (API do Agente S) também acendem o selo.
	if stats.has_signal("skills_changed"):
		stats.connect("skills_changed", _on_skills_changed)
	stats.refresh()

func bind_inventory(inv: Inventory) -> void:
	inventory = inv
	inventory.gold_changed.connect(_on_gold)
	_on_gold(inventory.gold)

func _on_hp(cur: int, mx: int) -> void:
	_hp = Vector2(cur, mx)
	hp_orb.set_values(cur, mx, "%d" % cur)
	_refresh_hp_tooltip()

func _on_mana(cur: float, mx: float) -> void:
	mana_orb.set_values(cur, mx, "%d" % int(cur))
	mana_orb.tooltip_text = "Mana %d / %d" % [int(cur), int(mx)]
	_mana = Vector2(cur, mx)
	_refresh_badge_tooltip()

func _on_stamina(cur: float, mx: float) -> void:
	_stamina = Vector2(cur, mx)
	hp_orb.set_arc(cur, mx)
	_refresh_hp_tooltip()

## O orbe de vida também mostra o vigor (arco dourado em volta dele).
func _refresh_hp_tooltip() -> void:
	hp_orb.tooltip_text = "Vida %d / %d\nVigor %d / %d (arco dourado)" % [int(_hp.x), int(_hp.y), int(_stamina.x), int(_stamina.y)]
	_refresh_badge_tooltip()

## Selo de nível: XP + os números dos orbes (que não capturam mais o mouse).
func _refresh_badge_tooltip() -> void:
	var lines: Array[String] = []
	if not _xp_tip.is_empty():
		lines.append(_xp_tip)
	lines.append(String(hp_orb.tooltip_text))
	if _mana.y > 0.0:
		lines.append(String(mana_orb.tooltip_text))
	level_badge.tooltip_text = "\n".join(lines)

func _on_xp(cur: int, level_value: int) -> void:
	var to_next := Stats.xp_for_level(level_value)
	xp_line.set_values(cur, to_next)
	level_label.text = str(level_value)
	var tip := "Nível %d — %d / %d XP (%d%%)" % [level_value, cur, to_next, int(100.0 * cur / maxf(to_next, 1.0))]
	tip += "  ·  Ganho " + GameOptions.rate_label()
	xp_line.tooltip_text = tip
	_xp_tip = tip
	_refresh_badge_tooltip()

func _on_gold(amount: int) -> void:
	gold_label.text = str(amount)

# --- Level-up e pontos de talento (H2) ----------------------------------------

## Mensagem de level-up (não pausa, não rouba foco): "Nível N" + lembrete
## dos pontos. Os pontos em si são do PerkSystem (ouve player_leveled_up).
func _on_leveled_up(level: int) -> void:
	level_banner_title.text = "Nível %d" % level
	level_banner_sub.text = (("+%d pontos de talento e +1 de skill" if stats and stats.has_signal("skills_changed") else "+%d pontos de talento") % PerkSystem.POINTS_PER_LEVEL) + " — clique no selo ou aperte P"
	if _banner_tween:
		_banner_tween.kill()
	level_banner.modulate.a = 0.0
	_banner_tween = create_tween()
	_banner_tween.tween_property(level_banner, "modulate:a", 1.0, 0.25)
	_banner_tween.tween_interval(2.2)
	_banner_tween.tween_property(level_banner, "modulate:a", 0.0, 0.8)
	# PerkSystem pode ainda não ter somado o ponto (ordem dos ouvintes).
	_refresh_talent_seal.call_deferred()

## Pontos de TALENTO pendentes (número grande do selo).
func pending_points() -> int:
	if get_tree().get_first_node_in_group("player") == null:
		return 0
	return PerkSystem.points

## v9: pontos de SKILL pendentes (`Stats.skill_points`, Agente S; 0 sem a API).
func pending_skill_points() -> int:
	if stats == null:
		return 0
	var v = stats.get("skill_points")
	return int(v) if v != null else 0

func _on_skills_changed(..._args: Array) -> void:
	_refresh_talent_seal()

## Selo: número grande = talentos; bolinha azul no canto = skills (v9).
## Aparece se houver qualquer um dos dois.
func _refresh_talent_seal(_p: Variant = null) -> void:
	var n := pending_points()
	var k := pending_skill_points()
	talent_seal.visible = n > 0 or k > 0
	# Só pontos de skill: o número grande some (fica a bolinha azul).
	talent_count.text = "" if n <= 0 and k > 0 else str(n)
	var badge := _skill_badge()
	badge.visible = k > 0
	(badge.get_node("Text") as Label).text = str(k)
	if k > 0 and n > 0:
		talent_hint.text = "Pontos (P)"
	elif k > 0:
		talent_hint.text = "Skills"
	else:
		talent_hint.text = "Talentos (P)"
	var tip: Array[String] = []
	if n > 0:
		tip.append("%d ponto(s) de talento para gastar." % n)
	if k > 0:
		tip.append("%d ponto(s) de skill para distribuir." % k)
	tip.append("Clique aqui ou aperte P.")
	talent_seal.tooltip_text = "\n".join(tip)

## Bolinha com os pontos de skill, criada em runtime (sem mexer no .tscn).
func _skill_badge() -> Control:
	var b := talent_seal.get_node_or_null("SkillCount") as Control
	if b:
		return b
	var p := Panel.new()
	p.name = "SkillCount"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.position = Vector2(26, -6)
	p.size = Vector2(20, 20)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("2c5aa0")
	sb.border_color = Color(1, 0.93, 0.7)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.name = "Text"
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", Color(1, 1, 1))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	p.tooltip_text = "Pontos de skill"
	talent_seal.add_child(p)
	return p

## Abre os talentos. Usa o menu com abas (Agente M, `CharacterMenu.open_tab`)
## se ele existir; senão cai na árvore de talentos antiga (PerkTree).
func open_talents() -> void:
	var menu := find_character_menu()
	if menu != null:
		# v9: só pontos de skill pendentes → abre direto a aba Skills.
		var tab := "skills" if pending_points() <= 0 and pending_skill_points() > 0 else "talents"
		menu.call("open_tab", tab)
		return
	EventBus.perk_tree_requested.emit("")

func find_character_menu() -> Node:
	var candidates: Array[Node] = [get_node_or_null("/root/CharacterMenu"), get_tree().get_first_node_in_group("character_menu")]
	var scene := get_tree().current_scene
	if scene:
		candidates.append(scene.find_child("CharacterMenu", true, false))
	for c in candidates:
		if c != null and c.has_method("open_tab"):
			return c
	return null

# --- Layout: minimapa grande sem cobrir o HUD (H3) ----------------------------

## Retângulos (coordenadas da tela do HUD) que o mapa grande não pode
## cobrir. Inclui os que podem aparecer depois (selo, tracker, barra de
## chefe). O minimapa pequeno não entra: ele mesmo vira o mapa grande.
func reserved_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for c: Control in [hp_orb, mana_orb, level_badge, gold_box, xp_line, spell_bar, quest_tracker, boss_bar, toast]:
		out.append(c.get_global_rect())
	out.append(talent_seal.get_global_rect().merge(talent_hint.get_global_rect()))
	return out

## Maior retângulo (proporção do Minimap.BIG_SIZE) no meio da tela que não
## encosta em nada do HUD. Elementos que cruzam o meio (barra de magias,
## toast, chefe, XP) limitam em cima/embaixo; os dos lados, a largura.
func compute_big_map_rect() -> Rect2:
	var view := root_ctl.get_global_rect()
	var cx := view.position.x + view.size.x / 2.0
	var top := view.position.y + BIG_MAP_MARGIN
	var bottom := view.end.y - BIG_MAP_MARGIN
	var half := view.size.x / 2.0 - BIG_MAP_MARGIN
	var side: Array[Rect2] = []
	for r in reserved_rects():
		if r.size.x <= 0.0 or r.size.y <= 0.0:
			continue
		if r.position.x < cx and r.end.x > cx:
			if r.get_center().y < view.get_center().y:
				top = maxf(top, r.end.y + BIG_MAP_MARGIN)
			else:
				bottom = minf(bottom, r.position.y - BIG_MAP_MARGIN)
		else:
			side.append(r)
	for r in side:
		if r.end.y <= top or r.position.y >= bottom:
			continue
		if r.end.x <= cx:
			half = minf(half, cx - r.end.x - BIG_MAP_MARGIN)
		else:
			half = minf(half, r.position.x - cx - BIG_MAP_MARGIN)
	var w := maxf(half * 2.0, 0.0)
	var h := maxf(bottom - top, 0.0)
	var aspect: float = Minimap.BIG_SIZE.x / Minimap.BIG_SIZE.y
	if h > 0.0 and w / h > aspect:
		w = h * aspect
	else:
		h = w / aspect
	return Rect2(floorf(cx - w / 2.0), floorf(top + (bottom - top - h) / 2.0), floorf(w), floorf(h))

func relayout_big_map() -> void:
	minimap.big_rect = compute_big_map_rect()
	if minimap.mode == Minimap.Mode.BIG:
		minimap.set_mode(Minimap.Mode.BIG)

func _queue_relayout() -> void:
	if _relayout_queued:
		return
	_relayout_queued = true
	_do_relayout.call_deferred()

func _do_relayout() -> void:
	_relayout_queued = false
	relayout_big_map()

func _on_quest_event(_quest_id: String) -> void:
	_refresh_tracker()

func _on_quest_progress(_quest_id: String, _current: int, _total: int) -> void:
	_refresh_tracker()

func _on_quest_completed(_quest_id: String) -> void:
	_refresh_tracker()

## O diário mantém a lista completa. O HUD e o minimapa destacam as primeiras.
func _refresh_tracker() -> void:
	var ids := QuestLog.get_active_ids()
	var box := quest_name_label.get_parent()
	# Remove blocos extras de refreshes anteriores (mantém os 2 do .tscn).
	for child in box.get_children():
		if child != quest_name_label and child != quest_progress_label:
			box.remove_child(child)
			child.queue_free()
	if ids.is_empty():
		quest_tracker.visible = false
		return
	quest_tracker.visible = true
	for i in mini(ids.size(), QuestLog.TRACKER_LIMIT):
		var quest_id: String = ids[i]
		var quest_name := String(QuestDB.get_quest(quest_id).get("name", quest_id))
		var progress := QuestLog.describe_progress(quest_id)
		# Cor da quest = cor do marcador dela no minimapa (1ª = focada).
		var qcolor := QuestTarget.color_for_index(i)
		if i == 0:
			quest_name_label.text = quest_name
			quest_name_label.add_theme_color_override("font_color", qcolor)
			quest_progress_label.text = progress
			continue
		var name_l := Label.new()
		name_l.text = quest_name
		name_l.add_theme_color_override("font_color", qcolor)
		var prog_l := Label.new()
		prog_l.text = progress
		prog_l.modulate = quest_progress_label.modulate
		prog_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(name_l)
		box.add_child(prog_l)
	if ids.size() > QuestLog.TRACKER_LIMIT:
		var more := Label.new()
		more.text = "+%d no diário" % (ids.size() - QuestLog.TRACKER_LIMIT)
		more.modulate = quest_progress_label.modulate
		box.add_child(more)

func _on_game_saved() -> void:
	show_toast("Jogo salvo!")

func _on_game_loaded() -> void:
	# Load pode ter zerado quests sem emitir quest_* (ex: save sem quests).
	_refresh_tracker()
	show_toast("Jogo carregado!")

## Toast simples: aparece, segura por 1.5s, fade out 0.5s.
func show_toast(message: String) -> void:
	toast.text = message
	if _toast_tween:
		_toast_tween.kill()
	toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.5)
	_toast_tween.tween_property(toast, "modulate:a", 0.0, 0.5)
