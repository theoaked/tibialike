extends Node
class_name Equipment
## Equipamento do dono (player). 4 slots: weapon, armor, helmet, shield.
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

signal changed

const SLOTS: Array[String] = ["weapon", "armor", "helmet", "shield"]
const SLOT_NAMES := {
	"weapon": "Arma",
	"armor": "Armadura",
	"helmet": "Elmo",
	"shield": "Escudo",
}

# slot -> item_id ("" = vazio)
var slots: Dictionary = {}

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
##  - senão: armadura/elmo/escudo → `defense`; arco (`ranged`) → `archery`;
##    cajado (poder mágico > ataque) → `elemental`; outra arma → `blades`.
## "" se não for equipável.
static func item_skill(item_id: String) -> String:
	var eq := ItemDB.get_equip(item_id)
	if eq.is_empty():
		return ""
	var explicit := String(eq.get("skill", ""))
	if not explicit.is_empty():
		return explicit
	if String(eq.get("slot", "")) != "weapon":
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
	if w.is_empty() or bool(ItemDB.get_equip(w).get("ranged", false)):
		return "unarmed"
	return item_skill(w)

## Equipa o item que está no slot `index` do Inventory irmão. O item que
## estava equipado (se houver) volta pro inventário — como equipáveis não
## empilham, tirar 1 do slot sempre libera espaço pra troca.
func equip_from_inventory(index: int) -> bool:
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
	var target_slot := String(ItemDB.get_equip(item_id)["slot"])
	var previous := get_item(target_slot)
	inv.take_from_slot(index, 1)
	slots[target_slot] = item_id
	if not previous.is_empty():
		inv.add_item(previous, 1)
	_on_equipment_changed(target_slot)
	return true

## Equipa direto, sem passar pelo inventário (kit inicial).
func equip_direct(item_id: String) -> bool:
	var eq := ItemDB.get_equip(item_id)
	var target_slot := String(eq.get("slot", ""))
	if not SLOTS.has(target_slot):
		push_warning("Equipment: item %s não é equipável." % item_id)
		return false
	slots[target_slot] = item_id
	_on_equipment_changed(target_slot)
	return true

## Devolve o item do slot ao inventário. Falha (e avisa) se não couber.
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
	_on_equipment_changed(slot)
	return true

## Soma de `attack` dos itens equipados para a trilha de dano. Armas com
## `"ranged": true` (arcos) só contam em `ranged`; as demais só em `melee`.
## Trilha `magic` não usa ataque (usa get_magic_power).
func get_attack(track: String = "melee") -> int:
	if track != "melee" and track != "ranged":
		return 0
	var total := 0
	for s in SLOTS:
		var eq := ItemDB.get_equip(get_item(s))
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

func _on_equipment_changed(slot: String) -> void:
	_apply_defense()
	changed.emit()
	EventBus.equipment_changed.emit(slot, get_item(slot))

func _apply_defense() -> void:
	var stats := get_parent().get_node_or_null("Stats") as Stats
	if stats:
		stats.defense = get_defense()

func _inventory() -> Inventory:
	return get_parent().get_node_or_null("Inventory") as Inventory

func serialize() -> Dictionary:
	return {"slots": slots.duplicate()}

## Substitui o equipamento inteiro pelo do save (não devolve nada ao
## inventário — o inventário do save já é o estado certo).
func deserialize(data: Dictionary) -> void:
	var saved: Dictionary = data.get("slots", {})
	for s in SLOTS:
		var item_id := String(saved.get(s, ""))
		# Item removido do items.json desde o save: descarta em vez de
		# deixar um slot "fantasma".
		if not item_id.is_empty() and not ItemDB.is_equipable(item_id):
			item_id = ""
		slots[s] = item_id
	_apply_defense()
	changed.emit()
	for s in SLOTS:
		EventBus.equipment_changed.emit(s, get_item(s))

## Esvazia todos os slots sem devolver itens (nova partida / troca de classe).
func clear() -> void:
	for s in SLOTS:
		slots[s] = ""
	_apply_defense()
	changed.emit()
	# v7: avisa por slot (como deserialize) — o LegendaryRegistry recalcula
	# os passivos dos lendários; sem isso eles ficavam ativos após o clear.
	for s in SLOTS:
		EventBus.equipment_changed.emit(s, "")
