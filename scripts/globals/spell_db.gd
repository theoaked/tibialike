extends Node
## Carrega data/spells.json no boot. Cada spell tem `name`, `type`
## (`projectile` | `self_heal` | `area` | `buff`), `resource` (`mana` | `stamina`),
## `cost`, `cooldown`, `skill_track`, e campos específicos do tipo:
##  - projectile: `damage`, `speed`, `range`, `color` ([r,g,b]); opcionais
##    `slow: {factor, duration}` (lentidão no alvo) e
##    `bonus_vs: {mob_id: multiplicador}` (dano extra contra certos mobs)
##  - self_heal:  `amount`
##  - projectile (opcionais): `count` + `spread_deg` (leque), `fx` (id do
##    sprite de projétil, padrão = id da magia)
##  - area:       `damage`, `radius` (acerta todos os inimigos no raio
##    ao redor do conjurador), `color`; opcionais `at_aim: true` + `range`
##    (centro no ponto mirado), `slow: {factor, duration}` e `impact_delay`
##    (s até o dano, pra casar com a queda visual — Meteoro, Chuva de Flechas)
##  - buff:       `buff: {duration, <chave de modificador do Stats>: valor}`
## Opcional em qualquer tipo: `classes: [class_id, ...]` — só essas classes
## conseguem usar. Sem o campo = todas. Magias novas são concedidas por
## perks ativos (data/perks.json).

const SPELLS_PATH := "res://data/spells.json"
## v9: magias extras por arquivo (mesmo formato), somadas às do principal.
const SPELLS_DIR := "res://data/spells"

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
	if DirAccess.dir_exists_absolute(SPELLS_DIR):
		for fname in DirAccess.get_files_at(SPELLS_DIR):
			if fname.get_extension() != "json":
				continue
			var extra = JSON.parse_string(FileAccess.get_file_as_string(SPELLS_DIR.path_join(fname)))
			if typeof(extra) == TYPE_DICTIONARY:
				_spells.merge(extra, true)
			else:
				push_error("SpellDB: %s não é um JSON object válido" % fname)

func get_spell(spell_id: String) -> Dictionary:
	if not _spells.has(spell_id):
		push_warning("SpellDB: spell_id desconhecido: %s" % spell_id)
		return {}
	return _spells[spell_id]

func has_spell(spell_id: String) -> bool:
	return _spells.has(spell_id)

func all_ids() -> Array:
	return _spells.keys()

func class_can_learn(spell_id: String, class_id: String) -> bool:
	var classes: Array = _spells.get(spell_id, {}).get("classes", [])
	return classes.is_empty() or classes.has(class_id)
