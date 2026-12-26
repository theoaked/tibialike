extends "res://tools/check_menu_v8.gd"
## Execute com -- --save-path=<pasta temporária>/

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	await _new_game("mage")
	var ps := _g("PerkSystem")
	var db := _g("SpellDB")
	var p := _player()
	var st := p.get_node("Stats")
	var eq := p.get_node("Equipment")
	var caster := p.get_node("SpellCaster")
	var tech: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/spells/specializations.json"))
	st.level = 40
	ps.reset_state()
	ps.points = 4000
	for id in ps.all_tree_ids():
		var nodes: Dictionary = ps.get_nodes(id)
		var bought := {}
		# Verifica os requisitos por camada. Simula os ranks sem reconstruir a
		# interface milhares de vezes. Compras reais são exercitadas abaixo.
		for gate in ps.get_gates(id):
			for pid in nodes:
				if int(ps.gate_for_row(id, int(nodes[pid].row)).row) != int(gate.row):
					continue
				if ps.can_buy(pid):
					ps.ranks[pid] = ps.max_rank(pid)
					bought[pid] = true
		_check(bought.size() == nodes.size(), "todos os ramos alcançáveis em " + id)
	ps.reset_state()
	ps.points = 60
	_check(ps.buy("path_prism_shards"), "ramo de gelo sem fogo")
	for n in 3:
		_check(ps.buy("path_prism_shards_tempo"), "Cadência de Estilhaços")
	var base: Dictionary = db.get_spell("prism_shards")
	var fire: Dictionary = db.get_spell("fire_bolt")
	_check(is_equal_approx(caster.ranked_spell("prism_shards").cooldown, base.cooldown * .55), "redução local de 45%")
	_check(is_equal_approx(caster.ranked_spell("fire_bolt").cooldown, fire.cooldown), "a outra magia não recebe a redução")
	eq.equip_direct("ring_hour")
	_check(is_equal_approx(caster.ranked_spell("prism_shards").cooldown, base.cooldown * .55 * .93), "anel e especialização multiplicam")
	var state: Dictionary = ps.serialize()
	ps.reset_state()
	ps.deserialize(state, 40)
	_check(ps.get_rank("path_prism_shards_tempo") == 3, "save preserva a especialização")
	st.mana = 100
	_check(is_equal_approx(caster._cast_spell("prism_shards"), base.cooldown * .55 * .93), "recarga do disparo real")
	ps.reset_state()
	eq.equip_direct("short_bow")
	var seals := 0
	var summons := 0
	for sid in tech:
		var key: String = ps.spell_perk(sid)
		_check(not key.is_empty(), "ativa na árvore " + sid)
		_check(ResourceLoader.exists("res://assets/sprites/spells/%s.png" % sid), "ícone " + sid)
		ps.ranks[key] = 5
		var spell: Dictionary = caster.ranked_spell(sid)
		st.mana = 500
		st.stamina = 500
		var cd: float = caster._cast_spell(sid)
		_check(cd > 0.0 and cd < float(tech[sid].cooldown), "conjuração e recarga " + sid)
		if spell.has("pulses"):
			seals += 1
			var parent: Node = load("res://scripts/abilities/arcane_util.gd").world_parent(self)
			var sigils := parent.get_children().filter(func(n): return n.get_script() == load("res://scripts/abilities/sigil.gd"))
			_check(not sigils.is_empty() and sigils.back().spell.name == spell.name, "selo no mapa " + sid)
			if not sigils.is_empty():
				var seal: Node = sigils.back()
				if sid == "oasis":
					st.hp = 1
					seal.global_position = p.global_position
					seal._pulse()
					_check(st.hp > 1, "cura do Oásis")
				elif sid == "ember_seal":
					var target := Node2D.new()
					var life: Node = load("res://scripts/combat/stats.gd").new()
					life.name = "Stats"
					target.add_child(life)
					parent.add_child(target)
					target.add_to_group("enemy")
					target.global_position = seal.global_position
					var hp: int = life.hp
					seal._pulse()
					_check(life.hp < hp, "dano de Brasas")
					target.remove_from_group("enemy")
					target.queue_free()
		if spell.has("summon"):
			summons += 1
			var allies: Array = load("res://scripts/abilities/summon.gd").allies_of(self, sid)
			_check(allies.size() == int(spell.summon.get("count", 1)), "aliados " + sid)
		await _wait(1)
	_check(seals == 8 and summons == 6, "oito selos e seis pactos")
	await _wait(58)
	_main.queue_free()
	await _wait(3)
	print("check_specializations: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)
