extends CanvasLayer
## Seletor de destino do Portal (v9, Agente T2). Montado por código (sem
## .tscn). `open(destinos)` lista os lugares visitados (cidades primeiro);
## teclado (setas + Enter / Esc), gamepad (d-pad + A / B) e mouse. Pausa o
## jogo enquanto aberto (UIPause). Emite `chosen(dest)` ou `cancelled` e se
## libera.

signal chosen(dest: Dictionary)
signal cancelled

const TYPE_NAMES := {"city": "cidade", "village": "vilarejo", "port": "porto", "ruin": "ruínas"}
const TYPE_ORDER := {"city": 0, "port": 1, "village": 2, "ruin": 3}

var _list: VBoxContainer
var _done := false
var buttons: Array[Button] = []

func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS

func open(dests: Array) -> void:
	var sorted := dests.duplicate()
	sorted.sort_custom(func(a, b):
		var ta := int(TYPE_ORDER.get(a["type"], 9))
		var tb := int(TYPE_ORDER.get(b["type"], 9))
		return ta < tb if ta != tb else String(a["name"]) < String(b["name"]))
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.45)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(300, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var title := Label.new()
	title.text = "Portal — escolha o destino"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(280, mini(300, 34 * sorted.size() + 8))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	for d in sorted:
		var b := Button.new()
		b.text = "%s  (%s)" % [d["name"], TYPE_NAMES.get(d["type"], d["type"])]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_pick.bind(d))
		_list.add_child(b)
		buttons.append(b)
	var cancel := Button.new()
	cancel.text = "Cancelar (Esc / B)"
	cancel.pressed.connect(_cancel)
	box.add_child(cancel)
	var ui_pause: Script = load("res://scenes/ui/ui_pause.gd")
	ui_pause.call("acquire", self)
	if not buttons.is_empty():
		buttons[0].grab_focus.call_deferred()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_cancel()

func _pick(d: Dictionary) -> void:
	if _done:
		return
	_done = true
	_close()
	chosen.emit(d)

func _cancel() -> void:
	if _done:
		return
	_done = true
	_close()
	cancelled.emit()

func _close() -> void:
	visible = false
	var ui_pause: Script = load("res://scenes/ui/ui_pause.gd")
	ui_pause.call("release", self)
	queue_free()
