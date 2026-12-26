extends Node
class_name Equipment
## Equipamento do dono (player). 11 slots, inclusive dois anéis.
## Tudo que soma atributos itera `SLOTS`, então os slots
## novos entram na defesa, no poder mágico, nos passivos (ItemEffects) e na
## skill `defense` sem código extra. Save antigo (4 slots) carrega com os
## novos vazios (`deserialize` lê cada slot com padrão "").
## Cada slot guarda só o `item_id` ("" = vazio) — os bônus são lidos do
## bloco `equip` do item em data/items.json via ItemDB, então rebalancear um
## item no JSON reflete na hora, inclusive em saves antigos.
##
## Espera ser filho de uma entidade com `Inventory` e `Stats` irmãos:
##  - equipar tira o item do Inventory (e devolve o que estava no slot);
##  - desequipar devolve ao Inventory (falha se estiver cheio);
##  - a defesa total é empurrada para `Stats.defense` a cada mudança.
##
## Ataque e poder mágico são lidos sob demanda por quem causa dano
## (player no melee, SpellCaster nas magias) via get_attack/get_magic_power.
##
## v11 — MÃOS (tipos em data/weapon_types.json, ver WeaponTypes):
##  - o slot `shield` é a **mão oposta** (escudo, escudo pesado, foco ou
##    faca) — o id continua `shield` por compatibilidade com o save;
##  - arma de 2 mãos devolve o item da mão oposta ao inventário, e equipar
##    algo na mão oposta com uma arma de 2 mãos devolve a arma; sem espaço
##    para guardar o que sai, recusa e avisa;
##  - faca na mão oposta só com faca na mão principal (dual wield —
##    `equip_from_inventory(i, true)`); trocar a principal por outra coisa
##    devolve a faca da oposta, e tirar a faca principal passa a da oposta
##    para a principal;
##  - focos (`equip.grants_spells`) dão magias enquanto equipados: entram em
##    PerkSystem.known_spells, vão para slots livres da barra ao equipar e
##    saem da barra ao desequipar (PerkSystem.sanitize_loadout);
##  - o peso (`mods` do tipo) entra no Stats pelo canal de passivos de
##    equipamento (ItemEffects.passive_mods → Stats.set_equip_modifiers),
##    recalculado do zero a cada troca — não acumula ao reequipar/carregar.

signal changed

## Ordem = ordem no save; slots novos sempre no fim (compatibilidade).
const SLOTS: Array[String] = ["weapon", "armor", "helmet", "shield", "legs", "boots", "gloves", "shoulders", "belt", "ring", "ring2"]
const SLOT_NAMES := {
	"weapon": "Arma",
	"armor": "Armadura",
	"helmet": "Elmo",
	"shield": "Mão oposta",
	"legs": "Calças",
	"boots": "Botas",
	"gloves": "Luvas",
	"shoulders": "Ombros",
	"belt": "Cinto",
	"ring": "Anel 1",
	"ring2": "Anel 2",
}

# slot -> item_id ("" = vazio)
var slots: Dictionary = {}
# Magias dadas pelos focos na última troca (pra saber o que entrou/saiu).
var _granted: Array[String] = []
# v12: tipo da arma da mão principal na última troca (magias de arco).
var _weapon_type := ""

func _ready() -> void:
	for s in SLOTS:
		slots[s] = ""

func get_item(slot: String) -> String:
	return String(slots.get(slot, ""))

## O item vai num slot de equipamento? v9: sem trava de classe — qualquer
## personagem equipa qualquer item; o poder dele escala com a skill do item
## (ver `item_skill`).
func can_equip(item_id: String) -> bool:
	var eq := ItemDB.get_equip(item_id)
	return not eq.is_empty() and SLOTS.has(String(eq.get("slot", "")))

## v9 — skill que escala o item (id de Stats.SKILL_IDS):
##  - campo `skill` no bloco `equip` do items.json, se houver;
##  - v11: senão a `skill` do tipo (data/weapon_types.json);
##  - senão: armadura/elmo/escudo e os slots v12 (calças, botas, luvas,
##    ombros, cinto) → `defense`; arco (`ranged`) → `archery`;
##    cajado (poder mágico > ataque) → `elemental`; outra arma → `blades`.
## "" se não for equipável.
static func item_skill(item_id: String) -> String:
	var eq := ItemDB.get_equip(item_id)
	if eq.is_empty():
		return ""
	var explicit := String(eq.get("skill", ""))
	if not explicit.is_empty():
		return explicit
	var slot := String(eq.get("slot", ""))
	if slot == "ring":
		return ""  # Os valores fixos dos anéis independem das skills de armadura.
	if slot != "weapon" and slot != "shield":
		return "defense"
	var type_skill := String(WeaponTypes.get_type(WeaponTypes.of_item(item_id)).get("skill", ""))
	if not type_skill.is_empty():
		return type_skill
	if slot != "weapon":
		return "defense"
	if bool(eq.get("ranged", false)):
		return "archery"
	if int(eq.get("magic_power", 0)) > int(eq.get("attack", 0)):
		return "elemental"
	return "blades"

## Skill da arma equipada ("unarmed" sem arma).
func weapon_skill() -> String:
	var w := get_item("weapon")
	return "unarmed" if w.is_empty() else item_skill(w)

## Skill do golpe corpo a corpo: a da arma; sem arma ou com arco, Punhos.
func melee_skill() -> String:
	var w := get_item("weapon")
	if w.is_empty() or not WeaponTypes.is_melee(w):
		return "unarmed"
	return item_skill(w)

# --- Mãos (v11) ------------------------------------------------------------------

## Faca que está na mão oposta ("" se a oposta tem escudo/foco ou nada).
func offhand_weapon() -> String:
	var off := get_item("shield")
	if off.is_empty() or String(ItemDB.get_equip(off).get("slot", "")) != "weapon":
		return ""
	return off

## Faca nas duas mãos?
func is_dual_wielding() -> bool:
	return not offhand_weapon().is_empty() and WeaponTypes.can_offhand(get_item("weapon"))

## Anéis priorizam o espaço vazio, depois Anel 1. O comando alternativo
## escolhe o outro anel ou, para facas, a mão oposta.
func target_slot_for(item_id: String, to_offhand: bool = false) -> String:
	if not can_equip(item_id):
		return ""
	if ItemDB.get_equip(item_id)["slot"] == "ring":
		var second := not get_item("ring").is_empty() and get_item("ring2").is_empty()
		return "ring2" if second != to_offhand else "ring"
	if to_offhand:
		return "shield" if WeaponTypes.fits_offhand(item_id) else ""
	return String(ItemDB.get_equip(item_id)["slot"])

## Slots que precisam esvaziar (voltar ao inventário) para o item entrar em
## `target`, além do próprio `target`. Ex.: arma de 2 mãos → ["shield"].
func _displaced_by(item_id: String, target: String) -> Array[String]:
	var out: Array[String] = []
	if target == "weapon":
		var off := get_item("shield")
		if not off.is_empty():
			if WeaponTypes.is_two_handed(item_id):
				out.append("shield")
			elif not offhand_weapon().is_empty() and not WeaponTypes.can_offhand(item_id):
				out.append("shield")  # faca da oposta sem faca na principal
	elif target == "shield":
		var w := get_item("weapon")
		if not w.is_empty() and WeaponTypes.is_two_handed(w):
			out.append("weapon")
	return out

## "" se o item pode entrar em `target` agora; senão o motivo (toast).
func equip_block_reason(item_id: String, target: String) -> String:
	if target.is_empty():
		return "Não dá para equipar isso aí."
	if target == "shield" and String(ItemDB.get_equip(item_id).get("slot", "")) == "weapon":
		if not WeaponTypes.can_offhand(item_id):
			return "Essa arma não vai na mão oposta."
		var main := get_item("weapon")
		if main.is_empty() or not WeaponTypes.can_offhand(main):
			return "Faca na mão oposta só com uma faca na mão principal."
	return ""

## Motivo para NÃO pôr o item do inventário na mão oposta ("" = pode). A UI
## usa para habilitar o botão "Mão oposta".
func offhand_block_reason(item_id: String) -> String:
	if not WeaponTypes.can_offhand(item_id):
		return "Só facas vão na mão oposta como arma."
	return equip_block_reason(item_id, "shield")

## Equipa o item que está no slot `index` do Inventory irmão. O item que
## estava equipado (se houver) volta pro inventário — como equipáveis não
## empilham, tirar 1 do slot sempre libera espaço pra troca. v11:
## `to_offhand` põe a faca na mão oposta; arma de 2 mãos também devolve a
## mão oposta (e vice-versa) — sem espaço para tudo, recusa e avisa.
func equip_from_inventory(index: int, to_offhand: bool = false) -> bool:
	var inv := _inventory()
	if inv == null or index < 0 or index >= inv.slots.size():
		return false
	var slot_data: Dictionary = inv.slots[index]
	if slot_data.is_empty():
		return false
	var item_id := String(slot_data["item_id"])
	if not ItemDB.is_equipable(item_id):
		return false
	if not can_equip(item_id):
		return false
	var target_slot := target_slot_for(item_id, to_offhand)
	var reason := equip_block_reason(item_id, target_slot)
	if not reason.is_empty():
		EventBus.toast_requested.emit(reason)
		return false
	# O que volta pro inventário: o do slot + o que a regra de mãos tira.
	var back: Array[String] = []
	for s in [target_slot] + _displaced_by(item_id, target_slot):
		if not get_item(s).is_empty() and not back.has(s):
			back.append(s)
	var room := _free_slots(inv) + (1 if int(slot_data["count"]) <= 1 else 0)
	if back.size() > room:
		var names: Array[String] = []
		for s in back:
			names.append(String(ItemDB.get_item(get_item(s)).get("name", get_item(s))))
		EventBus.toast_requested.emit("Inventário cheio: sem espaço para guardar %s." % " e ".join(names))
		return false
	inv.take_from_slot(index, 1)
	var returned: Array[String] = []
	for s in back:
		returned.append(get_item(s))
		slots[s] = ""
	slots[target_slot] = item_id
	for id in returned:
		inv.add_item(id, 1)
	for s in back:
		if s != target_slot:
			_on_equipment_changed(s)
	_on_equipment_changed(target_slot)
	return true

## Atalho da mão oposta ou do segundo destino de anel.
func equip_offhand_from_inventory(index: int) -> bool:
	return equip_from_inventory(index, true)

## Equipa direto, sem passar pelo inventário (kit inicial). v11: arma de 2
## mãos manda o item da mão oposta para o inventário; item de mão oposta com
## arma de 2 mãos vai para o inventário (a arma fica). Sem inventário, o que
## não cabe some (só testes).
func equip_direct(item_id: String, to_offhand: bool = false) -> bool:
	var target_slot := target_slot_for(item_id, to_offhand)
	if not SLOTS.has(target_slot):
		push_warning("Equipment: item %s não é equipável." % item_id)
		return false
	var inv := _inventory()
	if target_slot == "shield" and (WeaponTypes.is_two_handed(get_item("weapon")) \
			or not equip_block_reason(item_id, target_slot).is_empty()):
		if inv:
			inv.add_item(item_id, 1)
		return false
	for s in _displaced_by(item_id, target_slot):
		var old := get_item(s)
		slots[s] = ""
		if inv and not old.is_empty():
			inv.add_item(old, 1)
		_on_equipment_changed(s)
	slots[target_slot] = item_id
	_on_equipment_changed(target_slot)
	return true

## Devolve o item do slot ao inventário. Falha (e avisa) se não couber.
## v11: tirar a faca da mão principal com outra na oposta passa a da oposta
## para a principal.
func unequip(slot: String) -> bool:
	var item_id := get_item(slot)
	if item_id.is_empty():
		return false
	var inv := _inventory()
	if inv == null:
		return false
	if inv.add_item(item_id, 1) > 0:
		EventBus.toast_requested.emit("Inventário cheio.")
		return false
	slots[slot] = ""
	if slot == "weapon" and not offhand_weapon().is_empty():
		slots["weapon"] = slots["shield"]
		slots["shield"] = ""
		_on_equipment_changed("shield")
	_on_equipment_changed(slot)
	return true

## Soma de `attack` dos itens equipados para a trilha de dano. Armas com
## `"ranged": true` (arcos) só contam em `ranged`; as demais só em `melee`.
## Trilha `magic` não usa ataque (usa get_magic_power).
## v11: a faca da mão oposta não soma — `hand = "off"` troca o ataque da
## arma principal pelo dela (golpe da mão oposta no dual wield).
func get_attack(track: String = "melee", hand: String = "main") -> int:
	if track != "melee" and track != "ranged":
		return 0
	var off_weapon := offhand_weapon()
	var total := 0
	for s in SLOTS:
		var id := get_item(s)
		if s == "shield" and not off_weapon.is_empty():
			continue
		if s == "weapon" and hand == "off" and not off_weapon.is_empty():
			id = off_weapon
		var eq := ItemDB.get_equip(id)
		if eq.is_empty():
			continue
		var is_ranged: bool = eq.get("ranged", false)
		if is_ranged == (track == "ranged"):
			total += int(eq.get("attack", 0))
	return total

func get_defense() -> int:
	return _sum_field("defense")

func get_magic_power() -> int:
	return _sum_field("magic_power")

func _sum_field(field: String) -> int:
	var total := 0
	for s in SLOTS:
		total += int(ItemDB.get_equip(get_item(s)).get(field, 0))
	return total

## Perfil do golpe corpo a corpo com o equipamento atual:
## {type, cooldown (recarga efetiva, s), hit_mult (fator do dano por golpe),
##  crit_chance (soma ao crítico), crit_mult (0 = padrão do Stats),
##  reach (tiles em linha; 0 = arco de 3), stun_chance, stun_time, dual}.
## Sem arma ou com arco: recarga de referência e fator 1 (o soco antigo).
func melee_profile() -> Dictionary:
	var w := get_item("weapon")
	var melee_id := w if not w.is_empty() and WeaponTypes.is_melee(w) else ""
	var t := WeaponTypes.get_type(WeaponTypes.of_item(melee_id)) if not melee_id.is_empty() else {}
	var dual := is_dual_wielding()
	var cd := WeaponTypes.cooldown(melee_id)
	if dual:
		cd *= WeaponTypes.dual_wield_mult()
	var off := get_item("shield")
	if not off.is_empty() and offhand_weapon().is_empty():
		cd *= float(WeaponTypes.get_type(WeaponTypes.of_item(off)).get("cooldown_mult", 1.0))
	return {
		"type": WeaponTypes.of_item(melee_id),
		"cooldown": cd,
		"hit_mult": WeaponTypes.hit_mult(melee_id),
		"crit_chance": float(t.get("crit_chance", 0.0)),
		"crit_mult": float(t.get("crit_mult", 0.0)),
		"reach": int(t.get("reach", 0)),
		"stun_chance": float(t.get("stun_chance", 0.0)),
		"stun_time": float(t.get("stun_time", 0.0)),
		"dual": dual,
	}

## Modificadores do Stats vindos dos tipos dos itens equipados (peso =
## `move_speed_pct` negativo, bloqueio do escudo pesado). ItemEffects soma
## aos passivos dos lendários.
func type_mods() -> Dictionary:
	var out := {}
	for s in SLOTS:
		var id := get_item(s)
		if id.is_empty():
			continue
		var m := WeaponTypes.item_mods(id)
		for k in m:
			out[k] = float(out.get(k, 0.0)) + float(m[k])
	return out

## Magias dadas pelos itens equipados (focos), sem repetição.
func granted_spells() -> Array[String]:
	var out: Array[String] = []
	for s in SLOTS:
		var id := get_item(s)
		if id.is_empty():
			continue
		for sid in WeaponTypes.granted_spells(id):
			if not out.has(sid):
				out.append(sid)
	return out

func _on_equipment_changed(slot: String) -> void:
	GameAudio.play_fx("equip", -6)
	_apply_defense()
	changed.emit()
	EventBus.equipment_changed.emit(slot, get_item(slot))
	_sync_granted_spells(true)
	_check_weapon_type()

## v12: o tipo da arma da mão principal mudou (ex.: arco ↔ espada)? A barra,
## o seletor e a árvore redesenham (magias com `requires_weapon` aparecem ou
## somem; o SpellCaster decide). Só no player.
func _check_weapon_type() -> void:
	var t := WeaponTypes.of_item(get_item("weapon"))
	if t == _weapon_type:
		return
	_weapon_type = t
	var holder := get_parent()
	if holder != null and holder.is_in_group("player"):
		EventBus.loadout_changed.emit()

## Focos: magia nova vai para um slot livre da barra (se `learn`); magia que
## saiu some da barra (sanitize_loadout). Só no player.
func _sync_granted_spells(learn: bool) -> void:
	var now := granted_spells()
	if now == _granted:
		return
	var added: Array[String] = []
	for sid in now:
		if not _granted.has(sid):
			added.append(sid)
	var removed := false
	for sid in _granted:
		if not now.has(sid):
			removed = true
	_granted = now
	var owner := get_parent()
	if owner == null or not owner.is_in_group("player"):
		return
	if removed:
		PerkSystem.sanitize_loadout()
	var caster := owner.get_node_or_null("SpellCaster") as SpellCaster
	if learn and caster:
		for sid in added:
			if SpellDB.has_spell(sid) and not caster.knows_spell(sid) and caster.has_free_slot():
				caster.learn_spell(sid, true)

func _apply_defense() -> void:
	var stats := get_parent().get_node_or_null("Stats") as Stats
	if stats:
		stats.defense = get_defense()

func _inventory() -> Inventory:
	return get_parent().get_node_or_null("Inventory") as Inventory

func _free_slots(inv: Inventory) -> int:
	var n := 0
	for s: Dictionary in inv.slots:
		if s.is_empty():
			n += 1
	return n

func serialize() -> Dictionary:
	return {"slots": slots.duplicate()}

## Substitui o equipamento inteiro pelo do save (não devolve nada ao
## inventário — o inventário do save já é o estado certo).
## v11: save antigo com arma de 2 mãos + item na mão oposta (ex.: Machado de
## Batalha + escudo da v10) ou faca na oposta sem faca na principal: o item
## da mão oposta vai para o inventário (se couber; senão fica como está).
func deserialize(data: Dictionary) -> void:
	var saved: Dictionary = data.get("slots", {})
	for s in SLOTS:
		var item_id := String(saved.get(s, ""))
		# Item removido do items.json desde o save: descarta em vez de
		# deixar um slot "fantasma".
		if not item_id.is_empty() and not ItemDB.is_equipable(item_id):
			item_id = ""
		slots[s] = item_id
	_fix_hands_after_load()
	# Barra já vem do save: as magias do foco só entram em known_spells.
	_granted = granted_spells()
	_weapon_type = WeaponTypes.of_item(get_item("weapon"))
	_apply_defense()
	changed.emit()
	for s in SLOTS:
		EventBus.equipment_changed.emit(s, get_item(s))
	# v12: a barra redesenha com/sem as magias de arco.
	if get_parent() != null and get_parent().is_in_group("player"):
		EventBus.loadout_changed.emit()

func _fix_hands_after_load() -> void:
	var off := get_item("shield")
	if off.is_empty():
		return
	var w := get_item("weapon")
	var bad := WeaponTypes.is_two_handed(w) or not equip_block_reason(off, "shield").is_empty() \
		or (String(ItemDB.get_equip(off).get("slot", "")) != "shield" and not WeaponTypes.can_offhand(off))
	if not bad:
		return
	var inv := _inventory()
	if inv and inv.add_item(off, 1) == 0:
		slots["shield"] = ""
		EventBus.toast_requested.emit("%s foi para a mochila (a mão oposta não fica livre com esta arma)." % String(ItemDB.get_item(off).get("name", off)))

## Esvazia todos os slots sem devolver itens (nova partida / troca de classe).
func clear() -> void:
	for s in SLOTS:
		slots[s] = ""
	_granted.clear()
	_weapon_type = ""
	_apply_defense()
	changed.emit()
	# v7: avisa por slot (como deserialize) — o LegendaryRegistry recalcula
	# os passivos dos lendários; sem isso eles ficavam ativos após o clear.
	for s in SLOTS:
		EventBus.equipment_changed.emit(s, "")
