extends RefCounted
class_name UIPause
## Pausa compartilhada entre os painéis modais (inventário, loja, diálogo,
## saque, level-up, árvore de talentos).
##
## Cada painel "segura" a pausa ao abrir (`acquire(self)`) e solta ao fechar
## (`release(self)`). O jogo só despausa quando NENHUM painel aberto segura
## mais a pausa — assim fechar um painel não despausa por engano o jogo
## enquanto outro continua aberto.
##
## Quem segura é contado só enquanto está visível (um painel escondido por
## outro caminho, ex: testes, não trava a pausa pra sempre). Código fora da
## UI que pausa direto (`get_tree().paused = true`, ex: seleção de classe no
## main.gd) continua funcionando: `is_blocked(self)` diz "o jogo está pausado
## por outra coisa", e os painéis não abrem por cima.

static var _holders: Dictionary = {}  # instance_id -> WeakRef(painel)

## Pausa o jogo em nome de `panel`.
static func acquire(panel: Node) -> void:
	_holders[panel.get_instance_id()] = weakref(panel)
	panel.get_tree().paused = true

## Solta a pausa de `panel`; despausa se mais ninguém (visível) segura.
static func release(panel: Node) -> void:
	_holders.erase(panel.get_instance_id())
	_prune()
	panel.get_tree().paused = not _holders.is_empty()

## `panel` segura a pausa agora?
static func holds(panel: Node) -> bool:
	_prune()
	return _holders.has(panel.get_instance_id())

## O jogo está pausado por OUTRO painel/sistema (não por `panel`)? Usado pra
## não abrir um modal por cima de outro.
static func is_blocked(panel: Node) -> bool:
	return panel.get_tree().paused and not holds(panel)

static func _prune() -> void:
	for id in _holders.keys():
		var node = (_holders[id] as WeakRef).get_ref()
		if node == null or not _is_open(node):
			_holders.erase(id)

static func _is_open(node: Node) -> bool:
	if not node.is_inside_tree():
		return false
	if node is CanvasLayer:
		return (node as CanvasLayer).visible
	if node is CanvasItem:
		return (node as CanvasItem).is_visible_in_tree()
	return true
