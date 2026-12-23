extends Node
## Habilidade: TRANSMUTAÇÃO temporária (v9, Agente T2). Magia
## `"type": "ability"`, `"script": "res://scripts/abilities/transmutation.gd"`
## e o bloco `form`:
##
##   "form": {"id": "wolf", "name": "Forma de Lobo", "mob": "wolf",
##            "tint": [r,g,b,a], "scale": 1.0, "duration": 20,
##            "mods": {"move_speed_pct": 0.35, ...},
##            "attack": {"kind": "bite"|"shot", "every": 0.9, "damage": 14,
##                       "range": 240, "fx": "ice_lance", "element": "ice"},
##            "aura": {"every": 1.0, "radius": 64, "dps": 6, "element": "fire"}}
##
## `"mob": "target"` = vira o inimigo mirado (mira travada ou o mais perto
## da mira, até `range`) e HERDA dele: ataque (mob `ranged` → dispara o
## projétil dele; melee → mordida/golpe nos vizinhos) e passiva (defesa do
## mob → `defense`; golem/troll/yeti → pele de pedra `damage_reduction_pct`;
## espectro/horror → `dodge_chance`; mob de fogo/lava → aura de queimadura).
##
## Os `mods` entram como buff temporário do Stats (`add_timed_modifier`,
## expiram sozinhos); o visual usa `CharacterVisual.morph()` (sheet do mob +
## tint/escala; sem gerar arte) e volta com `unmorph()` no fim. Lançar de
## novo durante a forma é recusado (mana devolvida). Escala: dano do ataque
## e da aura × skill_mult(skill) (+ poder mágico, via U.magic_damage).

const U := preload("res://scripts/abilities/ability_util.gd")
const SELF_PATH := "res://scripts/abilities/transmutation.gd"

var form: Dictionary = {}
var spell: Dictionary = {}
var time_left := 0.0
## Tempo que falta nos mods do Stats (independente de `time_left`, para o
## `end()` antecipado anular exatamente o que sobrou).
var mods_left := 0.0
var mob_id := ""
var _atk_t := 0.0
var _aura_t := 0.0

static func cast(caster: Node, p_spell: Dictionary, stats: Node, _dir: Vector2, target: Vector2) -> void:
	var f: Dictionary = p_spell.get("form", {})
	if f.is_empty() or not (caster is Node2D):
		return
	if active_on(caster) != null:
		U.refund(caster, stats, p_spell)
		U.toast("Você já está transformado.")
		return
	f = f.duplicate(true)
	var mob := String(f.get("mob", ""))
	if mob == "target":
		var t := U.pick_target(caster as Node2D, target, float(p_spell.get("range", 260.0)))
		if t == null or String(t.get("enemy_id")).is_empty():
			U.refund(caster, stats, p_spell)
			U.toast("Nenhum inimigo para imitar.")
			return
		f = inherit_from_mob(f, String(t.get("enemy_id")))
	var node: Node = load(SELF_PATH).new()
	node.name = "Transmutation"
	caster.add_child(node)
	node.call("start", f, p_spell, stats)

## Forma ativa no `who` (nó "Transmutation") ou null.
static func active_on(who: Node) -> Node:
	var n := who.get_node_or_null("Transmutation")
	return n if n != null and not n.is_queued_for_deletion() else null

## Completa a forma com o que herda do mob (ver topo). Público para testes.
static func inherit_from_mob(f: Dictionary, mob: String) -> Dictionary:
	var md: Dictionary = MobDB.get_mob(mob)
	f["mob"] = mob
	f["name"] = "Forma de %s" % String(md.get("name", mob))
	var mods: Dictionary = f.get("mods", {}).duplicate()
	var def := int(md.get("defense", 0))
	if def > 0:
		mods["defense"] = float(mods.get("defense", 0.0)) + ceilf(def * 0.8) + 2.0
	var low := mob.to_lower()
	if low.contains("golem") or low.contains("troll") or low.contains("yeti") or low.contains("treant"):
		mods["damage_reduction_pct"] = float(mods.get("damage_reduction_pct", 0.0)) + 0.25
		f["passive_name"] = "Pele de Pedra"
	elif low.contains("wraith") or low.contains("horror") or low.contains("bat"):
		mods["dodge_chance"] = float(mods.get("dodge_chance", 0.0)) + 0.25
		f["passive_name"] = "Corpo Etéreo"
	elif low.contains("wolf") or low.contains("hound") or low.contains("jackal") or low.contains("boar"):
		mods["move_speed_pct"] = float(mods.get("move_speed_pct", 0.0)) + 0.25
		f["passive_name"] = "Pernas Ligeiras"
	else:
		mods["max_hp"] = float(mods.get("max_hp", 0.0)) + 20.0
		f["passive_name"] = "Vigor do Monstro"
	if low.contains("lava") or low.contains("magma") or low.contains("ember") or low.contains("hellhound") or low.contains("ash"):
		f["aura"] = {"every": 1.0, "radius": 64, "dps": 5, "element": "fire"}
	f["mods"] = mods
	var ranged: Dictionary = md.get("ranged", {})
	var base_dmg := clampf(float(md.get("attack_damage", 8)), 6.0, 30.0)
	if not ranged.is_empty():
		f["attack"] = {"kind": "shot", "every": maxf(0.8, float(md.get("attack_cooldown", 1.4))),
			"damage": base_dmg, "range": float(ranged.get("projectile_range", 280.0)),
			"speed": float(ranged.get("projectile_speed", 260.0)), "fx": String(ranged.get("fx", "dark_bolt")),
			"color": ranged.get("color", [0.7, 0.5, 1.0])}
	else:
		f["attack"] = {"kind": "bite", "every": maxf(0.7, float(md.get("attack_cooldown", 1.2))), "damage": base_dmg}
	return f

func start(f: Dictionary, p_spell: Dictionary, stats: Node) -> void:
	form = f
	spell = p_spell
	mob_id = String(f.get("mob", ""))
	time_left = float(f.get("duration", 15.0)) * (1.0 + float(stats.call("get_mod", "form_duration_pct")))
	var mods: Dictionary = f.get("mods", {})
	if not mods.is_empty():
		stats.call("add_timed_modifier", mods, time_left)
		mods_left = time_left
	var vis := get_parent().get_node_or_null("Visual")
	if vis and vis.has_method("morph"):
		vis.call("morph", mob_id, U.color_of(f.get("tint", []), Color.WHITE), float(f.get("scale", 1.0)))
	U.spawn_fx(String(f.get("fx", "transmute_burst")), (get_parent() as Node2D).global_position)
	var extra := String(f.get("passive_name", ""))
	U.toast("%s (%ds)%s" % [String(f.get("name", "Transmutação")), int(time_left), (" — " + extra) if not extra.is_empty() else ""])

func _process(delta: float) -> void:
	time_left -= delta
	mods_left -= delta
	if time_left <= 0.0:
		end()
		return
	var me := get_parent() as Node2D
	var st := me.get_node_or_null("Stats") if me else null
	if st == null or bool(st.get("is_dead")):
		end()
		return
	var atk: Dictionary = form.get("attack", {})
	if not atk.is_empty():
		_atk_t -= delta
		if _atk_t <= 0.0 and _do_attack(me, st, atk):
			_atk_t = float(atk.get("every", 1.0))
	var aura: Dictionary = form.get("aura", {})
	if not aura.is_empty():
		_aura_t -= delta
		if _aura_t <= 0.0:
			_aura_t = float(aura.get("every", 1.0))
			_do_aura(me, st, aura)

## Ataque herdado: `bite` = inimigo num tile vizinho; `shot` = projétil no
## inimigo mais perto (mira travada primeiro) com linha de visão.
func _do_attack(me: Node2D, st: Node, atk: Dictionary) -> bool:
	var dmg := U.magic_damage(me, st, spell, float(atk.get("damage", 10)))
	if String(atk.get("kind", "bite")) == "bite":
		var my := Grid.cell_of(me)
		for e in U.enemies_near(get_tree(), me.global_position, 48.0):
			if Grid.cell_distance(my, Grid.cell_of(e)) <= 1:
				var vis := me.get_node_or_null("Visual")
				if vis and vis.has_method("play_attack"):
					vis.call("play_attack", (e as Node2D).global_position - me.global_position)
				U.hit(me, e, dmg, String(atk.get("element", "")))
				return true
		return false
	var rng := float(atk.get("range", 260.0))
	var t := U.pick_target(me, me.global_position, rng, rng)
	if t == null:
		return false
	if Grid.has_map() and not Grid.has_line_of_sight(Grid.cell_of(me), Grid.cell_of(t)):
		return false
	var proj: Node2D = load("res://scenes/combat/projectile.tscn").instantiate()
	proj.set("fx_id", String(atk.get("fx", "dark_bolt")))
	proj.global_position = me.global_position
	proj.call("setup", t.global_position - me.global_position, dmg, float(atk.get("speed", 260.0)), rng + 40.0, me,
		U.color_of(atk.get("color", []), Color(0.7, 0.5, 1.0)))
	U.world_parent(get_tree()).add_child(proj)
	var vis2 := me.get_node_or_null("Visual")
	if vis2 and vis2.has_method("play_shoot"):
		vis2.call("play_shoot", t.global_position - me.global_position)
	return true

## Aura (elemental de fogo / mob de lava): queimadura nos inimigos do raio.
func _do_aura(me: Node2D, st: Node, aura: Dictionary) -> void:
	var dps := float(U.magic_damage(me, st, spell, float(aura.get("dps", 5)))) * 0.5
	var el := String(aura.get("element", "fire"))
	var ie: Script = load("res://scripts/combat/item_effects.gd")
	for e in U.enemies_near(get_tree(), me.global_position, float(aura.get("radius", 64.0))):
		ie.call("apply_burn", e, el, dps, 2.0)

## Fim da forma: visual volta. Os mods do Stats expiram sozinhos com a
## mesma duração; se a forma acabar antes (morte, `end()` direto), um buff
## com os valores negados pelo tempo que faltava anula o resto (API pública
## do Stats, sem mexer na lista interna).
func end() -> void:
	if is_queued_for_deletion():
		return
	var st := get_parent().get_node_or_null("Stats") if get_parent() else null
	var mods: Dictionary = form.get("mods", {})
	if st and mods_left > 0.05 and not mods.is_empty():
		var neg := {}
		for k in mods.keys():
			neg[k] = -float(mods[k])
		st.call("add_timed_modifier", neg, mods_left)
	time_left = 0.0
	mods_left = 0.0
	var vis := get_parent().get_node_or_null("Visual") if get_parent() else null
	if vis and vis.has_method("unmorph"):
		vis.call("unmorph")
	if get_parent() is Node2D:
		U.spawn_fx("transmute_burst", (get_parent() as Node2D).global_position)
	queue_free()
