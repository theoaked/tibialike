extends Node
## Ganchos dos passivos mágicos da v9 (Agente T2). Nó filho "ArcaneHooks"
## do player, criado por `attach(player)` (uma linha no player.gd).
## Lê modificadores do Stats (`get_mod`, chaves livres) — passivos dos perks
## e buffs temporários entram sozinhos:
##
##  - `dodge_chance` (0..0,75): chance de anular um golpe recebido (corvo).
##  - `mana_shield_pct` (0..0,9): essa fração do dano sai da mana em vez da
##    vida (1 de mana por 1 de vida, `MANA_PER_HP`), enquanto houver mana.
##  - `self_resurrect` (> 0): golpe que mataria deixa com
##    `RESURRECT_HP` (+ `resurrect_hp_pct`) da vida máxima, 1× a cada
##    `RESURRECT_CD` s (− `resurrect_cd_pct`, até −70%).
##  - `kill_mana` / `kill_heal`: mana/vida a cada inimigo morto.
##  - `death_explosion` (chance 0..1): inimigo morto explode e fere os
##    vizinhos (`EXPLOSION_RADIUS`), pode encadear (teto por segundo).
##
## Como: escuta `Stats.damaged`, que o `take_damage` emite ANTES de checar
## a morte (`if hp == 0`) — devolver vida aqui evita a morte sem mexer no
## stats.gd.

const U := preload("res://scripts/abilities/ability_util.gd")
const MANA_PER_HP := 1.0
const RESURRECT_CD := 300.0
const RESURRECT_HP := 0.35
const EXPLOSION_RADIUS := 64.0
const EXPLOSIONS_PER_SEC := 6

## Testes: esquiva/explosão sempre acontecem.
static var force_procs := false

var stats: Node
var resurrect_cd := 0.0
var resurrections := 0
var _explosions_window := 0.0
var _explosions_count := 0

static func attach(player: Node) -> Node:
	var n := player.get_node_or_null("ArcaneHooks")
	if n:
		return n
	n = load("res://scripts/abilities/arcane_hooks.gd").new()
	n.name = "ArcaneHooks"
	player.add_child(n)
	return n

func _ready() -> void:
	stats = get_parent().get_node_or_null("Stats")
	if stats:
		stats.damaged.connect(_on_damaged)
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.enemy_killed.connect(_on_enemy_killed)

func _process(delta: float) -> void:
	if resurrect_cd > 0.0:
		resurrect_cd = maxf(0.0, resurrect_cd - delta)
	_explosions_window -= delta
	if _explosions_window <= 0.0:
		_explosions_window = 1.0
		_explosions_count = 0

func _mod(key: String) -> float:
	return float(stats.call("get_mod", key)) if stats else 0.0

func _on_damaged(amount: int, _source: Node) -> void:
	if stats == null or amount <= 0:
		return
	var me := get_parent() as Node2D
	var dodge := clampf(_mod("dodge_chance"), 0.0, 0.75)
	if dodge > 0.0 and (force_procs or randf() < dodge):
		stats.hp = mini(int(stats.max_hp), int(stats.hp) + amount)
		if me:
			U.spawn_fx("dodge_feather", me.global_position, {"target": me})
		return
	var shield := clampf(_mod("mana_shield_pct"), 0.0, 0.9)
	if shield > 0.0:
		var absorb := mini(int(round(amount * shield)), int(floor(float(stats.mana) / MANA_PER_HP)))
		if absorb > 0 and stats.call("spend_mana", absorb * MANA_PER_HP):
			stats.hp = mini(int(stats.max_hp), int(stats.hp) + absorb)
			if me:
				U.spawn_fx("mana_shield_hit", me.global_position, {"target": me})
	if int(stats.hp) <= 0 and _mod("self_resurrect") > 0.0 and resurrect_cd <= 0.0:
		var pct := clampf(RESURRECT_HP + _mod("resurrect_hp_pct"), 0.1, 1.0)
		stats.hp = maxi(1, int(round(stats.max_hp * pct)))
		resurrect_cd = RESURRECT_CD * (1.0 - clampf(_mod("resurrect_cd_pct"), 0.0, 0.7))
		resurrections += 1
		if me:
			U.spawn_fx("resurrect_burst", me.global_position, {"target": me})
		U.toast("Ressurreição! (recarga %d min)" % int(ceil(resurrect_cd / 60.0)))

func _on_enemy_killed(enemy: Node, _xp: int) -> void:
	if stats == null or bool(stats.get("is_dead")):
		return
	var km := _mod("kill_mana")
	if km > 0.0:
		stats.call("gain_mana", km)
	var kh := _mod("kill_heal")
	if kh > 0.0:
		stats.call("heal", int(round(kh)))
	var chance := clampf(_mod("death_explosion"), 0.0, 1.0)
	if chance > 0.0 and enemy is Node2D and _explosions_count < EXPLOSIONS_PER_SEC and (force_procs or randf() < chance):
		_explosions_count += 1
		_explode.call_deferred((enemy as Node2D).global_position, enemy)

func _explode(pos: Vector2, dead: Node) -> void:
	var me := get_parent()
	if not is_inside_tree() or me == null:
		return
	U.spawn_fx("chain_explosion", pos, {"radius": EXPLOSION_RADIUS})
	var dmg_base := 12.0 + 2.0 * float(stats.get("level"))
	for e in U.enemies_near(get_tree(), pos, EXPLOSION_RADIUS, [dead]):
		U.hit(me, e, U.magic_damage(me, stats, {"skill": "elemental"}, dmg_base), "fire")
