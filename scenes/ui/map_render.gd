extends RefCounted
class_name MapRender
## Pré-render de um mapa inteiro: 1 pixel por célula, com a COR MÉDIA do
## tile (média dos pixels do atlas, pesada pelo alfa). Usado pelo minimapa
## e pelo mapa-múndi (tecla M) — os dois compartilham o mesmo cache, então
## o overworld (600 × 450 células) é renderizado uma vez só por sessão.
##
## Camadas: o `TileMapLayer` de chão (grupo `minimap_ground`) pinta a base;
## as `TileMapLayer` irmãs (ex: "Objects": árvores, muros, casas) pintam por
## cima misturando pela cobertura do tile (árvore cheia ≈ cor da árvore;
## tocha pequena quase não aparece).
##
## Sem a imagem do atlas (ex: textura vazia em algum modo sem GPU), cai para
## as cores por categoria do minimapa (`Minimap.classify_tile`).
##
## API:
##   get_map(ground, key) -> {tex: ImageTexture, image: Image, origin: Vector2i, ms: float}
##   build(ground) -> o mesmo, sem cache
##   clear_cache()

## Mais saturação/contraste na cor média (a média de pixel art fica "lavada").
const SATURATION_BOOST := 1.25

## key -> {tex, image, origin, ms}
static var _cache: Dictionary = {}
## Texture2D (instance id) -> Image (atlas decodificado) ou null
static var _atlas_images: Dictionary = {}
## "tileset_id|src|x|y|alt" -> Color (a = cobertura 0..1)
static var _tile_colors: Dictionary = {}

static func clear_cache() -> void:
	_cache.clear()

## Imagem do mapa do `ground`, gerada na 1ª chamada com a mesma `key`.
static func get_map(ground: TileMapLayer, key: String) -> Dictionary:
	if not _cache.has(key):
		_cache[key] = build(ground)
	return _cache[key]

static func has_cached(key: String) -> bool:
	return _cache.has(key)

static func build(ground: TileMapLayer) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var layers: Array[TileMapLayer] = [ground]
	var parent := ground.get_parent()
	if parent:
		for sib in parent.get_children():
			if sib is TileMapLayer and sib != ground:
				layers.append(sib)
	var rect := ground.get_used_rect()
	for l in layers:
		rect = rect.merge(l.get_used_rect())
	var w := maxi(1, rect.size.x)
	var h := maxi(1, rect.size.y)
	# RGBA8 em PackedByteArray: bem mais rápido que set_pixel por célula.
	var data := PackedByteArray()
	data.resize(w * h * 4)
	data.fill(0)
	for i in layers.size():
		var layer := layers[i]
		var ts := layer.tile_set
		if ts == null:
			continue
		var local_colors: Dictionary = {}
		for cell: Vector2i in layer.get_used_cells():
			var sid := layer.get_cell_source_id(cell)
			var ac := layer.get_cell_atlas_coords(cell)
			var alt := layer.get_cell_alternative_tile(cell)
			var k := Vector4i(sid, ac.x, ac.y, alt)
			var c: Color
			if local_colors.has(k):
				c = local_colors[k]
			else:
				c = tile_color(layer, cell, ts, sid, ac, alt, i > 0)
				local_colors[k] = c
			if c.a <= 0.02:
				continue
			var o := ((cell.y - rect.position.y) * w + (cell.x - rect.position.x)) * 4
			if i == 0:
				data[o] = int(c.r * 255.0)
				data[o + 1] = int(c.g * 255.0)
				data[o + 2] = int(c.b * 255.0)
				data[o + 3] = 255
			else:
				# Objeto por cima: mistura pela cobertura (alfa da cor média).
				var k2 := clampf(c.a * 1.3, 0.0, 1.0)
				if data[o + 3] == 0:
					k2 = 1.0
				data[o] = int(lerpf(data[o], c.r * 255.0, k2))
				data[o + 1] = int(lerpf(data[o + 1], c.g * 255.0, k2))
				data[o + 2] = int(lerpf(data[o + 2], c.b * 255.0, k2))
				data[o + 3] = 255
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)
	return {
		"tex": ImageTexture.create_from_image(img),
		"image": img,
		"origin": rect.position,
		"ms": float(Time.get_ticks_usec() - t0) / 1000.0,
	}

## Cor média de um tile (a = cobertura). `overlay`: tile de camada de
## objetos (no fallback por categoria, "chão" numa camada de objetos não pinta).
static func tile_color(layer: TileMapLayer, cell: Vector2i, ts: TileSet, sid: int, ac: Vector2i, alt: int, overlay: bool) -> Color:
	var key := "%d|%d|%d|%d|%d" % [ts.get_instance_id(), sid, ac.x, ac.y, alt]
	if _tile_colors.has(key):
		return _tile_colors[key]
	var c := Color(0, 0, 0, 0)
	var src: TileSetAtlasSource = null
	if ts.has_source(sid):
		src = ts.get_source(sid) as TileSetAtlasSource
	var atlas: Image = _atlas_image(src.texture) if src else null
	if atlas != null:
		var region := src.get_tile_texture_region(ac)
		c = _average(atlas, region)
	else:
		var td := layer.get_cell_tile_data(cell)
		if td != null:
			var cat := Minimap.classify_tile(td, ts)
			if not cat.is_empty() and not (overlay and cat in ["grass", "floor", "road", "dirt"]):
				c = Minimap.TILE_COLORS[cat]
	_tile_colors[key] = c
	return c

static func _atlas_image(tex: Texture2D) -> Image:
	if tex == null:
		return null
	var id := tex.get_instance_id()
	if _atlas_images.has(id):
		return _atlas_images[id]
	var img: Image = tex.get_image()
	if (img == null or img.is_empty()) and not tex.resource_path.is_empty():
		# Sem GPU (headless) a textura pode vir vazia: lê o PNG do disco.
		img = Image.load_from_file(ProjectSettings.globalize_path(tex.resource_path))
	if img != null and img.is_empty():
		img = null
	if img != null:
		if img.is_compressed():
			img.decompress()
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
	_atlas_images[id] = img
	return img

## Média pesada pelo alfa; a = fração coberta do tile.
static func _average(img: Image, region: Rect2i) -> Color:
	region = region.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if region.size.x <= 0 or region.size.y <= 0:
		return Color(0, 0, 0, 0)
	var r := 0.0
	var g := 0.0
	var b := 0.0
	var a := 0.0
	# Amostra 1 a cada 2 pixels em cada eixo (tile de 32 → 256 amostras).
	var n := 0
	for y in range(region.position.y, region.end.y, 2):
		for x in range(region.position.x, region.end.x, 2):
			var p := img.get_pixel(x, y)
			r += p.r * p.a
			g += p.g * p.a
			b += p.b * p.a
			a += p.a
			n += 1
	if a <= 0.0001:
		return Color(0, 0, 0, 0)
	var c := Color(r / a, g / a, b / a, 1.0)
	c = Color.from_hsv(c.h, clampf(c.s * SATURATION_BOOST, 0.0, 1.0), c.v)
	c.a = a / float(n)
	return c
