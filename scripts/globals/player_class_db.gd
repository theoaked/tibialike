extends Node
## Carrega data/classes.json no boot. Cada classe tem `name`, `description`,
## `stats` (max_hp, max_mana, max_stamina, mana_regen_per_sec,
## stamina_regen_per_sec), `melee_damage`, `attack_stamina_cost`, `loadout`
## (array de spell_ids para o SpellCaster — entradas vazias viram slots
## vazios) e `starting_inventory` (lista de {item_id, count}).
## Opcionais:
##  - `stats_per_level`: {max_hp, max_mana, max_stamina} somados a cada
##    level acima do 1 (aplicado pelo Stats).
##  - `spells_by_level`: {"<level>": spell_id} — magia aprendida
##    automaticamente ao atingir o level.
##  - `starting_equipment`: {slot: item_id} equipado em partida nova.
##
## Nome do autoload é PlayerClassDB e não ClassDB pra não colidir com o
## singleton nativo do Godot (ClassDB) que faz reflection das classes
## registradas na engine.

const CLASSES_PATH := "res://data/classes.json"

var _classes: Dictionary = {}

func _ready() -> void:
	var f := FileAccess.open(CLASSES_PATH, FileAccess.READ)
	if f == null:
		push_error("PlayerClassDB: não consegui abrir %s" % CLASSES_PATH)
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("PlayerClassDB: %s não é um JSON object válido" % CLASSES_PATH)
		return
	_classes = parsed

## Nome `get_class_def` (não `get_class`) porque Object já tem
## `get_class() -> String` que retorna o nome da classe nativa do nó —
## sobrescrever quebra a assinatura.
func get_class_def(class_id: String) -> Dictionary:
	if not _classes.has(class_id):
		push_warning("PlayerClassDB: class_id desconhecido: %s" % class_id)
		return {}
	return _classes[class_id]

func has_class(class_id: String) -> bool:
	return _classes.has(class_id)

func all_ids() -> Array:
	return _classes.keys()
