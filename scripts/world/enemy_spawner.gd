extends Node2D
class_name EnemySpawner
## Spawner de inimigos. Mantém 1 instância viva na sua posição. Quando o
## mob morre/é removido (`tree_exited`), arma um Timer de `respawn_delay`
## e instancia outro. Trocou os Rat fixos do mapa pra dar continuidade ao
## farm/quest tipo Tibia.
##
## Como configurar: instancie no mapa, atribua `enemy_scene` no inspector
## (ou deixe vazio pra usar `DEFAULT_ENEMY` = rato) e ajuste `respawn_delay`.

const DEFAULT_ENEMY := preload("res://scenes/enemies/enemy.tscn")

@export var enemy_scene: PackedScene
## Sobrescreve `enemy_id` da instância antes dela entrar na árvore. Vazio
## = usa o que vier configurado na cena. Permite reusar a mesma enemy.tscn
## pra spawners de mobs diferentes (rato/aranha/lobo/...).
@export var mob_id: String = ""
@export var respawn_delay: float = 20.0
@export var spawn_on_ready: bool = true

var _current: Node = null
var _timer: Timer

func _ready() -> void:
	if enemy_scene == null:
		enemy_scene = DEFAULT_ENEMY
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(_spawn)
	add_child(_timer)
	if spawn_on_ready:
		_spawn()

func _spawn() -> void:
	if enemy_scene == null:
		push_error("EnemySpawner em %s sem enemy_scene." % str(get_path()))
		return
	_current = enemy_scene.instantiate()
	# Pré-setar enemy_id ANTES de entrar na árvore garante que o _ready do
	# enemy chame _apply_mob_config com o mob certo.
	if not mob_id.is_empty():
		_current.set("enemy_id", mob_id)
	var parent := get_parent()
	if parent == null:
		push_error("[Spawner %s] sem parent." % name)
		return
	# call_deferred porque durante o _ready inicial do mapa o parent
	# (`WorldTown`) ainda está montando seus filhos e bloqueia add_child
	# imediato. Após o frame, a árvore está estável e o nó entra normalmente.
	parent.add_child.call_deferred(_current)
	(_current as Node2D).set_deferred("global_position", global_position)
	_current.tree_exited.connect(_on_enemy_freed)

func _on_enemy_freed() -> void:
	_current = null
	# Spawner pode estar saindo da árvore junto (cena fechando) — checa.
	if not is_inside_tree():
		return
	_timer.start(respawn_delay)
