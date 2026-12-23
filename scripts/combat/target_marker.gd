extends Node2D
## Marcador do alvo travado (v8, "travar mira"). Criado pelo player como
## filho do inimigo travado (some junto com ele) e removido ao soltar.
## Desenha 4 cantoneiras vermelho-douradas que pulsam em volta do corpo e
## uma setinha acima da cabeça. Só visual.

const COLOR := Color(1.0, 0.35, 0.2, 0.95)
const COLOR_IN := Color(1.0, 0.85, 0.35, 0.95)

var _t: float = 0.0
var _half := Vector2(12, 12)
var _top: float = -18.0

func _ready() -> void:
	z_index = 4
	_measure()

## Tamanho do corpo: o topo real da arte (CharacterVisual.visual_top) ou o
## body_size do mobs.json.
func _measure() -> void:
	var enemy := get_parent()
	if enemy == null:
		return
	var mob_id := String(enemy.get("enemy_id")) if enemy.get("enemy_id") != null else ""
	var mob: Dictionary = MobDB.get_mob(mob_id) if not mob_id.is_empty() else {}
	var size: Array = mob.get("visual", {}).get("body_size", [20, 16])
	_half = Vector2(maxf(10.0, float(size[0]) / 2.0 + 3.0), maxf(9.0, float(size[1]) / 2.0 + 3.0))
	_top = -_half.y - 6.0
	var visual := enemy.get_node_or_null("Visual")
	if visual and visual.has_method("visual_top"):
		var vt := float(visual.call("visual_top"))
		if not is_nan(vt):
			_top = minf(_top, vt - 4.0)
			_half.y = maxf(_half.y, (-vt) * 0.55)

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	var pulse := 1.0 + 0.12 * sin(_t * 7.0)
	var h := _half * pulse
	# Centro do retângulo um pouco acima da origem (pés) quando há arte alta.
	var center := Vector2(0, -h.y * 0.35 + 2.0)
	var arm := minf(h.x, h.y) * 0.55
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner := center + Vector2(h.x * sx, h.y * sy)
			for col_w in [[Color(0, 0, 0, 0.7), 3.0], [COLOR, 1.5]]:
				var col: Color = col_w[0]
				var w: float = col_w[1]
				draw_line(corner, corner + Vector2(-sx * arm, 0), col, w)
				draw_line(corner, corner + Vector2(0, -sy * arm), col, w)
	# Seta acima da cabeça, balançando.
	var bob := 2.0 * sin(_t * 5.0)
	var tip := Vector2(0, _top + bob)
	var pts := PackedVector2Array([tip, tip + Vector2(-4, -5), tip + Vector2(4, -5)])
	draw_colored_polygon(pts, COLOR_IN)
	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, Color(0, 0, 0, 0.8), 1.0)
