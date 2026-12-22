extends SceneTree
## Checagem headless da rodada v7 / parte 3 (Agente N1): os 6 mobs novos de
## floresta, planícies e tribos (tribal_warrior, tribal_shaman,
## blighted_treant, bandit, wild_boar, nomad_raider). Para cada um:
##  - dados: mobs.json (level base, ranged no xamã), appearance.json
##    (`native`, sheet pl_mob_<id>), material novo no items.json com ícone;
##  - nasce por um EnemySpawner (`mob_id`, `fixed_level`) na caverna;
##  - Visual native 1:1 com a sheet certa: walk/ataque/death nas 4 direções
##    (morte pode ter só o sul), animações tocam e voltam ao walk;
##  - placa de nome com o level real, logo acima do topo da arte;
##  - ataca o player (corpo a corpo pelo tile vizinho; o xamã dispara um
##    Projectile hostil que acerta);
##  - morre (animação de morte) e vira cadáver 1:1 com o loot fixo
##    (material do bioma + ouro).
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_mobs_v7_n1.gd -- --save-path=<tmp>/
##
## Recusa rodar no save padrão. Sai com código 1 se algo falhar.

## id -> [nome, level base, material, ataque ("slash" | "spellcast")]
const MOBS := {
	"tribal_warrior": ["Guerreiro Presa-Rubra", 15, "red_fang", "slash"],
	"tribal_shaman": ["Xamã Presa-Rubra", 16, "ritual_bone", "spellcast"],
	"blighted_treant": ["Árvore Apodrecida", 18, "rotten_bark", "slash"],
	"bandit": ["Bandoleiro", 20, "stolen_pouch", "slash"],
	"wild_boar": ["Javali Selvagem", 14, "boar_tusk", "slash"],
	"nomad_raider": ["Saqueador das Dunas", 42, "desert_silk", "slash"],
}
const DIRS := [Vector2.UP, Vector2.LEFT, Vector2.DOWN, Vector2.RIGHT]

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node
## Quem bateu no player (fonte do `Stats.damaged`).
var _hit_by: Array = []

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 200000:
		printerr("check_mobs_v7_n1: tempo esgotado")
		quit(1)
	if not _started:
		_started = true
		_run.call_deferred()
	return false

func _g(n: String) -> Node:
	return root.get_node("/root/" + n)

func _check(cond: bool, msg: String) -> void:
	if cond:
		_oks += 1
	else:
		_fails.append(msg)
		printerr("FALHOU: ", msg)

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _wait_s(t: float) -> void:
	await create_timer(t, true).timeout

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_mobs_v7_n1: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	_check_data()
	await _new_game("knight")
	_g("WorldManager").load_map_now("cave")
	await _wait(6)
	_unpause()
	_clear_enemies()
	await _wait(3)
	var p := _player()
	(p.get_node("Stats") as Node).damaged.connect(func(_a: int, src: Node) -> void: _hit_by.append(src))
	for id: String in MOBS:
		await _check_mob(id)
	if is_instance_valid(_main):
		_main.queue_free()
	await _wait(3)
	print("check_mobs_v7_n1: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

# ---------------------------------------------------------------- dados

func _check_data() -> void:
	var mobs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/mobs.json"))
	var items: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))
	var app: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/appearance.json"))
	var lookup: Script = load("res://scripts/globals/sprite_lookup.gd")
	for id: String in MOBS:
		var spec: Array = MOBS[id]
		var m: Dictionary = mobs.get(id, {})
		_check(not m.is_empty(), "%s em mobs.json" % id)
		if m.is_empty():
			continue
		_check(String(m.get("name", "")) == spec[0], "%s: nome %s" % [id, m.get("name")])
		_check(int(m.get("level", 0)) == spec[1], "%s: level base %s (esperado %d)" % [id, m.get("level"), spec[1]])
		_check(m.has("ranged") == (spec[3] == "spellcast"), "%s: ranged só no conjurador" % id)
		var a: Dictionary = (app["mobs"] as Dictionary).get(id, {})
		_check(bool(a.get("native", false)) and a.get("layers", []) == ["pl_mob_" + id], "%s: appearance native pl_mob_%s" % [id, id])
		_check(FileAccess.file_exists("res://assets/chars/pl_mob_%s.json" % id), "%s: manifesto da sheet" % id)
		var mat := String(spec[2])
		_check(items.has(mat) and String(items[mat].get("type", "")) == "misc", "%s: material %s no items.json" % [id, mat])
		var tex: Texture2D = lookup.for_item(mat)
		_check(tex != null and tex.get_size() == Vector2(32, 32), "%s: ícone 32×32 de %s" % [id, mat])
		var has_mat := false
		var has_gold := false
		for l: Dictionary in m.get("loot", []):
			if String(l["item_id"]) == mat and not l.has("chance"):
				has_mat = true
			if String(l["item_id"]) == "gold_coin" and not l.has("chance"):
				has_gold = true
		_check(has_mat and has_gold, "%s: loot fixo com %s e ouro" % [id, mat])

# ---------------------------------------------------------------- jogo

func _new_game(cls: String) -> void:
	_g("SaveSystem").delete_save()
	_g("GameState").player_class = ""
	paused = false
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	await _wait(4)
	for c in _main.get_children():
		if c.has_signal("class_chosen"):
			c._on_chosen(cls)
	await _wait(3)

func _player() -> Node2D:
	return get_first_node_in_group("player") as Node2D

func _hud() -> Node:
	return _main.get_node("HUD")

func _unpause() -> void:
	var lu: Node = _main.get_node_or_null("PerkLevelUpPanel")
	if lu:
		lu._pending = false
		lu.close()
	paused = false

## Tira os mobs da caverna (os spawners só renascem depois de 90 s+).
func _clear_enemies() -> void:
	for e in get_nodes_in_group("enemy"):
		_g("Grid").release_all(e)
		e.queue_free()
	for c in get_nodes_in_group("corpse"):
		c.queue_free()

## Célula andável a `dist` tiles do player com linha de visão.
func _spot(dist: int) -> Vector2i:
	var grid: Node = _g("Grid")
	var pc: Vector2i = grid.cell_of(_player())
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		var c: Vector2i = pc + d * dist
		if grid.is_walkable(c) and not grid.is_occupied(c) and grid.has_line_of_sight(pc, c):
			return c
	return pc + Vector2i(dist, 0)

func _check_mob(id: String) -> void:
	print("=== ", id)
	var spec: Array = MOBS[id]
	# Matar o mob anterior dá XP; subir de nível abre o painel de talento,
	# que pausa o jogo.
	_unpause()
	var p := _player()
	var pstats: Node = p.get_node("Stats")
	pstats.heal(pstats.max_hp)
	var map: Node2D = _g("WorldManager").get_current_map()
	var ranged: bool = spec[3] == "spellcast"
	# Spawner com mob_id (nível fixo = base + 2, para conferir a escala).
	# (A caverna é mapa pequeno: spawner sempre ativo, sem dormência.)
	var sp_script: Script = load("res://scripts/world/enemy_spawner.gd")
	var sp: Node2D = sp_script.new()
	sp.mob_id = id
	sp.fixed_level = int(spec[1]) + 2
	sp.respawn_delay = 9999.0
	sp.leash_range = 0.0
	sp.position = map.to_local(_g("Grid").cell_to_world(_spot(5 if ranged else 2)))
	map.add_child(sp)
	await _wait(4)
	var mob: Node2D = sp.get_current()
	_check(mob != null and mob.is_inside_tree(), "%s: EnemySpawner criou o mob" % id)
	if mob == null:
		sp.queue_free()
		return
	_check(String(mob.enemy_id) == id and int(mob.level) == int(spec[1]) + 2, "%s: id/level do mob (%s nv %d)" % [id, mob.enemy_id, mob.level])
	var exp: Dictionary = mob.get_script().stats_at_level(id, int(spec[1]) + 2)
	_check(int(mob.get_node("Stats").max_hp) == int(exp["hp"]), "%s: HP escalado %d (esperado %d)" % [id, mob.get_node("Stats").max_hp, exp["hp"]])
	# --- Visual native
	var v: Node = mob.get_node("Visual")
	_check(v.native and v._has_lpc, "%s: Visual native com sheet" % id)
	var parts := []
	for l: Dictionary in v._layers:
		parts.append(l["part"])
		_check((l["sprite"] as Sprite2D).scale == Vector2.ONE, "%s: camada 1:1" % id)
	_check(parts == ["pl_mob_" + id], "%s: camadas %s" % [id, parts])
	_check((v._rig as Node2D).scale == Vector2.ONE, "%s: rig 1:1" % id)
	var man: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/chars/pl_mob_%s.json" % id))
	var anims: Dictionary = man["layers"][0]["anims"]
	for a in ["walk", spec[3], "hurt"]:
		_check(anims.has(a), "%s: sheet tem %s" % [id, a])
		if anims.has(a):
			_check(int(anims[a][3]) >= 4, "%s: %s com %d quadros" % [id, a, anims[a][3]])
			if a != "hurt":
				_check(int(anims[a][4]) == 4, "%s: %s nas 4 direções" % [id, a])
	var fs := int(anims["walk"][2])
	var art := 0
	var img := (load("res://assets/chars/pl_mob_%s.png" % id) as Texture2D).get_image()
	for row in 4:
		var r := img.get_region(Rect2i(0, row * fs, fs, fs)).get_used_rect()
		art = maxi(art, maxi(r.size.x, r.size.y))
	print("  quadro %d px, arte ~%d px" % [fs, art])
	_check(art >= 20 and art <= 56, "%s: arte de %d px (porte 32–48)" % [id, art])
	# Walk: anda e troca quadros (sem ler a velocidade do corpo).
	var auto: bool = v.auto_motion
	v.auto_motion = false
	v.set_motion(Vector2.RIGHT * 60.0)
	var seen := {}
	for k in 12:
		v._process(0.06)
		seen[v._frame] = true
	_check(v._anim == "walk" and seen.size() >= 3, "%s: walk anima (%d quadros vistos)" % [id, seen.size()])
	v.set_motion(Vector2.ZERO)
	v._process(0.05)
	v.auto_motion = auto
	# Ataque nas 4 direções.
	for d: Vector2 in DIRS:
		if ranged:
			v.play_shoot(d)
		else:
			v.play_attack(d)
		_check(v._action == spec[3], "%s: ataque toca %s (%s) para %s" % [id, spec[3], v._action, d])
		var f0: int = v._frame
		for k in 30:
			v._process(0.05)
		_check(v._action == "" and v._anim == "walk", "%s: ataque %s volta ao walk" % [id, d])
		_check(f0 == 0, "%s: ataque começa no quadro 0" % id)
	# --- placa de nome com level
	var nameplates: Node = _hud().nameplates
	var plate: Node = nameplates.attach(mob)
	plate._update_head_offset()
	_check(int(plate.level) == int(mob.level), "%s: placa nv %d (mob nv %d)" % [id, plate.level, mob.level])
	var vt: float = v.visual_top()
	_check(not is_nan(vt) and -vt > 6.0 and -vt <= 48.0, "%s: topo da arte %.0f px (≤ 1,5 tile)" % [id, -vt])
	_check(plate._head_offset >= -vt and plate._head_offset <= -vt + 8.0, "%s: placa em %.0f px, topo %.0f" % [id, plate._head_offset, -vt])
	# --- ataca o player
	_hit_by.clear()
	var projectile_seen := false
	var t := 0.0
	while t < 8.0:
		await physics_frame
		t += 1.0 / 60.0
		pstats.heal(pstats.max_hp)
		if ranged and not projectile_seen:
			for c in map.get_children():
				if c is Area2D and c.get("hostile") == true and c.get("source") == mob:
					projectile_seen = true
		if _hit_by.has(mob):
			break
	_check(_hit_by.has(mob), "%s: atacou o player (%.1f s)" % [id, t])
	if ranged:
		_check(projectile_seen, "%s: disparou projétil hostil" % id)
	print("  atacou o player em %.1f s" % t)
	# --- morre, cadáver e loot
	var pos := mob.global_position
	var died := [false]
	mob.get_node("Stats").died.connect(func() -> void: died[0] = true)
	mob.get_node("Stats").take_damage(9999999, p)
	await _wait(2)
	_check(died[0] and v._dead and v._anim == "hurt", "%s: toca a morte (%s)" % [id, v._anim])
	await _wait_s(2.6)
	var corpse: Node2D = null
	for c: Node2D in get_nodes_in_group("corpse"):
		if c.mob_id == id and c.global_position.distance_to(pos) < 40.0:
			corpse = c
	_check(corpse != null, "%s: virou cadáver" % id)
	if corpse:
		var s: Sprite2D = corpse.get_node("Sprite")
		_check(s.visible and s.texture != null and s.scale == Vector2.ONE and is_zero_approx(s.rotation), "%s: cadáver 1:1 com textura" % id)
		if s.texture:
			var used := s.texture.get_image().get_used_rect()
			_check(used.size.x > 4 and used.size.y > 4, "%s: cadáver não transparente (%s)" % [id, used])
			var top := s.position.y - s.texture.get_size().y / 2.0 + used.position.y
			_check(top + used.size.y <= 24.0 and top >= -48.0, "%s: cadáver no tile (y %.0f..%.0f)" % [id, top, top + used.size.y])
		var ids := []
		for l: Dictionary in corpse.loot:
			ids.append(l["item_id"])
		_check(ids.has(spec[2]) and ids.has("gold_coin"), "%s: loot do cadáver %s" % [id, ids])
		var inv: Node = p.get_node("Inventory")
		var had: int = inv.count_item(spec[2]) if inv.has_method("count_item") else -1
		corpse.take_all(inv)
		if had >= 0:
			_check(inv.count_item(spec[2]) > had, "%s: saqueou %s" % [id, spec[2]])
		corpse.queue_free()
	sp.queue_free()
	await _wait(2)
