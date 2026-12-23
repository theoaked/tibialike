extends RefCounted
## Habilidade: GOLPE ARCANO (v9, Agente T2, mago de batalha). Magia
## `"type": "ability"`, `"script": "res://scripts/abilities/arcane_strike.gd"`,
## bloco `strike`:
##
##   "strike": {"damage": 20, "melee_scale": 0.5, "mana_per_hit": 4,
##              "element": "lightning"}
##
## Golpe corpo a corpo carregado de magia: acerta os 3 tiles da frente
## (`player.melee_cells`, igual ao golpe normal; sem o método, raio de 48 px)
## com dano = U.magic_damage(damage + `melee_scale` × ataque da arma) e
## devolve `mana_per_hit` de mana por inimigo atingido.

const U := preload("res://scripts/abilities/ability_util.gd")

static func cast(caster: Node, spell: Dictionary, stats: Node, dir: Vector2, _target: Vector2) -> void:
	var s: Dictionary = spell.get("strike", {})
	if not (caster is Node2D):
		return
	var me := caster as Node2D
	var eq := caster.get_node_or_null("Equipment")
	var weapon := float(eq.call("get_attack", "melee")) if eq and eq.has_method("get_attack") else 0.0
	var base := float(s.get("damage", 20.0)) + weapon * float(s.get("melee_scale", 0.5))
	var cells: Array = caster.call("melee_cells", dir) if caster.has_method("melee_cells") else []
	var fx := caster.get_node_or_null("MeleeFX")
	if fx and fx.has_method("play"):
		fx.call("play", dir)
	var vis := caster.get_node_or_null("Visual")
	if vis and vis.has_method("play_attack"):
		vis.call("play_attack", dir)
	var hits := 0
	for e in U.enemies_near(caster.get_tree(), me.global_position, 64.0):
		var ok := Grid.cell_of(e) in cells if not cells.is_empty() else me.global_position.distance_to((e as Node2D).global_position) <= 48.0
		if not ok:
			continue
		U.hit(caster, e, U.magic_damage(caster, stats, spell, base), String(s.get("element", "lightning")))
		hits += 1
	U.spawn_fx(String(s.get("fx", "arcane_slash")), me.global_position + dir.normalized() * 24.0, {"dir": dir})
	if hits > 0:
		stats.call("gain_mana", float(s.get("mana_per_hit", 4.0)) * hits)
