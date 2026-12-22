extends Node
## Autoload `LegendaryRegistry` (v7) — lendários são ÚNICOS por save: lembra
## quais já caíram/foram pegos. Vai no save (`"legendaries": [ids]`); save
## antigo sem o campo = nenhum encontrado.
##
## Contrato A ↔ L (docs/roadmap_v7.md):
##  - `ItemDB.legendaries(biome)` lista os lendários do bioma;
##  - `available(biome)` = os do bioma que ainda não caíram (o loot sorteia daqui);
##  - `is_found(id)` / `mark_found(id)` — o loot chama `mark_found` ao pôr o
##    lendário no corpo. Pegar um lendário (corpo/chão) também marca, por
##    garantia (item vindo de outro lugar, ex. teste).
##
## Também mantém os passivos dos itens equipados no Stats do player: a cada
## `EventBus.equipment_changed` recalcula `ItemEffects.passive_mods` e chama
## `Stats.set_equip_modifiers` (regen, velocidade, resistência, vida máxima,
## chance de crítico...).

signal legendary_found(item_id: String)

var _found: Dictionary = {}

func _ready() -> void:
	EventBus.item_picked_up.connect(_on_item_picked_up)
	EventBus.equipment_changed.connect(_on_equipment_changed)

func is_found(item_id: String) -> bool:
	return _found.has(item_id)

## Marca como encontrado (idempotente). Só aceita lendários do items.json.
func mark_found(item_id: String) -> void:
	if _found.has(item_id) or not ItemDB.is_legendary(item_id):
		return
	_found[item_id] = true
	legendary_found.emit(item_id)

## Lendários do bioma ainda não encontrados neste save.
func available(biome: String) -> Array[String]:
	var out: Array[String] = []
	for id in ItemDB.legendaries(biome):
		if not _found.has(id):
			out.append(id)
	return out

func found_ids() -> Array[String]:
	var out: Array[String] = []
	for id in _found.keys():
		out.append(String(id))
	return out

## Nova partida / testes.
func reset() -> void:
	_found.clear()

func serialize() -> Array:
	return found_ids()

## Save antigo (null / sem o campo) = nenhum. Ids que não existem mais no
## items.json são descartados.
func deserialize(data) -> void:
	_found.clear()
	if data is Array:
		for id in data:
			if ItemDB.is_legendary(String(id)):
				_found[String(id)] = true

func _on_item_picked_up(item_id: String, _amount: int) -> void:
	if ItemDB.is_legendary(item_id):
		mark_found(item_id)
		EventBus.toast_requested.emit("Item lendário: %s!" % String(ItemDB.get_item(item_id).get("name", item_id)))

func _on_equipment_changed(_slot: String, _item_id: String) -> void:
	refresh_player_passives()

## Recalcula os passivos de equipamento do player (público: testes/load).
func refresh_player_passives() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var stats := player.get_node_or_null("Stats") as Stats
	if stats:
		stats.set_equip_modifiers(ItemEffects.passive_mods(player))
