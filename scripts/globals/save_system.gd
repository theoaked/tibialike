extends Node
## Save/load em JSON. Orquestra: pede serialize() ao player e ao QuestLog,
## junta com flags do GameState e o estado do mundo (WorldManager: map_id,
## baús abertos, chefes derrotados) e escreve em `save_path` (padrão
## `user://save_slot_1.json`). No load faz o caminho inverso.
##
## No Windows, `user://` é `%APPDATA%\Godot\app_userdata\TibiaLikeRPG\`.
##
## SAVE ALTERNATIVO (testes, QA, partidas descartáveis): o arquivo pode ser
## trocado sem mexer no save do jogador, nesta ordem de prioridade:
##   1. argumento de usuário na linha de comando (depois do `--`):
##        Godot --path . -- --save-path=C:/temp/qa/save.json
##        Godot --path . --headless --script res://x.gd -- --save-path=C:/temp/qa/
##   2. variável de ambiente `TIBIA_SAVE_PATH` (mesmo formato).
##   3. padrão `user://save_slot_1.json`.
## O valor pode ser um arquivo (`.json`) ou um diretório (termina em `/` ou
## `\`, ou já existe como pasta) — nesse caso usa `save_slot_1.json` dentro
## dele. Aceita caminho absoluto, `user://...` ou relativo (vira relativo a
## `user://`, nunca grava dentro do projeto). A pasta é criada no primeiro
## save. `is_default_path()` diz se é o padrão (as suítes de teste se recusam
## a rodar nesse caso). Sem argumento nem variável, nada muda.

const SAVE_PATH := "user://save_slot_1.json"
const SAVE_FILE_NAME := "save_slot_1.json"
const SLOT_COUNT := 3
# Zero até o primeiro salvamento de uma partida nova.
var active_slot := 0
## Versões: 1 = até a v5; 2 = v6, com `appearance` (criador de personagem);
## 3 = v7 parte 2, mapa `overworld` no lugar de `town`; 4 = v9, personagem
## sem classe (skills em `player.stats.skills`/`skill_points`).
## 5 = v14, árvores de talentos refeitas (2 pontos por nível, ativas até
## rank 5): save ≤ 4 tem os talentos devolvidos (ver `_migrate_v5`).
## Save mais antigo carrega normalmente (sem `appearance` = aparência padrão;
## `town` vira `overworld`; classe vira skills — ver migrate()).
const SAVE_VERSION := 5
## v14: aviso mostrado ao carregar um save com as árvores antigas.
const TALENTS_RESET_NOTICE := "As árvores de talentos foram refeitas: seus pontos foram devolvidos."
## Avisos do último load (migração), mostrados como toast; checagens leem.
var last_load_notices: Array[String] = []
## v9: classe antiga (save ≤ 3) → distribuição equivalente de skills (10
## pontos, = o perfil do arquétipo de mesmo nome em data/archetypes.json).
## Classe vazia/desconhecida usa a do knight.
const LEGACY_CLASS_SKILLS := {
	"knight": {"blades": 3, "defense": 5, "heavy": 2},
	"mage": {"elemental": 5, "holy": 4, "defense": 1},
	"paladin": {"archery": 4, "holy": 3, "defense": 3},
}
const CMDLINE_ARG := "--save-path="
const ENV_VAR := "TIBIA_SAVE_PATH"

## Arquivo efetivamente usado (ver cabeçalho). Resolvido no _init.
var save_path: String = SAVE_PATH

func _init() -> void:
	save_path = resolve_save_path(OS.get_cmdline_user_args(), OS.get_environment(ENV_VAR))
	if not is_default_path():
		print("SaveSystem: usando save alternativo em ", save_path)

## Calcula o arquivo de save a partir dos argumentos de usuário e do valor da
## variável de ambiente (vazio = não definida). Sem efeitos colaterais.
static func resolve_save_path(user_args: PackedStringArray, env_value: String) -> String:
	var raw := ""
	for arg in user_args:
		if arg.begins_with(CMDLINE_ARG):
			raw = arg.substr(CMDLINE_ARG.length()).strip_edges()
	if raw.is_empty():
		raw = env_value.strip_edges()
	if raw.is_empty():
		return SAVE_PATH
	raw = raw.replace("\\", "/")
	# Relativo vira relativo ao user:// (nunca grava dentro do projeto).
	if raw.is_relative_path() and not raw.contains("://"):
		raw = "user://" + raw
	if raw.ends_with("/") or DirAccess.dir_exists_absolute(raw):
		raw = raw.trim_suffix("/") + "/" + SAVE_FILE_NAME
	return raw

func is_default_path() -> bool:
	return save_path == SAVE_PATH

func slot_path(slot: int) -> String:
	if slot < 1 or slot > SLOT_COUNT:
		return ""
	if slot == 1:
		return save_path
	# Um --save-path personalizado também isola os espaços adicionais.
	var base := save_path.get_basename().trim_suffix("_slot_1")
	return "%s_slot_%d.json" % [base, slot]

func has_save(slot := 1) -> bool:
	return FileAccess.file_exists(slot_path(slot))

func read_slot(slot: int) -> Dictionary:
	var file := FileAccess.open(slot_path(slot), FileAccess.READ)
	if not file:
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		return {}
	var data: Variant = json.data
	if not data is Dictionary or not data.get("player") is Dictionary:
		return {}
	var player: Dictionary = data.player
	if not player.get("stats") is Dictionary or not player.get("position", []) is Array:
		return {}
	for key in ["inventory", "equipment", "perks", "spells"]:
		if not player.get(key, {}) is Dictionary:
			return {}
	for key in ["world", "quests", "flags"]:
		if not data.get(key, {}) is Dictionary:
			return {}
	return data

func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

func save_game(slot := 1) -> bool:
	var path := slot_path(slot)
	if path.is_empty():
		return false
	var player := _get_player()
	if player == null:
		push_error("SaveSystem.save_game: player não encontrado.")
		return false
	var world := WorldManager.get_current_map()
	var data := {
		"version": SAVE_VERSION,
		"saved_at": Time.get_datetime_string_from_system(false, true),
		"map_name": world.display_name if world else WorldManager.current_map_id,
		"class": GameState.player_class,
		# Cores de pele/cabelo/roupa (ids de data/character_options.json).
		"appearance": GameState.appearance.duplicate(),
		"player": player.serialize(),
		"quests": QuestLog.serialize(),
		"flags": GameState.quest_flags.duplicate(true),
		# Mapa atual + baús abertos + chefes derrotados (WorldManager).
		"world": WorldManager.serialize(),
		# v7: lendários já encontrados (únicos por save).
		"legendaries": LegendaryRegistry.serialize(),
		# v7 parte 2: névoa do mapa-múndi (áreas visitadas).
		"map_fog": MapFog.serialize(),
	}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path).get_base_dir())
	# Só substitui a partida anterior depois de escrever o arquivo inteiro.
	var temp := path + ".tmp"
	var f := FileAccess.open(temp, FileAccess.WRITE)
	if f == null:
		return false
	var written := f.store_string(JSON.stringify(data, "\t"))
	f.flush()
	var ok := written and f.get_error() == OK
	f.close()
	if not ok or DirAccess.rename_absolute(temp, path) != OK:
		DirAccess.remove_absolute(temp)
		return false
	active_slot = slot
	return true

func load_game(slot := 1) -> bool:
	return restore_game(read_slot(slot), slot)

func restore_game(parsed: Dictionary, slot: int) -> bool:
	if parsed.is_empty():
		return false
	var data: Dictionary = migrate(parsed)
	last_load_notices.clear()
	if bool(data.get("_talents_reset", false)):
		last_load_notices.append(TALENTS_RESET_NOTICE)
	if int(data.get("version", 0)) > SAVE_VERSION:
		push_warning("SaveSystem.load_game: save de versão mais nova (%s vs %s) — tentando carregar mesmo assim." % [data.get("version"), SAVE_VERSION])
	var player := _get_player()
	if player == null:
		push_error("SaveSystem.load_game: player não encontrado.")
		return false
	# Mapa primeiro (troca o World sem fade): o player.deserialize abaixo
	# restaura a posição DENTRO desse mapa. Save antigo sem `world` = town.
	WorldManager.deserialize(data.get("world", {}))
	# Aplicar classe ANTES de deserialize do player: apply_class enche HP/
	# mana/stamina cheios e ajusta max_*; em seguida deserialize sobrescreve
	# os valores correntes (hp, mana etc) com o que foi salvo. A ordem
	# importa porque max_hp precisa estar correto quando hp é restaurado.
	# Aparência antes da classe: o Visual do player já remonta recolorido.
	# Save antigo (v1) sem `appearance` = aparência padrão.
	GameState.set_appearance(data.get("appearance", {}))
	if data.has("class"):
		GameState.player_class = String(data["class"])
		if not GameState.player_class.is_empty() and player.has_method("apply_class"):
			player.apply_class(GameState.player_class)
	if data.has("player"):
		player.deserialize(data["player"])
	QuestLog.deserialize(data.get("quests", {}))
	GameState.quest_flags = data.get("flags", {}).duplicate(true)
	# v7: save antigo sem `legendaries` = nenhum lendário encontrado.
	LegendaryRegistry.deserialize(data.get("legendaries", []))
	MapFog.deserialize(data.get("map_fog", {}))
	LegendaryRegistry.refresh_player_passives()
	# v14: avisos da migração (depois do load, com o HUD já de pé).
	for msg in last_load_notices:
		EventBus.toast_requested.emit.call_deferred(msg)
	active_slot = slot
	return true

## Atualiza um save antigo para o formato atual (sem efeitos colaterais).
## v4 (personagem sem classe): ver `_migrate_v4`.
## v3 (overworld): o mapa `town` foi colado no overworld nas MESMAS
## coordenadas, então basta trocar o map_id; a posição do player continua
## valendo. Os ids de itens de mapa coletados ("town:<nó>") viram
## "overworld:<nó>" (os nós da cidade mantêm o nome).
static func migrate(data: Dictionary) -> Dictionary:
	var out := data.duplicate(true)
	var version := int(out.get("version", 1))
	if version < 3:
		_migrate_v3(out)
	if version < 4:
		_migrate_v4(out)
	if version < 5:
		_migrate_v5(out)
		out["version"] = SAVE_VERSION
	return out

## v5 (v14): árvores refeitas — os ids antigos continuam, mas custos, ranks e
## portões mudaram. Todos os pontos voltam (ranks zerados, pontos =
## PerkSystem.earned_points(nível), já com 2 por nível). As magias que vinham
## de talentos saem da barra no load (PerkSystem.sanitize_loadout); as da
## base (e o Soco) ficam. Marca `_talents_reset` para o aviso ao jogador.
static func _migrate_v5(out: Dictionary) -> void:
	var player: Dictionary = out.get("player", {})
	if player.is_empty():
		return
	var st: Dictionary = player.get("stats", {})
	var level := maxi(1, int(st.get("level", 1)))
	var old_perks: Dictionary = player.get("perks", {})
	var had_ranks := not (old_perks.get("ranks", {}) as Dictionary).is_empty()
	player["perks"] = {"ranks": {}, "points": PerkSystem.earned_points(level)}
	out["player"] = player
	if had_ranks or level > 1:
		out["_talents_reset"] = true

## v4 (v9): a classe antiga vira skills — a distribuição equivalente
## (LEGACY_CLASS_SKILLS) + 1 ponto de skill LIVRE por nível já ganho (o
## jogador distribui na aba Skills); os pontos de árvore gastos voltam
## todos (ranks zerados, pontos = nível − 1 — as magias de talento saem da
## barra no load pelo sanitize_loadout). Inventário, equipamento, barra
## (magias da base), ataque padrão, posição e mundo ficam como estavam. O
## skill-up por uso antigo (melee_skill/uses...) é descartado. `class` fica
## com o id antigo, que também é um arquétipo (o load recalcula pelas skills).
static func _migrate_v4(out: Dictionary) -> void:
	var player: Dictionary = out.get("player", {})
	if player.is_empty():
		return
	var cls := String(out.get("class", ""))
	var dist: Dictionary = LEGACY_CLASS_SKILLS.get(cls, LEGACY_CLASS_SKILLS["knight"])
	var st: Dictionary = player.get("stats", {})
	var level := maxi(1, int(st.get("level", 1)))
	if not st.has("skills"):
		st["skills"] = dist.duplicate()
		st["skill_points"] = level - 1
	for k in ["melee_skill", "magic_skill", "ranged_skill", "melee_uses", "magic_uses", "ranged_uses"]:
		st.erase(k)
	player["stats"] = st
	player["perks"] = {"ranks": {}, "points": level - 1}
	out["player"] = player
	if cls.is_empty() or not LEGACY_CLASS_SKILLS.has(cls):
		out["class"] = "knight"

static func _migrate_v3(out: Dictionary) -> void:
	var world: Dictionary = out.get("world", {})
	if String(world.get("map_id", "town")) == "town":
		world["map_id"] = "overworld"
	var cp: Dictionary = world.get("collected_pickups", {})
	var cp2 := {}
	for k in cp.keys():
		var key := String(k)
		if key.begins_with("town:"):
			key = "overworld:" + key.substr(5)
		cp2[key] = cp[k]
	if world.has("collected_pickups"):
		world["collected_pickups"] = cp2
	if out.has("world"):
		out["world"] = world

func _get_player() -> Node:
	return get_tree().get_first_node_in_group("player")
