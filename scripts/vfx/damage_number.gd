extends Node2D
## Número flutuante de dano/cura (criado por `VFX.damage_number`). Sobe,
## dá um "pop" e some. Estilos por `kind`:
##  - normal: branco · crit: maior, amarelo, com "!" · heal: verde "+N" ·
##  - player_hit: vermelho (dano recebido pelo player) ·
##  - dot: menor (tique de queimadura/veneno dos lendários).
## v7: `color` opcional (dano elemental) troca a cor do estilo.
## A fonte é rasterizada no dobro e o nó usa escala 0,5: com o zoom 2 da
## câmera o texto sai nítido (1:1 na tela) mesmo com filtro nearest.

const STYLES := {
	"normal": {"color": Color(1, 1, 1), "size": 16, "rise": 18.0, "time": 0.75},
	"crit": {"color": Color(1, 0.86, 0.2), "size": 22, "rise": 24.0, "time": 0.95},
	"heal": {"color": Color(0.45, 1, 0.45), "size": 16, "rise": 20.0, "time": 0.9},
	"player_hit": {"color": Color(1, 0.3, 0.25), "size": 16, "rise": 16.0, "time": 0.8},
	"dot": {"color": Color(1, 0.7, 0.4), "size": 13, "rise": 14.0, "time": 0.7},
}
const RENDER_SCALE := 0.5

var amount: int = 0
var kind: String = "normal"
var color: Color = Color(0, 0, 0, 0)

var _label: Label

func setup(p_amount: int, p_kind: String, p_color: Color = Color(0, 0, 0, 0)) -> void:
	amount = p_amount
	kind = p_kind if STYLES.has(p_kind) else "normal"
	color = p_color

func _ready() -> void:
	var st: Dictionary = STYLES[kind]
	_label = Label.new()
	var settings := LabelSettings.new()
	# Fonte padrão do engine (não a do tema medieval da UI): números limpos.
	settings.font = ThemeDB.fallback_font
	settings.font_size = int(st["size"])
	settings.font_color = color if color.a > 0.0 else st["color"]
	settings.outline_size = 5
	settings.outline_color = Color(0, 0, 0, 0.9)
	settings.shadow_size = 0
	_label.label_settings = settings
	match kind:
		"crit":
			_label.text = "%d!" % amount
		"heal":
			_label.text = "+%d" % amount
		_:
			_label.text = str(amount)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.theme_type_variation = &""
	add_child(_label)
	_label.reset_size()
	_label.position = -_label.size / 2.0
	scale = Vector2.ONE * RENDER_SCALE
	# A posição é definida logo depois do add_child: anima no próximo frame.
	_animate.call_deferred()

func _animate() -> void:
	var st: Dictionary = STYLES[kind]
	var dur := float(st["time"])
	var rise := float(st["rise"])
	var drift := randf_range(-5.0, 5.0)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "position", position + Vector2(drift, -rise), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# Pop: cresce rápido e volta (crítico mais forte).
	var pop := 1.6 if kind == "crit" else 1.25
	scale = Vector2.ONE * RENDER_SCALE * pop
	tw.tween_property(self, "scale", Vector2.ONE * RENDER_SCALE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 0.0, dur * 0.45).set_delay(dur * 0.55)
	tw.chain().tween_callback(queue_free)
