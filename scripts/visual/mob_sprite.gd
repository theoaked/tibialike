extends Sprite2D
## Visual do inimigo. Filho de `enemy.tscn` (irmão do ColorRect `Body`).
## Procura `assets/sprites/mobs/<enemy_id>.png` via SpriteLookup; se achar,
## mostra o sprite e esconde o `Body` (que continua na cena como fallback e
## para compatibilidade). Sem sprite, se esconde e o placeholder fica.
##
## Fica separado do enemy.gd de propósito: a lógica de gameplay não precisa
## saber nada de arte.
##  - Escala: proporcional ao `visual.body_size` do mob (MobDB), pra troll
##    ficar maior que rato sem precisar de PNG maior.
##  - Hurt flash: escuta `Stats.damaged` do pai e pisca branco.
##  - Facing: os sprites do pack (DCSS) olham pra ESQUERDA; vira
##    horizontalmente quando o pai anda pra direita.

const BASE_SIZE := 24.0  # body_size (maior lado) que corresponde a escala 1
const MIN_SCALE := 0.8
const MAX_SCALE := 2.2
const FLASH_COLOR := Color(3.0, 3.0, 3.0, 1.0)
const FLASH_DURATION := 0.12

var _flash_tween: Tween

func _ready() -> void:
	var mob := get_parent()
	var mob_id := String(mob.get("enemy_id")) if mob.get("enemy_id") != null else ""
	var tex := SpriteLookup.for_mob(mob_id)
	if tex == null:
		visible = false
		return
	texture = tex
	var s := _scale_for(mob_id)
	scale = Vector2(s, s)
	var body := mob.get_node_or_null("Body") as CanvasItem
	if body:
		body.visible = false
	var stats := mob.get_node_or_null("Stats")
	if stats and stats.has_signal("damaged"):
		stats.damaged.connect(_on_damaged)

func _scale_for(mob_id: String) -> float:
	var mob_def: Dictionary = MobDB.get_mob(mob_id)
	var visual: Dictionary = mob_def.get("visual", {})
	var sz: Array = visual.get("body_size", [])
	if sz.size() < 2:
		return 1.0
	return clampf(maxf(float(sz[0]), float(sz[1])) / BASE_SIZE, MIN_SCALE, MAX_SCALE)

func _process(_delta: float) -> void:
	var body := get_parent() as CharacterBody2D
	if body == null:
		return
	if body.velocity.x > 1.0:
		flip_h = true
	elif body.velocity.x < -1.0:
		flip_h = false

func _on_damaged(_amount: int, _source: Node) -> void:
	if _flash_tween:
		_flash_tween.kill()
	modulate = FLASH_COLOR
	_flash_tween = create_tween()
	_flash_tween.tween_property(self, "modulate", Color.WHITE, FLASH_DURATION)
