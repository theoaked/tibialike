extends RefCounted
class_name ItemInfo
## Texto e tooltip rico de itens, compartilhados por inventário, loja e
## saque. O conteúdo vem do ItemDB (`describe` + `compare_bbcode`); aqui só
## se monta o Control.
##
## Tooltip rico: Controls de item (ItemButton/ItemLabel) sobrescrevem
## `_make_custom_tooltip` e devolvem `ItemInfo.tooltip(...)`. O Godot põe
## esse Control dentro do painel de tooltip do tema (TooltipPanel =
## pergaminho). Pro gamepad (sem mouse, sem tooltip) os painéis mostram o
## mesmo texto num ItemDetails ao lado, que acompanha o foco.

const TOOLTIP_WIDTH := 300.0

## BBCode completo: descrição + comparação com o equipado (se equipável).
static func bbcode(item_id: String, sell_ratio: float = 0.5) -> String:
	var text := ItemDB.describe(item_id, "", sell_ratio)
	var cmp := ItemDB.compare_bbcode(item_id, player_equipment())
	if not cmp.is_empty():
		text += "\n[color=#7a5c34]────────────[/color]\n" + cmp
	return text

## Control do tooltip rico.
static func tooltip(item_id: String, sell_ratio: float = 0.5) -> Control:
	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rtl.custom_minimum_size = Vector2(TOOLTIP_WIDTH, 0)
	rtl.text = bbcode(item_id, sell_ratio)
	# O Godot posiciona (e mantém dentro da tela) o tooltip pelo tamanho
	# mínimo do Control na hora de abrir; com fit_content a altura só sai
	# depois do layout, e o tooltip vazava pra fora da tela. Mede antes.
	# (Fora da árvore o RichTextLabel não sabe a própria altura: estima pelo
	# texto sem BBCode e pela fonte do tema.)
	rtl.custom_minimum_size.y = _estimate_height(rtl.get_parsed_text(), TOOLTIP_WIDTH)
	return rtl

static func _estimate_height(plain: String, width: float) -> float:
	var theme := ThemeDB.get_project_theme()
	var font: Font = theme.default_font if theme and theme.default_font else ThemeDB.fallback_font
	var fsize: int = theme.default_font_size if theme and theme.default_font_size > 0 else ThemeDB.fallback_font_size
	var sep := 2.0
	if theme and theme.has_constant("line_separation", "RichTextLabel"):
		sep = float(theme.get_constant("line_separation", "RichTextLabel"))
	var h := 0.0
	for line in plain.split("\n"):
		var sz := font.get_multiline_string_size(line if not line.is_empty() else " ", HORIZONTAL_ALIGNMENT_LEFT, width, fsize, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND)
		var lines := maxi(1, int(round(sz.y / font.get_height(fsize))))
		h += lines * (font.get_height(fsize) + sep)
	# Folga de uma linha (a quebra real do RichTextLabel pode diferir um pouco).
	return ceilf(h + font.get_height(fsize))

## Equipment do player (ou null) — base da comparação.
static func player_equipment() -> Equipment:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	var player := tree.get_first_node_in_group("player")
	return player.get_node_or_null("Equipment") as Equipment if player else null
