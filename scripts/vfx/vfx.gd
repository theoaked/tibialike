extends Node
## Autoload `VFX` — efeitos visuais de magias e combate (contrato em
## docs/roadmap_v4.md). Tudo é só visual: nada aqui muda dano, custo,
## cooldown ou posição física de ninguém.
##
## API:
##  - `spawn(effect_id, pos, params := {})` cria o efeito `effect_id` de
##    `data/vfx.json` na posição global `pos`. Id vazio/desconhecido → não faz
##    nada (retorna null). `params` opcionais:
##      `radius` (float, magias de área), `dir` (Vector2, mira/direção),
##      `target` (Node2D que o efeito segue: aura/status/cura),
##      `duration` (aura/status), `mods` (Dictionary do buff — a aura some
##      quando o Stats do alvo não tem mais esse modificador temporizado).
##  - `damage_number(pos, amount, kind)` número flutuante
##    (`kind`: "normal" | "crit" | "heal" | "player_hit").
##  - `screen_shake(strength, duration)` tremor da câmera atual.
##  - `spell_vfx(spell_id_ou_dict, fase)` id do efeito da fase de uma magia
##    (campo `vfx` do spells.json: cast/trail/impact/area/self/aura/status).
##  - `attach_trail(effect_id, node)` / `detach_trail(node)` rastro de
##    partículas de projétil (o rastro sobrevive ao projétil e some sozinho).
##  - `mark_hit_crit(target, crit)` o próximo número de dano do alvo usa
##    esse crítico (projéteis: o dano é sorteado no lançamento).
##  - `mark_hit_element(target, element)` (v7, lendários) o próximo número
##    de dano do alvo sai na cor do elemento (ItemEffects.ELEMENTS) e a
##    faísca vira `hit_<elemento>`; `mark_hit_dot(target)` = número menor
##    (tique de queimadura/veneno).
##
## Números de dano/cura, faísca de acerto, "tranco" visual, morte de chefe:
## ligados sozinhos — observamos todo `Stats` que entra na árvore
## (SceneTree.node_added) e escutamos `damaged`/`healed`/`died`. O Stats não
## sabe que o VFX existe.
##
## Tremor de tela: desligue com `VFX.screen_shake_enabled = false` ou com a
## configuração de projeto `game/vfx/screen_shake = false`.

const DATA_PATH := "res://data/vfx.json"
const EffectScript := preload("res://scripts/vfx/vfx_effect.gd")
const AuraScript := preload("res://scripts/vfx/vfx_aura.gd")
const NumberScript := preload("res://scripts/vfx/damage_number.gd")

## Teto de efeitos simultâneos (fora números/auras). Acima disso, efeitos
## novos são ignorados — melhor perder uma faísca do que travar o jogo.
const MAX_ACTIVE := 140
const MAX_NUMBERS := 40
## z_index dos efeitos "por cima" (no Main) e dos números.
const Z_TOP := 5
const Z_NUMBERS := 20
## Altura mínima (px) acima da origem do personagem onde nascem os números.
## v6: com sheet PixelLab o número nasce acima do topo real da arte
## (`CharacterVisual.visual_top()` + NUMBER_HEAD_GAP) — chefes de 48 px
## ficavam com o número no meio do corpo.
const NUMBER_HEIGHT := 20.0
const NUMBER_HEAD_GAP := 4.0
## QA v6: inimigo tem placa de nome (HUD, por cima do mundo) logo acima da
## cabeça — ~11 px de mundo (barra + nome; chefe ~16). O número nasce acima
## dela para não ficar escondido atrás da placa.
const NUMBER_PLATE_GAP := 18.0
const NUMBER_BOSS_PLATE_GAP := 23.0
const NUMBER_STACK_TIME := 0.35
## "Tranco" visual do alvo atingido (px / s). Só mexe no nó `Visual`.
const KNOCK_DIST := 3.0
const KNOCK_TIME := 0.12

var screen_shake_enabled: bool = true

var _effects: Dictionary = {}
var _projectile_defaults: Dictionary = {}
var _tex_cache: Dictionary = {}
var _add_material: CanvasItemMaterial
var _active: int = 0
## Total de efeitos criados desde o boot (teste/depuração).
var spawn_count: int = 0
var _numbers: Array = []
# Troca de mapa invalida efeitos com atraso (não nascem no mapa novo).
var _map_serial: int = 0

var _shake_strength: float = 0.0
var _shake_time: float = 0.0
var _shake_total: float = 0.0
var _shake_camera: Camera2D
var _shake_base := Vector2.ZERO

func _ready() -> void:
	_load_data()
	screen_shake_enabled = bool(ProjectSettings.get_setting("game/vfx/screen_shake", true))
	_add_material = CanvasItemMaterial.new()
	_add_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	get_tree().node_added.connect(_on_node_added)
	EventBus.map_changed.connect(_on_map_changed)

func _load_data() -> void:
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		push_warning("VFX: não consegui abrir %s — sem efeitos." % DATA_PATH)
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("VFX: %s inválido — sem efeitos." % DATA_PATH)
		return
	_effects = parsed.get("effects", {})
	_projectile_defaults = parsed.get("projectiles", {})

# --- API ---------------------------------------------------------------------

func has_effect(effect_id: String) -> bool:
	return _effects.has(effect_id)

func get_effect(effect_id: String) -> Dictionary:
	return _effects.get(effect_id, {})

func effect_ids() -> Array:
	return _effects.keys()

## Id do efeito de uma fase de magia ("" se não houver). Aceita o id da
## magia ou o próprio Dictionary do spells.json.
func spell_vfx(spell, phase: String) -> String:
	var spell_dict: Dictionary = spell if spell is Dictionary else (SpellDB.get_spell(String(spell)) if SpellDB.has_spell(String(spell)) else {})
	var v = spell_dict.get("vfx", {})
	if typeof(v) != TYPE_DICTIONARY:
		return ""
	return String(v.get(phase, ""))

## Efeitos padrão de projéteis sem magia (inimigos), por `fx_id`.
func projectile_vfx(fx_id: String) -> Dictionary:
	return _projectile_defaults.get(fx_id, {})

func spawn(effect_id: String, pos: Vector2, params: Dictionary = {}) -> Node:
	if effect_id.is_empty() or not _effects.has(effect_id):
		return null
	var def: Dictionary = _effects[effect_id]
	var type := String(def.get("type", "effect"))
	match type:
		"aura", "status":
			return _spawn_aura(effect_id, def, pos, params)
		"trail":
			var t = params.get("target")
			if t is Node2D and is_instance_valid(t):
				attach_trail(effect_id, t)
			return null
		_:
			if _active >= MAX_ACTIVE:
				return null
			var parent := _layer(String(def.get("layer", "top")))
			if parent == null:
				return null
			var fx := EffectScript.new()
			fx.setup(effect_id, def, params, self)
			# Posição ANTES do add_child: o _ready já cria partes ("spawn").
			if parent is Node2D:
				fx.position = (parent as Node2D).to_local(pos)
			parent.add_child(fx)
			spawn_count += 1
			if String(def.get("layer", "top")) == "ground":
				place_on_ground(fx)
			fx.global_position = pos
			return fx

## Número flutuante. `kind`: normal | crit | heal | player_hit | dot.
## `color` (alfa > 0) substitui a cor do estilo (dano elemental).
func damage_number(pos: Vector2, amount: int, kind: String = "normal", color: Color = Color(0, 0, 0, 0)) -> Node:
	var parent := _layer("top")
	if parent == null:
		return null
	_numbers = _numbers.filter(func(n): return is_instance_valid(n))
	if _numbers.size() >= MAX_NUMBERS:
		var oldest: Node = _numbers.pop_front()
		oldest.queue_free()
	var n := NumberScript.new()
	n.setup(amount, kind, color)
	n.z_index = Z_NUMBERS
	n.add_to_group("vfx")
	parent.add_child(n)
	n.global_position = pos + Vector2(randf_range(-2.0, 2.0), 0.0)
	_numbers.append(n)
	return n

func screen_shake(strength: float, duration: float) -> void:
	if not screen_shake_enabled or strength <= 0.0 or duration <= 0.0:
		return
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	if _shake_camera != cam or _shake_time <= 0.0:
		_restore_camera()
		_shake_camera = cam
		_shake_base = cam.offset
	# Tremores se combinam até um teto (vários impactos seguidos não explodem).
	var current := _shake_strength * (_shake_time / maxf(_shake_total, 0.001)) if _shake_time > 0.0 else 0.0
	_shake_strength = minf(maxf(current, strength) + 0.3 * minf(current, strength), 8.0)
	_shake_time = maxf(_shake_time, duration)
	_shake_total = _shake_time

## Marca o crítico do próximo número de dano do alvo (Projectile chama
## antes do take_damage: o crítico foi sorteado no lançamento).
func mark_hit_crit(target: Node, crit: bool) -> void:
	if is_instance_valid(target):
		target.set_meta("_vfx_crit", crit)

## Elemento do próximo dano do alvo (cor do número + faísca do elemento).
func mark_hit_element(target: Node, element: String) -> void:
	if is_instance_valid(target) and not element.is_empty():
		target.set_meta("_vfx_element", element)

## O próximo dano do alvo é um tique de efeito (número menor, sem faísca).
func mark_hit_dot(target: Node) -> void:
	if is_instance_valid(target):
		target.set_meta("_vfx_dot", true)

## Rastro de partículas que segue `node` (local_coords = false: as
## partículas ficam no mundo enquanto o nó anda). Um rastro por nó.
func attach_trail(effect_id: String, node: Node2D) -> Node:
	if not _effects.has(effect_id) or not is_instance_valid(node):
		return null
	if node.has_node("VFXTrail"):
		return null
	spawn_count += 1
	var def: Dictionary = _effects[effect_id]
	var holder := Node2D.new()
	holder.name = "VFXTrail"
	holder.set_meta("life", float(def.get("life", 0.4)))
	if def.has("glow"):
		var g: Dictionary = def["glow"]
		var spr := Sprite2D.new()
		spr.name = "Glow"
		spr.texture = texture("glow")
		spr.modulate = color_of(g.get("color", [1, 1, 1, 0.6]))
		var s := float(g.get("size", 24.0)) / 64.0
		spr.scale = Vector2(s, s)
		spr.material = _add_material
		spr.z_index = -1
		holder.add_child(spr)
	var pdef := def.duplicate()
	pdef["one_shot"] = false
	var p := make_particles(pdef, {})
	p.local_coords = false
	holder.add_child(p)
	node.add_child(holder)
	p.emitting = true
	return holder

## Solta o rastro do nó que vai sumir: as partículas já emitidas terminam
## o voo no lugar e o nó se libera sozinho.
func detach_trail(node: Node) -> void:
	if not is_instance_valid(node):
		return
	var holder := node.get_node_or_null("VFXTrail") as Node2D
	if holder == null:
		return
	var parent := node.get_parent()
	if parent == null:
		holder.queue_free()
		return
	var gpos := holder.global_position
	node.remove_child(holder)
	var glow := holder.get_node_or_null("Glow")
	if glow:
		glow.queue_free()
	holder.add_to_group("vfx")
	parent.add_child(holder)
	holder.global_position = gpos
	for c in holder.get_children():
		if c is CPUParticles2D:
			(c as CPUParticles2D).emitting = false
	# Timer filho: se o holder for liberado antes (troca de mapa), vai junto.
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = float(holder.get_meta("life", 0.4)) + 0.1
	timer.autostart = true
	timer.timeout.connect(holder.queue_free)
	holder.add_child(timer)

# --- Utilitários pros scripts de efeito --------------------------------------

## Textura de partícula: nome curto (`soft`, `spark`, `star`, `plus`,
## `shard`, `smoke`, `rock`, `ring`, `glow` → assets/vfx/<nome>.png) ou
## caminho `res://...`. Ausente → null (a partícula vira quadradinho).
func texture(name: String) -> Texture2D:
	if name.is_empty():
		return null
	if _tex_cache.has(name):
		return _tex_cache[name]
	var path := name if name.begins_with("res://") else "res://assets/vfx/%s.png" % name
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_tex_cache[name] = tex
	return tex

func additive_material() -> CanvasItemMaterial:
	return _add_material

func color_of(arr) -> Color:
	if arr is Color:
		return arr
	if arr is Array and arr.size() >= 3:
		return Color(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]) if arr.size() > 3 else 1.0)
	return Color.WHITE

func vec_of(arr, fallback := Vector2.ZERO) -> Vector2:
	if arr is Vector2:
		return arr
	if arr is Array and arr.size() >= 2:
		return Vector2(float(arr[0]), float(arr[1]))
	return fallback

## Monta um CPUParticles2D a partir de um bloco de partículas do vfx.json.
## Chaves: texture, amount, life, speed [min,max], spread (graus),
## direction ("param" = params.dir, "up", "down" ou [x,y]), gravity [x,y],
## scale [min,max], color, color_end, additive, emission ("point" | "circle"
## | "ring" | "rect"), emission_radius / emission_radius_mult (× params.radius),
## rect [w,h], damping, align, orbit, radial_accel, spin, explosiveness,
## hue (variação), one_shot.
func make_particles(def: Dictionary, params: Dictionary) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = clampi(int(def.get("amount", 12)), 1, 64)
	p.lifetime = maxf(0.05, float(def.get("life", 0.5)))
	p.one_shot = bool(def.get("one_shot", true))
	p.explosiveness = float(def.get("explosiveness", 0.9 if p.one_shot else 0.0))
	p.randomness = 0.5
	p.texture = texture(String(def.get("texture", "soft")))
	p.local_coords = bool(def.get("local", false))
	var dir_v = def.get("direction", "up")
	var dir := Vector2.UP
	if dir_v is String:
		match dir_v:
			"param":
				dir = vec_of(params.get("dir", Vector2.RIGHT), Vector2.RIGHT)
				if dir.length() < 0.001:
					dir = Vector2.RIGHT
			"back":
				dir = -vec_of(params.get("dir", Vector2.RIGHT), Vector2.RIGHT)
			"down":
				dir = Vector2.DOWN
			"right":
				dir = Vector2.RIGHT
			_:
				dir = Vector2.UP
	else:
		dir = vec_of(dir_v, Vector2.UP)
	p.direction = dir.normalized()
	p.spread = float(def.get("spread", 180.0))
	p.gravity = vec_of(def.get("gravity", [0, 0]))
	var sp := vec_of(def.get("speed", [20, 60]))
	p.initial_velocity_min = sp.x
	p.initial_velocity_max = sp.y
	var sc := vec_of(def.get("scale", [0.3, 0.6]))
	p.scale_amount_min = sc.x
	p.scale_amount_max = sc.y
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, float(def.get("scale_end", 0.3))))
	p.scale_amount_curve = curve
	var c := color_of(def.get("color", [1, 1, 1, 1]))
	var c_end: Color = color_of(def["color_end"]) if def.has("color_end") else Color(c.r, c.g, c.b, 0.0)
	var grad := Gradient.new()
	grad.set_color(0, c)
	grad.set_color(1, c_end)
	p.color_ramp = grad
	var dmp := float(def.get("damping", 0.0))
	p.damping_min = dmp
	p.damping_max = dmp
	var orbit := float(def.get("orbit", 0.0))
	p.orbit_velocity_min = orbit * 0.8
	p.orbit_velocity_max = orbit
	var radial := float(def.get("radial_accel", 0.0))
	p.radial_accel_min = radial
	p.radial_accel_max = radial
	var spin := float(def.get("spin", 0.0))
	p.angular_velocity_min = -spin
	p.angular_velocity_max = spin
	p.angle_min = 0.0
	p.angle_max = 360.0 if spin != 0.0 else 0.0
	p.hue_variation_min = -float(def.get("hue", 0.0))
	p.hue_variation_max = float(def.get("hue", 0.0))
	p.particle_flag_align_y = bool(def.get("align", false))
	if p.particle_flag_align_y:
		p.angle_max = 0.0
	var radius := float(def.get("emission_radius", 0.0))
	if def.has("emission_radius_mult") and params.has("radius"):
		radius = float(params["radius"]) * float(def["emission_radius_mult"])
	match String(def.get("emission", "point" if radius <= 0.0 else "circle")):
		"circle":
			p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
			p.emission_sphere_radius = maxf(radius, 0.5)
		"ring":
			p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE_SURFACE
			p.emission_sphere_radius = maxf(radius, 0.5)
		"rect":
			p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
			p.emission_rect_extents = vec_of(def.get("rect", [8, 8])) / 2.0
		_:
			p.emission_shape = CPUParticles2D.EMISSION_SHAPE_POINT
	if bool(def.get("additive", false)):
		p.material = _add_material
	return p

## Quantos efeitos estão vivos (teste/depuração).
func active_count() -> int:
	return _active

func _effect_started() -> void:
	_active += 1

func _effect_finished() -> void:
	_active = maxi(0, _active - 1)

func map_serial() -> int:
	return _map_serial

## Onde pendurar o efeito. "top": filho do Main (desenhado por cima dos
## personagens; o WorldManager limpa na troca de mapa). "ground": dentro do
## mapa atual logo depois das camadas de tile (por baixo dos personagens).
func _layer(kind: String) -> Node:
	var tree := get_tree()
	var main: Node = tree.current_scene
	if main == null:
		return null
	if kind == "ground":
		var world := main.get_node_or_null("World")
		if world:
			return world
	return main

## Posiciona um efeito "ground" logo após as camadas de tile do mapa.
func place_on_ground(fx: Node) -> void:
	var world := fx.get_parent()
	if world == null or world.name != "World":
		return
	var idx := 0
	for c in world.get_children():
		if c == fx:
			continue
		if c is TileMapLayer or c.get_child_count() > 0 and c.get_child(0) is TileMapLayer:
			idx = c.get_index() + 1
	world.move_child(fx, mini(idx, world.get_child_count() - 1))

func _spawn_aura(effect_id: String, def: Dictionary, pos: Vector2, params: Dictionary) -> Node:
	var target = params.get("target")
	if not (target is Node2D) or not is_instance_valid(target):
		return null
	var tnode := target as Node2D
	# Mesmo efeito de novo no mesmo alvo: renova em vez de empilhar.
	var key := "VFXAura_" + effect_id
	var existing := tnode.get_node_or_null(key)
	if existing and existing.has_method("renew"):
		existing.renew(params)
		return existing
	# Efeito de "entrada" opcional (ex. explosão vermelha da fúria).
	if def.has("on_start"):
		spawn(String(def["on_start"]), tnode.global_position, params)
	var aura := AuraScript.new()
	spawn_count += 1
	aura.name = key
	aura.setup(effect_id, def, params, self)
	tnode.add_child(aura)
	return aura

# --- Ligações automáticas (números de dano, faíscas, morte) ------------------

func _on_node_added(node: Node) -> void:
	if node is Stats:
		var st := node as Stats
		st.damaged.connect(_on_stats_damaged.bind(st))
		st.healed.connect(_on_stats_healed.bind(st))
		st.died.connect(_on_stats_died.bind(st))

func _on_stats_damaged(amount: int, source: Node, st: Stats) -> void:
	if not is_instance_valid(st):
		return
	var who := st.get_parent() as Node2D
	if who == null or not who.is_inside_tree():
		return
	var pos := who.global_position
	var away := Vector2.ZERO
	if is_instance_valid(source) and source is Node2D:
		away = (pos - (source as Node2D).global_position).normalized()
	if who.is_in_group("player"):
		damage_number(_number_pos(who), amount, "player_hit")
		spawn("hit_player", pos, {"dir": away})
		_knock(who, away)
		return
	var element := ""
	if who.has_meta("_vfx_element"):
		element = String(who.get_meta("_vfx_element"))
		who.remove_meta("_vfx_element")
	var dot := false
	if who.has_meta("_vfx_dot"):
		dot = true
		who.remove_meta("_vfx_dot")
	var ecolor := ItemEffects.element_color(element)
	var crit := false
	if who.has_meta("_vfx_crit"):
		crit = bool(who.get_meta("_vfx_crit"))
		who.remove_meta("_vfx_crit")
	elif is_instance_valid(source):
		var sst := source.get_node_or_null("Stats") as Stats
		crit = sst != null and sst.last_hit_crit
	if dot:
		damage_number(_number_pos(who), amount, "dot", ecolor)
		return
	damage_number(_number_pos(who), amount, "crit" if crit else "normal", ecolor)
	var hit_id := "hit_crit" if crit else "hit_spark"
	if not element.is_empty():
		var eid := String(ItemEffects.ELEMENTS.get(element, {}).get("hit", ""))
		if has_effect(eid):
			hit_id = eid
			if crit:
				spawn("hit_crit", pos, {"dir": away})
	spawn(hit_id, pos, {"dir": away})
	_knock(who, away)
	if crit:
		screen_shake(1.5, 0.12)

func _on_stats_healed(amount: int, st: Stats) -> void:
	if not is_instance_valid(st):
		return
	var who := st.get_parent() as Node2D
	if who == null or not who.is_inside_tree():
		return
	damage_number(_number_pos(who), amount, "heal")

func _on_stats_died(st: Stats) -> void:
	if not is_instance_valid(st):
		return
	var who := st.get_parent() as Node2D
	if who == null or not who.is_inside_tree() or who.is_in_group("player"):
		return
	var mob_id = who.get("enemy_id")
	if mob_id == null:
		return
	if MobDB.get_mob(String(mob_id)).has("boss"):
		spawn("boss_death", who.global_position)
	else:
		spawn("death_puff", who.global_position)

## Posição do número acima do personagem. Vários números seguidos no mesmo
## alvo (< NUMBER_STACK_TIME) sobem em degraus e alternam de lado pra não
## ficarem um em cima do outro.
func _number_pos(who: Node2D) -> Vector2:
	var now := Time.get_ticks_msec() / 1000.0
	var last := float(who.get_meta("_vfx_num_t", -10.0))
	var n := int(who.get_meta("_vfx_num_n", 0))
	n = n + 1 if now - last < NUMBER_STACK_TIME else 0
	who.set_meta("_vfx_num_t", now)
	who.set_meta("_vfx_num_n", n)
	var side := 0.0 if n == 0 else (7.0 if n % 2 == 1 else -7.0)
	return who.global_position + Vector2(side, -_number_height(who) - 7.0 * mini(n, 4))

## Altura do número: acima da cabeça real (visual_top) quando há sheet;
## senão o NUMBER_HEIGHT fixo. Desconta o tranco em curso do Visual (_knock)
## para o número não pular junto. visual_top() já é cacheado no visual.
func _number_height(who: Node2D) -> float:
	var h := NUMBER_HEIGHT
	var visual := who.get_node_or_null("Visual") as Node2D
	if visual and visual.has_method("visual_top"):
		var vt := float(visual.call("visual_top"))
		if not is_nan(vt):
			var base: Vector2 = visual.get_meta("_vfx_knock_base", visual.position)
			vt -= visual.position.y - base.y
			var gap := NUMBER_HEAD_GAP
			if who.is_in_group("enemy"):
				gap = NUMBER_BOSS_PLATE_GAP if who.has_node("BossBehavior") else NUMBER_PLATE_GAP
			h = maxf(h, -vt + gap)
	return h

## Tranco visual: empurra só o nó `Visual` alguns px pra longe da origem do
## golpe e volta. O corpo físico (e a grade) não se mexe.
func _knock(who: Node2D, away: Vector2) -> void:
	if away.length() < 0.001:
		return
	var visual := who.get_node_or_null("Visual") as Node2D
	if visual == null:
		return
	var old = visual.get_meta("_vfx_knock") if visual.has_meta("_vfx_knock") else null
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
		visual.position = visual.get_meta("_vfx_knock_base", visual.position)
	var base := visual.position
	visual.set_meta("_vfx_knock_base", base)
	var tw := visual.create_tween()
	tw.tween_property(visual, "position", base + away * KNOCK_DIST, KNOCK_TIME * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(visual, "position", base, KNOCK_TIME * 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	visual.set_meta("_vfx_knock", tw)

# --- Tremor de tela ------------------------------------------------------------

func _process(delta: float) -> void:
	if _shake_time <= 0.0:
		return
	_shake_time -= delta
	if not is_instance_valid(_shake_camera):
		_shake_time = 0.0
		_shake_camera = null
		return
	if _shake_time <= 0.0:
		_restore_camera()
		return
	var k := _shake_time / maxf(_shake_total, 0.001)
	var s := _shake_strength * k
	_shake_camera.offset = _shake_base + Vector2(randf_range(-s, s), randf_range(-s, s))

func _restore_camera() -> void:
	if is_instance_valid(_shake_camera):
		_shake_camera.offset = _shake_base
	_shake_time = 0.0
	_shake_strength = 0.0

func _on_map_changed(_map_id: String) -> void:
	_map_serial += 1
	_restore_camera()
	_numbers.clear()
