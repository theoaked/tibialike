extends SceneTree
## Perfil esquerdo do personagem plb. Executar após recompilar a base PixelLab:
## godot --headless --path . --script res://tools/build_west_profile.gd
## Os pontos de ancoragem dos equipamentos são os de held_pose.gd.

const Pose := preload("res://scripts/visual/held_pose.gd")
const PALETTE := {
	"#":"1b1526", "x":"6d3e4a", "s":"b97d74", "o":"deaa9a", "p":"edc1a9",
	"a":"463734", "b":"54423f", "c":"614d49", "d":"7b615d",
	"1":"69645e", "2":"837f75", "3":"aaa68f", "4":"c2beab"
}

func _pixels(img: Image, pos: Vector2i, rows: Array) -> void:
	for y in rows.size():
		for x in rows[y].length():
			var key: String = rows[y][x]
			if key == " ":
				continue
			img.set_pixelv(pos + Vector2i(x,y), Color.TRANSPARENT if key == "." else Color(PALETTE[key]))

func _walk(img: Image, layer: String, c: int) -> void:
	var origin := Vector2i(c*64+32, 96)
	var wrist := Vector2i(Pose.OFF[Pose.LEFT][c])
	# Cotovelo esquerdo flexionado e palma em pronação. O punho fica
	# visível entre a manga e o cabo na parte baixa da passada.
	var elbow: Vector2i = [
		Vector2i(1,-2),Vector2i(0,-1),Vector2i(1,-2),Vector2i(3,-2),Vector2i(5,-2),
		Vector2i(5,-1),Vector2i(4,-2),Vector2i(2,-2),Vector2i(1,-2)
	][c]
	if layer == "plb_base":
		for y in range(elbow.y, wrist.y):
			var f := float(y-elbow.y) / (wrist.y-elbow.y)
			var pos := Vector2i(roundi(lerpf(elbow.x,wrist.x,f)),y)
			_pixels(img, origin + pos + Vector2i.LEFT, ["osx" if y < wrist.y-1 else "sxx"])
		_pixels(img, origin + wrist - Vector2i.ONE, ["sox","pos","xs#"])
		# Dedos da mão direita visíveis do outro lado do tronco.
		var far := Vector2i(Pose.MAIN[Pose.LEFT][c])
		if far.x <= -4:
			_pixels(img, origin + far - Vector2i.ONE, [" x ", "#sx"," # "])
	elif layer == "plb_tunic":
		# Barra dobrada da manga do lado iluminado e abertura do antebraço.
		_pixels(img, origin + elbow - Vector2i(2,2), [" 432","4321"," ..."])
		for y in range(elbow.y+1, wrist.y+1):
			var f := float(y-elbow.y) / (wrist.y-elbow.y)
			var pos := Vector2i(roundi(lerpf(elbow.x,wrist.x,f)),y)
			_pixels(img, origin + pos + Vector2i.LEFT, ["..."])

func _initialize() -> void:
	for layer in ["plb_base","plb_tunic","plb_hair"]:
		var path := "res://assets/chars/%s.png" % layer
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		img.convert(Image.FORMAT_RGBA8)
		for anim in 4:
			for col in (9 if anim == 0 else 8):
				var p := Vector2i(col*64, anim*256+64)
				if layer == "plb_hair":
					# A risca fica à esquerda e a franja cai no lado direito.
					# Referência do crânio no perfil oposto, estável ao recompilar.
					var box := img.get_region(Rect2i(p+Vector2i(0,128), Vector2i(64,64))).get_used_rect()
					if box.size.x < 7:
						continue
					var top := p + Vector2i(64-box.end.x, box.position.y)
					img.fill_rect(Rect2i(p,Vector2i(64,64)),Color.TRANSPARENT)
					_pixels(img, top, ["   bbab  "," abcdbba ","bdccbacb ","acbcbabca"," b aababa","      cba","      ab ","       a "])
				elif anim == 0:
					_walk(img, layer, col)
		if img.save_png(ProjectSettings.globalize_path(path)) != OK:
			quit(1)
			return
	quit()
