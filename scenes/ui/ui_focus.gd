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

static func _collect(root: Node, out: Array[Control]) -> void:
	if root == null:
		return
	for child in root.get_children():
		if child is Control:
			var c := child as Control
			if not c.is_visible_in_tree():
				continue
			if c.focus_mode != Control.FOCUS_NONE and not (c is BaseButton and (c as BaseButton).disabled):
				out.append(c)
		_collect(child, out)

static func is_joypad(event: InputEvent) -> bool:
	return event is InputEventJoypadButton or event is InputEventJoypadMotion

## Fundo opaco padrão dos painéis de sistemas (perks, level-up, loot).
static func panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.11, 0.14, 0.97)
	sb.border_color = Color(0.45, 0.4, 0.3)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(4)
	return sb
