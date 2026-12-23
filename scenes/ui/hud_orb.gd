extends Control
## Orbe de vida/mana do HUD (v8, estilo Diablo). Desenha 3 texturas
## (geradas por `tools/build_ui_textures.py`): fundo do vidro, líquido
## recortado de cima conforme a % e o aro de ferro com o reflexo.
##
## Opcional: um arco fino em volta do orbe (`arc_*`) — o HUD usa no orbe de
## vida para mostrar o vigor (stamina) sem precisar de outra barra.
##
## O número fica pequeno dentro do orbe; o texto completo vai no tooltip.

const TEX_BACK := preload("res://assets/ui/textures/orb_back.png")
const TEX_FRAME := preload("res://assets/ui/textures/orb_frame.png")
## Faixa vertical (px da textura 104×104) ocupada pelo líquido.
const FILL_TOP := 11.0
const FILL_BOTTOM := 93.0
## Espaço extra em volta do orbe pro arco (px).
const ARC_PAD := 7.0

@export var fill_texture: Texture2D
## Lado do arco: 1 = direita (orbe da esquerda), -1 = esquerda.
@export var arc_side: int = 0
@export var arc_color := Color(0.93, 0.78, 0.3)

var value: float = 1.0
var max_value: float = 1.0
var arc_value: float = 1.0
var arc_max: float = 1.0
## Texto curto desenhado no orbe (ex.: "140").
var caption: String = ""

func _ready() -> void:
	custom_minimum_size = Vector2(104, 104) + Vector2(ARC_PAD, ARC_PAD) * 2.0
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_PASS

func set_values(cur: float, mx: float, text: String) -> void:
	value = cur
	max_value = maxf(mx, 0.0001)
	caption = text
	queue_redraw()

func set_arc(cur: float, mx: float) -> void:
	arc_value = cur
	arc_max = maxf(mx, 0.0001)
	queue_redraw()

func ratio() -> float:
	return clampf(value / max_value, 0.0, 1.0)

func arc_ratio() -> float:
	return clampf(arc_value / arc_max, 0.0, 1.0)

func _orb_origin() -> Vector2:
	return (size - Vector2(104, 104)) / 2.0

func _draw() -> void:
	var o := _orb_origin()
	draw_texture(TEX_BACK, o)
	var r := ratio()
	if fill_texture and r > 0.0:
		var top := FILL_TOP + (FILL_BOTTOM - FILL_TOP) * (1.0 - r)
		top = floorf(top / 2.0) * 2.0  # alinha na grade de pixel (2x)
		var src := Rect2(0, top, 104, 104 - top)
		draw_texture_rect_region(fill_texture, Rect2(o + Vector2(0, top), src.size), src)
		# Superfície do líquido: faixa de 2 px mais clara.
		if r < 0.99:
			draw_texture_rect_region(fill_texture, Rect2(o + Vector2(0, top), Vector2(104, 2)),
				Rect2(0, top, 104, 2), Color(1.7, 1.6, 1.5, 0.9))
	draw_texture(TEX_FRAME, o)
	if arc_side != 0:
		_draw_arc()
	if not caption.is_empty():
		var font := get_theme_font("font", "Label")
		var fs := 16
		var w := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var pos := o + Vector2(52.0 - w / 2.0, 72.0)
		draw_string_outline(font, pos, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0.05, 0.03, 0.02, 0.9))
		draw_string(font, pos, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.97, 0.92, 0.8))

## Arco fino do lado de dentro (direção do centro da tela), enchendo de
## baixo pra cima. 140° de abertura.
func _draw_arc() -> void:
	var c := size / 2.0
	var rad := 52.0 + 3.0
	var half := deg_to_rad(70.0)
	var a_bottom: float
	var a_top: float
	if arc_side > 0:
		a_bottom = half
		a_top = -half
	else:
		a_bottom = PI - half
		a_top = PI + half
	draw_arc(c, rad, a_bottom, a_top, 32, Color(0.06, 0.05, 0.04, 0.85), 5.0)
	var ar := arc_ratio()
	if ar > 0.0:
		draw_arc(c, rad, a_bottom, lerpf(a_bottom, a_top, ar), 32, arc_color, 3.0)
