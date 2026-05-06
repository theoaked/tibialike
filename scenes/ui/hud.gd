extends CanvasLayer
## HUD do player. Encontra o player via grupo "player" e se conecta aos
## signals do componente Stats dele. Bind manual via `bind()` também é OK
## se for instanciar de forma diferente no futuro.

@onready var hp_bar: ProgressBar = $Root/VBox/HPBar
@onready var hp_label: Label = $Root/VBox/HPLabel
@onready var mana_bar: ProgressBar = $Root/VBox/ManaBar
@onready var mana_label: Label = $Root/VBox/ManaLabel
@onready var stamina_bar: ProgressBar = $Root/VBox/StaminaBar
@onready var stamina_label: Label = $Root/VBox/StaminaLabel
@onready var xp_bar: ProgressBar = $Root/VBox/XPBar
@onready var level_label: Label = $Root/VBox/LevelLabel
@onready var gold_label: Label = $Root/VBox/GoldLabel
@onready var quest_tracker: PanelContainer = $Root/QuestTracker
@onready var quest_name_label: Label = $Root/QuestTracker/Margin/VBox/QuestName
@onready var quest_progress_label: Label = $Root/QuestTracker/Margin/VBox/QuestProgress
@onready var toast: Label = $Root/Toast

var _toast_tween: Tween

var stats: Stats
var inventory: Inventory

func _ready() -> void:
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

func _on_quest_event(quest_id: String) -> void:
	_refresh_tracker(quest_id)

func _on_quest_progress(quest_id: String, _current: int, _total: int) -> void:
	_refresh_tracker(quest_id)

func _on_quest_completed(_quest_id: String) -> void:
	# Quest acabou — escolhe outra ativa, ou esconde.
	_refresh_tracker(QuestLog.get_active_id())

func _refresh_tracker(quest_id: String) -> void:
	# Mostra a quest ativa do player. Se a quest_id passada não está mais
	# active/completable (ex: foi entregue), troca pra outra ativa.
	var status := QuestLog.get_status(quest_id) if not quest_id.is_empty() else QuestLog.Status.NOT_STARTED
	if status != QuestLog.Status.ACTIVE and status != QuestLog.Status.COMPLETABLE:
		quest_id = QuestLog.get_active_id()
	if quest_id.is_empty():
		quest_tracker.visible = false
		return
	var quest := QuestDB.get_quest(quest_id)
	if quest.is_empty():
		quest_tracker.visible = false
		return
	quest_tracker.visible = true
	quest_name_label.text = quest.get("name", quest_id)
	var obj: Dictionary = quest.get("objective", {})
	var total: int = int(obj.get("count", 1))
	var cur: int = QuestLog.get_progress(quest_id)
	if QuestLog.get_status(quest_id) == QuestLog.Status.COMPLETABLE:
		quest_progress_label.text = "Concluído — entregar!"
	else:
		quest_progress_label.text = "%d / %d" % [cur, total]

func _on_game_saved() -> void:
	show_toast("Jogo salvo!")

func _on_game_loaded() -> void:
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
