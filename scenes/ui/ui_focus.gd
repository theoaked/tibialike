extends RefCounted
class_name UIFocus
## Helpers de navegação por foco (gamepad/teclado) usados pelos painéis.
## O Godot já navega entre Controls focáveis com ui_up/down/left/right
## (setas, d-pad, analógico esquerdo) e confirma com ui_accept (Enter/
## Espaço/botão A); `ui_cancel` (Esc/botão B) fecha os painéis.

## Dá foco ao primeiro Control focável, visível e habilitado dentro de
## `root` (ordem da árvore). Adiado: chamar logo após montar botões novos.
static func focus_first(root: Node) -> void:
	var target := find_first(root)
	if target:
		grab_deferred(target)

static func find_first(root: Node) -> Control:
	if root == null:
		return null
	for child in root.get_children():
		if child is Control:
			var c := child as Control
			if not c.is_visible_in_tree():
				continue
			if c.focus_mode != Control.FOCUS_NONE and not (c is BaseButton and (c as BaseButton).disabled):
				return c
		var found := find_first(child)
		if found:
			return found
	return null

## Dá foco ao `index`-ésimo focável de `root` (ou ao último, se faltar).
## Usado pra manter a posição do foco depois de reconstruir uma lista.
static func focus_index(root: Node, index: int) -> void:
	var all: Array[Control] = []
	_collect(root, all)
	if all.is_empty():
		return
	grab_deferred(all[clampi(index, 0, all.size() - 1)])

## grab_focus adiado, ignorando Controls que saíram da árvore até lá (ex:
## lista reconstruída de novo no mesmo frame).
static func grab_deferred(c: Control) -> void:
	var cb := func():
		if is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree():
			c.grab_focus()
	cb.call_deferred()

## Índice do Control com foco entre os focáveis de `root` (-1 se nenhum).
static func focused_index(root: Node) -> int:
	var all: Array[Control] = []
	_collect(root, all)
	var vp := root.get_viewport() if root else null
	var owner_c: Control = vp.gui_get_focus_owner() if vp else null
	return all.find(owner_c)

## Chave estável de um Control focável (meta "focus_key"), usada pra achar
## "o mesmo botão" depois de reconstruir uma lista (ex: "sell:bone").
static func set_key(c: Control, key: String) -> void:
	c.set_meta("focus_key", key)

## Fotografa onde está o foco dentro de `root` ANTES de reconstruir uma
## lista: {key, list, index, root_index} — `list` é o ancestral mais
## próximo marcado com a meta "focus_list" (ex: a VBox de itens da loja) e
## `index` a posição do focado entre os focáveis dessa lista.
## Vazio se o foco não está dentro de `root`.
static func remember(root: Node) -> Dictionary:
	var vp := root.get_viewport() if root else null
	var c: Control = vp.gui_get_focus_owner() if vp else null
	if c == null or not root.is_ancestor_of(c):
		return {}
	var memo := {"key": String(c.get_meta("focus_key", "")), "index": -1, "list": null, "root_index": focused_index(root)}
	var n: Node = c.get_parent()
	while n != null and n != root:
		if n.has_meta("focus_list"):
			var all: Array[Control] = []
			_collect(n, all)
			memo["list"] = n
			memo["index"] = all.find(c)
			break
		n = n.get_parent()
	return memo

## Devolve o foco depois da reconstrução: 1) Control com a mesma chave
## (mesmo item; aceita botão desabilitado, ex. "Comprar" sem ouro); 2) o
## vizinho na mesma posição da mesma lista (o item sumiu: foca o próximo,
## ou o anterior se era o último); 3) a mesma posição geral em `root`;
## 4) o primeiro focável. Adiado (grab_deferred).
static func restore(root: Node, memo: Dictionary) -> void:
	if memo.is_empty() or root == null:
		return
	var key := String(memo.get("key", ""))
	if not key.is_empty():
		var all_keyed: Array[Control] = []
		_collect(root, all_keyed, true)
		for c in all_keyed:
			if String(c.get_meta("focus_key", "")) == key and not c.is_queued_for_deletion():
				grab_deferred(c)
				return
	var list = memo.get("list")
	if list is Node and is_instance_valid(list) and int(memo.get("index", -1)) >= 0:
		var in_list: Array[Control] = []
		_collect(list, in_list)
		if not in_list.is_empty():
			grab_deferred(in_list[clampi(int(memo["index"]), 0, in_list.size() - 1)])
			return
	var all: Array[Control] = []
	_collect(root, all)
	if all.is_empty():
		return
	var idx := int(memo.get("root_index", 0))
	grab_deferred(all[clampi(idx, 0, all.size() - 1)])

static func _collect(root: Node, out: Array[Control], include_disabled := false) -> void:
	if root == null:
		return
	for child in root.get_children():
		if child is Control:
			var c := child as Control
			if not c.is_visible_in_tree():
				continue
			if c.is_queued_for_deletion():
				continue
			if c.focus_mode != Control.FOCUS_NONE and (include_disabled or not (c is BaseButton and (c as BaseButton).disabled)):
				out.append(c)
		_collect(child, out, include_disabled)

static func is_joypad(event: InputEvent) -> bool:
	return event is InputEventJoypadButton or event is InputEventJoypadMotion
