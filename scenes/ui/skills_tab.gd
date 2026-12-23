extends VBoxContainer
## Aba "skills" do menu de personagem (v8). Mostra as 3 skills de combate
## do player — Corpo a corpo, Magia e Distância — com o nível, a barra de
## progresso até o próximo nível, o bônus de dano e como cada uma evolui.
##
## Os números vêm do código, não são copiados aqui:
##  - nível e usos: `Stats.melee_skill`/`magic_skill`/`ranged_skill` e os
##    usos do save (`Stats.serialize()` → `melee_uses`...);
##  - usos por nível: `Stats.HITS_PER_SKILL_UP` (10);
##  - bônus por nível: `Stats.SKILL_DAMAGE_PER_LEVEL` (0,02 = +2% de dano);
##  - bônus de talentos/itens: `Stats.get_mod("<trilha>_damage_pct")`;
##  - exemplo de dano: `Stats.compute_damage(100, trilha, false)` (a mesma
##    conta do jogo, sem sortear crítico).
## Quem conta os usos: `player.gd` (golpe corpo a corpo que acerta) e
## `SpellCaster.cast` (cada magia lançada conta para a `skill_track` dela).
##
## Criada pelo CharacterMenu (não tem .tscn); atualiza ao abrir a aba e
## quando uma skill sobe com a aba aberta.

const TAB_ID := "skills"
const TRACKS := ["melee", "magic", "ranged"]
const TRACK_NAMES := {"melee": "Corpo a corpo", "magic": "Magia", "ranged": "Distância"}
const TRACK_ICONS := {"melee": "iron_sword", "magic": "arcane_staff", "ranged": "elven_bow"}
const TRACK_HOW := {
	"melee": "Sobe ao acertar golpes corpo a corpo: cada golpe que atinge pelo menos um inimigo conta 1 uso (errar não conta). Magias da trilha corpo a corpo também contam.",
	"magic": "Sobe ao lançar magias: cada magia mágica lançada conta 1 uso, mesmo que erre o alvo (curas e escudos também).",
	"ranged": "Sobe ao atirar: cada flecha ou disparo (magias da trilha distância) conta 1 uso, mesmo que erre.",
}
const TRACK_COLORS := {"melee": Color(0.85, 0.35, 0.25), "magic": Color(0.4, 0.55, 1.0), "ranged": Color(0.45, 0.8, 0.35)}
const INK_GREEN := "#2e7d1f"
const INK_GOLD := "#8a5a00"
const INK_MUTED := "#6e5638"

var _summary: Label
var _cards: Dictionary = {}  # track -> {level, bar, bar_label, body}
var _footer: RichTextLabel
var _stats: Stats = null

func _init() -> void:
	name = "SkillsTab"
	add_theme_constant_override("separation", 10)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build()

func get_tab_content() -> Control:
	return self

func on_tab_shown() -> void:
	_bind()
	refresh()

func _bind() -> void:
	var player := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	var st := player.get_node_or_null("Stats") as Stats if player else null
	if st == _stats:
		return
	_stats = st
	if _stats and not _stats.skill_changed.is_connected(_on_skill_changed):
		_stats.skill_changed.connect(_on_skill_changed)

func _on_skill_changed(_track: String, _level: int) -> void:
	if is_visible_in_tree():
		refresh()

# --- Dados -------------------------------------------------------------------

## Nível, usos e progresso de uma trilha: {level, uses, into, per_level,
## bonus_pct, extra_pct, total_pct, example}.
func skill_info(track: String) -> Dictionary:
	var per_level: int = Stats.HITS_PER_SKILL_UP
	var info := {"level": 0, "uses": 0, "into": 0, "per_level": per_level,
		"bonus_pct": 0.0, "extra_pct": 0.0, "total_pct": 0.0, "example": 100}
	if _stats == null:
		return info
	var level := int(_stats.get(track + "_skill"))
	var uses := int(_stats.serialize().get(track + "_uses", 0))
	info["level"] = level
	info["uses"] = uses
	info["into"] = uses % per_level
	info["bonus_pct"] = level * Stats.SKILL_DAMAGE_PER_LEVEL * 100.0
	info["extra_pct"] = _stats.get_mod(track + "_damage_pct") * 100.0
	info["total_pct"] = float(info["bonus_pct"]) + float(info["extra_pct"])
	info["example"] = _stats.compute_damage(100, track, false)
	return info

## Ataques do player que contam para a trilha (nomes).
func _sources(track: String) -> Array[String]:
	var out: Array[String] = []
	if track == "melee":
		out.append("golpe básico")
	var ids: Array[String] = []
	var player := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	var caster := player.get_node_or_null("SpellCaster") as SpellCaster if player else null
	if caster:
		for i in SpellCaster.MAX_SLOTS:
			var sid := caster.get_spell_id(i)
			if not sid.is_empty() and not ids.has(sid):
				ids.append(sid)
	for sid in PerkSystem.known_spells():
		if not ids.has(String(sid)):
			ids.append(String(sid))
	for sid in ids:
		var sp := SpellDB.get_spell(sid)
		if String(sp.get("skill_track", "magic")) == track:
			out.append(String(sp.get("name", sid)))
	return out

# --- Montagem ----------------------------------------------------------------

func _build() -> void:
	var head := HBoxContainer.new()
	add_child(head)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "Skills de combate"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_summary = Label.new()
	_summary.theme_type_variation = &"HeaderLabel"
	_summary.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_summary)

	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 14)
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(cards)
	for track: String in TRACKS:
		cards.add_child(_build_card(track))

	var foot := PanelContainer.new()
	foot.theme_type_variation = &"InsetPanel"
	add_child(foot)
	_footer = RichTextLabel.new()
	_footer.bbcode_enabled = true
	_footer.fit_content = true
	_footer.scroll_active = false
	_footer.focus_mode = Control.FOCUS_NONE
	foot.add_child(_footer)

func _build_card(track: String) -> Control:
	var card := PanelContainer.new()
	card.name = "Card_" + track
	card.theme_type_variation = &"InsetPanel"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	v.add_child(top)
	var icon := TextureRect.new()
	icon.texture = SpriteLookup.for_item(TRACK_ICONS[track])
	icon.custom_minimum_size = Vector2(48, 48)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top.add_child(icon)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", -10)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(names)
	var name_l := Label.new()
	name_l.theme_type_variation = &"HeaderLabel"
	name_l.text = TRACK_NAMES[track]
	names.add_child(name_l)
	var level := Label.new()
	level.theme_type_variation = &"HeaderLabel"
	level.add_theme_font_size_override("font_size", 40)  # Jersey: múltiplo de 10
	names.add_child(level)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 18)
	bar.show_percentage = false
	bar.modulate = TRACK_COLORS[track]
	v.add_child(bar)
	var bar_label := Label.new()
	bar_label.theme_type_variation = &"MutedLabel"
	bar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(bar_label)
	var sep := HSeparator.new()
	v.add_child(sep)
	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.fit_content = false
	body.scroll_active = true
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.focus_mode = Control.FOCUS_NONE
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(body)
	_cards[track] = {"level": level, "bar": bar, "bar_label": bar_label, "body": body}
	return card

func refresh() -> void:
	_bind()
	if _stats:
		var cls := String(PlayerClassDB.get_class_def(GameState.player_class).get("name", GameState.player_class))
		_summary.text = "%s · Nível %d · XP %d / %d" % [cls, _stats.level, _stats.xp, _stats.xp_to_next_level()]
	else:
		_summary.text = ""
	for track: String in TRACKS:
		var info := skill_info(track)
		var c: Dictionary = _cards[track]
		(c["level"] as Label).text = "Nível %d" % int(info["level"])
		var bar: ProgressBar = c["bar"]
		bar.max_value = int(info["per_level"])
		bar.value = int(info["into"])
		(c["bar_label"] as Label).text = "%d / %d usos para o nível %d" % [int(info["into"]), int(info["per_level"]), int(info["level"]) + 1]
		var lines: Array[String] = []
		lines.append("[b]Bônus da skill:[/b] [color=%s]+%s%% de dano[/color]  [color=%s](%d × %s%%)[/color]" % [INK_GREEN, _pct(info["bonus_pct"]), INK_MUTED, int(info["level"]), _pct(Stats.SKILL_DAMAGE_PER_LEVEL * 100.0)])
		if absf(float(info["extra_pct"])) > 0.001:
			lines.append("[b]Talentos e itens:[/b] [color=%s]+%s%%[/color]" % [INK_GREEN, _pct(info["extra_pct"])])
			lines.append("[b]Total:[/b] [color=%s]+%s%% de dano[/color]" % [INK_GREEN, _pct(info["total_pct"])])
		lines.append("[color=%s]Um ataque de 100 de dano sai com [b]%d[/b] (sem crítico).[/color]" % [INK_MUTED, int(info["example"])])
		lines.append("")
		lines.append("[b]Como evolui:[/b] " + String(TRACK_HOW[track]))
		var src := _sources(track)
		lines.append("[b]Conta para esta skill:[/b] " + (", ".join(src) if not src.is_empty() else "[color=%s]nenhum ataque seu ainda[/color]" % INK_MUTED))
		(c["body"] as RichTextLabel).text = "\n".join(lines)
	_footer.text = "[center]As skills sobem [b]com o uso[/b]: a cada [b]%d usos[/b] da trilha, [b]+1 nível[/b]. Cada nível dá [color=%s][b]+%s%% de dano[/b][/color] nos ataques daquela trilha. Não há limite de nível. [color=%s](Os usos ficam salvos.)[/color][/center]" % [Stats.HITS_PER_SKILL_UP, INK_GREEN, _pct(Stats.SKILL_DAMAGE_PER_LEVEL * 100.0), INK_MUTED]

static func _pct(v: Variant) -> String:
	var f := float(v)
	if is_equal_approx(f, roundf(f)):
		return str(int(roundf(f)))
	return ("%.1f" % f).replace(".", ",")
