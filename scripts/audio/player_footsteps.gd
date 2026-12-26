extends RefCounted
## Os pés tocam o chão nos quadros 1 e 5. A célula lógica do GridMover já
## aponta para o destino antes do contato, então consultamos a posição visível.

static func surface_at(pos: Vector2) -> String:
	var world := WorldManager.get_current_map() as GameMap
	var ground := world.get_ground() if world else null
	if not ground or not ground.tile_set or ground.tile_set.get_custom_data_layer_by_name("name") < 0:
		return "stone"
	var td := ground.get_cell_tile_data(ground.local_to_map(ground.to_local(pos)))
	return surface(String(td.get_custom_data("name"))) if td else "stone"

static func surface(tile: String) -> String:
	# As variantes do atlas têm sufixos numéricos como _0, _1 e _2.
	tile = tile.trim_suffix("_0").trim_suffix("_1").trim_suffix("_2")
	match tile:
		"wood", "door_open", "dock_wood": return "wood"
		"grass", "plains_grass", "plains_flowers", "grass_flowers_red", "grass_flowers_yellow", "grass_flowers_blue": return "grass"
		"forest_floor": return "leaves"
		"dirt", "road_dirt", "cracked_earth", "scorched_earth": return "dirt"
		"ash": return "ash"
		"desert_sand", "sand", "beach_sand", "dune_ridge": return "sand"
		"snow", "snow_path": return "snow"
		"ice", "frozen_water": return "ice"
		"shallow_water", "sea_shallow", "oasis_water": return "water"
		_: return "stone" # Calçamento, arenito, calcário, obsidiana, cripta.

static func gait(form_id: String, mob: String) -> String:
	# A forma de urso empresta a arte do yeti. O som segue a forma escolhida.
	match form_id:
		"raven", "wyrm": return "wings"
		"wolf": return "paws"
		"bear": return "bear"
		"fire_elemental": return "cinders"
		"gargoyle": return "stomp"
		"shadow", "wraith": return "silent"
	match mob:
		"bat", "ember_bat", "druid_raven", "wyrm_branco": return "wings"
		"wolf", "plains_wolf", "snow_wolf", "jackal", "hellhound", "wild_boar": return "paws"
		"magma_golem", "troll", "cave_troll", "ash_troll", "ice_troll", "yeti", "blighted_treant", "raiz_mae": return "stomp"
		"spider", "sand_spider", "frost_spider", "giant_scorpion", "rainha_escorpia", "rat": return "scuttle"
		"slime", "ice_slime", "lava_slime": return "ooze"
		"skeleton", "skeleton_warrior", "frost_skeleton", "ash_skeleton", "sand_skeleton", "bispo_ossudo": return "bones"
		"frost_wraith", "void_horror", "coracao_estrela", "arauto_cinzas": return "silent"
		_: return "boots"

static func on_frame(frame: int, frames: int, player: Node2D) -> void:
	if not GameAudio.playback_enabled or player.is_dashing() or not player.is_in_group("player"):
		return
	var morph := player.get_node_or_null("Transmutation")
	var form: Dictionary = morph.form if morph else {}
	var profile := gait(form.get("id", ""), form.get("mob", ""))
	if profile == "silent":
		return
	# O quadro zero é a pose parada. A asa desce um quadro depois da
	# abertura e não recebe nenhuma camada sonora do material do chão.
	var first := 2 if profile == "wings" else 1
	if frame != first and frame != first + (frames - 1) / 2:
		return
	var pitch := .97 if frame == first else 1.03
	if form.get("mob") == "wyrm_branco":
		pitch *= .64
	if profile == "boots":
		GameAudio.play_fx("step_" + surface_at(player.global_position), -11, pitch)
		return
	GameAudio.play_fx("gait_" + profile, -12, pitch)
	if profile not in ["wings", "cinders", "ooze"]:
		GameAudio.play_fx("step_" + surface_at(player.global_position), -22, pitch)
