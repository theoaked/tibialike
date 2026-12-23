extends RefCounted
## v14 — SOCO (`punch` em data/spells.json): ataque padrão básico de todo
## personagem, sem depender da arma. Sem class_name de propósito: quem usa
## faz `const Punch := preload("res://scripts/combat/punch.gd")` (player,
## ability_util, weapon_enchant, checagens).
##
## Dano dos PUNHOS (nunca a arma, nem a faca da mão oposta):
##   bruto  = golpe base do personagem (`melee_damage`, 16 em classes.json)
##            + UNARMED_BONUS (3, o mesmo do golpe sem arma)
##            + nível × LEVEL_FIST (0,25: os punhos endurecem com o nível —
##              +17 no 70, perto do ataque de uma arma do mesmo nível, que o
##              Soco não usa)
##            + `attack` das luvas equipadas (slot `gloves`)
##   golpe  = bruto × hit_mult, hit_mult = recarga do soco / recarga de
##            referência (weapon_types.json) × `dps_mult` do spell
##            → soco mais rápido que o Golpe, dano por segundo parecido
##   final  = Stats.compute_damage(golpe, "melee", crit, "unarmed",
##            bonus_pct = punch_damage_pct) — escala com Punhos, com
##            melee_damage_pct e unarmed_damage_pct como qualquer golpe.
## Recarga: `cooldown` do spell ÷ (1 + punch_speed_pct), mínimo MIN_COOLDOWN;
## o vigor por soco escala com a recarga (mesmo vigor por segundo do Golpe).
##
## "Base do monge": as ativas de monge com `"punch_base": true`
## (Rajada de Golpes, Palma Refletora) usam `damage(...)` × o fator delas;
## Punhos do Trovão (`punch_pct`) soma `punch_pct` × dano do Soco como raio
## fixo em cada acerto (ver weapon_enchant.gd / ItemEffects `flat`).

const SPELL_ID := "punch"
## Mesmo bônus do golpe sem arma (player.UNARMED_BONUS).
const UNARMED_BONUS := 3
const DEFAULT_COOLDOWN := 0.45
const MIN_COOLDOWN := 0.2
## Golpe base quando o dono não tem `melee_damage` (classes.json).
const DEFAULT_MELEE := 16
## Ataque dos punhos por nível do personagem (arredondado para baixo).
const LEVEL_FIST := 0.25

static func spell() -> Dictionary:
	return SpellDB.get_spell(SPELL_ID) if SpellDB.has_spell(SPELL_ID) else {}

static func is_punch(spell_id: String) -> bool:
	return spell_id == SPELL_ID

## `attack` das luvas equipadas (0 sem luvas / sem Equipment).
static func gloves_attack(holder: Node) -> int:
	var eq := holder.get_node_or_null("Equipment") as Equipment if holder and is_instance_valid(holder) else null
	if eq == null:
		return 0
	return int(ItemDB.get_equip(eq.get_item("gloves")).get("attack", 0))

## Golpe base do personagem (sem arma).
static func _melee_base(holder: Node) -> int:
	if holder and "melee_damage" in holder:
		return int(holder.get("melee_damage"))
	return int(PlayerClassDB.base_def().get("melee_damage", DEFAULT_MELEE))

## Recarga base (sem punch_speed_pct).
static func base_cooldown() -> float:
	return float(spell().get("cooldown", DEFAULT_COOLDOWN))

## Fator do dano por soco: recarga / referência × dps_mult.
static func hit_mult() -> float:
	return base_cooldown() / WeaponTypes.reference_cooldown() * float(spell().get("dps_mult", 1.0))

## Ataque dos punhos pelo nível (0 no nível 1..3).
static func level_attack(holder: Node) -> int:
	var st := holder.get_node_or_null("Stats") as Stats if holder and is_instance_valid(holder) else null
	return int(floor(float(st.level if st else 1) * LEVEL_FIST))

## Dano do soco antes da skill/modificadores ("dano dos punhos").
static func base_damage(holder: Node) -> int:
	var raw := _melee_base(holder) + UNARMED_BONUS + level_attack(holder) + gloves_attack(holder)
	return int(round(raw * hit_mult()))

## Recarga efetiva do soco (com punch_speed_pct).
static func cooldown(stats: Stats) -> float:
	var sp := stats.get_mod("punch_speed_pct") if stats else 0.0
	return maxf(MIN_COOLDOWN, base_cooldown() / maxf(0.5, 1.0 + sp))

## Dano final de um soco (× `mult`, para as ativas de monge). Sorteia
## crítico se `allow_crit` (stats.last_hit_crit fica certo).
static func damage(holder: Node, stats: Stats, allow_crit: bool = true, mult: float = 1.0) -> int:
	var dmg := stats.compute_damage(base_damage(holder), "melee", allow_crit, "unarmed", 0.0, 0.0,
		stats.get_mod("punch_damage_pct"))
	return maxi(1, int(round(dmg * mult)))
