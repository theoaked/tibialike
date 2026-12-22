extends Node
class_name SpellCaster
## Componente que lança magias/ranged do dono. Filho de uma entidade que
## tenha um `Stats` irmão. Mantém cooldowns por slot e despacha pelo
## `type` da spell (`projectile` | `self_heal` | `area` | `buff`).
##
## Slots e tecla são configurados via `loadout` (array de spell_id, ordem).
## O dono lê o input e chama `cast(slot)`. A direção sai de
## `dono.get_aim_direction()` se existir (player: mouse, analógico direito
## ou última direção de movimento), senão do dono em direção ao mouse.
##
## O loadout é a BARRA (5 slots). As magias conhecidas vêm da classe + perks
## ativos (PerkSystem.known_spells); comprar um perk ativo chama
## `learn_spell` (primeiro slot vazio) ou, com a barra cheia, a UI da árvore
## usa `set_slot` pra substituir. O loadout vai no save.
##
## Se o dono tiver um `Equipment` irmão, os bônus entram no dano/cura:
## `magic_power` soma em magias da trilha magic (dano e cura); `attack`
## soma nas trilhas melee/ranged (ver Equipment.get_attack). Modificadores
## do Stats (perks/buffs) entram via Stats.compute_damage e cost_multiplier.

const PROJECTILE_SCENE := preload("res://scenes/combat/projectile.tscn")
## Quantidade de slots da barra (teclas 1..MAX_SLOTS no Input Map).
const MAX_SLOTS := 5
## Distância padrão do alvo de magias `at_aim` quando a mira não é o mouse.
const DEFAULT_AIM_DISTANCE := 150.0

@export var loadout: Array[String] = ["magic_bolt", "arrow_shot", "heal_self", "", ""]

# Cooldown atual por slot (segundos restantes).
var _cooldowns: Array[float] = []

func _ready() -> void:
	set_loadout(loadout)

## Substitui o loadout em runtime (ex: aplicação de classe) e zera todos os
## cooldowns. Slots com string vazia ficam reservados mas não disparam.
## Sempre normaliza pra MAX_SLOTS entradas (completa com "" ou corta).
func set_loadout(new_loadout: Array[String]) -> void:
	var normalized: Array[String] = []
	for i in MAX_SLOTS:
		normalized.append(new_loadout[i] if i < new_loadout.size() else "")
	loadout = normalized
	_cooldowns.resize(loadout.size())
	for i in loadout.size():
		_cooldowns[i] = 0.0

## Magia está na barra?
func knows_spell(spell_id: String) -> bool:
	return loadout.has(spell_id)

func has_free_slot() -> bool:
	return loadout.has("")

## Coloca a magia no primeiro slot vazio. Retorna false (e avisa via toast,
## a menos que `silent`) se a magia não existe, a classe não pode usá-la,
## já está na barra ou a barra está cheia. Sucesso sempre avisa.
func learn_spell(spell_id: String, silent: bool = false) -> bool:
	if not SpellDB.has_spell(spell_id):
		push_warning("SpellCaster.learn_spell: spell_id desconhecido: %s" % spell_id)
		return false
	var spell_name := String(SpellDB.get_spell(spell_id).get("name", spell_id))
	if knows_spell(spell_id):
		if not silent:
			EventBus.toast_requested.emit("%s já está na barra." % spell_name)
		return false
	if not SpellDB.class_can_learn(spell_id, GameState.player_class):
		if not silent:
			EventBus.toast_requested.emit("Sua classe não pode aprender %s." % spell_name)
		return false
	var slot := loadout.find("")
	if slot == -1:
		if not silent:
			EventBus.toast_requested.emit("Barra de magias cheia.")
		return false
	set_slot(slot, spell_id)
	EventBus.toast_requested.emit("Nova magia: %s (slot %d)" % [spell_name, slot + 1])
	EventBus.spell_learned.emit(spell_id)
	return true

## Põe `spell_id` (ou "" pra esvaziar) no slot. Se a magia já estava em
## outro slot, os dois trocam (assim a barra nunca tem duplicata).
## Emite loadout_changed.
func set_slot(slot: int, spell_id: String) -> void:
	if slot < 0 or slot >= loadout.size():
		return
	var prev := loadout.find(spell_id) if not spell_id.is_empty() else -1
	if prev != -1 and prev != slot:
		loadout[prev] = loadout[slot]
		_cooldowns[prev] = _cooldowns[slot]
	loadout[slot] = spell_id
	_cooldowns[slot] = 0.0
	EventBus.loadout_changed.emit()

## Troca dois slots de lugar (reorganizar a barra).
func swap_slots(a: int, b: int) -> void:
	if a == b or a < 0 or b < 0 or a >= loadout.size() or b >= loadout.size():
		return
	var tmp := loadout[a]
	loadout[a] = loadout[b]
	loadout[b] = tmp
	var cd := _cooldowns[a]
	_cooldowns[a] = _cooldowns[b]
	_cooldowns[b] = cd
	EventBus.loadout_changed.emit()

func _process(delta: float) -> void:
	for i in _cooldowns.size():
		if _cooldowns[i] > 0.0:
			_cooldowns[i] = maxf(0.0, _cooldowns[i] - delta)

func get_cooldown(slot: int) -> float:
	if slot < 0 or slot >= _cooldowns.size():
		return 0.0
	return _cooldowns[slot]

func get_spell_id(slot: int) -> String:
	if slot < 0 or slot >= loadout.size():
		return ""
	return loadout[slot]

## Custo efetivo (com redução de custo dos perks) — usado também pela UI.
func effective_cost(spell: Dictionary) -> float:
	var stats := get_parent().get_node_or_null("Stats") as Stats
	var mult := stats.cost_multiplier() if stats else 1.0
	return float(spell.get("cost", 0)) * mult

## Tenta lançar a spell do slot. Retorna false se em cooldown ou recurso
## insuficiente.
func cast(slot: int) -> bool:
	if slot < 0 or slot >= loadout.size():
		return false
	if _cooldowns[slot] > 0.0:
		return false
	var spell_id := loadout[slot]
	if spell_id.is_empty():
		return false
	var spell := SpellDB.get_spell(spell_id)
	if spell.is_empty():
		return false
	var owner_node := get_parent()
	var stats: Stats = owner_node.get_node_or_null("Stats") as Stats
	if stats == null:
		push_warning("SpellCaster: dono sem Stats irmão.")
		return false
	if not _spend_resource(stats, String(spell.get("resource", "mana")), effective_cost(spell)):
		return false
	_cooldowns[slot] = float(spell.get("cooldown", 0.5))
	var track := String(spell.get("skill_track", "magic"))
	stats.register_skill_use(track)
	var dir := _aim_direction(owner_node)
	match String(spell.get("type", "")):
		"projectile":
			_cast_projectile(spell, owner_node, stats, dir)
		"self_heal":
			_cast_self_heal(spell, stats)
		"area":
			_cast_area(spell, owner_node, stats, dir)
		"buff":
			_cast_buff(spell, owner_node, stats)
		_:
			push_warning("SpellCaster: type desconhecido em %s" % spell_id)
	_play_visual(owner_node, track, String(spell.get("type", "")), dir)
	# Efeito de conjuração (círculo/brilho no conjurador) — só visual.
	VFX.spawn(VFX.spell_vfx(spell, "cast"), (owner_node as Node2D).global_position, {"dir": dir, "target": owner_node})
	EventBus.spell_cast.emit(spell_id, owner_node)
	return true

## Animação do dono (CharacterVisual, se existir): arco/flecha = shoot,
## golpe (trilha melee, área/projétil) = attack, resto (inclusive buffs da
## trilha melee, ex: Grito de Guerra / Pele de Ferro) = cast.
func _play_visual(owner_node: Node, track: String, type: String, dir: Vector2) -> void:
	var visual := owner_node.get_node_or_null("Visual")
	if visual == null:
		return
	var method := "play_cast"
	if track == "ranged" and type == "projectile":
		method = "play_shoot"
	elif track == "melee" and type in ["area", "projectile"]:
		method = "play_attack"
	if visual.has_method(method):
		visual.call(method, dir)

func _aim_direction(owner_node: Node) -> Vector2:
	if owner_node.has_method("get_aim_direction"):
		var d: Vector2 = owner_node.get_aim_direction()
		if d.length() > 0.001:
			return d.normalized()
	var origin: Vector2 = (owner_node as Node2D).global_position
	var direction: Vector2 = owner_node.get_global_mouse_position() - origin
	if direction.length() < 1.0:
		direction = Vector2.RIGHT
	return direction.normalized()

func _spend_resource(stats: Stats, resource: String, cost: float) -> bool:
	match resource:
		"mana": return stats.spend_mana(cost)
		"stamina": return stats.spend_stamina(cost)
	return false

## Projétil. Opcionais: `count` + `spread_deg` (leque, ex: Tiro Triplo),
## `fx` (sprite de outro id), `slow`, `bonus_vs`.
func _cast_projectile(spell: Dictionary, owner_node: Node, stats: Stats, direction: Vector2) -> void:
	var origin: Vector2 = (owner_node as Node2D).global_position
	var color_arr: Array = spell.get("color", [1.0, 1.0, 1.0])
	var color := Color(color_arr[0], color_arr[1], color_arr[2])
	var count := maxi(1, int(spell.get("count", 1)))
	var spread := deg_to_rad(float(spell.get("spread_deg", 0.0)))
	for i in count:
		var offset := 0.0
		if count > 1:
			offset = spread * (float(i) - float(count - 1) / 2.0)
		var damage := _spell_damage(spell, stats)
		var proj := PROJECTILE_SCENE.instantiate() as Projectile
		# Visual: rastro/impacto do campo `vfx` e se este dano foi crítico
		# (o número flutuante sai no acerto, bem depois do sorteio).
		proj.vfx = spell.get("vfx", {})
		proj.crit = stats.last_hit_crit
		proj.global_position = origin
		proj.setup(direction.rotated(offset), damage, float(spell.get("speed", 300)), float(spell.get("range", 300)), owner_node, color)
		# Efeitos extras opcionais (ice_lance / holy_arrow).
		var slow: Dictionary = spell.get("slow", {})
		if not slow.is_empty():
			proj.slow_factor = float(slow.get("factor", 1.0))
			proj.slow_duration = float(slow.get("duration", 0.0))
		proj.bonus_vs = spell.get("bonus_vs", {})
		proj.fx_id = String(spell.get("fx", ""))
		owner_node.get_tree().current_scene.add_child(proj)

func _cast_self_heal(spell: Dictionary, stats: Stats) -> void:
	# Poder mágico do equipamento também fortalece curas.
	stats.heal(int(spell.get("amount", 0)) + _magic_power())
	var who := stats.get_parent() as Node2D
	if who:
		VFX.spawn(VFX.spell_vfx(spell, "self"), who.global_position, {"target": who})

## Dano em área. Padrão: ao redor do dono (Redemoinho). Com `"at_aim": true`
## o centro é o ponto mirado (Meteoro, Chuva de Flechas), limitado a `range`.
## Acerta todos os inimigos do grupo "enemy" dentro de `radius` — por
## distância, sem física. `slow` opcional deixa os atingidos lentos.
## `impact_delay` (s) opcional: o dano espera a queda visual (meteoro cai
## ~0,35 s) — quem estiver no raio NA HORA do impacto é atingido. O timer
## pausa junto com o jogo; troca de mapa no meio (VFX.map_serial) cancela.
func _cast_area(spell: Dictionary, owner_node: Node, stats: Stats, direction: Vector2) -> void:
	var origin: Vector2 = (owner_node as Node2D).global_position
	if bool(spell.get("at_aim", false)):
		origin = _aim_point(owner_node, origin, direction, float(spell.get("range", 200)))
	var radius := float(spell.get("radius", 64))
	var delay := float(spell.get("impact_delay", 0.0))
	if delay > 0.0:
		# Conectado a um método deste nó: se o player sumir, a conexão cai junto.
		var timer := get_tree().create_timer(delay, false)
		timer.timeout.connect(_area_impact.bind(spell, origin, radius, VFX.map_serial()))
	else:
		_apply_area_damage(spell, owner_node, stats, origin, radius)
	# Visual da área: efeito do campo `vfx.area`; sem ele, o anel simples.
	if VFX.spawn(VFX.spell_vfx(spell, "area"), origin, {"radius": radius, "dir": direction}) != null:
		return
	var color_arr: Array = spell.get("color", [1.0, 1.0, 1.0])
	var fx := AreaFX.new()
	fx.global_position = origin
	fx.radius = radius
	fx.color = Color(color_arr[0], color_arr[1], color_arr[2])
	owner_node.get_tree().current_scene.add_child(fx)

## Impacto atrasado (`impact_delay`): só aplica se ainda estamos no mesmo
## mapa e o dono continua vivo na árvore.
func _area_impact(spell: Dictionary, origin: Vector2, radius: float, serial: int) -> void:
	if serial != VFX.map_serial() or not is_inside_tree():
		return
	var owner_node := get_parent()
	if owner_node == null:
		return
	var stats := owner_node.get_node_or_null("Stats") as Stats
	if stats == null or stats.is_dead:
		return
	_apply_area_damage(spell, owner_node, stats, origin, radius)

func _apply_area_damage(spell: Dictionary, owner_node: Node, stats: Stats, origin: Vector2, radius: float) -> void:
	var slow: Dictionary = spell.get("slow", {})
	var status_fx := VFX.spell_vfx(spell, "status")
	for enemy in owner_node.get_tree().get_nodes_in_group("enemy"):
		if not (enemy is Node2D) or not is_instance_valid(enemy) or not enemy.has_node("Stats"):
			continue
		var est := enemy.get_node("Stats") as Stats
		if est.is_dead:
			continue
		if (enemy as Node2D).global_position.distance_to(origin) <= radius:
			var dmg := _spell_damage(spell, stats)
			# Crítico sorteado por alvo (o número usa o desta conta, não o
			# do último alvo da corrente). v7: efeitos dos itens equipados
			# (elemental/on_hit dos lendários), igual ao melee e ao projétil.
			VFX.mark_hit_crit(enemy, stats.last_hit_crit)
			ItemEffects.deal_hit(owner_node, enemy, dmg)
			if not slow.is_empty() and enemy.has_method("apply_slow"):
				enemy.apply_slow(float(slow.get("factor", 1.0)), float(slow.get("duration", 0.0)))
				VFX.spawn(status_fx, (enemy as Node2D).global_position, {"target": enemy, "duration": float(slow.get("duration", 0.0))})

## Ponto mirado pra magias `at_aim`: `dono.get_aim_point(range)` se existir,
## senão `DEFAULT_AIM_DISTANCE` na direção da mira.
func _aim_point(owner_node: Node, origin: Vector2, direction: Vector2, max_range: float) -> Vector2:
	if owner_node.has_method("get_aim_point"):
		return owner_node.get_aim_point(max_range)
	return origin + direction * minf(max_range, DEFAULT_AIM_DISTANCE)

## Buff temporário no próprio dono: o bloco `buff` tem `duration` e chaves
## de modificador do Stats (ex: `defense`, `melee_damage_pct`).
func _cast_buff(spell: Dictionary, owner_node: Node, stats: Stats) -> void:
	var buff: Dictionary = spell.get("buff", {}).duplicate()
	var duration := float(buff.get("duration", 5.0))
	buff.erase("duration")
	stats.add_timed_modifier(buff, duration)
	# Aura enquanto o buff durar (some quando o modificador expira).
	var aura := VFX.spawn(VFX.spell_vfx(spell, "aura"), (owner_node as Node2D).global_position,
		{"target": owner_node, "duration": duration, "mods": buff})
	if aura != null:
		EventBus.toast_requested.emit("%s (%ds)" % [String(spell.get("name", "Buff")), int(duration)])
		return
	var color_arr: Array = spell.get("color", [1.0, 1.0, 1.0])
	var fx := AreaFX.new()
	fx.global_position = (owner_node as Node2D).global_position
	fx.radius = 28.0
	fx.duration = 0.4
	fx.color = Color(color_arr[0], color_arr[1], color_arr[2])
	owner_node.get_tree().current_scene.add_child(fx)
	EventBus.toast_requested.emit("%s (%ds)" % [String(spell.get("name", "Buff")), int(duration)])

## Dano final de uma spell: base + bônus do equipamento da trilha, depois
## multiplicado pelo skill e modificadores (Stats.compute_damage).
func _spell_damage(spell: Dictionary, stats: Stats) -> int:
	var track := String(spell.get("skill_track", "magic"))
	var base := int(spell.get("damage", 0))
	var equipment := get_parent().get_node_or_null("Equipment") as Equipment
	if equipment:
		if track == "magic":
			base += equipment.get_magic_power()
		else:
			base += equipment.get_attack(track)
	return stats.compute_damage(base, track)

func _magic_power() -> int:
	var equipment := get_parent().get_node_or_null("Equipment") as Equipment
	return equipment.get_magic_power() if equipment else 0

func serialize() -> Dictionary:
	return {"loadout": loadout.duplicate()}

func deserialize(data: Dictionary) -> void:
	if not data.has("loadout"):
		return
	var restored: Array[String] = []
	for s in data["loadout"]:
		var spell_id := String(s)
		# Spell removida do spells.json desde o save vira slot vazio.
		restored.append(spell_id if SpellDB.has_spell(spell_id) else "")
	set_loadout(restored)
	EventBus.loadout_changed.emit()
