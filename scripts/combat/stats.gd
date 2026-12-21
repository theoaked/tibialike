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
## Emitido uma vez por level ganho (se subir 2 de uma vez, emite 2x).
signal leveled_up(new_level: int)

const HITS_PER_SKILL_UP := 10
const SKILL_DAMAGE_PER_LEVEL := 0.02
## Cada ponto de defesa reduz o dano recebido nesta fração (2 de defesa =
## -1 de dano). Dano mínimo é sempre 1 — assim armadura forte deixa ratos
## inofensivos, mas nunca deixa o player imortal.
const DEFENSE_REDUCTION_PER_POINT := 0.5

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
## Defesa total (soma do equipamento no player, `defense` do mob em
## mobs.json no inimigo). Mitiga dano em take_damage.
var defense: int = 0

# Crescimento por level (só player; vem de `stats_per_level` da classe).
# `_base_*` guarda os máximos do level 1 pra recalcular os máximos a partir
# do level atual — assim o save não precisa guardar max_*: basta o level.
var _has_growth: bool = false
var _base_max_hp: int = 0
var _base_max_mana: float = 0.0
var _base_max_stamina: float = 0.0
var _hp_per_level: int = 0
var _mana_per_level: float = 0.0
var _stamina_per_level: float = 0.0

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
	amount = mitigate(amount)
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

func gain_stamina(amount: float) -> void:
	if amount <= 0.0 or stamina >= max_stamina:
		return
	stamina = minf(max_stamina, stamina + amount)
	stamina_changed.emit(stamina, max_stamina)

## Aplica a defesa ao dano bruto. Público pra UI/testes poderem prever o
## dano final sem aplicar.
func mitigate(amount: int) -> int:
	if defense <= 0:
		return amount
	return maxi(1, amount - int(floor(defense * DEFENSE_REDUCTION_PER_POINT)))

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
	var gained_levels: Array[int] = []
	while xp >= xp_to_next_level():
		xp -= xp_to_next_level()
		level += 1
		gained_levels.append(level)
	if not gained_levels.is_empty() and _has_growth:
		# Subir de nível aumenta os máximos e enche as barras (recompensa
		# imediata pra quem está no meio da caçada).
		_recompute_max_stats()
		hp = max_hp
		mana = max_mana
		stamina = max_stamina
		refresh()
	xp_changed.emit(xp, level)
	for lv in gained_levels:
		leveled_up.emit(lv)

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
##
## `per_level` (opcional, `stats_per_level` da classe) liga o crescimento por
## level: max = base + (level - 1) * per_level.
func apply_class_stats(stats_dict: Dictionary, per_level: Dictionary = {}) -> void:
	_base_max_hp = int(stats_dict.get("max_hp", max_hp))
	_base_max_mana = float(stats_dict.get("max_mana", max_mana))
	_base_max_stamina = float(stats_dict.get("max_stamina", max_stamina))
	mana_regen_per_sec = float(stats_dict.get("mana_regen_per_sec", mana_regen_per_sec))
	stamina_regen_per_sec = float(stats_dict.get("stamina_regen_per_sec", stamina_regen_per_sec))
	_hp_per_level = int(per_level.get("max_hp", 0))
	_mana_per_level = float(per_level.get("max_mana", 0.0))
	_stamina_per_level = float(per_level.get("max_stamina", 0.0))
	_has_growth = true
	_recompute_max_stats()
	hp = max_hp
	mana = max_mana
	stamina = max_stamina
	is_dead = false
	refresh()

## Recalcula max_* a partir da base da classe + crescimento pelo level.
## Não mexe nos valores correntes (hp/mana/stamina) — quem chama decide.
func _recompute_max_stats() -> void:
	if not _has_growth:
		return
	var lv := maxi(0, level - 1)
	max_hp = _base_max_hp + _hp_per_level * lv
	max_mana = _base_max_mana + _mana_per_level * lv
	max_stamina = _base_max_stamina + _stamina_per_level * lv

## Serialização para save/load. Não inclui max_* nem regen — esses vêm
## da classe + level (ver _recompute_max_stats) e não precisam ir no save.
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
	# Level primeiro: os máximos dependem dele, e hp/mana salvos podem ser
	# maiores que o máximo do level 1.
	xp = int(data.get("xp", 0))
	level = int(data.get("level", 1))
	_recompute_max_stats()
	hp = mini(int(data.get("hp", max_hp)), max_hp)
	mana = minf(float(data.get("mana", max_mana)), max_mana)
	stamina = minf(float(data.get("stamina", max_stamina)), max_stamina)
	melee_skill = int(data.get("melee_skill", 0))
	magic_skill = int(data.get("magic_skill", 0))
	ranged_skill = int(data.get("ranged_skill", 0))
	_melee_uses = int(data.get("melee_uses", 0))
	_magic_uses = int(data.get("magic_uses", 0))
	_ranged_uses = int(data.get("ranged_uses", 0))
	is_dead = hp <= 0
	refresh()
