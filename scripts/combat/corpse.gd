extends Node2D
class_name Corpse
## Corpo lootável deixado por um Enemy ao morrer. Guarda o loot já rolado
## (`loot`: [{item_id, count}]). O player abre com `interact` (E / botão A
## do gamepad) ou clique → EventBus.loot_requested → LootPanel.
##
## Some `LIFETIME` s depois da morte, ou `EMPTY_LINGER` s depois de esvaziado
## (o que vier primeiro). Vazio fica com visual mais apagado.
##
## Interface `interactable` (ver docs/architecture.md): grupo
## "interactable" + `interact(player)` + `get_interact_label()`.

signal changed

const LIFETIME := 60.0
## v7: corpo com item lendário dura mais (o lendário é único por save).
const LEGENDARY_LIFETIME := 300.0
const EMPTY_LINGER := 10.0
const FULL_MODULATE := Color(0.55, 0.5, 0.5, 1.0)
const EMPTY_MODULATE := Color(0.3, 0.3, 0.3, 0.6)

## mob_id (MobDB) — define o visual e o nome.
@export var mob_id: String = ""
## Itens no corpo: [{item_id: String, count: int}].
var loot: Array = []

var _time_left: float = LIFETIME

@onready var sprite: Sprite2D = $Sprite

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("corpse")
	for entry: Dictionary in loot:
		if ItemDB.get_item(entry["item_id"]).has("quest_until"):
			EventBus.quest_completed.connect(_remove_retired_items)
			_remove_retired_items()
			break
	# z_index 0 (o chão do mapa também é 0; com -1 o corpo sumiria atrás
	# dos tiles). O player fica fora do mapa, na Main, e é desenhado depois.
	_apply_visual()
	_update_empty_visual()
	if not legendary_ids().is_empty():
		_time_left = LEGENDARY_LIFETIME

func _remove_retired_items(_quest: String = "") -> void:
	for i in range(loot.size() - 1, -1, -1):
		if QuestLog.is_retired_item(loot[i]["item_id"]):
			loot.remove_at(i)
	_after_change()

## v7: lendários ainda no corpo (não pegos).
func legendary_ids() -> Array[String]:
	var out: Array[String] = []
	for e in loot:
		var id := String(e.get("item_id", "")) if e is Dictionary else ""
		if not id.is_empty() and ItemDB.is_legendary(id):
			out.append(id)
	return out

## v7: corpo sumiu (tempo, troca de mapa) com lendário não pego → devolve o
## lendário ao sorteio (senão o item único se perderia para sempre).
func _exit_tree() -> void:
	var reg := get_node_or_null("/root/LegendaryRegistry")
	if reg == null or not reg.has_method("release"):
		return
	for id in legendary_ids():
		reg.call("release", id)

func _process(delta: float) -> void:
	_time_left -= delta
	if _time_left <= 0.0:
		queue_free()
	elif _time_left < 3.0:
		# Some suavemente nos últimos segundos.
		modulate.a = clampf(_time_left / 3.0, 0.0, 1.0)

func is_empty() -> bool:
	return loot.is_empty()

func get_mob_name() -> String:
	return String(MobDB.get_mob(mob_id).get("name", mob_id)) if not mob_id.is_empty() else "Criatura"

## Texto curto de prompt ("Saquear Rato") — pra HUD/marcadores.
func get_interact_label() -> String:
	return "Saquear %s" % get_mob_name()

func interact(_player: Node = null) -> void:
	EventBus.loot_requested.emit(self)

## Tira a entrada `index` do corpo e põe no inventário. O que não couber
## fica. Retorna quantos foram pegos.
func take(index: int, inventory: Inventory) -> int:
	if index < 0 or index >= loot.size() or inventory == null:
		return 0
	var entry: Dictionary = loot[index]
	var item_id := String(entry.get("item_id", ""))
	var count := int(entry.get("count", 1))
	var leftover := inventory.add_item(item_id, count)
	var picked := count - leftover
	if picked > 0:
		EventBus.item_picked_up.emit(item_id, picked)
	if leftover <= 0:
		loot.remove_at(index)
	else:
		entry["count"] = leftover
	_after_change()
	return picked

## Pega tudo que couber. Retorna true se o corpo ficou vazio.
func take_all(inventory: Inventory) -> bool:
	var i := 0
	while i < loot.size():
		var before := loot.size()
		take(i, inventory)
		# Se a entrada saiu, o próximo item desceu pro mesmo índice.
		if loot.size() == before:
			i += 1
	return loot.is_empty()

func _after_change() -> void:
	if loot.is_empty():
		_time_left = minf(_time_left, EMPTY_LINGER)
	_update_empty_visual()
	changed.emit()

func _update_empty_visual() -> void:
	if sprite:
		sprite.self_modulate = EMPTY_MODULATE if loot.is_empty() else FULL_MODULATE
	queue_redraw()

## Visual: `SpriteLookup.for_corpse(mob_id)` (se o Agente de arte criou),
## senão o sprite do mob tombado (rotacionado) e escurecido; sem sprite, um
## retângulo na cor do mob (_draw).
func _apply_visual() -> void:
	var tex: Texture2D = null
	var is_corpse_art := false
	if _sprite_lookup_has("for_corpse"):
		# Via Variant: o método pode não existir ainda (criado pelo Agente de
		# arte) e a chamada direta não compilaria.
		var lookup: Variant = SpriteLookup
		tex = lookup.call("for_corpse", mob_id) as Texture2D
		is_corpse_art = tex != null
	if tex == null:
		tex = SpriteLookup.for_mob(mob_id)
	if tex == null:
		sprite.visible = false
		return
	sprite.texture = tex
	var lpc := LpcAppearance.mob_entry(mob_id)
	if is_corpse_art and not lpc.is_empty():
		# Quadro LPC da morte: já vem na escala da aparência (appearance.json).
		# Aplicar _scale_for_mob de novo deixava o corpo (ex: chefe) ~2x maior
		# que o mob vivo. Alinha o pé como o CharacterVisual faz (o mob caído
		# fica onde estava em pé).
		# v4: × escala base dos personagens (~1 tile), pé em FOOT_Y.
		# v5: sheet PixelLab ("native") é 1:1 e o pé vem do manifesto.
		var native := bool(lpc.get("native", false))
		var base := 1.0 if native else CharacterVisual.base_scale()
		var foot := CharacterVisual.LPC_FOOT
		if native:
			var layers := LpcAppearance.resolve(lpc.get("layers", []), String(lpc.get("body", "male")))
			if not layers.is_empty():
				foot = float(layers[0].get("foot", foot))
		sprite.scale = Vector2(base, base)
		sprite.position = Vector2(0, roundf(CharacterVisual.FOOT_Y - foot * float(lpc.get("scale", 1.0)) * base))
		return
	var s := CharacterVisual.static_scale_for_mob(mob_id)
	sprite.scale = Vector2(s, s)
	if not is_corpse_art:
		sprite.rotation = deg_to_rad(90.0)

func _sprite_lookup_has(method: String) -> bool:
	var script: Script = SpriteLookup
	for m in script.get_script_method_list():
		if String(m.get("name", "")) == method:
			return true
	return false

func _draw() -> void:
	if sprite == null or not sprite.visible:
		# Placeholder: retângulo deitado na cor do mob, escurecido.
		var visual: Dictionary = MobDB.get_mob(mob_id).get("visual", {}) if not mob_id.is_empty() else {}
		var c: Array = visual.get("body_color", [0.5, 0.3, 0.3, 1.0])
		var sz: Array = visual.get("body_size", [20, 16])
		var col := Color(float(c[0]), float(c[1]), float(c[2])) * (EMPTY_MODULATE if loot.is_empty() else FULL_MODULATE)
		# Cabe no tile (v4).
		var w := minf(float(sz[1]), 28.0)
		var h := minf(float(sz[0]), 28.0)
		draw_rect(Rect2(-w / 2.0, -h / 2.0, w, h), col)
	# Brilho indicando que ainda há loot.
	if not loot.is_empty():
		draw_circle(Vector2(0, -10), 2.5, Color(1.0, 0.85, 0.3, 0.9))
