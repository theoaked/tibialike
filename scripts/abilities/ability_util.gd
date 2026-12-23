extends RefCounted
## v9 (T1) — utilitários das habilidades físicas (scripts/abilities/*.gd).
## Sem class_name de propósito: cada habilidade faz
## `const U := preload("res://scripts/abilities/ability_util.gd")`.
##
## Escala de poder: `power(stats, spell)` = `stats.skill_mult(spell.skill)`
## (API do Agente S) ou 1.0 se ainda não existir. Todo dano/efeito numérico
## das habilidades físicas é multiplicado por esse poder.
##
## Dano: `damage(caster, spell, stats, mult)` =
##   compute_damage(spell.damage + bônus do equipamento da trilha × gear_scale,
##                  skill_track) × poder × mult
## (o crítico é sorteado no compute_damage; `stats.last_hit_crit` fica certo).
##
## Modificadores próprios da v9 (lidos só pelos scripts de habilidade; vêm
## dos passivos da árvore via Stats.get_mod — não precisam do stats.gd):
##   stealth_duration (s), stealth_speed_pct, stealth_bonus_pct,
##   enchant_power_pct, enchant_duration (s), trap_max, trap_power_pct,
##   multishot_extra, rain_waves, taunt_duration (s), taunt_weaken_pct,
##   aura_power_pct, whirl_ticks, bleed_pct, bleed_chance, backstab_pct,
##   blink_range (tiles), counter_pct.

const TILE := 32.0
## v14: "base do monge" — magias com `"punch_base": true` usam o dano do Soco.
const Punch := preload("res://scripts/combat/punch.gd")

## Multiplicador da skill (Agente S). 1.0 enquanto `skill_mult` não existir.
static func skill_mult(stats: Node, skill: String) -> float:
	if stats == null or skill.is_empty() or not stats.has_method("skill_mult"):
		return 1.0
	return maxf(0.0, float(stats.call("skill_mult", skill)))

static func power(stats: Node, spell: Dictionary) -> float:
	return skill_mult(stats, String(spell.get("skill", "")))

static func mod(stats: Node, key: String) -> float:
	return float(stats.call("get_mod", key)) if stats and stats.has_method("get_mod") else 0.0

## Dano de uma habilidade (ver topo). `mult` extra (ex.: golpe da rajada 0,4).
## v14: `"punch_base": true` (ativas de monge) = dano do Soco × `mult`
## (Punch.damage: punhos + luvas, sem a arma, Punhos e punch_damage_pct;
## o poder da skill já entra lá — não multiplica de novo).
static func damage(caster: Node, spell: Dictionary, stats: Stats, mult: float = 1.0, base_override: int = -1) -> int:
	if bool(spell.get("punch_base", false)) and base_override < 0:
		# v14 (T): rank da ativa (PerkSystem.scale_spell grava `rank_power`).
		return Punch.damage(caster, stats, true, mult * float(spell.get("rank_power", 1.0)))
	var track := String(spell.get("skill_track", "melee"))
	var base := int(spell.get("damage", 0)) if base_override < 0 else base_override
	var eq := caster.get_node_or_null("Equipment")
	if eq:
		var gear: float = float(eq.call("get_magic_power")) if track == "magic" else float(eq.call("get_attack", track))
		base += int(round(gear * float(spell.get("gear_scale", 1.0))))
	var dmg := stats.compute_damage(base, track)
	return maxi(1, int(round(dmg * power(stats, spell) * mult)))

## Inimigos vivos a até `radius` px de `origin`.
static func enemies_in_radius(tree: SceneTree, origin: Vector2, radius: float) -> Array[Node2D]:
	var out: Array[Node2D] = []
	for e in tree.get_nodes_in_group("enemy"):
		if not (e is Node2D) or not is_instance_valid(e) or not e.has_node("Stats"):
			continue
		if (e.get_node("Stats") as Stats).is_dead:
			continue
		if (e as Node2D).global_position.distance_to(origin) <= radius:
			out.append(e)
	return out

## Inimigos vivos cujo tile está em `cells`.
static func enemies_in_cells(tree: SceneTree, cells: Array) -> Array[Node2D]:
	var out: Array[Node2D] = []
	for e in tree.get_nodes_in_group("enemy"):
		if not (e is Node2D) or not is_instance_valid(e) or not e.has_node("Stats"):
			continue
		if (e.get_node("Stats") as Stats).is_dead:
			continue
		if Grid.cell_of(e) in cells:
			out.append(e)
	return out

## Inimigo vivo mais perto de `point` (até `max_d`), ou null.
static func nearest_enemy(tree: SceneTree, point: Vector2, max_d: float) -> Node2D:
	var best: Node2D = null
	var best_d := max_d
	for e in enemies_in_radius(tree, point, max_d):
		var d := e.global_position.distance_to(point)
		if d <= best_d:
			best = e
			best_d = d
	return best

## Acerto do `caster` no alvo: crítico marcado + efeitos dos itens/encantos
## (ItemEffects.deal_hit). Devolve o dano tirado.
static func hit(caster: Node, stats: Stats, target: Node, amount: int) -> int:
	if not is_instance_valid(target):
		return 0
	VFX.mark_hit_crit(target, stats.last_hit_crit)
	return ItemEffects.deal_hit(caster, target, amount)

## Tiles do arco frontal (tile mirado + 2 vizinhos), como o golpe do player.
static func front_cells(caster: Node2D, dir: Vector2, wide: bool = true) -> Array[Vector2i]:
	var c := Grid.cell_of(caster)
	var d := Grid.dir8(dir)
	if d == Vector2i.ZERO:
		d = Vector2i(0, 1)
	var out: Array[Vector2i] = [c + d]
	if wide:
		var i := Grid.DIRS8_RING.find(d)
		if i >= 0:
			out.append(c + Grid.DIRS8_RING[(i + 1) % 8])
			out.append(c + Grid.DIRS8_RING[(i + 7) % 8])
	return out

## Os 8 tiles em volta.
static func ring_cells(caster: Node2D) -> Array[Vector2i]:
	var c := Grid.cell_of(caster)
	var out: Array[Vector2i] = []
	for d in Grid.DIRS8:
		out.append(c + d)
	return out

## Atordoa (lentidão quase total) por `duration` s, com o efeito `daze`.
static func stun(target: Node, duration: float) -> void:
	if duration <= 0.0 or not is_instance_valid(target) or not target.has_method("apply_slow"):
		return
	target.apply_slow(0.05, duration)
	if target is Node2D:
		VFX.spawn("daze", (target as Node2D).global_position, {"target": target, "duration": duration})

static func slow(target: Node, factor: float, duration: float) -> void:
	if duration <= 0.0 or not is_instance_valid(target) or not target.has_method("apply_slow"):
		return
	target.apply_slow(factor, duration)
	if target is Node2D:
		VFX.spawn("frost_slow", (target as Node2D).global_position, {"target": target, "duration": duration})

## Sangramento: DoT do elemento "blood" (ItemEffects.apply_burn).
static func bleed(target: Node, dps: float, duration: float) -> void:
	ItemEffects.apply_burn(target, "blood", dps, duration)

## Toast curto com o nome da habilidade (e duração).
static func toast(spell: Dictionary, duration: float = 0.0) -> void:
	var n := String(spell.get("name", ""))
	if n.is_empty():
		return
	EventBus.toast_requested.emit(("%s (%ds)" % [n, int(round(duration))]) if duration > 0.0 else n)

## Anima o golpe no Visual do dono. Diferido: o SpellCaster toca "cast" em
## toda `ability` logo depois do script — o golpe tem que vir por último.
static func play(caster: Node, method: String, dir: Vector2) -> void:
	var v := caster.get_node_or_null("Visual")
	if v and v.has_method(method):
		v.call_deferred(method, dir)

## Tiles em linha reta de `from` na direção `dir8` até `max_tiles`, parando
## antes do primeiro tile em que não dá pra entrar (parede, criatura, quina).
## Devolve a lista de tiles percorridos (sem o inicial).
static func line_cells(from: Vector2i, step: Vector2i, max_tiles: int, who: Node) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var cur := from
	for i in max_tiles:
		if not Grid.can_step(cur, step, who):
			break
		cur += step
		out.append(cur)
	return out

## Teleporta `who` (player/mob na grade) para o centro do tile `cell`
## (o GridMover ressincroniza e reserva; o player chama grid_sync na hora).
static func move_to_cell(who: Node2D, cell: Vector2i) -> void:
	who.global_position = Grid.cell_to_world(cell)
	if who.has_method("grid_sync"):
		who.call("grid_sync")
	elif who.has_method("grid_teleport"):
		who.call("grid_teleport", who.global_position)

## Flag temporária num nó (meta `key`), que some sozinha depois de
## `duration` s de jogo (pausa junto) ou quando o nó sai da árvore.
## Renovar só estende o tempo. Devolve o nó-relógio.
static func set_flag(target: Node, key: String, duration: float, value: Variant = true) -> Node:
	var clock_name := "V9Flag_" + key
	var clock := target.get_node_or_null(clock_name) as FlagClock
	if clock == null:
		clock = FlagClock.new()
		clock.name = clock_name
		clock.key = key
		target.add_child(clock)
	clock.left = maxf(clock.left, duration)
	target.set_meta(key, value)
	return clock

static func clear_flag(target: Node, key: String) -> void:
	if not is_instance_valid(target):
		return
	var clock := target.get_node_or_null("V9Flag_" + key)
	if clock:
		clock.queue_free()
	if target.has_meta(key):
		target.remove_meta(key)

class FlagClock extends Node:
	var key: String = ""
	var left: float = 0.0

	func _process(delta: float) -> void:
		left -= delta
		if left <= 0.0:
			var p := get_parent()
			if p and p.has_meta(key):
				p.remove_meta(key)
			queue_free()

	func _exit_tree() -> void:
		var p := get_parent()
		if p and p.has_meta(key) and left <= 0.0:
			p.remove_meta(key)

## Enfraquece um inimigo: `attack_damage` × (1 − pct) por `duration` s
## (restaura no fim; renovar estende e fica o maior pct).
static func weaken(enemy: Node, pct: float, duration: float) -> void:
	if not is_instance_valid(enemy) or not ("attack_damage" in enemy) or pct <= 0.0:
		return
	var w := enemy.get_node_or_null("V9Weaken") as Weaken
	if w == null:
		w = Weaken.new()
		w.name = "V9Weaken"
		w.original = int(enemy.get("attack_damage"))
		enemy.add_child(w)
	w.pct = clampf(maxf(w.pct, pct), 0.0, 0.8)
	w.left = maxf(w.left, duration)
	enemy.set("attack_damage", maxi(1, int(round(w.original * (1.0 - w.pct)))))

class Weaken extends Node:
	var original: int = 1
	var pct: float = 0.0
	var left: float = 0.0

	func _process(delta: float) -> void:
		left -= delta
		if left <= 0.0:
			get_parent().set("attack_damage", original)
			queue_free()
