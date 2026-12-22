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
## Modificadores (perks/buffs) mudaram — quem mostra stats derivados
## (velocidade, defesa total...) pode redesenhar.
signal modifiers_changed

const HITS_PER_SKILL_UP := 10
const SKILL_DAMAGE_PER_LEVEL := 0.02
## Cada ponto de defesa reduz o dano recebido nesta fração (2 de defesa =
## -1 de dano). Dano mínimo é sempre 1 — assim armadura forte deixa ratos
## inofensivos, mas nunca deixa o player imortal.
const DEFENSE_REDUCTION_PER_POINT := 0.5
## Multiplicador do acerto crítico (chance vem do modificador `crit_chance`).
const CRIT_MULTIPLIER := 1.5
## Teto da redução de custo (`cost_reduction_pct`) — nunca de graça.
const MAX_COST_REDUCTION := 0.6

## Chaves de modificador reconhecidas (perks passivos em data/perks.json e
## buffs temporários de magias `type: "buff"`). Todas são somadas:
##  - melee_damage_pct / ranged_damage_pct / magic_damage_pct (0.05 = +5%)
##  - crit_chance (0.04 = 4%)
##  - defense (int, soma na defesa do equipamento)
##  - max_hp / max_mana / max_stamina (somados ao máximo da classe+level)
##  - hp_regen / mana_regen / stamina_regen (por segundo)
##  - cost_reduction_pct (custo de magias e do golpe melee)
##  - move_speed_pct (lido pelo player)
##  - damage_reduction_pct (v7, lendários: 0.1 = -10% do dano recebido,
##    depois da defesa; teto MAX_DAMAGE_REDUCTION)
const MODIFIER_KEYS := [
	"melee_damage_pct", "ranged_damage_pct", "magic_damage_pct", "crit_chance",
	"defense", "max_hp", "max_mana", "max_stamina",
	"hp_regen", "mana_regen", "stamina_regen",
	"cost_reduction_pct", "move_speed_pct", "damage_reduction_pct",
]
## Teto da redução de dano por modificador (nunca imortal).
const MAX_DAMAGE_REDUCTION := 0.6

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

# Modificadores. `_perk_mods` é SUBSTITUÍDO inteiro a cada recálculo
# (set_modifiers) — nunca acumulado — então load/reset não somam erro.
# `_timed_mods` são buffs com duração: [{mods: Dictionary, time: float}].
var _perk_mods: Dictionary = {}
## v7: passivos dos itens equipados (lendários) — canal separado dos perks
## (o PerkSystem substitui `_perk_mods` inteiro). Ver ItemEffects.
var _equip_mods: Dictionary = {}
var _timed_mods: Array = []
var _hp_regen_acc: float = 0.0
## true se o último compute_damage foi crítico (feedback visual/teste).
var last_hit_crit: bool = false

func _ready() -> void:
	hp = max_hp
	mana = max_mana
	stamina = max_stamina

func _process(delta: float) -> void:
	_tick_timed_mods(delta)
	if mana < max_mana:
		mana = minf(max_mana, mana + (mana_regen_per_sec + get_mod("mana_regen")) * delta)
		mana_changed.emit(mana, max_mana)
	if stamina < max_stamina:
		stamina = minf(max_stamina, stamina + (stamina_regen_per_sec + get_mod("stamina_regen")) * delta)
		stamina_changed.emit(stamina, max_stamina)
	var hp_regen := get_mod("hp_regen")
	if hp_regen > 0.0 and not is_dead and hp < max_hp:
		_hp_regen_acc += hp_regen * delta
		if _hp_regen_acc >= 1.0:
			var whole := int(_hp_regen_acc)
			_hp_regen_acc -= whole
			hp = mini(max_hp, hp + whole)
			hp_changed.emit(hp, max_hp)

# --- Modificadores (perks / buffs) -------------------------------------------

## Valor somado de um modificador (perks + buffs ativos). 0 se ausente.
func get_mod(key: String) -> float:
	var total := float(_perk_mods.get(key, 0.0)) + float(_equip_mods.get(key, 0.0))
	for entry: Dictionary in _timed_mods:
		total += float(entry["mods"].get(key, 0.0))
	return total

## Substitui os modificadores permanentes (perks). Recalcula os máximos;
## se um máximo subiu, o valor atual sobe junto (comprar +20 HP dá +20 HP).
func set_modifiers(mods: Dictionary) -> void:
	var old_hp := max_hp
	var old_mana := max_mana
	var old_stamina := max_stamina
	_perk_mods = mods.duplicate()
	_after_mods_changed(old_hp, old_mana, old_stamina)

## Substitui os passivos de equipamento (lendários). Mesmas chaves e mesma
## regra dos perks (máximo que sobe enche junto).
func set_equip_modifiers(mods: Dictionary) -> void:
	if mods == _equip_mods:
		return
	var old_hp := max_hp
	var old_mana := max_mana
	var old_stamina := max_stamina
	_equip_mods = mods.duplicate()
	_after_mods_changed(old_hp, old_mana, old_stamina)

func get_equip_modifiers() -> Dictionary:
	return _equip_mods.duplicate()

## Modificadores permanentes atuais (cópia) — pra UI/testes.
func get_modifiers() -> Dictionary:
	return _perk_mods.duplicate()

## Buff temporário (magias `type: "buff"`). Mesmas chaves dos perks.
func add_timed_modifier(mods: Dictionary, duration: float) -> void:
	if duration <= 0.0 or mods.is_empty():
		return
	var old_hp := max_hp
	var old_mana := max_mana
	var old_stamina := max_stamina
	_timed_mods.append({"mods": mods.duplicate(), "time": duration})
	_after_mods_changed(old_hp, old_mana, old_stamina)

## Buffs ativos (pra UI): [{mods, time}] — cópia.
func get_timed_modifiers() -> Array:
	return _timed_mods.duplicate(true)

func _tick_timed_mods(delta: float) -> void:
	if _timed_mods.is_empty():
		return
	var expired := false
	for entry: Dictionary in _timed_mods:
		entry["time"] = float(entry["time"]) - delta
		if entry["time"] <= 0.0:
			expired = true
	if expired:
		var old_hp := max_hp
		var old_mana := max_mana
		var old_stamina := max_stamina
		_timed_mods = _timed_mods.filter(func(e): return float(e["time"]) > 0.0)
		_after_mods_changed(old_hp, old_mana, old_stamina)

func _after_mods_changed(old_hp: int, old_mana: float, old_stamina: float) -> void:
	if _has_growth:
		_recompute_max_stats()
		if max_hp > old_hp:
			hp += max_hp - old_hp
		if max_mana > old_mana:
			mana += max_mana - old_mana
		if max_stamina > old_stamina:
			stamina += max_stamina - old_stamina
		hp = mini(hp, max_hp)
		mana = minf(mana, max_mana)
		stamina = minf(stamina, max_stamina)
		refresh()
	modifiers_changed.emit()

## Defesa efetiva: equipamento/mob + modificadores.
func get_total_defense() -> int:
	return defense + int(get_mod("defense"))

## Fator de custo de magias/golpe (1.0 = sem desconto).
func cost_multiplier() -> float:
	return 1.0 - clampf(get_mod("cost_reduction_pct"), 0.0, MAX_COST_REDUCTION)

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
	# Modo de teste (F12): player imortal e golpe dele mata na hora.
	if DebugMode.godmode:
		if DebugMode.is_player(self):
			return
		if source != null and DebugMode.is_player(source):
			amount = hp
		else:
			amount = mitigate(amount)
	else:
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
	if DebugMode.godmode and DebugMode.is_player(self):
		return true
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
	var total_def := get_total_defense()
	if total_def > 0:
		amount = maxi(1, amount - int(floor(total_def * DEFENSE_REDUCTION_PER_POINT)))
	var red := clampf(get_mod("damage_reduction_pct"), 0.0, MAX_DAMAGE_REDUCTION)
	if red > 0.0:
		amount = maxi(1, int(round(amount * (1.0 - red))))
	return amount

func spend_stamina(amount: float) -> bool:
	if DebugMode.godmode and DebugMode.is_player(self):
		return true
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

## Dano de saída com bônus por skill e por modificadores (`<track>_damage_pct`
## e `crit_chance`). Quem causa dano (player) chama isto em vez de mandar
## `base_damage` cru, pra refletir o skill-up e os perks no hit.
## `allow_crit = false` dá o valor sem sortear crítico (UI/testes).
func compute_damage(base: int, track: String, allow_crit: bool = true) -> int:
	var skill := _skill_for(track)
	var mult := 1.0 + skill * SKILL_DAMAGE_PER_LEVEL + get_mod(track + "_damage_pct")
	var dmg := float(base) * mult
	last_hit_crit = false
	var crit := get_mod("crit_chance")
	if allow_crit and crit > 0.0 and randf() < crit:
		dmg *= CRIT_MULTIPLIER
		last_hit_crit = true
	return int(round(dmg))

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
	_timed_mods.clear()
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
	max_hp = _base_max_hp + _hp_per_level * lv + int(get_mod("max_hp"))
	max_mana = _base_max_mana + _mana_per_level * lv + get_mod("max_mana")
	max_stamina = _base_max_stamina + _stamina_per_level * lv + get_mod("max_stamina")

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
