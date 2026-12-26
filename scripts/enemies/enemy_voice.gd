extends RefCounted
## Chamados de combate, com pausa individual e entre inimigos próximos.
## Não usa o RNG de combate/loot. GameAudio.at varia o tom de cada emissão.
enum Cue { ALERT, ATTACK, DEATH }

static var _next_group_ms := {false: 0, true: 0}
static var _next_family_ms := {}
var _next_call_ms := 0
var _family: String
var _pitch := 1.0
var _boss: bool

static func family(id: String) -> String:
	match id:
		"rat": return "rat"
		"bat", "ember_bat": return "bat"
		"spider", "sand_spider", "frost_spider": return "spider"
		"giant_scorpion", "rainha_escorpia": return "scorpion"
		"slime", "ice_slime", "lava_slime": return "slime"
		"wolf", "snow_wolf", "plains_wolf", "jackal", "hellhound": return "wolf"
		"wild_boar": return "boar"
		"skeleton", "skeleton_warrior", "sand_skeleton", "frost_skeleton", "ash_skeleton", "bispo_ossudo": return "bones"
		"troll", "cave_troll", "ash_troll", "ice_troll", "yeti": return "giant"
		"orc", "orc_shaman", "desert_orc": return "orc"
		"goblin", "goblin_archer", "plains_goblin": return "goblin"
		"bandit", "tribal_warrior", "tribal_shaman", "nomad_raider", "capataz_pedra_negra", "barao_corvo": return "raider"
		"blighted_treant", "raiz_mae": return "tree"
		"mummy", "capitao_afogado", "rei_sem_nome": return "mummy"
		"frost_wraith", "necromancer", "arquilich_gelido": return "wraith"
		"void_horror", "arauto_cinzas", "coracao_estrela": return "void"
		"wyrm_branco": return "dragon"
		"magma_golem": return "rock"
	return ""

func _init(id: String, boss: bool) -> void:
	_family = family(id)
	_boss = boss
	if _boss:
		_pitch = .76
	match id:
		"jackal", "ice_slime", "frost_skeleton", "goblin_archer": _pitch = 1.18
		"hellhound", "ash_troll", "lava_slime", "ash_skeleton": _pitch = .77
		"snow_wolf", "yeti", "frost_spider", "orc_shaman": _pitch = .91

func melee_sound() -> String:
	match _family:
		"giant", "dragon", "rock", "tree": return "heavy"
		"bones", "orc", "goblin", "raider": return "swing"
	return "fist"

func play(pos: Vector2, cue: Cue) -> void:
	if not GameAudio.playback_enabled or _family.is_empty():
		return
	var now := Time.get_ticks_msec()
	var dying := cue == Cue.DEATH
	if not dying and now < _next_call_ms:
		return
	# Abates em área podem produzir várias quedas no mesmo quadro.
	var key := _family + ("_down" if dying else "")
	if not _boss and (now < _next_group_ms[dying] or now < int(_next_family_ms.get(key, 0))):
		return
	var player := GameAudio.get_tree().get_first_node_in_group("player") as Node2D
	if not player or pos.distance_squared_to(player.global_position) > 500*500:
		return
	_next_group_ms[dying] = now + (145 if dying else 285)
	_next_family_ms[key] = now + (400 if dying else 1320)
	_next_call_ms = now + (2850 if _boss else 3700)
	var gain := -4.5 if cue == Cue.ATTACK else -1.0
	if cue == Cue.ALERT and _family == "wolf":
		key = "howl"
		gain = -4.0
	GameAudio.at("enemy/" + key, pos, gain, _pitch * (1.12 if cue == Cue.ATTACK else 1.0))
