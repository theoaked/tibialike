extends SceneTree
## Checagem headless dos controles da v8 (Agente K):
##  - K1 ataque padrão: padrão por classe (Golpe / Flecha Simples / Faísca do
##    Vento), slot dourado na barra, AttackPicker troca, save/load guarda,
##    save antigo (sem `primary`) = padrão da classe, opção inválida recusada;
##  - Faísca do Vento: dispara projétil curto e rápido, custo 0, dano baixo,
##    cooldown, não alcança longe; Flecha Simples gasta pouco vigor; Golpe
##    gasta vigor e acerta o tile vizinho;
##  - K2 travar mira: Tab (mouse) trava no mais perto da mira, de novo troca,
##    sem mais alvos solta; L3 (gamepad) trava na direção do analógico/
##    movimento; ataque padrão e magia vão no alvo travado com o mouse
##    apontando pro outro lado; solta ao morrer, ao ficar longe e ao sair da
##    tela; marcador no alvo + placa com indicador; Tab não rouba o foco da UI;
##  - input map: `target_lock` = Tab + L3, sem conflito com outras ações.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_controls_v8.gd -- --save-path=<tmp>/
##
## Recusa rodar no save padrão. Sai com código 1 se algo falhar.

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 200000:
		printerr("check_controls_v8: tempo esgotado")
		quit(1)
	if not _started:
		_started = true
		_run.call_deferred()
	return false

func _g(n: String) -> Node:
	return root.get_node("/root/" + n)

func _check(cond: bool, msg: String) -> void:
	if cond:
		_oks += 1
		print("  ok: ", msg)
	else:
		_fails.append(msg)
		printerr("FALHOU: ", msg)

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _wait_s(t: float) -> void:
	await create_timer(t, true).timeout

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_controls_v8: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	_check_input_map()
	await _check_class_defaults()
	await _check_picker_and_save()
	await _check_basic_attacks()
	await _check_target_lock()
	_g("SaveSystem").delete_save()
	if is_instance_valid(_main):
		_main.queue_free()
	await _wait(3)
	print("check_controls_v8: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

# --- util ------------------------------------------------------------------------

func _new_game(cls: String) -> void:
	if is_instance_valid(_main):
		_main.queue_free()
		await _wait(3)
	_g("SaveSystem").delete_save()
	_g("GameState").player_class = ""
	paused = false
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	await _wait(4)
	for c in _main.get_children():
		if c.has_signal("class_chosen"):
			c._on_chosen(cls)
	await _wait(3)
	_unpause()

func _unpause() -> void:
	var lu: Node = _main.get_node_or_null("PerkLevelUpPanel") if is_instance_valid(_main) else null
	if lu and lu.has_method("close"):
		if "_pending" in lu:
			lu._pending = false
		lu.close()
	paused = false

func _player() -> Node2D:
	return get_first_node_in_group("player") as Node2D

func _caster() -> Node:
	return _player().get_node("SpellCaster")

func _map() -> Node2D:
	return _g("WorldManager").get_current_map()

func _tp(p: Node2D, pos: Vector2) -> void:
	var gm = p.get("_mover")
	if gm:
		gm.teleport(pos)
	else:
		p.global_position = pos

## Vai pra estrada fora da cidade (overworld) e limpa mobs por perto.
func _go_clear_spot() -> void:
	_g("WorldManager").load_map_now("overworld")
	await _wait(8)
	_unpause()
	var p := _player()
	_tp(p, Vector2(12 * 32 + 16, 32 * 42 + 16))
	await _wait(2)
	for e in get_nodes_in_group("enemy"):
		if e.global_position.distance_to(p.global_position) < 700:
			e.queue_free()
	await _wait(3)

## Rato parado (sem IA) com muito HP, a `offset` px do player.
func _dummy(offset: Vector2, hp: int = 100000) -> Node2D:
	var p := _player()
	var e: Node2D = (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate()
	e.set("enemy_id", "rat")
	e.position = _map().to_local(p.global_position + offset)
	_map().add_child(e)
	await _wait(2)
	e.set_physics_process(false)
	var s: Node = e.get_node("Stats")
	s.max_hp = hp
	s.hp = hp
	s.defense = 0
	return e

func _projectiles() -> Array:
	return get_nodes_in_group("projectile")

func _clear_projectiles() -> void:
	for pr in _projectiles():
		pr.queue_free()

func _hp(e: Node) -> int:
	return int(e.get_node("Stats").hp)

## Move o mouse (evento real na viewport) para o ponto de MUNDO `world`.
func _mouse_to(world: Vector2) -> void:
	# mundo -> viewport (câmera) -> janela (stretch); push_input desfaz o stretch.
	var screen: Vector2 = root.get_final_transform() * (root.get_canvas_transform() * world)
	var ev := InputEventMouseMotion.new()
	ev.position = screen
	ev.global_position = screen
	ev.relative = Vector2(8, 8)
	root.push_input(ev)

func _press_key(key: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = true
	root.push_input(ev)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	root.push_input(up)

func _press_joy(button: JoyButton) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = true
	ev.device = 0
	root.push_input(ev)
	var up := ev.duplicate() as InputEventJoypadButton
	up.pressed = false
	root.push_input(up)

func _hold_attack(seconds: float) -> void:
	Input.action_press("attack")
	await _wait_s(seconds)
	Input.action_release("attack")

# --- 0. input map ---------------------------------------------------------------

func _check_input_map() -> void:
	print("=== input map")
	_check(InputMap.has_action("target_lock"), "ação target_lock existe")
	var has_tab := false
	var has_l3 := false
	for e in InputMap.action_get_events("target_lock"):
		if e is InputEventKey and (e as InputEventKey).physical_keycode == KEY_TAB:
			has_tab = true
		if e is InputEventJoypadButton and (e as InputEventJoypadButton).button_index == JOY_BUTTON_LEFT_STICK:
			has_l3 = true
	_check(has_tab, "target_lock na tecla Tab")
	_check(has_l3, "target_lock no L3")
	# Nenhuma tecla/botão em 2 ações de jogo (ui_* são da navegação de UI).
	var seen := {}
	var dup: Array[String] = []
	for action in InputMap.get_actions():
		var a := String(action)
		# ui_* e menu_tab_* só valem com UI aberta (jogo pausado): podem repetir teclas de jogo.
		if a.begins_with("ui_") or a.begins_with("menu_tab_"):
			continue
		for e in InputMap.action_get_events(action):
			var key := ""
			if e is InputEventKey:
				var k := e as InputEventKey
				key = "key:%d" % (k.physical_keycode if k.physical_keycode != 0 else k.keycode)
			elif e is InputEventJoypadButton:
				key = "joy:%d" % (e as InputEventJoypadButton).button_index
			elif e is InputEventMouseButton:
				key = "mouse:%d" % (e as InputEventMouseButton).button_index
			elif e is InputEventJoypadMotion:
				var m := e as InputEventJoypadMotion
				key = "axis:%d:%d" % [m.axis, signi(int(m.axis_value))]
			if key.is_empty():
				continue
			if seen.has(key) and seen[key] != a:
				dup.append("%s em %s e %s" % [key, seen[key], a])
			seen[key] = a
	# interact (E / A) e ui_accept dividem o A de propósito; aqui só ações de jogo.
	_check(dup.is_empty(), "sem tecla/botão repetido entre ações de jogo %s" % [dup])
	_check(InputMap.has_action("toggle_minimap"), "toggle_minimap continua existindo")

# --- 1. padrão por classe -------------------------------------------------------

func _check_class_defaults() -> void:
	print("=== ataque padrão por classe")
	# v14: o paladino virou martelo + escudo (Golpe); o arco é do arqueiro.
	var want := {"knight": "melee_strike", "archer": "arrow_basic", "paladin": "melee_strike", "mage": "wind_spark"}
	for cls in want:
		await _new_game(cls)
		var c := _caster()
		_check(c.get_primary() == want[cls], "%s: ataque padrão = %s (%s)" % [cls, want[cls], c.get_primary()])
		var opts: Array = c.primary_options()
		_check(opts.has(want[cls]) and opts.has("melee_strike"), "%s: opções têm o básico e o Golpe %s" % [cls, opts])
		var bar: Node = _main.get_node("HUD/Root/SpellBar")
		var slot: Node = bar.get_node_or_null("PrimarySlot")
		_check(slot != null and bar.get_child(0) == slot, "%s: slot do ataque padrão é o 1º da barra" % cls)
		if slot:
			# v10: slot compacto — o nome fica no tooltip.
			var tip := String((slot as Control).tooltip_text)
			var nm := String(_g("SpellDB").get_spell(want[cls]).get("name"))
			_check(tip.contains(nm), "%s: slot mostra '%s' (%s)" % [cls, nm, tip.replace("\n", " | ")])
		var tex: Texture2D = load("res://scripts/globals/sprite_lookup.gd").for_spell(want[cls])
		_check(tex != null and tex.get_size() == Vector2(32, 32), "%s: ícone 32x32 do ataque padrão" % cls)

# --- 2. picker + save -----------------------------------------------------------

func _check_picker_and_save() -> void:
	print("=== trocar ataque padrão + save/load + save antigo")
	await _new_game("mage")
	var c := _caster()
	_check(not c.set_primary("fire_bolt"), "magia não conhecida é recusada")
	# v9: sem classe — qualquer ataque básico é aceito por qualquer personagem.
	# v12: a Flecha Simples exige arco na mão (sem arco ela nem aparece).
	_check(not c.set_primary("arrow_basic"), "v12: Flecha Simples recusada sem arco")
	_player().get_node("Equipment").equip_direct("short_bow")
	_check(c.set_primary("arrow_basic"), "v9: básico de qualquer estilo é aceito (Flecha Simples no mago com arco)")
	var picker: Node = get_first_node_in_group("attack_picker")
	_check(picker != null, "AttackPicker existe")
	if picker:
		picker.open_picker()
		await _wait(2)
		_check(picker.visible and paused, "picker abre e pausa")
		var btn: Button = null
		var count := 0
		for b in picker.find_children("*", "Button", true, false):
			if (b as Button).has_meta("spell_id"):
				count += 1
				if String(b.get_meta("spell_id")) == "magic_bolt":
					btn = b
		_check(count == c.primary_options().size(), "picker lista %d opções" % count)
		_check(btn != null, "picker tem Magic Bolt")
		if btn:
			btn.pressed.emit()
			await _wait(2)
		_check(c.get_primary() == "magic_bolt", "picker trocou pra Magic Bolt")
		_check(not picker.visible and not paused, "picker fecha e despausa")
	# Barra mostra o novo ataque.
	var slot: Node = _main.get_node("HUD/Root/SpellBar").get_node_or_null("PrimarySlot")
	var txt := String((slot as Control).tooltip_text) if slot else ""
	_check(txt.contains("Projétil Mágico"), "barra atualizou o slot do ataque (%s)" % txt.replace("\n", " | "))
	# Ataque padrão = magia da barra: dividem o cooldown.
	_check(c.cast_primary(), "ataque padrão (Magic Bolt) dispara")
	_check(c.get_cooldown(0) > 0.0 and not c.cast(0), "cooldown dividido com o slot 1 da barra")
	# Save/load.
	var ss: Node = _g("SaveSystem")
	_check(ss.save_game(), "save ok")
	c.set_primary("melee_strike")
	_check(ss.load_game(), "load ok")
	await _wait(2)
	_check(_caster().get_primary() == "magic_bolt", "load restaurou Magic Bolt (%s)" % _caster().get_primary())
	# Save antigo: sem `primary`.
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ss.save_path))
	_check(data.get("player", {}).get("spells", {}).get("primary", "") == "magic_bolt", "save tem player.spells.primary")
	data["player"]["spells"].erase("primary")
	var f := FileAccess.open(ss.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	_check(ss.load_game(), "save antigo carrega")
	await _wait(2)
	_check(_caster().get_primary() == "wind_spark", "save antigo = padrão da classe (%s)" % _caster().get_primary())

# --- 3. ataques básicos ---------------------------------------------------------

func _check_basic_attacks() -> void:
	print("=== Faísca do Vento / Flecha Simples / Golpe")
	await _new_game("mage")
	await _go_clear_spot()
	var p := _player()
	var c := _caster()
	var st: Node = p.get_node("Stats")
	var spell: Dictionary = _g("SpellDB").get_spell("wind_spark")
	_check(int(spell.get("cost", 99)) == 0, "Faísca do Vento custa 0 de mana")
	_check(float(spell.get("speed", 0)) > float(_g("SpellDB").get_spell("magic_bolt").get("speed", 0)), "Faísca é mais rápida que o Magic Bolt")
	_check(float(spell.get("range", 999)) < float(_g("SpellDB").get_spell("magic_bolt").get("range", 0)), "Faísca tem alcance curto")
	_check(_g("VFX").has_effect("wind_spark_cast") and _g("VFX").has_effect("wind_spark_trail") and _g("VFX").has_effect("wind_spark_impact"), "VFX da Faísca existem")
	var near := await _dummy(Vector2(96, 0))
	_clear_projectiles()
	await _wait(1)
	st.mana = 0.0
	var hp0 := _hp(near)
	p.cycle_target_lock()
	_check(p.get_locked_target() == near, "trava no rato perto")
	p._primary_attack()
	var mana_after: float = st.mana
	await _wait(1)
	var projs := _projectiles()
	_check(projs.size() == 1, "Faísca disparou 1 projétil sem mana (%d)" % projs.size())
	var dmg := int(projs[0].damage) if projs.size() > 0 else 0
	_check(dmg > 0 and dmg <= 20, "dano baixo da Faísca (%d)" % dmg)
	_check(not c.cast_primary(), "Faísca em cooldown logo depois")
	await _wait_s(0.5)
	_check(_hp(near) < hp0, "Faísca acertou o rato (%d -> %d)" % [hp0, _hp(near)])
	_check(mana_after >= 0.0 and mana_after < 0.5, "mana não foi gasta (%.2f)" % mana_after)
	p.release_target_lock()
	near.queue_free()
	# Longe: 9 tiles — não alcança.
	var far := await _dummy(Vector2(288, 0))
	var hpf := _hp(far)
	p.cycle_target_lock()
	await _wait_s(0.5)
	p._primary_attack()
	await _wait_s(0.8)
	_check(_hp(far) == hpf, "Faísca não alcança 9 tiles")
	p.release_target_lock()
	far.queue_free()
	await _wait(2)
	# Arqueiro (v14: o paladino não usa mais arco): Flecha Simples gasta pouco vigor.
	await _new_game("archer")
	await _go_clear_spot()
	p = _player()
	st = p.get_node("Stats")
	var tgt := await _dummy(Vector2(96, 0))
	p.cycle_target_lock()
	var sta0: float = st.stamina
	var hpt := _hp(tgt)
	p._primary_attack()
	var spent: float = sta0 - float(st.stamina)
	await _wait_s(0.5)
	_check(spent > 0.0 and spent <= 6.0, "Flecha Simples gasta pouco vigor (%.1f)" % spent)
	_check(_hp(tgt) < hpt, "Flecha Simples acerta o alvo travado")
	p.release_target_lock()
	tgt.queue_free()
	# Cavaleiro: Golpe.
	await _new_game("knight")
	await _go_clear_spot()
	p = _player()
	st = p.get_node("Stats")
	var adj := await _dummy(Vector2(32, 0))
	p.cycle_target_lock()
	var hpa := _hp(adj)
	sta0 = st.stamina
	p._attack_cd = 0.0
	p._primary_attack()
	await _wait(2)
	_check(_hp(adj) < hpa, "Golpe acerta o tile vizinho")
	_check(float(st.stamina) < sta0, "Golpe gasta vigor")
	p.release_target_lock()
	adj.queue_free()
	await _wait(2)

# --- 4. travar mira -------------------------------------------------------------

func _check_target_lock() -> void:
	print("=== travar mira")
	await _new_game("mage")
	await _go_clear_spot()
	var p := _player()
	var c := _caster()
	var st: Node = p.get_node("Stats")
	st.mana = st.max_mana
	await _wait(2)
	var a := await _dummy(Vector2(96, 0))
	var b := await _dummy(Vector2(-96, 0))
	var out_of_range := await _dummy(Vector2(0, 160)) # na tela, mas 5 tiles: dentro do alcance
	await _wait(2)
	# --- mouse + Tab
	_mouse_to(a.global_position + Vector2(10, 4))
	await _wait(2)
	_press_key(KEY_TAB)
	await _wait(2)
	_check(p.get_locked_target() == a, "Tab trava no mais perto do mouse (direita)")
	_check(root.gui_get_focus_owner() == null, "Tab não deu foco a nenhum Control")
	_check(a.has_node("TargetLockMarker"), "marcador no alvo travado")
	_check(a.is_in_group("target_locked"), "alvo no grupo target_locked")
	var plate: Node = _main.get_node("HUD").nameplates.get_plate(a)
	_check(plate != null and plate.is_locked(), "placa do alvo mostra a trava")
	_check(plate != null and plate.visible, "placa do alvo travado visível")
	_check(not p.is_aiming_with_mouse(), "mira travada não segue o mouse")
	# Mouse vai pro outro lado; ataque padrão e magia continuam no alvo.
	_mouse_to(b.global_position + Vector2(-20, 0))
	await _wait(2)
	var dir: Vector2 = p.get_aim_direction()
	_check(dir.dot((a.global_position - p.global_position).normalized()) > 0.99, "direção da mira = alvo travado (mouse do outro lado)")
	var hpa := _hp(a)
	var hpb := _hp(b)
	await _hold_attack(0.3)
	await _wait_s(0.4)
	_check(_hp(a) < hpa, "ataque padrão (segurar clique) acertou o alvo travado")
	_check(_hp(b) == hpb, "ataque padrão não foi pro lado do mouse")
	hpa = _hp(a)
	_check(c.cast(0), "magia do slot 1 lançada")
	await _wait_s(0.5)
	_check(_hp(a) < hpa, "magia (Magic Bolt) foi no alvo travado")
	_check(p.get_aim_point(500.0).distance_to(a.global_position) < 1.0, "get_aim_point = alvo (magias at_aim)")
	# Tab de novo troca (o mais perto do mouse entre os não visitados = b).
	_press_key(KEY_TAB)
	await _wait(2)
	var lk: Node2D = p.get_locked_target()
	_check(lk == b, "Tab de novo troca de alvo (%s; mouse %s, b %s, src %d)" % [lk.global_position - p.global_position if lk else "nada", p.mouse_world_position() - p.global_position, b.global_position - p.global_position, p._aim_source])
	_check(not a.has_node("TargetLockMarker") or a.get_node("TargetLockMarker").is_queued_for_deletion(), "marcador saiu do alvo antigo")
	_press_key(KEY_TAB)
	await _wait(2)
	_check(p.get_locked_target() == out_of_range, "terceiro alvo")
	_press_key(KEY_TAB)
	await _wait(2)
	_check(p.get_locked_target() == null, "sem mais alvos, Tab solta a mira")
	# --- gamepad: L3 + direção do movimento (esquerda) + RT
	p._stick_time = -1000.0
	p._last_move_dir = Vector2.LEFT
	_press_joy(JOY_BUTTON_LEFT_STICK)
	await _wait(2)
	_check(p._aim_source == p.AimSource.PAD, "L3 passa a mira pro gamepad")
	_check(p.get_locked_target() == b, "L3 trava no alvo à frente (esquerda)")
	hpb = _hp(b)
	hpa = _hp(a)
	await _wait_s(0.5)
	await _hold_attack(0.3)
	await _wait_s(0.4)
	_check(_hp(b) < hpb, "RT (ataque padrão) acertou o alvo travado pelo gamepad")
	_check(_hp(a) == hpa, "RT não foi pro outro lado")
	var xh: Node = _main.get_node_or_null("HUD/Root/Crosshair")
	if xh:
		await _wait(1)
		var want: Vector2 = b.get_global_transform_with_canvas().origin
		_check(xh.global_position.distance_to(want) < 12.0, "crosshair em cima do alvo travado")
	# --- solta ao morrer
	b.get_node("Stats").take_damage(10000000, p)
	await _wait(3)
	_check(p.get_locked_target() == null, "alvo morreu: mira solta")
	# --- solta longe (fora do alcance)
	p.cycle_target_lock()
	_check(p.get_locked_target() != null, "trava de novo")
	var t: Node2D = p.get_locked_target()
	t.global_position = p.global_position + Vector2(0, 600)
	await _wait(3)
	_check(p.get_locked_target() == null, "alvo longe: mira solta")
	# --- solta fora da tela (ainda dentro do alcance de quebra)
	_tp(p, p.global_position) # garante grid sincronizado
	p.cycle_target_lock()
	t = p.get_locked_target()
	_check(t != null, "trava pra testar a tela")
	if t:
		var vis: Rect2 = root.get_visible_rect()
		var half_w: float = vis.size.x / 2.0 / 2.0 # zoom 2x
		t.global_position = p.global_position + Vector2(half_w + 40.0, 0)
		_check(p.global_position.distance_to(t.global_position) < p.LOCK_BREAK_RANGE, "alvo ainda dentro do alcance")
		await _wait(3)
		_check(p.get_locked_target() == null, "alvo saiu da tela: mira solta")
	# Fora do alcance de travar não trava.
	for e in get_nodes_in_group("enemy"):
		e.queue_free()
	await _wait(2)
	var lonely := await _dummy(Vector2(0, 0))
	lonely.global_position = p.global_position + Vector2(0, 200) # fora da tela (meia altura = 180), dentro do alcance
	await _wait(1)
	_check(p.cycle_target_lock() == null, "não trava em inimigo fora da tela")
	await _wait(2)
