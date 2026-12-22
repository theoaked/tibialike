extends Node2D
## Um efeito visual de `data/vfx.json` (criado por `VFX.spawn`). Monta as
## `parts` do efeito — cada uma com `kind` e `delay` opcional — e se libera
## sozinho quando a última termina.
##
## Kinds desenhados aqui (_draw): ring, sigil, cracks, swirl, crystals,
## pillar, shadow, faller, bolt (v7: raio em zigue-zague até `params.to`,
## na cor `params.color` se vier — corrente dos lendários). Kinds com nó filho: flash (Sprite2D aditivo),
## particles (CPUParticles2D one-shot). Kinds de ação: shake (tremor),
## spawn (outro efeito, ex. a parte "no chão" de um efeito "por cima").
## Formato de cada kind: ver o cabeçalho de data/vfx.json.

var effect_id: String = ""
var def: Dictionary = {}
var params: Dictionary = {}

var _vfx: Node
var _t: float = 0.0
var _life: float = 0.5
var _pending: Array = []       # partes com nó/ação que ainda vão nascer
var _draw_parts: Array = []    # partes desenhadas no _draw
var _fallers: Array = []       # objetos caindo (kind faller)
var _serial: int = 0
var _target: Node2D

func setup(p_id: String, p_def: Dictionary, p_params: Dictionary, vfx: Node) -> void:
	effect_id = p_id
	def = p_def
	params = p_params
	_vfx = vfx
	var t = params.get("target")
	if bool(def.get("follow", false)) and t is Node2D and is_instance_valid(t):
		_target = t
	_life = 0.1
	var parts: Array = def.get("parts", [])
	for part in parts:
		if typeof(part) != TYPE_DICTIONARY:
			continue
		var kind := String(part.get("kind", ""))
		var delay := float(part.get("delay", 0.0))
		var dur := float(part.get("time", 0.4))
		match kind:
			"particles":
				dur = float(part.get("life", 0.5)) * 1.3
				_pending.append(part)
			"flash":
				_pending.append(part)
			"shake", "spawn":
				dur = 0.0
				_pending.append(part)
			"faller":
				dur = float(part.get("window", 0.0)) + float(part.get("time", 0.4)) + 0.05
				_init_faller(part)
			"cracks", "crystals", "bolt":
				_draw_parts.append(_with_seed(part))
			_:
				_draw_parts.append(part)
		_life = maxf(_life, delay + dur)
	_life += 0.05

func _with_seed(part: Dictionary) -> Dictionary:
	var p := part.duplicate()
	p["_seed"] = randi()
	return p

func _ready() -> void:
	add_to_group("vfx")
	z_index = 0 if String(def.get("layer", "top")) == "ground" else 5
	if def.has("z"):
		z_index = int(def["z"])
	if _vfx:
		_vfx._effect_started()
		_serial = _vfx.map_serial()
	tree_exited.connect(func():
		if is_instance_valid(_vfx):
			_vfx._effect_finished())
	_process_pending()

func _process(delta: float) -> void:
	_t += delta
	if _vfx and _vfx.map_serial() != _serial:
		queue_free()
		return
	if _target:
		if is_instance_valid(_target) and _target.is_inside_tree():
			global_position = _target.global_position
		else:
			_target = null
	_process_pending()
	_tick_fallers()
	if _t >= _life:
		queue_free()
		return
	queue_redraw()

func _process_pending() -> void:
	if _pending.is_empty():
		return
	var still: Array = []
	for part: Dictionary in _pending:
		if _t + 0.0001 < float(part.get("delay", 0.0)):
			still.append(part)
			continue
		match String(part.get("kind", "")):
			"particles":
				var p: CPUParticles2D = _vfx.make_particles(part, params)
				p.position = _vfx.vec_of(part.get("offset", [0, 0]))
				add_child(p)
				p.emitting = true
			"flash":
				_make_flash(part)
			"shake":
				_vfx.screen_shake(float(part.get("strength", 2.0)), float(part.get("time", 0.2)))
			"spawn":
				_vfx.spawn(String(part.get("id", "")), global_position + _vfx.vec_of(part.get("offset", [0, 0])), params)
	_pending = still

func _make_flash(part: Dictionary) -> void:
	var spr := Sprite2D.new()
	spr.texture = _vfx.texture(String(part.get("texture", "glow")))
	if spr.texture == null:
		return
	spr.material = _vfx.additive_material()
	spr.position = _vfx.vec_of(part.get("offset", [0, 0]))
	var c: Color = _vfx.color_of(part.get("color", [1, 1, 1, 1]))
	spr.modulate = c
	var size := _radius(part, "size", 32.0)
	var tex_w := float(spr.texture.get_width())
	var s0 := size * float(part.get("from", 0.5)) / tex_w
	var s1 := size / tex_w
	spr.scale = Vector2(s0, s0 * float(part.get("ellipse", 1.0)))
	add_child(spr)
	var dur := float(part.get("time", 0.25))
	var tw := spr.create_tween()
	tw.set_parallel(true)
	tw.tween_property(spr, "scale", Vector2(s1, s1 * float(part.get("ellipse", 1.0))), dur * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(spr, "modulate:a", 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

## Raio de uma parte: `<key>` fixo ou `<key>_mult` × params.radius.
func _radius(part: Dictionary, key: String, fallback: float) -> float:
	if part.has(key + "_mult") and params.has("radius"):
		return float(params["radius"]) * float(part[key + "_mult"])
	return float(part.get(key, fallback))

# --- Objetos caindo (meteoro, chuva de flechas) -------------------------------

func _init_faller(part: Dictionary) -> void:
	var count := clampi(int(part.get("count", 1)), 1, 24)
	var area := _radius(part, "radius", 0.0)
	var window := float(part.get("window", 0.0))
	var delay := float(part.get("delay", 0.0))
	var height := float(part.get("height", 180.0))
	var drift := float(part.get("drift", 0.0))
	for i in count:
		var land := Vector2.ZERO
		if count > 1 and area > 0.0:
			# Distribuição uniforme no disco.
			land = Vector2.from_angle(randf() * TAU) * sqrt(randf()) * area * 0.95
		var start_t := delay + (window * float(i) / float(maxi(1, count - 1)) if count > 1 else 0.0)
		start_t += randf_range(0.0, window * 0.15)
		_fallers.append({
			"part": part,
			"land": land,
			"from": land + Vector2(drift, -height),
			"start": start_t,
			"time": float(part.get("time", 0.4)),
			"done": false,
			"trail": null,
		})

func _tick_fallers() -> void:
	for f: Dictionary in _fallers:
		if f["done"]:
			continue
		var k := (_t - float(f["start"])) / float(f["time"])
		if k < 0.0:
			continue
		var part: Dictionary = f["part"]
		var pos: Vector2 = (f["from"] as Vector2).lerp(f["land"], clampf(k * k, 0.0, 1.0))
		if f["trail"] == null and part.has("trail"):
			var tr: CPUParticles2D = _vfx.make_particles(part["trail"], params)
			tr.one_shot = false
			tr.local_coords = false
			tr.explosiveness = 0.0
			add_child(tr)
			tr.position = pos
			tr.emitting = true
			f["trail"] = tr
		var tr2 = f["trail"]
		if tr2 is CPUParticles2D and is_instance_valid(tr2):
			(tr2 as CPUParticles2D).position = pos
		if k >= 1.0:
			f["done"] = true
			if tr2 is CPUParticles2D and is_instance_valid(tr2):
				(tr2 as CPUParticles2D).emitting = false
			var impact := String(part.get("impact", ""))
			if not impact.is_empty():
				_vfx.spawn(impact, global_position + (f["land"] as Vector2), params)
			if part.has("shake"):
				_vfx.screen_shake(float(part["shake"]), 0.25)

# --- Desenho -------------------------------------------------------------------

func _draw() -> void:
	for part: Dictionary in _draw_parts:
		var delay := float(part.get("delay", 0.0))
		var dur := maxf(0.01, float(part.get("time", 0.4)))
		var k := (_t - delay) / dur
		if k < 0.0 or k > 1.0:
			continue
		var c: Color = _vfx.color_of(part.get("color", [1, 1, 1, 1]))
		if params.get("color") is Color and bool(part.get("param_color", false)):
			var pc: Color = params["color"]
			c = Color(pc.r, pc.g, pc.b, c.a)
		var ell := float(part.get("ellipse", 1.0))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, ell))
		match String(part.get("kind", "")):
			"ring":
				_draw_ring(part, k, c)
			"sigil":
				_draw_sigil(part, k, c)
			"cracks":
				_draw_cracks(part, k, c)
			"swirl":
				_draw_swirl(part, k, c)
			"crystals":
				_draw_crystals(part, k, c)
			"shadow":
				_draw_shadow(part, k, c)
			"pillar":
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				_draw_pillar(part, k, c)
			"bolt":
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				_draw_bolt(part, k, c)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_fallers()

## Raio da origem até `params.to` (global): zigue-zague que treme (novo
## desenho a cada `flicker` s), mais fino e transparente no fim. Chaves:
## width, segments, jitter, flicker, param_color (usa params.color).
func _draw_bolt(part: Dictionary, k: float, c: Color) -> void:
	var to_v = params.get("to")
	if not (to_v is Vector2):
		return
	var end: Vector2 = (to_v as Vector2) - global_position
	var segs := maxi(2, int(part.get("segments", 6)))
	var jitter := float(part.get("jitter", 5.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(part.get("_seed", 0)) + int(_t / maxf(0.01, float(part.get("flicker", 0.05))))
	var normal := end.orthogonal().normalized()
	var pts := PackedVector2Array([Vector2.ZERO])
	for i in range(1, segs):
		var f := float(i) / float(segs)
		pts.append(end * f + normal * rng.randf_range(-jitter, jitter))
	pts.append(end)
	var a := c.a * (1.0 - k * k)
	var w := float(part.get("width", 2.0))
	draw_polyline(pts, Color(c.r, c.g, c.b, a * 0.45), w * 2.5, true)
	draw_polyline(pts, Color(c.r, c.g, c.b, a), w, true)
	draw_polyline(pts, Color(1, 1, 1, a), maxf(1.0, w * 0.4), true)

func _ease_out(k: float) -> float:
	return 1.0 - (1.0 - k) * (1.0 - k)

func _draw_ring(part: Dictionary, k: float, c: Color) -> void:
	var r := _radius(part, "radius", 40.0) * lerpf(float(part.get("from", 0.2)), 1.0, _ease_out(k))
	var a := c.a * (1.0 - k)
	var w := float(part.get("width", 3.0)) * lerpf(1.0, 0.4, k)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(c.r, c.g, c.b, a), w, true)
	var fill := float(part.get("fill", 0.0))
	if fill > 0.0:
		draw_circle(Vector2.ZERO, r, Color(c.r, c.g, c.b, a * fill))

## Círculo de conjuração: dois anéis, estrela interna e marcas que giram.
func _draw_sigil(part: Dictionary, k: float, c: Color) -> void:
	var r := _radius(part, "radius", 18.0)
	var appear := clampf(k / 0.25, 0.0, 1.0)
	var fade := 1.0 - clampf((k - 0.6) / 0.4, 0.0, 1.0)
	var a := c.a * appear * fade
	r *= lerpf(0.6, 1.0, _ease_out(appear))
	var spin := float(part.get("spin", 1.5)) * _t
	var col := Color(c.r, c.g, c.b, a)
	draw_circle(Vector2.ZERO, r, Color(c.r, c.g, c.b, a * 0.18))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, col, 1.5, true)
	draw_arc(Vector2.ZERO, r * 0.78, 0.0, TAU, 32, Color(c.r, c.g, c.b, a * 0.8), 1.0, true)
	var pts := int(part.get("points", 6))
	var step := 2 if pts >= 5 else 1
	for i in pts:
		var a1 := spin + TAU * float(i) / float(pts)
		var a2 := spin + TAU * float(i + step) / float(pts)
		draw_line(Vector2.from_angle(a1) * r * 0.78, Vector2.from_angle(a2) * r * 0.78, Color(c.r, c.g, c.b, a * 0.9), 1.0, true)
	for i in 12:
		var ang := -spin * 0.7 + TAU * float(i) / 12.0
		draw_line(Vector2.from_angle(ang) * r, Vector2.from_angle(ang) * (r + 3.0), col, 1.5, true)

## Rachaduras no chão: linhas quebradas saindo do centro.
func _draw_cracks(part: Dictionary, k: float, c: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(part["_seed"])
	var r := _radius(part, "radius", 60.0)
	var grow := clampf(k / 0.15, 0.0, 1.0)
	var a := c.a * (1.0 - clampf((k - 0.5) / 0.5, 0.0, 1.0))
	var n := int(part.get("count", 7))
	for i in n:
		var ang := TAU * float(i) / float(n) + rng.randf_range(-0.3, 0.3)
		var length := r * rng.randf_range(0.5, 1.0) * grow
		var prev := Vector2.ZERO
		var segs := 4
		for s in segs:
			var d := length * float(s + 1) / float(segs)
			var cur := Vector2.from_angle(ang + rng.randf_range(-0.35, 0.35)) * d
			var w := lerpf(3.0, 1.0, float(s) / float(segs))
			draw_line(prev, cur, Color(c.r, c.g, c.b, a), w, true)
			prev = cur

## Redemoinho: arcos em crescente girando em volta do centro.
func _draw_swirl(part: Dictionary, k: float, c: Color) -> void:
	var r := _radius(part, "radius", 60.0)
	var arcs := int(part.get("arcs", 3))
	var turns := float(part.get("turns", 1.5))
	var base_ang := turns * TAU * _ease_out(k)
	var a := c.a * (1.0 - k * k)
	for i in arcs:
		var rr := r * lerpf(0.45, 1.0, float(i + 1) / float(arcs)) * lerpf(0.6, 1.0, _ease_out(k))
		var start := base_ang + TAU * float(i) / float(arcs)
		var span := float(part.get("span", 2.0))
		var segs := 14
		for s in segs:
			var f0 := float(s) / float(segs)
			var f1 := float(s + 1) / float(segs)
			var p0 := Vector2.from_angle(start - span * f0) * rr
			var p1 := Vector2.from_angle(start - span * f1) * rr
			var w := lerpf(5.0, 0.5, f0)
			draw_line(p0, p1, Color(c.r, c.g, c.b, a * (1.0 - f0)), w, true)

## Cristais de gelo que brotam do chão em volta e somem.
func _draw_crystals(part: Dictionary, k: float, c: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(part["_seed"])
	var r := _radius(part, "radius", 60.0)
	var n := int(part.get("count", 10))
	var a := c.a * (1.0 - clampf((k - 0.6) / 0.4, 0.0, 1.0))
	for i in n:
		var ang := TAU * float(i) / float(n) + rng.randf_range(-0.25, 0.25)
		var pos := Vector2.from_angle(ang) * r * rng.randf_range(0.45, 1.0)
		var h := rng.randf_range(7.0, 14.0) * clampf((k - float(i) * 0.01) / 0.15, 0.0, 1.0)
		var w := h * 0.35
		var tilt := rng.randf_range(-0.35, 0.35)
		var up := Vector2(sin(tilt), -cos(tilt))
		var side := Vector2(-up.y, up.x)
		var poly := PackedVector2Array([pos - side * w, pos + up * h, pos + side * w, pos + up * h * -0.2])
		if h > 0.5:
			draw_colored_polygon(poly, Color(c.r, c.g, c.b, a * 0.75))
			draw_polyline(PackedVector2Array([pos - side * w, pos + up * h, pos + side * w]), Color(1, 1, 1, a), 1.0, true)

## Sombra de aviso no chão (meteoro): cresce e escurece até o impacto.
func _draw_shadow(part: Dictionary, k: float, c: Color) -> void:
	var r := _radius(part, "radius", 30.0) * lerpf(0.25, 1.0, k)
	draw_circle(Vector2.ZERO, r, Color(c.r, c.g, c.b, c.a * lerpf(0.2, 1.0, k)))
	draw_arc(Vector2.ZERO, _radius(part, "radius", 30.0), 0.0, TAU, 40, Color(c.r, c.g, c.b, c.a * 0.8), 1.0, true)

## Coluna de luz (curas): faixa vertical com alfa caindo pra cima.
func _draw_pillar(part: Dictionary, k: float, c: Color) -> void:
	var h := float(part.get("height", 60.0))
	var w := float(part.get("width", 16.0)) * (1.0 - k * 0.7)
	var a := c.a * sin(k * PI)
	var bottom := float(part.get("bottom", 8.0))
	var pts := PackedVector2Array([Vector2(-w / 2, bottom), Vector2(w / 2, bottom), Vector2(w / 4, bottom - h), Vector2(-w / 4, bottom - h)])
	var cols := PackedColorArray([Color(c.r, c.g, c.b, a), Color(c.r, c.g, c.b, a), Color(c.r, c.g, c.b, 0.0), Color(c.r, c.g, c.b, 0.0)])
	draw_polygon(pts, cols)

func _draw_fallers() -> void:
	for f: Dictionary in _fallers:
		if f["done"]:
			continue
		var k := (_t - float(f["start"])) / float(f["time"])
		if k < 0.0 or k > 1.0:
			continue
		var part: Dictionary = f["part"]
		var from: Vector2 = f["from"]
		var land: Vector2 = f["land"]
		var pos := from.lerp(land, k * k)
		var dir := (land - from).normalized()
		# Sombrinha no ponto de queda (cresce conforme o objeto desce).
		if bool(part.get("ground_shadow", true)):
			draw_set_transform(land, 0.0, Vector2(1.0, 0.5))
			draw_circle(Vector2.ZERO, float(part.get("shadow_size", 4.0)) * lerpf(0.4, 1.0, k), Color(0, 0, 0, 0.35 * k))
		var c: Color = _vfx.color_of(part.get("color", [1, 1, 1, 1]))
		var size := float(part.get("size", 16.0))
		if part.has("glow"):
			var g: Texture2D = _vfx.texture("glow")
			if g:
				var gs := float(part["glow"])
				draw_set_transform(pos, 0.0, Vector2.ONE)
				draw_texture_rect(g, Rect2(-gs / 2, -gs / 2, gs, gs), false, c)
		var tex: Texture2D = _vfx.texture(String(part.get("sprite", "soft")))
		if tex:
			var s := size / float(maxi(tex.get_width(), tex.get_height()))
			draw_set_transform(pos, dir.angle() + float(part.get("sprite_angle", 0.0)), Vector2(s, s))
			draw_texture(tex, -tex.get_size() / 2.0, Color(1, 1, 1, 1) if part.has("glow") else c)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
