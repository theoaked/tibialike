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
## v9: alguma skill ou os pontos de skill livres mudaram (criação, ponto
## gasto, level up, load). A UI (aba Skills) e o arquétipo escutam.
signal skills_changed
## Emitido uma vez por level ganho (se subir 2 de uma vez, emite 2x).
signal leveled_up(new_level: int)
## Modificadores (perks/buffs) mudaram — quem mostra stats derivados
## (velocidade, defesa total...) pode redesenhar.
signal modifiers_changed

# --- Skills (v9 — personagem sem classe) ---------------------------------------
## As 10 skills. Sobem SÓ com pontos (10 na criação, +1 por nível), nunca
## pelo uso. Ordem canônica (UI, perfis de arquétipo, saves).
const SKILL_IDS: Array[String] = [
	"blades", "heavy", "archery", "unarmed", "defense",
	"stealth", "elemental", "shadow", "holy", "nature",
]
## Nome, descrição curta e categoria (`track` = trilha de dano compatível:
## `<track>_damage_pct` dos perks antigos continua valendo para a skill).
const SKILL_INFO := {
	"blades": {"name": "Lâminas", "track": "melee", "desc": "Dano de espadas, adagas e cimitarras; crítico leve."},
	"heavy": {"name": "Armas Pesadas", "track": "melee", "desc": "Dano de machados, maças e montantes; vigor."},
	"archery": {"name": "Arquearia", "track": "ranged", "desc": "Dano de arcos e flechas."},
	"unarmed": {"name": "Punhos", "track": "melee", "desc": "Dano desarmado (sem arma) e de manoplas; vigor."},
	"defense": {"name": "Defesa", "track": "melee", "desc": "Vida máxima e defesa de escudo, armadura e elmo."},
	"stealth": {"name": "Furtividade", "track": "melee", "desc": "Chance de crítico e velocidade."},
	"elemental": {"name": "Magia Elemental", "track": "magic", "desc": "Magias de fogo, gelo e raio; mana."},
	"shadow": {"name": "Magia Sombria", "track": "magic", "desc": "Necromancia, maldições e dreno; mana."},
	"holy": {"name": "Magia Sagrada", "track": "magic", "desc": "Cura, luz e proteção; mana."},
	"nature": {"name": "Magia Natural", "track": "magic", "desc": "Natureza, espíritos, invocações e veneno; mana."},
}
const MAGIC_SKILLS: Array[String] = ["elemental", "shadow", "holy", "nature"]
const PHYSICAL_SKILLS: Array[String] = ["blades", "heavy", "archery", "unarmed", "defense", "stealth"]
## Teto por skill (resolve a pendência "skill sem teto" da v7).
const SKILL_CAP := 100
## Pontos e teto por skill na criação do personagem.
const CREATION_POINTS := 10
const CREATION_MAX_PER_SKILL := 5
## Pontos de skill ganhos por nível.
const SKILL_POINTS_PER_LEVEL := 1
## FÓRMULA ÚNICA DE DANO/EFEITO: skill_mult(id) = 1 + pontos × 0,05
## (+5% por ponto: 5 pontos = ×1,25; 20 = ×2,0; 50 = ×3,5; teto 100 = ×6,0).
## Multiplica o dano das armas/magias da skill, a cura (Sagrada) e, na
## Defesa, a defesa do equipamento (get_total_defense).
const SKILL_DAMAGE_PER_POINT := 0.05
## QA v9 (balanceamento): a Defesa multiplica a defesa do EQUIPAMENTO por
## 1 + pontos × 0,02 (5% por ponto deixava armadura pesada imune aos mobs do
## mesmo nível — ver tools/sim_balance_v9.gd) e as curas (Sagrada/qualquer
## skill de cura) escalam por 1 + pontos × 0,025 (`heal_mult`), metade do
## dano: com 5%/ponto uma build de cura curava mais que 3 mobs batendo.
const SKILL_DEFENSE_PER_POINT := 0.02
const SKILL_HEAL_PER_POINT := 0.025
## Crescimento de atributos por PONTO na skill (somado ao base + nível da
## `adventurer` em classes.json): {hp, mana, stamina}.
## max_hp = base + (nível-1)×por_nível + Σ pontos×hp (+ modificadores);
## idem mana e stamina. Ex.: 5 em Defesa = +45 HP. (QA v9: Elemental 1 → 2
## de vida por ponto — o mago puro era o único que caía para 1 mob a mais.)
const SKILL_GROWTH := {
	"blades": {"hp": 6, "mana": 1, "stamina": 6},
	"heavy": {"hp": 7, "mana": 0, "stamina": 8},
	"archery": {"hp": 3, "mana": 2, "stamina": 5},
	"unarmed": {"hp": 6, "mana": 2, "stamina": 6},
	"defense": {"hp": 9, "mana": 0, "stamina": 5},
	"stealth": {"hp": 3, "mana": 1, "stamina": 6},
	"elemental": {"hp": 2, "mana": 10, "stamina": 1},
	"shadow": {"hp": 2, "mana": 10, "stamina": 1},
	"holy": {"hp": 2, "mana": 8, "stamina": 1},
	"nature": {"hp": 3, "mana": 8, "stamina": 1},
}
## Regeneração: base da classe + por ponto nas skills mágicas (mana) ou
## físicas (stamina), com teto do bônus.
## QA v9: era 0,35/ponto (teto 12) — custos fixos viravam de graça no meio
## do jogo.
const MANA_REGEN_PER_MAGIC_POINT := 0.15
const MANA_REGEN_SKILL_CAP := 8.0
const STAMINA_REGEN_PER_PHYSICAL_POINT := 0.8
const STAMINA_REGEN_SKILL_CAP := 24.0
## Passivos das skills (somados em get_mod, com teto):
##  - crit_chance: Lâminas 0,2%/pt + Furtividade 0,5%/pt (teto 25%)
##  - move_speed_pct: Furtividade 0,3%/pt (teto 15%)
const SKILL_CRIT := {"blades": 0.002, "stealth": 0.005}
const SKILL_CRIT_CAP := 0.25
const SKILL_SPEED := {"stealth": 0.003}
const SKILL_SPEED_CAP := 0.15
## Skill padrão quando quem chama compute_damage só sabe a trilha antiga.
const TRACK_DEFAULT_SKILL := {"melee": "blades", "ranged": "archery", "magic": "elemental"}
## Cada ponto de defesa reduz o dano recebido nesta fração (2 de defesa =
## -1 de dano). Dano mínimo é sempre 1 — assim armadura forte deixa ratos
## inofensivos, mas nunca deixa o player imortal.
const DEFENSE_REDUCTION_PER_POINT := 0.5
## Multiplicador do acerto crítico (chance vem do modificador `crit_chance`).
## v11: o tipo da arma pode trocar no golpe (`crit_mult` em weapon_types.json).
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
##  - punch_damage_pct (v14: dano do Soco e das ativas de monge, somado
##    ao multiplicador como os outros `_damage_pct`) / punch_speed_pct
##    (v14: recarga do Soco ÷ (1 + valor)) — ver scripts/combat/punch.gd
const MODIFIER_KEYS := [
	"cooldown_reduction_pct",
	"melee_damage_pct", "ranged_damage_pct", "magic_damage_pct", "crit_chance",
	"defense", "max_hp", "max_mana", "max_stamina",
	"hp_regen", "mana_regen", "stamina_regen",
	"cost_reduction_pct", "move_speed_pct", "damage_reduction_pct",
	"punch_damage_pct", "punch_speed_pct",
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
# As recompensas de baixo valor também contam quando o ganho é fracionado.
var _xp_fraction := 0.0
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

# Skills (v9): id -> pontos (0..SKILL_CAP). Ver SKILL_IDS / skill_mult.
var skills: Dictionary = {}
## Pontos de skill livres para gastar (spend_skill_point).
var skill_points: int = 0
# Regens base (da classe), antes do bônus das skills.
var _base_mana_regen: float = 2.0
var _base_stamina_regen: float = 12.0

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
	var total := float(_perk_mods.get(key, 0.0)) + float(_equip_mods.get(key, 0.0)) + _skill_mod(key)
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
## v9: a defesa do equipamento escala com a skill Defesa (skill_mult).
func get_total_defense() -> int:
	return int(round(defense * defense_mult())) + int(get_mod("defense"))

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
	# v10: quadros de invencibilidade (rolamento do player).
	if invulnerable:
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

## v10: enquanto true, `take_damage` ignora todo dano (rolamento).
var invulnerable := false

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

## Aplica a taxa apenas ao XP recebido em combate e em missões.
func reward_xp(base: int) -> void:
	if base <= 0:
		return
	var total := base * GameOptions.xp_multiplier + _xp_fraction
	var whole := floori(total)
	_xp_fraction = total - whole
	add_xp(whole)

func add_xp(amount: int) -> void:
	if amount <= 0:
		return
	xp += amount
	var gained_levels: Array[int] = []
	while xp >= xp_to_next_level():
		xp -= xp_to_next_level()
		level += 1
		gained_levels.append(level)
		if _has_growth:
			skill_points += SKILL_POINTS_PER_LEVEL
	if not gained_levels.is_empty() and _has_growth:
		# Subir de nível aumenta os máximos e enche as barras (recompensa
		# imediata pra quem está no meio da caçada).
		_recompute_max_stats()
		hp = max_hp
		mana = max_mana
		stamina = max_stamina
		refresh()
	xp_changed.emit(xp, level)
	if not gained_levels.is_empty() and _has_growth:
		skills_changed.emit()
	for lv in gained_levels:
		leveled_up.emit(lv)

static func xp_for_level(current_level: int) -> int:
	return current_level * 100

func xp_to_next_level() -> int:
	return xp_for_level(level)

## Dano de saída: `base × (skill_mult(skill) + <track>_damage_pct +
## <skill>_damage_pct)` e sorteio de crítico (`crit_chance`).
## `track` = "melee" | "ranged" | "magic" (ou direto um id de skill).
## `skill_id` = skill que escala o ataque (arma equipada, `skill` da magia);
## vazio = a do `track` se ele for um id de skill; senão NENHUMA skill
## entra (×1) — quem chama multiplica por skill_mult (habilidades T1/T2).
## Também aceita Array de skills (usa a mais alta — ataques básicos).
## `allow_crit = false` dá o valor sem sortear crítico (UI/testes).
## v11 — crítico por arma (golpe corpo a corpo): `crit_bonus` soma à chance
## e `crit_mult` > 0 troca o multiplicador (katana ×2,25); 0 = CRIT_MULTIPLIER.
## v14: `bonus_pct` soma ao multiplicador como um `_damage_pct` a mais (o
## Soco passa `punch_damage_pct`).
func compute_damage(base: int, track: String, allow_crit: bool = true, skill_id: Variant = "",
		crit_bonus: float = 0.0, crit_mult: float = 0.0, bonus_pct: float = 0.0) -> int:
	var trk := track
	if SKILL_INFO.has(track):
		trk = String(SKILL_INFO[track]["track"])
	# Sem skill explícita (e track que não é skill) = SEM fator de skill: quem
	# chama aplica skill_mult por fora (contrato das habilidades T1/T2:
	# compute_damage(base, track) × skill_mult(skill)) — evita escala dupla.
	var explicit := SKILL_INFO.has(track) or (skill_id is Array and not (skill_id as Array).is_empty()) \
		or (skill_id is String and not String(skill_id).is_empty())
	var mult := 1.0 + get_mod(trk + "_damage_pct") + bonus_pct
	if explicit:
		var sk := resolve_skill(skill_id, track)
		mult += (skill_mult(sk) - 1.0) + get_mod(sk + "_damage_pct")
	var dmg := float(base) * maxf(0.0, mult)
	last_hit_crit = false
	var crit := get_mod("crit_chance") + crit_bonus
	if allow_crit and crit > 0.0 and randf() < crit:
		dmg *= crit_mult if crit_mult > 0.0 else CRIT_MULTIPLIER
		last_hit_crit = true
	return int(round(dmg))

## Skill efetiva de um ataque: `skill_id` (String ou Array = a mais alta);
## vazio cai no `track` (se for skill) ou no padrão da trilha.
func resolve_skill(skill_id: Variant, track: String = "") -> String:
	if skill_id is Array:
		return best_skill(skill_id)
	var sid := String(skill_id) if skill_id != null else ""
	if SKILL_INFO.has(sid):
		return sid
	if SKILL_INFO.has(track):
		return track
	return String(TRACK_DEFAULT_SKILL.get(track, "blades"))

## A skill mais alta da lista (empate: a primeira).
func best_skill(ids: Array) -> String:
	var best := ""
	for v in ids:
		var id := String(v)
		if not SKILL_INFO.has(id):
			continue
		if best.is_empty() or get_skill(id) > get_skill(best):
			best = id
	return best if not best.is_empty() else "blades"

## OBSOLETO (v9): skills não sobem mais pelo uso. Não faz nada; mantido só
## para scripts antigos não quebrarem.
func register_skill_use(_track: String) -> void:
	pass

# --- Skills (v9) ----------------------------------------------------------------

## Pontos na skill (0 se desconhecida).
func get_skill(id: String) -> int:
	return int(skills.get(id, 0))

## Multiplicador de dano/efeito da skill: 1 + pontos × SKILL_DAMAGE_PER_POINT.
## Skill desconhecida = 1.0.
func skill_mult(id: String) -> float:
	return 1.0 + get_skill(id) * SKILL_DAMAGE_PER_POINT

## Multiplicador da defesa do equipamento pela skill Defesa
## (1 + pontos × SKILL_DEFENSE_PER_POINT).
func defense_mult() -> float:
	return 1.0 + get_skill("defense") * SKILL_DEFENSE_PER_POINT

## Multiplicador de CURA da skill (1 + pontos × SKILL_HEAL_PER_POINT). Curas
## usam este no lugar de skill_mult.
func heal_mult(id: String) -> float:
	return 1.0 + get_skill(id) * SKILL_HEAL_PER_POINT

## Teto da skill (hoje igual para todas: SKILL_CAP).
func skill_cap(_id: String = "") -> int:
	return SKILL_CAP

## Arquétipo atual (classe informativa) pelas skills:
## {id, name, description, score} (score = cosseno 0..1). Vazio sem skills.
func get_archetype() -> Dictionary:
	if total_skill_points() <= 0:
		return {}
	var db: Node = Engine.get_main_loop().root.get_node_or_null("/root/PlayerClassDB") if Engine.get_main_loop() is SceneTree else null
	if db == null:
		return {}
	var rank: Array = db.archetype_ranking(get_skills())
	if rank.is_empty():
		return {}
	var id := String(rank[0]["id"])
	return {"id": id, "name": db.archetype_name(id), "description": db.archetype_description(id), "score": float(rank[0]["score"])}

## Cópia de todas as skills ({id: pontos}, sempre com as 10).
func get_skills() -> Dictionary:
	var out := {}
	for id: String in SKILL_IDS:
		out[id] = get_skill(id)
	return out

## Soma dos pontos nas skills.
func total_skill_points() -> int:
	var t := 0
	for id: String in SKILL_IDS:
		t += get_skill(id)
	return t

## "" se dá pra gastar 1 ponto na skill; senão o motivo.
func skill_block_reason(id: String) -> String:
	if not SKILL_INFO.has(id):
		return "Skill desconhecida."
	if get_skill(id) >= SKILL_CAP:
		return "Skill no máximo (%d)." % SKILL_CAP
	if skill_points <= 0:
		return "Sem pontos de skill."
	return ""

func can_spend_skill_point(id: String) -> bool:
	return skill_block_reason(id).is_empty()

## Gasta 1 ponto livre na skill. false se não pode (sem toast — a UI decide).
func spend_skill_point(id: String) -> bool:
	if not can_spend_skill_point(id):
		return false
	skill_points -= 1
	_set_skill_values(_with(id, get_skill(id) + 1))
	return true

## Substitui todas as skills (criação, migração, testes). Valores fora de
## 0..SKILL_CAP são cortados; ids desconhecidos ignorados. `free_points` < 0
## mantém os pontos livres atuais.
func set_skills(values: Dictionary, free_points: int = -1) -> void:
	if free_points >= 0:
		skill_points = free_points
	_set_skill_values(values)

func _with(id: String, v: int) -> Dictionary:
	var d := get_skills()
	d[id] = v
	return d

func _set_skill_values(values: Dictionary) -> void:
	var old_hp := max_hp
	var old_mana := max_mana
	var old_stamina := max_stamina
	skills.clear()
	for id: String in SKILL_IDS:
		var v := clampi(int(values.get(id, 0)), 0, SKILL_CAP)
		if v > 0:
			skills[id] = v
	_after_mods_changed(old_hp, old_mana, old_stamina)
	skills_changed.emit()

## Distribuição válida para a criação? (exatamente CREATION_POINTS, nenhuma
## skill acima de CREATION_MAX_PER_SKILL, só ids conhecidos.)
static func is_valid_creation(values: Dictionary) -> bool:
	var total := 0
	for k in values.keys():
		if not SKILL_INFO.has(String(k)):
			return false
		var v := int(values[k])
		if v < 0 or v > CREATION_MAX_PER_SKILL:
			return false
		total += v
	return total == CREATION_POINTS

## Bônus passivo das skills para a chave de modificador (ver SKILL_CRIT).
func _skill_mod(key: String) -> float:
	if skills.is_empty():
		return 0.0
	match key:
		"crit_chance":
			var c := 0.0
			for id in SKILL_CRIT:
				c += get_skill(id) * float(SKILL_CRIT[id])
			return minf(c, SKILL_CRIT_CAP)
		"move_speed_pct":
			var m := 0.0
			for id in SKILL_SPEED:
				m += get_skill(id) * float(SKILL_SPEED[id])
			return minf(m, SKILL_SPEED_CAP)
	return 0.0

## Soma dos pontos de skill × crescimento de `field` ("hp"|"mana"|"stamina").
func _skill_growth(field: String) -> float:
	var t := 0.0
	for id in skills.keys():
		t += int(skills[id]) * float(SKILL_GROWTH.get(id, {}).get(field, 0))
	return t

func _points_in(ids: Array[String]) -> int:
	var t := 0
	for id in ids:
		t += get_skill(id)
	return t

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
	_base_mana_regen = float(stats_dict.get("mana_regen_per_sec", mana_regen_per_sec))
	_base_stamina_regen = float(stats_dict.get("stamina_regen_per_sec", stamina_regen_per_sec))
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
	max_hp = _base_max_hp + _hp_per_level * lv + int(_skill_growth("hp")) + int(get_mod("max_hp"))
	max_mana = _base_max_mana + _mana_per_level * lv + _skill_growth("mana") + get_mod("max_mana")
	max_stamina = _base_max_stamina + _stamina_per_level * lv + _skill_growth("stamina") + get_mod("max_stamina")
	mana_regen_per_sec = _base_mana_regen + minf(MANA_REGEN_SKILL_CAP, _points_in(MAGIC_SKILLS) * MANA_REGEN_PER_MAGIC_POINT)
	stamina_regen_per_sec = _base_stamina_regen + minf(STAMINA_REGEN_SKILL_CAP, _points_in(PHYSICAL_SKILLS) * STAMINA_REGEN_PER_PHYSICAL_POINT)

## Serialização para save/load. Não inclui max_* nem regen — esses vêm
## da base + level + skills (ver _recompute_max_stats). v9: `skills` e
## `skill_points` (os antigos melee_skill/uses foram descartados).
func serialize() -> Dictionary:
	return {
		"hp": hp,
		"mana": mana,
		"stamina": stamina,
		"xp": xp,
		"xp_fraction": _xp_fraction,
		"level": level,
		"skills": get_skills(),
		"skill_points": skill_points,
	}

func deserialize(data: Dictionary) -> void:
	# Level primeiro: os máximos dependem dele, e hp/mana salvos podem ser
	# maiores que o máximo do level 1.
	xp = int(data.get("xp", 0))
	_xp_fraction = fposmod(float(data.get("xp_fraction", 0.0)), 1.0)
	level = int(data.get("level", 1))
	# v9: skills antes dos máximos (dão vida/mana/vigor). Save sem `skills`
	# mantém as atuais (a migração v4 do SaveSystem já preenche).
	if data.has("skills"):
		skills.clear()
		var saved: Dictionary = data["skills"]
		for id: String in SKILL_IDS:
			var v := clampi(int(saved.get(id, 0)), 0, SKILL_CAP)
			if v > 0:
				skills[id] = v
	if data.has("skill_points"):
		skill_points = maxi(0, int(data["skill_points"]))
	_recompute_max_stats()
	hp = mini(int(data.get("hp", max_hp)), max_hp)
	mana = minf(float(data.get("mana", max_mana)), max_mana)
	stamina = minf(float(data.get("stamina", max_stamina)), max_stamina)
	is_dead = hp <= 0
	refresh()
	skills_changed.emit()
