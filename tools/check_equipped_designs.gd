extends "res://tools/check_menu_v8.gd"
## Passe -- --save-path=<pasta temporária>/ --shots=<pasta de prévias>/

const SETS := [
	{"helmet":"bronze_crest_helm", "armor":"chain_mail", "boots":"iron_boots", "shield":"bronze_buckler"},
	{"helmet":"centurion_helm", "armor":"plate_armor", "boots":"iron_boots", "shield":"legend_dawn_aegis"},
	{"helmet":"legend_winter_warden", "weapon":"legend_frostbite", "armor":"legend_windrunner_mail"},
	{"helmet":"ash_horned_helm", "weapon":"legend_starfall", "armor":"legend_crater_heart"},
	{"helmet":"legend_druid_crown", "weapon":"legend_elderwood_bow", "armor":"bear_hide_coat", "gloves":"iron_gauntlets"},
	{"helmet":"sultan_turban", "weapon":"legend_sunscorch", "shield":"altar_kite_shield", "armor":"legend_sandking_robe"},
	{"helmet":"ranger_hood", "armor":"ranger_mail", "shield":"wooden_shield", "belt":"leather_belt"},
	{"helmet":"fortefrio_horned_helm", "armor":"north_hunter_cloak", "shield":"tower_shield", "shoulders":"iron_pauldrons"},
	{"helmet":"yeti_fur_hood", "armor":"yeti_fur_coat", "shield":"frostsilver_kite", "legs":"plate_greaves"},
]

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	_g("GameAudio").playback_enabled = false
	await _new_game("knight")
	var visual := _player().get_node("Visual")
	visual.set_process(false)
	var textures := {}
	var entries: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/appearance.json")).items
	for id in entries:
		for part in entries[id].get("pl", []):
			var path := "res://assets/chars/%s" % part
			var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path + ".json"))
			for layer in data.layers:
				var tex := load(layer.texture) as Texture2D
				var valid := tex != null
				if valid:
					for rect in layer.anims.values():
						valid = valid and rect[0]+rect[2]*rect[3] <= tex.get_width() and rect[1]+rect[2]*rect[4] <= tex.get_height()
				_check(valid, "%s • quadro dentro da textura" % part)
	for kit in SETS:
		visual.set_equipment(kit)
		for direction in 4:
			visual._row = direction
			for action in ["walk","slash","spellcast","shoot"]:
				visual._anim = action
				for frame in (9 if action=="walk" else 8):
					visual._frame = frame
					visual._apply_frame()
					for id in kit.values():
						var visible_parts := 0
						for layer in visual._layers:
							if layer.part != "plb_"+id or not layer.sprite.visible:
								continue
							# Nas ações, a camada da frente e a de trás ficam
							# habilitadas. Um dos dois recortes é transparente.
							if not textures.has(layer.texture):
								textures[layer.texture] = layer.tex.get_image()
							var atlas: Image = textures[layer.texture]
							if atlas.get_region(Rect2i(layer.sprite.region_rect)).get_used_rect().has_area():
								visible_parts += 1
							elif id == kit.get("gloves") and action == "shoot" and direction == 2:
								# Ao puxar a corda de frente a luva pode aparecer
								# só no recorte da mão sobre o arco (HeldPose).
								for palm in visual._rig.get_children():
									if palm is Sprite2D and palm.visible and palm.texture == layer.tex and palm != layer.sprite:
										if atlas.get_region(Rect2i(palm.region_rect)).get_used_rect().has_area():
											visible_parts += 1
											break
						_check(visible_parts == 1, "%s %s direção %d quadro %d" % [id,action,direction,frame])
	if DisplayServer.get_name() != "headless":
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--shots="):
				await _preview(visual, arg.substr(8))
	_main.queue_free()
	await _wait(3)
	print("check_equipped_designs: %d ok, %d falha(s)" % [_oks,_fails.size()])
	quit(0 if _fails.is_empty() else 1)

func _preview(visual: Node, folder: String) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(920, SETS.size()*170)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	for index in SETS.size():
		var kit: Dictionary = SETS[index]
		var y := index*170
		var bg := ColorRect.new()
		bg.position = Vector2(0,y)
		bg.size = Vector2(920,170)
		bg.color = Color("172235") if index%2==0 else Color("202f44")
		vp.add_child(bg)
		var label := Label.new()
		label.add_theme_font_override("font",load("res://assets/ui/fonts/Jersey10-Regular.ttf"))
		label.add_theme_font_size_override("font_size",25)
		label.add_theme_color_override("font_color",Color("ffcf85"))
		label.position = Vector2(14,y+90)
		label.size = Vector2(226,72)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.text = _g("ItemDB").get_item(kit.helmet).name
		vp.add_child(label)
		var icon := Sprite2D.new()
		icon.texture = load("res://assets/sprites/items/%s.png" % kit.helmet)
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.position = Vector2(127,y+52)
		icon.scale = Vector2.ONE*2
		vp.add_child(icon)
		visual._anim = "walk"
		visual._frame = 0
		visual.set_equipment(kit)
		for i in 4:
			visual._row = [2,3,0,1][i]
			visual._apply_frame()
			var copy: Node2D = visual._rig.duplicate()
			copy.position = Vector2(338+i*162,y+98)
			copy.scale = Vector2.ONE*4
			vp.add_child(copy)
	await _wait(4)
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(folder.path_join("equipamentos.png"))
	vp.queue_free()
