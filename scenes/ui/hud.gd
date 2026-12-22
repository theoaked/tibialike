extends CanvasLayer
## HUD do player. Encontra o player via grupo "player" e se conecta aos
## signals do componente Stats dele. Bind manual via `bind()` também é OK
## se for instanciar de forma diferente no futuro.

@onready var hp_bar: ProgressBar = $Root/StatsPanel/Margin/VBox/HPBar
@onready var hp_label: Label = $Root/StatsPanel/Margin/VBox/HPLabel
@onready var mana_bar: ProgressBar = $Root/StatsPanel/Margin/VBox/ManaBar
@onready var mana_label: Label = $Root/StatsPanel/Margin/VBox/ManaLabel
@onready var stamina_bar: ProgressBar = $Root/StatsPanel/Margin/VBox/StaminaBar
@onready var stamina_label: Label = $Root/StatsPanel/Margin/VBox/StaminaLabel
@onready var xp_bar: ProgressBar = $Root/StatsPanel/Margin/VBox/XPBar
@onready var level_label: Label = $Root/StatsPanel/Margin/VBox/LevelLabel
@onready var gold_label: Label = $Root/StatsPanel/Margin/VBox/GoldLabel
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

var _toast_tween: Tween

var stats: Stats
var inventory: Inventory

func _ready() -> void:
	_ensure_input()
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
	EventBus.game_saved.connect(_on_game_saved)
	EventBus.game_loaded.connect(_on_game_loaded)
	EventBus.toast_requested.connect(show_toast)
	# O tracker é montado dinamicamente (1 bloco por quest ativa); os 2
	# labels do .tscn viram o primeiro bloco e os extras são criados aqui.
	quest_progress_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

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
		minimap.cycle_mode()
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	_update_boss_bar()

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
	stats.refresh()

func bind_inventory(inv: Inventory) -> void:
	inventory = inv
	inventory.gold_changed.connect(_on_gold)
	_on_gold(inventory.gold)

func _on_hp(cur: int, mx: int) -> void:
	hp_bar.max_value = mx
	hp_bar.value = cur
	hp_label.text = "HP %d / %d" % [cur, mx]

func _on_mana(cur: float, mx: float) -> void:
	mana_bar.max_value = mx
	mana_bar.value = cur
	mana_label.text = "Mana %d / %d" % [int(cur), int(mx)]

func _on_stamina(cur: float, mx: float) -> void:
	stamina_bar.max_value = mx
	stamina_bar.value = cur
	stamina_label.text = "Stamina %d / %d" % [int(cur), int(mx)]

func _on_xp(cur: int, level_value: int) -> void:
	var to_next := level_value * 100
	xp_bar.max_value = to_next
	xp_bar.value = cur
	level_label.text = "Level %d  (%d / %d XP)" % [level_value, cur, to_next]

func _on_gold(amount: int) -> void:
	gold_label.text = "Ouro: %d" % amount

func _on_quest_event(_quest_id: String) -> void:
	_refresh_tracker()

func _on_quest_progress(_quest_id: String, _current: int, _total: int) -> void:
	_refresh_tracker()

func _on_quest_completed(_quest_id: String) -> void:
	_refresh_tracker()

## Redesenha o tracker com TODAS as quests em andamento (QuestLog é a
## fonte da verdade — não importa qual quest disparou o evento). Cada quest
## ocupa um par de labels: nome + progresso (texto depende do tipo, ver
## QuestLog.describe_progress).
func _refresh_tracker() -> void:
	var ids := QuestLog.get_active_ids()
	var box := quest_name_label.get_parent()
	# Remove blocos extras de refreshes anteriores (mantém os 2 do .tscn).
	for child in box.get_children():
		if child != quest_name_label and child != quest_progress_label:
			child.queue_free()
	if ids.is_empty():
		quest_tracker.visible = false
		return
	quest_tracker.visible = true
	for i in ids.size():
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
