extends Node
## Carrega data/items.json no boot. Use `ItemDB.get_item("gold_coin")`
## para acessar a definição. Adicionar/editar items: mexa no JSON, sem
## tocar em código.

const ITEMS_PATH := "res://data/items.json"

var _items: Dictionary = {}

func _ready() -> void:
	var f := FileAccess.open(ITEMS_PATH, FileAccess.READ)
	if f == null:
		push_error("ItemDB: não consegui abrir %s" % ITEMS_PATH)
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("ItemDB: %s não é um JSON object válido" % ITEMS_PATH)
		return
	_items = parsed

func get_item(item_id: String) -> Dictionary:
	if not _items.has(item_id):
		push_warning("ItemDB: item_id desconhecido: %s" % item_id)
		return {}
	return _items[item_id]

func has_item(item_id: String) -> bool:
	return _items.has(item_id)

func all_ids() -> Array:
	return _items.keys()

# --- Lendários (v7) ------------------------------------------------------------
# Item com `"rarity": "legendary"`, `"biome"` e `"effects"` (ver
# scripts/combat/item_effects.gd e docs/adding_content.md). Únicos por save:
# quem já caiu fica no LegendaryRegistry.

const BIOMES: Array[String] = ["forest", "desert", "plains", "snow", "cataclysm"]
const BIOME_NAMES := {
	"forest": "Floresta", "desert": "Deserto", "plains": "Planícies",
	"snow": "Neve", "cataclysm": "Cataclismo", "dungeon": "Masmorra",
}

func is_legendary(item_id: String) -> bool:
	return String(_items.get(item_id, {}).get("rarity", "")) == "legendary"

## Ids dos lendários do bioma (`""` = todos), na ordem do items.json.
## Contrato A ↔ L: o loot sorteia daqui, excluindo `LegendaryRegistry.is_found`.
func legendaries(biome: String = "") -> Array[String]:
	var out: Array[String] = []
	for id: String in _items.keys():
		if is_legendary(id) and (biome.is_empty() or String(_items[id].get("biome", "")) == biome):
			out.append(id)
	return out

## Lista `effects` do item (vazia se não tiver).
func get_effects(item_id: String) -> Array:
	var e = _items.get(item_id, {}).get("effects", [])
	return e if e is Array else []

## Bloco `equip` do item (`{slot, attack?, defense?, magic_power?,
## ranged?, classes?}`) ou {} se o item não é equipável.
func get_equip(item_id: String) -> Dictionary:
	if not _items.has(item_id):
		return {}
	return _items[item_id].get("equip", {})

func is_equipable(item_id: String) -> bool:
	return not get_equip(item_id).is_empty()

## v9: OBSOLETO — não há mais trava de classe; sempre true para equipáveis
## (mantido para scripts antigos).
func class_can_equip(item_id: String, _class_id: String = "") -> bool:
	return is_equipable(item_id)

## Resumo legível dos bônus de um equipável, ex: "Ataque 7 · Defesa 2".
## Usado em tooltips do inventário e na loja. Vazio se não for equipável.
func equip_summary(item_id: String) -> String:
	var eq := get_equip(item_id)
	if eq.is_empty():
		return ""
	var parts: Array[String] = []
	if int(eq.get("attack", 0)) != 0:
		parts.append("Ataque %d%s" % [int(eq["attack"]), " (distância)" if eq.get("ranged", false) else ""])
	if int(eq.get("defense", 0)) != 0:
		parts.append("Defesa %d" % int(eq["defense"]))
	if int(eq.get("magic_power", 0)) != 0:
		parts.append("Poder mágico %d" % int(eq["magic_power"]))
	return " · ".join(parts)

# --- Descrição rica e comparação (UI) ---------------------------------------
# Cores pensadas pro fundo de pergaminho (tooltip e painel de detalhes).

const COLOR_GOOD := "#2e7d1f"
const COLOR_BAD := "#b0281a"
const COLOR_MUTED := "#6e5638"
const COLOR_EFFECT := "#1f4f9a"
const TYPE_NAMES := {
	"ring": "Anel",
	"weapon": "Arma", "armor": "Armadura", "helmet": "Elmo", "shield": "Escudo",
	"legs": "Calças", "boots": "Botas", "gloves": "Luvas", "shoulders": "Ombreiras", "belt": "Cinto",
	"focus": "Foco mágico", "potion": "Poção", "misc": "Material", "quest": "Item de missão", "currency": "Moeda",
}
## Raridade (tier) → [nome, cor]. Sem campo `tier` no items.json, o tier
## sai do `value` (ver `tier()`).
const TIERS := {
	"common": ["Comum", "#3b2a1a"],
	"uncommon": ["Incomum", "#2e6b1e"],
	"rare": ["Raro", "#1f4f9a"],
	"epic": ["Épico", "#6b2a8a"],
	"quest": ["Missão", "#8a5a00"],
	"legendary": ["Lendário", "#c25400"],
}
## Laranja dos lendários fora do pergaminho (borda do slot, brilho no chão).
const LEGENDARY_COLOR := Color(1.0, 0.55, 0.1)

## Raridade do item: campo `rarity` (v12: common/uncommon/rare/epic/
## legendary) ou o antigo `tier` (katanas da v11); senão, itens de missão =
## "quest" e o resto pelo valor (≤50 comum, ≤200 incomum, ≤500 raro, acima
## épico).
func tier(item_id: String) -> String:
	var item: Dictionary = _items.get(item_id, {})
	var rarity := String(item.get("rarity", ""))
	if TIERS.has(rarity):
		return rarity
	if item.has("tier"):
		return String(item["tier"])
	if item.get("type") == "quest":
		return "quest"
	var value := int(item.get("value", 0))
	if value <= 50:
		return "common"
	if value <= 200:
		return "uncommon"
	if value <= 500:
		return "rare"
	return "epic"

func tier_color(item_id: String) -> String:
	return String(TIERS.get(tier(item_id), TIERS["common"])[1])

## Preço que a loja paga por 1 unidade (mesma conta do ShopPanel).
func sell_price(item_id: String, ratio: float = 0.5) -> int:
	return maxi(1, int(round(float(_items.get(item_id, {}).get("value", 1)) * ratio)))

## Valores comparáveis de um equipável: {Ataque, Distância, Defesa, Poder
## mágico} (armas `ranged` contam em Distância, as outras em Ataque — igual
## ao Equipment.get_attack).
func equip_stats(item_id: String) -> Dictionary:
	var eq := get_equip(item_id)
	var ranged: bool = eq.get("ranged", false)
	return {
		"Ataque": 0 if ranged else int(eq.get("attack", 0)),
		"Distância": int(eq.get("attack", 0)) if ranged else 0,
		"Defesa": int(eq.get("defense", 0)),
		"Poder mágico": int(eq.get("magic_power", 0)),
	}

## Descrição completa em BBCode (RichTextLabel): nome na cor da raridade,
## tipo/slot, stats, a skill que escala o item (v9: sem trava de classe;
## `class_id` ficou só por compatibilidade), efeito de uso, valor de venda e
## a descrição/lore. `sell_ratio` = fração do valor que a loja paga.
func describe(item_id: String, class_id: String = "", sell_ratio: float = 0.5) -> String:
	if not _items.has(item_id):
		return "[color=%s]Item desconhecido: %s[/color]" % [COLOR_BAD, item_id]
	if class_id.is_empty():
		class_id = GameState.player_class
	var item: Dictionary = _items[item_id]
	var lines: Array[String] = []
	lines.append("[b][color=%s]%s[/color][/b]" % [tier_color(item_id), _esc(String(item.get("name", item_id)))])
	var type := String(item.get("type", "misc"))
	var kind := String(TYPE_NAMES.get(type, type.capitalize()))
	var eq := get_equip(item_id)
	# v11: arma / mão oposta mostram o tipo (Espada, Faca, Escudo pesado...).
	var wt_name := WeaponTypes.type_name(item_id) if not eq.is_empty() else ""
	if not wt_name.is_empty():
		kind = wt_name
	elif type == "weapon" and not eq.is_empty():
		if eq.get("ranged", false):
			kind = "Arma à distância"
		elif int(eq.get("magic_power", 0)) > int(eq.get("attack", 0)):
			kind = "Cajado"
		else:
			kind = "Arma corpo a corpo"
	if type == "quest" or type == "currency":
		lines.append("[color=%s]%s[/color]" % [COLOR_MUTED, kind])
	else:
		var tier_name := String(TIERS.get(tier(item_id), TIERS["common"])[0])
		if is_legendary(item_id):
			var biome := String(item.get("biome", ""))
			lines.append("[color=%s]%s · [b][color=%s]%s[/color][/b] · %s[/color]" % [COLOR_MUTED, kind,
				tier_color(item_id), tier_name, String(BIOME_NAMES.get(biome, biome.capitalize()))])
		elif item.has("biome"):
			# v12: itens de bioma mostram de onde vêm.
			var b := String(item["biome"])
			lines.append("[color=%s]%s · [color=%s]%s[/color] · %s[/color]" % [COLOR_MUTED, kind,
				tier_color(item_id), tier_name, String(BIOME_NAMES.get(b, b.capitalize()))])
		else:
			lines.append("[color=%s]%s · %s[/color]" % [COLOR_MUTED, kind, tier_name])
	if not eq.is_empty():
		var st := equip_stats(item_id)
		for label in st.keys():
			if int(st[label]) != 0:
				lines.append("%s: [b]%d[/b]" % [label, int(st[label])])
		# v9: sem trava de classe — mostra a skill que escala o item.
		var sk := Equipment.item_skill(item_id)
		if Stats.SKILL_INFO.has(sk):
			lines.append("Escala com: [b]%s[/b]" % String(Stats.SKILL_INFO[sk]["name"]))
		for line: String in weapon_type_lines(item_id):
			lines.append(line)
	for line: String in ItemEffects.describe_lines(get_effects(item_id)):
		lines.append(line)
	if is_legendary(item_id):
		lines.append("[color=%s]Único: só existe um destes no mundo.[/color]" % tier_color(item_id))
	var effect: Dictionary = item.get("use_effect", {})
	if not effect.is_empty():
		lines.append("[color=%s]Uso: %s[/color]" % [COLOR_EFFECT, describe_use_effect(effect)])
	if type == "quest":
		lines.append("[color=%s]Não pode ser vendido.[/color]" % COLOR_MUTED)
	elif type != "currency":
		lines.append("Venda: [b]%d g[/b]" % sell_price(item_id, sell_ratio))
	var desc := String(item.get("description", ""))
	if not desc.is_empty():
		lines.append("[i][color=%s]%s[/color][/i]" % [COLOR_MUTED, _esc(desc)])
	var lore := String(item.get("lore", ""))
	if not lore.is_empty():
		lines.append("[i][color=%s]“%s”[/color][/i]" % [COLOR_MUTED, _esc(lore)])
	return "\n".join(lines)

## v11 — linhas do tipo da arma/mão oposta (tooltip): mãos, velocidade do
## golpe, dano por golpe, crítico, alcance, atordoar, peso, bloqueio e as
## habilidades do foco. Vazio se o item não tem tipo.
func weapon_type_lines(item_id: String) -> Array[String]:
	var out: Array[String] = []
	var type_id := WeaponTypes.of_item(item_id)
	if type_id.is_empty():
		if get_equip(item_id).get("slot") == "ring":
			for sid in WeaponTypes.granted_spells(item_id):
				var spell := SpellDB.get_spell(sid)
				out.append("[color=%s]Habilidade enquanto equipado: [b]%s[/b][/color]" % [COLOR_EFFECT, spell.get("name", sid)])
				out.append("Se a barra estiver cheia, use a aba Talentos para escolher o atalho.")
		return out
	var t := WeaponTypes.get_type(type_id)
	var hands_txt := ""
	if String(t.get("slot", "")) == "shield":
		hands_txt = "mão oposta"
	elif WeaponTypes.is_two_handed(item_id):
		hands_txt = "2 mãos"
	else:
		hands_txt = "1 mão"
	if WeaponTypes.can_offhand(item_id):
		hands_txt += " · também na mão oposta (com outra faca: golpes alternados, recarga ×%s)" % _num(WeaponTypes.dual_wield_mult())
	out.append("Tipo: [b]%s[/b] · %s" % [String(t.get("name", type_id)), hands_txt])
	if WeaponTypes.is_melee(item_id):
		var cd := WeaponTypes.cooldown(item_id)
		out.append("Velocidade do golpe: [b]%s[/b] (%s s · %s golpes/s)" % [speed_name(cd), _num(cd), _num(1.0 / cd)])
		var atk := int(get_equip(item_id).get("attack", 0))
		var base := int(PlayerClassDB.base_def().get("melee_damage", MELEE_BASE))
		out.append("Dano por golpe: [b]~%d[/b] (sem skill)" % int(round((base + atk) * WeaponTypes.hit_mult(item_id))))
		var crit := float(t.get("crit_chance", 0.0))
		if crit > 0.0:
			var mult := float(t.get("crit_mult", 0.0))
			out.append("[color=%s]Crítico do golpe +%s%s[/color]" % [COLOR_EFFECT, _pct(crit),
				(" (dano ×%s)" % _num(mult)) if mult > 0.0 else ""])
		if int(t.get("reach", 0)) >= 2:
			out.append("[color=%s]Alcance: %d tiles em linha à frente[/color]" % [COLOR_EFFECT, int(t["reach"])])
		if float(t.get("stun_chance", 0.0)) > 0.0:
			out.append("[color=%s]%s de chance de atordoar (%s s)[/color]" % [COLOR_EFFECT, _pct(t["stun_chance"]), _num(t.get("stun_time", 0.0))])
	elif String(t.get("slot", "")) == "weapon":
		out.append("[color=%s]Não golpeia: o ataque básico corpo a corpo vira soco.[/color]" % COLOR_MUTED)
	var cdm := float(t.get("cooldown_mult", 1.0))
	if cdm > 1.0:
		out.append("[color=%s]Golpes %s mais lentos[/color]" % [COLOR_BAD, _pct(cdm - 1.0)])
	var mods := WeaponTypes.item_mods(item_id)
	var ms := float(mods.get("move_speed_pct", 0.0))
	if ms < 0.0:
		out.append("[color=%s]Pesado: você anda %s mais devagar[/color]" % [COLOR_BAD, _pct(-ms)])
	elif ms > 0.0:
		out.append("[color=%s]Você anda %s mais rápido[/color]" % [COLOR_GOOD, _pct(ms)])
	var dr := float(mods.get("damage_reduction_pct", 0.0))
	if dr > 0.0:
		out.append("[color=%s]Bloqueia %s do dano recebido[/color]" % [COLOR_GOOD, _pct(dr)])
	var spells := WeaponTypes.granted_spells(item_id)
	if not spells.is_empty():
		var names: Array[String] = []
		for sid in spells:
			names.append(String(SpellDB.get_spell(sid).get("name", sid)) if SpellDB.has_spell(sid) else sid)
		out.append("[color=%s]Habilidades (enquanto equipado): [b]%s[/b][/color]" % [COLOR_EFFECT, ", ".join(names)])
	return out

## Golpe base do player (fallback; o valor real é o `melee_damage` da base
## `adventurer` em classes.json) usado na estimativa do tooltip.
const MELEE_BASE := 16

## Nome da velocidade pela recarga do golpe.
static func speed_name(cooldown: float) -> String:
	if cooldown <= 0.42:
		return "muito rápida"
	if cooldown <= 0.58:
		return "rápida"
	if cooldown <= 0.72:
		return "média"
	if cooldown <= 0.9:
		return "lenta"
	return "muito lenta"

static func _num(v) -> String:
	var f := float(v)
	if is_equal_approx(f, round(f)):
		return str(int(round(f)))
	return ("%.2f" % f).rstrip("0").replace(".", ",")

static func _pct(v) -> String:
	return _num(float(v) * 100.0) + "%"

## "restaura 25 HP e 20 de mana".
func describe_use_effect(effect: Dictionary) -> String:
	var parts: Array[String] = []
	if effect.has("heal"):
		parts.append("%d HP" % int(effect["heal"]))
	if effect.has("mana"):
		parts.append("%d de mana" % int(effect["mana"]))
	if effect.has("stamina"):
		parts.append("%d de stamina" % int(effect["stamina"]))
	return "restaura " + " e ".join(parts) if not parts.is_empty() else "—"

## Compara `item_id` com o item equipado no MESMO slot de `equipment`
## (Equipment do player). Devolve [{label, delta, current, value}] — uma
## entrada por stat que o novo OU o atual tenham (Ataque, Distância,
## Defesa, Poder mágico); `delta` = novo − atual. Vazio se o item não for
## equipável ou não houver Equipment. Slot vazio compara com 0.
func compare_with_equipped(item_id: String, equipment, slot := "") -> Array:
	var out: Array = []
	var eq := get_equip(item_id)
	if eq.is_empty() or equipment == null:
		return out
	if slot.is_empty():
		slot = String(eq.get("slot", ""))
		if slot == "ring":
			slot = equipment.target_slot_for(item_id)
	var current_id := String(equipment.get_item(slot))
	var new_st := equip_stats(item_id)
	var cur_st := equip_stats(current_id) if not current_id.is_empty() else {}
	for label in new_st.keys():
		var nv := int(new_st[label])
		var cv := int(cur_st.get(label, 0))
		if nv == 0 and cv == 0:
			continue
		out.append({"label": label, "delta": nv - cv, "current": cv, "value": nv})
	return out

## Bloco BBCode da comparação (tooltip / painel de detalhes): "▲ +4 Ataque"
## em verde, "▼ -2 Defesa" em vermelho. Vazio se não for equipável.
func compare_bbcode(item_id: String, equipment) -> String:
	var eq := get_equip(item_id)
	if eq.is_empty() or equipment == null:
		return ""
	var slot := String(eq.get("slot", ""))
	if slot == "ring":
		return "\n".join([_compare_slot(item_id, equipment, "ring"), _compare_slot(item_id, equipment, "ring2")])
	return _compare_slot(item_id, equipment, slot)

func _compare_slot(item_id: String, equipment, slot: String) -> String:
	var current_id := String(equipment.get_item(slot))
	var ring := slot in ["ring", "ring2"]
	var caption := String(Equipment.SLOT_NAMES.get(slot, slot))
	if current_id == item_id:
		return "[color=%s]Equipado%s.[/color]" % [COLOR_MUTED, " em " + caption if ring else ""]
	var lines: Array[String] = []
	if current_id.is_empty():
		if ring:
			return "[i]%s livre[/i]" % caption
		lines.append("Comparado com: [i]%s vazio[/i]" % caption.to_lower())
	else:
		var label := caption if ring else "Comparado com"
		lines.append("%s: [b]%s[/b]" % [label, _esc(String(get_item(current_id).get("name", current_id)))])
	for row: Dictionary in compare_with_equipped(item_id, equipment, slot):
		var d := int(row["delta"])
		if d > 0:
			lines.append("[color=%s]▲ +%d %s[/color]" % [COLOR_GOOD, d, row["label"]])
		elif d < 0:
			lines.append("[color=%s]▼ -%d %s[/color]" % [COLOR_BAD, -d, row["label"]])
		else:
			lines.append("[color=%s]= %s (igual)[/color]" % [COLOR_MUTED, row["label"]])
	# v12: passivos (velocidade das botas, crítico das luvas, vida do cinto...).
	for row: Dictionary in compare_passives(item_id, current_id):
		var d := float(row["delta"])
		var txt := _pct(absf(d)) if bool(row["pct"]) else _num(absf(d))
		if d > 0.0:
			lines.append("[color=%s]▲ +%s %s[/color]" % [COLOR_GOOD, txt, row["label"]])
		else:
			lines.append("[color=%s]▼ -%s %s[/color]" % [COLOR_BAD, txt, row["label"]])
	return "\n".join(lines)

## v12: diferença dos modificadores passivos (`effects` do tipo passive) entre
## o item e o equipado no slot: [{key, label, delta, pct}], só os que mudam.
func compare_passives(item_id: String, current_id: String) -> Array:
	var out: Array = []
	var nv := ItemEffects.passive_mods_of(get_effects(item_id))
	var cv := ItemEffects.passive_mods_of(get_effects(current_id)) if not current_id.is_empty() else {}
	var keys: Array = nv.keys()
	for k in cv.keys():
		if not keys.has(k):
			keys.append(k)
	for k in keys:
		var d := float(nv.get(k, 0.0)) - float(cv.get(k, 0.0))
		if absf(d) < 0.0001:
			continue
		var label := String(ItemEffects.MOD_NAMES.get(k, String(k) + " +%s")).replace(" +%s", "").replace(" -%s", "")
		out.append({"key": k, "label": label, "delta": d, "pct": String(k).ends_with("_pct") or k == "crit_chance"})
	return out

func _esc(text: String) -> String:
	return text.replace("[", "[lb]")
