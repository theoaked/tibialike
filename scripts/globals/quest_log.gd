extends Node
## Mantém o estado das quests do player. Status por quest:
##  - "not_started" (default — quest nem foi oferecida)
##  - "active"      (player aceitou; conta progresso)
##  - "completable" (objetivo atingido; falta entregar pro NPC)
##  - "completed"   (entregue, reward dado)
##
## Ouve `EventBus.enemy_killed` pra incrementar quests ativas com
## `objective.type == "kill"`. No futuro, ouvirá item_picked_up pra
## `collect` e dialogue_closed pra `talk`.

enum Status { NOT_STARTED, ACTIVE, COMPLETABLE, COMPLETED }

# quest_id -> { status: int, progress: int }
var _state: Dictionary = {}

func _ready() -> void:
	EventBus.enemy_killed.connect(_on_enemy_killed)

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

func get_active_id() -> String:
	# MVP: 1 quest ativa por vez. Pega a primeira active/completable.
	for id in _state.keys():
		var s: int = _state[id].get("status", Status.NOT_STARTED)
		if s == Status.ACTIVE or s == Status.COMPLETABLE:
			return id
	return ""

## Inicia a quest. Retorna true se conseguiu (estava not_started).
func start_quest(quest_id: String) -> bool:
	if not QuestDB.has_quest(quest_id):
		return false
	if get_status(quest_id) != Status.NOT_STARTED:
		return false
	_state[quest_id] = {"status": Status.ACTIVE, "progress": 0}
	EventBus.quest_started.emit(quest_id)
	var quest := QuestDB.get_quest(quest_id)
	var total: int = int(quest.get("objective", {}).get("count", 1))
	EventBus.quest_progress.emit(quest_id, 0, total)
	return true

## Entrega a quest e aplica reward no player. Retorna true se entregou.
func complete_quest(quest_id: String) -> bool:
	if get_status(quest_id) != Status.COMPLETABLE:
		return false
	_state[quest_id]["status"] = Status.COMPLETED
	_apply_reward(quest_id)
	EventBus.quest_completed.emit(quest_id)
	return true

func _apply_reward(quest_id: String) -> void:
	var quest := QuestDB.get_quest(quest_id)
	var reward: Dictionary = quest.get("reward", {})
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	if reward.has("gold"):
		var inv: Inventory = player.get_node_or_null("Inventory") as Inventory
		if inv:
			inv.add_item("gold_coin", int(reward["gold"]))
	if reward.has("xp"):
		var stats: Stats = player.get_node_or_null("Stats") as Stats
		if stats:
			stats.add_xp(int(reward["xp"]))

func serialize() -> Dictionary:
	# JSON não suporta int como chave de dict — _state já é {String: Dict},
	# então passa direto. Só convertemos status pra int explícito.
	var packed: Dictionary = {}
	for quest_id in _state.keys():
		packed[quest_id] = {
			"status": int(_state[quest_id].get("status", Status.NOT_STARTED)),
			"progress": int(_state[quest_id].get("progress", 0)),
		}
	return {"quests": packed}

func deserialize(data: Dictionary) -> void:
	_state.clear()
	for quest_id in data.get("quests", {}).keys():
		var entry: Dictionary = data["quests"][quest_id]
		_state[quest_id] = {
			"status": int(entry.get("status", Status.NOT_STARTED)),
			"progress": int(entry.get("progress", 0)),
		}
	# Re-emite signals pra HUD reconfigurar o tracker e diálogos
	# verificarem `condition` corretamente.
	for quest_id in _state.keys():
		var s: int = _state[quest_id]["status"]
		if s == Status.ACTIVE or s == Status.COMPLETABLE:
			var quest := QuestDB.get_quest(quest_id)
			var total: int = int(quest.get("objective", {}).get("count", 1))
			EventBus.quest_started.emit(quest_id)
			EventBus.quest_progress.emit(quest_id, int(_state[quest_id]["progress"]), total)
			if s == Status.COMPLETABLE:
				EventBus.quest_completable.emit(quest_id)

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
