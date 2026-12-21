extends Sprite2D
## Visual do player: o próprio `Sprite2D` do player.tscn. Troca a textura
## pela da classe (`assets/sprites/player/<class_id>.png`) quando o
## `EventBus.class_applied` dispara. Sem PNG da classe, mantém o
## PlaceholderTexture2D azulado.
##
## O hurt flash continua no player.gd (tween de `modulate` até o
## `_base_modulate` capturado no _ready do player). Por isso, se houver arte,
## zeramos o tint azul AQUI no _ready — que roda antes do _ready do pai — pra
## o flash voltar pro branco e não pra azul.

func _ready() -> void:
	var tex := SpriteLookup.for_class(GameState.player_class)
	if tex == null:
		tex = SpriteLookup.for_class("knight")
	if tex != null:
		texture = tex
		modulate = Color.WHITE
	EventBus.class_applied.connect(_on_class_applied)

func _on_class_applied(class_id: String) -> void:
	var tex := SpriteLookup.for_class(class_id)
	if tex != null:
		texture = tex

func _process(_delta: float) -> void:
	# Vira o sprite conforme o lado do movimento horizontal.
	var body := get_parent() as CharacterBody2D
	if body == null:
		return
	if body.velocity.x < -1.0:
		flip_h = true
	elif body.velocity.x > 1.0:
		flip_h = false
