extends Node2D
class_name CharacterVisual
## Visual animado de personagem (player, inimigo, NPC). Nó filho `Visual`.
## Contrato: docs/roadmap_v3.md ("Visual de personagem").
##
## Dois modos, escolhidos sozinhos no _ready:
##  - **Sheets** (paper doll): várias camadas `Sprite2D` (corpo, roupa,
##    armadura, elmo, arma, escudo...) recortando quadros de atlas gerados
##    por `tools/build_pixellab.py`. Um único relógio (`_frame`) dirige
##    todas as camadas, então ficam sempre sincronizadas. Aparência vem de
##    `data/appearance.json` (ver `LpcAppearance`).
##  - **Procedural** (fallback): sprite estático do `SpriteLookup` (DCSS)
##    animado por código — bob/inclinação ao andar, investida no ataque,
##    pulso no cast, flash no hit, tombar + escurecer na morte. Sem sprite
##    nenhum, o ColorRect `Body` do pai continua sendo o visual.
##
## Animações: walk (parado = quadro 0 do walk), slash (melee, inclusive
## cajado), spellcast, shoot (arco), hurt (= morte).
## 4 direções: linhas 0 cima, 1 esquerda, 2 baixo, 3 direita.
##
## O pai não precisa chamar quase nada: o Visual lê `velocity` do pai
## (CharacterBody2D) todo frame, escuta `Stats.damaged` (flash) e, no
## player, `EventBus.class_applied` / `Equipment.changed`. Ataque melee e
## morte são chamados pelo dono (`play_attack`, `play_death`); a animação
## de magia (cast/shoot/attack) vem só do `SpellCaster._play_visual`, que
## conhece a direção da mira — o Visual não escuta `spell_cast`.
##
## Escala (v4, grade de tiles): todo personagem cabe ~1 tile. LPC usa
## `base_scale()` (appearance.json → `defaults.scale.lpc`, 0,7) × o `scale`
## da entrada (troll/chefes maiores, ≤ ~1,5 tile). Sprite DCSS usa
## `static_scale_for_mob` (pelo `body_size` do mobs.json). O pé fica em
## `FOOT_Y` (perto da borda de baixo do tile; o nó pai está no centro).
##
## Spritesheets do PixelLab (`"native": true` na entrada do appearance.json):
## mesmo formato de parte do LPC (`assets/chars/<sheet>.json`), desenhadas em
## escala 1:1 (ignora `defaults.scale.lpc`). Paper doll: corpo base + calça e
## botas (`layers` da classe) + uma camada por item equipado (campo `pl` do
## item no appearance.json); slot vazio usa `slot_defaults` da classe
## (túnica/cabelo). Armas e escudos têm 2 camadas (frente e atrás do corpo).
## Checagem: tools/check_paperdoll.gd.
##
## Aparência (v6, criador de personagem): `appearance` = {skin, hair, outfit}
## (ids de data/character_options.json). As camadas plb_base / plb_hair /
## plb_tunic / plb_pants recebem o ShaderMaterial de troca de paleta
## (`LpcAppearance.palette_material`); itens equipados nunca mudam de cor.
## O player lê `GameState.appearance` e escuta `GameState.appearance_changed`.
## Checagem: tools/check_appearance_v6.gd.

signal death_finished

const ROW_UP := 0
const ROW_LEFT := 1
const ROW_DOWN := 2
const ROW_RIGHT := 3

## Quadros por segundo de cada animação.
const FPS := {"walk": 10.0, "slash": 15.0, "thrust": 16.0, "spellcast": 12.0, "shoot": 22.0, "hurt": 9.0}
## Distância (px) entre o centro do quadro LPC (64x64) e a sola do pé.
const LPC_FOOT := 30.0
## Altura do pé (px abaixo do centro do tile) — o tile vai até +16.
const FOOT_Y := 12.0
## Padrões se appearance.json não tiver `defaults.scale`.
const DEFAULT_LPC_SCALE := 0.7
## Sprite DCSS (32 px): escala = maior lado do body_size / isto.
const DEFAULT_STATIC_DIV := 28.0
const MOVE_EPS := 5.0
const DEATH_HOLD := 0.35

const PLAYER_FLASH := Color(1.6, 0.45, 0.45, 1.0)
const MOB_FLASH := Color(2.2, 2.2, 2.2, 1.0)
const FLASH_TIME := 0.16

## Lê `velocity` do pai automaticamente. Desligue se for chamar
## `set_motion` à mão.
@export var auto_motion := true

var kind := "player"  # "player" | "enemy" | "npc"
var body_type := "male"
var lpc_scale := 1.0
var native := false               # spritesheet PixelLab: 1:1, itens pelo campo "pl"
var _slot_defaults: Dictionary = {}  # slot -> camadas quando o slot está vazio (native)
var appearance: Dictionary = {}   # {skin, hair, outfit}; vazio = cores originais (mobs/NPCs)

var _base_layers: Array = []      # nomes de parte da aparência base
var _equipped: Dictionary = {}    # slot -> item_id (player)
var _layers: Array = []           # [{sprite, anims}]
var _has_lpc := false
var _content_top := NAN           # cache de visual_top() (px do centro do quadro ao topo da arte)

var _rig: Node2D                  # recebe offsets procedurais
var _static: Sprite2D             # modo procedural
var _static_faces_left := false
var _fallback_body: CanvasItem    # ColorRect do pai (sem arte)

var _row := ROW_DOWN
var _moving := false
var _anim := "walk"
var _frame := 0
var _frame_time := 0.0
var _action := ""                 # animação de ação em curso ("" = nenhuma)
var _dead := false
var _time := 0.0
var _foot_y := FOOT_Y
var _rig_origin := Vector2.ZERO
var _static_base_y := 0.0
var _flash_color := MOB_FLASH
var _flash_tween: Tween
var _fx_tween: Tween
var _npc_check := 0.0

func _ready() -> void:
	_rig = Node2D.new()
	_rig.name = "Rig"
	add_child(_rig)
	var p := get_parent()
	if p == null:
		return
	if p.get("enemy_id") != null:
		kind = "enemy"
	elif p.get("npc_id") != null:
		kind = "npc"
	else:
		kind = "player"
	_fallback_body = p.get_node_or_null("Body") as CanvasItem
	_flash_color = PLAYER_FLASH if kind == "player" else MOB_FLASH
	match kind:
		"player":
			appearance = GameState.appearance.duplicate()
			GameState.appearance_changed.connect(set_appearance)
			var cls := GameState.player_class if not GameState.player_class.is_empty() else "knight"
			_apply_class_entry(cls)
			EventBus.class_applied.connect(set_class)
			# Animação de magia vem do SpellCaster (_play_visual), que conhece a
			# direção da mira (mouse ou gamepad) — não escutamos spell_cast aqui.
			var eq := p.get_node_or_null("Equipment")
			if eq and eq.has_signal("changed"):
				eq.changed.connect(_on_equipment_node_changed.bind(eq))
		"npc":
			var npc_id := String(p.get("npc_id"))
			var e := LpcAppearance.entry("npcs", npc_id)
			if e.is_empty():
				_setup_static(SpriteLookup.for_npc(npc_id), false, 0.9)
			else:
				_set_base(e)
		"enemy":
			# Adiado: o Enemy só ajusta a colisão (body_size do mobs.json)
			# no próprio _ready, que roda depois do _ready dos filhos.
			_setup_enemy.call_deferred()
	var stats := p.get_node_or_null("Stats")
	if stats and stats.has_signal("damaged"):
		stats.damaged.connect(func(_a, _s): play_hurt())

# ---------------------------------------------------------------------------
# API pública (contrato)
# ---------------------------------------------------------------------------

## Atualiza idle/walk e direção a partir da velocidade.
func set_motion(velocity: Vector2) -> void:
	if _dead:
		return
	_moving = velocity.length() > MOVE_EPS
	if _moving and _action.is_empty():
		_row = _row_for(velocity)

## Golpe corpo a corpo (slash; cajados usam thrust — `attack_anim` do item).
## v14 (W) — dual wield: `hand` = "main" | "off" (o player alterna as mãos a
## cada golpe, ver `Player._try_attack`); "" = golpe de uma arma (o antigo).
## `duration` (s, recarga do golpe) acelera o golpe do dual wield para caber
## na recarga, sincronizado com o dano. Ver "Dual wield" mais abaixo.
func play_attack(dir: Vector2, hand: String = "", duration: float = 0.0) -> void:
	_start_action(_attack_anim(), dir)
	if hand == "main" or hand == "off":
		_setup_dual_strike(hand, duration)
	else:
		attack_style = "single"
	if not _has_lpc:
		_lunge(dir, 6.0 if hand != "off" else 4.0, 0.18)

## Conjuração (spellcast).
func play_cast(dir: Vector2) -> void:
	_start_action("spellcast", dir)
	if not _has_lpc:
		_pulse()

## Disparo. Sem arco equipado (ex: necromante, magia ranged sem arco),
## cai pra spellcast.
func play_shoot(dir: Vector2) -> void:
	_start_action("shoot" if _has_weapon_anim("shoot") else "spellcast", dir)
	if not _has_lpc:
		_lunge(dir, 3.0, 0.14)

## Feedback de dano: flash + tremidinha. (A animação "hurt" do LPC é a de
## morte, usada em play_death.)
func play_hurt() -> void:
	if _dead:
		return
	if _flash_tween:
		_flash_tween.kill()
	_rig.modulate = _flash_color
	_flash_tween = create_tween()
	_flash_tween.tween_property(_rig, "modulate", Color.WHITE, FLASH_TIME)
	if _fallback_body and _fallback_body.visible:
		_fallback_body.modulate = _flash_color
		_flash_tween.parallel().tween_property(_fallback_body, "modulate", Color.WHITE, FLASH_TIME)

## Morte. Emite `death_finished` ao terminar (sempre — mesmo sem arte).
func play_death() -> void:
	if _dead:
		return
	_dead = true
	_moving = false
	_clear_dual()
	if _flash_tween:
		_flash_tween.kill()
	_rig.modulate = Color.WHITE
	if _has_lpc:
		_action = "hurt"
		_anim = "hurt"
		_frame = 0
		_frame_time = 0.0
		_apply_frame()
		var total := float(_frame_count("hurt")) / float(FPS["hurt"]) + DEATH_HOLD
		get_tree().create_timer(total).timeout.connect(_emit_death)
		return
	if _fx_tween:
		_fx_tween.kill()
	_fx_tween = create_tween()
	var target: CanvasItem = _rig if _static != null else _fallback_body
	if _static != null:
		var side := 1.0 if (_static.flip_h != _static_faces_left) else -1.0
		_fx_tween.tween_property(_rig, "rotation", side * PI / 2.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_fx_tween.parallel().tween_property(_rig, "position:y", _rig.position.y + 4.0, 0.3)
	if target:
		_fx_tween.parallel().tween_property(target, "modulate", Color(0.45, 0.4, 0.4, 0.85), 0.45)
	_fx_tween.tween_interval(DEATH_HOLD)
	_fx_tween.tween_callback(_emit_death)

## Aparência base da classe (player). Reaplica o equipamento atual.
func set_class(class_id: String) -> void:
	_apply_class_entry(class_id)
	var eq := get_parent().get_node_or_null("Equipment") if get_parent() else null
	if eq and eq.get("slots") is Dictionary:
		set_equipment(eq.slots)

## Cores de pele/cabelo/roupa (ver cabeçalho). Só troca o material das
## camadas — não remonta o rig nem reinicia a animação.
func set_appearance(app: Dictionary) -> void:
	appearance = LpcAppearance.normalize_appearance(app)
	for l: Dictionary in _layers:
		(l["sprite"] as Sprite2D).material = LpcAppearance.palette_material(String(l["part"]), appearance)

## Equipamento (slot -> item_id). Camadas vêm de appearance.json/items.
func set_equipment(equipped: Dictionary) -> void:
	_equipped = equipped.duplicate()
	_rebuild()

## Topo visível da arte (y no espaço do pai, < 0 = acima do centro do tile),
## pela animação walk de todas as camadas. Placa de nome (nameplate.gd) usa
## isto: o quadro das sheets PixelLab é bem maior que o personagem. NAN se
## não houver sheet (sprite estático / ColorRect).
func visual_top() -> float:
	if not _has_lpc or _layers.is_empty():
		return NAN
	if is_nan(_content_top):
		_content_top = 0.0
		for l: Dictionary in _layers:
			_content_top = maxf(_content_top, LpcAppearance.content_top(l, "walk"))
	return position.y + _rig.position.y - _content_top * _rig.scale.y

## Vira para a direção sem andar.
func face(dir: Vector2) -> void:
	if dir.length() < 0.001 or _dead:
		return
	_row = _row_for(dir)
	_apply_frame()

# ---------------------------------------------------------------------------
# Montagem
# ---------------------------------------------------------------------------

func _apply_class_entry(class_id: String) -> void:
	var e := LpcAppearance.entry("classes", class_id)
	if e.is_empty():
		e = LpcAppearance.entry("classes", "knight")
	if e.is_empty():
		_setup_static(SpriteLookup.for_class(class_id), false, 0.9)
		return
	_set_base(e)

func _set_base(e: Dictionary) -> void:
	body_type = String(e.get("body", "male"))
	native = bool(e.get("native", false))
	_slot_defaults = e.get("slot_defaults", {})
	lpc_scale = (1.0 if native else base_scale()) * float(e.get("scale", 1.0))
	_base_layers = e.get("layers", [])
	_rebuild()

## Ordem em que os slots pedem camadas (desempate de z igual). v12: os
## slots novos — calças/botas antes da armadura; cinto, ombreiras e luvas
## depois. O z de cada camada vem do manifesto da sheet (assets/chars/*.json):
## base 0, calças 10, botas 11, armadura/túnica 12, cabelo 13, elmo 14;
## esperado para os novos: cinto 15, luvas 16, ombreiras 17 (sobre a
## armadura); armas/escudos 40 (frente) e -1 (atrás). Slot vazio usa
## `slot_defaults[slot]` da classe (ex.: legs → plb_pants, boots → plb_boots).
const EQUIP_ORDER := ["legs", "boots", "armor", "belt", "gloves", "shoulders", "helmet", "shield", "weapon"]

func _rebuild() -> void:
	if _rig == null or _base_layers.is_empty():
		return
	var names: Array = _base_layers.duplicate()
	var held := {}
	for slot in EQUIP_ORDER:
		# v9 (T2): transmutado em mob = sem camadas de equipamento.
		var item_id := "" if _morph_active and not _morph_mob.is_empty() else String(_equipped.get(slot, ""))
		if native:
			var sl: Array = LpcAppearance.native_slot_layers(item_id, slot, _slot_defaults)
			# v12: item com camada própria tira a roupa padrão do slot (ex.:
			# plb_pants), mesmo que ela esteja nas `layers` base da classe.
			var defs: Variant = _slot_defaults.get(slot, [])
			if defs is Array and sl != defs:
				for d in defs:
					names.erase(d)
			for n in sl:
				if slot == "weapon" or (slot == "shield" and WeaponTypes.can_offhand(item_id)):
					held[n] = "offhand" if slot == "shield" else WeaponTypes.of_item(item_id)
				if not names.has(n):
					names.append(n)
		elif not item_id.is_empty():
			names.append_array(LpcAppearance.item_layers(item_id, body_type))
	var resolved := LpcAppearance.resolve(names, body_type)
	if resolved.is_empty():
		return
	var alt_tex := _dual_alt_textures()
	# Pé da PRIMEIRA parte pedida (corpo base), não da de menor z: no paper
	# doll native a camada de trás da arma (z -1) vem antes do corpo.
	var foot := LPC_FOOT
	var first_order := INF
	for l: Dictionary in resolved:
		if float(l["order"]) < first_order:
			first_order = float(l["order"])
			foot = float(l.get("foot", LPC_FOOT))
	_clear_rig()
	for l: Dictionary in resolved:
		var s := Sprite2D.new()
		s.texture = load(l["texture"])
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.region_enabled = true
		s.centered = true
		s.material = LpcAppearance.palette_material(String(l["part"]), appearance)
		if kind == "npc" and s.material == null:
			s.material = preload("res://assets/shaders/npc_light.tres")
		_rig.add_child(s)
		var layer := {"sprite": s, "anims": l["anims"], "part": l["part"], "texture": l["texture"], "tex": s.texture}
		if held.has(l.part):
			layer["held"] = held[l.part]
		if alt_tex.has(String(l["texture"])):
			layer["alt"] = load(alt_tex[String(l["texture"])])
		_layers.append(layer)
	_has_lpc = true
	_rig.scale = Vector2(lpc_scale, lpc_scale)
	_rig_origin = Vector2(0, roundf(_foot_y - foot * lpc_scale))
	_rig.position = _rig_origin
	if _fallback_body:
		_fallback_body.visible = false
	_apply_morph_tint()
	_apply_frame()

func _clear_rig() -> void:
	# remove_child já: trocar 4 itens no mesmo frame (load do save, classe)
	# empilhava ~4x as camadas no rig até o fim do frame (placa de nome e
	# quem varre os Sprite2D viam sprites velhos).
	for c in _rig.get_children():
		_rig.remove_child(c)
		c.queue_free()
	_layers.clear()
	_content_top = NAN
	_static = null

func _setup_static(tex: Texture2D, faces_left: bool, s: float) -> void:
	_clear_rig()
	_has_lpc = false
	if tex == null:
		return  # sem arte: o ColorRect `Body` do pai continua visível
	_static = Sprite2D.new()
	_static.texture = tex
	_static.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_static_faces_left = faces_left
	_rig.add_child(_static)
	_rig.scale = Vector2(s, s)
	# Base do sprite (32 px) perto do pé; sprites maiores crescem pra cima.
	_static_base_y = minf(0.0, _foot_y + 2.0 - 16.0 * s)
	_rig.position = Vector2(0, _static_base_y)
	if _fallback_body:
		_fallback_body.visible = false

## Enemy: pé em FOOT_Y; LPC se houver aparência (ou "parente" por
## convenção de id), senão sprite DCSS com escala pelo body_size do
## mobs.json (lobo > rato), limitada a ~1-1,4 tile.
func _setup_enemy() -> void:
	var p := get_parent()
	if p == null:
		return
	var mob_id := String(p.get("enemy_id"))
	var e := LpcAppearance.mob_entry(mob_id)
	if e.is_empty():
		_setup_static(SpriteLookup.for_mob_fallback(mob_id), true, static_scale_for_mob(mob_id))
	else:
		_set_base(e)

## Escala base dos personagens LPC (appearance.json → defaults.scale.lpc).
static func base_scale() -> float:
	return float(LpcAppearance.entry("defaults", "scale").get("lpc", DEFAULT_LPC_SCALE))

## Escala do sprite DCSS (32 px) de um mob sem LPC — também usada pelo
## corpo (corpse.gd). Proporcional ao `visual.body_size` do mobs.json.
static func static_scale_for_mob(mob_id: String) -> float:
	var div := float(LpcAppearance.entry("defaults", "scale").get("static_div", DEFAULT_STATIC_DIV))
	var sz: Array = MobDB.get_mob(mob_id).get("visual", {}).get("body_size", [])
	if sz.size() < 2:
		return 0.85
	return clampf(maxf(float(sz[0]), float(sz[1])) / div, 0.7, 1.4)

func _on_equipment_node_changed(eq: Node) -> void:
	var slots: Variant = eq.get("slots")
	if slots is Dictionary:
		set_equipment(slots)

# ---------------------------------------------------------------------------
# Animação
# ---------------------------------------------------------------------------

func _attack_anim() -> String:
	var weapon := String(_equipped.get("weapon", ""))
	if native:
		return "slash"  # PixelLab: sem thrust (cajado também usa slash)
	if not weapon.is_empty():
		var a := String(LpcAppearance.entry("items", weapon).get("attack_anim", ""))
		if not a.is_empty():
			return a
	return "slash"

## Alguma camada que não seja o corpo tem esta animação? (arco -> shoot)
func _has_weapon_anim(anim: String) -> bool:
	if native:
		# PixelLab: a sheet precisa ter a animação; o player ainda precisa de
		# arco equipado (o corpo base tem shoot, mas espada não "atira").
		if _frame_count(anim) <= 1:
			return false
		return kind != "player" or String(_equipped.get("weapon", "")).contains("bow")
	for l: Dictionary in _layers:
		var part := String(l["part"])
		if (part.begins_with("bow") or part.begins_with("staff") or part.begins_with("sword")
				or part.begins_with("axe") or part.begins_with("club") or part.begins_with("dagger")) \
				and (l["anims"] as Dictionary).has(anim):
			return true
	return false

func _start_action(anim: String, dir: Vector2) -> void:
	if _dead:
		return
	_clear_dual()
	if dir.length() > 0.001:
		_row = _row_for(dir)
	if not _has_lpc:
		if _static and absf(dir.x) > 0.001:
			_static.flip_h = (dir.x > 0.0) == _static_faces_left
		return
	_action = anim
	_anim = anim
	_frame = 0
	_frame_time = 0.0
	_apply_frame()

func _row_for(v: Vector2) -> int:
	if absf(v.x) > absf(v.y):
		return ROW_RIGHT if v.x > 0.0 else ROW_LEFT
	return ROW_DOWN if v.y > 0.0 else ROW_UP

func _process(delta: float) -> void:
	_time += delta
	var p := get_parent()
	if auto_motion and p is CharacterBody2D:
		set_motion((p as CharacterBody2D).velocity)
	elif kind == "npc":
		_npc_look(delta)
	if _has_lpc:
		if kind == "player" and not _dead and p.is_in_group("player"):
			var relief := get_tree().get_first_node_in_group("overworld_relief")
			var offset: Vector2 = relief.doorway_offset(p.global_position) if relief else Vector2.ZERO
			# O rolamento gira o Visual, mas o desvio da escada segue o mapa.
			_rig.position = _rig_origin + offset.rotated(-rotation)
		_tick_lpc(delta)
	elif _static != null and not _dead:
		_tick_static()

func _tick_lpc(delta: float) -> void:
	if _action.is_empty():
		if _moving:
			if _anim != "walk":
				_anim = "walk"
				_frame = 1
			_frame_time += delta
			var step := 1.0 / float(FPS["walk"])
			while _frame_time >= step:
				_frame_time -= step
				_frame += 1
				if _frame >= _frame_count("walk"):
					_frame = 1  # quadro 0 é a pose parada
		else:
			_anim = "walk"
			_frame = 0
			_frame_time = 0.0
		_apply_frame()
		return
	_frame_time += delta
	var fstep := 1.0 / (_action_fps if _action_fps > 0.0 else float(FPS.get(_action, 12.0)))
	var frames := _seq.size() if not _seq.is_empty() else _frame_count(_action)
	while _frame_time >= fstep:
		_frame_time -= fstep
		_frame += 1
	if _frame >= frames:
		if _dead:
			_frame = frames - 1  # fica caído
		else:
			_action = ""
			_anim = "walk"
			_frame = 0
			_clear_dual()
	_apply_frame()

func _frame_count(anim: String) -> int:
	for l: Dictionary in _layers:
		if String(l["part"]).begins_with("body") and (l["anims"] as Dictionary).has(anim):
			return int(l["anims"][anim][3])
	var n := 0
	for l: Dictionary in _layers:
		if (l["anims"] as Dictionary).has(anim):
			n = maxi(n, int(l["anims"][anim][3]))
	return maxi(n, 1)

## Aplica (anim, linha, quadro) em todas as camadas. Camada sem a animação:
## usa a pose parada do walk na mesma direção (ex: manto sem "thrust",
## escudo sem "spellcast"); sem walk, ou na morte, some.
func _apply_frame() -> void:
	for l: Dictionary in _layers:
		var s: Sprite2D = l["sprite"]
		var anims: Dictionary = l["anims"]
		var info: Array = []
		var col := _frame
		if not _seq.is_empty() and _anim == _action:
			col = int(_seq[clampi(_frame, 0, _seq.size() - 1)])
		var row := _row
		if anims.has(_anim):
			info = anims[_anim]
		elif _anim != "hurt" and anims.has("walk"):
			info = anims["walk"]
			col = 0
		# v14 (W): golpe da mão oposta — quadro espelhado e/ou armas trocadas.
		s.flip_h = _mirror
		var tex: Texture2D = l["alt"] if _swap and l.has("alt") else l.get("tex", s.texture)
		if s.texture != tex:
			s.texture = tex
		if info.is_empty():
			s.visible = false
			continue
		var fs := float(info[2])
		var cols := int(info[3])
		var rows := int(info[4])
		col = clampi(col, 0, cols - 1)
		row = 0 if rows == 1 else clampi(row, 0, rows - 1)
		s.visible = true
		s.region_rect = Rect2(float(info[0]) + col * fs, float(info[1]) + row * fs, fs, fs)
		if l.has("held"):
			_pose_weapon(s, l.held, row, col)

# Centro do punho na sheet de 64 px, relativo ao centro do quadro.
# Coluna 0 parada, seguida pelos oito passos. Oeste espelha leste.
const GRIP_MAIN := {
	ROW_DOWN: [Vector2(-8,1), Vector2(-8,0), Vector2(-8,-1), Vector2(-8,-2), Vector2(-7,-1), Vector2(-7,0), Vector2(-7,0), Vector2(-7,-1), Vector2(-8,-2)],
	ROW_UP: [Vector2(7,2), Vector2(7,1), Vector2(7,0), Vector2(6,0), Vector2(6,1), Vector2(6,1), Vector2(6,1), Vector2(7,0), Vector2(7,0)],
	ROW_RIGHT: [Vector2(2,2), Vector2(3,3), Vector2(-2,1), Vector2(2,2), Vector2(-5,4), Vector2(-5,4), Vector2(-4,4), Vector2(2,5), Vector2(0,3)],
}
const GRIP_OFF := {
	ROW_DOWN: [Vector2(7,1), Vector2(6,0), Vector2(6,-1), Vector2(7,-2), Vector2(7,-1), Vector2(7,0), Vector2(7,0), Vector2(7,-1), Vector2(7,-2)],
	ROW_UP: [Vector2(-8,2), Vector2(-8,1), Vector2(-8,0), Vector2(-9,0), Vector2(-9,1), Vector2(-9,1), Vector2(-9,1), Vector2(-8,0), Vector2(-8,0)],
	ROW_RIGHT: [Vector2(-1,3), Vector2(-2,3), Vector2(1,1), Vector2(-3,3), Vector2(5,2), Vector2(6,2), Vector2(4,2), Vector2(0,3), Vector2(2,3)],
}

func _pose_weapon(sprite: Sprite2D, weapon: String, row: int, col: int) -> void:
	# Golpes, disparos e conjurações já possuem poses próprias.
	if _anim != "walk":
		sprite.transform = Transform2D.IDENTITY
		return
	var view := ROW_RIGHT if row == ROW_LEFT else row
	var off := weapon == "offhand" or weapon == "bow"
	var grip: Vector2 = (GRIP_OFF if off else GRIP_MAIN)[view][col] + Vector2(0.5, 0.5)
	var angle := 0.0
	var side := view == ROW_RIGHT
	match weapon:
		"sword", "katana", "longsword":
			angle = -72.0 if side else (46.0 if weapon == "longsword" else 34.0)
		"dagger":
			angle = -52.0 if side else 25.0
		"offhand":
			angle = 14.0 if side else -25.0
		"spear", "staff":
			angle = 23.0 if side else -12.0
		"bow":
			angle = 90.0  # Arco horizontal com a corda para cima.
		"axe", "greataxe", "mace", "warhammer", "wand":
			angle = -10.0 if side else -22.0
	# Quando o braço recua, a ponta longa passa à frente do rosto.
	if side and not off and weapon in ["staff", "spear", "wand", "mace", "warhammer", "axe", "greataxe"]:
		angle += clampf((2.5 - grip.x) * 5.0, 0.0, 35.0)
	if row == ROW_LEFT:
		grip.x *= -1.0
	if row == ROW_LEFT or row == ROW_UP:
		angle *= -1.0
	var pose := Transform2D(deg_to_rad(angle), Vector2.ZERO)
	pose.origin = grip - pose * grip
	# O arco está na mão distante. De perfil, apoia-se junto ao peito.
	if side and weapon == "bow":
		var facing := 1.0 if row == ROW_RIGHT else -1.0
		pose.origin.x += facing * maxf(0.0, 4.5 - facing * grip.x)
	sprite.transform = pose

func _tick_static() -> void:
	# Bob + leve inclinação ao andar; flip pelo lado do movimento.
	var p := get_parent() as CharacterBody2D
	if p and absf(p.velocity.x) > 1.0:
		_static.flip_h = (p.velocity.x > 0.0) == _static_faces_left
	if _fx_tween and _fx_tween.is_running():
		return
	if _moving:
		_rig.position.y = _static_base_y - absf(sin(_time * 11.0)) * 2.5
		_rig.rotation = sin(_time * 11.0) * 0.06
	else:
		_rig.position.y = _static_base_y + sin(_time * 2.5) * 0.6
		_rig.rotation = 0.0

func _lunge(dir: Vector2, dist: float, dur: float) -> void:
	if _static == null or _dead:
		return
	if _fx_tween:
		_fx_tween.kill()
	var d := dir.normalized() * dist if dir.length() > 0.001 else Vector2.ZERO
	_rig.rotation = 0.0
	_fx_tween = create_tween()
	var base := Vector2(0, _static_base_y)
	_fx_tween.tween_property(_rig, "position", base + d, dur * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_fx_tween.tween_property(_rig, "position", base, dur * 0.6)

func _pulse() -> void:
	if _static == null or _dead:
		return
	if _fx_tween:
		_fx_tween.kill()
	var base := _rig.scale
	_fx_tween = create_tween()
	_fx_tween.tween_property(_rig, "scale", base * 1.12, 0.1)
	_fx_tween.tween_property(_rig, "scale", base, 0.15)

## NPC olha para o player quando ele chega perto; senão, para baixo.
func _npc_look(delta: float) -> void:
	_npc_check -= delta
	if _npc_check > 0.0:
		return
	_npc_check = 0.25
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var me := get_parent() as Node2D
	if player == null or me == null:
		return
	var to := player.global_position - me.global_position
	if to.length() < 72.0:
		if _has_lpc:
			face(to)
		elif _static:
			_static.flip_h = to.x < 0.0
	elif _has_lpc and _row != ROW_DOWN:
		face(Vector2.DOWN)

func _emit_death() -> void:
	death_finished.emit()

# ---------------------------------------------------------------------------
# Dual wield (v14, Agente W)
# ---------------------------------------------------------------------------
# Faca nas duas mãos: o player alterna as mãos a cada golpe e chama
# `play_attack(dir, "main"|"off", recarga)`. Tudo é composição dos quadros do
# `slash` que já existem (0 gerações):
#  - **mão principal**: o slash de sempre (braço direito);
#  - **mão oposta, de frente/de costas** (sul/norte): o slash ESPELHADO
#    (flip_h em todas as camadas) — quem golpeia passa a ser o braço
#    esquerdo — com as armas TROCADAS de mão (a camada da mão principal
#    mostra a arte da faca da oposta e vice-versa), então é a faca da mão
#    oposta que descreve o arco;
#  - **mão oposta, de lado** (leste/oeste): espelhar não muda nada (a linha
#    oeste já é o leste espelhado), então vira uma ESTOCADA rápida — quadros
#    `DUAL_SIDE_SEQ` do slash (do peito direto para o braço estendido, sem o
#    golpe por cima da cabeça) — com as armas trocadas.
# O golpe acelera para caber na recarga (`duration`), entre `FPS.slash` e
# `DUAL_MAX_FPS`. O arco do MeleeFX varre do lado da mão que golpeia
# (`MeleeFX.play(dir, sweep)`, chamado pelo player).

const DUAL_MAX_FPS := 30.0
## Quadros do slash usados na estocada de lado da mão oposta.
const DUAL_SIDE_SEQ := [0, 3, 3, 4, 5, 7]

## Último golpe melee: "single" (uma arma) | "dual_main" | "dual_off".
var attack_style := ""
var _mirror := false     # quadros espelhados (mão oposta de frente/costas)
var _swap := false       # armas trocadas de mão (arte da oposta na mão que golpeia)
var _seq: Array = []     # ordem dos quadros da ação ([] = 0..n-1)
var _action_fps := 0.0   # quadros/s da ação (0 = FPS[ação])

## Está com faca nas duas mãos (pelo equipamento que o Visual recebeu)?
func is_dual_wielding() -> bool:
	var w := String(_equipped.get("weapon", ""))
	var off := String(_equipped.get("shield", ""))
	return not w.is_empty() and not off.is_empty() and WeaponTypes.can_offhand(w) and WeaponTypes.can_offhand(off)

## Estado do golpe para checagens: {style, mirror, swap, seq, fps, frames}.
func dual_state() -> Dictionary:
	return {"style": attack_style, "mirror": _mirror, "swap": _swap, "seq": _seq.duplicate(),
		"fps": _action_fps, "frames": _seq.size() if not _seq.is_empty() else _frame_count(_action)}

## Quantas camadas têm a arte trocada para o golpe da mão oposta.
func dual_swap_layers() -> int:
	var n := 0
	for l: Dictionary in _layers:
		if l.has("alt"):
			n += 1
	return n

func _setup_dual_strike(hand: String, duration: float) -> void:
	attack_style = "dual_" + hand
	if not _has_lpc or _dead:
		return
	if hand == "off":
		_swap = true
		if _row == ROW_LEFT or _row == ROW_RIGHT:
			_seq = DUAL_SIDE_SEQ.duplicate()
		else:
			_mirror = true
	var frames := _seq.size() if not _seq.is_empty() else _frame_count(_action)
	var base_fps := float(FPS.get(_action, 12.0))
	_action_fps = base_fps
	if duration > 0.0:
		_action_fps = clampf(float(frames) / duration, base_fps, DUAL_MAX_FPS)
	_apply_frame()

func _clear_dual() -> void:
	_mirror = false
	_swap = false
	_seq = []
	_action_fps = 0.0

## Texturas trocadas do dual wield: textura da camada normal -> textura da
## mesma camada com o item da outra mão (faca da oposta desenhada na mão
## principal e vice-versa). Pareia camada a camada pelo z (frente/atrás);
## se as sheets não batem (item sem `pl`/`pl_off`, atlas diferente), não
## troca aquele par — o golpe continua espelhado, só sem a troca de arte.
func _dual_alt_textures() -> Dictionary:
	var out := {}
	if not native or (_morph_active and not _morph_mob.is_empty()) or not is_dual_wielding():
		return out
	var w := String(_equipped["weapon"])
	var off := String(_equipped["shield"])
	if w == off:
		return out
	_pair_alt(out, LpcAppearance.native_slot_layers(w, "weapon", {}), LpcAppearance.native_slot_layers(off, "weapon", {}))
	_pair_alt(out, LpcAppearance.native_slot_layers(off, "shield", {}), LpcAppearance.native_slot_layers(w, "shield", {}))
	return out

func _pair_alt(out: Dictionary, normal: Array, alt: Array) -> void:
	var a := LpcAppearance.resolve(normal, body_type)
	var b := LpcAppearance.resolve(alt, body_type)
	if a.size() != b.size():
		return
	for i in a.size():
		if int(a[i]["z"]) == int(b[i]["z"]) and a[i]["anims"] == b[i]["anims"]:
			out[String(a[i]["texture"])] = String(b[i]["texture"])

# ---------------------------------------------------------------------------
# Transmutação (v9, Agente T2 — scripts/abilities/transmutation.gd)
# ---------------------------------------------------------------------------

var _morph_active := false
var _morph_mob := ""
var _morph_tint := Color.WHITE
var _morph_prev_scale := Vector2.ONE

## Vira o mob `mob_id` (sheet/sprite dele, sem equipamento) com `tint` e
## escala `s`; `mob_id` vazio = mantém a arte atual e só tinge/escala
## (sombra). `unmorph()` volta ao normal.
func morph(mob_id: String, tint: Color = Color.WHITE, s: float = 1.0) -> void:
	if not _morph_active:
		_morph_prev_scale = scale
	_morph_active = true
	_morph_mob = mob_id
	_morph_tint = tint
	scale = _morph_prev_scale * s
	if mob_id.is_empty():
		_apply_morph_tint()
		return
	var e := LpcAppearance.mob_entry(mob_id)
	if e.is_empty():
		_setup_static(SpriteLookup.for_mob_fallback(mob_id), true, static_scale_for_mob(mob_id))
		_apply_morph_tint()
	else:
		_set_base(e)

func unmorph() -> void:
	if not _morph_active:
		return
	_morph_active = false
	_morph_mob = ""
	_morph_tint = Color.WHITE
	scale = _morph_prev_scale
	match kind:
		"player":
			var cls := GameState.player_class if not GameState.player_class.is_empty() else "knight"
			set_class(cls)
		"enemy":
			_setup_enemy()
	_apply_morph_tint()

func is_morphed() -> bool:
	return _morph_active

func morph_mob() -> String:
	return _morph_mob

func _apply_morph_tint() -> void:
	var c := _morph_tint if _morph_active else Color.WHITE
	for l: Dictionary in _layers:
		(l["sprite"] as Sprite2D).modulate = c
	if _static != null:
		_static.modulate = c
