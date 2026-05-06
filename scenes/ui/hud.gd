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
