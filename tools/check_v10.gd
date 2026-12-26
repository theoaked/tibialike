extends SceneTree
## Checagem da v10 (ajustes pedidos depois da rodada noturna):
##  - transformação: lançar a mesma forma de novo desfaz (sem custo, mesmo
##    em recarga); outra forma substitui a atual;
##  - dash e rolamento: andam na direção do MOVIMENTO, param em parede, o
##    rolamento deixa invencível só enquanto dura; nós novos na árvore;
##  - inimigos perseguem mais longe (CHASE_MULT / LEASH_MULT);
##  - aba Talentos: blocos quadrados com a tecla de cada slot (InputHints).
##
## Uso (nunca no save real):
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_v10.gd -- --save-path=<tmp>/

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 200000:
		printerr("check_v10: tempo esgotado")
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
		printerr("check_v10: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	_check_data()
	await _new_game()
	await _go_clear_spot()
	await _check_transmutation_toggle()
	await _check_dash_roll()
	await _check_chase()
	await _check_menu_tiles()
	_g("SaveSystem").delete_save()
	if is_instance_valid(_main):
		_main.queue_free()
	await _wait(3)
	print("check_v10: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

# --- util ------------------------------------------------------------------------

func _new_game() -> void:
	_g("SaveSystem").delete_save()
	_g("GameState").player_class = ""
	paused = false
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	await _wait(4)
	for c in _main.get_children():
		if c.has_signal("class_chosen") and c.has_method("_on_chosen"):
			c._on_chosen("mage")
	await _wait(3)
	paused = false

func _player() -> Node2D:
	return get_first_node_in_group("player") as Node2D

func _stats() -> Node:
	return _player().get_node("Stats")

func _caster() -> Node:
	return _player().get_node("SpellCaster")

func _map() -> Node2D:
	return _g("WorldManager").get_current_map()

const SPOT := Vector2(12 * 32 + 16, 42 * 32 + 16)

func _go_clear_spot() -> void:
	if _g("WorldManager").current_map_id != "overworld":
		_g("WorldManager").load_map_now("overworld")
		await _wait(8)
	paused = false
	_player().get("_mover").teleport(SPOT)
	await _wait(2)
	for e in get_nodes_in_group("enemy"):
		if e.global_position.distance_to(_player().global_position) < 1200:
			e.queue_free()
	await _wait(3)

func _full() -> void:
	var s: Node = _stats()
	s.hp = s.max_hp
	s.mana = s.max_mana
	s.stamina = s.max_stamina

func _cell() -> Vector2i:
	return _player().call("get_cell")

## Primeiro sentido livre por N tiles a partir do player (para os testes de
## deslocamento não dependerem do mapa).
func _free_dir(n: int) -> Vector2i:
	var p := _player()
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var c := _cell()
		var ok := true
		for i in n:
			if not _g("Grid").can_step(c, d, p):
				ok = false
				break
			c += d
		if ok:
			return d
	return Vector2i.ZERO

func _dummy(offset: Vector2, ai := false) -> Node2D:
	var e: Node2D = (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate()
	e.set("enemy_id", "rat")
	e.position = _map().to_local(_player().global_position + offset)
	_map().add_child(e)
	await _wait(2)
	e.set_physics_process(ai)
	return e

# --- 1. dados ---------------------------------------------------------------------

func _check_data() -> void:
	print("=== dados")
	var sdb := _g("SpellDB")
	var ps := _g("PerkSystem")
	var want := {"warrior_roll": "roll", "archer_roll": "roll", "assassin_roll": "roll", "monk_wind_step": "roll",
		"knight_dash": "dash", "barbarian_dash": "dash", "thief_dash": "dash"}
	for sid in want:
		var sp: Dictionary = sdb.get_spell(sid)
		_check(String(sp.get("script", "")).ends_with("evade.gd") and String(sp.get("mode", "")) == want[sid],
			"%s = %s (evade.gd)" % [sid, want[sid]])
		_check(ResourceLoader.exists("res://assets/sprites/spells/%s.png" % sid), "%s tem ícone" % sid)
		if sid != "monk_wind_step":
			_check(ps.has_perk(sid) and String(ps.get_perk(sid).get("spell", "")) == sid, "nó %s na árvore" % sid)
	_check(InputHints.hint("cast_1") == "1 · X", "InputHints cast_1 = '1 · X' (%s)" % InputHints.hint("cast_1"))
	_check(InputHints.hint("cast_3") == "3 · LT", "InputHints cast_3 = '3 · LT' (%s)" % InputHints.hint("cast_3"))
	_check(InputHints.hint("attack") == "Clique · RT", "InputHints attack = 'Clique · RT' (%s)" % InputHints.hint("attack"))

# --- 2. transformação --------------------------------------------------------------

func _check_transmutation_toggle() -> void:
	print("=== transformação liga/desliga e troca")
	var p := _player()
	var c := _caster()
	var vis: Node = p.get_node("Visual")
	c.set_slot(0, "wolf_form")
	c.set_slot(1, "bear_form")
	_full()
	_check(c.cast(0), "Forma de Lobo lança")
	await _wait(3)
	_check(vis.is_morphed() and vis.morph_mob() == "wolf", "virou lobo")
	_check(not c.cast(0), "logo depois de transformar, o mesmo botão não desfaz (segurar o botão)")
	await _wait_s(0.6)
	var mana0: float = _stats().mana
	_check(c.get_cooldown(0) > 0.0, "Forma de Lobo em recarga")
	_check(c.cast(0), "mesmo botão de novo: desfaz mesmo em recarga")
	await _wait(3)
	_check(not vis.is_morphed() and p.get_node_or_null("Transmutation") == null, "voltou ao normal")
	_check(_stats().mana >= mana0 - 0.01, "desfazer não gasta mana (%.1f → %.1f)" % [mana0, _stats().mana])
	_check(_stats().get_mod("melee_damage_pct") < 0.01, "bônus do lobo removido ao desfazer")
	# troca: lobo → urso
	c._cooldowns[0] = 0.0
	_full()
	c.cast(0)
	await _wait(3)
	var hp_max0: int = _stats().max_hp
	_full()
	_check(c.cast(1), "Forma de Urso durante a de lobo lança")
	await _wait(3)
	var forms := 0
	for n in p.get_children():
		if String(n.name).begins_with("Transmutation") and not n.is_queued_for_deletion():
			forms += 1
	var bear_mob := String((_g("SpellDB").get_spell("bear_form").get("form", {}) as Dictionary).get("mob", ""))
	_check(forms == 1 and vis.morph_mob() == bear_mob, "urso substituiu o lobo (%d forma(s), %s)" % [forms, vis.morph_mob()])
	_check(_stats().get_mod("move_speed_pct") < 0.0, "mods do lobo saíram, os do urso ficaram (%.2f)" % _stats().get_mod("move_speed_pct"))
	_check(_stats().max_hp > hp_max0 - 1, "vida do urso aplicada")
	await _wait_s(0.6)
	c.cast(1)
	await _wait(3)
	_check(not vis.is_morphed(), "urso desfeito pelo mesmo botão")

# --- 3. dash / rolamento ------------------------------------------------------------

func _check_dash_roll() -> void:
	print("=== dash e rolamento")
	var p := _player()
	var c := _caster()
	var d := _free_dir(5)
	_check(d != Vector2i.ZERO, "achou um sentido livre de 5 tiles")
	if d == Vector2i.ZERO:
		return
	var grid := _g("Grid")
	if not grid.ALLOW_DIAGONAL:
		Input.action_press("move_right")
		Input.action_press("move_up")
		var input_dir: Vector2i = p.get_input_dir()
		Input.action_release("move_up")
		Input.action_release("move_right")
		_check(input_dir in [Vector2i.UP, Vector2i.RIGHT], "duas teclas usam um único eixo")
		var diagonal := Vector2i(1, -1)
		_check(not grid.can_step(_cell(), diagonal, p), "grade rejeita passo diagonal")
		var route: Array = grid.find_path(_cell(), _cell() + diagonal, p, true)
		var cardinal: bool = route.size() >= 3 and route.back() == _cell() + diagonal
		for i in range(1, route.size()):
			cardinal = cardinal and (route[i] - route[i-1]).length_squared() == 1
		_check(cardinal, "A* alcança destino diagonal com passos ortogonais")
	# Direção = movimento: vira para `d` dando um passo, aí mira pro lado oposto.
	p.set("_facing", d)
	var start := _cell()
	p.call("_set_lock_target", await _dummy(-Vector2(d) * 96.0))
	c.set_slot(2, "thief_dash")
	_full()
	_check(c.cast(2), "Disparada lança")
	await _wait(2)
	_check(p.call("is_dashing"), "dash em andamento")
	await _wait_s(0.8)
	var moved := _cell() - start
	_check(moved == d * 5, "dash andou 5 tiles na direção do movimento, não da mira (%s)" % moved)
	_check(not p.call("is_dashing"), "dash acabou")
	p.call("release_target_lock")
	for e in get_nodes_in_group("enemy"):
		e.queue_free()
	# Rolamento: invencível só durante.
	d = _free_dir(3)
	p.set("_facing", d)
	c.set_slot(3, "archer_roll")
	var st: Node = _stats()
	_full()
	var hp0: int = st.hp
	_check(c.cast(3), "Cambalhota lança")
	await _wait(2)
	_check(p.call("is_rolling") and bool(st.invulnerable), "rolando e invencível")
	st.take_damage(40, null)
	_check(st.hp == hp0, "golpe durante o rolamento não tira vida")
	await _wait_s(0.6)
	_check(not p.call("is_rolling") and not bool(st.invulnerable), "rolamento acabou e a invencibilidade saiu")
	var vis := p.get_node("Visual") as Node2D
	_check(is_zero_approx(vis.rotation), "visual volta a ficar em pé")
	st.take_damage(40, null)
	_check(st.hp < hp0, "depois do rolamento o dano volta")
	# Parede: sem espaço = não sai do lugar e devolve o custo.
	var blocked := Vector2i.ZERO
	for dd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if not _g("Grid").can_step(_cell(), dd, p):
			blocked = dd
			break
	if blocked != Vector2i.ZERO:
		p.set("_facing", blocked)
		c._cooldowns[3] = 0.0
		_full()
		var sta: float = st.stamina
		c.cast(3)
		await _wait(2)
		_check(not p.call("is_dashing") and absf(st.stamina - sta) < 0.01, "sem espaço: não rola e devolve o vigor")

# --- 4. perseguição ---------------------------------------------------------------

func _check_chase() -> void:
	print("=== perseguição")
	var EnemyScript: Script = load("res://scripts/enemies/enemy.gd")
	var SpawnerScript: Script = load("res://scripts/world/enemy_spawner.gd")
	_check(float(EnemyScript.get("CHASE_MULT")) >= 2.0, "CHASE_MULT ≥ 2")
	_check(float(SpawnerScript.get("LEASH_MULT")) >= 2.0, "LEASH_MULT ≥ 2")
	var e := await _dummy(Vector2(64, 0), true)
	var aggro: float = e.get("aggro_range")
	await _wait(6)
	_check(bool(e.get("_engaged")), "mob perto engaja")
	# Fora do aggro, mas dentro de aggro × CHASE_MULT: continua perseguindo.
	e.set_physics_process(false)
	e.call("grid_teleport", _player().global_position + Vector2(aggro * 1.5, 0))
	e.set_physics_process(true)
	await _wait(6)
	_check(bool(e.get("_engaged")), "a %.0f px (aggro %.0f) ainda persegue" % [aggro * 1.5, aggro])
	e.set_physics_process(false)
	e.call("grid_teleport", _player().global_position + Vector2(aggro * 2.6, 0))
	e.set_physics_process(true)
	await _wait(6)
	_check(not bool(e.get("_engaged")), "longe demais: desiste")
	e.queue_free()
	await _wait(2)

# --- 5. menu ------------------------------------------------------------------------

func _check_menu_tiles() -> void:
	print("=== aba Talentos: blocos da barra")
	var pt: Node = null
	for n in _main.find_children("*", "", true, false):
		if n.has_method("node_button") and "_slots_row" in n:
			pt = n
			break
	_check(pt != null, "achou a aba Talentos")
	if pt == null:
		return
	pt.call("_refresh_loadout")
	var row: HBoxContainer = pt.get("_slots_row")
	for i in row.get_child_count():
		var b := row.get_child(i) as Button
		var key := (b.get_node("Face/Key") as Label).text
		_check(key == InputHints.hint("cast_%d" % (i + 1)), "slot %d mostra a tecla '%s'" % [i + 1, key])
		var r := b.custom_minimum_size
		_check(r.x / r.y < 1.3, "slot %d é quase quadrado (%s)" % [i + 1, r])
	var prim: Button = pt.get("_primary_button")
	_check((prim.get_node("Face/Key") as Label).text == InputHints.hint("attack"), "Ataque padrão mostra 'Clique · RT'")
