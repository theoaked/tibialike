extends Node
class_name Stats
## Componente de stats. Pendurar como filho de qualquer entidade que precise
## de HP/Mana/Stamina/XP. Emite signals locais — quem precisa de eventos
## globais (ex: player relaya `damaged` para `EventBus.player_damaged`)
## faz isso fora daqui. Stats não sabe se é player ou inimigo.

signal hp_changed(current: int, maximum: int)
signal mana_changed(current: float, maximum: float)
signal stamina_changed(current: float, maximum: float)
signal xp_changed(current: int, level: int)
signal damaged(amount: int, source: Node)
signal healed(amount: int)
signal died

@export var max_hp: int = 100
@export var max_mana: float = 50.0
@export var max_stamina: float = 100.0
@export var mana_regen_per_sec: float = 2.0
@export var stamina_regen_per_sec: float = 12.0

var hp: int
var mana: float
var stamina: float
var xp: int = 0
var level: int = 1
# Guard contra múltiplos take_damage no mesmo frame (ex: dois mobs batendo
# no player simultaneamente) emitirem `died` mais de uma vez.
var is_dead: bool = false

func _ready() -> void:
	hp = max_hp
	mana = max_mana
	stamina = max_stamina

func _process(delta: float) -> void:
	if mana < max_mana:
		mana = minf(max_mana, mana + mana_regen_per_sec * delta)
		mana_changed.emit(mana, max_mana)
	if stamina < max_stamina:
		stamina = minf(max_stamina, stamina + stamina_regen_per_sec * delta)
		stamina_changed.emit(stamina, max_stamina)

## Reemite todos os valores. A HUD chama isto ao se conectar para popular
## as barras com o estado atual.
func refresh() -> void:
	hp_changed.emit(hp, max_hp)
	mana_changed.emit(mana, max_mana)
	stamina_changed.emit(stamina, max_stamina)
	xp_changed.emit(xp, level)

func take_damage(amount: int, source: Node = null) -> void:
	if is_dead or amount <= 0:
		return
	var actual := mini(hp, amount)
	hp -= actual
	damaged.emit(actual, source)
	hp_changed.emit(hp, max_hp)
	if hp == 0:
		is_dead = true
		died.emit()

func heal(amount: int) -> void:
	if amount <= 0 or hp >= max_hp:
		return
	var actual := mini(max_hp - hp, amount)
	hp += actual
	healed.emit(actual)
	hp_changed.emit(hp, max_hp)
	if hp > 0:
		is_dead = false

func spend_mana(amount: float) -> bool:
	if mana < amount:
		return false
	mana -= amount
	mana_changed.emit(mana, max_mana)
	return true

func gain_mana(amount: float) -> void:
	if amount <= 0.0 or mana >= max_mana:
		return
	mana = minf(max_mana, mana + amount)
	mana_changed.emit(mana, max_mana)

func spend_stamina(amount: float) -> bool:
	if stamina < amount:
		return false
	stamina -= amount
	stamina_changed.emit(stamina, max_stamina)
	return true

func add_xp(amount: int) -> void:
	if amount <= 0:
		return
	xp += amount
	while xp >= xp_to_next_level():
		xp -= xp_to_next_level()
		level += 1
	xp_changed.emit(xp, level)

func xp_to_next_level() -> int:
	return level * 100
