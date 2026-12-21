extends Node2D
class_name SafeZone
## Zona segura retangular (ex: dentro dos muros da cidade). Não tem física:
## o `EnemySpawner` consulta `contains()` e manda o mob de volta pro spawn
## se ele entrar aqui perseguindo o player. Centro = posição do nó.

@export var size: Vector2 = Vector2(1216, 640)

func _ready() -> void:
	add_to_group("safe_zone")

func get_rect() -> Rect2:
	return Rect2(global_position - size / 2.0, size)

func contains(point: Vector2) -> bool:
	return get_rect().has_point(point)
