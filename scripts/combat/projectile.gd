extends Area2D
class_name Projectile
## Projétil simples: voa em `direction * speed`, dá `damage` ao primeiro
## inimigo no grupo `"enemy"` que entrar e desaparece. Também desaparece
## ao percorrer `max_range` ou ao colidir com a parede (StaticBody2D layer 1).
##
## Configurado em runtime por SpellCaster via `setup(...)`. Layer 16 =
## PlayerProjectile (bit 4); mask 4 = Enemy + 1 = World.

var damage: int = 0
var speed: float = 320.0
var max_range: float = 320.0
var direction: Vector2 = Vector2.RIGHT
var source: Node = null

var _traveled: float = 0.0

func _ready() -> void:
	collision_layer = 16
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
	if body.is_in_group("enemy") and body.has_node("Stats"):
		(body.get_node("Stats") as Stats).take_damage(damage, source)
		queue_free()
		return
	# Bateu numa parede (layer 1) — só some.
	if body is StaticBody2D:
		queue_free()
