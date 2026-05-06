extends Node
class_name Inventory
## Inventário do dono (geralmente o player). 20 slots; cada slot é {} vazio
## ou {"item_id": String, "count": int}. Ouro fica numa carteira separada
## (não ocupa slot) — simplifica UI de loja.
##
## Quem precisa do efeito de uso (ex: poção que cura) lê o `Stats` do
## get_parent — então este componente espera ser filho de uma entidade
## que também tenha um nó `Stats` irmão.

const SLOTS_COUNT := 20
const MAX_STACK := 99

signal changed
signal gold_changed(new_value: int)

var slots: Array = []
var gold: int = 0

func _ready() -> void:
	slots.resize(SLOTS_COUNT)
	for i in SLOTS_COUNT:
		slots[i] = {}

## Adiciona `count` do item. Retorna a quantidade que NÃO coube
## (0 quando tudo entrou). Currency vai pra carteira sem ocupar slot.
func add_item(item_id: String, count: int) -> int:
	if count <= 0:
		return 0
	var item_data := ItemDB.get_item(item_id)
	if item_data.is_empty():
		return count
	if item_data.get("type") == "currency":
		gold += count
		gold_changed.emit(gold)
		changed.emit()
		return 0
	var stackable: bool = item_data.get("stack", false)
	var remaining := count
	if stackable:
		for i in SLOTS_COUNT:
			if remaining <= 0:
				break
			var slot: Dictionary = slots[i]
			if slot.has("item_id") and slot["item_id"] == item_id and slot["count"] < MAX_STACK:
				var space: int = MAX_STACK - slot["count"]
				var to_add: int = mini(space, remaining)
				slot["count"] += to_add
				remaining -= to_add
	for i in SLOTS_COUNT:
		if remaining <= 0:
			break
		if slots[i].is_empty():
			var to_add: int = mini(MAX_STACK if stackable else 1, remaining)
			slots[i] = {"item_id": item_id, "count": to_add}
			remaining -= to_add
	changed.emit()
	return remaining

func remove_item(item_id: String, count: int) -> bool:
	if count <= 0:
		return true
	if not has_item(item_id, count):
		return false
	var remaining := count
	for i in SLOTS_COUNT:
		if remaining <= 0:
			break
		var slot: Dictionary = slots[i]
		if slot.has("item_id") and slot["item_id"] == item_id:
			var taken: int = mini(slot["count"], remaining)
			slot["count"] -= taken
			remaining -= taken
			if slot["count"] <= 0:
				slots[i] = {}
	changed.emit()
	return true

func has_item(item_id: String, count: int = 1) -> bool:
	var total := 0
	for slot: Dictionary in slots:
		if slot.has("item_id") and slot["item_id"] == item_id:
			total += slot["count"]
			if total >= count:
				return true
	return total >= count

func spend_gold(amount: int) -> bool:
	if amount <= 0:
		return true
	if gold < amount:
		return false
	gold -= amount
	gold_changed.emit(gold)
	changed.emit()
	return true

func serialize() -> Dictionary:
	# Guarda só slots ocupados como pares index→{item_id,count} — fica mais
	# legível no JSON e tolerante a mudança de SLOTS_COUNT no futuro.
	var packed: Array = []
	for i in slots.size():
		var slot: Dictionary = slots[i]
		if slot.has("item_id"):
			packed.append({"index": i, "item_id": slot["item_id"], "count": slot["count"]})
	return {"slots": packed, "gold": gold}

func deserialize(data: Dictionary) -> void:
	slots.clear()
	slots.resize(SLOTS_COUNT)
	for i in SLOTS_COUNT:
		slots[i] = {}
	for entry: Dictionary in data.get("slots", []):
		var idx := int(entry.get("index", -1))
		if idx < 0 or idx >= SLOTS_COUNT:
			continue
		slots[idx] = {"item_id": String(entry.get("item_id", "")), "count": int(entry.get("count", 0))}
	gold = int(data.get("gold", 0))
	gold_changed.emit(gold)
	changed.emit()

func use_item(index: int) -> void:
	if index < 0 or index >= SLOTS_COUNT:
		return
	var slot: Dictionary = slots[index]
	if slot.is_empty():
		return
	var item_data := ItemDB.get_item(slot["item_id"])
	var effect: Dictionary = item_data.get("use_effect", {})
	if effect.is_empty():
		return
	var owner_stats: Stats = get_parent().get_node_or_null("Stats") as Stats
	if owner_stats:
		if effect.has("heal"):
			owner_stats.heal(int(effect["heal"]))
		if effect.has("mana"):
			owner_stats.gain_mana(float(effect["mana"]))
	slot["count"] -= 1
	if slot["count"] <= 0:
		slots[index] = {}
	changed.emit()
