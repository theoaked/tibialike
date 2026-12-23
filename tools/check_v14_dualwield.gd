extends SceneTree
## Checagem da v14 (Agente W) — animação de ataque com dual wield:
##  - faca nas duas mãos: os golpes alternam "dual_main" / "dual_off"
##    (`CharacterVisual.attack_style`), sincronizados com a mão do dano
##    (`Player.last_attack_hand`) e com o sentido do arco do MeleeFX;
##  - mão oposta de frente/costas = slash espelhado com as facas trocadas;
##    de lado = estocada (`DUAL_SIDE_SEQ`) com as facas trocadas;
##  - o golpe cabe na recarga (quadros/s ≥ quadros ÷ recarga, até 30);
##  - arma única (faca, espada, machado de 2 mãos, cajado) continua com o
##    slash antigo, sem espelho nem troca; arco, magia e morte limpam o estado;
##  - duas facas iguais: espelha, sem troca (nada a trocar);
##  - PNGs de evidência (4 direções, golpe principal | golpe da oposta) em
##    `--out=<pasta>` (padrão: user://dualwield_evidence).
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_v14_dualwield.gd -- --save-path=<tmp>/ --out=<tmp>/png

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node
var _out_dir := "user://dualwield_evidence"

const DIRS := {"cima": Vector2.UP, "esquerda": Vector2.LEFT, "baixo": Vector2.DOWN, "direita": Vector2.RIGHT}

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 100000:
		printerr("check_v14_dualwield: tempo esgotado")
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
		printerr("check_v14_dualwield: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out_dir = a.substr(6)
	_g("SaveSystem").delete_save()
	_g("GameState").player_class = ""
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	await _wait(4)
	for c in _main.get_children():
		if c.has_signal("class_chosen") and c.has_method("_on_chosen"):
			c._on_chosen("knight")
	await _wait(3)
	paused = false
	await _check_dual()
	await _check_player_alternates()
	await _check_same_daggers()
	await _check_single()
	await _check_death()
	_g("SaveSystem").delete_save()
	_main.queue_free()
	await _wait(3)
	print("check_v14_dualwield: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

func _player() -> Node:
	return get_first_node_in_group("player")

func _vis() -> Node:
	return _player().get_node("Visual")

func _eq() -> Node:
	return _player().get_node("Equipment")

func _equip(main: String, off: String) -> void:
	var eq := _eq()
	for s in ["weapon", "shield"]:
		eq.slots[s] = ""
	eq.equip_direct(main)
	if not off.is_empty():
		eq.equip_direct(off, true)

## Textura em uso da camada cuja textura normal é `path` (ou null).
func _layer_tex(v: Node, path: String) -> Texture2D:
	for l: Dictionary in v._layers:
		if String(l["texture"]) == path:
			return (l["sprite"] as Sprite2D).texture
	return null

func _check_dual() -> void:
	print("=== dual wield: Faca de Ferro + Presa Sombria")
	_equip("iron_dagger", "shadow_fang")
	await _wait(2)
	var v := _vis()
	_check(_eq().is_dual_wielding(), "equipamento em dual wield")
	_check(v.is_dual_wielding(), "Visual reconhece o dual wield")
	_check(v.dual_swap_layers() == 4, "4 camadas com arte trocada (frente/trás de cada mão): %d" % v.dual_swap_layers())
	var main_front := "res://assets/chars/plb_iron_dagger.png"
	var off_front := "res://assets/chars/plb_shadow_fang_off.png"
	var cd := float(_eq().melee_profile()["cooldown"])
	for dname: String in DIRS:
		var d: Vector2 = DIRS[dname]
		var side := absf(d.x) > 0.5
		v.play_attack(d, "main", cd)
		var st: Dictionary = v.dual_state()
		_check(st["style"] == "dual_main" and not st["mirror"] and not st["swap"] and (st["seq"] as Array).is_empty(),
			"%s: golpe da mão principal = slash normal (%s)" % [dname, st])
		_check(float(st["frames"]) / float(st["fps"]) <= cd + 0.001 or is_equal_approx(float(st["fps"]), v.DUAL_MAX_FPS),
			"%s: golpe principal cabe na recarga (%d quadros a %.1f/s, recarga %.2f)" % [dname, st["frames"], st["fps"], cd])
		_check(_layer_tex(v, main_front) == load(main_front), "%s: mão principal com a própria faca" % dname)
		v.play_attack(d, "off", cd)
		st = v.dual_state()
		_check(st["style"] == "dual_off" and st["swap"], "%s: golpe da mão oposta troca as facas" % dname)
		if side:
			_check(not st["mirror"] and st["seq"] == v.DUAL_SIDE_SEQ, "%s: de lado vira estocada %s" % [dname, st["seq"]])
		else:
			_check(st["mirror"] and (st["seq"] as Array).is_empty(), "%s: de frente/costas o slash espelha" % dname)
		_check(_layer_tex(v, main_front) == load("res://assets/chars/plb_shadow_fang.png"),
			"%s: a mão que golpeia mostra a Presa Sombria" % dname)
		_check(_layer_tex(v, off_front) == load("res://assets/chars/plb_iron_dagger_off.png"),
			"%s: a outra mão mostra a Faca de Ferro" % dname)
		var flipped := true
		for l: Dictionary in v._layers:
			if (l["sprite"] as Sprite2D).flip_h != bool(st["mirror"]):
				flipped = false
		_check(flipped, "%s: todas as camadas com flip_h = %s" % [dname, st["mirror"]])
		_check(float(st["frames"]) / float(st["fps"]) <= cd + 0.001, "%s: golpe da oposta cabe na recarga" % dname)
		await _wait_s(cd + 0.12)
		st = v.dual_state()
		_check(v._action == "" and not st["mirror"] and not st["swap"], "%s: fim do golpe volta ao normal" % dname)
		_check(_layer_tex(v, main_front) == load(main_front), "%s: faca principal volta à mão" % dname)
	_render_evidence(v, "dual_iron_dagger_shadow_fang.png", ["main", "off"], cd)

func _check_player_alternates() -> void:
	print("=== player: mãos alternadas = animação alternada")
	_equip("iron_dagger", "shadow_fang")
	await _wait(2)
	var p := _player()
	var v := _vis()
	var st: Node = p.get_node("Stats")
	var fx: Node = p.get_node("MeleeFX")
	p._off_hand_next = false
	var styles: Array = []
	for i in 4:
		st.stamina = st.max_stamina
		p._attack_cd = 0.0
		p._try_attack()
		var hand := String(p.last_attack_hand)
		styles.append(v.attack_style)
		_check(v.attack_style == "dual_" + hand, "golpe %d: animação da mão do dano (%s)" % [i + 1, hand])
		_check(bool(fx._flip) == (hand == "main"), "golpe %d: arco do MeleeFX sai do lado da mão %s" % [i + 1, hand])
		await _wait(2)
	_check(styles == ["dual_main", "dual_off", "dual_main", "dual_off"], "alterna principal/oposta: %s" % [styles])

func _check_same_daggers() -> void:
	print("=== duas facas iguais")
	_equip("iron_dagger", "iron_dagger")
	await _wait(2)
	var v := _vis()
	_check(v.is_dual_wielding() and v.dual_swap_layers() == 0, "nada a trocar com a mesma faca")
	v.play_attack(Vector2.DOWN, "off", 0.3)
	var st: Dictionary = v.dual_state()
	_check(st["style"] == "dual_off" and st["mirror"], "mesmo assim o golpe da oposta espelha")
	await _wait_s(0.45)
	# Outras facas com arte de mão oposta: toda combinação que o Equipment deixa.
	var daggers: Array[String] = []
	for id in _g("ItemDB").all_ids():
		if WeaponTypes.can_offhand(String(id)) and _eq().target_slot_for(String(id), true) == "shield":
			daggers.append(String(id))
	var bad: Array[String] = []
	for a in daggers:
		for b in daggers:
			if a == b:
				continue
			_equip(a, b)
			if not _eq().is_dual_wielding():
				continue
			if LpcAppearance.native_slot_layers(b, "shield", {}).is_empty() or LpcAppearance.native_slot_layers(a, "shield", {}).is_empty():
				continue  # sem arte de mão oposta: não há o que trocar
			if _vis().dual_swap_layers() != 4:
				bad.append("%s+%s" % [a, b])
	_check(daggers.size() >= 3, "facas de mão oposta encontradas: %d" % daggers.size())
	_check(bad.is_empty(), "toda dupla de facas com arte troca as 4 camadas (falhas: %s)" % [bad])

func _check_single() -> void:
	print("=== arma única continua com o golpe antigo")
	var p := _player()
	var st: Node = p.get_node("Stats")
	for w in ["iron_dagger", "iron_sword", "knight_longsword", "oak_staff"]:
		if _g("ItemDB").get_item(w).is_empty():
			_check(false, "item %s existe" % w)
			continue
		_equip(w, "")
		await _wait(2)
		var v := _vis()
		_check(not v.is_dual_wielding() and v.dual_swap_layers() == 0, "%s: sem dual wield" % w)
		for i in 2:
			st.stamina = st.max_stamina
			p._attack_cd = 0.0
			p._try_attack()
			var s: Dictionary = v.dual_state()
			_check(s["style"] == "single" and not s["mirror"] and not s["swap"] and (s["seq"] as Array).is_empty()
				and s["fps"] == 0.0 and v._action == "slash", "%s golpe %d: slash antigo (%s)" % [w, i + 1, s])
			await _wait(2)
	_render_evidence(_vis(), "single_oak_staff.png", [""], 0.6)
	_equip("iron_sword", "")
	await _wait(2)
	_render_evidence(_vis(), "single_iron_sword.png", [""], 0.6)
	# Arco e magia depois de um golpe da oposta: estado limpo.
	_equip("iron_dagger", "shadow_fang")
	await _wait(2)
	var v := _vis()
	v.play_attack(Vector2.DOWN, "off", 0.3)
	v.play_cast(Vector2.DOWN)
	var s2: Dictionary = v.dual_state()
	_check(v._action == "spellcast" and not s2["mirror"] and not s2["swap"], "magia logo após o golpe da oposta: sem espelho")
	v.play_attack(Vector2.UP, "off", 0.3)
	v.play_shoot(Vector2.UP)
	s2 = v.dual_state()
	_check(not s2["mirror"] and not s2["swap"], "disparo logo após o golpe da oposta: sem espelho")
	await _wait_s(0.6)

func _check_death() -> void:
	print("=== morte no meio do golpe da oposta")
	_equip("iron_dagger", "shadow_fang")
	await _wait(2)
	var v := _vis()
	v.play_attack(Vector2.UP, "off", 0.3)
	_check(v.dual_state()["mirror"], "golpe da oposta em curso")
	v.play_death()
	var s: Dictionary = v.dual_state()
	_check(v._anim == "hurt" and not s["mirror"] and not s["swap"], "morte limpa espelho e troca")
	await _wait_s(1.6)
	_check(v._anim == "hurt" and v._frame == v._frame_count("hurt") - 1, "fica caído no último quadro")

# --- Evidência ---------------------------------------------------------------

## Grade: linhas = cima, esquerda, baixo, direita; colunas = quadros de cada
## golpe em `hands`, separados por uma coluna vazia. Escala ×3.
func _render_evidence(v: Node, file: String, hands: Array, cd: float) -> void:
	var fs := 64
	var strips: Array = []
	var width := 0
	for hand: String in hands:
		var n := 0
		for dname: String in DIRS:
			v.play_attack(DIRS[dname], hand, cd)
			n = maxi(n, int(v.dual_state()["frames"]))
		strips.append(n)
		width += n + 1
	var img := Image.create(width * fs, 4 * fs, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.35, 0.43, 0.35))
	var row := 0
	for dname: String in DIRS:
		var x := 0
		for hi in hands.size():
			v.play_attack(DIRS[dname], hands[hi], cd)
			for f in int(v.dual_state()["frames"]):
				v._frame = f
				v._apply_frame()
				_blit(v, img, Vector2i((x + f) * fs, row * fs))
			x += int(strips[hi]) + 1
		row += 1
	v._action = ""
	v._clear_dual()
	v._apply_frame()
	img.resize(img.get_width() * 3, img.get_height() * 3, Image.INTERPOLATE_NEAREST)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	var path := _out_dir.path_join(file)
	_check(img.save_png(path) == OK, "evidência salva: %s" % ProjectSettings.globalize_path(path))

func _blit(v: Node, img: Image, at: Vector2i) -> void:
	var layers: Array = v._layers.duplicate()
	layers.sort_custom(func(a, b): return (a["sprite"] as Sprite2D).get_index() < (b["sprite"] as Sprite2D).get_index())
	for l: Dictionary in layers:
		var s: Sprite2D = l["sprite"]
		if not s.visible or s.texture == null:
			continue
		var src := s.texture.get_image()
		if src.is_compressed():
			src.decompress()
		src.convert(Image.FORMAT_RGBA8)
		var r := Rect2i(s.region_rect)
		var part := src.get_region(r)
		if s.flip_h:
			part.flip_x()
		img.blend_rect(part, Rect2i(Vector2i.ZERO, r.size), at)
