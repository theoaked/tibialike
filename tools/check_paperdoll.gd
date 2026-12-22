extends SceneTree
## Checagem headless do paper doll PixelLab (classes "native" + campo "pl"
## dos itens no data/appearance.json):
##  - todo item equipável tem `pl` e as sheets existem;
##  - slot vazio usa o `slot_defaults` da classe (túnica / cabelo);
##  - trocar o equipamento troca as camadas;
##  - no slash / spellcast / shoot / hurt todas as camadas mostram o MESMO
##    quadro da mesma animação (sincronizadas), e o arco usa "shoot".
##
##   godot --headless --path . --script res://tools/check_paperdoll.gd -- --save-path=<pasta>/
##
## Sai com código 1 se algo falhar.

var _fails: Array[String] = []
var _started := false

var _frames := 0

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 3000:  # erro de script no meio: não fica pendurado
		printerr("check_paperdoll: tempo esgotado")
		quit(1)
	if _started:
		return false
	_started = true
	_run.call_deferred()
	return false

func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fails.append(msg)
		printerr("FALHOU: ", msg)

func _parts(v: Node) -> Array:
	var out := []
	for l: Dictionary in v._layers:
		if not out.has(l["part"]):
			out.append(l["part"])
	return out

func _run() -> void:
	var items: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))
	var app: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/appearance.json"))
	# 1) todo equipável tem pl com sheet
	var n := 0
	for id in items:
		var eq: Variant = items[id].get("equip")
		if not eq is Dictionary:
			continue
		n += 1
		var pl: Array = app["items"].get(id, {}).get("pl", [])
		_check(not pl.is_empty(), "%s sem pl" % id)
		for p in pl:
			_check(FileAccess.file_exists("res://assets/chars/%s.json" % p), "%s: sheet %s não existe" % [id, p])
	print("equipáveis: ", n)

	var holder := Node2D.new()
	holder.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(holder)
	var v: Node = load("res://scripts/visual/character_visual.gd").new()
	v.process_mode = Node.PROCESS_MODE_ALWAYS
	v.auto_motion = false
	holder.add_child(v)
	await process_frame

	for cls in ["knight", "paladin", "mage"]:
		v.set_class(cls)
		v.set_equipment({"weapon": "", "armor": "", "helmet": "", "shield": ""})
		var parts: Array = _parts(v)
		_check(v.native, "%s não é native" % cls)
		_check(parts.has("plb_base") and parts.has("plb_tunic") and parts.has("plb_hair"),
			"%s vazio: esperava base+túnica+cabelo, veio %s" % [cls, parts])

	var sets := [
		{"cls": "knight", "eq": {"weapon": "rusty_sword", "armor": "leather_armor", "helmet": "", "shield": "wooden_shield"}},
		{"cls": "knight", "eq": {"weapon": "obsidian_greatsword", "armor": "obsidian_plate", "helmet": "iron_helmet", "shield": "iron_shield"}},
		{"cls": "paladin", "eq": {"weapon": "short_bow", "armor": "leather_armor", "helmet": "", "shield": ""}},
		{"cls": "paladin", "eq": {"weapon": "hunter_longbow", "armor": "ranger_mail", "helmet": "leather_cap", "shield": "iron_shield"}},
		{"cls": "mage", "eq": {"weapon": "oak_staff", "armor": "", "helmet": "leather_cap", "shield": ""}},
		{"cls": "mage", "eq": {"weapon": "necro_staff", "armor": "shadow_robe", "helmet": "wizard_hat", "shield": ""}},
	]
	for s: Dictionary in sets:
		v.set_class(s["cls"])
		v.set_equipment(s["eq"])
		var parts: Array = _parts(v)
		for slot in s["eq"]:
			var it := String(s["eq"][slot])
			if it.is_empty():
				continue
			_check(parts.has("plb_" + it), "%s: camada de %s faltando (%s)" % [s["cls"], it, parts])
		_check(s["eq"]["armor"] == "" or not parts.has("plb_tunic"), "túnica junto com armadura")
		_check(s["eq"]["helmet"] == "" or not parts.has("plb_hair"), "cabelo junto com elmo")
		var bow := String(s["eq"]["weapon"]).contains("bow")
		for act in ["attack", "cast", "shoot", "hurt"]:
			for dir in [Vector2.DOWN, Vector2.RIGHT, Vector2.UP, Vector2.LEFT]:
				_play(v, act, dir)
				var anim := String(v._anim)
				if act == "shoot":
					_check(anim == ("shoot" if bow else "spellcast"), "shoot com %s tocou %s" % [s["eq"]["weapon"], anim])
				for step in 6:
					_sync(v, "%s %s %s/%d" % [s["cls"], act, anim, step])
					v._process(0.05)
				if act == "hurt":
					v._dead = false
					v._action = ""
		print("ok: ", s["cls"], " ", s["eq"].values())

	if _fails.is_empty():
		print("check_paperdoll: tudo certo")
		quit(0)
	else:
		print("check_paperdoll: %d falha(s)" % _fails.size())
		quit(1)

func _play(v: Node, act: String, dir: Vector2) -> void:
	v._dead = false
	v._action = ""
	match act:
		"attack": v.play_attack(dir)
		"cast": v.play_cast(dir)
		"shoot": v.play_shoot(dir)
		"hurt":
			v.face(dir)
			v.play_death()

## Toda camada visível mostra a coluna do quadro atual na linha certa da
## animação atual (ou a pose parada do walk se a camada não tem a animação).
func _sync(v: Node, ctx: String) -> void:
	var col := -1
	for l: Dictionary in v._layers:
		var s: Sprite2D = l["sprite"] as Sprite2D
		var anims: Dictionary = l["anims"]
		if not anims.has(v._anim):
			if v._anim != "hurt" and String(l["part"]) != "plb_base":
				_fails.append("%s: camada %s sem a animação %s" % [ctx, l["part"], v._anim])
			continue
		if not s.visible:
			_fails.append("%s: camada %s invisível" % [ctx, l["part"]])
			continue
		var info: Array = anims[v._anim]
		var c: int = int((s.region_rect.position.x - float(info[0])) / float(info[2]))
		var r: int = int((s.region_rect.position.y - float(info[1])) / float(info[2]))
		if col < 0:
			col = c
		if c != col:
			_fails.append("%s: camada %s no quadro %d, outra no %d" % [ctx, l["part"], c, col])
		var rows: int = int(info[4])
		if r < 0 or r >= rows:
			_fails.append("%s: camada %s fora da animação (linha %d)" % [ctx, l["part"], r])
