extends RefCounted
## Uma única arte de repouso por direção, movida pelo punho a cada passo.
## As coordenadas são de pixels do atlas plb, relativas ao centro do quadro.
const UP := 0
const LEFT := 1
const DOWN := 2
const RIGHT := 3

# A câmera vê a mão direita de quem olha para leste e a esquerda de quem
# olha para oeste. O braço do outro lado avança na fase oposta da passada.
const MAIN := [
	[Vector2(7,1), Vector2(7,-2), Vector2(7,-2), Vector2(6,0), Vector2(6,1), Vector2(6,2), Vector2(6,1), Vector2(7,-1), Vector2(7,-2)],
	[Vector2(-4,2), Vector2(-3,3), Vector2(-3,2), Vector2(-4,2), Vector2(-6,0), Vector2(-7,1), Vector2(-5,1), Vector2(-4,2), Vector2(-3,2)],
	[Vector2(-8,1), Vector2(-6,-2), Vector2(-6,-1), Vector2(-6,0), Vector2(-5,1), Vector2(-5,2), Vector2(-5,1), Vector2(-5,0), Vector2(-6,-1)],
	[Vector2(1,2), Vector2(3,3), Vector2(0,3), Vector2(-3,3), Vector2(-5,3), Vector2(-5,3), Vector2(-4,3), Vector2(-1,3), Vector2(1,3)]
]
const OFF := [
	[Vector2(-8,1), Vector2(-8,2), Vector2(-8,1), Vector2(-9,-2), Vector2(-9,-2), Vector2(-9,-2), Vector2(-9,-2), Vector2(-8,-1), Vector2(-8,1)],
	[Vector2(-2,2), Vector2(-4,3), Vector2(-1,3), Vector2(2,3), Vector2(4,3), Vector2(4,3), Vector2(3,3), Vector2(0,3), Vector2(-2,3)],
	[Vector2(7,1), Vector2(4,1), Vector2(5,0), Vector2(5,-1), Vector2(5,-2), Vector2(5,-2), Vector2(5,-2), Vector2(5,-1), Vector2(5,0)],
	[Vector2(3,2), Vector2(2,3), Vector2(2,2), Vector2(3,2), Vector2(5,0), Vector2(6,1), Vector2(4,1), Vector2(3,2), Vector2(2,2)]
]
# Pivôs originais da arte na coluna 0. O escudo de perfil já vem avançado.
const MAIN_PIVOT := [Vector2(7,2), Vector2(-3,2), Vector2(-8,1), Vector2(2,2)]
const OFF_PIVOT := [Vector2(-8,2), Vector2(0,3), Vector2(7,1), Vector2(-1,3)]
const SHIELD_PIVOT := [Vector2(-8,1), Vector2(-5,2), Vector2(7,0), Vector2(4,2)]
const HALF := Vector2(.5, .5)
const OFF_HAND := ["offhand", "bow", "shield", "focus"]
# Pós-disparo: o braço permanece esticado durante a soltura, depois baixa.
const RELEASE := [Vector2(-4,-12), Vector2(-12,-10), Vector2(2,-7), Vector2(11,-10)]
const LOWER := [Vector2(-7,-3), Vector2(-9,-6), Vector2(5,1), Vector2(8,-6)]
# As ações já trazem armas desenhadas em cada pose. Estes pontos acompanham
# as empunhaduras no atlas para preservar os dedos na frente da arma.
const ACTION_GRIP := {
	"slash": {
		DOWN: [Vector2(-6,-12),Vector2(-5,-19),Vector2(-5,-19),Vector2(-4,1),Vector2(3,5),Vector2(3,5),Vector2(-6,4),Vector2(-8,1)],
		RIGHT: [Vector2(-7,-4),Vector2(-7,-13),Vector2(-6,-14),Vector2(14,-3),Vector2(9,1),Vector2(9,1),Vector2(6,3),Vector2(2,2)],
		LEFT: [Vector2(-1,-2),Vector2(0,-6),Vector2(1,-6),Vector2(-6,-3),Vector2(-3,-1),Vector2(-3,-1),Vector2(-3,2),Vector2(0,2)]
	},
	"spellcast": {
		DOWN: [Vector2(-7,-1),Vector2(-5,-3),Vector2(-5,-2),Vector2(-4,-2),Vector2(-4,-1),Vector2(-5,-1),Vector2(-6,1),Vector2(-8,1)],
		RIGHT: [Vector2(3,-6),Vector2(6,-8),Vector2(6,-10),Vector2(13,-7),Vector2(13,-7),Vector2(11,-2),Vector2(6,1),Vector2(2,2)],
		LEFT: [Vector2(-4,-4),Vector2(-5,-8),Vector2(-5,-8),Vector2(-7,-6),Vector2(-4,-5),Vector2(-2,0),Vector2(-2,1),Vector2(0,2)]
	}
}

var _root: Node2D
var _sheets: Array
var _palms := []
var _west := false

func _init(rig: Node2D, layers: Array, glove_parts: Array) -> void:
	_root = rig
	_sheets = layers
	# Recorta a própria pele/luva sobre o cabo. A paleta vem do sprite do
	# personagem, inclusive quando muda a aparência no menu de criação.
	for l: Dictionary in layers:
		if l.part != "plb_base" and l.part not in glove_parts:
			continue
		for off in [false, true]:
			var palm := Sprite2D.new()
			palm.name = "OffGrip" if off else "MainGrip"
			palm.texture = l.tex
			palm.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			palm.region_enabled = true
			palm.centered = false
			palm.visible = false
			rig.add_child(palm)
			_palms.append({"node":palm, "src":l.sprite, "off":off})

func begin_frame(row: int) -> void:
	for entry in _palms:
		entry.node.visible = false
	# Só reordena os filhos do rig, sem mexer no z_index do cenário.
	if _west == (row == LEFT):
		return
	_west = row == LEFT
	for i in _sheets.size():
		_root.move_child(_sheets[i].sprite, i)
	if _west:
		for layer in _sheets:
			if layer.has("held"):
				var front: bool = layer.held in OFF_HAND
				_root.move_child(layer.sprite, _sheets.size()-1 if front else 0)

func _cover(grip: Vector2, off: bool, row: int, col: int, action: bool) -> void:
	for entry in _palms:
		if entry.off != off:
			continue
		var palm: Sprite2D = entry.node
		palm.material = entry.src.material
		var at := grip - Vector2.ONE
		var origin := Vector2(32 + col*64, 32 + row*64) + at
		if action:
			origin = Vector2(32, 32 + DOWN*64) + OFF[DOWN][0] - Vector2.ONE
		palm.region_rect = Rect2(origin, Vector2(3,3))
		palm.position = at
		palm.visible = true

func pose(layer: Dictionary, anim: String, row: int, col: int) -> void:
	var spr: Sprite2D = layer.sprite
	var type: String = layer.held
	var shooting := type == "bow" and anim == "shoot"
	var off := type in OFF_HAND
	if anim != "walk" and not shooting:
		spr.transform = Transform2D.IDENTITY
		if ACTION_GRIP.has(anim) and row != UP:
			var point: Vector2 = ACTION_GRIP[anim][row][col]
			if not off and not layer.back and row != LEFT:
				if spr.flip_h:
					point.x = -point.x - 1
				_cover(point, false, row, col, true)
			elif type in ["shield", "focus"] and row == LEFT:
				spr.visible = not layer.back
				spr.region_rect = Rect2(0, 64*DOWN, 64, 64)
				spr.position = point - SHIELD_PIVOT[DOWN]
		return
	var side := row == RIGHT or row == LEFT
	# O escudo perto da câmera mostra o brasão, o distante mostra a borda.
	var art := DOWN if row == LEFT and type in ["shield", "focus"] else row
	var back := art == UP or (side and off and art != DOWN)
	if layer.back != back:
		spr.visible = false
		return
	spr.region_rect = Rect2(0, 64*art, 64, 64)
	var source: Vector2 = (OFF_PIVOT if off else MAIN_PIVOT)[art]
	var grip: Vector2 = (OFF if off else MAIN)[row][col]
	var angle := 0.0
	var facing := -1 if row == LEFT else 1
	match type:
		"shield", "focus":
			source = SHIELD_PIVOT[art]
			if side:
				grip.x = maxf(4, grip.x + 2) if row == RIGHT else grip.x - (1 if type == "shield" else 0)
		"bow":
			angle = 90.0
			if shooting:
				grip = RELEASE[row]
				if col >= 6:
					grip = LOWER[row]
				if col == 7:
					grip = OFF[row][0]
				if side and col < 7:
					angle = 0.0
			elif row == RIGHT:
				grip.x = maxf(4, grip.x)
		"sword", "katana", "longsword":
			angle = -72.0 if side else (46.0 if type == "longsword" else 34.0)
		"dagger":
			angle = -52.0 if side else 25.0
		"offhand":
			angle = 14.0 if side else -25.0
		"spear", "staff":
			angle = 23.0 if side else -12.0
		"axe", "greataxe", "mace", "warhammer", "wand":
			angle = -10.0 if side else -22.0
	if side and not off and type in ["staff", "spear", "wand", "mace", "warhammer", "axe", "greataxe"]:
		angle += clampf((2.5 - facing * grip.x) * 3.0, 0.0, 22.5)
	if row == LEFT or row == UP:
		angle *= -1.0
	var pose_transform := Transform2D(deg_to_rad(angle), Vector2.ZERO)
	pose_transform.origin = grip + HALF - pose_transform * (source + HALF)
	spr.transform = pose_transform
	if type != "shield" and (row == DOWN or (row == LEFT and off) or (row == RIGHT and not off)):
		_cover(grip, off, row, col, shooting)
