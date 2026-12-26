extends Node
class_name Inventory
## Inventário do dono (geralmente o player). 20 espaços iniciais; cada slot é {} vazio
## ou {"item_id": String, "count": int}. Ouro fica numa carteira separada
## (não ocupa slot) — simplifica UI de loja.
##
## Quem precisa do efeito de uso (ex: poção que cura) lê o `Stats` do
## get_parent — então este componente espera ser filho de uma entidade
## que também tenha um nó `Stats` irmão. Itens equipáveis são repassados
## ao `Equipment` irmão. (Magias vêm da árvore de perks, não de itens.)

const SLOTS_COUNT := 20
const EXPANSION_SIZE := 10
const EXPANSION_PRICES := [500, 1500, 3500, 7500]
const MAX_STACK := 99

signal changed
signal gold_changed(new_value: int)
## v13: atalho de poção trocado (HUD redesenha).
signal quick_changed

## v13 — POÇÕES RÁPIDAS: 2 atalhos (ações `potion_1`/`potion_2`: Q/R, D-pad
## ←/→). Cada um guarda o id de uma poção, definido no inventário
## (`set_quick`). Vazio = padrão por efeito: atalho 1 a melhor poção de
## vida da mochila, atalho 2 a melhor de mana. Recarga compartilhada de
## QUICK_COOLDOWN s entre os dois.
const QUICK_COUNT := 2
const QUICK_COOLDOWN := 1.0
const QUICK_DEFAULT_EFFECT := ["heal", "mana"]
## Ícone mostrado no atalho vazio (sem poção daquele efeito na mochila).
const QUICK_DEFAULT_ICON := ["health_potion", "mana_potion"]

var slots: Array = []
var gold: int = 0
var quick: Array[String] = ["", ""]
var _quick_ready_at := 0.0

func _ready() -> void:
	_resize_bag(SLOTS_COUNT)

func _resize_bag(capacity: int) -> void:
	var previous := slots.size()
	slots.resize(capacity)
	for i in range(previous, capacity):
		slots[i] = {}

func _upgrades() -> int:
	return floori(float(slots.size() - SLOTS_COUNT) / EXPANSION_SIZE)

func expansion_price() -> int:
	var n := _upgrades()
	return EXPANSION_PRICES[n] if n >= 0 and n < EXPANSION_PRICES.size() else 0

func expand_bag() -> bool:
	var price := expansion_price()
	if price <= 0 or gold < price:
		return false
	_resize_bag(slots.size() + EXPANSION_SIZE)
	return spend_gold(price)

# --- Poções rápidas (v13) ------------------------------------------------------

## Item pode ir num atalho? (consumível com efeito de uso, não equipável)
static func can_quick(item_id: String) -> bool:
	var item := ItemDB.get_item(item_id)
	return not item.is_empty() and not item.has("equip") and not (item.get("use_effect", {}) as Dictionary).is_empty()

func set_quick(i: int, item_id: String) -> bool:
	if i < 0 or i >= QUICK_COUNT or (not item_id.is_empty() and not can_quick(item_id)):
		return false
	# A mesma poção não fica nos dois atalhos: troca de lugar.
	var other := quick.find(item_id)
	if other != -1 and other != i and not item_id.is_empty():
		quick[other] = quick[i]
	quick[i] = item_id
	quick_changed.emit()
	return true

## Poção que o atalho usa agora: a definida ou, sem definição, a melhor da
## mochila com o efeito padrão do atalho. "" se não há nenhuma.
func quick_item(i: int) -> String:
	if i < 0 or i >= QUICK_COUNT:
		return ""
	if not quick[i].is_empty():
		return quick[i]
	var key: String = QUICK_DEFAULT_EFFECT[i]
	var best := ""
	var best_v := 0.0
	for s: Dictionary in slots:
		if s.is_empty():
			continue
		var eff: Dictionary = ItemDB.get_item(String(s["item_id"])).get("use_effect", {})
		if float(eff.get(key, 0)) > best_v:
			best_v = float(eff.get(key, 0))
			best = String(s["item_id"])
	return best

## Quantas unidades do item do atalho há na mochila.
func quick_count(i: int) -> int:
	var id := quick_item(i)
	if id.is_empty():
		return 0
	var n := 0
	for s: Dictionary in slots:
		if not s.is_empty() and String(s["item_id"]) == id:
			n += int(s["count"])
	return n

## Segundos até poder beber de novo (recarga compartilhada).
func quick_cooldown() -> float:
	return maxf(0.0, _quick_ready_at - Time.get_ticks_msec() / 1000.0)

## Bebe a poção do atalho `i`. false (e avisa) se não tem ou está em recarga.
func use_quick(i: int) -> bool:
	var id := quick_item(i)
	if id.is_empty() or quick_count(i) <= 0:
		var what := "poção de vida" if QUICK_DEFAULT_EFFECT[i] == "heal" else "poção de mana"
		if not quick[i].is_empty():
			what = String(ItemDB.get_item(quick[i]).get("name", what))
		EventBus.toast_requested.emit("Sem %s na mochila." % what.to_lower())
		return false
	if quick_cooldown() > 0.0:
		return false
	for idx in slots.size():
		var s: Dictionary = slots[idx]
		if not s.is_empty() and String(s["item_id"]) == id:
			use_item(idx)
			_quick_ready_at = Time.get_ticks_msec() / 1000.0 + QUICK_COOLDOWN
			return true
	return false

## Simula a entrada do lote inteiro antes de consumir um baú único.
func can_fit_all(items: Array) -> bool:
	var free := 0
	var room := {}
	for slot: Dictionary in slots:
		if slot.is_empty():
			free += 1
		elif ItemDB.get_item(slot.item_id).get("stack", false):
			room[slot.item_id] = int(room.get(slot.item_id, 0)) + MAX_STACK - int(slot.count)
	for item: Dictionary in items:
		var id: String = item.item_id
		var def := ItemDB.get_item(id)
		if def.get("type") == "currency":
			continue
		var limit := MAX_STACK if def.get("stack", false) else 1
		var missing := int(item.count) - int(room.get(id, 0))
		var needed := maxi(0, ceili(float(missing) / limit))
		free -= needed
		room[id] = needed * limit - missing
	return free >= 0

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
		for i in slots.size():
			if remaining <= 0:
				break
			var slot: Dictionary = slots[i]
			if slot.has("item_id") and slot["item_id"] == item_id and slot["count"] < MAX_STACK:
				var space: int = MAX_STACK - slot["count"]
				var to_add: int = mini(space, remaining)
				slot["count"] += to_add
				remaining -= to_add
	for i in slots.size():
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
	for i in slots.size():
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

## Tira `count` unidades de um slot específico (ex: equipar o item clicado,
## não o primeiro do mesmo tipo). Retorna false se não havia o suficiente.
func take_from_slot(index: int, count: int = 1) -> bool:
	if index < 0 or index >= slots.size():
		return false
	var slot: Dictionary = slots[index]
	if slot.is_empty() or int(slot["count"]) < count:
		return false
	slot["count"] -= count
	if slot["count"] <= 0:
		slots[index] = {}
	changed.emit()
	return true

## Quantidade total do item somando todos os slots.
func count_item(item_id: String) -> int:
	var total := 0
	for slot: Dictionary in slots:
		if slot.has("item_id") and slot["item_id"] == item_id:
			total += int(slot["count"])
	return total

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
	return {"bag_upgrades": _upgrades(), "slots": packed, "gold": gold, "quick": quick.duplicate()}

func deserialize(data: Dictionary) -> void:
	slots.clear()
	var upgrades := clampi(int(data.get("bag_upgrades", 0)), 0, EXPANSION_PRICES.size())
	_resize_bag(SLOTS_COUNT + EXPANSION_SIZE * upgrades)
	for entry: Dictionary in data.get("slots", []):
		var idx := int(entry.get("index", -1))
		if idx < 0 or idx >= slots.size():
			continue
		slots[idx] = {"item_id": String(entry.get("item_id", "")), "count": int(entry.get("count", 0))}
	gold = int(data.get("gold", 0))
	# v13: atalhos de poção (save antigo: padrão por efeito).
	var q: Array = data.get("quick", [])
	for i in QUICK_COUNT:
		quick[i] = String(q[i]) if i < q.size() and (String(q[i]).is_empty() or can_quick(String(q[i]))) else ""
	quick_changed.emit()
	gold_changed.emit(gold)
	changed.emit()

func use_item(index: int) -> void:
	if index < 0 or index >= slots.size():
		return
	var slot: Dictionary = slots[index]
	if slot.is_empty():
		return
	var item_data := ItemDB.get_item(slot["item_id"])
	# Equipável: "usar" = equipar. Equipment cuida de tirar do slot e
	# devolver o item que estava equipado.
	if item_data.has("equip"):
		var equipment := get_parent().get_node_or_null("Equipment") as Equipment
		if equipment:
			equipment.equip_from_inventory(index)
		return
	var effect: Dictionary = item_data.get("use_effect", {})
	if effect.is_empty():
		return
	var owner_stats: Stats = get_parent().get_node_or_null("Stats") as Stats
	if owner_stats:
		if effect.has("heal"):
			owner_stats.heal(int(effect["heal"]))
		if effect.has("mana"):
			owner_stats.gain_mana(float(effect["mana"]))
		if effect.has("stamina"):
			owner_stats.gain_stamina(float(effect["stamina"]))
	slot["count"] -= 1
	GameAudio.play_fx("potion", -4)
	if slot["count"] <= 0:
		slots[index] = {}
	changed.emit()
