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
##
## Personagens animados (LPC / paper doll) não passam por aqui: ver
## `LpcAppearance` + `data/appearance.json` + `CharacterVisual`. Estas
## texturas estáticas são o fallback quando não há aparência LPC.

const BASE := "res://assets/sprites/"

static func for_mob(id: String) -> Texture2D:
	return _load("mobs", id)

## Sprite estático de mob com fallback por convenção: id exato e depois
## cada pedaço do id ("cave_spider" -> "spider"). Usado pelo CharacterVisual
## quando o mob não tem aparência LPC.
static func for_mob_fallback(id: String) -> Texture2D:
	for key in LpcAppearance.candidate_ids(id):
		var tex := for_mob(key)
		if tex != null:
			return tex
	return null

## Textura do cadáver do mob (usada pelo `Corpse`). Nunca devolve null:
##  1. mob LPC -> último quadro da animação de morte (personagem caído);
##  2. sprite estático (DCSS) deitado (girado 90°) e escurecido;
##  3. sem arte nenhuma -> mancha escura genérica.
static func for_corpse(mob_id: String) -> Texture2D:
	if _corpse_cache.has(mob_id):
		return _corpse_cache[mob_id]
	var tex := LpcAppearance.corpse_texture(mob_id)
	if tex == null:
		tex = _static_corpse(for_mob_fallback(mob_id))
	_corpse_cache[mob_id] = tex
	return tex

static var _corpse_cache: Dictionary = {}

static func _static_corpse(src: Texture2D) -> Texture2D:
	var img: Image
	if src != null:
		img = src.get_image()
	if img == null:
		img = Image.create(20, 12, false, Image.FORMAT_RGBA8)
		var c := Vector2(10, 6)
		for y in 12:
			for x in 20:
				var d := Vector2((x - c.x) / 10.0, (y - c.y) / 6.0).length()
				if d <= 1.0:
					img.set_pixel(x, y, Color(0.25, 0.08, 0.06, 0.85 - d * 0.4))
		return ImageTexture.create_from_image(img)
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	img.rotate_90(CLOCKWISE)
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x, y)
			if p.a > 0.0:
				img.set_pixel(x, y, Color(p.r * 0.5, p.g * 0.45, p.b * 0.45, p.a))
	return ImageTexture.create_from_image(img)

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
