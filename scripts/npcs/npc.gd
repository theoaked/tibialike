extends StaticBody2D
class_name NPC
## NPC parado no mundo. Player chama `interact(player)` ao apertar E perto
## (grupo "interactable", ver Player._try_interact).
## Emite `EventBus.dialogue_requested(self)` — o DialoguePanel ouve e abre.
## - `npc_id`: identificador estável (ex: "villager"); usado por quests.
## - `npc_name`: rótulo exibido (ex: "Aldeã"); pode ser traduzido.
## - `dialogue_id`: chave em data/dialogues.json — o DialoguePanel decide a
##   árvore final via condições (status de quest etc), começando dessa raiz.
## - `shop_id`: opcional, repassado em choice action `open_shop`.

@export var npc_id: String = ""
@export var npc_name: String = "Aldeão"
@export var dialogue_id: String = ""
@export var shop_id: String = ""

@onready var name_label: Label = $NameLabel

func _ready() -> void:
	add_to_group("npc")
	add_to_group("interactable")
	# Layer 1 (World) pra bloquear o player como qualquer obstáculo. A
	# descoberta de NPC pra interagir é via grupo `"npc"`, não por física,
	# então não precisamos do layer Interactable aqui.
	collision_layer = 1
	collision_mask = 0
	# Grade (v4): NPC fica no centro do tile (bloqueia o tile inteiro na
	# walkability do Grid, calculada a partir dos corpos estáticos do mapa).
	position = Grid.snap(position)
	if name_label:
		name_label.text = npc_name

func _draw() -> void:
	# A luz vem do alto à esquerda, como nas fachadas.
	draw_set_transform(Vector2(6, 12), -0.22, Vector2(1.0, 0.37))
	draw_circle(Vector2.ZERO, 14.0, Color(0.054, 0.035, 0.12, 0.34))
	draw_set_transform(Vector2(0, 11), 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, 10.0, Color(0.048, 0.026, 0.09, 0.54))

## Texto curto de prompt ("Falar com Ferreiro") — interface `interactable`.
func get_interact_label() -> String:
	return "Falar com %s" % npc_name

func interact(_player: Node = null) -> void:
	if dialogue_id.is_empty():
		push_warning("NPC %s sem dialogue_id." % npc_name)
		return
	EventBus.dialogue_requested.emit(self)
