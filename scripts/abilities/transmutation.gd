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
## novo durante a forma é recusado (mana devolvida).
##
## v10 (pedido do usuário): a forma NÃO ataca sozinha. `attack` e `aura`
## continuam nos dados (o que o mob "herdaria"), mas viram bônus nos golpes
## do próprio jogador (`auto_to_mods`): mordida/golpe → dano corpo a corpo,
## disparo → dano à distância e mágico, aura → dano mágico e corpo a corpo.

const U := preload("res://scripts/abilities/arcane_util.gd")
const SELF_PATH := "res://scripts/abilities/transmutation.gd"

var form: Dictionary = {}
var spell: Dictionary = {}
var time_left := 0.0
## Tempo que falta nos mods do Stats (independente de `time_left`, para o
## `end()` antecipado anular exatamente o que sobrou).
var mods_left := 0.0
var mob_id := ""
## Segundos desde o início (desfazer só depois de MIN_TOGGLE_AGE, senão
## segurar o botão do ataque padrão transformaria e desfaria na sequência).
var age := 0.0
const MIN_TOGGLE_AGE := 0.4

static func cast(caster: Node, p_spell: Dictionary, stats: Node, _dir: Vector2, target: Vector2) -> void:
	var f: Dictionary = p_spell.get("form", {})
	if f.is_empty() or not (caster is Node2D):
		return
	# v10: a MESMA forma de novo desfaz (SpellCaster → `toggle_off`, sem
	# custo nem recarga); OUTRA forma substitui a atual.
	var current := active_on(caster)
	if current != null:
		if same_form(current, p_spell):
			U.refund(caster, stats, p_spell)
			return
		current.call("end", true)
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

## Usada pelo SpellCaster antes da recarga/custo: se `spell` é a forma
## ativa, desfaz e devolve true (o lançamento vira "destransformar").
static func toggle_off(caster: Node, spell: Dictionary) -> bool:
	var n := active_on(caster)
	if n == null or not same_form(n, spell) or float(n.get("age")) < MIN_TOGGLE_AGE:
		return false
	n.call("end")
	U.toast("Transformação desfeita.")
	return true

static func same_form(n: Node, spell: Dictionary) -> bool:
	return String((n.get("spell") as Dictionary).get("name", "")) == String(spell.get("name", "?"))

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
	f["mods"] = auto_to_mods(f)
	var mods: Dictionary = f["mods"]
	if not mods.is_empty():
		stats.call("add_timed_modifier", mods, time_left)
		mods_left = time_left
	var vis := get_parent().get_node_or_null("Visual")
	if vis and vis.has_method("morph"):
		vis.call("morph", mob_id, U.color_of(f.get("tint", []), Color.WHITE), float(f.get("scale", 1.0)))
	U.spawn_fx(String(f.get("fx", "transmute_burst")), (get_parent() as Node2D).global_position)
	var extra := String(f.get("passive_name", ""))
	U.toast("%s (%ds)%s" % [String(f.get("name", "Transmutação")), int(time_left), (" — " + extra) if not extra.is_empty() else ""])

## Mods da forma + o bônus que substitui o ataque/aura automáticos (ver topo).
## Força do ataque herdado: dano base 6..30 → +15%..+40%.
static func auto_to_mods(f: Dictionary) -> Dictionary:
	var mods: Dictionary = f.get("mods", {}).duplicate()
	var atk: Dictionary = f.get("attack", {})
	if not atk.is_empty():
		var pct := clampf(0.15 + (float(atk.get("damage", 10)) - 6.0) / 24.0 * 0.25, 0.15, 0.4)
		if String(atk.get("kind", "bite")) == "bite":
			_add(mods, "melee_damage_pct", pct)
		else:
			_add(mods, "ranged_damage_pct", pct)
			_add(mods, "magic_damage_pct", pct)
	var aura: Dictionary = f.get("aura", {})
	if not aura.is_empty():
		var apct := clampf(float(aura.get("dps", 5)) * 0.03, 0.1, 0.3)
		_add(mods, "magic_damage_pct", apct)
		_add(mods, "melee_damage_pct", apct)
	return mods

static func _add(mods: Dictionary, key: String, v: float) -> void:
	mods[key] = float(mods.get(key, 0.0)) + v

func _process(delta: float) -> void:
	time_left -= delta
	mods_left -= delta
	age += delta
	if time_left <= 0.0:
		end()
		return
	var me := get_parent() as Node2D
	var st := me.get_node_or_null("Stats") if me else null
	if st == null or bool(st.get("is_dead")):
		end()
		return

## Fim da forma: visual volta. Os mods do Stats expiram sozinhos com a
## mesma duração; se a forma acabar antes (morte, `end()` direto), um buff
## com os valores negados pelo tempo que faltava anula o resto (API pública
## do Stats, sem mexer na lista interna).
## `swapping` = outra forma vai entrar logo em seguida (sem desfazer o
## visual nem o clarão, que a forma nova refaz).
func end(swapping: bool = false) -> void:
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
	if vis and vis.has_method("unmorph") and not swapping:
		vis.call("unmorph")
	if get_parent() is Node2D and not swapping:
		U.spawn_fx("transmute_burst", (get_parent() as Node2D).global_position)
	# Sai do nome "Transmutation" já: a forma nova (mesmo frame) usa o nome.
	name = "TransmutationOld"
	queue_free()
