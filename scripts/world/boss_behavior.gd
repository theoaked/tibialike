extends Node
## Comportamento extra de chefe. O EnemySpawner pendura este nó no Enemy
## quando o mob tem bloco `"boss"` no mobs.json. Não mexe na IA do enemy.gd:
## só ajusta propriedades públicas (move_speed / attack_cooldown) e cria
## lacaios no mapa.
##
## Config (`mobs.json` → `"boss"`), tudo opcional:
##   "enrage_below": 0.5          fração de HP que dispara a fúria
##   "enrage_speed_mult": 1.3     multiplica move_speed na fúria
##   "enrage_cooldown_mult": 0.6  multiplica attack_cooldown na fúria
##   "summon": { "mob_id": "skeleton", "count": 2, "interval": 12.0,
##               "max_alive": 4, "range": 300.0 }
##       invoca lacaios perto do chefe enquanto o player está a `range` px.

const ENEMY_SCENE := preload("res://scenes/enemies/enemy.tscn")

var config: Dictionary = {}

var _boss: Node2D
var _enraged: bool = false
var _summon_cd: float = 0.0
var _minions: Array[Node] = []

func _ready() -> void:
	_boss = get_parent() as Node2D
	var summon: Dictionary = config.get("summon", {})
	_summon_cd = float(summon.get("interval", 12.0)) * 0.5
	var stats := _boss.get_node_or_null("Stats") as Stats
	if stats:
		stats.hp_changed.connect(_on_hp_changed)

func _on_hp_changed(cur: int, mx: int) -> void:
	if _enraged or not config.has("enrage_below") or mx <= 0:
		return
	if float(cur) / float(mx) > float(config["enrage_below"]):
		return
	_enraged = true
	if "move_speed" in _boss:
		_boss.move_speed *= float(config.get("enrage_speed_mult", 1.3))
	if "attack_cooldown" in _boss:
		_boss.attack_cooldown *= float(config.get("enrage_cooldown_mult", 0.6))
	_boss.modulate = Color(1.35, 0.75, 0.75)
	VFX.spawn("boss_enrage", _boss.global_position, {"target": _boss})
	GameAudio.at("roar", _boss.global_position)
	var mob_name := String(MobDB.get_mob(String(_boss.get("enemy_id"))).get("name", "O chefe"))
	EventBus.toast_requested.emit("%s entra em fúria!" % mob_name)

func _physics_process(delta: float) -> void:
	var summon: Dictionary = config.get("summon", {})
	if summon.is_empty() or _boss == null or not _boss.is_physics_processing():
		return
	# Chefe morrendo (animação de morte) não invoca mais.
	if not _boss.is_in_group("enemy"):
		return
	_summon_cd -= delta
	if _summon_cd > 0.0:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or player.global_position.distance_to(_boss.global_position) > float(summon.get("range", 300.0)):
		return
	_summon_cd = float(summon.get("interval", 12.0))
	_minions = _minions.filter(func(m): return is_instance_valid(m))
	var room := int(summon.get("max_alive", 4)) - _minions.size()
	var n := mini(int(summon.get("count", 2)), room)
	if n <= 0:
		return
	var map := _boss.get_parent()
	var free_cells := _free_cells_around(Grid.cell_of(_boss), n)
	for i in free_cells.size():
		var m := ENEMY_SCENE.instantiate()
		m.set("enemy_id", String(summon.get("mob_id", "skeleton")))
		# Grade (v4): cada lacaio nasce num tile livre em volta do chefe e já
		# reserva o tile (senão dois lacaios disputariam o mesmo).
		var center := Grid.cell_to_world(free_cells[i])
		m.position = (map as Node2D).to_local(center) if map is Node2D else center
		Grid.reserve(free_cells[i], m)
		VFX.spawn("boss_summon", center)
		map.add_child.call_deferred(m)
		_minions.append(m)
	if free_cells.is_empty():
		return
	GameAudio.at("portal", _boss.global_position, -4, .8)
	var mob_name := String(MobDB.get_mob(String(_boss.get("enemy_id"))).get("name", "O chefe"))
	EventBus.toast_requested.emit("%s invoca lacaios!" % mob_name)

## Até `n` tiles livres (andáveis e desocupados) em anéis em volta de `c`
## (raio 1 e depois 2), em ordem aleatória dentro de cada anel.
func _free_cells_around(c: Vector2i, n: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for r in [1, 2]:
		var ring: Array[Vector2i] = []
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) == r and Grid.can_enter(c + Vector2i(dx, dy)):
					ring.append(c + Vector2i(dx, dy))
		ring.shuffle()
		for cell in ring:
			if out.size() >= n:
				return out
			out.append(cell)
	return out
