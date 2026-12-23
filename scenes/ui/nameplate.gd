extends Control
class_name Nameplate
## Placa de um inimigo: "Nome  Nv X" + barra de vida + indicador de rank.
## Criada em RUNTIME pelo `NameplateLayer` (filho do HUD) — o enemy não
## precisa saber que ela existe. Vive em espaço de TELA (CanvasLayer do HUD)
## e segue o inimigo convertendo a posição do mundo a cada frame, por isso
## o texto fica nítido mesmo com o zoom 2x da câmera.
##
## Regras de exibição (escolhidas pela legibilidade):
##  - chefe (`rank: boss`): sempre visível;
##  - demais: visível se ferido, a até `SHOW_RANGE` px do player ou com o
##    mouse em cima. Fora disso faz fade-out (evita poluir a tela).
## Cor do nome ("con", estilo MMO) pela diferença mob.level - player.level:
##  <= -5 cinza | -4..-2 verde | -1..+1 amarelo | +2..+3 laranja | >= +4 vermelho
## v8: alvo da mira travada (grupo "target_locked", ver player.gd) fica
## sempre visível, com moldura laranja na barra e setas ao lado do nome.
## Rank: elite = estrela prateada + moldura prateada na barra;
##       boss  = estrela dourada + moldura dourada dupla + nome maior.
## A HPBar antiga do enemy.tscn fica invisível (modulate.a = 0) — a placa
## substitui.
## v9 (Agente P): sem sobreposição em grupos. A placa só calcula a âncora
## (topo da cabeça, `anchor`) e o alfa; o NameplateLayer, depois de todas,
## empilha as que colidem (para cima, `stack_offset`) e esconde
## (`suppressed`) as que passariam de `NameplateLayer.MAX_STACK_PX`. O alvo
## travado nunca é escondido nem deslocado.

const SHOW_RANGE := 180.0        # px de mundo
const HOVER_RADIUS := 26.0       # px de tela ao redor do inimigo
const FADE_SPEED := 6.0
## Velocidade (px de tela/s) do deslocamento de empilhamento.
const STACK_SPEED := 260.0

const CON_GRAY := Color(0.62, 0.62, 0.62)
const CON_GREEN := Color(0.35, 0.95, 0.35)
const CON_YELLOW := Color(1.0, 0.92, 0.3)
const CON_ORANGE := Color(1.0, 0.6, 0.2)
const CON_RED := Color(1.0, 0.28, 0.25)
const SILVER := Color(0.82, 0.86, 0.92)
const GOLD := Color(1.0, 0.8, 0.25)
const LOCK_COLOR := Color(1.0, 0.4, 0.2)

var enemy: Node2D
var stats: Node
var mob_id: String = ""
var mob_name: String = ""
var level: int = 1
var rank: String = "normal"
var hp: int = 1
var max_hp: int = 1
var dead: bool = false
## Mouse em cima (px de tela, HOVER_RADIUS) — o layout dá prioridade.
var hovered: bool = false
## Nível do player (atualizado pelo NameplateLayer).
var player_level: int = 1
## Distância do player em px de mundo (atualizado pelo NameplateLayer).
var player_distance: float = INF

## Ponto da cabeça em tela (sem o empilhamento) — calculado no _process.
var anchor: Vector2 = Vector2.ZERO
## Deslocamento para cima (px de tela) pedido pelo NameplateLayer.
var stack_target: float = 0.0
## Deslocamento atual (anda até `stack_target`, sem pulo seco).
var stack_offset: float = 0.0
## Escondida pelo NameplateLayer (muitas placas no mesmo lugar).
var suppressed: bool = false

var _alpha: float = 0.0
var _text_w: float = -1.0
var _head_offset: float = 12.0   # px de mundo acima do centro do inimigo
var _body_half_h: float = 8.0
var _offset_t: float = 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0

## Liga a placa a um inimigo (nó com `enemy_id` e filho `Stats`).
func setup(target: Node2D) -> void:
	enemy = target
	mob_id = String(target.get("enemy_id")) if target.get("enemy_id") != null else ""
	var mob := MobDB.get_mob(mob_id)
	mob_name = String(mob.get("name", mob_id.capitalize()))
	# v7: level real do mob (sorteado pela região); fallback = base do JSON.
	var real_level: Variant = target.get("level")
	level = int(real_level) if real_level != null and int(real_level) > 0 else int(mob.get("level", 1))
	rank = String(mob.get("rank", "normal"))
	var visual: Dictionary = mob.get("visual", {})
	var size: Array = visual.get("body_size", [20, 16])
	_body_half_h = float(size[1]) / 2.0
	_head_offset = _body_half_h + 4.0
	stats = target.get_node_or_null("Stats")
	if stats:
		hp = int(stats.get("hp"))
		max_hp = maxi(1, int(stats.get("max_hp")))
		stats.hp_changed.connect(_on_hp_changed)
		stats.died.connect(_on_died)
	# A placa substitui a barrinha antiga (se ainda existir).
	var old_bar := target.get_node_or_null("HPBar") as CanvasItem
	if old_bar:
		old_bar.modulate.a = 0.0

func is_boss() -> bool:
	return rank == "boss"

## Alvo da mira travada do player (v8)?
func is_locked() -> bool:
	return is_instance_valid(enemy) and enemy.is_in_group("target_locked")

func is_elite() -> bool:
	return rank == "elite"

func con_color() -> Color:
	return con_color_for(level - player_level)

static func con_color_for(diff: int) -> Color:
	if diff <= -5:
		return CON_GRAY
	if diff <= -2:
		return CON_GREEN
	if diff <= 1:
		return CON_YELLOW
	if diff <= 3:
		return CON_ORANGE
	return CON_RED

func _on_hp_changed(cur: int, mx: int) -> void:
	hp = cur
	max_hp = maxi(1, mx)
	queue_redraw()

func _on_died() -> void:
	dead = true
	visible = false

func _process(delta: float) -> void:
	if not is_instance_valid(enemy) or not enemy.is_inside_tree():
		queue_free()
		return
	if dead:
		visible = false
		return
	_offset_t -= delta
	if _offset_t <= 0.0:
		_offset_t = 0.5
		_update_head_offset()
	var xf := enemy.get_global_transform_with_canvas()
	anchor = xf * Vector2(0, -_head_offset)
	var center := xf.origin
	hovered = get_viewport().get_mouse_position().distance_to(center) <= HOVER_RADIUS
	var want := is_boss() or is_locked() or hp < max_hp or player_distance <= SHOW_RANGE or hovered
	if suppressed and not is_locked():
		want = false
	_alpha = move_toward(_alpha, 1.0 if want else 0.0, delta * FADE_SPEED)
	modulate.a = _alpha
	visible = _alpha > 0.01
	stack_offset = move_toward(stack_offset, stack_target, delta * STACK_SPEED)
	position = anchor - Vector2(0, stack_offset)
	queue_redraw()

## Quer aparecer (ou ainda está sumindo)? O layout só considera essas.
func is_shown() -> bool:
	return visible and _alpha > 0.01 and not dead

## Retângulo ocupado pelo desenho, relativo à posição da placa (px de tela).
func local_rect() -> Rect2:
	var fsize := 16 if is_boss() else 12
	var bar_w := 72.0 if is_boss() else (54.0 if is_elite() else 44.0)
	var bar_h := 6.0 if is_boss() else 4.0
	if _text_w < 0.0:
		_text_w = ThemeDB.fallback_font.get_string_size(_plate_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var half := _text_w / 2.0 + 4.0
	if is_elite() or is_boss():
		half += 14.0
	if is_locked():
		half += 10.0
	half = maxf(half, bar_w / 2.0 + 5.0)
	var base_y := -bar_h - 6.0 - (2.0 if is_boss() else 0.0)
	var top := base_y - ThemeDB.fallback_font.get_ascent(fsize) - 2.0
	return Rect2(-half, top, half * 2.0, -top + 1.0)

func _plate_text() -> String:
	return "%s  Nv %d" % [mob_name, level]

## Topo do desenho do inimigo: o maior entre o Body (mobs.json) e o topo do
## primeiro Sprite2D visível (sprite estático ou CharacterVisual do Agente A).
func _update_head_offset() -> void:
	var top := _body_half_h
	# v5: sheet PixelLab tem quadro bem maior que a arte (lobo: 76 px de
	# quadro, ~38 de bicho) — o topo do quadro deixava a placa flutuando.
	# O CharacterVisual mede o topo real da arte.
	var visual := enemy.get_node_or_null("Visual")
	if visual and visual.has_method("visual_top"):
		var vt := float(visual.call("visual_top"))
		if not is_nan(vt):
			_head_offset = maxf(top, -vt) + 3.0
			return
	for n in enemy.find_children("*", "Sprite2D", true, false):
		var sp := n as Sprite2D
		if sp.texture == null or not sp.is_visible_in_tree():
			continue
		var r := sp.get_rect()
		var to_enemy := enemy.get_global_transform().affine_inverse() * sp.get_global_transform()
		var y := (to_enemy * r.position).y
		top = maxf(top, -y)
		break
	_head_offset = top + 3.0

func _draw() -> void:
	var font := ThemeDB.fallback_font
	var fsize := 16 if is_boss() else 12
	var bar_w := 72.0 if is_boss() else (54.0 if is_elite() else 44.0)
	var bar_h := 6.0 if is_boss() else 4.0
	# Barra (embaixo, logo acima da cabeça).
	var bar := Rect2(-bar_w / 2.0, -bar_h - 2.0, bar_w, bar_h)
	draw_rect(bar.grow(1.0), Color(0, 0, 0, 0.75))
	var frac := clampf(float(hp) / float(max_hp), 0.0, 1.0)
	var fill := Color(0.3, 0.85, 0.3)
	if frac < 0.25:
		fill = Color(0.95, 0.25, 0.2)
	elif frac < 0.5:
		fill = Color(0.95, 0.75, 0.2)
	draw_rect(Rect2(bar.position, Vector2(bar_w * frac, bar_h)), fill)
	if is_elite():
		draw_rect(bar.grow(1.5), SILVER, false, 1.0)
	elif is_boss():
		draw_rect(bar.grow(1.5), GOLD, false, 1.0)
		draw_rect(bar.grow(3.0), GOLD.darkened(0.35), false, 1.0)
	if is_locked():
		draw_rect(bar.grow(2.0 if not is_boss() else 4.5), LOCK_COLOR, false, 1.5)
	# Texto: "Nome  Nv X", centralizado acima da barra.
	var text := _plate_text()
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var base_y := bar.position.y - 4.0 - (2.0 if is_boss() else 0.0)
	var pos := Vector2(-tw / 2.0, base_y)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 3, Color(0, 0, 0, 0.9))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, con_color())
	# Indicador de rank (estrela à esquerda do nome). Desenhada à mão pra não
	# depender de glifos que a fonte padrão pode não ter.
	if is_elite() or is_boss():
		var r := 6.0 if is_boss() else 4.5
		var c := Vector2(-tw / 2.0 - r - 3.0, base_y - fsize * 0.35)
		draw_star(self, c, r, GOLD if is_boss() else SILVER)
	# v8: setas apontando pro nome do alvo travado.
	if is_locked():
		var cy := base_y - fsize * 0.35
		var star_w := 14.0 if (is_elite() or is_boss()) else 0.0
		_draw_lock_arrow(Vector2(-tw / 2.0 - 4.0 - star_w, cy), 1.0)
		_draw_lock_arrow(Vector2(tw / 2.0 + 4.0, cy), -1.0)

## Setinha triangular com a ponta em `tip` (side 1 = aponta pra direita).
func _draw_lock_arrow(tip: Vector2, side: float) -> void:
	var pts := PackedVector2Array([tip, tip + Vector2(-6.0 * side, -4.0), tip + Vector2(-6.0 * side, 4.0)])
	draw_colored_polygon(pts, LOCK_COLOR)
	var ol := pts.duplicate()
	ol.append(pts[0])
	draw_polyline(ol, Color(0, 0, 0, 0.85), 1.0)

## Estrela de 5 pontas (também usada pelo minimapa/boss bar).
static func draw_star(ci: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var rr := radius if i % 2 == 0 else radius * 0.45
		var a := -PI / 2.0 + i * PI / 5.0
		pts.append(center + Vector2(cos(a), sin(a)) * rr)
	var outline := pts.duplicate()
	outline.append(pts[0])
	ci.draw_colored_polygon(pts, color)
	ci.draw_polyline(outline, Color(0, 0, 0, 0.8), 1.0)
