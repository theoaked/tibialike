extends Node
## Mantém o estado das quests do player. Status por quest:
##  - "not_started" (default — quest nem foi oferecida)
##  - "active"      (player aceitou; conta progresso)
##  - "completable" (objetivo atingido; falta entregar pro NPC)
##  - "completed"   (entregue, reward dado)
##
## Tipos de objetivo (`objective.type` em quests.json):
##  - "kill":    ouve `EventBus.enemy_killed` e conta mobs com `enemy_id ==
##               target`.
##  - "collect": progresso = quantos `target` (item_id) o player TEM no
##               inventário agora. Recalcula a cada `EventBus.inventory_changed`
##               — se vender/usar os itens, a quest volta de completable pra
##               active. Ao entregar, os itens são removidos.
##  - "talk":    falar com o NPC `target` (npc_id). O diálogo do NPC alvo
##               tem uma choice com action `talk_quest_target`, que chama
##               `talk_to()`. Se o objetivo tiver `item`, ele é entregue
##               (removido do inventário) nesse momento.
##
## Campos opcionais da quest:
##  - `requires`: quest_id (ou array de ids) que precisa estar "completed"
##    antes desta poder começar.
##  - `on_start.give_items`: [{item_id, count}] entregues ao aceitar (ex:
##    a carta que deve ser levada).
##  - `reward.items`: [{item_id, count}] além de `gold`/`xp`.
##
## Várias quests podem estar ativas ao mesmo tempo (ver get_active_ids).

enum Status { NOT_STARTED, ACTIVE, COMPLETABLE, COMPLETED }

signal restored
signal tracking_changed

const TRACKER_LIMIT := 3
var _tracked := ""

func is_retired_item(item_id: String) -> bool:
	var quest := String(ItemDB.get_item(item_id).get("quest_until", ""))
	return not quest.is_empty() and get_status(quest) == Status.COMPLETED

# quest_id -> { status: int, progress: int }
var _state: Dictionary = {}

func _ready() -> void:
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.inventory_changed.connect(_refresh_collect_quests)

func get_status(quest_id: String) -> int:
	return int(_state.get(quest_id, {}).get("status", Status.NOT_STARTED))

func get_status_string(quest_id: String) -> String:
	match get_status(quest_id):
		Status.ACTIVE: return "active"
		Status.COMPLETABLE: return "completable"
		Status.COMPLETED: return "completed"
		_: return "not_started"

func get_progress(quest_id: String) -> int:
	return int(_state.get(quest_id, {}).get("progress", 0))

func get_total(quest_id: String) -> int:
	return int(QuestDB.get_quest(quest_id).get("objective", {}).get("count", 1))

## A missão escolhida no diário tem prioridade sobre as demais.
func get_active_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in _state.keys():
		var s: int = _state[id].get("status", Status.NOT_STARTED)
		if s == Status.ACTIVE or s == Status.COMPLETABLE:
			if id == _tracked:
				ids.push_front(String(id))
			else:
				ids.append(String(id))
	return ids

func track(quest_id: String) -> void:
	if quest_id != _tracked and get_status(quest_id) in [Status.ACTIVE, Status.COMPLETABLE]:
		_tracked = quest_id
		tracking_changed.emit()

## Compat: primeira quest em andamento ("" se nenhuma).
func get_active_id() -> String:
	var ids := get_active_ids()
	return ids[0] if not ids.is_empty() else ""

## Pré-requisitos (`requires`) cumpridos? Aceita string ou array.
func requirements_met(quest_id: String) -> bool:
	var req = QuestDB.get_quest(quest_id).get("requires", null)
	if req == null:
		return true
	var reqs: Array = req if req is Array else [req]
	for r in reqs:
		if get_status(String(r)) != Status.COMPLETED:
			return false
	return true

## Quest pode ser oferecida agora? (not_started + requisitos cumpridos)
func is_available(quest_id: String) -> bool:
	return QuestDB.has_quest(quest_id) and get_status(quest_id) == Status.NOT_STARTED and requirements_met(quest_id)

## Inicia a quest. Retorna true se conseguiu (estava not_started e com
## requisitos cumpridos).
func start_quest(quest_id: String) -> bool:
	if not is_available(quest_id):
		return false
	_state[quest_id] = {"status": Status.ACTIVE, "progress": 0}
	var quest := QuestDB.get_quest(quest_id)
	for entry in quest.get("on_start", {}).get("give_items", []):
		_give_item(String(entry.get("item_id", "")), int(entry.get("count", 1)))
	EventBus.quest_started.emit(quest_id)
	EventBus.quest_progress.emit(quest_id, 0, get_total(quest_id))
	# Collect: o player pode já ter os itens no inventário ao aceitar.
	if _objective_type(quest_id) == "collect":
		_refresh_collect_quest(quest_id)
	EventBus.toast_requested.emit("Nova quest: %s" % quest.get("name", quest_id))
	return true

## Entrega a quest e aplica reward no player. Retorna true se entregou.
## Para `collect`, confere e remove os itens do inventário antes.
func complete_quest(quest_id: String) -> bool:
	if get_status(quest_id) != Status.COMPLETABLE:
		return false
	var obj: Dictionary = QuestDB.get_quest(quest_id).get("objective", {})
	if String(obj.get("type", "")) == "collect":
		var inv := _player_inventory()
		var item_id := String(obj.get("target", ""))
		var total := int(obj.get("count", 1))
		if inv == null or not inv.has_item(item_id, total):
			# Itens sumiram entre o diálogo abrir e a entrega — volta pra active.
			_refresh_collect_quest(quest_id)
			return false
		# Marca COMPLETED antes de remover: remove_item emite
		# inventory_changed e o refresh de collect ignora quests completed.
		_state[quest_id]["status"] = Status.COMPLETED
		inv.remove_item(item_id, inv.count_item(item_id) if is_retired_item(item_id) else total)
	_state[quest_id]["status"] = Status.COMPLETED
	if _tracked == quest_id:
		_tracked = ""
	_apply_reward(quest_id)
	EventBus.quest_completed.emit(quest_id)
	EventBus.toast_requested.emit("Quest concluída: %s" % QuestDB.get_quest(quest_id).get("name", quest_id))
	return true

## Objetivo `talk`: player falou com o NPC `npc_id`. Se `quest_id` vier
## vazio, avança todas as quests talk ativas com esse alvo. Retorna true se
## alguma avançou. Se o objetivo exige `item` e o player não tem, falha.
func talk_to(npc_id: String, quest_id: String = "") -> bool:
	var advanced := false
	for id in get_active_ids():
		if not quest_id.is_empty() and id != quest_id:
			continue
		if get_status(id) != Status.ACTIVE:
			continue
		var obj: Dictionary = QuestDB.get_quest(id).get("objective", {})
		if String(obj.get("type", "")) != "talk" or String(obj.get("target", "")) != npc_id:
			continue
		var item_id := String(obj.get("item", ""))
		if not item_id.is_empty():
			var inv := _player_inventory()
			if inv == null or not inv.remove_item(item_id, 1):
				var item_name := String(ItemDB.get_item(item_id).get("name", item_id))
				EventBus.toast_requested.emit("Você não tem: %s." % item_name)
				continue
		var total := get_total(id)
		_state[id]["progress"] = total
		_state[id]["status"] = Status.COMPLETABLE
		EventBus.quest_progress.emit(id, total, total)
		EventBus.quest_completable.emit(id)
		advanced = true
	return advanced

## Texto curto do progresso pro tracker da HUD, conforme o tipo.
func describe_progress(quest_id: String) -> String:
	if get_status(quest_id) == Status.COMPLETABLE:
		return "Concluído — entregar!"
	var obj: Dictionary = QuestDB.get_quest(quest_id).get("objective", {})
	var target := String(obj.get("target", ""))
	var cur := get_progress(quest_id)
	var total := get_total(quest_id)
	match String(obj.get("type", "")):
		"kill":
			return "%s: %d / %d" % [MobDB.get_mob(target).get("name", target), cur, total]
		"collect":
			return "%s: %d / %d" % [ItemDB.get_item(target).get("name", target), cur, total]
		"talk":
			return "Falar com %s" % obj.get("target_name", target)
	return "%d / %d" % [cur, total]

func _objective_type(quest_id: String) -> String:
	return String(QuestDB.get_quest(quest_id).get("objective", {}).get("type", ""))

func _apply_reward(quest_id: String) -> void:
	var quest := QuestDB.get_quest(quest_id)
	var reward: Dictionary = quest.get("reward", {})
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	if reward.has("gold"):
		_give_item("gold_coin", int(reward["gold"]))
	for entry in reward.get("items", []):
		_give_item(String(entry.get("item_id", "")), int(entry.get("count", 1)))
	if reward.has("xp"):
		var stats: Stats = player.get_node_or_null("Stats") as Stats
		if stats:
			stats.reward_xp(int(reward["xp"]))

## Dá item ao player. Se o inventário estiver cheio, o que sobrar cai no
## chão aos pés dele (melhor que perder item de quest).
func _give_item(item_id: String, count: int) -> void:
	if item_id.is_empty() or count <= 0:
		return
	var inv := _player_inventory()
	if inv == null:
		return
	var leftover := inv.add_item(item_id, count)
	if leftover > 0:
		var player := inv.get_parent() as Node2D
		var pickup := preload("res://scenes/world/item_pickup.tscn").instantiate()
		pickup.item_id = item_id
		pickup.count = leftover
		pickup.position = player.global_position + Vector2(0, 20)
		player.get_parent().add_child.call_deferred(pickup)
		EventBus.toast_requested.emit("Inventário cheio — item deixado no chão.")

func _player_inventory() -> Inventory:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return null
	return player.get_node_or_null("Inventory") as Inventory

func _refresh_collect_quests() -> void:
	for quest_id in get_active_ids():
		if _objective_type(quest_id) == "collect":
			_refresh_collect_quest(quest_id)

## Recalcula progresso de uma quest collect a partir do inventário. Só
## emite signals se algo mudou (inventário muda muito — ex: cada pickup).
func _refresh_collect_quest(quest_id: String) -> void:
	var entry: Dictionary = _state.get(quest_id, {})
	var status := int(entry.get("status", Status.NOT_STARTED))
	if status != Status.ACTIVE and status != Status.COMPLETABLE:
		return
	var inv := _player_inventory()
	if inv == null:
		return
	var obj: Dictionary = QuestDB.get_quest(quest_id).get("objective", {})
	var total := int(obj.get("count", 1))
	var have := mini(inv.count_item(String(obj.get("target", ""))), total)
	var new_status := Status.COMPLETABLE if have >= total else Status.ACTIVE
	if have == int(entry["progress"]) and new_status == status:
		return
	entry["progress"] = have
	entry["status"] = new_status
	EventBus.quest_progress.emit(quest_id, have, total)
	if new_status == Status.COMPLETABLE and status != Status.COMPLETABLE:
		EventBus.quest_completable.emit(quest_id)

func serialize() -> Dictionary:
	# JSON não suporta int como chave de dict — _state já é {String: Dict},
	# então passa direto. Só convertemos status pra int explícito.
	var packed: Dictionary = {}
	for quest_id in _state.keys():
		packed[quest_id] = {
			"status": int(_state[quest_id].get("status", Status.NOT_STARTED)),
			"progress": int(_state[quest_id].get("progress", 0)),
		}
	return {"quests": packed, "tracked": _tracked}

func deserialize(data: Dictionary) -> void:
	_state.clear()
	_tracked = String(data.get("tracked", ""))
	for quest_id in data.get("quests", {}).keys():
		var entry: Dictionary = data["quests"][quest_id]
		_state[quest_id] = {
			"status": int(entry.get("status", Status.NOT_STARTED)),
			"progress": int(entry.get("progress", 0)),
		}
	# Saves antigos podem ter sobras de itens exclusivos de uma missão.
	var inv := _player_inventory()
	if inv:
		for slot: Dictionary in inv.slots:
			var id := String(slot.get("item_id", ""))
			if ItemDB.has_item(id) and is_retired_item(id):
				inv.remove_item(id, inv.count_item(id))
	restored.emit()
	# Re-emite signals pra HUD reconfigurar o tracker e diálogos
	# verificarem `condition` corretamente.
	for quest_id in _state.keys():
		var s: int = _state[quest_id]["status"]
		if s == Status.ACTIVE or s == Status.COMPLETABLE:
			EventBus.quest_started.emit(quest_id)
			EventBus.quest_progress.emit(quest_id, int(_state[quest_id]["progress"]), get_total(quest_id))
			if s == Status.COMPLETABLE:
				EventBus.quest_completable.emit(quest_id)
	# Collect depende do inventário (já restaurado pelo player antes).
	_refresh_collect_quests()

func _on_enemy_killed(enemy: Node, _xp_reward: int) -> void:
	if not is_instance_valid(enemy):
		return
	var enemy_id := ""
	if "enemy_id" in enemy:
		enemy_id = String(enemy.enemy_id)
	if enemy_id.is_empty():
		return
	for quest_id in _state.keys():
		var entry: Dictionary = _state[quest_id]
		if entry["status"] != Status.ACTIVE:
			continue
		var quest := QuestDB.get_quest(quest_id)
		var obj: Dictionary = quest.get("objective", {})
		if obj.get("type", "") != "kill" or obj.get("target", "") != enemy_id:
			continue
		var total: int = int(obj.get("count", 1))
		entry["progress"] = mini(int(entry["progress"]) + 1, total)
		EventBus.quest_progress.emit(quest_id, int(entry["progress"]), total)
		if int(entry["progress"]) >= total:
			entry["status"] = Status.COMPLETABLE
			EventBus.quest_completable.emit(quest_id)
