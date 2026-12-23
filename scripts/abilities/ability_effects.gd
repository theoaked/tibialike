extends RefCounted
## v9 (T1) — efeitos de acerto vindos de habilidades, somados aos dos itens
## equipados por `ItemEffects.equipped_effects` (hook de 1 linha lá). Mesmo
## formato de bloco do `effects` dos itens (ver item_effects.gd):
##  - encantamento de arma ativo (nó filho `V9WeaponEnchant`, criado por
##    weapon_enchant.gd): `elemental` + `on_hit` do elemento;
##  - passivo `bleed_chance` (árvore do Assassino/Bárbaro): chance de
##    sangrar no acerto (dps 3 × (1 + bleed_pct), 4 s).
## Não referencia ItemEffects (evita preload circular).

const ENCHANT_NODE := "V9WeaponEnchant"
const BLEED_BASE_DPS := 3.0
const BLEED_DURATION := 4.0

static func extra_effects(holder: Node) -> Array:
	var out: Array = []
	if holder == null or not is_instance_valid(holder):
		return out
	var ench := holder.get_node_or_null(ENCHANT_NODE)
	if ench != null and not ench.is_queued_for_deletion():
		out.append_array(ench.get("effects"))
	var st := holder.get_node_or_null("Stats")
	if st != null and st.has_method("get_mod"):
		var chance := float(st.call("get_mod", "bleed_chance"))
		if chance > 0.0:
			var dps := BLEED_BASE_DPS * (1.0 + float(st.call("get_mod", "bleed_pct")))
			out.append({"type": "on_hit", "kind": "burn", "element": "blood", "chance": minf(chance, 0.9),
				"dps": dps, "duration": BLEED_DURATION})
	return out

## Encantamento ativo do `holder` ("" = nenhum).
static func active_enchant(holder: Node) -> String:
	var ench := holder.get_node_or_null(ENCHANT_NODE) if is_instance_valid(holder) else null
	return String(ench.get("element")) if ench != null and not ench.is_queued_for_deletion() else ""
