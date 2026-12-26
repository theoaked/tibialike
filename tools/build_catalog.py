"""Catálogo navegável do jogo (v12): todos os itens e todas as habilidades.

    python tools/build_catalog.py            # escreve docs/catalogo.html

Lê só os dados (data/*.json, data/spells/*.json, data/perks/*.json,
data/world_layout.json) e os ícones (assets/sprites/items|spells/<id>.png,
embutidos como data URI). A página é um arquivo único, sem dependências além
das fontes do Google: abas Itens / Habilidades, busca, filtros, colunas
ordenáveis e detalhes ao clicar na linha. Rodar de novo depois de mudar os
dados — o HTML é gerado, não editar à mão.
"""
from __future__ import annotations

import base64
import glob
import json
import os
import re
from collections import defaultdict

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "docs", "catalogo.html")


def load(rel: str) -> dict:
	with open(os.path.join(ROOT, rel), encoding="utf-8") as f:
		return json.load(f)


def clean(d: dict) -> dict:
	return {k: v for k, v in d.items() if not str(k).startswith("_")}


def icon(kind: str, item_id: str) -> str:
	p = os.path.join(ROOT, "assets", "sprites", kind, item_id + ".png")
	if not os.path.exists(p):
		return ""
	with open(p, "rb") as f:
		return "data:image/png;base64," + base64.b64encode(f.read()).decode()


SLOT_NAMES = {
	"ring": "Anéis",
	"weapon": "Mão principal", "shield": "Mão oposta", "armor": "Armadura", "helmet": "Elmo",
	"legs": "Calças", "boots": "Botas", "gloves": "Luvas", "shoulders": "Ombros", "belt": "Cinto",
}
TYPE_NAMES = {
	"ring": "Anel",
	"weapon": "Arma", "armor": "Armadura", "helmet": "Elmo", "shield": "Escudo", "focus": "Foco mágico",
	"potion": "Poção", "consumable": "Consumível", "material": "Material", "quest": "Missão",
	"currency": "Moeda", "food": "Comida", "misc": "Diversos",
}
RARITY = {  # id -> (nome, ordem)
	"common": ("Comum", 0), "uncommon": ("Incomum", 1), "rare": ("Raro", 2),
	"epic": ("Épico", 3), "legendary": ("Lendário", 4),
}
MOD_NAMES = {
	"cooldown_reduction_pct": "recarga das habilidades",
	"punch_damage_pct": "dano dos punhos", "punch_speed_pct": "velocidade dos punhos",
	"melee_damage_pct": "dano corpo a corpo", "ranged_damage_pct": "dano à distância",
	"magic_damage_pct": "dano mágico", "crit_chance": "chance de crítico", "move_speed_pct": "velocidade",
	"defense": "defesa", "max_hp": "vida máx.", "max_mana": "mana máx.", "max_stamina": "vigor máx.",
	"hp_regen": "vida/s", "mana_regen": "mana/s", "stamina_regen": "vigor/s",
	"damage_reduction_pct": "dano recebido", "cost_reduction_pct": "custo", "dodge_chance": "esquiva",
	"magic_power": "poder mágico",
}
ELEMENTS = {"fire": "fogo", "ice": "gelo", "lightning": "raio", "poison": "veneno", "shadow": "sombra",
	"holy": "sagrado", "nature": "natureza", "physical": "físico", "blood": "sangue"}
SKILLS = {"blades": "Lâminas", "heavy": "Armas Pesadas", "archery": "Arquearia", "unarmed": "Punhos",
	"defense": "Defesa", "stealth": "Furtividade", "elemental": "Magia Elemental", "shadow": "Magia Sombria",
	"holy": "Magia Sagrada", "nature": "Natureza"}
SPELL_TYPES = {"melee": "Corpo a corpo", "projectile": "Projétil", "area": "Área", "self_heal": "Cura",
	"buff": "Bônus", "ability": "Habilidade"}
RESOURCES = {"mana": "mana", "stamina": "vigor"}


## Mesma regra do ItemDB.tier(): campo `rarity`, depois `tier`, depois pelo valor.
def rarity_of(it: dict) -> str:
	r = it.get("rarity") or it.get("tier") or ""
	if r in RARITY:
		return r
	v = int(it.get("value", 0))
	return "common" if v <= 50 else "uncommon" if v <= 200 else "rare" if v <= 500 else "epic"


def skill_names(sk) -> str:
	ids = sk if isinstance(sk, list) else [sk]
	return " / ".join(SKILLS.get(k, k) for k in ids if k) or "—"


def pct(v: float) -> str:
	return ("+" if v > 0 else "") + num(round(v * 100, 2)) + "%"


def num(v) -> str:
	f = float(v)
	return str(int(f)) if f == int(f) else ("%.2f" % f).rstrip("0").replace(".", ",")


def mod_text(k: str, v) -> str:
	name = MOD_NAMES.get(k, k)
	if k in ("cost_reduction_pct", "damage_reduction_pct", "cooldown_reduction_pct"):
		v = -float(v)
	if k.endswith("_pct") or k in ("crit_chance", "dodge_chance"):
		return "%s %s" % (pct(float(v)), name)
	return "%s%s %s" % ("+" if float(v) >= 0 else "", num(v), name)


def effect_lines(effects: list) -> list[str]:
	out = []
	for e in effects or []:
		t = e.get("type", "")
		el = ELEMENTS.get(e.get("element", ""), e.get("element", ""))
		if t == "elemental":
			out.append("%s de dano de %s" % (pct(e.get("pct", 0)), el))
		elif t == "on_hit":
			chance = ("%s de chance: " % pct(e["chance"]).lstrip("+")) if "chance" in e else ""
			kind = e.get("kind", "")
			if kind == "burn":
				out.append("%s%s %s/s por %ss" % (chance, "veneno" if el == "veneno" else "queimadura de " + el, num(e.get("dps", 0)), num(e.get("duration", 0))))
			elif kind == "slow":
				out.append("%slentidão %s por %ss" % (chance, pct(-(1 - float(e.get("factor", 1)))), num(e.get("duration", 0))))
			elif kind == "lifesteal":
				out.append("rouba %s do dano como vida" % pct(e.get("pct", 0)).lstrip("+"))
			elif kind == "chain":
				out.append("%scorrente em %d inimigos (%s)" % (chance, int(e.get("jumps", 0)), pct(e.get("pct", 0)).lstrip("+")))
			elif kind == "crit":
				out.append("crítico %s" % pct(e.get("chance", 0)))
		elif t == "passive":
			out += [mod_text(k, v) for k, v in e.get("mods", {}).items()]
	return out


def passive_icons() -> dict:
	"""Usa a mesma associação de efeito e ícone da aba Talentos."""
	with open(os.path.join(ROOT, "scenes/ui/perk_tree.gd"), encoding="utf8") as f:
		mapping = f.read().split("const EFFECT_ICONS := {", 1)[1].split("}", 1)[0]
	return {key: icon(kind+"s", sid) for key, kind, sid in
	        re.findall(r'"(\w+)":\s*"(item|spell):(\w+)"', mapping)}


def spell_type(sp: dict) -> str:
	if "form" in sp:
		return "Transformação"
	if "summon" in sp:
		return "Invocação"
	if "pulses" in sp:
		return "Selo"
	if sp.get("script", "").endswith("/strike.gd"):
		return "Golpe"
	return SPELL_TYPES.get(sp.get("type", ""), sp.get("type", ""))


def main() -> None:
	items = clean(load("data/items.json"))
	wtypes = load("data/weapon_types.json").get("types", {})
	shops = clean(load("data/shops.json"))
	chests = clean(load("data/chests.json"))
	tiers = load("data/loot_tiers.json").get("tiers", {})
	mobs = clean(load("data/mobs.json"))
	regions = load("data/regions.json").get("regions", [])
	layout = load("data/world_layout.json")
	spells = clean(load("data/spells.json"))
	for f in sorted(glob.glob(os.path.join(ROOT, "data", "spells", "*.json"))):
		spells.update(clean(json.load(open(f, encoding="utf-8"))))
	perk_trees = clean(load("data/perks.json"))
	for f in sorted(glob.glob(os.path.join(ROOT, "data", "perks", "*.json"))):
		perk_trees.update(clean(json.load(open(f, encoding="utf-8"))))
	biome_names = {k: v.get("name", k) if isinstance(v, dict) else k for k, v in clean(layout.get("biomes", {})).items()}

	# --- onde encontrar ------------------------------------------------------
	where = defaultdict(list)  # item -> [{kind, text}]
	shop_place = {}
	for town, lst in clean(layout.get("npcs", {})).items():
		for n in lst if isinstance(lst, list) else []:
			if n.get("shop"):
				shop_place[n["shop"]] = "%s (%s)" % (n.get("name", ""), town.replace("_", " ").title())
	for sid, s in shops.items():
		for st in s.get("stock", []):
			place = shop_place.get(sid, "")
			where[st["item_id"]].append({"kind": "Loja", "text": "%s%s — %s ouro" % (s.get("name", sid), (" · " + place) if place else "", st.get("price", "?"))})
	for cid, c in chests.items():
		entries = list(c.get("items", []))
		for lst in c.get("by_class", {}).values():
			entries += lst
		seen = set()
		for e in entries:
			if e["item_id"] in seen:
				continue
			seen.add(e["item_id"])
			where[e["item_id"]].append({"kind": "Baú", "text": c.get("name", cid)})
	region_by_tier = defaultdict(list)
	for r in regions:
		if r.get("safe"):
			continue
		region_by_tier[str(int(round(float(r.get("loot_tier", 1)))))].append(r.get("name", r.get("id")))
	for tk, t in tiers.items():
		names = sorted(set(region_by_tier.get(str(tk), [])))
		label = "Saque de monstros — tier %s" % tk
		for e in t.get("items", []):
			b = e.get("biome", "")
			txt = label + ((" · " + biome_names.get(b, b)) if b else "") + (" (raro)" if e.get("rare") else "")
			where[e["item_id"]].append({"kind": "Saque", "text": txt,
				"detail": ("monstros de %s nas regiões de tier %s" % (biome_names.get(b, b), tk)) if b else ", ".join(names[:14]) + ("…" if len(names) > 14 else "")})
	for mid, m in mobs.items():
		for e in m.get("loot", []):
			if e["item_id"] != "gold_coin":
				where[e["item_id"]].append({"kind": "Monstro", "text": "%s (nível %s)" % (m.get("name", mid), m.get("level", "?"))})
	for iid, it in items.items():
		if it.get("rarity") == "legendary":
			b = it.get("biome", "")
			where[iid].append({"kind": "Lendário", "text": "Saque raro em %s (1 por save)" % biome_names.get(b, b)})

	# --- quem dá cada magia --------------------------------------------------
	spell_src = defaultdict(list)
	passives = []
	icons = passive_icons()
	with open(os.path.join(ROOT, "scenes/ui/skill_ui.gd"), encoding="utf8") as f:
		class_names = f.read().split("const CLASS_NAMES := {", 1)[1].split("}", 1)[0]
		class_names = dict(re.findall(r'"(\w+)":\s*"([^"]+)"', class_names))
	for tid, t in perk_trees.items():
		branch = (t.get("branches") or [tid])[0]
		title = t.get("name", class_names.get(tid, branch))
		if title != branch:
			branch = title + " · " + branch
		gates = sorted(t.get("gates", []), key=lambda g: g.get("row", 0))
		for nid, n in t.get("nodes", {}).items():
			if n["type"] == "passive":
				parents = [t["nodes"][r] for r in n.get("requires", [])]
				req = ", ".join(node["name"] for node in parents)
				gate = next(g for g in reversed(gates) if g["row"] <= n["row"])
				desc = n.get("description", "")
				image = next((icons[k] for k in n["effects"] if icons.get(k)), "")
				if not image:
					image = next((icon("spells", p["spell"]) for p in parents if p.get("spell")), "")
				name = n["name"]
				if "technique_cooldown_pct" in n["effects"]:
					name += " · " + req
				parts = [gate["name"], "%s pts no ramo" % gate["points"],
				         "nível %s" % n.get("min_level", 1), "até rank %s" % n["max_rank"]]
				if req:
					parts.append("requer " + req)
				passives.append(dict(id="perk_"+nid, name=name, icon=image, type="Passiva",
					skill=skill_names(n["skill"]), cost="%d pt/rank" % n["cost"], cost_n=n["cost"],
					cd=0, damage="", desc=desc, bow=False,
					src=[dict(kind="Árvore", text="Ramo " + branch, detail=" · ".join(parts))]))
				continue
			if n.get("spell"):
				req = ", ".join(t["nodes"][r].get("name", r) for r in n.get("requires", []) if r in t["nodes"])
				# v14: camada (portão), custo por rank, rank máximo e escala por rank.
				gate = None
				for g in gates:
					if g.get("row", 0) <= n.get("row", 0):
						gate = g
				parts = ["nível %s" % n.get("min_level", 1)]
				if gate and gate.get("points", 0) > 0:
					parts.append("camada %s (%s pts no ramo)" % (gate.get("name", "?"), gate["points"]))
				parts.append("%s pt/rank, até rank %s" % (n.get("cost", 1), n.get("max_rank", 1)))
				sc = n.get("rank_scaling") or {}
				sc_txt = []
				if sc.get("power_pct"):
					sc_txt.append("%s poder" % pct(sc["power_pct"]))
				if sc.get("duration_pct"):
					sc_txt.append("%s duração" % pct(sc["duration_pct"]))
				if sc.get("cooldown_pct"):
					sc_txt.append("%s recarga" % pct(sc["cooldown_pct"]))
				if sc_txt:
					parts.append("por rank extra: " + ", ".join(sc_txt))
				satellites = [leaf["name"] for leaf in t["nodes"].values()
				              if leaf["type"] == "passive" and nid in leaf.get("requires", [])]
				if satellites:
					parts.append("passivas vinculadas · " + ", ".join(satellites))
				spell_src[n["spell"]].append({"kind": "Árvore", "text": "Ramo %s" % branch,
					"detail": ", ".join(parts) + ((" · depois de " + req) if req else "")})
	for iid, it in items.items():
		for sid in (it.get("equip") or {}).get("grants_spells", []):
			kind = "Anel" if it["equip"]["slot"] == "ring" else "Foco"
			spell_src[sid].append({"kind": kind, "text": "%s (equipado)" % it.get("name", iid)})
	loadout = load("data/classes.json")["adventurer"].get("known_spells", [])
	for sid, sp in spells.items():
		if sp.get("basic") or sid in loadout:
			spell_src[sid].append({"kind": "Básico", "text": "Ataque padrão de qualquer personagem"})

	# --- linhas --------------------------------------------------------------
	item_rows = []
	for iid, it in items.items():
		eq = it.get("equip") or {}
		wt = wtypes.get(eq.get("weapon_type", ""), {})
		stats = []
		for k, v in it.get("use_effect", {}).items():
			stats.append("restaura %s %s" % (v, {"heal":"vida", "mana":"mana", "stamina":"vigor"}.get(k, k)))
		if eq.get("attack"):
			stats.append("ataque %s" % eq["attack"])
		if eq.get("defense"):
			stats.append("defesa %s" % eq["defense"])
		if eq.get("magic_power"):
			stats.append("poder mágico %s" % eq["magic_power"])
		for k, v in eq.items():
			if k in MOD_NAMES and k not in ("defense", "magic_power"):
				stats.append(mod_text(k, v))
		for k, v in (eq.get("mods") or {}).items():
			stats.append(mod_text(k, v))
		if it.get("heal") or it.get("restore"):
			r = it.get("restore") or {}
			stats += ["restaura %s %s" % (v, {"hp": "vida", "mana": "mana", "stamina": "vigor"}.get(k, k)) for k, v in r.items()]
			if it.get("heal"):
				stats.append("cura %s" % it["heal"])
		wt_info = []
		if wt:
			if wt.get("slot") == "weapon":
				wt_info.append("%s · %d mão%s" % (wt.get("name", ""), int(wt.get("hands", 1)), "s" if int(wt.get("hands", 1)) > 1 else ""))
			else:
				wt_info.append("%s · mão oposta" % wt.get("name", ""))
			if wt.get("cooldown"):
				wt_info.append("golpe a cada %ss" % num(wt["cooldown"]))
			if wt.get("crit_chance"):
				wt_info.append("crítico %s" % pct(wt["crit_chance"]))
			if wt.get("move_speed_pct"):
				wt_info.append("andar %s" % pct(wt["move_speed_pct"]))
			if wt.get("reach"):
				wt_info.append("alcance %s tiles" % wt["reach"])
			if wt.get("stun_chance"):
				wt_info.append("%s de atordoar" % pct(wt["stun_chance"]).lstrip("+"))
		rar = rarity_of(it)
		slot = eq.get("slot", "")
		if slot == "ring":
			wt_info.append("Pode ocupar qualquer um dos dois espaços de anel.")
		item_rows.append({
			"id": iid, "name": it.get("name", iid), "icon": icon("items", iid),
			"cat": SLOT_NAMES.get(slot) or TYPE_NAMES.get(it.get("type", ""), (it.get("type") or "Diversos").title()),
			"equip": bool(slot), "slot": slot,
			"type": wt.get("name", "") or TYPE_NAMES.get(it.get("type", ""), it.get("type", "")),
			"skill": skill_names(eq.get("skill", "")) if eq.get("skill") else "",
			"stats": stats, "wt": wt_info, "effects": effect_lines(it.get("effects", [])),
			"spells": [spells.get(s, {}).get("name", s) for s in eq.get("grants_spells", [])],
			"power": int(eq.get("attack", 0)) + int(eq.get("defense", 0)) + int(eq.get("magic_power", 0)),
			"rarity": rar, "rarity_name": RARITY[rar][0], "rarity_order": RARITY[rar][1],
			"value": int(it.get("value", 0)), "desc": it.get("description", ""), "lore": it.get("lore", ""),
			"biome": biome_names.get(it.get("biome", ""), ""),
			"where": where.get(iid, []),
		})
	item_rows.sort(key=lambda r: (r["cat"], -r["rarity_order"], r["name"]))

	spell_rows = []
	for sid, sp in spells.items():
		cost = sp.get("cost", 0)
		spell_rows.append({
			"id": sid, "name": sp.get("name", sid), "icon": icon("spells", sid),
			"type": spell_type(sp),
			"skill": skill_names(sp.get("skill", "")),
			"cost": ("%s %s" % (cost, RESOURCES.get(sp.get("resource", ""), sp.get("resource", "")))) if cost else "grátis",
			"cost_n": float(cost or 0), "cd": float(sp.get("cooldown", 0) or 0),
			"damage": sp.get("damage", ""), "desc": sp.get("description", ""),
			"bow": "bow" in (sp.get("requires_weapon") or []),
			"src": spell_src.get(sid, []),
		})
	spell_rows.extend(passives)
	spell_rows.sort(key=lambda r: (r["type"] == "Passiva", r["name"]))

	data = json.dumps({"items": item_rows, "spells": spell_rows}, ensure_ascii=False, separators=(",", ":"))
	with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "catalog_template.html"), encoding="utf-8") as f:
		html = f.read()
	html = html.replace("/*__DATA__*/null", data.replace("</", "<\\/"))
	with open(OUT, "w", encoding="utf-8", newline="\n") as f:
		f.write(html)
	print("catálogo: %d itens, %d habilidades -> %s (%d KB)" % (len(item_rows), len(spell_rows), OUT, len(html) // 1024))


if __name__ == "__main__":
	main()
