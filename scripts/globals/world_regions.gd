extends Node
## Autoload `WorldRegions` (v7): regiões do mundo com faixa de level, bioma
## e tier de loot (`data/regions.json`) + loot extra por tier
## (`data/loot_tiers.json`) + aviso de região perigosa.
##
## Regiões: retângulos em CÉLULAS (Grid.TILE = 32 px) por mapa. Sobreposição
## é resolvida por `priority` (maior vence; empate = ordem do arquivo). Região
## sem `rects` cobre o mapa inteiro (use priority 0 como "fundo" do mapa).
## Na parte 2 (overworld grande) basta adicionar regiões do mapa novo com
## retângulos por bioma/cidade/dungeon — nada muda no código. `region_at` usa
## um índice por mapa + grade espacial (ver "índice" abaixo): centenas de
## regiões custam o mesmo que dez.
##
## API:
##   region_at(map_id, cell) -> Dictionary   ({} = sem região)
##   region_at_world(map_id, pos) / region_of_node(node) / current_region()
##   get_region(id) -> Dictionary
##   set_regions(list) / reload() / rebuild_index()   (testes, mapa sintético)
##   level_range(region) -> Vector2i (x = min, y = max)
##   biome(region) / loot_biome(region) / tier(region) / is_safe(region)
##   roll_level(region, rng) -> int        (sorteio uniforme na faixa)
##   level_bonus_mult(mob_level, player_level) -> float (>= 1.0)
##   roll_tier_loot(tier, rank, mob_level, player_level, rng) -> Array[{item_id,count}]
##   roll_legendary(region, rank, mob_level, player_level, rng) -> String ("" = nada)
##   legendary_pool(biome) -> Array (lendários do bioma ainda não obtidos)
##   mark_legendary_found(id)
## Signals: region_entered(region), danger_warning(region, player_level)
##
## Contrato com o Agente L (lendários): a lista vem de
## `ItemDB.legendaries(biome)` ou `LegendaryRegistry.legendaries(biome)`;
## `LegendaryRegistry.is_found(id)` / `mark_found(id)`. Tudo é consultado com
## has_method/get_node_or_null, então sem o código do L nada cai (e nada quebra).
##
## Aviso de perigo: ao entrar numa região cujo level MÍNIMO está
## `DANGER_LEVEL_GAP` ou mais acima do level do player, mostra um aviso
## vermelho no topo da tela (nome + faixa). Não bloqueia a passagem. Mesma
## região só avisa de novo depois de `WARNING_COOLDOWN` s.

signal region_entered(region: Dictionary)
signal danger_warning(region: Dictionary, player_level: int)

const REGIONS_PATH := "res://data/regions.json"
const LOOT_TIERS_PATH := "res://data/loot_tiers.json"
const TILE := 32
## Diferença (min da região - level do player) a partir da qual avisa.
const DANGER_LEVEL_GAP := 4
const WARNING_COOLDOWN := 60.0
const WARNING_SHOW_TIME := 3.5
## Fade ao esconder o aviso antes da hora (entrou em região sem perigo).
const WARNING_HIDE_TIME := 0.2
const POLL_INTERVAL := 0.25
const DANGER_COLOR := Color(1.0, 0.28, 0.25)

var regions: Array = []
var loot_tiers: Dictionary = {}

var _current_id: String = ""
var _poll_t: float = 0.0
var _last_warn: Dictionary = {}   # region_id -> tempo (s) do último aviso
var _clock: float = 0.0
var _layer: CanvasLayer
var _label: Label
var _tween: Tween

func _ready() -> void:
	_load()
	_build_warning_label()

func _load() -> void:
	regions = []
	var data: Variant = _read_json(REGIONS_PATH)
	if data is Dictionary:
		for r in data.get("regions", []):
			if r is Dictionary and r.has("id"):
				regions.append(r)
	# Ordem estável por prioridade (maior primeiro; empate = ordem do arquivo).
	var indexed: Array = []
	for i in regions.size():
		indexed.append([regions[i], i])
	indexed.sort_custom(func(a, b):
		var pa := int(a[0].get("priority", 0))
		var pb := int(b[0].get("priority", 0))
		return pa > pb if pa != pb else a[1] < b[1])
	regions = indexed.map(func(e): return e[0])
	rebuild_index()
	var lt: Variant = _read_json(LOOT_TIERS_PATH)
	loot_tiers = lt if lt is Dictionary else {}

func _read_json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("WorldRegions: não abriu %s" % path)
		return null
	return JSON.parse_string(f.get_as_text())

## Troca a lista de regiões (testes / mapa sintético) e reindexa. A ordem
## por prioridade é refeita aqui, igual ao `_load`.
func set_regions(list: Array) -> void:
	var indexed: Array = []
	for i in list.size():
		if list[i] is Dictionary and (list[i] as Dictionary).has("id"):
			indexed.append([list[i], i])
	indexed.sort_custom(func(a, b):
		var pa := int(a[0].get("priority", 0))
		var pb := int(b[0].get("priority", 0))
		return pa > pb if pa != pb else a[1] < b[1])
	regions = indexed.map(func(e): return e[0])
	rebuild_index()

## Recarrega data/regions.json (desfaz `set_regions`).
func reload() -> void:
	_load()

# ------------------------------------------------------------------ índice (v7 parte 2)
#
# `region_at` é chamado por spawner/mob a cada spawn e pelo aviso de perigo
# 4×/s — com centenas de regiões no overworld, varrer tudo seria caro. O
# índice separa as regiões por mapa e, dentro do mapa, por "balde" de
# BUCKET×BUCKET células: cada balde guarda só os retângulos que encostam
# nele, já na ordem de prioridade (`rank` = posição em `regions`). Uma
# consulta olha 1 balde (poucos retângulos) + a primeira região "mapa
# inteiro" (sem rects) do mapa. O resultado é idêntico à busca linear antiga.

const BUCKET := 16

## map_id -> {full_rank: int (-1 = nenhuma), buckets: {Vector2i: Array[[rank, Rect2i]]}}
var _index: Dictionary = {}
var _index_src: Array = []        # a Array `regions` indexada (detecta troca)
var _by_id: Dictionary = {}       # id -> região (a 1ª com o id, como antes)
var _index_size: int = -1

## Reconstrói o índice (chame depois de mexer em `regions` à mão; trocar a
## Array inteira ou mudar o tamanho é detectado sozinho).
func rebuild_index() -> void:
	_index = {}
	_by_id = {}
	for rank in regions.size():
		var r: Dictionary = regions[rank]
		if not _by_id.has(String(r["id"])):
			_by_id[String(r["id"])] = r
		var mid := String(r.get("map", ""))
		if not _index.has(mid):
			_index[mid] = {"full_rank": -1, "buckets": {}}
		var mi: Dictionary = _index[mid]
		var rects: Array = r.get("rects", [])
		if rects.is_empty():
			if int(mi["full_rank"]) < 0:
				mi["full_rank"] = rank
			continue
		var buckets: Dictionary = mi["buckets"]
		for rc in rects:
			if not (rc is Array and rc.size() >= 4):
				continue
			var rect := Rect2i(int(rc[0]), int(rc[1]), int(rc[2]), int(rc[3]))
			if rect.size.x <= 0 or rect.size.y <= 0:
				continue
			var b0 := _bucket_of(rect.position)
			var b1 := _bucket_of(rect.end - Vector2i.ONE)
			for by in range(b0.y, b1.y + 1):
				for bx in range(b0.x, b1.x + 1):
					var key := Vector2i(bx, by)
					if not buckets.has(key):
						buckets[key] = []
					# Ranks crescem no laço externo: o balde já fica ordenado.
					(buckets[key] as Array).append([rank, rect])
	_index_src = regions
	_index_size = regions.size()

func _bucket_of(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(float(cell.x) / BUCKET), floori(float(cell.y) / BUCKET))

func _ensure_index() -> void:
	if _index_size != regions.size() or not is_same(_index_src, regions):
		rebuild_index()

# ------------------------------------------------------------------ consulta

## Região do `cell` no mapa `map_id` ({} se nenhuma cobre). Prioridade:
## maior `priority` vence; empate = ordem do arquivo; região sem rects =
## mapa inteiro (compete pela mesma regra).
func region_at(map_id: String, cell: Vector2i) -> Dictionary:
	_ensure_index()
	var mi: Dictionary = _index.get(map_id, {})
	if mi.is_empty():
		return {}
	var best := int(mi["full_rank"])
	var list: Array = (mi["buckets"] as Dictionary).get(_bucket_of(cell), [])
	for e: Array in list:
		var rank: int = e[0]
		if best >= 0 and rank > best:
			break
		if (e[1] as Rect2i).has_point(cell):
			best = rank
			break
	return regions[best] if best >= 0 else {}

## Versão antiga (busca linear) — referência para testes de equivalência.
func region_at_linear(map_id: String, cell: Vector2i) -> Dictionary:
	for r: Dictionary in regions:
		if String(r.get("map", "")) != map_id:
			continue
		var rects: Array = r.get("rects", [])
		if rects.is_empty():
			return r
		for rc in rects:
			if rc is Array and rc.size() >= 4:
				var rect := Rect2i(int(rc[0]), int(rc[1]), int(rc[2]), int(rc[3]))
				if rect.has_point(cell):
					return r
	return {}

func region_at_world(map_id: String, pos: Vector2) -> Dictionary:
	return region_at(map_id, Vector2i(floori(pos.x / TILE), floori(pos.y / TILE)))

## Região de um nó do mapa (spawner/mob): o map_id vem do GameMap ancestral
## (no _ready do mapa novo o WorldManager ainda não trocou current_map_id).
func region_of_node(node: Node2D) -> Dictionary:
	if node == null or not node.is_inside_tree():
		return {}
	return region_at_world(map_id_of(node), node.global_position)

## map_id do GameMap que contém `node` (fallback: WorldManager).
func map_id_of(node: Node) -> String:
	var n := node
	while n != null:
		if n is GameMap:
			return String((n as GameMap).map_id)
		n = n.get_parent()
	return _map_id()

## Região onde o player está agora ({} sem player).
func current_region() -> Dictionary:
	var p := _player()
	if p == null:
		return {}
	return region_at_world(_map_id(), p.global_position)

func get_region(id: String) -> Dictionary:
	_ensure_index()
	return _by_id.get(id, {})

func level_range(region: Dictionary) -> Vector2i:
	var lv: Array = region.get("level", [1, 1])
	var lo := int(lv[0]) if lv.size() > 0 else 1
	var hi := int(lv[1]) if lv.size() > 1 else lo
	return Vector2i(mini(lo, hi), maxi(lo, hi))

func biome(region: Dictionary) -> String:
	return String(region.get("biome", "forest"))

## Bioma usado para lendários: em dungeon, o `loot_biome` declarado.
func loot_biome(region: Dictionary) -> String:
	var b := biome(region)
	if b == "dungeon":
		return String(region.get("loot_biome", "forest"))
	return b

func tier(region: Dictionary) -> int:
	return clampi(int(region.get("loot_tier", 1)), 1, 5)

func is_safe(region: Dictionary) -> bool:
	return bool(region.get("safe", false))

## Level sorteado uniforme na faixa da região. `rng` opcional (testes).
func roll_level(region: Dictionary, rng: RandomNumberGenerator = null) -> int:
	var r := level_range(region)
	return rng.randi_range(r.x, r.y) if rng else randi_range(r.x, r.y)

# ------------------------------------------------------------------ loot por tier

## Multiplicador por matar mob ACIMA do seu level (1.0 se igual/abaixo).
## mult = 1 + min((mob - player) * per_level, max)
func level_bonus_mult(mob_level: int, player_level: int) -> float:
	var cfg: Dictionary = loot_tiers.get("level_bonus", {})
	var diff := maxi(0, mob_level - player_level)
	return 1.0 + minf(diff * float(cfg.get("per_level", 0.05)), float(cfg.get("max", 1.5)))

func _tier_cfg(t: int) -> Dictionary:
	return loot_tiers.get("tiers", {}).get(str(clampi(t, 1, 5)), {})

func _rank_cfg(rank: String) -> Dictionary:
	var ranks: Dictionary = loot_tiers.get("rank", {})
	return ranks.get(rank, ranks.get("normal", {}))

## Loot extra do tier: [{item_id, count}] (ouro como "gold_coin").
## v12: entrada com `"biome"` só entra no sorteio quando `biome_id` (o
## `loot_biome` da região) é o mesmo; sem `biome` (testes antigos) elas ficam
## de fora e a tabela é a de antes.
func roll_tier_loot(t: int, rank: String, mob_level: int, player_level: int, rng: RandomNumberGenerator = null, biome_id: String = "") -> Array:
	var cfg := _tier_cfg(t)
	if cfg.is_empty():
		return []
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var rk := _rank_cfg(rank)
	var mult := level_bonus_mult(mob_level, player_level)
	var lb: Dictionary = loot_tiers.get("level_bonus", {})
	var rare_mult := 1.0 + (mult - 1.0) * float(lb.get("rare_weight_scale", 3.0))
	var out: Array = []
	var g: Array = cfg.get("gold", [0, 0])
	var gold := int(round(rng.randi_range(int(g[0]), int(g[1])) * float(rk.get("gold", 1.0)) * mult))
	if gold > 0:
		_merge(out, "gold_coin", gold)
	var items: Array = cfg.get("items", []).filter(func(e: Dictionary) -> bool:
		return not e.has("biome") or String(e["biome"]) == biome_id)
	var rolls := int(cfg.get("rolls", 1)) + int(rk.get("extra_rolls", 0))
	var chance := minf(0.95, float(cfg.get("item_chance", 0.0)) * mult)
	for i in rolls:
		if items.is_empty() or rng.randf() >= chance:
			continue
		var total := 0.0
		for e: Dictionary in items:
			total += _weight(e, rare_mult)
		var pick := rng.randf() * total
		for e: Dictionary in items:
			pick -= _weight(e, rare_mult)
			if pick <= 0.0:
				var id := String(e.get("item_id", ""))
				if ItemDB.has_item(id) and not ItemDB.is_legendary(id):
					_merge(out, id, int(e.get("count", 1)))
				break
	return out

func _weight(e: Dictionary, rare_mult: float) -> float:
	var w := float(e.get("weight", 1.0))
	return w * rare_mult if bool(e.get("rare", false)) else w

func _merge(out: Array, id: String, count: int) -> void:
	for ex: Dictionary in out:
		if ex["item_id"] == id:
			ex["count"] = int(ex["count"]) + count
			return
	out.append({"item_id": id, "count": count})

## Chance final de lendário (tier × rank × bônus de level).
func legendary_chance(t: int, rank: String, mob_level: int, player_level: int) -> float:
	if rank != "boss":
		return 0.0
	var base := float(_tier_cfg(t).get("legendary_chance", 0.0))
	var lb: Dictionary = loot_tiers.get("level_bonus", {})
	var mult := level_bonus_mult(mob_level, player_level)
	var lmult := 1.0 + (mult - 1.0) * float(lb.get("legendary_scale", 2.0))
	return clampf(base * float(_rank_cfg(rank).get("legendary", 1.0)) * lmult, 0.0, 1.0)

## Sorteia um lendário do bioma da região (excluindo os já obtidos). Não
## marca como obtido — quem entrega o item (Enemy) chama mark_legendary_found.
func roll_legendary(region: Dictionary, rank: String, mob_level: int, player_level: int, rng: RandomNumberGenerator = null) -> String:
	if rank != "boss" or region.is_empty():
		return ""
	var pool := legendary_pool(loot_biome(region))
	if pool.is_empty():
		return ""
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	if rng.randf() >= legendary_chance(tier(region), rank, mob_level, player_level):
		return ""
	return String(pool[rng.randi_range(0, pool.size() - 1)])

## Lendários do bioma ainda não obtidos neste save. [] enquanto o Agente L
## não existir (checagem por has_method).
func legendary_pool(biome_id: String) -> Array:
	var ids: Array = []
	var reg := _registry()
	if ItemDB.has_method("legendaries"):
		ids = ItemDB.call("legendaries", biome_id)
	elif reg and reg.has_method("legendaries"):
		ids = reg.call("legendaries", biome_id)
	var out: Array = []
	for id in ids:
		var sid := String(id)
		if not ItemDB.has_item(sid):
			continue
		if reg and reg.has_method("is_found") and bool(reg.call("is_found", sid)):
			continue
		out.append(sid)
	return out

func mark_legendary_found(id: String) -> void:
	var reg := _registry()
	if reg and reg.has_method("mark_found"):
		reg.call("mark_found", id)

func _registry() -> Node:
	return get_node_or_null("/root/LegendaryRegistry")

# ------------------------------------------------------------------ aviso de perigo

func _process(delta: float) -> void:
	_clock += delta
	_poll_t -= delta
	if _poll_t > 0.0:
		return
	_poll_t = POLL_INTERVAL
	var p := _player()
	if p == null:
		_current_id = ""
		return
	var r := region_at_world(_map_id(), p.global_position)
	var rid := String(r.get("id", ""))
	if rid == _current_id:
		return
	_current_id = rid
	if r.is_empty():
		hide_warning()
		return
	region_entered.emit(r)
	# v9 (Agente P): o aviso da região anterior não fica na tela depois de
	# entrar numa cidade (região safe) ou numa região que não avisa.
	if not check_danger(r, _player_level(p)):
		hide_warning()

## Avisa se a região é perigosa para `player_level`. true = avisou.
func check_danger(r: Dictionary, player_level: int) -> bool:
	if r.is_empty() or is_safe(r):
		return false
	var lr := level_range(r)
	if lr.x - player_level < DANGER_LEVEL_GAP:
		return false
	var rid := String(r.get("id", ""))
	if _last_warn.has(rid) and _clock - float(_last_warn[rid]) < WARNING_COOLDOWN:
		return false
	_last_warn[rid] = _clock
	danger_warning.emit(r, player_level)
	_show_warning("Região perigosa: %s (Nv %d–%d)" % [String(r.get("name", rid)), lr.x, lr.y])
	return true

## Some com o aviso (fade curto). Chamado ao entrar em região sem perigo.
func hide_warning() -> void:
	if _label == null or _label.modulate.a <= 0.0:
		return
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_label, "modulate:a", 0.0, WARNING_HIDE_TIME)

## Aviso na tela agora (alfa > 0)?
func is_warning_visible() -> bool:
	return _label != null and _label.modulate.a > 0.01

## Texto do último aviso (testes/UI).
func warning_text() -> String:
	return _label.text if _label else ""

func _build_warning_label() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 60
	add_child(_layer)
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_label.offset_top = 96.0
	_label.offset_bottom = 132.0
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 22)
	_label.add_theme_color_override("font_color", DANGER_COLOR)
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_label.add_theme_constant_override("outline_size", 6)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.modulate.a = 0.0
	_layer.add_child(_label)

func _show_warning(text: String) -> void:
	_label.text = text
	if _tween:
		_tween.kill()
	_label.modulate.a = 1.0
	_tween = create_tween()
	_tween.tween_interval(WARNING_SHOW_TIME)
	_tween.tween_property(_label, "modulate:a", 0.0, 0.6)

func _player() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D if is_inside_tree() else null

func _player_level(p: Node) -> int:
	var st := p.get_node_or_null("Stats")
	return int(st.get("level")) if st else 1

func _map_id() -> String:
	var wm := get_node_or_null("/root/WorldManager")
	return String(wm.get("current_map_id")) if wm else ""
