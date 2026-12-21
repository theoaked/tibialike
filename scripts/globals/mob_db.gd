extends Node
## Carrega data/mobs.json — definição completa de cada mob: stats de combate
## (max_hp, move_speed, aggro/attack_range, attack_damage, cooldown,
## xp_reward, defense), bloco `ranged` opcional, `visual` (cor/tamanho do
## placeholder) e `loot`. O `Enemy._apply_mob_config` lê daqui no _ready e
## sobrescreve os @export da cena; o @export só vale para mob sem entrada.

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
