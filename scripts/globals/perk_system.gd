extends Node
## Árvore de talentos (perks). Autoload `PerkSystem`.
##
## Dados: `data/perks.json` — uma árvore por classe:
##   { "<class_id>": { "branches": ["Nome col 0", ...],
##                     "nodes": { "<perk_id>": { ...nó... } } } }
## Campos do nó:
##  - name, description (texto pro jogador)
##  - type: "active" (concede a magia `spell`, de spells.json) ou
##          "passive" (soma `effects` por rank — chaves em Stats.MODIFIER_KEYS)
##  - max_rank (padrão 1), cost (pontos por rank, padrão 1)
##  - requires (opcional): [perk_id] — todos precisam ter rank >= 1
##  - min_level (opcional): level mínimo do player
##  - col / row: posição na tela da árvore (col = ramo)
##
## Estado (vai no save, dentro de `player.perks`): ranks comprados e pontos
## livres. Ganha 1 ponto por level (EventBus.player_leveled_up).
##
## v9 — ÁRVORE LIVRE: não há mais classe limitando. TODAS as árvores
## (`all_class_ids()` / `all_tree_ids()`, cada uma = um ramo) estão
## disponíveis; um ponto vale em qualquer uma. Dentro da árvore continuam
## valendo `requires` e `min_level`. As APIs por classe (`get_nodes(id)`,
## `get_branches(id)`, `get_tree_def(id)`) seguem iguais, só que `id` agora
## é o id da árvore/ramo, não a classe do player. As árvores antigas
## `knight`/`mage`/`paladin` antigas saíram do `data/perks.json` (QA v9: os
## ramos de mesmo id em `data/perks/*.json` já as substituíam por merge); o
## arquivo ficou `{}` e continua sendo lido (árvores extras podem voltar lá).
## Campo opcional por nó: `"skill"` (id de Stats.SKILL_IDS) — informativo,
## a habilidade escala por essa skill.
##
## Magias: as conhecidas = magias da base (`known_spells` do
## classes.json/adventurer) + magias dos perks ativos comprados + (v11) as
## dos focos mágicos equipados (`grants_spells`). A barra (SpellCaster.loadout, 5 slots) é um subconjunto delas;
## se a barra está cheia ao comprar um perk ativo, `spell_needs_slot` pede
## pra UI (PerkTree) escolher o slot a substituir.
##
## Passivos: `compute_modifiers()` soma os efeitos e o resultado SUBSTITUI os
## modificadores do Stats (Stats.set_modifiers) — recalculado do zero a cada
## compra/reset/load, então não acumula erro.

signal points_changed(points: int)
signal perks_changed
## Perk ativo comprado com a barra de magias cheia — a UI deve oferecer a
## escolha do slot (PerkTree escuta e abre em modo "colocar na barra").
signal spell_needs_slot(spell_id: String)

const PERKS_PATH := "res://data/perks.json"
## v9: árvores extras, uma ou mais por arquivo (mesmo formato do perks.json),
## somadas às do arquivo principal. Um arquivo por grupo de ramos evita que
## agentes diferentes editem o mesmo JSON.
const PERKS_DIR := "res://data/perks"
## Custo do reset no Mestre Arcano: max(RESET_MIN_COST, level * RESET_COST_PER_LEVEL).
const RESET_COST_PER_LEVEL := 40
const RESET_MIN_COST := 100

var _trees: Dictionary = {}
## perk_id -> rank (só os comprados)
var ranks: Dictionary = {}
## Pontos livres pra gastar.
var points: int = 0

func _ready() -> void:
	var f := FileAccess.open(PERKS_PATH, FileAccess.READ)
	if f == null:
		push_error("PerkSystem: não consegui abrir %s" % PERKS_PATH)
	else:
		var parsed = JSON.parse_string(f.get_as_text())
		if typeof(parsed) != TYPE_DICTIONARY:
			push_error("PerkSystem: %s não é um JSON object válido" % PERKS_PATH)
		else:
			_trees = parsed
	if DirAccess.dir_exists_absolute(PERKS_DIR):
		for fname in DirAccess.get_files_at(PERKS_DIR):
			if fname.get_extension() != "json":
				continue
			var extra = JSON.parse_string(FileAccess.get_file_as_string(PERKS_DIR.path_join(fname)))
			if typeof(extra) == TYPE_DICTIONARY:
				_trees.merge(extra, true)
			else:
				push_error("PerkSystem: %s não é um JSON object válido" % fname)
	EventBus.player_leveled_up.connect(_on_player_leveled_up)

# --- Dados -------------------------------------------------------------------

func get_tree_def(class_id: String) -> Dictionary:
	return _trees.get(class_id, {})

## Nós da árvore da classe: {perk_id: def}.
func get_nodes(class_id: String) -> Dictionary:
	return get_tree_def(class_id).get("nodes", {})

func get_branches(class_id: String) -> Array:
	return get_tree_def(class_id).get("branches", [])

## Definição do perk (procura em todas as árvores).
func get_perk(perk_id: String) -> Dictionary:
	for class_id in _trees.keys():
		var nodes: Dictionary = _trees[class_id].get("nodes", {})
		if nodes.has(perk_id):
			return nodes[perk_id]
	return {}

func has_perk(perk_id: String) -> bool:
	return not get_perk(perk_id).is_empty()

func all_class_ids() -> Array:
	return _trees.keys()

## v9: ids de todas as árvores/ramos (= all_class_ids, nome mais claro).
func all_tree_ids() -> Array:
	return _trees.keys()

## Árvore/ramo que contém o perk ("" se nenhum).
func tree_of(perk_id: String) -> String:
	for tree_id in _trees.keys():
		if (_trees[tree_id].get("nodes", {}) as Dictionary).has(perk_id):
			return String(tree_id)
	return ""

# --- Estado ------------------------------------------------------------------

func get_rank(perk_id: String) -> int:
	return int(ranks.get(perk_id, 0))

func max_rank(perk_id: String) -> int:
	return maxi(1, int(get_perk(perk_id).get("max_rank", 1)))

func perk_cost(perk_id: String) -> int:
	return maxi(0, int(get_perk(perk_id).get("cost", 1)))

## Pontos já gastos (soma rank × custo).
func spent_points() -> int:
	var total := 0
	for id in ranks.keys():
		total += int(ranks[id]) * perk_cost(String(id))
	return total

## "" se pode comprar 1 rank agora; senão o motivo (texto pro jogador).
func buy_block_reason(perk_id: String) -> String:
	var def := get_perk(perk_id)
	if def.is_empty():
		return "Talento desconhecido."
	if get_rank(perk_id) >= max_rank(perk_id):
		return "Já no máximo."
	var min_level := int(def.get("min_level", 0))
	if _player_level() < min_level:
		return "Requer level %d." % min_level
	var missing: Array[String] = []
	for req in def.get("requires", []):
		if get_rank(String(req)) < 1:
			missing.append(String(get_perk(String(req)).get("name", req)))
	if not missing.is_empty():
		return "Requer: %s." % ", ".join(missing)
	if points < perk_cost(perk_id):
		return "Pontos insuficientes."
	return ""

func can_buy(perk_id: String) -> bool:
	return buy_block_reason(perk_id).is_empty()

## Requisitos de árvore (requires + level) cumpridos, ignorando pontos e
## rank máximo. A UI usa pra diferenciar "bloqueado" de "disponível".
func is_unlocked(perk_id: String) -> bool:
	var def := get_perk(perk_id)
	if def.is_empty():
		return false
	if _player_level() < int(def.get("min_level", 0)):
		return false
	for req in def.get("requires", []):
		if get_rank(String(req)) < 1:
			return false
	return true

## Perks que dá pra comprar agora. v9: de todas as árvores (ou só de
## `tree_id`, se dado). Ordem: árvore, depois (row, col).
func available_perks(tree_id: String = "") -> Array[String]:
	var out: Array[String] = []
	var tree_ids: Array = [tree_id] if not tree_id.is_empty() else all_tree_ids()
	for t in tree_ids:
		var nodes := get_nodes(String(t))
		var part: Array[String] = []
		for id in nodes.keys():
			if can_buy(String(id)):
				part.append(String(id))
		part.sort_custom(func(a, b):
			var da: Dictionary = nodes[a]
			var db: Dictionary = nodes[b]
			var ka := int(da.get("row", 0)) * 10 + int(da.get("col", 0))
			var kb := int(db.get("row", 0)) * 10 + int(db.get("col", 0))
			return ka < kb)
		out.append_array(part)
	return out

## Compra 1 rank. Aplica passivos; perk ativo ensina a magia (se a barra
## estiver cheia, emite `spell_needs_slot`). Retorna false com toast.
func buy(perk_id: String) -> bool:
	var reason := buy_block_reason(perk_id)
	if not reason.is_empty():
		EventBus.toast_requested.emit(reason)
		return false
	var def := get_perk(perk_id)
	points -= perk_cost(perk_id)
	ranks[perk_id] = get_rank(perk_id) + 1
	apply_to_player()
	var perk_name := String(def.get("name", perk_id))
	if String(def.get("type", "passive")) == "active":
		_grant_spell(String(def.get("spell", "")))
	else:
		EventBus.toast_requested.emit("Talento: %s (%d/%d)" % [perk_name, get_rank(perk_id), max_rank(perk_id)])
	EventBus.perk_purchased.emit(perk_id, get_rank(perk_id))
	points_changed.emit(points)
	perks_changed.emit()
	return true

func _grant_spell(spell_id: String) -> void:
	var caster := _player_caster()
	if caster == null or spell_id.is_empty() or not SpellDB.has_spell(spell_id):
		return
	if caster.knows_spell(spell_id):
		return
	if caster.learn_spell(spell_id, true):
		return
	# Barra cheia: a UI escolhe o slot a substituir.
	var spell_name := String(SpellDB.get_spell(spell_id).get("name", spell_id))
	EventBus.toast_requested.emit("Nova magia: %s — escolha um slot da barra." % spell_name)
	spell_needs_slot.emit(spell_id)

## Magias que o player conhece: as da base (todo personagem) + perks ativos.
## v11: + as dos focos equipados (`equip.grants_spells`) enquanto estiverem
## equipados (Equipment.granted_spells).
func known_spells() -> Array[String]:
	var out: Array[String] = []
	for id in PlayerClassDB.base_known_spells():
		if not id.is_empty() and not out.has(id):
			out.append(id)
	for perk_id in ranks.keys():
		var p := get_perk(String(perk_id))
		if String(p.get("type", "")) == "active" and int(ranks[perk_id]) > 0:
			var sid := String(p.get("spell", ""))
			if not sid.is_empty() and not out.has(sid):
				out.append(sid)
	var p := _player()
	var eq := p.get_node_or_null("Equipment") as Equipment if p else null
	if eq:
		for sid in eq.granted_spells():
			if not out.has(sid):
				out.append(sid)
	return out

## Soma dos efeitos dos passivos comprados (por rank).
func compute_modifiers() -> Dictionary:
	var mods: Dictionary = {}
	for perk_id in ranks.keys():
		var p := get_perk(String(perk_id))
		if String(p.get("type", "")) != "passive":
			continue
		var r := int(ranks[perk_id])
		var effects: Dictionary = p.get("effects", {})
		for key in effects.keys():
			mods[key] = float(mods.get(key, 0.0)) + float(effects[key]) * r
	return mods

## Empurra os modificadores pro Stats do player (substitui, não soma).
func apply_to_player() -> void:
	var player := _player()
	if player == null:
		return
	var stats := player.get_node_or_null("Stats") as Stats
	if stats:
		stats.set_modifiers(compute_modifiers())

## Tira da barra magias que o player não conhece mais (reset, save antigo
## com magia de pergaminho). Não emite nada se não mudou.
func sanitize_loadout() -> void:
	var caster := _player_caster()
	if caster == null:
		return
	var known := known_spells()
	var changed := false
	var lo: Array[String] = caster.loadout.duplicate()
	for i in lo.size():
		if not lo[i].is_empty() and not known.has(lo[i]):
			lo[i] = ""
			changed = true
	if changed:
		caster.set_loadout(lo)
		EventBus.loadout_changed.emit()

# --- Reset (Mestre Arcano) ---------------------------------------------------

func reset_cost() -> int:
	return maxi(RESET_MIN_COST, _player_level() * RESET_COST_PER_LEVEL)

## Devolve todos os pontos, limpa os perks e tira da barra as magias que
## vinham de talentos (as da base ficam). Não cobra nada (ver reset_with_gold).
func reset_tree() -> void:
	points += spent_points()
	ranks.clear()
	apply_to_player()
	sanitize_loadout()
	EventBus.loadout_changed.emit()
	points_changed.emit(points)
	perks_changed.emit()

## Reset pago (ação de diálogo `reset_perks`). false + toast se não há
## nada pra resetar ou falta ouro.
func reset_with_gold() -> bool:
	if ranks.is_empty():
		EventBus.toast_requested.emit("Você não tem talentos para esquecer.")
		return false
	var player := _player()
	var inv: Inventory = player.get_node_or_null("Inventory") as Inventory if player else null
	var cost := reset_cost()
	if inv == null or not inv.spend_gold(cost):
		EventBus.toast_requested.emit("Ouro insuficiente (%d g)." % cost)
		return false
	reset_tree()
	EventBus.toast_requested.emit("Talentos esquecidos: %d pontos devolvidos." % points)
	return true

# --- Ciclo de vida -----------------------------------------------------------

## Partida nova / troca de classe: zera tudo.
func reset_state() -> void:
	ranks.clear()
	points = 0
	apply_to_player()
	points_changed.emit(points)
	perks_changed.emit()

func _on_player_leveled_up(_level: int) -> void:
	points += 1
	points_changed.emit(points)

## Pontos que o jogador deveria ter no total (1 por level acima do 1).
func earned_points(level: int) -> int:
	return maxi(0, level - 1)

func serialize() -> Dictionary:
	return {"ranks": ranks.duplicate(), "points": points}

## `data` vazio/sem "ranks" = save antigo (antes da árvore): dá level-1
## pontos retroativamente. Perks removidos do JSON são ignorados e o custo
## deles volta como ponto. Garante pontos + gastos >= level-1.
func deserialize(data: Dictionary, level: int) -> void:
	ranks.clear()
	if data.has("ranks"):
		for id in (data["ranks"] as Dictionary).keys():
			var pid := String(id)
			if has_perk(pid):
				ranks[pid] = clampi(int(data["ranks"][id]), 0, max_rank(pid))
				if ranks[pid] == 0:
					ranks.erase(pid)
		points = maxi(0, int(data.get("points", 0)))
	else:
		points = earned_points(level)
	var missing := earned_points(level) - (points + spent_points())
	if missing > 0:
		points += missing
	apply_to_player()
	points_changed.emit(points)
	perks_changed.emit()

# --- Helpers -----------------------------------------------------------------

func _player() -> Node:
	return get_tree().get_first_node_in_group("player")

func _player_caster() -> SpellCaster:
	var p := _player()
	return (p.get_node_or_null("SpellCaster") as SpellCaster) if p else null

func _player_level() -> int:
	var p := _player()
	var stats: Stats = (p.get_node_or_null("Stats") as Stats) if p else null
	return stats.level if stats else 1

## Texto legível dos efeitos de um passivo (por rank), ex: "+5% dano corpo a corpo".
func describe_effects(effects: Dictionary, rank_mult: int = 1) -> String:
	var parts: Array[String] = []
	for key in effects.keys():
		var v := float(effects[key]) * rank_mult
		parts.append(_describe_effect(String(key), v))
	return ", ".join(parts)

const EFFECT_LABELS := {
	"melee_damage_pct": "dano corpo a corpo",
	"ranged_damage_pct": "dano à distância",
	"magic_damage_pct": "dano mágico",
	"crit_chance": "chance de crítico",
	"cost_reduction_pct": "custo de magias/golpes",
	"move_speed_pct": "velocidade",
	"defense": "defesa",
	"max_hp": "HP máximo",
	"max_mana": "mana máxima",
	"max_stamina": "stamina máxima",
	"hp_regen": "HP/s",
	"mana_regen": "mana/s",
	"stamina_regen": "stamina/s",
	"damage_reduction_pct": "dano recebido",
	# v9 — ramos físicos (T1)
	"stealth_duration": "s de invisibilidade",
	"stealth_speed_pct": "velocidade invisível",
	"stealth_bonus_pct": "dano do 1º golpe ao sair da invisibilidade",
	"enchant_power_pct": "força dos encantamentos de arma",
	"enchant_duration": "s de encantamento de arma",
	"trap_max": "armadilha simultânea",
	"trap_power_pct": "dano/efeito das armadilhas",
	"multishot_extra": "flecha no Disparo Múltiplo",
	"rain_waves": "onda na Chuva de Flechas",
	"taunt_duration": "s de provocação",
	"taunt_weaken_pct": "enfraquecimento da provocação",
	"aura_power_pct": "força das auras e gritos",
	"whirl_ticks": "giro no Turbilhão",
	"bleed_pct": "dano de sangramento",
	"bleed_chance": "chance de sangrar",
	"backstab_pct": "dano pelas costas",
	"blink_range": "tile de alcance do piscar",
	"counter_pct": "dano do contra-ataque",
	# v14 — Soco (G): dano do Soco e das ativas de monge; recarga do Soco
	"punch_damage_pct": "dano do Soco e das ativas de monge",
	"punch_speed_pct": "velocidade do Soco",
	# v9 — ramos mágicos (T2)
	"summon_power": "força das invocações",
	"summon_limit": "invocação simultânea",
	"summon_duration_pct": "duração das invocações",
	"summon_defense": "defesa das invocações",
	"curse_power": "força das maldições",
	"drain_power": "força dos drenos",
	"chain_jumps": "salto das correntes/raios",
	"form_duration_pct": "duração das transmutações",
	"heal_power": "força das curas",
	"kill_mana": "mana por inimigo morto",
	"kill_heal": "HP por inimigo morto",
	"death_explosion": "chance de inimigo morto explodir",
	"dodge_chance": "chance de esquiva",
	"mana_shield_pct": "dano absorvido pela mana",
	"resurrect_cd_pct": "recarga da ressurreição",
	"resurrect_hp_pct": "vida ao ressuscitar",
}
## Chaves sem `_pct` no nome que também são frações (mostradas em %).
const PERCENT_KEYS := [
	"crit_chance", "summon_power", "curse_power", "drain_power", "heal_power",
	"death_explosion", "dodge_chance", "bleed_chance", "backstab_pct",
]
## Chaves que reduzem algo (sinal de menos no texto).
const NEGATIVE_KEYS := ["cost_reduction_pct", "damage_reduction_pct", "resurrect_cd_pct"]
## Chaves "liga/desliga": só o texto, sem número.
const FLAG_LABELS := {
	"self_resurrect": "ressurreição própria (1× a cada 5 min)",
	"portal_return": "portal de volta ao ponto de partida",
	"untargetable": "intangível (inimigos não miram você)",
}

func _describe_effect(key: String, v: float) -> String:
	if FLAG_LABELS.has(key):
		return String(FLAG_LABELS[key])
	var label := String(EFFECT_LABELS.get(key, key.replace("_", " ")))
	if key.ends_with("_pct") or PERCENT_KEYS.has(key):
		var prefix := "-" if NEGATIVE_KEYS.has(key) else "+"
		return "%s%d%% %s" % [prefix, int(round(v * 100.0)), label]
	if is_equal_approx(v, round(v)):
		return "+%d %s" % [int(round(v)), label]
	return "+%.1f %s" % [v, label]
