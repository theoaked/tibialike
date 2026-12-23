extends RefCounted
## (arcane_util.gd) Utilidades das habilidades mágicas da v9 (Agente T2): escala por skill,
## dano mágico, busca de alvos e onde colocar nós no mundo. Sem class_name
## de propósito: os scripts de habilidade fazem `preload` deste arquivo e
## ele usa autoloads (VFX, WorldManager) — `class_name` aqui quebraria
## checagens rodadas com `--script`.

## Multiplicador da skill (`Stats.skill_mult`, do Agente S). Sem a API ainda
## (ou sem skill), 1.0.
static func skill_mult(stats: Node, skill: String) -> float:
	if stats == null or skill.is_empty() or not stats.has_method("skill_mult"):
		return 1.0
	var v: Variant = stats.call("skill_mult", skill)
	return float(v) if (v is float or v is int) else 1.0

## Skill da magia (campo `skill`; padrão por trilha).
static func spell_skill(spell: Dictionary) -> String:
	return String(spell.get("skill", ""))

## Poder mágico do equipamento do conjurador (0 sem Equipment).
static func magic_power(caster: Node) -> int:
	var eq := caster.get_node_or_null("Equipment") if caster else null
	return int(eq.call("get_magic_power")) if eq and eq.has_method("get_magic_power") else 0

## Dano mágico de `base`: + poder mágico, skill/perks/crítico do Stats
## (`compute_damage`, trilha magic) e × multiplicador da skill da magia.
static func magic_damage(caster: Node, stats: Node, spell: Dictionary, base: float) -> int:
	var raw := int(round(base)) + magic_power(caster)
	var dmg: int = stats.compute_damage(raw, "magic") if stats and stats.has_method("compute_damage") else raw
	return maxi(1, int(round(dmg * skill_mult(stats, spell_skill(spell)))))

## Quantidade (cura/escudo etc.) escalada pela skill da magia + poder mágico × `gear`.
static func scaled_amount(caster: Node, stats: Node, spell: Dictionary, base: float, gear := 1.0) -> int:
	var v := base + magic_power(caster) * gear
	return maxi(1, int(round(v * skill_mult(stats, spell_skill(spell)))))

## Inimigos vivos (grupo "enemy") a até `radius` de `pos`, do mais perto ao mais longe.
static func enemies_near(tree: SceneTree, pos: Vector2, radius: float, exclude: Array = []) -> Array:
	var out: Array = []
	for e in tree.get_nodes_in_group("enemy"):
		if not (e is Node2D) or not is_instance_valid(e) or exclude.has(e):
			continue
		var st := e.get_node_or_null("Stats")
		if st == null or bool(st.get("is_dead")):
			continue
		var d := pos.distance_to((e as Node2D).global_position)
		if d <= radius:
			out.append([d, e])
	out.sort_custom(func(a, b): return a[0] < b[0])
	var nodes: Array = []
	for p in out:
		nodes.append(p[1])
	return nodes

## Alvo de habilidade de alvo único: mira travada (se no alcance) ou o
## inimigo vivo mais perto do ponto mirado (até `pick` px dele) dentro de
## `max_range` do conjurador. null se nenhum.
static func pick_target(caster: Node2D, target_point: Vector2, max_range: float, pick := 96.0) -> Node2D:
	if caster.has_method("get_locked_target"):
		var locked: Node2D = caster.call("get_locked_target")
		if locked != null and is_instance_valid(locked) and locked.is_in_group("enemy") \
				and caster.global_position.distance_to(locked.global_position) <= max_range + 16.0:
			return locked
	var best: Node2D = null
	var best_d := INF
	for e in enemies_near(caster.get_tree(), target_point, pick):
		var n := e as Node2D
		if caster.global_position.distance_to(n.global_position) > max_range + 16.0:
			continue
		var d := target_point.distance_to(n.global_position)
		if d < best_d:
			best = n
			best_d = d
	if best == null:
		# Nada perto da mira: o mais perto do conjurador no alcance.
		var near := enemies_near(caster.get_tree(), caster.global_position, max_range)
		if not near.is_empty():
			best = near[0]
	return best

## Nó onde entram aliados/portais/totens: o mapa atual (some junto na troca
## de mapa); sem mapa (cena de teste), a cena atual.
static func world_parent(tree: SceneTree) -> Node:
	var wm := tree.root.get_node_or_null("WorldManager")
	var m: Node = wm.call("get_current_map") if wm else null
	if m != null and m.is_inside_tree():
		return m
	return tree.current_scene if tree.current_scene else tree.root

## Devolve a mana (habilidade recusada depois do SpellCaster já ter cobrado).
static func refund(caster: Node, stats: Node, spell: Dictionary) -> void:
	var sc := caster.get_node_or_null("SpellCaster")
	var cost := float(spell.get("cost", 0))
	if sc and sc.has_method("effective_cost"):
		cost = float(sc.call("effective_cost", spell))
	if stats and String(spell.get("resource", "mana")) == "mana":
		stats.call("gain_mana", cost)
	elif stats:
		stats.call("gain_stamina", cost)

static func toast(msg: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var bus := tree.root.get_node_or_null("EventBus") if tree else null
	if bus:
		bus.toast_requested.emit(msg)

static func vfx() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("VFX") if tree else null

## VFX.spawn seguro (sem autoload = nada).
static func spawn_fx(id: String, pos: Vector2, params: Dictionary = {}) -> Node:
	var v := vfx()
	return v.call("spawn", id, pos, params) if v and not id.is_empty() else null

## Raio desenhado de `a` até `b` (efeito chain_bolt dos lendários).
static func bolt(a: Vector2, b: Vector2, color: Color) -> void:
	spawn_fx("chain_bolt", a, {"to": b, "color": color})

## Acerto mágico com cor de elemento (ItemEffects.deal_hit soma os efeitos
## dos itens do conjurador, igual às magias de área).
static func hit(caster: Node, target: Node, dmg: int, element := "") -> int:
	var v := vfx()
	if v and not element.is_empty():
		v.call("mark_hit_element", target, element)
	var ie: Script = load("res://scripts/combat/item_effects.gd")
	return int(ie.call("deal_hit", caster, target, dmg))

static func color_of(arr: Variant, fallback := Color.WHITE) -> Color:
	if arr is Array and (arr as Array).size() >= 3:
		var a: Array = arr
		return Color(float(a[0]), float(a[1]), float(a[2]), float(a[3]) if a.size() > 3 else 1.0)
	return fallback
