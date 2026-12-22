extends SceneTree
## Simulação de balanceamento dos mobs por bioma (v7 parte 3, QA). Não é
## checagem de regressão: imprime a tabela de cada pool de `biome_mobs`
## (data/world_layout.json) no level típico da faixa (meio da faixa) contra
## um cavaleiro e um mago do MESMO level, com equipamento típico da faixa,
## usando as funções do jogo (Enemy.stats_at_level, Stats.mitigate /
## compute_damage, PlayerClassDB). Termina com o cataclismo contra um player
## abaixo da faixa e com alguns limites de sanidade (sai 1 se falharem).
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/sim_balance_v7.gd -- --save-path=<tmp>/
##
## Modelo (1 contra 1, sem poções/cura, sem crítico):
##  - golpe do mob no player = Stats.mitigate(dano do mob no level) com a
##    defesa do equipamento típico; golpes_p = HP do player / golpe;
##    t_morte = golpes_p × cooldown do mob.
##  - cavaleiro: (melee_damage da classe + ataque da arma) × skill, 1 golpe
##    a cada 0,6 s; mago: fire_bolt (32 + magic_power) × skill a cada 1,0 s.
##    Defesa do mob = Stats.mitigate do lado do mob.
##  - skill estimado: integrando level a level os abates necessários (XP do
##    level / XP médio dos mobs da faixa) × golpes por abate / 10.
##  - margem = t_morte / t_matar (>1: o player vence sem curar).

const KNIGHT_CD := 0.6
const MAGE_SPELL := "fire_bolt"
## Equipamento típico por level mínimo: [level, ataque/magic_power, defesa].
const GEAR := {
	"knight": [[1, 3, 6], [10, 7, 14], [25, 12, 18], [45, 16, 22], [70, 22, 28]],
	"mage": [[1, 4, 1], [10, 14, 3], [25, 17, 3], [45, 25, 6], [70, 34, 10]],
}
const ELITE_MIN_MARGIN := 0.5

var _started := false
var _frames := 0
var _E: Script
var _stats_script: Script
var _classes: Node
var _layout: Dictionary
var _skill := {"knight": [], "mage": []}
var _fails: Array[String] = []

func _process(_delta: float) -> bool:
	_frames += 1
	if not _started:
		_started = true
		_run.call_deferred()
	return false

func _g(n: String) -> Node:
	return root.get_node("/root/" + n)

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("sim_balance_v7: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	_E = load("res://scripts/enemies/enemy.gd")
	_stats_script = load("res://scripts/combat/stats.gd")
	_classes = _g("PlayerClassDB")
	_layout = JSON.parse_string(FileAccess.get_file_as_string("res://data/world_layout.json"))
	_estimate_skill("knight")
	_estimate_skill("mage")
	var line := "skill estimado (cav/mago):"
	for lv in [10, 20, 35, 50, 70, 85, 100]:
		line += " nv%d %d/%d" % [lv, _skill["knight"][lv], _skill["mage"][lv]]
	print(line)
	print("| pool | nv | mob | rank | HP | dano/cd | cav: HP, golpe, golpes_p, t_morte s, t_matar s, margem | mago: HP, golpe, golpes_p, t_morte s, t_matar s, margem |")
	for pool: String in _layout["biome_mobs"]:
		var lv := _pool_level(pool)
		for e: Dictionary in _layout["biome_mobs"][pool]:
			var id := String(e["mob_id"])
			var k := _duel(id, lv, "knight", lv)
			var m := _duel(id, lv, "mage", lv)
			var s: Dictionary = _E.stats_at_level(id, lv)
			var rank := String(_g("MobDB").get_mob(id).get("rank", "normal"))
			print("| %s | %d | %s | %s | %d | %d/%.1f | %d, %d, %.1f, %.1f, %.1f, %.2f | %d, %d, %.1f, %.1f, %.1f, %.2f |" % [
				pool, lv, id, rank, s["hp"], s["damage"], float(_g("MobDB").get_mob(id).get("attack_cooldown", 1.4)),
				k["php"], k["hit"], k["hits_p"], k["t_die"], k["t_kill"], k["margin"],
				m["php"], m["hit"], m["hits_p"], m["t_die"], m["t_kill"], m["margin"]])
			# Sanidade: luta do mesmo level não pode ser impossível para o cavaleiro.
			var floor_m := ELITE_MIN_MARGIN if rank == "elite" else 1.0
			if float(k["margin"]) < floor_m:
				_fails.append("%s nv %d: margem do cavaleiro %.2f < %.2f" % [id, lv, k["margin"], floor_m])
	# Cataclismo contra quem está abaixo (nv 55 e 65) — deve ser proibitivo.
	print("--- cataclismo contra player abaixo da faixa ---")
	for pool in ["cataclysm_pass", "cataclysm_rim", "cataclysm_core"]:
		var lv := _pool_level(pool)
		for plv in [55, 65]:
			var worst := 99.0
			var avg := 0.0
			var n := 0
			var t2 := 0.0
			for e: Dictionary in _layout["biome_mobs"][pool]:
				var k := _duel(String(e["mob_id"]), lv, "knight", plv)
				worst = minf(worst, k["margin"])
				avg += float(k["margin"])
				t2 += float(k["t_die"]) / 2.0
				n += 1
			avg /= maxf(1.0, n)
			t2 /= maxf(1.0, n)
			print("%s nv %d vs cavaleiro nv %d: margem média %.2f, pior %.2f, morre em ~%.1f s contra 2 mobs" % [pool, lv, plv, avg, worst, t2])
			# Proibitivo abaixo da faixa: no coração ninguém nv 55 vence na
			# média; na borda há mob que vence o nv 55. A passagem (70–76) é a
			# entrada e só é dura em grupo.
			if plv == 55 and pool == "cataclysm_core" and avg >= 1.0:
				_fails.append("%s: cavaleiro nv 55 vence na média (%.2f)" % [pool, avg])
			if plv == 55 and pool == "cataclysm_rim" and worst >= 1.0:
				_fails.append("%s: cavaleiro nv 55 vence todos (pior %.2f)" % [pool, worst])
	for f in _fails:
		printerr("FALHOU: ", f)
	print("sim_balance_v7: %d alerta(s)" % _fails.size())
	quit(1 if not _fails.is_empty() else 0)

## Level típico do pool = meio da faixa (bioma/faixa ou acampamento/ruína).
func _pool_level(pool: String) -> int:
	var r := _pool_range(pool)
	return int(round((r.x + r.y) / 2.0))

func _pool_range(pool: String) -> Vector2i:
	if pool.ends_with("_tribe"):
		for cp: Dictionary in _layout["camps"]:
			if String(cp.get("mob_pool", "")) == pool:
				return Vector2i(int(cp["level"][0]), int(cp["level"][1]))
	if pool == "snow_ruin":
		return Vector2i(58, 68)
	var b := pool.get_slice("_", 0)
	var band := pool.get_slice("_", 1)
	var lv: Array = _layout["biomes"][b]["bands"][band]["level"]
	return Vector2i(int(lv[0]), int(lv[1]))

func _gear(cls: String, lv: int) -> Array:
	var out: Array = GEAR[cls][0]
	for g: Array in GEAR[cls]:
		if lv >= int(g[0]):
			out = g
	return out

func _player(cls: String, lv: int) -> Node:
	var st: Node = _stats_script.new()
	var def: Dictionary = _classes.get_class_def(cls)
	st.level = lv
	st.apply_class_stats(def["stats"], def.get("stats_per_level", {}))
	st.defense = int(_gear(cls, lv)[2])
	var arr: Array = _skill[cls]
	var sk: int = int(arr[lv]) if lv < arr.size() else 0
	if cls == "knight":
		st.melee_skill = sk
	else:
		st.magic_skill = sk
	return st

## Dano por golpe do player (antes da defesa do mob) e intervalo.
func _player_hit(cls: String, lv: int, st: Node) -> Array:
	var atk := int(_gear(cls, lv)[1])
	if cls == "knight":
		var base := int(_classes.get_class_def(cls).get("melee_damage", 16)) + atk
		return [st.compute_damage(base, "melee", false), KNIGHT_CD]
	var sp: Dictionary = _g("SpellDB").get_spell(MAGE_SPELL)
	return [st.compute_damage(int(sp.get("damage", 32)) + atk, "magic", false), float(sp.get("cooldown", 1.0))]

func _duel(mob_id: String, mlv: int, cls: String, plv: int) -> Dictionary:
	var s: Dictionary = _E.stats_at_level(mob_id, mlv)
	var mob: Dictionary = _g("MobDB").get_mob(mob_id)
	var p := _player(cls, plv)
	var hit := int(p.mitigate(int(s["damage"])))
	var hits_p := float(p.max_hp) / float(hit)
	var t_die := ceilf(hits_p) * float(mob.get("attack_cooldown", 1.4))
	var ph: Array = _player_hit(cls, plv, p)
	var mst: Node = _stats_script.new()
	mst.defense = int(s["defense"])
	var dealt := int(mst.mitigate(int(ph[0])))
	var t_kill := ceilf(float(s["hp"]) / float(dealt)) * float(ph[1])
	var out := {"php": p.max_hp, "hit": hit, "hits_p": hits_p, "t_die": t_die, "t_kill": t_kill, "margin": t_die / maxf(0.01, t_kill)}
	p.free()
	mst.free()
	return out

## Skill por level: abates para subir cada level × golpes por abate / 10,
## contra o mob médio dos pools cuja faixa contém o level.
func _estimate_skill(cls: String) -> void:
	var sk := 0.0
	var arr: Array = [0]
	for lv in range(1, 101):
		var xp := 0.0
		var hp := 0.0
		var def := 0.0
		var n := 0
		for pool: String in _layout["biome_mobs"]:
			var r := _pool_range(pool)
			if lv < r.x or lv > r.y:
				continue
			for e: Dictionary in _layout["biome_mobs"][pool]:
				var s: Dictionary = _E.stats_at_level(String(e["mob_id"]), lv)
				var w := float(e["weight"])
				xp += float(s["xp"]) * w
				hp += float(s["hp"]) * w
				def += float(s["defense"]) * w
				n += int(w)
		arr.append(int(sk))
		if n == 0:
			continue
		xp /= n
		hp /= n
		def /= n
		var p := _player(cls, lv)
		if cls == "knight":
			p.melee_skill = int(sk)
		else:
			p.magic_skill = int(sk)
		var ph: Array = _player_hit(cls, lv, p)
		p.free()
		var dealt := maxf(1.0, float(ph[0]) - floor(def * 0.5))
		var kills := 100.0 * lv / maxf(1.0, xp)
		sk += kills * ceilf(hp / dealt) / 10.0
		_skill[cls] = arr
	_skill[cls] = arr
