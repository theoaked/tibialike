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

var _traveled: float = 0.0

func _ready() -> void:
	if hostile:
		collision_layer = ENEMY_PROJECTILE_LAYER
		collision_mask = 2 | 1
	else:
		collision_layer = PLAYER_PROJECTILE_LAYER
		collision_mask = 4 | 1
	body_entered.connect(_on_body_entered)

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
		queue_free()
		return
	# Bateu numa parede (layer 1) — só some.
	if body is StaticBody2D:
		queue_free()
