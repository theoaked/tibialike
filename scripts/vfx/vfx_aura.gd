extends Node2D
## Aura/status preso a um personagem (filho dele) enquanto um efeito dura:
## buffs (Grito de Guerra, Pele de Ferro, Escudo Arcano, Bênção), lentidão
## (gelo), atordoamento (Pisão) e fúria do chefe. Criado por `VFX.spawn`
## para efeitos `type: "aura"` ou `"status"` do data/vfx.json.
##
## Fica atrás do personagem (índice 0 entre os filhos: anel no chão) e tem um
## filho `Front` com z_index +1 (partículas, bolha, auréola, órbitas) que
## desenha por cima. Some (fade) quando:
##  - `params.duration` acaba;
##  - `params.mods` foi passado e o Stats do alvo não tem mais esse
##    modificador temporizado (buff expirou ou foi limpo — ex. morte);
##  - `persistent: true` (fúria): quando o alvo sai do grupo "enemy".
## Chaves do def: color, ring {radius, y, ellipse, width, dashes},
## bubble {radius, y}, halo {radius, y}, orbit {count, radius, y, texture,
## size, speed}, tint [r,g,b] (modulate do nó `Visual` do alvo enquanto
## durar), particles (bloco do VFX.make_particles, contínuo), persistent.

const FADE_TIME := 0.35
const CHECK_EVERY := 0.2

var effect_id: String = ""
var def: Dictionary = {}
var params: Dictionary = {}

var _vfx: Node
var _front: Node2D
var _particles: CPUParticles2D
var _t: float = 0.0
var _left: float = 5.0
var _check: float = 0.0
var _ending: bool = false
var _tinted: Node2D
var _old_tint := Color.WHITE
var _fade: Tween

func setup(p_id: String, p_def: Dictionary, p_params: Dictionary, vfx: Node) -> void:
	effect_id = p_id
	def = p_def
	params = p_params
	_vfx = vfx
	_left = float(params.get("duration", def.get("duration", 5.0)))

## Mesmo efeito lançado de novo: renova a duração (e os mods a vigiar).
func renew(p_params: Dictionary) -> void:
	params = p_params
	_left = float(params.get("duration", def.get("duration", 5.0)))
	if _ending:
		_ending = false
		if _fade:
			_fade.kill()
		modulate.a = 1.0
		if _particles:
			_particles.emitting = true
		_apply_tint()

func _ready() -> void:
	get_parent().move_child.call_deferred(self, 0)
	_front = Node2D.new()
	_front.name = "Front"
	_front.z_index = 1
	add_child(_front)
	_front.draw.connect(_draw_front)
	if def.has("particles"):
		var pdef: Dictionary = (def["particles"] as Dictionary).duplicate()
		pdef["one_shot"] = false
		_particles = _vfx.make_particles(pdef, params)
		_particles.local_coords = bool(pdef.get("local", true))
		_particles.position = _vfx.vec_of(pdef.get("offset", [0, 0]))
		_front.add_child(_particles)
		_particles.emitting = true
	_apply_tint()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.15)

func _apply_tint() -> void:
	if not def.has("tint"):
		return
	var visual := get_parent().get_node_or_null("Visual") as Node2D
	if visual == null:
		return
	if _tinted != visual:
		_tinted = visual
		_old_tint = visual.modulate
	visual.modulate = _vfx.color_of(def["tint"])

func _restore_tint() -> void:
	if is_instance_valid(_tinted):
		_tinted.modulate = _old_tint
	_tinted = null

func _exit_tree() -> void:
	_restore_tint()

func _process(delta: float) -> void:
	_t += delta
	if _ending:
		return
	_left -= delta
	_check -= delta
	if _check <= 0.0:
		_check = CHECK_EVERY
		if not _still_active():
			_end()
			return
	if _left <= 0.0 and not _is_persistent():
		_end()
		return
	queue_redraw()
	_front.queue_redraw()

func _still_active() -> bool:
	var owner_node := get_parent()
	if owner_node == null:
		return false
	if _is_persistent():
		return owner_node.is_in_group("enemy")
	var stats := owner_node.get_node_or_null("Stats") as Stats
	if stats and stats.is_dead:
		return false
	var mods = params.get("mods", {})
	if mods is Dictionary and not mods.is_empty() and stats:
		for entry: Dictionary in stats.get_timed_modifiers():
			if _same_mods(entry.get("mods", {}), mods):
				return true
		return false
	return true

## `persistent` só vale em inimigo (fúria do chefe): dura enquanto ele vive.
func _is_persistent() -> bool:
	return bool(def.get("persistent", false)) and get_parent() != null and get_parent().get("enemy_id") != null

func _same_mods(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		return false
	for k in a:
		if not b.has(k) or not is_equal_approx(float(a[k]), float(b[k])):
			return false
	return true

func _end() -> void:
	if _ending:
		return
	_ending = true
	if _particles:
		_particles.emitting = false
	_restore_tint()
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", 0.0, FADE_TIME)
	_fade.tween_callback(queue_free)

## Encerrado à força (teste/troca de classe).
func stop() -> void:
	_end()

# --- Desenho -------------------------------------------------------------------

func _color() -> Color:
	return _vfx.color_of(def.get("color", [1, 1, 1, 1]))

func _pulse() -> float:
	return 0.75 + 0.25 * sin(_t * float(def.get("pulse_speed", 5.0)))

## Atrás do personagem: anel no chão.
func _draw() -> void:
	if not def.has("ring"):
		return
	var ring: Dictionary = def["ring"]
	var c := _color()
	var r := float(ring.get("radius", 14.0))
	var y := float(ring.get("y", 12.0))
	var ell := float(ring.get("ellipse", 0.45))
	var w := float(ring.get("width", 1.5))
	var a := c.a * _pulse()
	draw_set_transform(Vector2(0, y), 0.0, Vector2(1.0, ell))
	draw_circle(Vector2.ZERO, r, Color(c.r, c.g, c.b, a * 0.22))
	var dashes := int(ring.get("dashes", 0))
	if dashes <= 0:
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(c.r, c.g, c.b, a), w, true)
	else:
		var spin := _t * float(ring.get("spin", 1.2))
		for i in dashes:
			var a0 := spin + TAU * float(i) / float(dashes)
			draw_arc(Vector2.ZERO, r, a0, a0 + TAU / float(dashes) * 0.6, 6, Color(c.r, c.g, c.b, a), w, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Na frente: bolha, auréola, órbitas.
func _draw_front() -> void:
	var c := _color()
	if def.has("bubble"):
		var b: Dictionary = def["bubble"]
		var r := float(b.get("radius", 16.0)) * (1.0 + 0.03 * sin(_t * 3.0))
		var center := Vector2(0, float(b.get("y", -2.0)))
		_front.draw_circle(center, r, Color(c.r, c.g, c.b, c.a * 0.12))
		_front.draw_arc(center, r, 0.0, TAU, 48, Color(c.r, c.g, c.b, c.a * 0.55), 1.0, true)
		# Brilhos girando na borda da bolha.
		for i in 3:
			var a0 := _t * 1.6 + TAU * float(i) / 3.0
			_front.draw_arc(center, r, a0, a0 + 0.7, 8, Color(1, 1, 1, c.a * 0.7), 1.5, true)
	if def.has("halo"):
		var h: Dictionary = def["halo"]
		_front.draw_set_transform(Vector2(0, float(h.get("y", -24.0)) + sin(_t * 3.0) * 0.8), 0.0, Vector2(1.0, 0.35))
		_front.draw_arc(Vector2.ZERO, float(h.get("radius", 7.0)), 0.0, TAU, 24, Color(c.r, c.g, c.b, c.a * _pulse()), 2.0, true)
		_front.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if def.has("orbit"):
		var o: Dictionary = def["orbit"]
		var tex: Texture2D = _vfx.texture(String(o.get("texture", "star")))
		var n := int(o.get("count", 3))
		var rr := float(o.get("radius", 10.0))
		var y := float(o.get("y", -22.0))
		var size := float(o.get("size", 6.0))
		for i in n:
			var ang := _t * float(o.get("speed", 4.0)) + TAU * float(i) / float(n)
			var p := Vector2(cos(ang) * rr, y + sin(ang) * rr * 0.35)
			if tex:
				_front.draw_texture_rect(tex, Rect2(p - Vector2(size, size) / 2.0, Vector2(size, size)), false, c)
			else:
				_front.draw_circle(p, size / 3.0, c)
