extends Node
## Carrega data/spells.json no boot. Cada spell tem `name`, `type`
## (`projectile` | `self_heal`), `resource` (`mana` | `stamina`), `cost`,
## `cooldown`, `skill_track`, e campos específicos do tipo:
##  - projectile: `damage`, `speed`, `range`, `color` ([r,g,b])
##  - self_heal:  `amount`

const SPELLS_PATH := "res://data/spells.json"

var _spells: Dictionary = {}

func _ready() -> void:
	var f := FileAccess.open(SPELLS_PATH, FileAccess.READ)
	if f == null:
		push_error("SpellDB: não consegui abrir %s" % SPELLS_PATH)
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("SpellDB: %s não é um JSON object válido" % SPELLS_PATH)
		return
	_spells = parsed

func get_spell(spell_id: String) -> Dictionary:
	if not _spells.has(spell_id):
		push_warning("SpellDB: spell_id desconhecido: %s" % spell_id)
		return {}
	return _spells[spell_id]

func has_spell(spell_id: String) -> bool:
	return _spells.has(spell_id)

func all_ids() -> Array:
	return _spells.keys()
