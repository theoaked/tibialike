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
## skill_changed: track in {"melee","magic","ranged"}, level é o novo nível.
signal skill_changed(track: String, level: int)

const HITS_PER_SKILL_UP := 10
const SKILL_DAMAGE_PER_LEVEL := 0.02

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

# Skill-up por uso. Trilhas: melee, magic, ranged. Cada `HITS_PER_SKILL_UP`
# usos sobe 1 nível. Dano sai com bônus `(1 + skill * SKILL_DAMAGE_PER_LEVEL)`.
var melee_skill: int = 0
var magic_skill: int = 0
var ranged_skill: int = 0
var _melee_uses: int = 0
var _magic_uses: int = 0
var _ranged_uses: int = 0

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

## Dano de saída com bônus por skill. Quem causa dano (player) chama isto
## em vez de mandar `base_damage` cru, pra refletir o skill-up no hit.
func compute_damage(base: int, track: String) -> int:
	var skill := _skill_for(track)
	return int(round(float(base) * (1.0 + skill * SKILL_DAMAGE_PER_LEVEL)))

## Conta um uso da trilha. Sobe nível a cada HITS_PER_SKILL_UP usos.
func register_skill_use(track: String) -> void:
	match track:
		"melee":
			_melee_uses += 1
			if _melee_uses % HITS_PER_SKILL_UP == 0:
				melee_skill += 1
				skill_changed.emit("melee", melee_skill)
		"magic":
			_magic_uses += 1
			if _magic_uses % HITS_PER_SKILL_UP == 0:
				magic_skill += 1
				skill_changed.emit("magic", magic_skill)
		"ranged":
			_ranged_uses += 1
			if _ranged_uses % HITS_PER_SKILL_UP == 0:
				ranged_skill += 1
				skill_changed.emit("ranged", ranged_skill)

func _skill_for(track: String) -> int:
	match track:
		"melee": return melee_skill
		"magic": return magic_skill
		"ranged": return ranged_skill
		_: return 0

## Aplica stats base de uma classe (PlayerClassDB) — max_hp/mana/stamina e
## regens — e enche todas as barras. Não toca em xp/level/skills, só no
## estado base. No load do save, a deserialize() sobrescreve hp/mana/stamina
## com os valores salvos (ordem: apply_class -> deserialize).
func apply_class_stats(stats_dict: Dictionary) -> void:
	max_hp = int(stats_dict.get("max_hp", max_hp))
	max_mana = float(stats_dict.get("max_mana", max_mana))
	max_stamina = float(stats_dict.get("max_stamina", max_stamina))
	mana_regen_per_sec = float(stats_dict.get("mana_regen_per_sec", mana_regen_per_sec))
	stamina_regen_per_sec = float(stats_dict.get("stamina_regen_per_sec", stamina_regen_per_sec))
	hp = max_hp
	mana = max_mana
	stamina = max_stamina
	is_dead = false
	refresh()

## Serialização para save/load. Não inclui max_* nem regen — esses vêm
## do .tscn/classe e não devem variar com o save.
func serialize() -> Dictionary:
	return {
		"hp": hp,
		"mana": mana,
		"stamina": stamina,
		"xp": xp,
		"level": level,
		"melee_skill": melee_skill,
		"magic_skill": magic_skill,
		"ranged_skill": ranged_skill,
		"melee_uses": _melee_uses,
		"magic_uses": _magic_uses,
		"ranged_uses": _ranged_uses,
	}

func deserialize(data: Dictionary) -> void:
	hp = int(data.get("hp", max_hp))
	mana = float(data.get("mana", max_mana))
	stamina = float(data.get("stamina", max_stamina))
	xp = int(data.get("xp", 0))
	level = int(data.get("level", 1))
	melee_skill = int(data.get("melee_skill", 0))
	magic_skill = int(data.get("magic_skill", 0))
	ranged_skill = int(data.get("ranged_skill", 0))
	_melee_uses = int(data.get("melee_uses", 0))
	_magic_uses = int(data.get("magic_uses", 0))
	_ranged_uses = int(data.get("ranged_uses", 0))
	is_dead = hp <= 0
	refresh()
