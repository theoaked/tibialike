extends PanelContainer
class_name ItemDetails
## Painel lateral de detalhes do item em foco/hover (inventário, loja,
## saque). Essencial no gamepad, onde não há tooltip de mouse: ao navegar
## com o d-pad, o painel mostra descrição, stats, classes, valor e a
## comparação com o equipado (ItemInfo.bbcode).

const ICON_SIZE := Vector2(48, 48)
const SCROLL_SPEED := 420.0  # pixels por segundo com o analógico no limite

var _icon: TextureRect
var _text: RichTextLabel
var _item_id: String = ""
var _sell_ratio: float = 0.5
var _hint: String = ""

func _init() -> void:
	theme_type_variation = &"InsetPanel"
	custom_minimum_size = Vector2(290, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	var header := HBoxContainer.new()
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", 10)
	v.add_child(header)
	_icon = TextureRect.new()
	_icon.custom_minimum_size = ICON_SIZE
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	header.add_child(_icon)
	var scroll_hint := Label.new()
	scroll_hint.theme_type_variation = &"MutedLabel"
	scroll_hint.add_theme_font_size_override("font_size", 18)
	scroll_hint.text = "Role com o analógico direito"
	scroll_hint.hide()
	header.add_child(scroll_hint)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = false
	_text.scroll_active = true
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.focus_mode = Control.FOCUS_NONE
	v.add_child(_text)
	var bar := _text.get_v_scroll_bar()
	bar.visibility_changed.connect(func(): scroll_hint.visible = bar.visible)

# O foco continua na lista. As ações de mira já têm zona morta no projeto.
func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var bar := _text.get_v_scroll_bar()
	if bar.visible:
		bar.value += Input.get_axis("aim_up", "aim_down") * SCROLL_SPEED * delta

## Texto mostrado quando nenhum item está selecionado.
func set_hint(text: String) -> void:
	_hint = text
	if _item_id.is_empty():
		clear()

func show_item(item_id: String, sell_ratio: float = 0.5) -> void:
	if item_id.is_empty() or not ItemDB.has_item(item_id):
		clear()
		return
	if item_id != _item_id:
		_text.get_v_scroll_bar().value = 0.0
	_item_id = item_id
	_sell_ratio = sell_ratio
	_icon.texture = SpriteLookup.for_item(item_id)
	_icon.visible = _icon.texture != null
	_text.text = ItemInfo.bbcode(item_id, sell_ratio)

## Recalcula (ex: equipamento mudou → comparação muda).
func refresh() -> void:
	if not _item_id.is_empty():
		if ItemDB.has_item(_item_id):
			show_item(_item_id, _sell_ratio)
		else:
			clear()

func clear() -> void:
	_item_id = ""
	_text.get_v_scroll_bar().value = 0.0
	_icon.texture = null
	_icon.visible = false
	_text.text = "[color=#6e5638][i]%s[/i][/color]" % _hint

func current_item() -> String:
	return _item_id

func get_text() -> String:
	return _text.text
