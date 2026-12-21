extends Sprite2D
## Visual do NPC. Filho de `npc.tscn` (irmão do ColorRect `Body`). Usa
## `assets/sprites/npcs/<npc_id>.png`; se não existir, se esconde e o
## ColorRect placeholder continua visível.

func _ready() -> void:
	var npc := get_parent()
	var npc_id := String(npc.get("npc_id")) if npc.get("npc_id") != null else ""
	var tex := SpriteLookup.for_npc(npc_id)
	if tex == null:
		visible = false
		return
	texture = tex
	var body := npc.get_node_or_null("Body") as CanvasItem
	if body:
		body.visible = false
