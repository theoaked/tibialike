extends SceneTree
## Godot --headless --path . --script res://tools/check_save_menu.gd -- --save-path=<pasta temporária>/

var saves: Node
var shots := ""
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _wait_frames(count := 5) -> void:
	for i in count:
		await process_frame

func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FALHOU: ", what)

func _shot(file: String) -> void:
	if not shots.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(shots.path_join(file + ".png"))

func _key(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		root.push_input(ev)
		await process_frame
	await _wait_frames()

func _click(text: String) -> void:
	var menu := current_scene.get_node_or_null("SaveMenu")
	if not menu:
		menu = current_scene
	for b in menu.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and (b.text == text or b.name == text):
			b.pressed.emit()
			await _wait_frames(9)
			return
	printerr("Botão ausente: ", text)
	quit(1)
	await process_frame

func _prepare() -> bool:
	saves = root.get_node("SaveSystem")
	if saves.is_default_path():
		printerr("Use --save-path em uma pasta temporária.")
		quit(1)
		return false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots = arg.trim_prefix("--shots=")
	saves.save_path = saves.save_path.get_base_dir().path_join("partida_%d.json" % Time.get_ticks_usec())
	root.size = Vector2i(1280, 720)
	return true

func _run() -> void:
	if not _prepare():
		return
	var state := root.get_node("GameState")
	change_scene_to_file("res://scenes/ui/start_menu.tscn")
	await _wait_frames()
	await _shot("inicio")
	await _key(KEY_ENTER)
	await _wait_frames()
	await _shot("criacao")
	_check(paused and current_scene.has_node("ClassSelect"), "criação de personagem")
	current_scene.get_node("ClassSelect")._on_chosen("knight")
	await _wait_frames()
	_check(not paused and saves.active_slot == 0, "nova partida sem espaço ativo")
	state.set_flag("teste", "primeiro")
	await _key(KEY_F5)
	await _click("Slot1")
	_check(not paused and saves.active_slot == 1, "primeiro salvamento")
	var original := FileAccess.get_file_as_bytes(saves.save_path)
	await _key(KEY_I)
	var character := get_first_node_in_group("character_menu")
	for b in character.find_children("*", "Button", true, false):
		if b.text == "Partidas":
			b.pressed.emit()
			break
	await _wait_frames()
	_check(paused and not character.visible and current_scene.get_node("SaveMenu").visible, "pausa pelo menu de personagem")
	await _key(KEY_ESCAPE)
	_check(not paused, "retoma o jogo")
	var world := root.get_node("WorldManager")
	world.load_map_now("crypt")
	await _wait_frames()
	state.set_flag("teste", "segundo")
	await _key(KEY_ESCAPE)
	await _shot("pausa")
	await _click("Salvar jogo")
	await _click("Slot1")
	await _shot("confirmacao")
	await _key(KEY_ESCAPE)
	_check(FileAccess.get_file_as_bytes(saves.save_path) == original, "cancelamento preserva o arquivo")
	await _click("Slot2")
	_check(not paused and saves.active_slot == 2, "salvar em outro espaço")
	state.set_flag("teste", "rápido")
	await _key(KEY_F5)
	state.set_flag("teste", "alterado")
	await _key(KEY_F9)
	_check(state.get_flag("teste") == "rápido", "F5 e F9 no espaço 2")
	_check(FileAccess.get_file_as_bytes(saves.save_path) == original, "save original intacto")
	await _key(KEY_ESCAPE)
	await _click("Carregar")
	await _shot("partidas")
	await _click("Slot1")
	await _click("Carregar partida")
	_check(not paused and state.get_flag("teste") == "primeiro" and saves.active_slot == 1
		and world.current_map_id == "overworld", "troca de partida")
	var broken := FileAccess.open(saves.slot_path(3), FileAccess.WRITE)
	broken.store_string("{")
	broken.close()
	await _key(KEY_ESCAPE)
	await _click("Carregar")
	_check(current_scene.get_node("SaveMenu").find_child("Slot3", true, false).disabled, "ignora arquivo inválido")
	await _key(KEY_ESCAPE)
	await _click("Salvar jogo")
	await _click("Slot3")
	await _click("Salvar por cima")
	_check(not paused and saves.active_slot == 3 and saves.read_slot(3).flags.teste == "primeiro", "sobrescrita confirmada")
	await _key(KEY_ESCAPE)
	await _click("Menu inicial")
	await _click("Voltar ao início")
	_check(paused and current_scene.name == "StartMenu", "volta ao início")
	await _click("Novo jogo")
	_check(not state.quest_flags.has("teste") and saves.active_slot == 0, "sem progresso herdado")
	await _key(KEY_ESCAPE)
	await _click("Carregar")
	await _shot("carregar")
	await _click("Slot2")
	_check(not paused and state.get_flag("teste") == "rápido" and saves.active_slot == 2
		and world.current_map_id == "crypt", "carregar pelo início na cripta")
	print("check_save_menu: %d falha(s)" % failures)
	quit(1 if failures else 0)
