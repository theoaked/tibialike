extends Node
## Carrega data/mobs.json — apenas dados não-visuais (loot, talvez stats no
## futuro). Stats atuais ainda vêm do @export na cena do inimigo, dá pra
## migrar para cá quando virar gargalo.

const MOBS_PATH := "res://data/mobs.json"

var _mobs: Dictionary = {}

func _ready() -> void:
	var f := FileAccess.open(MOBS_PATH, FileAccess.READ)
	if f == null:
		push_error("MobDB: não consegui abrir %s" % MOBS_PATH)
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("MobDB: %s não é um JSON object válido" % MOBS_PATH)
		return
	_mobs = parsed

func get_mob(mob_id: String) -> Dictionary:
	if not _mobs.has(mob_id):
		push_warning("MobDB: mob_id desconhecido: %s" % mob_id)
		return {}
	return _mobs[mob_id]

func get_loot(mob_id: String) -> Array:
	var mob := get_mob(mob_id)
	return mob.get("loot", [])
