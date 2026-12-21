extends RefCounted
class_name SpriteLookup
## Lookup de sprites por convenção de caminho (ver docs/roadmap_v2.md).
## Todas as funções devolvem `null` se o PNG não existir — quem chama mantém
## o placeholder colorido (ColorRect / modulate). Assim, um mob/item novo sem
## arte nunca quebra o jogo.
##
## Caminhos:
##   mob    -> res://assets/sprites/mobs/<mob_id>.png
##   item   -> res://assets/sprites/items/<item_id>.png
##   classe -> res://assets/sprites/player/<class_id>.png
##   npc    -> res://assets/sprites/npcs/<npc_id>.png
##   fx     -> res://assets/sprites/fx/<spell_id>.png   (projétil, aponta pra +X)
##   magia  -> res://assets/sprites/spells/<spell_id>.png (ícone da SpellBar)

const BASE := "res://assets/sprites/"

static func for_mob(id: String) -> Texture2D:
	return _load("mobs", id)

static func for_item(id: String) -> Texture2D:
	return _load("items", id)

static func for_class(id: String) -> Texture2D:
	return _load("player", id)

static func for_npc(id: String) -> Texture2D:
	return _load("npcs", id)

static func for_fx(id: String) -> Texture2D:
	return _load("fx", id)

## Ícone de magia pra UI. Sem ícone próprio, cai no sprite de FX do projétil.
static func for_spell(id: String) -> Texture2D:
	var tex := _load("spells", id)
	return tex if tex != null else _load("fx", id)

static func _load(folder: String, id: String) -> Texture2D:
	if id.is_empty():
		return null
	var path := "%s%s/%s.png" % [BASE, folder, id]
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D
