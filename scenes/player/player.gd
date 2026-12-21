extends CharacterBody2D
## Player top-down 4-way. Stats filho mantém HP/Mana/Stamina/XP. MeleeArea
## detecta inimigos próximos para o swing. Segurar `attack` mantém
## golpeando em cooldown enquanto houver stamina. Teclas 1..5 lançam as
## magias do SpellCaster (loadout configurável). Equipment filho soma
## ataque no melee e defesa no Stats.

const INTERACT_RANGE := 56.0

@export var speed: float = 140.0
@export var attack_stamina_cost: float = 15.0
@export var melee_damage: int = 12
@export var attack_cooldown: float = 0.6

@onready var stats: Stats = $Stats
@onready var inventory: Inventory = $Inventory
@onready var melee_area: Area2D = $MeleeArea
@onready var spell_caster: SpellCaster = $SpellCaster
@onready var equipment: Equipment = $Equipment
@onready var melee_fx: Node2D = $MeleeFX
@onready var sprite: Sprite2D = $Sprite2D

const HURT_FLASH_COLOR := Color(1.5, 0.3, 0.3, 1)
const HURT_FLASH_DURATION := 0.18
var _base_modulate: Color
var _hurt_tween: Tween

var _attack_cd: float = 0.0
var _spawn_position: Vector2

func _ready() -> void:
	add_to_group("player")
	_spawn_position = global_position
	_base_modulate = sprite.modulate
	stats.damaged.connect(_on_damaged)
	stats.died.connect(_on_died)
	stats.leveled_up.connect(_on_leveled_up)
	stats.skill_changed.connect(_on_skill_changed)
	# Relay pro EventBus: QuestLog (quests collect) ouve sem conhecer o player.
	inventory.changed.connect(EventBus.inventory_changed.emit)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	# Stats base, loadout de magias e inventário inicial vêm da classe via
	# apply_class() / grant_starting_inventory(), chamados pelo Main após
	# escolha do jogador ou load do save.

func _physics_process(delta: float) -> void:
	_attack_cd = maxf(0.0, _attack_cd - delta)
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = dir * speed
	move_and_slide()
	# `attack` é lido por polling, então um clique na UI (slot do inventário,
	# botão de equipamento...) também chegaria aqui — ignora se o mouse está
	# sobre algum Control que captura clique.
	if Input.is_action_pressed("attack") and _attack_cd <= 0.0 and get_viewport().gui_get_hovered_control() == null:
		_try_attack()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		_try_interact()
		return
	# Ações cast_1..cast_N no Input Map (N = SpellCaster.MAX_SLOTS).
	for i in SpellCaster.MAX_SLOTS:
		if event.is_action_pressed("cast_%d" % (i + 1)):
			spell_caster.cast(i)
			return

func _try_attack() -> void:
	if not stats.spend_stamina(attack_stamina_cost):
		return
	_attack_cd = attack_cooldown
	# FX visual: arc na direção do mouse — feedback do swing mesmo se não
	# acertar nada.
	var dir := (get_global_mouse_position() - global_position)
	if dir.length() < 0.001:
		dir = Vector2.RIGHT
	melee_fx.play(dir)
	$Visual.play_attack(dir)
	var dmg := stats.compute_damage(melee_damage + equipment.get_attack("melee"), "melee")
	var hit_any := false
	for body in melee_area.get_overlapping_bodies():
		if body.is_in_group("enemy") and body.has_node("Stats"):
			(body.get_node("Stats") as Stats).take_damage(dmg, self)
			hit_any = true
	if hit_any:
		stats.register_skill_use("melee")

## Aplica a definição da classe (PlayerClassDB) ao player. Reconfigura
## stats base, dano melee, custo de stamina e o loadout do SpellCaster.
## Idempotente — pode ser chamado em hot-swap (debug) sem quebrar estado.
func apply_class(class_id: String) -> void:
	var def := PlayerClassDB.get_class_def(class_id)
	if def.is_empty():
		return
	var stats_dict: Dictionary = def.get("stats", {})
	stats.apply_class_stats(stats_dict, def.get("stats_per_level", {}))
	melee_damage = int(def.get("melee_damage", melee_damage))
	attack_stamina_cost = float(def.get("attack_stamina_cost", attack_stamina_cost))
	var loadout_raw: Array = def.get("loadout", [])
	var loadout: Array[String] = []
	for s in loadout_raw:
		loadout.append(String(s))
	spell_caster.set_loadout(loadout)
	EventBus.class_applied.emit(class_id)
	EventBus.loadout_changed.emit()

## Concede o inventário e o equipamento inicial da classe. Separado de
## apply_class porque no load do save ambos vêm do JSON salvo, não da
## classe — só chamar em partida nova.
func grant_starting_inventory(class_id: String) -> void:
	var def := PlayerClassDB.get_class_def(class_id)
	if def.is_empty():
		return
	equipment.clear()
	var start_eq: Dictionary = def.get("starting_equipment", {})
	for slot in start_eq.keys():
		equipment.equip_direct(String(start_eq[slot]))
	var inv: Array = def.get("starting_inventory", [])
	for entry in inv:
		var item_id := String(entry.get("item_id", ""))
		var count := int(entry.get("count", 1))
		if not item_id.is_empty() and count > 0:
			inventory.add_item(item_id, count)

func _try_interact() -> void:
	# Busca o NPC mais próximo dentro do range. Não usamos Area2D porque o
	# player precisa "olhar" pra interagir só com 1 NPC por vez, não com
	# todos que estão sobrepostos.
	var nearest: NPC = null
	var nearest_dist := INTERACT_RANGE
	for npc in get_tree().get_nodes_in_group("npc"):
		if npc is NPC:
			var d := global_position.distance_to(npc.global_position)
			if d <= nearest_dist:
				nearest = npc
				nearest_dist = d
	if nearest:
		nearest.interact()

func _on_damaged(amount: int, source: Node) -> void:
	EventBus.player_damaged.emit(amount, source)
	_play_hurt_flash()

func _play_hurt_flash() -> void:
	if _hurt_tween:
		_hurt_tween.kill()
	sprite.modulate = HURT_FLASH_COLOR
	_hurt_tween = create_tween()
	_hurt_tween.tween_property(sprite, "modulate", _base_modulate, HURT_FLASH_DURATION)

func _on_enemy_killed(_enemy: Node, xp_reward: int) -> void:
	stats.add_xp(xp_reward)

func _on_leveled_up(new_level: int) -> void:
	EventBus.player_leveled_up.emit(new_level)
	EventBus.toast_requested.emit("Você subiu para o level %d!" % new_level)
	_grant_level_spells(new_level)

const SKILL_NAMES := {"melee": "corpo a corpo", "magic": "magia", "ranged": "distância"}

## Relay do skill-up local (Stats) pro EventBus + toast pro jogador.
func _on_skill_changed(track: String, level: int) -> void:
	EventBus.skill_changed.emit(track, level)
	EventBus.toast_requested.emit("Skill de %s subiu para %d" % [SKILL_NAMES.get(track, track), level])

## Aprende as magias de `spells_by_level` da classe com level <= `up_to`.
## learn_spell ignora as já conhecidas, então dá pra chamar de novo no load
## (cobre saves feitos antes de uma magia ser adicionada ao JSON).
func _grant_level_spells(up_to: int) -> void:
	var def := PlayerClassDB.get_class_def(GameState.player_class)
	var by_level: Dictionary = def.get("spells_by_level", {})
	for lv_key in by_level.keys():
		var spell_id := String(by_level[lv_key])
		if int(lv_key) <= up_to and not spell_caster.knows_spell(spell_id):
			spell_caster.learn_spell(spell_id, true)

func _on_died() -> void:
	# MVP: morre, respawna no spawn original com HP cheio. Será substituído
	# por tela de game-over / load do save mais pra frente.
	push_warning("Player morreu — respawnando no spawn inicial.")
	EventBus.player_died.emit()
	global_position = _spawn_position
	stats.heal(stats.max_hp)

func serialize() -> Dictionary:
	return {
		"position": [global_position.x, global_position.y],
		"stats": stats.serialize(),
		"inventory": inventory.serialize(),
		"equipment": equipment.serialize(),
		"spells": spell_caster.serialize(),
	}

func deserialize(data: Dictionary) -> void:
	var pos: Array = data.get("position", [0, 0])
	if pos.size() >= 2:
		global_position = Vector2(float(pos[0]), float(pos[1]))
	if data.has("stats"):
		stats.deserialize(data["stats"])
	if data.has("inventory"):
		inventory.deserialize(data["inventory"])
	# Saves antigos (sem estes campos) ficam com o equipamento vazio e o
	# loadout padrão da classe aplicado em apply_class.
	if data.has("equipment"):
		equipment.deserialize(data["equipment"])
	else:
		equipment.clear()
	if data.has("spells"):
		spell_caster.deserialize(data["spells"])
	if not GameState.player_class.is_empty():
		_grant_level_spells(stats.level)
