extends RefCounted
class_name ItemEffects
## Efeitos de itens (v7, lendários). Tudo data-driven: o campo `effects` do
## item em data/items.json é uma lista de blocos:
##
##   {"type": "elemental", "element": "fire", "pct": 0.25}
##       +25% do dano do acerto como dano do elemento. Também pinta o golpe
##       melee (MeleeFX), o projétil e o número de dano com a cor do elemento.
##       v14: `"flat": 5` opcional = +5 de dano fixo do elemento por acerto
##       (Punhos do Trovão: fração do dano do Soco).
##   {"type": "on_hit", "kind": "burn", "element": "fire", "chance": 0.4, "dps": 5, "duration": 3}
##       queimadura/veneno (dano por segundo; ignora a defesa do alvo).
##   {"type": "on_hit", "kind": "slow", "chance": 0.5, "factor": 0.6, "duration": 2}
##       lentidão (usa `apply_slow` do inimigo).
##   {"type": "on_hit", "kind": "lifesteal", "pct": 0.06}
##       cura o atacante em 6% do dano causado.
##   {"type": "on_hit", "kind": "chain", "chance": 0.3, "jumps": 2, "pct": 0.5, "radius": 96}
##       corrente: salta para até `jumps` inimigos perto do alvo com `pct` do dano.
##   {"type": "on_hit", "kind": "crit", "chance": 0.06}
##       +6% de chance de crítico (vira o modificador `crit_chance`).
##   {"type": "passive", "mods": {"hp_regen": 1.0, "move_speed_pct": 0.1, ...}, "element": "holy"?}
##       modificadores do Stats enquanto equipado (mesmas chaves dos perks,
##       mais `damage_reduction_pct`). `element` opcional = só a cor do item.
##
## Elementos: fire, ice, lightning, poison, holy, shadow (ver ELEMENTS).
##
## Quem usa:
##  - player (golpe melee), Projectile (projétil do player) e SpellCaster
##    (magias de área) chamam `deal_hit(atacante, alvo, dano)` em vez de
##    `Stats.take_damage` direto;
##  - MeleeFX e Projectile pedem `attack_color(atacante)` para a cor;
##  - LegendaryRegistry recalcula `passive_mods` a cada troca de equipamento
##    e empurra para `Stats.set_equip_modifiers`.
## Nada aqui mexe no enemy.gd: queimadura é um nó filho (`ItemBurn`) no alvo.

const ELEMENTS := {
	"fire": {"name": "Fogo", "color": Color(1.0, 0.55, 0.15), "ui": "#c2410c", "hit": "hit_fire", "status": "burn_fire"},
	"ice": {"name": "Gelo", "color": Color(0.55, 0.92, 1.0), "ui": "#1f6f9a", "hit": "hit_ice", "status": "frost_slow"},
	"lightning": {"name": "Raio", "color": Color(0.72, 0.78, 1.0), "ui": "#3b4fc4", "hit": "hit_lightning", "status": "shock"},
	"poison": {"name": "Veneno", "color": Color(0.55, 0.95, 0.3), "ui": "#3f7a12", "hit": "hit_poison", "status": "burn_poison"},
	"holy": {"name": "Sagrado", "color": Color(1.0, 0.88, 0.5), "ui": "#9a6b00", "hit": "hit_holy", "status": ""},
	"shadow": {"name": "Sombra", "color": Color(0.72, 0.42, 1.0), "ui": "#5b2a8a", "hit": "hit_shadow", "status": "burn_shadow"},
	# v9 (T1): sangue = sangramento/roubo de vida (encantamento e Hemorragia).
	"blood": {"name": "Sangue", "color": Color(0.9, 0.12, 0.18), "ui": "#8a1020", "hit": "hit_blood", "status": "bleed"},
}
## v9 (T1): efeitos temporários/passivos das habilidades (encantamento de
## arma, sangramento/veneno de passivos) somados aos dos itens equipados.
const AbilityEffects := preload("res://scripts/abilities/ability_effects.gd")
const COLOR_PASSIVE := "#1f4f9a"
## Intervalo dos tiques de queimadura/veneno (s).
const BURN_TICK := 1.0
## Nomes legíveis dos modificadores passivos (tooltip).
const MOD_NAMES := {
	"hp_regen": "Regeneração de vida +%s/s",
	"mana_regen": "Regeneração de mana +%s/s",
	"stamina_regen": "Regeneração de vigor +%s/s",
	"move_speed_pct": "Velocidade +%s",
	"damage_reduction_pct": "Resistência a dano +%s",
	"max_hp": "Vida máxima +%s",
	"max_mana": "Mana máxima +%s",
	"max_stamina": "Vigor máximo +%s",
	"crit_chance": "Chance de crítico +%s",
	"melee_damage_pct": "Dano corpo a corpo +%s",
	"ranged_damage_pct": "Dano à distância +%s",
	"magic_damage_pct": "Dano mágico +%s",
	"defense": "Defesa +%s",
	"cost_reduction_pct": "Custo de magias -%s",
	"cooldown_reduction_pct": "Recarga de habilidades -%s",
	"punch_speed_pct": "Velocidade de soco +%s",
	"punch_damage_pct": "Dano de soco +%s",
}

## Testes: força todos os efeitos com `chance` a acontecerem (sem sorteio).
static var force_procs: bool = false

# --- Leitura ---------------------------------------------------------------------

## Todos os blocos de efeito dos itens equipados por `holder` (nó com filho
## `Equipment`, ex. o player). Vazio se não tiver Equipment.
static func equipped_effects(holder: Node) -> Array:
	var out: Array = []
	if holder == null or not is_instance_valid(holder):
		return out
	var eq := holder.get_node_or_null("Equipment")
	if eq == null:
		return out
	for slot in Equipment.SLOTS:
		var id := String(eq.get_item(slot))
		if not id.is_empty():
			out.append_array(ItemDB.get_effects(id))
	out.append_array(AbilityEffects.extra_effects(holder))
	return out

## Soma dos `pct` elementais e o elemento dominante (maior pct).
## v14: `flat` = soma dos danos fixos (`flat`) dos blocos elementais.
static func elemental(effects: Array) -> Dictionary:
	var total := 0.0
	var flat := 0
	var best := ""
	var best_pct := -1.0
	for e in effects:
		if e is Dictionary and String(e.get("type", "")) == "elemental":
			var pct := float(e.get("pct", 0.0))
			total += pct
			flat += int(e.get("flat", 0))
			if pct > best_pct:
				best_pct = pct
				best = String(e.get("element", ""))
	return {"pct": total, "element": best, "flat": flat}

## Elemento do item (o `elemental`, ou o `element` de um bloco passivo).
## "" = sem elemento.
static func item_element(item_id: String) -> String:
	var effects := ItemDB.get_effects(item_id)
	var el := String(elemental(effects)["element"])
	if not el.is_empty():
		return el
	for e in effects:
		if e is Dictionary and e.has("element"):
			return String(e["element"])
	return ""

static func element_color(element: String) -> Color:
	return ELEMENTS.get(element, {}).get("color", Color(0, 0, 0, 0))

## Cor do golpe/projétil do atacante (elemento dominante dos equipados).
## Alfa 0 = sem elemento (o chamador mantém a cor padrão).
static func attack_color(holder: Node) -> Color:
	var el := String(elemental(equipped_effects(holder))["element"])
	return element_color(el) if ELEMENTS.has(el) else Color(0, 0, 0, 0)

## Modificadores passivos somados dos equipados (+ `crit` dos on_hit).
static func passive_mods_of(effects: Array) -> Dictionary:
	var mods := {}
	for e in effects:
		if not (e is Dictionary):
			continue
		match String(e.get("type", "")):
			"passive":
				var m: Dictionary = e.get("mods", {})
				for k in m:
					mods[k] = float(mods.get(k, 0.0)) + float(m[k])
			"on_hit":
				if String(e.get("kind", "")) == "crit":
					mods["crit_chance"] = float(mods.get("crit_chance", 0.0)) + float(e.get("chance", 0.0))
	return mods

## v11: soma também os `mods` dos tipos equipados (peso da arma/escudo
## pesado = `move_speed_pct` negativo, bloqueio) — Equipment.type_mods.
static func passive_mods(holder: Node) -> Dictionary:
	var mods := passive_mods_of(equipped_effects(holder))
	var eq := holder.get_node_or_null("Equipment") as Equipment if holder != null and is_instance_valid(holder) else null
	if eq:
		var tm := eq.type_mods()
		for k in tm:
			mods[k] = float(mods.get(k, 0.0)) + float(tm[k])
	return mods

# --- Combate -----------------------------------------------------------------------

## Aplica um acerto do `attacker` no `target` com os efeitos dos itens
## equipados: dano elemental extra, cor do número/faísca, queimadura,
## lentidão, roubo de vida e corrente. Sem efeitos = `take_damage` normal.
## Devolve o dano efetivamente tirado do alvo.
static func deal_hit(attacker: Node, target: Node, damage: int) -> int:
	var tstats := target.get_node_or_null("Stats") as Stats if is_instance_valid(target) else null
	if tstats == null or tstats.is_dead:
		return 0
	var src: Node = attacker if is_instance_valid(attacker) else null
	var effects := equipped_effects(src)
	var el := elemental(effects)
	var element := String(el["element"])
	var total := damage + int(round(damage * float(el["pct"]))) + int(el["flat"])
	if not element.is_empty():
		VFX.mark_hit_element(target, element)
	var before := tstats.hp
	tstats.take_damage(total, src)
	var dealt := before - tstats.hp
	if effects.is_empty() or dealt <= 0:
		return dealt
	for e in effects:
		if not (e is Dictionary) or String(e.get("type", "")) != "on_hit":
			continue
		var kind := String(e.get("kind", ""))
		if kind == "crit":
			continue  # já entra como crit_chance (passivo)
		if e.has("chance") and not force_procs and randf() >= float(e["chance"]):
			continue
		# Alvo morto por este acerto: queimar/lentidão não têm o que fazer
		# (evita VFX de status num corpo); roubo de vida e corrente valem.
		if tstats.is_dead and (kind == "burn" or kind == "slow"):
			continue
		match kind:
			"burn":
				apply_burn(target, String(e.get("element", element if not element.is_empty() else "fire")),
					float(e.get("dps", 3)), float(e.get("duration", 3.0)))
			"slow":
				_apply_slow(target, float(e.get("factor", 0.7)), float(e.get("duration", 2.0)))
			"lifesteal":
				var heal := maxi(1, int(round(dealt * float(e.get("pct", 0.0)))))
				var ast := src.get_node_or_null("Stats") as Stats if src else null
				if ast and not ast.is_dead and ast.hp < ast.max_hp:
					ast.heal(heal)
					if src is Node2D:
						VFX.spawn("lifesteal", (src as Node2D).global_position, {"target": src})
			"chain":
				_chain(src, target, element if not element.is_empty() else "lightning", total,
					float(e.get("pct", 0.5)), int(e.get("jumps", 2)), float(e.get("radius", 96.0)))
	return dealt

static func _apply_slow(target: Node, factor: float, duration: float) -> void:
	if not target.has_method("apply_slow"):
		return
	target.apply_slow(factor, duration)
	if target is Node2D:
		VFX.spawn("frost_slow", (target as Node2D).global_position, {"target": target, "duration": duration})

## Queimadura/veneno no alvo (renova; fica o dps maior). Pausa com o jogo.
static func apply_burn(target: Node, element: String, dps: float, duration: float) -> void:
	if not is_instance_valid(target) or dps <= 0.0 or duration <= 0.0:
		return
	var node := target.get_node_or_null("ItemBurn") as Burn
	if node == null:
		node = Burn.new()
		node.name = "ItemBurn"
		target.add_child(node)
	node.renew(element, dps, duration)
	var status := String(ELEMENTS.get(element, {}).get("status", ""))
	if target is Node2D and not status.is_empty():
		VFX.spawn(status, (target as Node2D).global_position, {"target": target, "duration": duration})

## Corrente: até `jumps` inimigos vivos mais perto do alvo (raio `radius`),
## cada um leva `pct` do dano (sem novos efeitos on_hit — não encadeia).
static func _chain(src: Node, from: Node, element: String, damage: int, pct: float, jumps: int, radius: float) -> void:
	if not (from is Node2D) or not from.is_inside_tree():
		return
	var origin := (from as Node2D).global_position
	var cands: Array = []
	for n in from.get_tree().get_nodes_in_group("enemy"):
		if n == from or not (n is Node2D) or not n.has_node("Stats"):
			continue
		if (n.get_node("Stats") as Stats).is_dead:
			continue
		var d := origin.distance_to((n as Node2D).global_position)
		if d <= radius:
			cands.append([d, n])
	cands.sort_custom(func(a, b): return a[0] < b[0])
	var prev := origin
	var amount := maxi(1, int(round(damage * pct)))
	for i in mini(jumps, cands.size()):
		var n: Node2D = cands[i][1]
		VFX.spawn("chain_bolt", prev, {"to": n.global_position, "color": element_color(element)})
		VFX.mark_hit_element(n, element)
		VFX.mark_hit_crit(n, false)
		(n.get_node("Stats") as Stats).take_damage(amount, src)
		prev = n.global_position

# --- Texto (tooltip) ---------------------------------------------------------------

## Linhas BBCode dos efeitos (cores escuras, legíveis no pergaminho).
static func describe_lines(effects: Array) -> Array[String]:
	var out: Array[String] = []
	for e in effects:
		if not (e is Dictionary):
			continue
		var el := String(e.get("element", ""))
		var info: Dictionary = ELEMENTS.get(el, {})
		var ui := String(info.get("ui", COLOR_PASSIVE))
		var el_name := String(info.get("name", el))
		match String(e.get("type", "")):
			"elemental":
				if float(e.get("pct", 0.0)) > 0.0 or int(e.get("flat", 0)) <= 0:
					out.append("[color=%s]◆ +%s de dano de %s[/color]" % [ui, _pct(e.get("pct", 0.0)), el_name.to_lower()])
				if int(e.get("flat", 0)) > 0:
					out.append("[color=%s]◆ +%d de dano de %s por acerto[/color]" % [ui, int(e["flat"]), el_name.to_lower()])
			"on_hit":
				var chance := ("%s de chance: " % _pct(e["chance"])) if e.has("chance") else ""
				match String(e.get("kind", "")):
					"burn":
						var verb := "envenena" if el == "poison" else ("corrói" if el == "shadow" else "queima")
						out.append("[color=%s]◆ %s%s o alvo (%d/s por %ss, ignora defesa)[/color]" % [
							ui, chance, verb if not chance.is_empty() else verb.capitalize(), int(e.get("dps", 0)), _num(e.get("duration", 0))])
					"slow":
						out.append("[color=%s]◆ %sdeixa o alvo lento (-%s por %ss)[/color]" % [
							String(ELEMENTS["ice"]["ui"]), chance, _pct(1.0 - float(e.get("factor", 1.0))), _num(e.get("duration", 0))])
					"lifesteal":
						out.append("[color=%s]◆ Rouba %s do dano como vida[/color]" % ["#9a1f2a", _pct(e.get("pct", 0.0))])
					"chain":
						out.append("[color=%s]◆ %scorrente salta para %d inimigos próximos (%s do dano)[/color]" % [
							String(ELEMENTS["lightning"]["ui"]), chance, int(e.get("jumps", 0)), _pct(e.get("pct", 0.0))])
					"crit":
						out.append("[color=%s]◆ Chance de crítico +%s[/color]" % [COLOR_PASSIVE, _pct(e.get("chance", 0.0))])
			"passive":
				var mods: Dictionary = e.get("mods", {})
				for k in mods:
					var v := float(mods[k])
					var txt := _pct(v) if String(k).ends_with("_pct") or k == "crit_chance" else _num(v)
					out.append("[color=%s]◆ %s[/color]" % [COLOR_PASSIVE, String(MOD_NAMES.get(k, k + " +%s")) % txt])
	return out

static func _pct(v) -> String:
	return _num(float(v) * 100.0) + "%"

static func _num(v) -> String:
	var f := float(v)
	return str(int(round(f))) if is_equal_approx(f, round(f)) else ("%.2f" % f).rstrip("0").replace(".", ",")

# --- Queimadura / veneno (nó filho do alvo) ---------------------------------------

class Burn extends Node:
	var element: String = "fire"
	var dps: float = 0.0
	var left: float = 0.0
	var _acc: float = 0.0

	func renew(p_element: String, p_dps: float, duration: float) -> void:
		element = p_element
		dps = maxf(dps, p_dps)
		left = maxf(left, duration)

	func _process(delta: float) -> void:
		var st := get_parent().get_node_or_null("Stats") as Stats
		if st == null or st.is_dead or left <= 0.0:
			queue_free()
			return
		left -= delta
		_acc += delta
		if _acc >= ItemEffects.BURN_TICK:
			_acc -= ItemEffects.BURN_TICK
			tick(st)

	## Um tique: dps × intervalo, compensando a defesa (DoT ignora armadura).
	func tick(st: Stats) -> void:
		var amount := maxi(1, int(round(dps * ItemEffects.BURN_TICK)))
		amount += int(floor(st.get_total_defense() * Stats.DEFENSE_REDUCTION_PER_POINT))
		VFX.mark_hit_element(get_parent(), element)
		VFX.mark_hit_crit(get_parent(), false)
		VFX.mark_hit_dot(get_parent())
		st.take_damage(amount, null)
