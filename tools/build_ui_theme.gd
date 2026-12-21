extends SceneTree
## Gera os temas medievais da UI a partir das texturas de
## `assets/ui/textures/` (desenhadas por tools/build_ui_textures.py) e das
## fontes de `assets/ui/fonts/`:
##  - `assets/ui/medieval_theme.tres`: tema GLOBAL (project.godot →
##    gui/theme/custom). Pergaminho com moldura de madeira, botões de
##    madeira, foco dourado, tooltips de pergaminho, texto cor de tinta.
##  - `assets/ui/medieval_hud_theme.tres`: tema do HUD (aplicado no
##    `HUD/Root`): painéis de madeira escura semitransparente e texto claro
##    com sombra, legível por cima do mapa. Tipos que ele não define caem no
##    tema global.
##
## Rodar (na raiz do projeto, depois de `--import`):
##   godot --headless --path . --script res://tools/build_ui_theme.gd
##
## ATENÇÃO: sobrescreve os dois .tres. Ajustes finos podem ser feitos direto
## no editor (abrir o .tres → painel Theme), mas se rodar este script de
## novo eles se perdem — prefira mudar as constantes abaixo.
##
## Variações de tipo (Inspector → Theme → Theme Type Variation):
##  - Label: `TitleLabel` (título gótico), `HeaderLabel` (seção, negrito),
##    `MutedLabel` (texto secundário), `LightLabel` (texto claro sobre o
##    fundo escuro, ex. título da seleção de classe).
##  - PanelContainer: `InsetPanel` (área rebaixada: listas, detalhes),
##    `WoodPanel` (madeira escura), `BannerPanel` (faixa de título).
##  - Button: `SlotButton` (slot de item: texto alinhado à esquerda).

const TEX := "res://assets/ui/textures/"
const FONT_BODY := "res://assets/ui/fonts/Jersey10-Regular.ttf"
const FONT_TITLE := "res://assets/ui/fonts/Jacquard24-Regular.ttf"
const OUT_MAIN := "res://assets/ui/medieval_theme.tres"
const OUT_HUD := "res://assets/ui/medieval_hud_theme.tres"

# --- Paleta -----------------------------------------------------------------
const INK := Color("3b2a1a")          # texto padrão (tinta marrom)
const INK_MUTED := Color("6e5638")    # texto secundário
const INK_TITLE := Color("6a1f10")    # títulos (vermelho-sangue seco)
const INK_HEADER := Color("7a3412")   # títulos de seção (ferrugem)
const BTN_TEXT := Color("f6e9c8")     # texto dos botões de madeira
const BTN_TEXT_HOVER := Color("fff6dc")
const BTN_TEXT_PRESSED := Color("e5cf98")
const BTN_TEXT_DISABLED := Color("bdb3a2")
const LIGHT_TEXT := Color("f3e6c4")   # texto claro (HUD, sobre fundo escuro)
const GOLD := Color("ffd75a")
const SHADOW := Color(0.08, 0.05, 0.02, 0.9)

## Jersey 10 é desenhada numa grade de 10 px: use múltiplos de 10 (20 = 2x)
## pra letra ficar nítida (importada sem antialiasing).
const BODY_SIZE := 20
## Jacquard 24 (gótica) é importada com antialiasing: qualquer tamanho serve.
const TITLE_SIZE := 36

func _initialize() -> void:
	var body := load(FONT_BODY) as Font
	# Fonte pixel sem negrito: "negrito" (títulos de seção, [b] no BBCode)
	# = a mesma fonte; o destaque vem da cor.
	var bold := body
	var title := load(FONT_TITLE) as Font
	var main := _build_main(body, bold, title)
	var hud := _build_hud(body, bold)
	var ok1 := ResourceSaver.save(main, OUT_MAIN)
	var ok2 := ResourceSaver.save(hud, OUT_HUD)
	print("build_ui_theme: ", OUT_MAIN, " -> ", error_string(ok1), " | ", OUT_HUD, " -> ", error_string(ok2))
	quit(0 if ok1 == OK and ok2 == OK else 1)

## StyleBoxTexture 9-slice. `margin` = borda da textura (px, já ampliada 2x),
## `content` = respiro entre a borda do Control e o conteúdo.
func _sbt(file: String, margin: int, content: Vector4 = Vector4(-1, -1, -1, -1), tile := true) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = load(TEX + file) as Texture2D
	sb.texture_margin_left = margin
	sb.texture_margin_top = margin
	sb.texture_margin_right = margin
	sb.texture_margin_bottom = margin
	if tile:
		sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	if content.x >= 0:
		sb.content_margin_left = content.x
		sb.content_margin_top = content.y
		sb.content_margin_right = content.z
		sb.content_margin_bottom = content.w
	return sb

func _buttons(t: Theme, type: String, content: Vector4) -> void:
	t.set_stylebox("normal", type, _sbt("button_normal.png", 6, content))
	t.set_stylebox("hover", type, _sbt("button_hover.png", 6, content))
	t.set_stylebox("pressed", type, _sbt("button_pressed.png", 6, content))
	t.set_stylebox("hover_pressed", type, _sbt("button_pressed.png", 6, content))
	t.set_stylebox("disabled", type, _sbt("button_disabled.png", 6, content))
	var focus := _sbt("focus_frame.png", 6)
	# A moldura dourada vaza 3 px pra fora do botão: dá pra ver o foco
	# mesmo em botões colados uns nos outros (grade do inventário).
	focus.expand_margin_left = 3
	focus.expand_margin_top = 3
	focus.expand_margin_right = 3
	focus.expand_margin_bottom = 3
	focus.draw_center = false
	t.set_stylebox("focus", type, focus)
	t.set_color("font_color", type, BTN_TEXT)
	t.set_color("font_hover_color", type, BTN_TEXT_HOVER)
	t.set_color("font_pressed_color", type, BTN_TEXT_PRESSED)
	t.set_color("font_hover_pressed_color", type, BTN_TEXT_PRESSED)
	t.set_color("font_focus_color", type, BTN_TEXT_HOVER)
	t.set_color("font_disabled_color", type, BTN_TEXT_DISABLED)
	t.set_color("font_outline_color", type, SHADOW)
	t.set_constant("outline_size", type, 0)
	t.set_constant("h_separation", type, 6)
	t.set_constant("icon_max_width", type, 28)
	t.set_color("icon_normal_color", type, Color.WHITE)
	t.set_color("icon_disabled_color", type, Color(1, 1, 1, 0.45))

func _scrollbars(t: Theme) -> void:
	for type in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", type, _sbt("scroll_track.png", 4, Vector4(6, 6, 6, 6)))
		t.set_stylebox("scroll_focus", type, _sbt("scroll_track.png", 4, Vector4(6, 6, 6, 6)))
		t.set_stylebox("grabber", type, _sbt("scroll_grabber_normal.png", 4))
		t.set_stylebox("grabber_highlight", type, _sbt("scroll_grabber_hover.png", 4))
		t.set_stylebox("grabber_pressed", type, _sbt("scroll_grabber_pressed.png", 4))

func _build_main(body: Font, bold: Font, title: Font) -> Theme:
	var t := Theme.new()
	t.default_font = body
	t.default_font_size = BODY_SIZE

	# Painéis: pergaminho com moldura de madeira.
	var parchment := _sbt("panel_parchment.png", 14, Vector4(18, 16, 18, 16))
	t.set_stylebox("panel", "PanelContainer", parchment)
	t.set_stylebox("panel", "Panel", parchment)
	t.set_type_variation("InsetPanel", "PanelContainer")
	t.set_stylebox("panel", "InsetPanel", _sbt("inset.png", 4, Vector4(10, 8, 10, 8)))
	t.set_type_variation("WoodPanel", "PanelContainer")
	t.set_stylebox("panel", "WoodPanel", _sbt("panel_wood.png", 6, Vector4(10, 8, 10, 8)))
	t.set_type_variation("BannerPanel", "PanelContainer")
	t.set_stylebox("panel", "BannerPanel", _sbt("panel_parchment.png", 14, Vector4(28, 8, 28, 8)))

	# Textos.
	t.set_color("font_color", "Label", INK)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0))
	t.set_type_variation("TitleLabel", "Label")
	t.set_font("font", "TitleLabel", title)
	t.set_font_size("font_size", "TitleLabel", TITLE_SIZE)
	t.set_color("font_color", "TitleLabel", INK_TITLE)
	t.set_type_variation("HeaderLabel", "Label")
	t.set_font("font", "HeaderLabel", bold)
	t.set_font_size("font_size", "HeaderLabel", BODY_SIZE)
	t.set_color("font_color", "HeaderLabel", INK_HEADER)
	t.set_type_variation("MutedLabel", "Label")
	t.set_color("font_color", "MutedLabel", INK_MUTED)
	t.set_type_variation("LightLabel", "Label")
	t.set_color("font_color", "LightLabel", LIGHT_TEXT)
	t.set_color("font_shadow_color", "LightLabel", SHADOW)
	t.set_constant("shadow_offset_x", "LightLabel", 2)
	t.set_constant("shadow_offset_y", "LightLabel", 2)

	t.set_color("default_color", "RichTextLabel", INK)
	t.set_font("normal_font", "RichTextLabel", body)
	t.set_font("bold_font", "RichTextLabel", bold)
	t.set_font("mono_font", "RichTextLabel", body)
	t.set_font_size("normal_font_size", "RichTextLabel", BODY_SIZE)
	t.set_font_size("bold_font_size", "RichTextLabel", BODY_SIZE)
	t.set_constant("line_separation", "RichTextLabel", 2)

	# Botões de madeira + foco dourado.
	_buttons(t, "Button", Vector4(10, 5, 10, 5))
	t.set_type_variation("SlotButton", "Button")
	t.set_constant("h_separation", "SlotButton", 4)
	_scrollbars(t)

	# Barras de progresso (fill branco: a cor vem do modulate de quem usa).
	t.set_stylebox("background", "ProgressBar", _sbt("progress_bg.png", 4, Vector4(0, 0, 0, 0), false))
	t.set_stylebox("fill", "ProgressBar", _sbt("progress_fill.png", 4, Vector4(0, 0, 0, 0), false))
	t.set_color("font_color", "ProgressBar", LIGHT_TEXT)

	var sep := StyleBoxLine.new()
	sep.color = Color("78583280")
	sep.thickness = 2
	t.set_stylebox("separator", "HSeparator", sep)
	t.set_constant("separation", "HSeparator", 8)

	# Tooltip de pergaminho.
	t.set_stylebox("panel", "TooltipPanel", _sbt("tooltip.png", 4, Vector4(10, 8, 10, 8)))
	t.set_color("font_color", "TooltipLabel", INK)
	t.set_font_size("font_size", "TooltipLabel", BODY_SIZE)
	t.set_color("font_shadow_color", "TooltipLabel", Color(0, 0, 0, 0))
	return t

func _build_hud(body: Font, bold: Font) -> Theme:
	var t := Theme.new()
	t.default_font = body
	t.default_font_size = BODY_SIZE
	var wood := _sbt("panel_wood.png", 6, Vector4(10, 6, 10, 8))
	t.set_stylebox("panel", "PanelContainer", wood)
	t.set_color("font_color", "Label", LIGHT_TEXT)
	t.set_color("font_shadow_color", "Label", SHADOW)
	t.set_constant("shadow_offset_x", "Label", 2)
	t.set_constant("shadow_offset_y", "Label", 2)
	t.set_color("font_outline_color", "Label", SHADOW)
	t.set_type_variation("HeaderLabel", "Label")
	t.set_font("font", "HeaderLabel", bold)
	t.set_color("font_color", "HeaderLabel", GOLD)
	t.set_stylebox("background", "ProgressBar", _sbt("progress_bg.png", 4, Vector4(0, 0, 0, 0), false))
	t.set_stylebox("fill", "ProgressBar", _sbt("progress_fill.png", 4, Vector4(0, 0, 0, 0), false))
	# Moldura do minimapa (scenes/ui/minimap.gd desenha com draw_style_box).
	var frame := _sbt("frame_wood.png", 8)
	frame.draw_center = false
	t.set_stylebox("frame", "Minimap", frame)
	return t
