extends RefCounted
class_name GridMover
## Movimento tile a tile de uma criatura (Player / Enemy) na grade `Grid`.
##
## Uso (no _physics_process do dono):
##   if mover.needs_sync(): mover.sync()          # teleporte / spawn
##   var left := mover.tick(delta)                 # >= 0: terminou um passo
##   if not mover.moving: mover.try_step(dir, px_por_segundo)
##
## - `try_step` reserva o tile de destino na hora (1 criatura por tile) e
##   interpola a posição até o centro dele. Diagonal leva ×1,4 o tempo e só
##   acontece se os dois ortogonais forem andáveis.
## - O dono fica sempre num centro de tile quando parado.
## - `velocity()` é a velocidade aparente (px/s) do passo — o dono copia pro
##   `velocity` do CharacterBody2D para o CharacterVisual animar o walk.

var body: Node2D
var cell := Vector2i.ZERO
var moving := false
var dir := Vector2i.ZERO
var _synced := false
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _t := 0.0
var _dur := 0.0
var _last_pos := Vector2.ZERO

func _init(owner_body: Node2D) -> void:
	body = owner_body

## Precisa ressincronizar? (nunca sincronizou, alguém mudou a posição por
## fora — load, troca de mapa, leash, respawn, teste — ou perdeu a reserva.)
func needs_sync() -> bool:
	if moving:
		return false
	if not _synced or not body.global_position.is_equal_approx(Grid.cell_to_world(cell)):
		return true
	# Reserva perdida (o Grid zera a ocupação quando o mapa muda).
	return Grid.occupant(cell) != body

## Snap: centraliza no tile livre mais próximo da posição atual e reserva.
func sync() -> void:
	moving = false
	dir = Vector2i.ZERO
	var c := Grid.nearest_free(Grid.world_to_cell(body.global_position), body)
	cell = c
	Grid.reserve(c, body)
	body.global_position = Grid.cell_to_world(c)
	_synced = true

## Tenta começar um passo na direção `d` (8 vizinhos) a `px_speed` px/s.
## Retorna false se bloqueado (parede, quina, outra criatura).
func try_step(d: Vector2i, px_speed: float) -> bool:
	if moving or d == Vector2i.ZERO or px_speed <= 0.0:
		return false
	if not Grid.can_step(cell, d, body):
		return false
	var target := cell + d
	if not Grid.reserve(target, body):
		return false
	dir = d
	_from = Grid.cell_to_world(cell)
	_to = Grid.cell_to_world(target)
	cell = target
	_t = 0.0
	_last_pos = body.global_position
	_dur = float(Grid.TILE) / px_speed * (Grid.DIAGONAL_COST if (d.x != 0 and d.y != 0) else 1.0)
	moving = true
	return true

## Avança o passo. Retorna o tempo que sobrou (>= 0) se o passo terminou
## neste tick, ou -1 se ainda está andando / parado.
func tick(delta: float) -> float:
	if not moving:
		return -1.0
	if not body.global_position.is_equal_approx(_last_pos):
		# Teleportado no meio do passo: abandona o passo (needs_sync ressincroniza).
		moving = false
		_synced = false
		return -1.0
	_t += delta
	if _t >= _dur:
		var left := _t - _dur
		moving = false
		body.global_position = _to
		_last_pos = _to
		return left
	body.global_position = _from.lerp(_to, _t / _dur)
	_last_pos = body.global_position
	return -1.0

## Velocidade aparente do passo atual (ZERO parado).
func velocity() -> Vector2:
	if not moving or _dur <= 0.0:
		return Vector2.ZERO
	return (_to - _from) / _dur

## Teleporta para o tile livre mais próximo de `pos` (reserva).
func teleport(pos: Vector2) -> void:
	body.global_position = pos
	sync()

func release() -> void:
	Grid.release_all(body)
	_synced = false
