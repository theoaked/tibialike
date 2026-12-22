extends SceneTree
## Checagem headless do criador de personagem (v6, troca de paleta):
##  - data/character_options.json: quantidade de opções por grupo, rampas
##    do tamanho certo, padrão válido;
##  - normalize_appearance: save antigo / id inválido / lixo = padrão;
##  - CharacterVisual: aparência padrão = sem shader; aparência escolhida =
##    shader só em plb_base / plb_hair / plb_tunic / plb_pants (botas e itens
##    equipados nunca recebem material);
##  - o algoritmo do shader (emulado na CPU, mesma conta) recolore a pele
##    sem tocar contorno escuro nem a roupa de baixo azulada, e o cinto da
##    túnica continua igual;
##  - jogo de verdade (main.tscn): tela de seleção com os quadradinhos e a
##    prévia; escolher cor + classe recolore o player; morrer/respawnar
##    mantém; salvar/carregar restaura; save antigo (v1, sem `appearance`)
##    carrega com a aparência padrão.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_appearance_v6.gd -- --save-path=<tmp>/
##
## Recusa rodar no save padrão. Sai com código 1 se algo falhar.

const PALETTE_PARTS := ["plb_base", "plb_hair", "plb_tunic", "plb_pants"]

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 20000:
		printerr("check_appearance_v6: tempo esgotado")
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
	else:
		_fails.append(msg)
		printerr("FALHOU: ", msg)

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

## part -> material (null = sem shader) das camadas do Visual.
func _materials(v: Node) -> Dictionary:
	var out := {}
	for l: Dictionary in v._layers:
		out[String(l["part"])] = (l["sprite"] as Sprite2D).material
	return out

func _run() -> void:
	var save: Node = _g("SaveSystem")
	if save.is_default_path():
		printerr("check_appearance_v6: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	_check_options()
	_check_normalize()
	await _check_visual()
	_check_shader_math()
	await _check_game()
	if is_instance_valid(_main):
		_main.queue_free()
	await _wait(3)
	print("check_appearance_v6: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

# ---------------------------------------------------------------------------

func _check_options() -> void:
	var limits := {"skin": [4, 6], "hair": [5, 6], "outfit": [4, 5]}
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LpcAppearance.OPTIONS_PATH))
	var rules: Dictionary = data.get("rules", {})
	for part in PALETTE_PARTS:
		_check(rules.has(part), "regra de paleta para %s" % part)
	for g: String in limits:
		var opts := LpcAppearance.appearance_options(g)
		_check(opts.size() >= limits[g][0] and opts.size() <= limits[g][1],
			"%s: %d opções (esperado %d–%d)" % [g, opts.size(), limits[g][0], limits[g][1]])
		var ids := {}
		for o: Dictionary in opts:
			var id := String(o.get("id", ""))
			_check(not id.is_empty() and not ids.has(id), "%s: id vazio/repetido '%s'" % [g, id])
			ids[id] = true
			_check(not String(o.get("name", "")).is_empty(), "%s/%s sem nome" % [g, id])
			for part: String in (o.get("ramps", {}) as Dictionary):
				_check(rules.has(part), "%s/%s: rampa para sheet sem regra %s" % [g, id, part])
				var n := (o["ramps"][part] as Array).size()
				_check(n == (rules.get(part, {}).get("src", []) as Array).size(),
					"%s/%s/%s: rampa com %d cores" % [g, id, part, n])
	var d := LpcAppearance.default_appearance()
	print("aparência padrão: ", d)
	for g in LpcAppearance.APPEARANCE_GROUPS:
		_check(not LpcAppearance.appearance_option(g, String(d.get(g, ""))).is_empty(), "padrão inválido em %s" % g)
	# A aparência padrão usa a arte original (nenhum material).
	for part in PALETTE_PARTS:
		_check(LpcAppearance.palette_material(part, d) == null, "padrão não deveria ter shader em %s" % part)

func _check_normalize() -> void:
	var d := LpcAppearance.default_appearance()
	_check(LpcAppearance.normalize_appearance({}) == d, "save antigo ({}) = padrão")
	_check(LpcAppearance.normalize_appearance(null) == d, "null = padrão")
	_check(LpcAppearance.normalize_appearance("lixo") == d, "lixo = padrão")
	var bad := LpcAppearance.normalize_appearance({"skin": "nao_existe", "hair": "ruivo"})
	_check(bad["skin"] == d["skin"] and bad["hair"] == "ruivo" and bad["outfit"] == d["outfit"],
		"id inválido vira padrão, válido fica: %s" % bad)

func _custom() -> Dictionary:
	return {"skin": "morena", "hair": "loiro", "outfit": "azul"}

func _check_visual() -> void:
	var holder := Node2D.new()
	holder.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(holder)
	var v: Node = load("res://scripts/visual/character_visual.gd").new()
	v.process_mode = Node.PROCESS_MODE_ALWAYS
	v.auto_motion = false
	holder.add_child(v)
	await process_frame
	v.set_appearance({})
	v.set_class("knight")
	v.set_equipment({"weapon": "", "armor": "", "helmet": "", "shield": ""})
	var m := _materials(v)
	for part: String in m:
		_check(m[part] == null, "padrão: %s sem shader" % part)
	v.set_appearance(_custom())
	m = _materials(v)
	for part in PALETTE_PARTS:
		_check(m.get(part) is ShaderMaterial, "custom: %s com shader (veio %s)" % [part, m.get(part)])
	_check(m.get("plb_boots") == null, "botas não mudam de cor")
	# Equipado: armadura/elmo cobrem túnica/cabelo; itens sem shader; calça e pele continuam.
	v.set_equipment({"weapon": "iron_sword", "armor": "leather_armor", "helmet": "iron_helmet", "shield": "iron_shield"})
	m = _materials(v)
	for part: String in m:
		if part in ["plb_base", "plb_pants"]:
			_check(m[part] is ShaderMaterial, "equipado: %s continua recolorido" % part)
		else:
			_check(m[part] == null, "equipado: item %s não muda de cor" % part)
	# Só a cor de pele: cabelo/roupa ficam originais.
	v.set_equipment({"weapon": "", "armor": "", "helmet": "", "shield": ""})
	v.set_appearance({"skin": "escura"})
	m = _materials(v)
	_check(m.get("plb_base") is ShaderMaterial and m.get("plb_hair") == null and m.get("plb_tunic") == null,
		"só pele: shader só no corpo (%s)" % m)
	# Material tem a rampa certa
	var mat: ShaderMaterial = m.get("plb_base")
	if mat:
		_check(int(mat.get_shader_parameter("stop_count")) == 6, "stop_count da pele = 6")
	holder.queue_free()
	await process_frame

## Mesma conta do assets/shaders/palette_swap.gdshader, na CPU.
func _cpu_recolor(c: Color, rule: Dictionary, ramp: Array) -> Color:
	var src: Array = rule["src"]
	var h := c.h
	var dh := absf(h - float(rule["hue"]))
	dh = minf(dh, 1.0 - dh)
	var in_hue := float(rule["hue_width"]) >= 0.5 or dh <= float(rule["hue_width"])
	var sat: Array = rule["sat"]
	var val: Array = rule["val"]
	if not (in_hue and c.s >= float(sat[0]) and c.s <= float(sat[1]) and c.v >= float(val[0]) and c.v <= float(val[1])):
		return c
	var lum := LpcAppearance.color_luma(c)
	var o := Color(String(ramp[0]))
	for i in src.size() - 1:
		var a := LpcAppearance.color_luma(Color(String(src[i])))
		var b := LpcAppearance.color_luma(Color(String(src[i + 1])))
		if lum >= a:
			o = Color(String(ramp[i])).lerp(Color(String(ramp[i + 1])), clampf((lum - a) / maxf(b - a, 1e-5), 0.0, 1.0))
	o.a = c.a
	return o

func _unique_colors(path: String) -> Dictionary:
	var img := (load(path) as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var out := {}
	var data := img.get_data()
	for i in range(0, data.size(), 4):
		if data[i + 3] == 0:
			continue
		var key := (data[i] << 16) | (data[i + 1] << 8) | data[i + 2]
		out[key] = out.get(key, 0) + 1
	return out

func _check_shader_math() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LpcAppearance.OPTIONS_PATH))
	var rules: Dictionary = data["rules"]
	var cases := {
		"plb_base": LpcAppearance.palette_ramp("plb_base", {"skin": "escura"}),
		"plb_hair": LpcAppearance.palette_ramp("plb_hair", {"hair": "loiro"}),
		"plb_tunic": LpcAppearance.palette_ramp("plb_tunic", {"outfit": "vermelho"}),
		"plb_pants": LpcAppearance.palette_ramp("plb_pants", {"outfit": "azul"}),
	}
	for part: String in cases:
		var ramp: Array = cases[part]
		_check(not ramp.is_empty(), "%s: rampa de teste" % part)
		if ramp.is_empty():
			continue
		var colors := _unique_colors("res://assets/chars/%s.png" % part)
		var changed := 0
		var total := 0
		var dark_changed := 0
		var blue_changed := 0
		var belt_changed := 0
		for key: int in colors:
			var c := Color8((key >> 16) & 255, (key >> 8) & 255, key & 255)
			var n: int = colors[key]
			total += n
			var o := _cpu_recolor(c, rules[part], ramp)
			if not o.is_equal_approx(c):
				changed += n
				if c.v < 0.2:
					dark_changed += n   # contorno/olhos escuros
				if c.h > 0.5 and c.h < 0.72 and c.s > 0.08:
					blue_changed += n   # roupa de baixo azulada do corpo
				if part == "plb_tunic" and c.s > 0.4:
					belt_changed += n   # cinto de couro
		print("%s: %d de %d pixels recoloridos" % [part, changed, total])
		_check(changed > total * 0.3, "%s: recolore a maior parte (%d/%d)" % [part, changed, total])
		_check(dark_changed == 0, "%s: contorno escuro intacto (%d px mudaram)" % [part, dark_changed])
		if part == "plb_base":
			_check(blue_changed == 0, "pele não vaza na roupa de baixo (%d px)" % blue_changed)
		if part == "plb_tunic":
			_check(belt_changed == 0, "cinto da túnica intacto (%d px)" % belt_changed)

# ---------------------------------------------------------------------------

func _check_game() -> void:
	var gs: Node = _g("GameState")
	var save: Node = _g("SaveSystem")
	save.delete_save()
	gs.player_class = ""
	gs.quest_flags = {}
	gs.set_appearance({})
	paused = false
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	await _wait(4)
	var panel: Node = null
	for c in _main.get_children():
		if c.has_signal("class_chosen"):
			panel = c
	_check(panel != null, "tela de seleção existe")
	if panel == null:
		return
	# Quadradinhos de cor (focáveis) e prévia animada
	var swatches: Dictionary = panel._swatches
	for g in LpcAppearance.APPEARANCE_GROUPS:
		var arr: Array = swatches.get(g, [])
		_check(arr.size() == LpcAppearance.appearance_options(g).size(), "%s: um quadradinho por opção" % g)
		for b: Button in arr:
			_check(b.focus_mode == Control.FOCUS_ALL, "quadradinho focável (gamepad)")
	await _wait(2)
	var pv: Node = panel._preview
	_check(pv != null and pv._has_lpc, "prévia com sheets")
	var start_cell: Rect2 = Rect2()
	if pv:
		start_cell = (pv._layers[0]["sprite"] as Sprite2D).region_rect
	await _wait(30)
	if pv:
		_check(pv._moving, "prévia andando")
		_check((pv._layers[0]["sprite"] as Sprite2D).region_rect != start_cell, "prévia animada (quadro mudou)")
	# Gamepad/teclado: foco inicial em algo focável; ui_accept num quadradinho escolhe
	var focus_owner: Control = root.get_viewport().gui_get_focus_owner()
	_check(focus_owner != null, "foco inicial na tela de seleção")
	var hair_btns: Array = swatches.get("hair", [])
	var target: Button = null
	for b: Button in hair_btns:
		if String(b.get_meta("option_id")) == "ruivo":
			target = b
	if target:
		target.grab_focus()
		await process_frame
		var ev := InputEventAction.new()
		ev.action = "ui_accept"
		ev.pressed = true
		Input.parse_input_event(ev)
		await process_frame
		var ev2 := InputEventAction.new()
		ev2.action = "ui_accept"
		ev2.pressed = false
		Input.parse_input_event(ev2)
		await _wait(2)
		_check(String(panel._app.get("hair")) == "ruivo", "ui_accept (Enter/A) escolhe a cor (%s)" % panel._app)
	panel._pick("skin", "morena")
	panel._pick("outfit", "verde")
	_check(pv != null and _materials(pv).get("plb_base") is ShaderMaterial, "prévia recolorida")
	panel._on_chosen("mage")
	await _wait(3)
	var want := {"skin": "morena", "hair": "ruivo", "outfit": "verde"}
	_check(gs.appearance == want, "GameState recebeu a aparência %s" % gs.appearance)
	var p := get_first_node_in_group("player")
	var v: Node = p.get_node("Visual")
	var m := _materials(v)
	_check(m.get("plb_base") is ShaderMaterial, "player: pele recolorida")
	_check(m.get("plb_pants") is ShaderMaterial, "player: calça recolorida")
	_check(m.get("plb_tunic") is ShaderMaterial, "player (mago, sem armadura): túnica recolorida")
	for part: String in m:
		if not part in PALETTE_PARTS:
			_check(m[part] == null, "player: item %s sem shader" % part)
	# Morrer e respawnar: mesmo Visual, cores mantidas
	p._on_died()
	await _wait(3)
	m = _materials(v)
	_check(m.get("plb_base") is ShaderMaterial, "após respawn: aparência mantida")
	# Salvar / carregar
	_check(save.save_game(), "save_game")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(save.save_path))
	# v7 parte 2: versão 3 (overworld); a aparência entrou na 2.
	_check(int(raw.get("version", 0)) >= 2, "save versão >= 2 (%s)" % raw.get("version"))
	_check(raw.get("appearance", {}) == want, "save tem a aparência %s" % raw.get("appearance"))
	gs.set_appearance({})
	await process_frame
	_check(_materials(v).get("plb_base") == null, "reset para o padrão tira o shader")
	_check(save.load_game(), "load_game")
	await _wait(3)
	_check(gs.appearance == want, "load restaura a aparência %s" % gs.appearance)
	v = get_first_node_in_group("player").get_node("Visual")
	_check(_materials(v).get("plb_base") is ShaderMaterial, "load: player recolorido")
	# Save antigo (v1, sem appearance) = padrão
	raw.erase("appearance")
	raw["version"] = 1
	var f := FileAccess.open(save.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(raw, "\t"))
	f.close()
	_check(save.load_game(), "load de save antigo")
	await _wait(3)
	_check(gs.appearance == LpcAppearance.default_appearance(), "save antigo = aparência padrão (%s)" % gs.appearance)
	v = get_first_node_in_group("player").get_node("Visual")
	for part: String in _materials(v):
		_check(_materials(v)[part] == null, "save antigo: %s com cor original" % part)
	save.delete_save()
