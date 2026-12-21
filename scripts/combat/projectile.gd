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
		collision_mask = 2 | 1
	else:
		collision_layer = PLAYER_PROJECTILE_LAYER
		collision_mask = 4 | 1
	body_entered.connect(_on_body_entered)
	_setup_fx_sprite()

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
	position += direction * step
	_traveled += step
	if _traveled >= max_range:
		queue_free()

func _on_body_entered(body: Node) -> void:
	if _spent:
		return
	var target_group := "player" if hostile else "enemy"
	if body.is_in_group(target_group) and body.has_node("Stats"):
		var final_damage := damage
		if not bonus_vs.is_empty() and "enemy_id" in body:
			final_damage = int(round(damage * float(bonus_vs.get(String(body.enemy_id), 1.0))))
		# O dono pode ter morrido enquanto o projétil voava — não repassar
		# referência de nó já liberado pros signals de dano.
		var src: Node = source if is_instance_valid(source) else null
		(body.get_node("Stats") as Stats).take_damage(final_damage, src)
		if slow_factor < 1.0 and slow_duration > 0.0 and body.has_method("apply_slow"):
			body.apply_slow(slow_factor, slow_duration)
		_spent = true
		queue_free()
		return
	# Bateu numa parede (layer 1) — só some. TileMapLayer = parede/água/
	# árvore pintada no mapa de tiles.
	if body is StaticBody2D or body is TileMapLayer:
		_spent = true
		queue_free()

# --- Visual (sprite de FX) ---------------------------------------------------

const FX_SCALE := 0.75

func _setup_fx_sprite() -> void:
	if not fx_id.is_empty():
		_apply_fx_sprite(fx_id)
		return
	# O SpellCaster emite spell_cast logo DEPOIS de adicionar o projétil na
	# árvore — pegamos o id da magia daí, sem acoplar SpellCaster ao visual.
	EventBus.spell_cast.connect(_on_spell_cast, CONNECT_ONE_SHOT)

func _on_spell_cast(spell_id: String, caster: Node) -> void:
	if caster == source and fx_id.is_empty():
		_apply_fx_sprite(spell_id)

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
