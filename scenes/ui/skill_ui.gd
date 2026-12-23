extends RefCounted
class_name SkillUI
## Dados de APRESENTAÇÃO das 10 skills da v9 (nome, cor, ícone, o que
## afetam) e leitura DEFENSIVA da API de skills do `Stats` (Agente S).
## Usado pela árvore livre (perk_tree.gd), pela aba Skills (skills_tab.gd)
## e pelo selo do HUD (hud.gd).
##
## API consumida (todas opcionais — sem elas a UI mostra "—" e não quebra):
##   Stats.get_skill(id) -> int            nível da skill
##   Stats.skill_mult(id) -> float         multiplicador atual (1.0 = sem bônus)
##   Stats.skill_points (var int)          pontos de skill livres
##   Stats.spend_skill_point(id) -> bool   gasta 1 ponto naquela skill
##   Stats.skills_changed (sinal)          algo mudou nas skills/pontos
##   Stats.skill_cap(id) -> int  ou  const Stats.SKILL_CAP   teto (padrão 100)
##   Stats.get_archetype() -> Dictionary {id, name, description, score}
##                                          (ou String id) — opcional; sem ela
##                                          o arquétipo é calculado aqui a
##                                          partir de data/archetypes.json
## Nomes/descrições: se existir `data/skills.json` ({id: {name,
## description|affects, cap}}), ele tem prioridade sobre a tabela abaixo.

const SKILL_IDS: Array[String] = ["blades", "heavy", "archery", "unarmed", "defense",
	"stealth", "elemental", "shadow", "holy", "nature"]
const DEFAULT_CAP := 100
const SKILLS_PATH := "res://data/skills.json"
const ARCHETYPES_PATH := "res://data/archetypes.json"

const NAMES := {
	"blades": "Lâminas", "heavy": "Armas Pesadas", "archery": "Arquearia",
	"unarmed": "Punhos", "defense": "Defesa", "stealth": "Furtividade",
	"elemental": "Magia Elemental", "shadow": "Magia Sombria",
	"holy": "Magia Sagrada", "nature": "Magia Natural",
}
const AFFECTS := {
	"blades": "Dano de espadas, adagas e cimitarras; crítico leve.",
	"heavy": "Dano de machados, maças e montantes; vigor.",
	"archery": "Dano e alcance de arcos; precisão.",
	"unarmed": "Dano desarmado, manoplas e cajados de monge; esquiva.",
	"defense": "Vida máxima, defesa de escudo e armadura, bloqueio.",
	"stealth": "Crítico, dano pelas costas e veneno, velocidade.",
	"elemental": "Magias de fogo, gelo e raio; mana.",
	"shadow": "Necromancia, maldições e dreno; mana.",
	"holy": "Cura, luz e proteção; mana.",
	"nature": "Natureza, espíritos, invocações e veneno; mana.",
}
## Cores (faixa/ícone) — legíveis tanto na madeira quanto no pergaminho.
const COLORS := {
	"blades": Color("b8c4d6"), "heavy": Color("b0602c"), "archery": Color("8fbf3a"),
	"unarmed": Color("e0a040"), "defense": Color("6c7fa0"), "stealth": Color("3f9a8a"),
	"elemental": Color("e0502a"), "shadow": Color("9a4fc0"), "holy": Color("f0d050"),
	"nature": Color("2f8a3a"),
}
const NEUTRAL_COLOR := Color("8a7a60")
## Ícone de cada skill: [pasta, id] — reaproveita sprites que já existem.
const ICONS := {
	"blades": ["item", "iron_sword"], "heavy": ["item", "battle_axe"],
	"archery": ["item", "elven_bow"], "unarmed": ["spell", "ground_slam"],
	"defense": ["item", "iron_shield"], "stealth": ["item", "crypt_blade"],
	"elemental": ["spell", "fire_bolt"], "shadow": ["item", "necro_staff"],
	"holy": ["spell", "great_heal"], "nature": ["item", "healing_herb"],
}
## Nome em pt-BR de cada ramo (id da classe), caso a árvore não traga "name".
const CLASS_NAMES := {
	"warrior": "Guerreiro", "knight": "Cavaleiro", "paladin": "Paladino",
	"barbarian": "Bárbaro", "monk": "Monge", "archer": "Arqueiro",
	"thief": "Ladrão", "assassin": "Assassino", "mage": "Mago",
	"battlemage": "Mago de Batalha", "sorcerer": "Feiticeiro",
	"necromancer": "Necromante", "warlock": "Bruxo", "druid": "Druida",
	"shaman": "Xamã", "healer": "Curandeiro",
}
## Ordem dos 16 ramos na lista (físicos, depois mágicos). Árvores com
## outros ids entram no fim, em ordem alfabética.
const BRANCH_ORDER: Array[String] = ["warrior", "knight", "paladin", "barbarian", "monk",
	"archer", "thief", "assassin", "mage", "battlemage", "sorcerer", "necromancer",
	"warlock", "druid", "shaman", "healer"]

static var _skills_json: Dictionary = {}
static var _skills_json_loaded := false
static var _icon_cache: Dictionary = {}

# --- Apresentação ------------------------------------------------------------

static func _defs() -> Dictionary:
	if not _skills_json_loaded:
		_skills_json_loaded = true
		if FileAccess.file_exists(SKILLS_PATH):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(SKILLS_PATH))
			if typeof(parsed) == TYPE_DICTIONARY:
				_skills_json = parsed.get("skills", parsed) if parsed.get("skills") is Dictionary else parsed
	return _skills_json

static func skill_name(id: String) -> String:
	var d = _defs().get(id)
	if d is Dictionary and d.has("name"):
		return String(d["name"])
	return String(NAMES.get(id, id.capitalize() if not id.is_empty() else "—"))

static func affects(id: String) -> String:
	var d = _defs().get(id)
	if d is Dictionary:
		for k in ["affects", "description"]:
			if d.has(k):
				return String(d[k])
	return String(AFFECTS.get(id, ""))

static func color(id: String) -> Color:
	return COLORS.get(id, NEUTRAL_COLOR)

static func icon(id: String) -> Texture2D:
	if _icon_cache.has(id):
		return _icon_cache[id]
	var tex: Texture2D = null
	var ic: Array = ICONS.get(id, [])
	if ic.size() == 2:
		tex = SpriteLookup.for_item(ic[1]) if ic[0] == "item" else SpriteLookup.for_spell(ic[1])
	_icon_cache[id] = tex
	return tex

static func is_skill(id: String) -> bool:
	return SKILL_IDS.has(id)

static func branch_name(tree_id: String, tree_def: Dictionary) -> String:
	if tree_def.has("name"):
		return String(tree_def["name"])
	if CLASS_NAMES.has(tree_id):
		return String(CLASS_NAMES[tree_id])
	return tree_id.capitalize()

# --- Leitura do Stats (defensiva) -----------------------------------------------

static func player_stats(tree: SceneTree) -> Node:
	if tree == null:
		return null
	var p := tree.get_first_node_in_group("player")
	return p.get_node_or_null("Stats") if p else null

static func has_api(stats: Object) -> bool:
	return stats != null and stats.has_method("get_skill")

static func level(stats: Object, id: String) -> int:
	if has_api(stats):
		return int(stats.call("get_skill", id))
	return 0

static func mult(stats: Object, id: String) -> float:
	if stats != null and stats.has_method("skill_mult"):
		return float(stats.call("skill_mult", id))
	return 1.0

static func cap(stats: Object, id: String) -> int:
	if stats != null:
		if stats.has_method("skill_cap"):
			return int(stats.call("skill_cap", id))
		var c = stats.get("SKILL_CAP")
		if c != null:
			return int(c)
	var d = _defs().get(id)
	if d is Dictionary and d.has("cap"):
		return int(d["cap"])
	return DEFAULT_CAP

static func points(stats: Object) -> int:
	if stats == null:
		return 0
	var v = stats.get("skill_points")
	return int(v) if v != null else 0

## Gasta 1 ponto. "" = deu certo; senão o motivo (texto pro jogador).
static func spend(stats: Object, id: String) -> String:
	if stats == null or not stats.has_method("spend_skill_point"):
		return "Sistema de skills indisponível."
	if points(stats) <= 0:
		return "Sem pontos de skill para gastar."
	if level(stats, id) >= cap(stats, id):
		return "%s já está no teto (%d)." % [skill_name(id), cap(stats, id)]
	var ok = stats.call("spend_skill_point", id)
	if ok is bool and not ok:
		return "Não deu para gastar o ponto em %s." % skill_name(id)
	return ""

## {id: nível} das 10 skills.
static func distribution(stats: Object) -> Dictionary:
	var out := {}
	for id in SKILL_IDS:
		out[id] = level(stats, id)
	return out

## As `n` skills mais altas (nível > 0): [[id, nível], ...].
static func top_skills(stats: Object, n: int = 3) -> Array:
	var arr: Array = []
	for id in SKILL_IDS:
		var lv := level(stats, id)
		if lv > 0:
			arr.append([id, lv])
	arr.sort_custom(func(a, b): return a[1] > b[1] or (a[1] == b[1] and SKILL_IDS.find(a[0]) < SKILL_IDS.find(b[0])))
	return arr.slice(0, n)

static func fmt_mult(m: float) -> String:
	return ("×%.2f" % m).replace(".", ",")

# --- Arquétipo ---------------------------------------------------------------------

## Perfis de arquétipo: {id: {name, description, profile: {skill: peso}}}.
## Lê data/archetypes.json aceitando formatos próximos (lista com "id",
## raiz "archetypes", perfil em profile/skills/weights/distribution).
static func load_archetypes() -> Dictionary:
	if not FileAccess.file_exists(ARCHETYPES_PATH):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(ARCHETYPES_PATH))
	return normalize_archetypes(parsed)

static func normalize_archetypes(parsed: Variant) -> Dictionary:
	if parsed is Dictionary and (parsed.get("archetypes") is Dictionary or parsed.get("archetypes") is Array):
		parsed = parsed["archetypes"]
	var entries: Dictionary = {}
	if parsed is Array:
		for e in parsed:
			if e is Dictionary and e.has("id"):
				entries[String(e["id"])] = e
	elif parsed is Dictionary:
		entries = parsed
	var out := {}
	for id in entries:
		var e = entries[id]
		if not (e is Dictionary):
			continue
		var prof: Dictionary = {}
		for k in ["profile", "skills", "weights", "distribution"]:
			if e.get(k) is Dictionary:
				prof = e[k]
				break
		out[String(id)] = {
			"id": String(id),
			"name": String(e.get("name", CLASS_NAMES.get(String(id), String(id)))),
			"description": String(e.get("description", "")),
			"profile": prof,
		}
	return out

## Ranking por similaridade de cosseno: [{id, name, description, score}]
## (maior primeiro). Vazio se a distribuição for toda zero.
static func rank_archetypes(dist: Dictionary, archetypes: Dictionary) -> Array:
	var out: Array = []
	var norm_d := 0.0
	for id in SKILL_IDS:
		norm_d += pow(float(dist.get(id, 0)), 2)
	if norm_d <= 0.0:
		return out
	for aid in archetypes:
		var a: Dictionary = archetypes[aid]
		var prof: Dictionary = a.get("profile", {})
		var dot := 0.0
		var norm_p := 0.0
		for id in SKILL_IDS:
			var w := float(prof.get(id, 0))
			dot += w * float(dist.get(id, 0))
			norm_p += w * w
		if norm_p <= 0.0:
			continue
		out.append({"id": aid, "name": a.get("name", aid), "description": a.get("description", ""),
			"score": dot / (sqrt(norm_d) * sqrt(norm_p))})
	out.sort_custom(func(x, y): return float(x["score"]) > float(y["score"]))
	return out

## Arquétipo atual: {id, name, description, score, ranking}. Prioridade:
## `Stats.get_archetype()` (S) → cálculo aqui com `archetypes` (ou o
## data/archetypes.json). {} se não há como saber.
static func archetype(stats: Object, archetypes: Dictionary = {}) -> Dictionary:
	var data := archetypes if not archetypes.is_empty() else load_archetypes()
	var ranking := rank_archetypes(distribution(stats), data) if has_api(stats) else []
	if stats != null and stats.has_method("get_archetype"):
		var a = stats.call("get_archetype")
		if a is String and not String(a).is_empty():
			var d: Dictionary = data.get(a, {})
			return {"id": a, "name": d.get("name", CLASS_NAMES.get(a, a)), "description": d.get("description", ""), "score": -1.0, "ranking": ranking}
		if a is Dictionary and not (a as Dictionary).is_empty():
			var r: Dictionary = (a as Dictionary).duplicate()
			var aid := String(r.get("id", ""))
			if not r.has("name"):
				r["name"] = data.get(aid, {}).get("name", CLASS_NAMES.get(aid, aid))
			if not r.has("description"):
				r["description"] = data.get(aid, {}).get("description", "")
			r["ranking"] = ranking
			return r
	if ranking.is_empty():
		return {}
	var best: Dictionary = (ranking[0] as Dictionary).duplicate()
	best["ranking"] = ranking
	return best
