extends Area2D
class_name Projectile
## Projétil simples: voa em `direction * speed`, dá `damage` ao primeiro
## corpo do grupo alvo que entrar e desaparece. Também desaparece ao
## percorrer `max_range` ou ao colidir com a parede (StaticBody2D layer 1).
##
## Configurado em runtime por SpellCaster (player) ou Enemy (mob ranged)
## via `setup(...)`. Duas "equipes":
##  - do player (padrão): layer 16 = PlayerProjectile (layer 5); mask
##    Enemy (4) + World (1); acerta o grupo "enemy".
##  - hostil (`hostile = true`, setado ANTES do add_child): layer 32 =
##    EnemyProjectile (layer 6); mask Player (2) + World (1); acerta o
##    grupo "player". Passa pelos outros mobs sem acertar.

const PLAYER_PROJECTILE_LAYER := 16
const ENEMY_PROJECTILE_LAYER := 32

var damage: int = 0
var speed: float = 320.0
var max_range: float = 320.0
var direction: Vector2 = Vector2.RIGHT
var source: Node = null
var hostile: bool = false
## Direção central do arco, comum a todas as flechas de um leque.
var bow_aim := Vector2.ZERO
var _launch_offset := Vector2.ZERO
var _launch_origin := Vector2.ZERO

## Lentidão aplicada no alvo ao acertar (ice_lance). factor 0.5 = metade
## da velocidade por `slow_duration` segundos. 1.0 = sem efeito.
var slow_factor: float = 1.0
var slow_duration: float = 0.0
## Multiplicador de dano por mob_id (holy_arrow: x2 em mortos-vivos).
var bonus_vs: Dictionary = {}
## Sprite do projétil (`assets/sprites/fx/<fx_id>.png`). Projéteis de magia
## do player descobrem sozinhos via EventBus.spell_cast; projéteis de
## inimigo devem setar antes do add_child (ex: "enemy_arrow", "dark_bolt").
var fx_id: String = ""
## Efeitos visuais (campo `vfx` da magia: `trail`, `impact`). Vazio = usa o
## padrão do `fx_id` em data/vfx.json → `projectiles` (projéteis de mob).
var vfx: Dictionary = {}
## O dano deste projétil foi crítico (sorteado no lançamento) — só pro
## número flutuante.
var crit: bool = false

var _traveled: float = 0.0
# Já acertou algo neste frame (queue_free só remove no fim do frame; sem
# isto, 2 corpos sobrepostos recebem body_entered e os 2 levam dano).
var _spent: bool = false

func _ready() -> void:
	# O WorldManager limpa este grupo na troca de mapa (projéteis do player
	# soltos no Main e hostis dentro do mapa).
	add_to_group("projectile")
	if hostile:
		collision_layer = ENEMY_PROJECTILE_LAYER
		collision_mask = 2 | 1 | 64  # v9: 64 = aliados invocados (layer 7)
	else:
		collision_layer = PLAYER_PROJECTILE_LAYER
		collision_mask = 4 | 1
	body_entered.connect(_on_body_entered)
	if not bow_aim.is_zero_approx() and is_instance_valid(source):
		var visual := source.get_node_or_null("Visual")
		if visual and visual.has_method("bow_release_point"):
			_launch_origin = global_position
			_launch_offset = visual.bow_release_point(bow_aim) - _launch_origin
			_position_arrow()
	_setup_fx_sprite()
	_apply_element_tint()

func setup(p_direction: Vector2, p_damage: int, p_speed: float, p_range: float, p_source: Node, color: Color) -> void:
	direction = p_direction.normalized()
	damage = p_damage
	speed = p_speed
	max_range = p_range
	source = p_source
	rotation = direction.angle()
	var rect := get_node_or_null("Body") as ColorRect
	if rect:
		rect.color = color

func _physics_process(delta: float) -> void:
	var step := speed * delta
	_traveled += step
	if _launch_offset.is_zero_approx():
		position += direction * step
	else:
		_position_arrow()
	if _traveled >= max_range:
		_finish("")

func _position_arrow() -> void:
	# A arte e o rastro saem do arco. A colisão continua na linha da mira
	# desde o primeiro pixel para não pular paredes ou errar alvos vizinhos.
	var offset := _launch_offset * (1.0 - smoothstep(0.0, minf(max_range, 112.0), _traveled))
	global_position = _launch_origin + direction * _traveled + offset
	$CollisionShape2D.position = -offset.rotated(-rotation)

func _on_body_entered(body: Node) -> void:
	if _spent:
		return
	var target_group := "player" if hostile else "enemy"
	# v9 (T2): projétil hostil também acerta aliados invocados; forma de
	# sombra (`untargetable`) atravessa.
	var hits: bool = body.is_in_group(target_group) or (hostile and body.is_in_group("ally"))
	if hits and hostile and body.has_node("Stats") and float(body.get_node("Stats").get_mod("untargetable")) > 0.0:
		return
	if hits and body.has_node("Stats"):
		var final_damage := damage
		if not bonus_vs.is_empty() and "enemy_id" in body:
			final_damage = int(round(damage * float(bonus_vs.get(String(body.enemy_id), 1.0))))
		# O dono pode ter morrido enquanto o projétil voava — não repassar
		# referência de nó já liberado pros signals de dano.
		var src: Node = source if is_instance_valid(source) else null
		if not hostile:
			VFX.mark_hit_crit(body, crit)
			# v7: dano elemental / efeitos on_hit dos itens do atirador.
			ItemEffects.deal_hit(src, body, final_damage)
		else:
			(body.get_node("Stats") as Stats).take_damage(final_damage, src)
		if slow_factor < 1.0 and slow_duration > 0.0 and body.has_method("apply_slow"):
			body.apply_slow(slow_factor, slow_duration)
			if body is Node2D:
				VFX.spawn(_vfx_id("status"), (body as Node2D).global_position, {"target": body, "duration": slow_duration})
		_spent = true
		_finish(_vfx_id("impact"))
		return
	# Bateu numa parede (layer 1) — só some. TileMapLayer = parede/água/
	# árvore pintada no mapa de tiles.
	if body is StaticBody2D or body is TileMapLayer:
		_spent = true
		_finish(_vfx_id("impact"))

# --- Visual (sprite de FX) ---------------------------------------------------

const FX_SCALE := 0.75

func _setup_fx_sprite() -> void:
	if not fx_id.is_empty():
		_apply_fx_sprite(fx_id)
		_start_trail()
		return
	if not vfx.is_empty():
		_start_trail()
	# O SpellCaster emite spell_cast logo DEPOIS de adicionar o projétil na
	# árvore — pegamos o id da magia daí, sem acoplar SpellCaster ao visual.
	EventBus.spell_cast.connect(_on_spell_cast, CONNECT_ONE_SHOT)

func _on_spell_cast(spell_id: String, caster: Node) -> void:
	if caster == source and fx_id.is_empty():
		_apply_fx_sprite(spell_id)
		if vfx.is_empty():
			vfx = SpellDB.get_spell(spell_id).get("vfx", {}) if SpellDB.has_spell(spell_id) else {}
		_start_trail()

func _apply_fx_sprite(id: String) -> void:
	fx_id = id
	var tex := SpriteLookup.for_fx(id)
	if tex == null:
		return  # mantém o ColorRect colorido
	var spr := Sprite2D.new()
	spr.name = "FXSprite"
	spr.texture = tex
	spr.scale = Vector2(FX_SCALE, FX_SCALE)
	add_child(spr)
	var rect := get_node_or_null("Body") as CanvasItem
	if rect:
		rect.visible = false

## v7: projétil do player com arma/item elemental (lendário) sai tingido
## na cor do elemento (sprite, rastro e brilho, que são filhos).
func _apply_element_tint() -> void:
	if hostile or not is_instance_valid(source):
		return
	var c := ItemEffects.attack_color(source)
	if c.a <= 0.0:
		return
	modulate = Color.WHITE.lerp(Color(c.r, c.g, c.b), 0.7)
	var glow := Sprite2D.new()
	glow.name = "ElementGlow"
	glow.texture = VFX.texture("glow")
	glow.modulate = Color(c.r, c.g, c.b, 0.55)
	glow.scale = Vector2(0.4, 0.4)
	glow.material = VFX.additive_material()
	glow.z_index = -1
	add_child(glow)

# --- Efeitos (VFX) -------------------------------------------------------------

## Id do efeito da fase (`trail`/`impact`/`status`): da magia ou, sem
## `vfx`, o padrão do sprite (`projectiles.<fx_id>` em data/vfx.json).
func _vfx_id(phase: String) -> String:
	var d: Dictionary = vfx if not vfx.is_empty() else VFX.projectile_vfx(fx_id)
	return String(d.get(phase, ""))

func _start_trail() -> void:
	VFX.attach_trail(_vfx_id("trail"), self)

## Some do mundo: impacto (se houver), solta o rastro pra terminar sozinho.
func _finish(impact_id: String) -> void:
	if not impact_id.is_empty():
		match impact_id:
			"arrow_impact": GameAudio.at("shaft", global_position, -5)
			"fire_explosion": GameAudio.at("embers", global_position, -3)
			"ice_shatter": GameAudio.at("shatter", global_position, -6)
			_: GameAudio.at("burst", global_position, -6)
		VFX.spawn(impact_id, global_position, {"dir": direction})
	VFX.detach_trail(self)
	queue_free()
