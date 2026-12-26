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
## livres. Ganha POINTS_PER_LEVEL (v14: 2) pontos por level
## (EventBus.player_leveled_up).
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
##
## v14 — ÁRVORES MAIORES (dados gerados por tools/build_perks_v14.py):
##  - `POINTS_PER_LEVEL` (2) pontos por level (`earned_points`).
##  - Camadas/portões: a árvore tem `gates` = [{row, points, name}] (ordem de
##    row). Para comprar um nó com `row >= gate.row` é preciso ter gasto ao
##    menos `gate.points` pontos NAQUELA árvore (`tree_points`). Ver
##    `get_gates`, `gate_for_row`, `layer_name`, `gate_block_reason`.
##  - Ativas com `max_rank` 5: o rank 1 dá a magia; cada rank acima de 1 soma
##    `rank_scaling` do nó ({power_pct, duration_pct, cooldown_pct}).
##    `rank_mods(spell_id)` dá os fatores, `rank_power(spell_id)` o de poder
##    (1.0 sem bônus) e `scale_spell` aplica no dicionário da magia — o
##    SpellCaster do player lança a versão escalada (`ranked_spell`).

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
## v14: pontos de talento por level ganho.
const POINTS_PER_LEVEL := 2
## O rank sozinho não reduz mais que 50%. Especialização e equipamento
## multiplicam o tempo restante, com piso de 30% da recarga original.
const MIN_COOLDOWN_MULT := 0.5
const MIN_FINAL_COOLDOWN := 0.30
## v14: o que o poder do rank escala dentro da magia (em qualquer nível do
## dicionário): dano, cura, dano por segundo, vida de invocação, frações de
## dano/cura (com teto 1.0) e enfraquecimento.
const POWER_KEYS := ["damage", "amount", "heal", "dps", "flat", "hot", "hp", "mana_flat"]
const POWER_FRACTION_KEYS := ["pct", "heal_pct", "weaken", "weaken_pct", "bonus_pct", "punch_pct"]
## Blocos de modificador (buff/forma): valores positivos escalam com o poder.
const BUFF_BLOCKS := ["buff", "self_buff", "party_buff", "mods"]
## Durações escaladas por `duration_pct`.
const DURATION_KEYS := ["duration", "buff_duration", "hot_duration", "slow_duration"]
## Blocos que nunca escalam (visual, cores, regras fixas).
const SKIP_BLOCKS := ["vfx", "color", "tint", "requires_weapon", "bonus_vs_tag", "bonus_vs", "steal_gold", "execute", "pulse", "ranged", "portal"]
## Chaves de modificador "liga/desliga" que nunca escalam.
const NO_SCALE_KEYS := ["untargetable"]
## Tetos (frações) dos modificadores de buff escalados.
const BUFF_CAPS := {"damage_reduction_pct": 0.75, "dodge_chance": 0.75, "mana_shield_pct": 0.9, "crit_chance": 0.6}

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

## v14: pontos gastos numa árvore (soma rank × custo dos nós dela).
func tree_points(tree_id: String) -> int:
	var nodes := get_nodes(tree_id)
	var total := 0
	for id in ranks.keys():
		if nodes.has(id):
			total += int(ranks[id]) * perk_cost(String(id))
	return total

# --- Portões / camadas (v14) -------------------------------------------------

## Portões da árvore em ordem de `row`: [{row, points, name}]. Árvore sem o
## campo = um portão só (row 0, 0 pontos).
func get_gates(tree_id: String) -> Array:
	var raw: Array = get_tree_def(tree_id).get("gates", [])
	var out: Array = []
	for g in raw:
		if g is Dictionary:
			out.append({"row": int(g.get("row", 0)), "points": int(g.get("points", 0)), "name": String(g.get("name", ""))})
	if out.is_empty():
		out.append({"row": 0, "points": 0, "name": ""})
	out.sort_custom(func(a, b): return int(a["row"]) < int(b["row"]))
	return out

## Portão que vale para a linha `row` (o de maior `row` <= row).
func gate_for_row(tree_id: String, row: int) -> Dictionary:
	var best: Dictionary = {"row": 0, "points": 0, "name": ""}
	for g in get_gates(tree_id):
		if int(g["row"]) <= row:
			best = g
	return best

## Índice da camada (0 = primeira) e nome dela para a linha `row`.
func layer_index(tree_id: String, row: int) -> int:
	var idx := 0
	var gates := get_gates(tree_id)
	for i in gates.size():
		if int(gates[i]["row"]) <= row:
			idx = i
	return idx

func layer_name(tree_id: String, row: int) -> String:
	return String(gate_for_row(tree_id, row).get("name", ""))

## Pontos que faltam gastar na árvore do nó para passar o portão dele (0 = livre).
func gate_points_missing(perk_id: String) -> int:
	var tree_id := tree_of(perk_id)
	if tree_id.is_empty():
		return 0
	var g := gate_for_row(tree_id, int(get_perk(perk_id).get("row", 0)))
	return maxi(0, int(g["points"]) - tree_points(tree_id))

## "" se o portão da camada do nó está aberto; senão o motivo.
func gate_block_reason(perk_id: String) -> String:
	var missing := gate_points_missing(perk_id)
	if missing <= 0:
		return ""
	var tree_id := tree_of(perk_id)
	var g := gate_for_row(tree_id, int(get_perk(perk_id).get("row", 0)))
	var layer := String(g.get("name", ""))
	return "Requer %d pontos gastos nesta árvore%s (faltam %d)." % [int(g["points"]),
		(" para a camada %s" % layer) if not layer.is_empty() else "", missing]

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
	var gate := gate_block_reason(perk_id)
	if not gate.is_empty():
		return gate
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
	if gate_points_missing(perk_id) > 0:
		return false
	for req in def.get("requires", []):
		if get_rank(String(req)) < 1:
			return false
	return true

# --- Rank das ativas (v14) ---------------------------------------------------

## Nó ativo que concede `spell_id` ("" se nenhum). Com mais de um, o de
## maior rank comprado.
func spell_perk(spell_id: String) -> String:
	var best := ""
	var best_rank := -1
	for tree_id in _trees.keys():
		var nodes: Dictionary = _trees[tree_id].get("nodes", {})
		for pid in nodes.keys():
			var n: Dictionary = nodes[pid]
			if String(n.get("type", "")) == "active" and String(n.get("spell", "")) == spell_id:
				var r := get_rank(String(pid))
				if r > best_rank:
					best = String(pid)
					best_rank = r
	return best

## Rank comprado da ativa que concede a magia (0 = não vem de talento).
func spell_rank(spell_id: String) -> int:
	var pid := spell_perk(spell_id)
	return get_rank(pid) if not pid.is_empty() else 0

## Escala por rank do nó ativo ({power_pct, duration_pct, cooldown_pct}).
func rank_scaling(perk_id: String) -> Dictionary:
	return get_perk(perk_id).get("rank_scaling", {})

## Fatores de um nó num rank: {power, duration, cooldown} (1.0 = sem mudança).
func rank_mods_for(perk_id: String, rank: int) -> Dictionary:
	var sc := rank_scaling(perk_id)
	var extra := maxi(0, rank - 1)
	var cooldown := maxf(MIN_COOLDOWN_MULT, 1.0 + float(sc.get("cooldown_pct", 0.0)) * extra)
	var tempo := String(get_perk(perk_id).get("cooldown_perk", ""))
	if not tempo.is_empty() and get_rank(tempo) > 0:
		var bonus := float(get_perk(tempo).effects.technique_cooldown_pct) * get_rank(tempo)
		cooldown *= 1.0 - bonus
	return {
		"power": maxf(0.0, 1.0 + float(sc.get("power_pct", 0.0)) * extra),
		"duration": maxf(0.0, 1.0 + float(sc.get("duration_pct", 0.0)) * extra),
		"cooldown": effective_cooldown_mult(cooldown),
	}

func effective_cooldown_mult(mult: float) -> float:
	var player := _player()
	var stats := player.get_node_or_null("Stats") as Stats if player else null
	var reduction := stats.get_mod("cooldown_reduction_pct") if stats else 0.0
	return maxf(MIN_FINAL_COOLDOWN, mult * (1.0 - reduction))

## Fatores atuais da magia pelo rank comprado (todos 1.0 sem talento/rank 1).
func rank_mods(spell_id: String) -> Dictionary:
	var pid := spell_perk(spell_id)
	if pid.is_empty():
		return {"power": 1.0, "duration": 1.0, "cooldown": effective_cooldown_mult(1.0)}
	return rank_mods_for(pid, get_rank(pid))

## Multiplicador de poder da magia pelo rank (1.0 sem bônus). Para a UI.
func rank_power(spell_id: String) -> float:
	return float(rank_mods(spell_id)["power"])

## Magia com o rank aplicado (cópia; a original do SpellDB não muda).
func ranked_spell(spell_id: String, spell: Dictionary) -> Dictionary:
	var m := rank_mods(spell_id)
	if is_equal_approx(float(m["power"]), 1.0) and is_equal_approx(float(m["duration"]), 1.0) \
			and is_equal_approx(float(m["cooldown"]), 1.0):
		return spell
	return scale_spell(spell, m)

## Aplica {power, duration, cooldown} num dicionário de magia (puro; serve ao
## SpellCaster e ao sim_balance). Poder: POWER_KEYS (+ frações com teto 1.0)
## em qualquer nível e valores positivos dos blocos de buff/forma (com
## BUFF_CAPS). Duração: DURATION_KEYS. Recarga: `cooldown` do topo.
static func scale_spell(spell: Dictionary, m: Dictionary) -> Dictionary:
	var out: Dictionary = _scale_dict(spell, float(m.get("power", 1.0)), float(m.get("duration", 1.0)), false)
	if out.has("cooldown"):
		out["cooldown"] = float(out["cooldown"]) * float(m.get("cooldown", 1.0))
	# Poder do rank para quem calcula o dano fora das chaves acima (ex.: as
	# ativas de monge com `punch_base` — ability_util.damage multiplica).
	out["rank_power"] = float(m.get("power", 1.0))
	return out

static func _scale_dict(d: Dictionary, power: float, duration: float, buff_block: bool) -> Dictionary:
	var out := {}
	for key in d.keys():
		var k := String(key)
		var v: Variant = d[key]
		if SKIP_BLOCKS.has(k):
			out[key] = v
		elif v is Dictionary:
			out[key] = _scale_dict(v, power, duration, BUFF_BLOCKS.has(k))
		elif v is Array:
			var arr: Array = []
			for e in v:
				arr.append(_scale_dict(e, power, duration, false) if e is Dictionary else e)
			out[key] = arr
		elif (v is float or v is int) and k != "cooldown":
			var s := _scale_value(k, float(v), power, duration, buff_block)
			out[key] = v if s == float(v) else s
		else:
			out[key] = v
	return out

static func _scale_value(k: String, v: float, power: float, duration: float, buff_block: bool) -> float:
	if DURATION_KEYS.has(k):
		return v * duration
	if buff_block:
		if NO_SCALE_KEYS.has(k) or v <= 0.0:
			return v
		var s := v * power
		return minf(s, float(BUFF_CAPS[k])) if BUFF_CAPS.has(k) else s
	if POWER_KEYS.has(k):
		return v * power
	if POWER_FRACTION_KEYS.has(k):
		return minf(1.0, v * power) if v <= 1.0 else v * power
	return v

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
	if String(def.get("type", "passive")) == "active" and get_rank(perk_id) == 1:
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
			if key == "technique_cooldown_pct":
				continue # Só a ativa vizinha recebe este bônus em rank_mods_for.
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
	points += POINTS_PER_LEVEL
	points_changed.emit(points)

## Pontos que o jogador deveria ter no total (v14: POINTS_PER_LEVEL por level
## acima do 1).
func earned_points(level: int) -> int:
	return maxi(0, level - 1) * POINTS_PER_LEVEL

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
	"technique_cooldown_pct": "recarga da técnica vinculada",
	"cooldown_reduction_pct": "recarga das habilidades",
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
const NEGATIVE_KEYS := ["cost_reduction_pct", "damage_reduction_pct", "resurrect_cd_pct", "technique_cooldown_pct", "cooldown_reduction_pct"]
## Chaves "liga/desliga": só o texto, sem número.
const FLAG_LABELS := {
	"self_resurrect": "ressurreição própria (1× a cada 5 min)",
	"portal_return": "portal de volta ao ponto de partida",
	"untargetable": "intangível (inimigos não miram você)",
}

## v14: chaves "em degraus" (o jogo usa int() do total): 0,5 por rank vira
## "+1 … a cada 2 ranks".
const STEP_KEYS := ["trap_max", "multishot_extra", "rain_waves", "whirl_ticks", "summon_limit", "chain_jumps"]

func _describe_effect(key: String, v: float) -> String:
	if FLAG_LABELS.has(key):
		return String(FLAG_LABELS[key])
	var label := String(EFFECT_LABELS.get(key, key.replace("_", " ")))
	if STEP_KEYS.has(key) and v > 0.0 and v < 1.0:
		return "+1 %s a cada %d ranks" % [label, int(round(1.0 / v))]
	if key.ends_with("_pct") or PERCENT_KEYS.has(key):
		var prefix := "-" if NEGATIVE_KEYS.has(key) else "+"
		var pct := v * 100.0
		# v14: passivas mais fracas têm frações (1,5%): 1 casa decimal.
		if absf(pct - round(pct)) < 0.05:
			return "%s%d%% %s" % [prefix, int(round(pct)), label]
		return "%s%s%% %s" % [prefix, ("%.1f" % pct).replace(".", ","), label]
	if is_equal_approx(v, round(v)):
		return "+%d %s" % [int(round(v)), label]
	if absf(v * 10.0 - round(v * 10.0)) > 0.001:
		return "+%s %s" % [("%.2f" % v).replace(".", ","), label]
	return "+%s %s" % [("%.1f" % v).replace(".", ","), label]
