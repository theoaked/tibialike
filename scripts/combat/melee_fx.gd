extends Node2D
## Efeito visual do swing melee. Filho de qualquer entidade que ataque
## em melee. Quando `play(direction)` é chamado, gira pra direção e
## desenha um corte em crescente que VARRE o arco (a ponta anda de um lado
## ao outro deixando um rastro que afina e some). Os golpes alternam o
## sentido da varredura. A faísca no alvo atingido vem do VFX (Stats.damaged).
## v7: se o dono tem item elemental equipado (lendário), o arco sai na cor
## do elemento (ItemEffects.attack_color) — ex. espada de fogo = laranja.

@export var duration: float = 0.15
@export var arc_radius: float = 38.0
## 67,5° ≈ três tiles (mirado ± 45°) no player.
@export var arc_half_angle_deg: float = 67.5
@export var arc_thickness: float = 4.0
@export var arc_color: Color = Color(1, 1, 1, 0.85)

## Fração da duração em que a ponta varre o arco (o resto é o fade).
const SWEEP_PART := 0.6
## Comprimento do rastro atrás da ponta (fração do arco total).
const TRAIL_LEN := 0.75
const SEGMENTS := 20

var _alpha: float = 0.0
var _progress: float = 0.0
var _flip: bool = false
var _tween: Tween
var _base_color: Color

func _ready() -> void:
	visible = false
	z_index = 1
	_base_color = arc_color

## `sweep` (v14, dual wield): 0 = alterna o sentido a cada golpe (padrão);
## -1 = começa do lado DIREITO de quem golpeia (mão principal), +1 = do lado
## esquerdo (mão oposta). O lado direito de quem mira `direction` fica em
## `direction` girado +90° (tela, y para baixo).
func play(direction: Vector2, sweep: int = 0) -> void:
	if direction.length() < 0.001:
		return
	# Player na grade (v4): o golpe acerta o tile mirado + os 2 vizinhos
	# (`melee_cells`, 8 direções) — o arco gira em passos de 45° pra
	# cobrir exatamente esses 3 tiles.
	if get_parent() and get_parent().has_method("melee_cells"):
		direction = Vector2.from_angle(snappedf(direction.angle(), PI / 4.0))
	rotation = direction.angle()
	var el := ItemEffects.attack_color(get_parent())
	arc_color = Color(el.r, el.g, el.b, 0.95) if el.a > 0.0 else _base_color
	_flip = sweep < 0 if sweep != 0 else not _flip
	visible = true
	_alpha = 1.0
	_progress = 0.0
	queue_redraw()
	if _tween:
		_tween.kill()
	# Golpe um pouco mais longo que o arco antigo, pra varredura aparecer.
	var total := maxf(duration, 0.1) * 1.4
	_tween = create_tween()
	_tween.tween_method(_set_progress, 0.0, 1.0, total * SWEEP_PART).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_set_alpha, 1.0, 0.0, total * (1.0 - SWEEP_PART))
	_tween.tween_callback(func(): visible = false)

func _set_progress(value: float) -> void:
	_progress = value
	queue_redraw()

func _set_alpha(value: float) -> void:
	_alpha = value
	queue_redraw()

func _draw() -> void:
	if not visible:
		return
	var half := deg_to_rad(arc_half_angle_deg)
	var sgn := -1.0 if _flip else 1.0
	# Ponta (lead) e cauda (tail) em fração do arco [0..1].
	var lead := _progress
	var tail := maxf(0.0, lead - TRAIL_LEN)
	if _alpha < 1.0:
		# Fade: a cauda alcança a ponta enquanto some.
		tail = lerpf(tail, lead, 1.0 - _alpha)
	if lead - tail < 0.01:
		return
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var cols := PackedColorArray()
	for i in SEGMENTS + 1:
		var f := float(i) / float(SEGMENTS)
		var u := lerpf(tail, lead, f)  # 0 = cauda, 1 = ponta
		var ang := sgn * lerpf(-half, half, u)
		var thick := arc_thickness * 2.6 * pow(f, 0.8)
		var dir := Vector2.from_angle(ang)
		outer.append(dir * (arc_radius + thick * 0.35))
		inner.append(dir * (arc_radius - thick))
	# Crescente em quads (draw_primitive não triangula — a cauda tem
	# espessura ~0 e um polígono único falharia).
	for i in range(1, outer.size()):
		var f0 := float(i - 1) / float(SEGMENTS)
		var f1 := float(i) / float(SEGMENTS)
		var a0 := arc_color.a * _alpha * f0
		var a1 := arc_color.a * _alpha * f1
		var co0 := Color(arc_color.r, arc_color.g, arc_color.b, a0 * 0.75)
		var co1 := Color(arc_color.r, arc_color.g, arc_color.b, a1 * 0.75)
		var ci0 := Color(arc_color.r, arc_color.g, arc_color.b, a0 * 0.2)
		var ci1 := Color(arc_color.r, arc_color.g, arc_color.b, a1 * 0.2)
		draw_primitive(PackedVector2Array([outer[i - 1], outer[i], inner[i], inner[i - 1]]),
			PackedColorArray([co0, co1, ci1, ci0]), PackedVector2Array())
	# Fio brilhante na borda externa, mais forte perto da ponta.
	for i in range(1, outer.size()):
		var f := float(i) / float(SEGMENTS)
		var c := Color(1, 1, 1, arc_color.a * _alpha * f)
		draw_line(outer[i - 1], outer[i], c.lerp(arc_color, 0.35), maxf(1.0, arc_thickness * 0.5 * f), true)
	# Brilho na ponta.
	var tip := outer[outer.size() - 1]
	draw_circle(tip, arc_thickness * 0.6, Color(1, 1, 1, 0.8 * _alpha))
