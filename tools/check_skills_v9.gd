extends SceneTree
## Checagem do personagem sem classe (v9, Agente S):
##  - dados: 10 skills, 16 arquétipos obrigatórios com nome pt-BR e perfil
##    válido (10 pontos, máx. 5);
##  - arquétipo: o perfil típico de cada classe é reconhecido como ela; as
##    classes antigas (migração) também;
##  - criação: 10 pontos, máx. 5 por skill, "Começar" só com tudo gasto,
##    arquétipo e kit inicial pelas 2 skills mais altas, ataque padrão;
##  - +1 ponto de skill e +1 de talento por nível; gastar ponto; teto 100;
##  - skill NÃO sobe pelo uso (golpes e magias) e não há toast de skill-up;
##  - qualquer item equipável por qualquer personagem (sem "outra classe");
##  - o dano escala com a skill certa (arma → skill da arma; magia → `skill`);
##  - migração de save v3 de cada classe antiga (knight, mage, paladin);
##  - árvore livre: perk de qualquer árvore pode ser comprado.
## Com janela (sem --headless) e `-- --shots=<pasta>` salva prints da criação.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_skills_v9.gd -- --save-path=<tmp>/
##
## Recusa rodar no save padrão. Sai com código 1 se algo falhar.

const REQUIRED := ["archer", "thief", "assassin", "mage", "battlemage", "necromancer",
	"warlock", "sorcerer", "warrior", "knight", "paladin", "barbarian", "monk",
	"druid", "shaman", "healer"]

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node
var _shots := ""
var _toasts: Array[String] = []
var EquipS: Script

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 100000:
		printerr("check_skills_v9: tempo esgotado")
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

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_skills_v9: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	EquipS = load("res://scripts/inventory/equipment.gd")
	_g("EventBus").toast_requested.connect(func(m): _toasts.append(String(m)))
	_check_data()
	_check_archetypes()
	await _check_creation()
	await _check_levels()
	await _check_no_use_skillup()
	await _check_equip_any()
	await _check_damage_scaling()
	await _check_free_tree()
	for cls in ["knight", "mage", "paladin"]:
		await _check_migration(cls)
	_g("SaveSystem").delete_save()
	if is_instance_valid(_main):
		_main.queue_free()
	await _wait(3)
	print("check_skills_v9: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

# --- util --------------------------------------------------------------------

func _open_main() -> Node:
	_g("SaveSystem").delete_save()
	_g("GameState").player_class = ""
	paused = false
	if is_instance_valid(_main):
		_main.queue_free()
		await _wait(2)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	await _wait(4)
	for c in _main.get_children():
		if c.has_signal("character_created"):
			return c
	return null

func _new_game(skills: Dictionary) -> void:
	var panel := await _open_main()
	if panel:
		panel.set_distribution(skills)
		panel.confirm()
	await _wait(4)
	paused = false

func _player() -> Node2D:
	return get_first_node_in_group("player") as Node2D

func _stats() -> Node:
	return _player().get_node("Stats")

func _shot(name: String) -> void:
	if _shots.is_empty():
		return
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(_shots.path_join(name + ".png"))
	print("print salvo: ", _shots.path_join(name + ".png"))

# --- dados e arquétipos ------------------------------------------------------

func _check_data() -> void:
	var S: Script = load("res://scripts/combat/stats.gd")
	var ids: Array = S.SKILL_IDS
	_check(ids.size() == 10, "10 skills (%d)" % ids.size())
	for id in ["blades", "heavy", "archery", "unarmed", "defense", "stealth", "elemental", "shadow", "holy", "nature"]:
		_check(ids.has(id), "skill %s existe" % id)
		_check(not String(S.SKILL_INFO[id]["name"]).is_empty(), "skill %s tem nome" % id)
	var db := _g("PlayerClassDB")
	for a in REQUIRED:
		_check(db.has_archetype(a), "arquétipo %s existe" % a)
		var prof: Dictionary = db.archetype_profile(a)
		var total := 0
		var mx := 0
		for k in prof:
			total += int(prof[k])
			mx = maxi(mx, int(prof[k]))
		_check(total == 10 and mx <= 5, "%s: perfil com 10 pontos e máx. 5 (%d/%d)" % [a, total, mx])
		_check(not db.archetype_name(a).is_empty() and db.archetype_name(a) != a, "%s: nome pt-BR (%s)" % [a, db.archetype_name(a)])
		_check(not db.archetype_description(a).is_empty(), "%s: descrição" % a)
	# Sem trava de classe nos dados.
	var items: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))
	var with_classes := 0
	for k in items:
		if items[k] is Dictionary and (items[k].get("equip", {}) as Dictionary).has("classes"):
			with_classes += 1
	_check(with_classes == 0, "items.json sem `classes` (%d)" % with_classes)

func _check_archetypes() -> void:
	var db := _g("PlayerClassDB")
	for a in REQUIRED:
		_check(db.closest_archetype(db.archetype_profile(a)) == a, "perfil típico de %s → %s" % [a, db.closest_archetype(db.archetype_profile(a))])
	# Distribuições "de jogador" típicas (não idênticas ao perfil).
	var typical := {
		"archer": {"archery": 5, "stealth": 3, "nature": 1, "defense": 1},
		"thief": {"stealth": 5, "blades": 2, "archery": 3},
		"assassin": {"blades": 5, "stealth": 4, "shadow": 1},
		"mage": {"elemental": 5, "holy": 3, "defense": 2},
		"battlemage": {"elemental": 4, "blades": 4, "defense": 2},
		"necromancer": {"shadow": 5, "nature": 4, "defense": 1},
		"warlock": {"shadow": 5, "elemental": 2, "stealth": 3},
		"sorcerer": {"elemental": 5, "shadow": 4, "nature": 1},
		"warrior": {"blades": 4, "heavy": 4, "defense": 2},
		"knight": {"defense": 5, "blades": 4, "heavy": 1},
		"paladin": {"holy": 4, "heavy": 4, "defense": 2},  # v14: martelo, escudo e luz
		"barbarian": {"heavy": 5, "unarmed": 3, "defense": 2},
		"monk": {"unarmed": 5, "holy": 2, "stealth": 3},
		"druid": {"nature": 5, "elemental": 4, "holy": 1},
		"shaman": {"nature": 4, "shadow": 2, "elemental": 1, "heavy": 3},
		"healer": {"holy": 5, "nature": 4, "defense": 1},
	}
	for a in typical:
		var got: String = db.closest_archetype(typical[a])
		_check(got == a, "distribuição típica de %s → %s" % [a, got])
	var save_s: Script = load("res://scripts/globals/save_system.gd")
	# v14: o paladino virou martelo/escudo/luz; o paladino antigo (arco) é
	# convertido em Arquearia/Sagrada/Defesa e agora se parece mais com o
	# arqueiro (o arquétipo é só o nome; as skills do save não mudam).
	var legacy_name := {"knight": "knight", "mage": "mage", "paladin": "archer"}
	for cls in ["knight", "mage", "paladin"]:
		_check(db.closest_archetype(save_s.LEGACY_CLASS_SKILLS[cls]) == legacy_name[cls], "classe antiga %s → %s" % [cls, legacy_name[cls]])

# --- criação -----------------------------------------------------------------

func _check_creation() -> void:
	var panel: Node = await _open_main()
	_check(panel != null, "tela de criação aparece em partida nova")
	if panel == null:
		return
	_check(paused, "criação pausa o jogo")
	_check(panel._preview != null and panel._swatches.size() == 3, "criador de aparência da v6 mantido")
	await _wait(10)
	await _shot("criacao_vazia")
	_check(panel.points_left() == 10, "começa com 10 pontos")
	_check(not panel.can_confirm(), "não começa sem gastar os pontos")
	_check(not panel.confirm(), "confirm recusado sem pontos")
	for i in 7:
		panel.change_skill("heavy", 1)
	_check(int(panel.get_distribution()["heavy"]) == 5, "máx. 5 por skill na criação")
	_check(panel.points_left() == 5, "5 pontos restantes")
	_check(not panel.change_skill("heavy", 1), "+ recusado acima de 5")
	_check((panel._rows["heavy"]["plus"] as Button).disabled, "botão + desabilitado no 5")
	for i in 3:
		panel.change_skill("unarmed", 1)
	panel.change_skill("defense", 1)
	panel.change_skill("defense", 1)
	_check(panel.points_left() == 0 and panel.can_confirm(), "10 pontos gastos → pode começar")
	_check(not panel.change_skill("nature", 1), "não passa de 10 pontos")
	_check(panel.current_archetype() == "barbarian", "arquétipo mostrado: bárbaro (%s)" % panel.current_archetype())
	_check(String(panel._arch_name.text) == "Bárbaro", "nome do arquétipo na tela (%s)" % panel._arch_name.text)
	panel._pick("hair", "ruivo")
	await _wait(10)
	await _shot("criacao_barbaro")
	panel.set_distribution(_g("PlayerClassDB").archetype_profile("druid"))
	await _wait(6)
	await _shot("criacao_druida")
	panel.set_distribution({"heavy": 5, "unarmed": 3, "defense": 2})
	_check(panel.confirm(), "confirmar cria o personagem")
	await _wait(4)
	paused = false
	var st := _stats()
	_check(st.get_skill("heavy") == 5 and st.get_skill("unarmed") == 3 and st.get_skill("defense") == 2, "skills aplicadas no player")
	_check(st.skill_points == 0, "sem pontos livres no nível 1")
	_check(_g("GameState").player_class == "barbarian", "GameState.player_class = arquétipo (%s)" % _g("GameState").player_class)
	_check(_g("GameState").appearance.get("hair") == "ruivo", "aparência gravada")
	var eq: Node = _player().get_node("Equipment")
	_check(eq.get_item("weapon") == "battle_axe", "kit: arma da skill mais alta (machado)")
	_check(eq.get_item("armor") == "leather_armor", "kit: armadura (%s)" % eq.get_item("armor"))
	var caster: Node = _player().get_node("SpellCaster")
	_check(caster.get_primary() == "melee_strike", "ataque padrão: Golpe")
	_check(st.max_hp == 60 + 5 * 7 + 3 * 6 + 2 * 9, "vida pelo crescimento das skills (%d)" % st.max_hp)
	# Kits de outras builds.
	var db := _g("PlayerClassDB")
	var k: Dictionary = db.starting_kit(db.archetype_profile("archer"))
	_check(k["equipment"].get("weapon") == "short_bow" and k["primary"] == "arrow_basic", "arqueiro: arco + Flecha Simples")
	k = db.starting_kit(db.archetype_profile("mage"))
	_check(k["equipment"].get("weapon") == "oak_staff" and k["primary"] == "wind_spark", "mago: cajado + Faísca do Vento")
	_check((k["loadout"] as Array).has("magic_bolt") and (k["loadout"] as Array).has("heal_self"), "mago: magias iniciais")
	k = db.starting_kit(db.archetype_profile("knight"))
	_check(k["equipment"].get("weapon") == "rusty_sword" and k["equipment"].get("shield") == "wooden_shield", "cavaleiro: espada + escudo")
	k = db.starting_kit(db.archetype_profile("monk"))
	_check(not (k["equipment"] as Dictionary).has("weapon") and k["primary"] == "punch", "monge: punhos (v14: Soco)")

# --- níveis, pontos e teto -----------------------------------------------------

func _check_levels() -> void:
	var st := _stats()
	var perks := _g("PerkSystem")
	var p0: int = perks.points
	var hp0 = st.max_hp
	st.add_xp(st.xp_to_next_level())
	await _wait(2)
	_check(st.level == 2 and st.skill_points == 1, "nível 2 → +1 ponto de skill (%d)" % st.skill_points)
	_check(perks.points == p0 + perks.POINTS_PER_LEVEL, "nível 2 → +%d pontos de talento (v14)" % perks.POINTS_PER_LEVEL)
	var got_signal := [false]
	st.skills_changed.connect(func(): got_signal[0] = true, CONNECT_ONE_SHOT)
	_check(st.spend_skill_point("defense"), "gasta ponto em Defesa")
	_check(got_signal[0], "skills_changed emitido")
	_check(st.get_skill("defense") == 3 and st.skill_points == 0, "Defesa 3, sem pontos")
	_check(st.max_hp == hp0 + 3 + 9, "vida subiu pelo nível + Defesa (%d → %d)" % [hp0, st.max_hp])
	_check(not st.spend_skill_point("defense"), "sem pontos não gasta")
	# Vários níveis de uma vez.
	var need := 0
	for i in 5:
		need += (st.level + i) * 100
	st.add_xp(need - st.xp)
	_check(st.level == 7 and st.skill_points == 5, "5 níveis → 5 pontos (%d)" % st.skill_points)
	# Teto.
	var full = st.get_skills()
	full["blades"] = 150
	st.set_skills(full)
	_check(st.get_skill("blades") == 100, "teto: skill cortada em 100")
	_check(not st.spend_skill_point("blades"), "não passa do teto")
	_check(st.skill_block_reason("blades").contains("máximo"), "motivo: no máximo")
	_check(st.spend_skill_point("archery"), "outra skill ainda recebe ponto")
	# Arquétipo recalculado a cada ponto.
	var many := {"holy": 60, "nature": 30}
	st.set_skills(many)
	await _wait(1)
	_check(_g("GameState").player_class == "healer", "arquétipo recalculado (%s)" % _g("GameState").player_class)
	var ga: Dictionary = st.get_archetype()
	_check(ga.get("id") == "healer" and ga.get("name") == "Curandeiro" and float(ga.get("score", 0)) > 0.5, "Stats.get_archetype() (%s)" % [ga])
	_check(st.skill_cap("holy") == 100, "skill_cap = 100")

func _check_no_use_skillup() -> void:
	await _new_game({"blades": 5, "elemental": 5})
	var st := _stats()
	var before = st.get_skills()
	_toasts.clear()
	var pl := _player()
	# Inimigo de teste colado no player, imortal o bastante.
	for i in 40:
		pl._attack_cd = 0.0
		st.stamina = st.max_stamina
		pl._try_attack()
	var caster: Node = pl.get_node("SpellCaster")
	caster.set_loadout(["magic_bolt", "heal_self", "", "", ""] as Array[String])
	for i in 30:
		st.mana = st.max_mana
		caster._cooldowns[0] = 0.0
		caster._cooldowns[1] = 0.0
		caster.cast(0)
		caster.cast(1)
		await process_frame
	_check(st.get_skills() == before, "skills iguais depois de 40 golpes e 60 magias")
	var bad := _toasts.filter(func(t): return String(t).begins_with("Skill de"))
	_check(bad.is_empty(), "sem toast de skill-up (%s)" % [bad])
	_check(st.has_method("register_skill_use"), "register_skill_use neutralizado (existe, não faz nada)")
	st.register_skill_use("melee")
	_check(st.get_skills() == before, "register_skill_use não muda nada")

# --- equipamento ---------------------------------------------------------------

func _check_equip_any() -> void:
	await _new_game({"elemental": 5, "holy": 5})
	var pl := _player()
	var eq: Node = pl.get_node("Equipment")
	var inv: Node = pl.get_node("Inventory")
	var itemdb := _g("ItemDB")
	var bad: Array[String] = []
	for id in itemdb.all_ids():
		if itemdb.is_equipable(String(id)) and not eq.can_equip(String(id)):
			bad.append(String(id))
	_check(bad.is_empty(), "todo equipável pode ser equipado (%s)" % [bad])
	for id in ["plate_armor", "battle_axe", "hunter_longbow", "iron_shield", "obsidian_greatsword"]:
		inv.add_item(id, 1)
		var idx := -1
		for i in inv.slots.size():
			if not (inv.slots[i] as Dictionary).is_empty() and String(inv.slots[i]["item_id"]) == id:
				idx = i
		_check(idx >= 0 and eq.equip_from_inventory(idx), "mago equipa %s" % id)
	_toasts.clear()
	var ip: Script = load("res://scenes/ui/inventory_panel.gd")
	var summ: Dictionary = ip.item_summary("plate_armor")
	_check(not bool(summ["bad"]) and not String(summ["text"]).contains("outra classe"), "inventário sem 'outra classe'")
	var desc: String = itemdb.describe("battle_axe")
	_check(not desc.contains("não é a sua") and desc.contains("Armas Pesadas"), "tooltip mostra a skill, sem trava")

# --- dano por skill ------------------------------------------------------------

func _check_damage_scaling() -> void:
	await _new_game({"blades": 5, "elemental": 5})
	var pl := _player()
	var st := _stats()
	var eq: Node = pl.get_node("Equipment")
	var caster: Node = pl.get_node("SpellCaster")
	_check(is_equal_approx(st.skill_mult("blades"), 1.25), "skill_mult(5) = 1,25 (%.2f)" % st.skill_mult("blades"))
	_check(is_equal_approx(st.skill_mult("heavy"), 1.0), "skill_mult(0) = 1,0")
	_check(st.compute_damage(100, "melee", false, "blades") == 125, "100 com Lâminas 5 → 125")
	_check(st.compute_damage(100, "melee", false, "heavy") == 100, "100 com Pesadas 0 → 100")
	eq.equip_direct("rusty_sword")
	_check(eq.melee_skill() == "blades", "espada → Lâminas")
	eq.equip_direct("battle_axe")
	_check(eq.melee_skill() == "heavy", "machado → Armas Pesadas")
	eq.equip_direct("short_bow")
	_check(EquipS.item_skill("short_bow") == "archery", "arco → Arquearia")
	_check(EquipS.item_skill("necro_staff") == "shadow", "cajado do necromante → Sombria")
	_check(EquipS.item_skill("iron_shield") == "defense" and EquipS.item_skill("plate_armor") == "defense", "escudo/armadura → Defesa")
	var unequip = eq.slots.duplicate()
	eq.slots["weapon"] = ""
	_check(eq.melee_skill() == "unarmed", "sem arma → Punhos")
	eq.slots = unequip
	eq.equip_direct("battle_axe")
	var spells := _g("SpellDB")
	var fb: Dictionary = spells.get_spell("fire_bolt")
	_check(String(fb.get("skill", "")) == "elemental", "fire_bolt tem skill elemental")
	var missing: Array[String] = []
	for id in spells.all_ids():
		if not spells.get_spell(String(id)).has("skill"):
			missing.append(String(id))
	_check(missing.is_empty(), "toda magia existente tem `skill` (%s)" % [missing])
	var d_el = caster._spell_damage(fb, st)
	var s2 = st.get_skills()
	s2["elemental"] = 20
	st.set_skills(s2)
	var d_el2 = caster._spell_damage(fb, st)
	_check(d_el2 > d_el, "Bola de Fogo escala com Elemental (%d → %d)" % [d_el, d_el2])
	var base_axe: int = pl.melee_base_damage()
	var axe0 = st.compute_damage(base_axe, "melee", false, eq.melee_skill())
	s2["blades"] = 50
	st.set_skills(s2)
	_check(st.compute_damage(base_axe, "melee", false, eq.melee_skill()) == axe0, "golpe de machado NÃO escala com Lâminas")
	s2["heavy"] = 20
	st.set_skills(s2)
	_check(st.compute_damage(base_axe, "melee", false, eq.melee_skill()) == int(round(base_axe * 2.0)), "golpe de machado escala com Pesadas (×2 com 20)")
	# Cura escala com Sagrada.
	st.hp = 1
	caster._cast_self_heal(spells.get_spell("heal_self"), st)
	var healed0 = st.hp - 1
	s2["holy"] = 25
	st.set_skills(s2)
	st.hp = 1
	caster._cast_self_heal(spells.get_spell("heal_self"), st)
	_check(st.hp - 1 > healed0, "Cura escala com Sagrada (%d → %d)" % [healed0, st.hp - 1])
	# Defesa multiplica a defesa do equipamento.
	var d0 = st.get_total_defense()
	s2["defense"] = 25
	st.set_skills(s2)
	_check(st.defense == 0 or st.get_total_defense() > d0, "Defesa aumenta a defesa total (%d → %d)" % [d0, st.get_total_defense()])
	# Básico "mágico" usa a melhor magia.
	_check(st.resolve_skill(["elemental", "shadow", "holy", "nature"]) == "holy", "Faísca usa a magia mais alta (Sagrada 25 > Elemental 20)")

# --- árvore livre --------------------------------------------------------------

func _check_free_tree() -> void:
	await _new_game({"archery": 5, "stealth": 5})
	var perks := _g("PerkSystem")
	var trees: Array = perks.all_tree_ids()
	_check(trees.size() >= 3, "várias árvores carregadas (%d)" % trees.size())
	perks.points = 50
	var bought := 0
	for t in trees:
		var nodes: Dictionary = perks.get_nodes(String(t))
		for pid in nodes:
			var d: Dictionary = nodes[pid]
			if (d.get("requires", []) as Array).is_empty() and int(d.get("min_level", 0)) <= 1:
				if perks.buy(String(pid)):
					bought += 1
				break
	_check(bought == trees.size(), "comprou um talento de cada árvore (%d/%d)" % [bought, trees.size()])
	_check(not perks.buy_block_reason("___").is_empty(), "perk inexistente bloqueado")
	perks.reset_tree()
	_check(perks.ranks.is_empty(), "reset limpa")

# --- migração ------------------------------------------------------------------

func _check_migration(cls: String) -> void:
	var perks := _g("PerkSystem")
	var nodes: Dictionary = perks.get_nodes(cls)
	var some_perk := ""
	var some_spell := ""
	for pid in nodes:
		if some_perk.is_empty():
			some_perk = String(pid)
		if String(nodes[pid].get("type", "")) == "active" and some_spell.is_empty():
			some_spell = String(nodes[pid].get("spell", ""))
	var weapon: String = {"knight": "iron_sword", "mage": "arcane_staff", "paladin": "elven_bow"}[cls]
	var primary: String = {"knight": "melee_strike", "mage": "wind_spark", "paladin": "arrow_basic"}[cls]
	var v3 := {
		"version": 3,
		"class": cls,
		"appearance": {"skin": "morena", "hair": "ruivo", "outfit": "verde"},
		"player": {
			"position": [9616, 7216],
			"stats": {"hp": 50, "mana": 20, "stamina": 30, "xp": 10, "level": 8,
				"melee_skill": 12, "magic_skill": 3, "ranged_skill": 4,
				"melee_uses": 125, "magic_uses": 30, "ranged_uses": 40},
			"inventory": {"slots": [{"index": 0, "item_id": "small_health_potion", "count": 4}, {"index": 1, "item_id": "chain_mail", "count": 1}], "gold": 321},
			"equipment": {"slots": {"weapon": weapon, "armor": "leather_armor", "helmet": "", "shield": ""}},
			"spells": {"loadout": ["heal_self", some_spell, "", "", ""], "primary": primary},
			"perks": {"ranks": {some_perk: 1}, "points": 3},
		},
		"quests": {},
		"flags": {},
		"world": {"map_id": "overworld"},
	}
	# Migração pura.
	var save_s: Script = load("res://scripts/globals/save_system.gd")
	var m: Dictionary = save_s.migrate(v3)
	_check(int(m["version"]) == int(save_s.SAVE_VERSION), "%s: versão migrada para %d" % [cls, int(save_s.SAVE_VERSION)])
	_check(m["player"]["stats"]["skills"] == save_s.LEGACY_CLASS_SKILLS[cls], "%s: classe → distribuição equivalente" % cls)
	_check(int(m["player"]["stats"]["skill_points"]) == 7, "%s: +7 pontos de skill (níveis ganhos)" % cls)
	_check((m["player"]["perks"]["ranks"] as Dictionary).is_empty() and int(m["player"]["perks"]["points"]) == perks.earned_points(8), "%s: pontos de árvore devolvidos (v14: 2 por nível)" % cls)
	# Load de verdade.
	var panel: Node = await _open_main()
	if panel:
		panel.queue_free()
	await _wait(2)
	paused = false
	var path: String = _g("SaveSystem").save_path
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path).get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(v3, "\t"))
	f.close()
	_check(_g("SaveSystem").load_game(), "%s: save v3 carrega" % cls)
	await _wait(3)
	var st := _stats()
	var pl := _player()
	var eq: Node = pl.get_node("Equipment")
	var inv: Node = pl.get_node("Inventory")
	var caster: Node = pl.get_node("SpellCaster")
	_check(st.level == 8, "%s: nível mantido" % cls)
	for s in save_s.LEGACY_CLASS_SKILLS[cls]:
		_check(st.get_skill(s) == int(save_s.LEGACY_CLASS_SKILLS[cls][s]), "%s: skill %s" % [cls, s])
	_check(st.skill_points == 7, "%s: 7 pontos de skill livres (%d)" % [cls, st.skill_points])
	_check(perks.points == perks.earned_points(8) and perks.ranks.is_empty(), "%s: %d pontos de talento (2 por nível), nenhum gasto (%d)" % [cls, perks.earned_points(8), perks.points])
	_check(eq.get_item("weapon") == weapon and eq.get_item("armor") == "leather_armor", "%s: equipamento mantido" % cls)
	_check(inv.count_item("small_health_potion") == 4 and inv.count_item("chain_mail") == 1 and inv.gold == 321, "%s: inventário mantido" % cls)
	_check(not some_spell.is_empty() and not caster.loadout.has(some_spell), "%s: magia de talento saiu da barra" % cls)
	_check(caster.loadout.has("heal_self"), "%s: Cura (base) continua na barra" % cls)
	_check(caster.get_primary() == primary, "%s: ataque padrão mantido (%s)" % [cls, caster.get_primary()])
	# v14: paladino antigo (arco, Arquearia/Sagrada/Defesa) agora se parece com o arqueiro.
	var want_arch: String = "archer" if cls == "paladin" else cls
	_check(_g("GameState").player_class == want_arch, "%s: arquétipo = %s" % [cls, _g("GameState").player_class])
	_check(_g("GameState").appearance.get("hair") == "ruivo", "%s: aparência mantida" % cls)
	_check(_g("SaveSystem").save_game(), "%s: salva de novo" % cls)
	var again: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(int(again["version"]) == int(save_s.SAVE_VERSION) and again["player"]["stats"].has("skills") and not again["player"]["stats"].has("melee_skill"), "%s: save novo no formato v4" % cls)
