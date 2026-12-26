extends "res://tools/check_footsteps.gd"
## Godot --headless --path . --script res://tools/check_druid_forms.gd -- --save-path=<pasta temporária>/

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	await _new_game("mage")
	_steps = load("res://scripts/audio/player_footsteps.gd")
	_fx = _g("GameAudio")
	_fx.playback_enabled = true
	var p := _player()
	var vis := p.get_node("Visual")
	var stats := p.get_node("Stats")
	var caster := p.get_node("SpellCaster")
	var perks := _g("PerkSystem")
	var patterns := {
		"spider_form":"scuttle", "boar_form":"paws", "jackal_form":"paws", "frost_slime_form":"ooze",
		"scorpion_form":"scuttle", "treant_form":"stomp", "hellhound_form":"paws",
		"wraith_form":"silent", "elder_root_form":"stomp", "wyrm_form":"wings",
	}
	var seen := {}
	for id in patterns:
		var key: String = perks.spell_perk(id)
		_check(not key.is_empty(), "forma na árvore " + id)
		var spell: Dictionary = _g("SpellDB").get_spell(id)
		perks.ranks[key] = 5
		var ranked: Dictionary = caster.ranked_spell(id)
		_check(ranked.form.duration > spell.form.duration, "duração escalada " + id)
		var before := {}
		for mod in spell.form.mods:
			before[mod] = stats.get_mod(mod)
			if spell.form.mods[mod] > 0:
				_check(ranked.form.mods[mod] > spell.form.mods[mod], "mod escalado " + id + "/" + mod)
		stats.mana = 500
		_check(caster._cast_spell(id) > 0, "conjuração " + id)
		_check(vis.is_morphed() and vis.morph_mob() == spell.form.mob, "corpo de " + id)
		for mod in ranked.form.mods:
			_check(is_equal_approx(float(stats.get_mod(mod)) - before[mod], ranked.form.mods[mod]), "bônus " + mod)
		var part: String = vis._layers[0].part
		_check(not seen.has(part) and vis._layers.size() == 1, "arte distinta sem armas " + id)
		seen[part] = true
		_check(ResourceLoader.exists("res://assets/sprites/spells/%s.png" % id), "ícone " + id)
		vis._tick_lpc(2.0)
		_cycle(vis, Vector2.RIGHT, "gait_" + patterns[id])
		p.get_node("Transmutation").end()
		for mod in ranked.form.mods:
			_check(is_equal_approx(float(stats.get_mod(mod)), before[mod]), "remoção " + mod)
		perks.ranks.erase(key)
		await _wait(1)
	stats.mana = 500
	var normal_scale: Vector2 = vis.scale
	caster._cast_spell("raven_form")
	_check(vis.morph_mob() == "druid_raven" and vis._layers[0].part == "druid_raven", "corvo com arte própria")
	var raven: Image = vis._layers[0].tex.get_image()
	for col in 9:
		var dy: int = [0,1,0,-2,-1,1,0,-2,-1][col]
		for y in range(-2, 3):
			_check(raven.get_pixel(56*col + 28, 112+26+dy+y).a > .9, "bico opaco no quadro " + str(col))
	_check(vis.scale.is_equal_approx(normal_scale * 0.65), "escala do corvo")
	vis.set_motion(Vector2.ZERO)
	vis._tick_lpc(2.0)
	_fx._last.clear()
	var frames := {}
	for i in 16:
		vis._tick_lpc(0.1)
		frames[vis._frame] = true
	_check(frames.size() == 8 and not frames.has(0), "corvo bate as asas parado")
	_check(_fx._last.is_empty(), "corvo parado sem sons de deslocamento")
	p.get_node("Transmutation").end()
	vis._tick_lpc(0.1)
	_check(vis.scale.is_equal_approx(normal_scale) and vis._frame == 0, "restaura tamanho e repouso")
	_fx.stop_all()
	_main.queue_free()
	for i in 28:
		OS.delay_msec(5)
		await process_frame
	print("check_druid_forms: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)
