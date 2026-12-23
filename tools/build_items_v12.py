"""Variedade de itens da v12 (Agente I, fase 2) — dados + arte + distribuição.

    python tools/build_items_v12.py [--cands <pasta>] [--no-art] [--preview <pasta>]

Uma tabela (ITEMS, abaixo) gera TUDO o que os itens novos precisam:
  - data/items.json: as entradas (no fim do arquivo, no estilo do arquivo:
    tab, CRLF, `equip` numa linha). Atributos saem do slot/tipo, do tier
    (1..5 = tier de loot da região) e da raridade (tabelas STATS); efeitos
    extras vêm da coluna `fx`;
  - arte: por COR com o gerador tools/build_item_variants.py (ícone 32x32 +
    camada plb_<id> do boneco + _back/_off quando a base tem). Itens com
    `icon` usam um ícone de forma nova do lote PixelLab de 2026-12-23
    (objeto 4799bc80-c277-4c66-8957-ecbb1312031e, 64 candidatos 32x32,
    10 gerações): o candidato cNN.png vem da pasta `--cands` e a camada do
    boneco é a da base `layer` recolorida;
  - tools/item_variants.json (especificação de cada variação, para refazer
    só a arte com o gerador) e data/appearance.json (`pl`/`pl_off`);
  - distribuição: data/shops.json (comum/incomum do bioma nas lojas do
    bioma; raro e épico só em baú/loot), data/chests.json (baús das masmorras do bioma)
    e data/loot_tiers.json (tier do item, com `"biome"` = só cai em região
    daquele bioma; ver WorldRegions.roll_tier_loot).

Rodar de novo é seguro: as entradas geradas são trocadas no lugar (os ids
da tabela são removidos antes de reinserir). Requer Pillow.
"""
from __future__ import annotations

import json
import os
import re
import shutil
import sys

TOOLS = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(TOOLS)
sys.path.insert(0, TOOLS)
import build_item_variants as biv  # noqa: E402

DATA = os.path.join(ROOT, "data")

# ---------------------------------------------------------------------------
# Rampas (escuro -> claro) por material/bioma
# ---------------------------------------------------------------------------
R = {
	# floresta
	"DEER": ["#2a1a10", "#4a3020", "#6e4c30", "#94704a", "#c0a070", "#e0c898"],
	"MOSS": ["#142010", "#24381a", "#3a5a26", "#5a7e36", "#86a850", "#bcd488"],
	"OAK": ["#24160c", "#3e2a16", "#5e4024", "#84603a", "#ab8456", "#d2b080"],
	"THORN": ["#10180e", "#1e2e1a", "#2e4a28", "#4a6a34", "#76924a", "#a8c070"],
	"AMBER": ["#2a1606", "#5a300a", "#8a5410", "#c08020", "#e8b048", "#ffe090"],
	"WOLF": ["#1c1c20", "#34363c", "#50545c", "#747a82", "#a0a6ae", "#d0d4d8"],
	"MOSSIRON": ["#1a2018", "#2e3a2a", "#4a5a40", "#6e7e5e", "#9aa888", "#c8d0b8"],
	# planícies
	"WHEAT": ["#2e220e", "#54401a", "#7e6428", "#a88a3c", "#d0b45a", "#f0dc90"],
	"ASH": ["#1a1a1c", "#2e2e32", "#46464c", "#64646a", "#8c8c92", "#bcbcc0"],
	"CRIMSON": ["#200a0a", "#421414", "#6a2020", "#943028", "#c0503a", "#e88a6a"],
	"BRONZE": ["#24140a", "#4a2c12", "#74461c", "#a0682a", "#c8923e", "#ecc070"],
	"RAVEN": ["#0e0e16", "#1c1c2a", "#2c2c42", "#42425e", "#62627e", "#9090aa"],
	"STORM": ["#0e1028", "#1c2048", "#2c3470", "#404c98", "#6476c0", "#a0b0e8"],
	# deserto
	"SAND": ["#3a2814", "#604424", "#8a6638", "#b48c52", "#d8b878", "#f4e0b0"],
	"SUN": ["#3a1e04", "#6e3a08", "#a4600c", "#d89018", "#f4c040", "#fff0a0"],
	"SCORP": ["#1a0a08", "#381610", "#5a2618", "#7e3a22", "#a85a34", "#d08a58"],
	"SCARAB": ["#081a1a", "#10302e", "#1a4c46", "#287068", "#40a090", "#8ad8c0"],
	"STEEL": ["#24282e", "#40464e", "#626a74", "#8a929c", "#b8c0c8", "#eef2f6"],
	# neve
	"GLACIAL": ["#14243a", "#24405e", "#3a6688", "#5c92b4", "#94c4e0", "#d8f0ff"],
	"FROST": ["#2a3440", "#4a5868", "#708090", "#98aab8", "#c8d6e0", "#f4fbff"],
	"YETI": ["#3a3a40", "#5e6068", "#8a8e96", "#b4b8be", "#dadde0", "#ffffff"],
	"RUNIC": ["#0c1424", "#18283e", "#283e5c", "#3a5a80", "#5a84a8", "#8ab8d8"],
	# cataclismo
	"OBSIDIAN": ["#0c0814", "#1a1426", "#2c2240", "#44365e", "#6a5a8a", "#b0a0d8"],
	"MAGMA": ["#1a0604", "#3e0c06", "#7a1a08", "#c03a0c", "#f07a1a", "#ffd060"],
	"STAR": ["#141020", "#2a2444", "#4a4470", "#7a74a8", "#b4b0dc", "#f0ecff"],
	"VOID": ["#0a0410", "#1e0a30", "#3a1258", "#5e2088", "#8a40c0", "#c890ff"],
	"MAGMAROCK": ["#100806", "#2a0e08", "#4a1a0e", "#8a2a10", "#e05a14", "#ffb040"],
	"CINDER": ["#100c0a", "#241c18", "#3c2e26", "#5a4436", "#7e5c44", "#a88060"],
}

BIOME_SHOPS = {
	# bioma -> {categoria: [lojas]}; categoria = forge (armas e metal),
	# general (couro/pano), magic (foco, varinha, cajado, tecido mágico)
	"forest": {"forge": ["blacksmith_shop"], "general": ["general_store"], "magic": ["mage_shop"], "village": ["vila_floresta"]},
	"plains": {"forge": ["altarrubra_forja"], "armory": ["porto_armas"], "general": ["porto_armas"], "magic": ["altarrubra_botica", "porto_ervas"], "village": ["vila_planicies"]},
	"desert": {"forge": ["solmorto_forja"], "general": ["vila_deserto"], "magic": ["solmorto_alquimia"], "village": ["vila_deserto"]},
	"snow": {"forge": ["fortefrio_forja"], "general": ["vila_neve"], "magic": ["fortefrio_runas"], "village": ["vila_neve"]},
	"cataclysm": {},
}
## Baús das masmorras por bioma (itens novos entram no `items` do baú).
BIOME_CHESTS = {
	"forest": ["crypt_reward", "dg_raizes_reward", "dg_mina_reward"],
	"plains": ["dg_catacumbas_reward", "dg_forte_reward", "dg_farol_reward"],
	"desert": ["dg_tumba_reward", "dg_ninho_reward"],
	"snow": ["dg_cripta_gelo_reward", "dg_wyrm_reward"],
	"cataclysm": ["dg_coracao_reward", "dg_abismo_reward", "cave_reward"],
}
RARITIES = ["common", "uncommon", "rare", "epic"]
## Raro e épico só em baú/loot (lojas já são grandes; o raro fica especial).
SHOP_RARITIES = ["common", "uncommon"]
VALUE = [30, 160, 420, 850, 1500]
VALUE_MULT = {"common": 0.8, "uncommon": 1.0, "rare": 1.35, "epic": 1.9}
LOOT_WEIGHT = {"common": 0.35, "uncommon": 0.25, "rare": 0.15, "epic": 0.06}
## Soma máxima dos pesos dos itens novos de um bioma num tier do loot
## (os itens antigos do tier somam ~10 de peso raro).
LOOT_BIOME_TOTAL = 3.0
BONUS = {"common": 0, "uncommon": 0, "rare": 1, "epic": 2}

# ---------------------------------------------------------------------------
# Atributos por slot/tipo e tier (índice 0 = tier 1)
# ---------------------------------------------------------------------------
WATK = {
	"dagger": [4, 7, 10, 12, 14], "sword": [4, 7, 10, 12, 14], "katana": [6, 8, 10, 12, 14],
	"spear": [4, 8, 10, 12, 14], "axe": [4, 8, 11, 13, 15], "longsword": [6, 10, 12, 14, 15],
	"greataxe": [6, 10, 12, 14, 15], "warhammer": [5, 10, 12, 14, 15], "bow": [5, 8, 10, 12, 13],
	"mace": [4, 7, 10, 12, 14],  # v14 (Agente G): martelo de uma mão
}
MELEE_CAP = 17   # o lendário corpo a corpo mais fraco tem 18
BOW_CAP = 14     # o arco lendário mais fraco tem 15
MAGIC_CAP = 16   # o cajado lendário mais fraco tem 17
ARMOR_CAP = 14   # a armadura lendária mais fraca soma 15
HELMET_CAP = 5   # o elmo lendário mais fraco soma 6
SHIELD_CAP = 7   # a Égide da Aurora tem 8


def stats(kind: str, tier: int, rarity: str) -> tuple[dict, dict]:
	"""-> (equip sem slot, mods passivos base)."""
	t = tier - 1
	b = BONUS[rarity]
	slot, _, sub = kind.partition(":")
	eq: dict = {}
	mods: dict = {}
	if slot == "w":
		if sub == "wand":
			eq = {"attack": [1, 1, 2, 2, 3][t], "magic_power": min(MAGIC_CAP, [3, 5, 7, 9, 11][t] + b)}
		elif sub == "staff":
			eq = {"attack": [1, 2, 2, 3, 3][t], "magic_power": min(MAGIC_CAP, [5, 8, 10, 12, 13][t] + b)}
		elif sub == "bow":
			eq = {"attack": min(BOW_CAP, WATK["bow"][t] + b), "ranged": True}
		else:
			eq = {"attack": min(MELEE_CAP, WATK[sub][t] + b)}
	elif slot == "sh":
		if sub == "shield":
			eq = {"defense": min(SHIELD_CAP, [2, 3, 4, 5, 6][t] + min(b, 1))}
		elif sub == "heavy_shield":
			eq = {"defense": [7, 8, 9, 10, 11][t] + b}
		else:  # focus
			eq = {"magic_power": [2, 4, 5, 6, 7][t] + b}
	elif slot == "armor":
		if sub == "robe":
			eq = {"defense": [1, 2, 3, 4, 4][t] + min(b, 1), "magic_power": [3, 5, 6, 7, 8][t] + (1 if b == 2 else 0)}
		else:
			d = ([4, 7, 9, 10, 11] if sub == "heavy" else [3, 5, 7, 8, 9])[t] + b
			eq = {"defense": min(ARMOR_CAP, d)}
	elif slot == "helmet":
		if sub == "hat":
			eq = {"defense": 1, "magic_power": min(HELMET_CAP - 1, [2, 2, 3, 3, 3][t] + (1 if b == 2 else 0))}
		else:
			d = ([1, 2, 3, 3, 4] if sub == "heavy" else [1, 1, 2, 2, 3])[t] + (1 if b == 2 else 0)
			eq = {"defense": min(HELMET_CAP, d)}
	elif slot == "legs":
		if sub == "cloth":
			eq = {"defense": [1, 1, 2, 2, 3][t], "magic_power": [1, 2, 2, 3, 4][t] + min(b, 1)}
		else:
			eq = {"defense": ([2, 3, 4, 5, 6] if sub == "heavy" else [1, 2, 3, 4, 4])[t] + min(b, 1)}
	elif slot == "boots":
		eq = {"defense": ([1, 2, 3, 4, 4] if sub == "heavy" else [1, 1, 2, 3, 3])[t] + min(b, 1)}
		mods = {"move_speed_pct": 0.01 if sub == "heavy" else 0.03}
	elif slot == "gloves":
		if sub == "silk":
			eq = {"defense": [1, 1, 1, 2, 2][t], "magic_power": [2, 3, 4, 5, 6][t] + min(b, 1)}
			mods = {"crit_chance": 0.01}
		else:
			eq = {"defense": ([1, 2, 3, 4, 4] if sub == "heavy" else [1, 1, 2, 2, 3])[t] + min(b, 1)}
			mods = {"crit_chance": 0.01 if sub == "heavy" else 0.015}
	elif slot == "shoulders":
		if sub == "mantle":
			eq = {"defense": [1, 1, 2, 2, 3][t], "magic_power": [2, 3, 4, 5, 5][t] + min(b, 1)}
		else:
			eq = {"defense": ([1, 2, 3, 4, 5] if sub == "heavy" else [1, 1, 2, 3, 3])[t] + min(b, 1)}
	elif slot == "belt":
		d = [0, 1, 1, 2, 3][t]
		eq = {"defense": d} if d else {}
		mods = {"max_hp": [5, 10, 15, 20, 25][t], "max_stamina": [5, 8, 10, 12, 15][t]}
	else:
		raise SystemExit("tipo desconhecido: " + kind)
	return eq, mods


# ---------------------------------------------------------------------------
# Efeitos curtos (fx)
# ---------------------------------------------------------------------------

def P(**mods) -> dict:
	return {"type": "passive", "mods": mods}


def EL(element: str, pct: float) -> dict:
	return {"type": "elemental", "element": element, "pct": pct}


def BURN(element: str, chance: float, dps: int, duration: float = 3.0) -> dict:
	return {"type": "on_hit", "kind": "burn", "element": element, "chance": chance, "dps": dps, "duration": duration}


def SLOW(chance: float, factor: float = 0.75, duration: float = 1.5) -> dict:
	return {"type": "on_hit", "kind": "slow", "chance": chance, "factor": factor, "duration": duration}


def LEECH(pct: float) -> dict:
	return {"type": "on_hit", "kind": "lifesteal", "pct": pct}


def CHAIN(chance: float, jumps: int = 1, pct: float = 0.3) -> dict:
	return {"type": "on_hit", "kind": "chain", "chance": chance, "jumps": jumps, "pct": pct, "radius": 80}


# ---------------------------------------------------------------------------
# A tabela
# ---------------------------------------------------------------------------
ITEMS: list[dict] = []


def I(iid: str, name: str, kind: str, biome: str, tier: int, rarity: str, art: dict, desc: str,
	  fx: list | None = None, skill: str = "", grants: list | None = None, atk: int = 0) -> None:
	"""`atk` (v14): `attack` extra no item (luvas de soco: entra no dano do Soco)."""
	ITEMS.append({"id": iid, "name": name, "kind": kind, "biome": biome, "tier": tier, "rarity": rarity,
				  "art": art, "desc": desc, "fx": fx or [], "skill": skill, "grants": grants or [], "atk": atk})


def V(base: str, ramp: str | None = None, gray: str | None = None) -> dict:
	"""Variação por cor de `base` (ícone + camada)."""
	a = {"base": base}
	if ramp:
		a["ramp"] = R[ramp]
	if gray:
		a["gray_ramp"] = R[gray]
	return a


def N(icon: str, layer: str, ramp: str | None = None, gray: str | None = None) -> dict:
	"""Forma nova: ícone cNN do lote PixelLab, camada = `layer` recolorida."""
	a = V(layer, ramp, gray)
	a["icon"] = icon
	return a


# ===== FLORESTA (tiers 1-2; chefes das masmorras tier 3) =====================
I("deer_hunter_knife", "Faca de Caçador de Cervo", "w:dagger", "forest", 1, "common", V("rusty_dagger", "OAK", "WOLF"),
  "Faca curta de cabo de chifre, boa para esfolar e melhor ainda para golpes rápidos.")
I("thorn_dagger", "Adaga do Espinheiro", "w:dagger", "forest", 2, "rare", V("iron_dagger", "OAK", "THORN"),
  "Lâmina esverdeada temperada em seiva de espinheiro. O corte arde por um bom tempo.",
  fx=[BURN("poison", 0.15, 2)])
I("warden_sword", "Espada do Guarda-Florestal", "w:sword", "forest", 2, "uncommon", V("iron_sword", "MOSS", "WOLF"),
  "Espada simples e confiável, com o cabo enrolado em couro tingido de musgo.")
I("moss_spear", "Lança Musgosa", "w:spear", "forest", 1, "common", V("hunting_spear", "MOSS"),
  "Haste de freixo coberta de musgo. Mantém lobos e javalis a dois passos de distância.")
I("swamp_trident", "Tridente do Brejo", "w:spear", "forest", 2, "uncommon", N("c29", "iron_spear", "OAK", "THORN"),
  "Três pontas enferrujadas de verde, usadas pelos pescadores do brejo contra o que sai da água.")
I("woodcutter_axe", "Machado de Lenhador", "w:axe", "forest", 1, "common", V("hatchet", "OAK", "WOLF"),
  "Machado de cortar lenha que serve muito bem para cortar outras coisas.")
I("bramble_axe", "Machado do Espinheiro", "w:axe", "forest", 2, "rare", V("bearded_axe", "OAK", "THORN"),
  "Cabeça de machado verde-escura com farpas no gume. Cada golpe deixa veneno do bosque.",
  fx=[BURN("poison", 0.12, 2)])
I("oak_maul", "Marreta de Carvalho", "w:warhammer", "forest", 1, "common", V("war_maul", "OAK", "WOLF"),
  "Um tronco de carvalho com cintas de ferro. Pesada, lenta e muito convincente.")
I("rootmother_staff", "Cajado da Raiz-Mãe", "w:staff", "forest", 3, "epic", V("oak_staff", "THORN"),
  "Galho vivo arrancado da Raiz-Mãe. Ainda brota folhas e cura quem o segura.",
  fx=[EL("poison", 0.08), P(hp_regen=0.5)], skill="nature")
I("moss_wand", "Varinha de Musgo", "w:wand", "forest", 1, "common", V("apprentice_wand", "MOSS"),
  "Graveto verde com uma gota de orvalho que nunca evapora. Primeira varinha de muitos druidas.", skill="nature")
I("amber_wand", "Varinha de Âmbar", "w:wand", "forest", 2, "uncommon", V("ember_wand", "AMBER"),
  "Âmbar antigo com um inseto preso dentro, que brilha quando a magia passa.")
I("antler_bow", "Arco de Chifre de Cervo", "w:bow", "forest", 1, "uncommon", V("short_bow", "DEER"),
  "Arco curto reforçado com lascas de chifre. Leve e mais forte do que parece.")
I("ranger_bow", "Arco do Patrulheiro", "w:bow", "forest", 2, "rare", V("elven_bow", "MOSS"),
  "Arco dos patrulheiros do Bastião, pintado para sumir entre as folhas.",
  fx=[P(crit_chance=0.02)])
I("howling_longsword", "Espada Longa do Uivo", "w:longsword", "forest", 2, "uncommon", V("knight_longsword", "OAK", "WOLF"),
  "Lâmina longa de aço cinzento como pelo de lobo. Assobia ao cortar o ar.")
I("lumber_greataxe", "Machado de Dois Gumes do Lenhador", "w:greataxe", "forest", 2, "uncommon", V("battle_axe", "OAK", "WOLF"),
  "Machado de derrubar carvalhos. Pesa como um, também.")
I("fallen_leaf_katana", "Katana da Folha Caída", "w:katana", "forest", 2, "rare", V("ashigaru_katana", "MOSS", "WOLF"),
  "Katana de um andarilho que se perdeu na floresta. A guarda tem a forma de uma folha.")
I("oak_kite_shield", "Escudo Pipa de Carvalho", "sh:shield", "forest", 1, "common", N("c32", "iron_shield", "OAK", "WOLF"),
  "Escudo comprido de tábuas de carvalho com uma cruz vermelha pintada.")
I("bark_shield", "Escudo de Casca", "sh:shield", "forest", 2, "uncommon", V("wooden_shield", "MOSS", "MOSSIRON"),
  "Casca grossa de árvore antiga sobre madeira. Fica mais dura a cada chuva.")
I("owl_idol", "Ídolo da Coruja", "sh:focus", "forest", 1, "common", N("c46", "ember_stone", "OAK"),
  "Coruja entalhada que os anciãos deixam na janela. Chama corvos espirituais.",
  skill="nature", grants=["spirit_crows"])
I("grove_totem", "Totem do Bosque", "sh:focus", "forest", 2, "uncommon", N("c44", "ember_stone", "OAK"),
  "Totem pintado das tribos da floresta. Os lobos e a tempestade atendem a quem o carrega.",
  skill="nature", grants=["summon_wolf", "storm_totem"])
I("redfang_totem", "Totem da Presa-Rubra", "sh:focus", "forest", 2, "rare", N("c45", "ember_stone", "CRIMSON"),
  "Máscara de guerra do Acampamento Presa-Rubra, enfeitada de penas. Cheira a fumaça e sangue.",
  fx=[P(hp_regen=0.3)], skill="nature", grants=["summon_wolf", "wolf_form"])
I("deer_leather_armor", "Armadura de Couro de Cervo", "armor:medium", "forest", 1, "common", V("leather_armor", "DEER"),
  "Couro claro de cervo, macio e silencioso. Ideal para quem caça na mata.")
I("bear_hide_coat", "Gibão de Pele de Urso", "armor:medium", "forest", 2, "uncommon", N("c57", "leather_armor", "OAK"),
  "Gibão pesado de pele de urso com gola de pelo. Esquenta e segura garras.")
I("moss_robe", "Túnica de Musgo", "armor:robe", "forest", 2, "uncommon", V("mage_robe", "MOSS"),
  "Túnica tecida com fibras de musgo e linho. Os druidas juram que ela respira.")
I("thornguard_mail", "Cota do Espinheiro", "armor:medium", "forest", 2, "rare", V("chain_mail", "THORN", "MOSSIRON"),
  "Cota de malha entremeada de ramos de espinheiro vivo, que fecham as feridas de quem a veste.",
  fx=[P(hp_regen=0.4)])
I("hunter_hat", "Chapéu de Caçador", "helmet:light", "forest", 1, "common", N("c60", "leather_cap", "DEER"),
  "Chapéu de couro com uma pena verde. Protege do sol e da garoa.")
I("wolf_pelt_hood", "Capuz de Pele de Lobo", "helmet:light", "forest", 2, "uncommon", N("c08", "leather_cap", "WOLF"),
  "Capuz forrado de pelo de lobo. A cabeça do lobo fica de fora, para assustar.")
I("ranger_hood", "Capuz do Patrulheiro", "helmet:light", "forest", 2, "rare", N("c12", "leather_cap", "MOSS"),
  "Capuz verde dos patrulheiros. Sombra no rosto, olhos atentos.",
  fx=[P(crit_chance=0.02)])
I("moss_hood", "Capuz de Musgo", "helmet:hat", "forest", 1, "common", N("c15", "wizard_hat", "MOSS"),
  "Capuz desgrenhado de musgo e folhas. Aprendizes de druida usam como primeira veste.")
I("deer_leather_pants", "Calças de Couro de Cervo", "legs:light", "forest", 1, "common", V("leather_pants", "DEER"),
  "Calças de couro claro, costuradas à mão nas aldeias do bosque.")
I("moss_trousers", "Calças de Linho Musgoso", "legs:cloth", "forest", 1, "common", V("cloth_pants", "MOSS"),
  "Linho tingido de verde com bolsos cheios de ervas secas.")
I("mossiron_greaves", "Grevas de Ferro Musgoso", "legs:heavy", "forest", 2, "uncommon", V("plate_greaves", "MOSS", "MOSSIRON"),
  "Grevas de ferro velho onde o musgo cresceu entre as placas. Ainda aguentam.")
I("deer_leather_boots", "Botas de Couro de Cervo", "boots:light", "forest", 1, "common", V("leather_boots", "DEER"),
  "Botas macias de couro de cervo. Pisam leve sobre folhas secas.")
I("silent_moss_boots", "Botas de Musgo Silencioso", "boots:light", "forest", 2, "rare", V("swift_boots", "MOSS"),
  "Solado de musgo prensado: você atravessa a mata sem acordar um passarinho.",
  fx=[P(move_speed_pct=0.03)])
I("woodcutter_boots", "Botas Ferradas do Lenhador", "boots:heavy", "forest", 2, "uncommon", V("iron_boots", "OAK", "WOLF"),
  "Botas com biqueira de ferro, feitas para não perder um dedo no trabalho.")
I("deer_leather_gloves", "Luvas de Couro de Cervo", "gloves:light", "forest", 1, "common", V("leather_gloves", "DEER"),
  "Luvas finas que deixam sentir a corda do arco.")
I("archer_bracers", "Braçadeiras do Arqueiro", "gloves:light", "forest", 2, "rare", V("leather_gloves", "MOSS"),
  "Braçadeiras verdes que protegem o antebraço da corda e firmam a mira.",
  fx=[P(crit_chance=0.015, ranged_damage_pct=0.04)])
I("thorn_gauntlets", "Manoplas do Espinheiro", "gloves:heavy", "forest", 2, "uncommon", V("iron_gauntlets", "OAK", "THORN"),
  "Manoplas de ferro esverdeado com espinhos nos nós dos dedos.")
I("deer_pauldrons", "Ombreiras de Couro de Cervo", "shoulders:light", "forest", 1, "common", V("leather_pauldrons", "DEER"),
  "Ombreiras simples de couro claro, presas por tiras.")
I("wolf_pelt_mantle", "Manto de Pele de Lobo", "shoulders:light", "forest", 2, "uncommon", V("leather_pauldrons", "WOLF"),
  "Pele de lobo cinzento jogada sobre os ombros. Quente e intimidadora.")
I("druid_mantle", "Manto do Druida", "shoulders:mantle", "forest", 2, "rare", V("arcane_mantle", "MOSS", "AMBER"),
  "Capa curta de folhas costuradas com fios de âmbar. A mana volta mais depressa.",
  fx=[P(mana_regen=0.4)])
I("vine_belt", "Cinto de Cipó", "belt", "forest", 1, "common", V("rope_belt", "MOSS"),
  "Cipó trançado que segura as calças e um cantil. Sempre cheira a mato.")
I("deer_leather_belt", "Cinto de Couro de Cervo", "belt", "forest", 2, "uncommon", V("leather_belt", "DEER"),
  "Cinto largo de couro claro com alças para poções.")
I("amber_belt", "Cinturão de Âmbar", "belt", "forest", 3, "epic", V("warlord_belt", "OAK", "AMBER"),
  "Achado na Mina dos Anões Perdidos: placas de âmbar com runas de vigor anãs.",
  fx=[P(max_hp=15, hp_regen=0.6)])

# ===== PLANÍCIES (tiers 2-3; chefes tier 3-4) ================================
I("militia_sword", "Espada da Milícia", "w:sword", "plains", 2, "common", V("iron_sword", "CRIMSON", "ASH"),
  "Espada de série forjada para a milícia de Altarrubra. Feia, mas não quebra.")
I("bronze_gladius", "Gládio de Bronze", "w:sword", "plains", 2, "uncommon", V("iron_sword", "OAK", "BRONZE"),
  "Espada curta de bronze polido, herança dos antigos legionários das planícies.")
I("altar_blade", "Lâmina Rubra do Altar", "w:sword", "plains", 3, "rare", V("crypt_blade", "CRIMSON", "CRIMSON"),
  "Lâmina avermelhada consagrada no altar de Altarrubra. Esquenta quando corta.",
  fx=[EL("fire", 0.06)])
I("raven_dagger", "Adaga do Corvo", "w:dagger", "plains", 3, "rare", V("shadow_fang", "RAVEN"),
  "Adaga negra dos espiões do Barão Corvo. Procura sempre o ponto fraco.",
  fx=[P(crit_chance=0.03)])
I("bronze_dagger", "Punhal de Bronze", "w:dagger", "plains", 2, "common", V("iron_dagger", "OAK", "BRONZE"),
  "Punhal de bronze, barato e afiado, vendido em toda feira das planícies.")
I("harbor_trident", "Tridente do Cais", "w:spear", "plains", 3, "uncommon", N("c28", "iron_spear", "OAK", "STEEL"),
  "Tridente de pesca dos estivadores do Porto da Bruma. Alcança longe.")
I("wheat_spear", "Lança do Trigal", "w:spear", "plains", 2, "common", V("hunting_spear", "WHEAT"),
  "Lança de camponês com haste cor de palha. Defendeu muita colheita.")
I("ash_axe", "Machado Cinzento", "w:axe", "plains", 2, "uncommon", V("bearded_axe", "RAVEN", "ASH"),
  "Machado de ferro escurecido nas fogueiras das Planícies de Cinza.")
I("crimson_greataxe", "Machado de Batalha Rubro", "w:greataxe", "plains", 3, "rare", V("battle_axe", "OAK", "CRIMSON"),
  "Machado enorme de lâmina vermelha. Os bandidos fogem só de ver.",
  fx=[P(melee_damage_pct=0.04)])
I("militia_warhammer", "Martelo da Milícia", "w:warhammer", "plains", 2, "uncommon", V("iron_warhammer", "CRIMSON", "ASH"),
  "Martelo de cabo curto pintado de vermelho, padrão da guarda de Altarrubra.")
I("bishop_hammer", "Martelo do Bispo Ossudo", "w:warhammer", "plains", 3, "epic", V("iron_warhammer", "WHEAT", "YETI"),
  "Cabeça de osso branco e prata do Bispo Ossudo. Cada golpe soa como um sino.",
  fx=[EL("holy", 0.1), P(hp_regen=0.4)])
I("baron_longsword", "Espada Longa do Barão Corvo", "w:longsword", "plains", 3, "epic", V("knight_longsword", "RAVEN", "RAVEN"),
  "A espada do Barão Corvo, negra como as penas do seu brasão. Bebe o sangue que derrama.",
  fx=[LEECH(0.03), P(crit_chance=0.02)])
I("wheat_staff", "Cajado do Trigal", "w:staff", "plains", 2, "common", V("oak_staff", "WHEAT"),
  "Cajado de pastor enfeitado com espigas secas. Os camponeses dizem que dá sorte.", skill="nature")
I("storm_wand", "Varinha da Tormenta", "w:wand", "plains", 3, "rare", V("ember_wand", "STORM"),
  "Orbe azul que estala com faíscas. Cheira a chuva antes da tempestade.",
  fx=[EL("lightning", 0.06)])
I("ash_bow", "Arco de Freixo Cinzento", "w:bow", "plains", 2, "uncommon", V("short_bow", "ASH"),
  "Freixo escurecido pelas cinzas das planícies. Firme e de puxada suave.")
I("raven_longbow", "Arco Longo do Corvo", "w:bow", "plains", 3, "rare", V("hunter_longbow", "RAVEN"),
  "Arco longo negro dos batedores do Forte dos Bandidos.",
  fx=[P(crit_chance=0.02)])
I("militia_kite_shield", "Escudo Pipa da Milícia", "sh:shield", "plains", 2, "common", N("c33", "iron_shield", "CRIMSON", "STEEL"),
  "Escudo comprido com a cruz vermelha da milícia de Altarrubra.")
I("altar_kite_shield", "Escudo Pipa de Altarrubra", "sh:shield", "plains", 3, "rare", N("c34", "iron_shield", "CRIMSON", "SUN"),
  "Escudo de oficial, com bordas douradas e a cruz do altar. Abençoado pelos sacerdotes.",
  fx=[P(damage_reduction_pct=0.02)])
I("bronze_buckler", "Broquel de Bronze", "sh:shield", "plains", 2, "common", N("c36", "wooden_shield", "BRONZE", "BRONZE"),
  "Escudo redondo e pequeno de bronze. Leve, ótimo para aparar golpes.")
I("bronze_tower_shield", "Escudo-Torre de Bronze", "sh:heavy_shield", "plains", 3, "uncommon", V("tower_shield", "BRONZE", "BRONZE"),
  "Parede de bronze para a linha de frente. Pesado, mas nada passa.")
I("wheat_prayer_book", "Livro de Orações do Trigal", "sh:focus", "plains", 2, "uncommon", V("apprentice_tome", "WHEAT"),
  "Livro gasto de orações das capelas do campo. Renova as forças e abençoa.",
  skill="holy", grants=["renew", "blessing"])
I("storm_tome", "Tomo da Tempestade", "sh:focus", "plains", 3, "rare", V("necro_tome", "STORM", "STORM"),
  "Tomo de capa azul que estala com raios presos. Chama o trovão sobre os inimigos.",
  fx=[P(mana_regen=0.3)], skill="nature", grants=["lightning_call", "storm_totem"])
I("militia_mail", "Cota da Milícia", "armor:medium", "plains", 2, "common", V("chain_mail", "CRIMSON", "ASH"),
  "Cota de malha cinzenta com faixa vermelha. Uniforme de quem guarda as estradas.")
I("bronze_cuirass", "Couraça de Bronze", "armor:heavy", "plains", 3, "uncommon", V("plate_armor", "BRONZE", "BRONZE"),
  "Couraça de bronze martelado, com o peito moldado como o de um herói antigo.")
I("ash_wanderer_coat", "Casaco Cinzento do Andarilho", "armor:medium", "plains", 2, "uncommon", N("c59", "leather_armor", "ASH"),
  "Casaco comprido de lã cinza, feito para atravessar as planícies no vento.")
I("crimson_altar_robe", "Manto Rubro do Altar", "armor:robe", "plains", 3, "rare", V("mage_robe", "CRIMSON", "SUN"),
  "Manto dos sacerdotes de Altarrubra, bordado a ouro. A magia sai mais forte.",
  fx=[P(magic_damage_pct=0.04)])
I("bronze_crest_helm", "Elmo de Crista de Bronze", "helmet:heavy", "plains", 2, "uncommon", N("c16", "iron_helmet", "CRIMSON", "BRONZE"),
  "Elmo de bronze com crista de crina vermelha. Bonito e resistente.")
I("centurion_helm", "Elmo do Centurião Rubro", "helmet:heavy", "plains", 3, "rare", N("c19", "iron_helmet", "CRIMSON", "SUN"),
  "Elmo dourado de crista rubra dos antigos centuriões. Inspira quem luta ao lado.",
  fx=[P(max_hp=10)])
I("wanderer_hat", "Chapéu do Andarilho", "helmet:light", "plains", 2, "common", N("c62", "leather_cap", "DEER"),
  "Chapéu de aba larga com uma pena cinza. Companheiro de estrada.")
I("black_plume_hat", "Chapéu de Pluma Negra", "helmet:light", "plains", 3, "rare", N("c61", "leather_cap", "RAVEN"),
  "Chapéu de duelista com plumas negras e vermelhas. Quem o usa nunca erra a estocada.",
  fx=[P(crit_chance=0.02)])
I("crimson_tiara", "Tiara de Ouro Rubro", "helmet:hat", "plains", 3, "uncommon", N("c20", "leather_cap", "SUN", "SUN"),
  "Aro fino de ouro com uma ametista, das sacerdotisas do altar.")
I("raider_horned_helm", "Elmo Chifrudo do Saqueador", "helmet:heavy", "plains", 3, "uncommon", N("c03", "iron_helmet", "BRONZE", "ASH"),
  "Elmo de saqueador com chifres de boi. Mais barulho que proteção — mas protege.")
I("militia_greaves", "Grevas da Milícia", "legs:heavy", "plains", 2, "common", V("plate_greaves", "CRIMSON", "ASH"),
  "Grevas de ferro escuro da milícia, amarradas com tiras vermelhas.")
I("wheat_trousers", "Calças de Linho do Trigal", "legs:cloth", "plains", 2, "common", V("cloth_pants", "WHEAT"),
  "Calças cor de palha, com remendos bordados por avós caprichosas.")
I("bronze_greaves", "Grevas de Bronze", "legs:heavy", "plains", 3, "uncommon", V("plate_greaves", "BRONZE", "BRONZE"),
  "Grevas de bronze polido que brilham ao sol das planícies.")
I("courier_boots", "Botas do Mensageiro", "boots:light", "plains", 2, "rare", V("swift_boots", "WHEAT", "SUN"),
  "Botas dos mensageiros do reino, com asinhas de bronze nos tornozelos.",
  fx=[P(move_speed_pct=0.03)])
I("bronze_boots", "Botas de Bronze", "boots:heavy", "plains", 3, "uncommon", V("iron_boots", "BRONZE", "BRONZE"),
  "Botas pesadas com caneleiras de bronze.")
I("raven_boots", "Botas do Corvo", "boots:light", "plains", 3, "rare", V("leather_boots", "RAVEN"),
  "Botas negras de couro macio. Silenciosas como uma ave noturna.",
  fx=[P(move_speed_pct=0.02, crit_chance=0.01)])
I("militia_gauntlets", "Manoplas da Milícia", "gloves:heavy", "plains", 2, "common", V("iron_gauntlets", "CRIMSON", "ASH"),
  "Manoplas de ferro escurecido do equipamento padrão da milícia.")
I("bronze_gauntlets", "Manoplas de Bronze", "gloves:heavy", "plains", 3, "uncommon", V("iron_gauntlets", "BRONZE", "BRONZE"),
  "Manoplas de bronze com dedos articulados.")
I("crimson_silk_gloves", "Luvas de Seda Rubra", "gloves:silk", "plains", 3, "rare", V("silk_gloves", "CRIMSON", "SUN"),
  "Seda vermelha com bordados de ouro. Canalizam magia com precisão.",
  fx=[P(cost_reduction_pct=0.04)])
I("militia_pauldrons", "Ombreiras da Milícia", "shoulders:heavy", "plains", 2, "common", V("iron_pauldrons", "CRIMSON", "ASH"),
  "Ombreiras de ferro com o tecido vermelho da milícia por baixo.")
I("bronze_pauldrons", "Ombreiras de Bronze", "shoulders:heavy", "plains", 3, "uncommon", V("iron_pauldrons", "BRONZE", "BRONZE"),
  "Ombreiras redondas de bronze martelado.")
I("raven_feather_mantle", "Manto de Penas de Corvo", "shoulders:mantle", "plains", 3, "rare", V("arcane_mantle", "RAVEN", "RAVEN"),
  "Capa curta de penas negras. Dizem que os corvos sussurram feitiços a quem a veste.",
  fx=[P(max_mana=15)])
I("straw_belt", "Cinto de Palha Trançada", "belt", "plains", 2, "common", V("rope_belt", "WHEAT"),
  "Palha trançada bem firme. Coisa de camponês, mas segura tudo.")
I("militia_belt", "Cinturão da Milícia", "belt", "plains", 2, "uncommon", V("leather_belt", "CRIMSON", "ASH"),
  "Cinturão vermelho com fivela de ferro e o brasão de Altarrubra.")
I("baron_belt", "Cinturão do Barão", "belt", "plains", 3, "epic", V("warlord_belt", "RAVEN", "RAVEN"),
  "O cinturão negro do Barão Corvo, com uma caveira de corvo na fivela.",
  fx=[P(max_hp=15, crit_chance=0.02)])

# ===== DESERTO (tier 3; chefes tier 4) =======================================
I("dune_scimitar", "Cimitarra das Dunas", "w:sword", "desert", 3, "uncommon", N("c24", "iron_sword", "SAND", "STEEL"),
  "Lâmina curva dos cavaleiros das dunas. Corta como o vento quente.")
I("caliph_scimitar", "Cimitarra do Califa", "w:sword", "desert", 3, "rare", N("c27", "iron_sword", "SUN", "SUN"),
  "Cimitarra cerimonial gravada com versos de fogo. Ainda corta como no primeiro dia.",
  fx=[EL("fire", 0.06)])
I("stinger_dagger", "Adaga do Ferrão", "w:dagger", "desert", 3, "rare", V("iron_dagger", "SCORP", "SCORP"),
  "Feita do ferrão de um escorpião gigante. O veneno ainda escorre da ponta.",
  fx=[BURN("poison", 0.15, 3)])
I("nomad_knife", "Faca do Nômade", "w:dagger", "desert", 3, "common", V("rusty_dagger", "SAND", "STEEL"),
  "Faca curva de uso diário dos nômades: corta corda, pão e inimigos.")
I("sandstone_spear", "Lança de Arenito", "w:spear", "desert", 3, "uncommon", V("iron_spear", "SAND", "SAND"),
  "Ponta de arenito afiado em haste de palmeira. Leve e traiçoeira.")
I("sunset_spear", "Lança do Sol Poente", "w:spear", "desert", 3, "rare", V("dragoon_spear", "SUN"),
  "Lança da guarda de Solmorto, com ponta que reflete o sol como brasa.",
  fx=[EL("fire", 0.06)])
I("nomad_axe", "Machado do Nômade", "w:axe", "desert", 3, "uncommon", V("bearded_axe", "SAND", "STEEL"),
  "Machado de lâmina larga e cabo envolto em pano para não queimar as mãos.")
I("crescent_greataxe", "Machado Lunar das Dunas", "w:greataxe", "desert", 3, "uncommon", V("battle_axe", "SAND", "SAND"),
  "Duas lâminas em meia-lua cor de areia. Rodopia como uma tempestade.")
I("pharaoh_hammer", "Martelo do Faraó", "w:warhammer", "desert", 3, "rare", V("thunder_hammer", "SUN", "SAND"),
  "Martelo dourado da guarda de um faraó esquecido. O sol ainda o abençoa.",
  fx=[EL("holy", 0.06)])
I("red_sun_katana", "Katana do Sol Rubro", "w:katana", "desert", 3, "rare", V("moonlit_katana", "SCORP", "SUN"),
  "Katana de lâmina dourada trazida de muito longe por uma caravana. Rara como chuva.")
I("scarab_wand", "Varinha do Escaravelho", "w:wand", "desert", 3, "uncommon", V("void_wand", "SCARAB"),
  "Escaravelho de pedra verde no topo de uma haste de ébano.")
I("mirage_staff", "Cajado da Miragem", "w:staff", "desert", 3, "rare", V("arcane_staff", "SCARAB", "SAND"),
  "Cristal verde que tremula como miragem. A mana volta como água no oásis.",
  fx=[P(mana_regen=0.4)])
I("blazing_sun_staff", "Cajado do Sol Ardente", "w:staff", "desert", 4, "epic", V("arcane_staff", "SUN", "SUN"),
  "Encontrado na tumba do Rei Sem Nome: um sol de vidro que nunca esfria.",
  fx=[EL("fire", 0.1), P(magic_damage_pct=0.04)])
I("dune_bow", "Arco das Dunas", "w:bow", "desert", 3, "uncommon", V("elven_bow", "SAND"),
  "Arco de chifre e madeira de palmeira, com a corda protegida da areia.")
I("chitin_bow", "Arco de Quitina", "w:bow", "desert", 3, "rare", V("bone_bow", "SCORP"),
  "Arco feito de carapaça de escorpião. As flechas saem envenenadas.",
  fx=[BURN("poison", 0.12, 3)])
I("dune_buckler", "Broquel das Dunas", "sh:shield", "desert", 3, "common", N("c37", "wooden_shield", "SAND", "BRONZE"),
  "Broquel de bronze com rebites, leve o bastante para lutar sob o sol.")
I("scarab_buckler", "Broquel do Escaravelho", "sh:shield", "desert", 3, "rare", N("c39", "wooden_shield", "SCARAB", "SUN"),
  "Broquel com um escaravelho de ouro no centro. Afasta o mau-olhado e as flechas.",
  fx=[P(damage_reduction_pct=0.02)])
I("sandstone_wall", "Muralha de Arenito", "sh:heavy_shield", "desert", 3, "uncommon", V("tower_shield", "SAND", "SAND"),
  "Um escudo-torre de pedra e bronze. Pesa como uma parede — e serve como uma.")
I("dune_hourglass", "Ampulheta das Dunas", "sh:focus", "desert", 3, "uncommon", N("c48", "sun_relic", "SAND"),
  "Ampulheta de areia do deserto que escorre ao contrário. Rouba o tempo e a mana dos inimigos.",
  skill="shadow", grants=["slowing_hex", "mana_theft"])
I("scarab_relic", "Relíquia do Escaravelho", "sh:focus", "desert", 3, "rare", V("sun_relic", "SCARAB", "SUN"),
  "Escaravelho sagrado dos sacerdotes da Pedra do Sol. Protege e renova.",
  fx=[P(hp_regen=0.3)], skill="holy", grants=["guardian_aura", "renew"])
I("nomad_robe", "Manto do Nômade", "armor:robe", "desert", 3, "uncommon", V("mage_robe", "SAND"),
  "Manto largo cor de areia que guarda o frescor durante o dia e o calor à noite.")
I("chitin_cuirass", "Couraça de Quitina", "armor:heavy", "desert", 3, "rare", V("obsidian_plate", "SCORP", "SCORP"),
  "Placas de carapaça de escorpião gigante. Mais leve que aço e quase tão dura.",
  fx=[P(damage_reduction_pct=0.03)])
I("solar_mail", "Cota Solar", "armor:medium", "desert", 3, "uncommon", V("ranger_mail", "SUN", "SAND"),
  "Cota de escamas douradas dos guardas de Solmorto.")
I("pharaoh_wraps", "Ataduras do Faraó Esquecido", "armor:robe", "desert", 4, "epic", V("shadow_robe", "SAND", "SUN"),
  "Ataduras douradas tiradas da tumba. Sussurram feitiços em uma língua morta.",
  fx=[P(mana_regen=0.6, magic_damage_pct=0.05)])
I("nomad_turban", "Turbante do Nômade", "helmet:light", "desert", 3, "common", N("c04", "leather_cap", "SAND"),
  "Turbante branco com uma pedra vermelha. Protege do sol e da areia.")
I("silk_dune_turban", "Turbante de Seda das Dunas", "helmet:hat", "desert", 3, "uncommon", N("c05", "leather_cap", "SAND"),
  "Seda fina enrolada com arte, usada pelos alquimistas de Solmorto.")
I("sultan_turban", "Turbante do Sultão", "helmet:hat", "desert", 3, "rare", N("c07", "leather_cap", "SUN"),
  "Turbante dourado com um rubi. A mente fica clara como o céu do deserto.",
  fx=[P(mana_regen=0.3)])
I("forgotten_pharaoh_crown", "Coroa do Faraó Esquecido", "helmet:hat", "desert", 4, "epic", N("c22", "leather_cap", "SUN", "SUN"),
  "A coroa do Rei Sem Nome. Quem a usa sente o poder — e o peso — de mil anos.",
  fx=[P(magic_damage_pct=0.05, max_mana=15)])
I("nomad_trousers", "Calças Largas do Nômade", "legs:cloth", "desert", 3, "common", V("cloth_pants", "SAND"),
  "Calças largas de linho, para andar na areia sem assar.")
I("chitin_greaves", "Grevas de Quitina", "legs:heavy", "desert", 3, "rare", V("plate_greaves", "SCORP", "SCORP"),
  "Grevas de carapaça de escorpião, presas com tendões secos.",
  fx=[P(max_hp=10)])
I("sandstalker_pants", "Calças do Espreitador", "legs:light", "desert", 3, "uncommon", V("leather_pants", "SAND"),
  "Couro cor de areia: deitado na duna, ninguém o vê.")
I("sandwalker_sandals", "Sandálias do Caminhante", "boots:light", "desert", 3, "uncommon", V("leather_boots", "SAND"),
  "Sandálias de solado largo que não afundam na areia fofa.")
I("dune_runner_boots", "Botas do Corredor das Dunas", "boots:light", "desert", 3, "rare", V("swift_boots", "SUN", "SAND"),
  "Botas douradas dos mensageiros das caravanas. Correm mais que camelo.",
  fx=[P(move_speed_pct=0.04)])
I("chitin_boots", "Botas de Quitina", "boots:heavy", "desert", 3, "uncommon", V("iron_boots", "SCORP", "SCORP"),
  "Botas pesadas com placas de carapaça. Escorpiões pensam duas vezes.")
I("nomad_hand_wraps", "Faixas de Mão do Nômade", "gloves:light", "desert", 3, "common", V("leather_gloves", "SAND"),
  "Faixas de pano enroladas nas mãos. Firmam a pegada na lâmina e endurecem o soco.", atk=2)
I("chitin_claws", "Garras de Quitina", "gloves:heavy", "desert", 3, "rare", V("iron_gauntlets", "SCORP", "SCORP"),
  "Manoplas com pontas de ferrão. Golpes certeiros abrem a guarda do inimigo, e um soco com elas fura couro.",
  fx=[P(crit_chance=0.02)], atk=3)
I("scarab_silk_gloves", "Luvas de Seda do Escaravelho", "gloves:silk", "desert", 3, "uncommon", V("silk_gloves", "SCARAB", "SUN"),
  "Seda verde com escaravelhos bordados em ouro.")
I("solar_pauldrons", "Ombreiras Solares", "shoulders:heavy", "desert", 3, "uncommon", V("iron_pauldrons", "SUN", "SUN"),
  "Ombreiras douradas em forma de sol nascente.")
I("nomad_shawl", "Xale do Nômade", "shoulders:mantle", "desert", 3, "common", V("arcane_mantle", "SAND", "SAND"),
  "Xale de lã de camelo com franjas. Esquenta a noite fria do deserto.")
I("chitin_pauldrons", "Ombreiras de Quitina", "shoulders:heavy", "desert", 3, "rare", V("iron_pauldrons", "SCORP", "SCORP"),
  "Ombreiras de carapaça com espinhos. Desviam golpes como um escudo.",
  fx=[P(damage_reduction_pct=0.02)])
I("nomad_sash", "Faixa do Nômade", "belt", "desert", 3, "common", V("rope_belt", "SAND"),
  "Faixa larga de pano listrado amarrada na cintura.")
I("scarab_belt", "Cinto do Escaravelho", "belt", "desert", 3, "rare", V("warlord_belt", "SCARAB", "SUN"),
  "Cinto de placas verdes com um escaravelho de ouro na fivela. Guarda mana extra.",
  fx=[P(max_mana=20)])
I("scorpion_queen_belt", "Cinturão da Rainha Escórpia", "belt", "desert", 4, "epic", V("warlord_belt", "SCORP", "SCORP"),
  "Tirado da câmara da Rainha Escórpia. A fivela é a cabeça dela.",
  fx=[P(max_hp=20, hp_regen=0.5)])

# ===== NEVE (tier 4) =========================================================
I("glacial_dagger", "Adaga Glacial", "w:dagger", "snow", 4, "uncommon", V("iron_dagger", "RUNIC", "GLACIAL"),
  "Lâmina de gelo azul que não derrete nem no fogo da forja.")
I("rime_katana", "Katana da Geada", "w:katana", "snow", 4, "epic", V("moonlit_katana", "RUNIC", "FROST"),
  "Katana coberta de geada eterna. O corte congela o sangue nas veias.",
  fx=[EL("ice", 0.08), SLOW(0.15)])
I("runic_sword", "Espada Rúnica", "w:sword", "snow", 4, "rare", V("iron_sword", "RUNIC", "RUNIC"),
  "Espada dos runistas de Fortefrio, com runas de gelo que brilham no escuro.",
  fx=[EL("ice", 0.06)])
I("winter_sword", "Espada do Inverno", "w:sword", "snow", 4, "uncommon", V("crypt_blade", "RUNIC", "FROST"),
  "Aço branco como a neve, forjado na Forja do Gelo Eterno.")
I("glacial_trident", "Tridente Glacial", "w:spear", "snow", 4, "rare", N("c31", "iron_spear", "RUNIC", "GLACIAL"),
  "Tridente dos pescadores do Cabo Gelado. Quem é atingido fica lento de frio.",
  fx=[SLOW(0.15)])
I("yeti_hunter_spear", "Lança do Caçador de Iétis", "w:spear", "snow", 4, "uncommon", V("iron_spear", "WOLF", "FROST"),
  "Lança comprida de ponta larga, feita para manter um iéti longe.")
I("frost_axe", "Machado da Geada", "w:axe", "snow", 4, "uncommon", V("runic_axe", "GLACIAL"),
  "Machado com runas de gelo azul-claro. Corta lenha congelada como manteiga.")
I("north_greataxe", "Machado de Guerra do Norte", "w:greataxe", "snow", 4, "rare", V("battle_axe", "WOLF", "RUNIC"),
  "O machado dos clãs do norte, de aço azulado e cabo de freixo negro.",
  fx=[P(melee_damage_pct=0.04)])
I("glacier_hammer", "Martelo da Geleira", "w:warhammer", "snow", 4, "uncommon", V("iron_warhammer", "RUNIC", "GLACIAL"),
  "Martelo de ferro azul que soa como gelo partindo.")
I("runic_greatsword", "Montante Rúnico", "w:longsword", "snow", 4, "rare", V("knight_longsword", "RUNIC", "RUNIC"),
  "Espada de duas mãos com runas de proteção ao longo da lâmina.",
  fx=[P(damage_reduction_pct=0.02)])
I("eternal_ice_wand", "Varinha de Gelo Eterno", "w:wand", "snow", 4, "uncommon", V("ember_wand", "GLACIAL"),
  "Uma chama azul e fria presa na ponta. Gela os dedos de quem a segura.")
I("rune_staff", "Cajado das Runas", "w:staff", "snow", 4, "uncommon", V("arcane_staff", "RUNIC", "FROST"),
  "Cajado de freixo negro com um cristal rúnico. Padrão dos runistas de Fortefrio.")
I("frost_lich_staff", "Cajado do Arquilich Gélido", "w:staff", "snow", 4, "epic", V("necro_staff", "GLACIAL"),
  "O cajado do Arquilich Gélido. A caveira ainda sussurra o nome do inverno.",
  fx=[EL("ice", 0.1), SLOW(0.15)], skill="shadow")
I("yeti_bone_bow", "Arco de Osso de Iéti", "w:bow", "snow", 4, "uncommon", V("bone_bow", "YETI"),
  "Arco feito com o fêmur de um iéti. Duro de puxar, forte no disparo.")
I("winter_longbow", "Arco Longo do Inverno", "w:bow", "snow", 4, "rare", V("hunter_longbow", "GLACIAL"),
  "Arco longo de teixo congelado. As flechas deixam um rastro de geada.",
  fx=[SLOW(0.12)])
I("glacial_shield", "Escudo Glacial", "sh:shield", "snow", 4, "uncommon", V("iron_shield", "RUNIC", "GLACIAL"),
  "Escudo de aço azulado com bordas de gelo que nunca derretem.")
I("frostsilver_kite", "Escudo Pipa de Prata Gélida", "sh:shield", "snow", 4, "rare", N("c35", "iron_shield", "RUNIC", "FROST"),
  "Escudo comprido de prata fosca, com a cruz dos guardiões de Valgelo.",
  fx=[P(max_hp=10)])
I("runic_bastion", "Bastião Rúnico", "sh:heavy_shield", "snow", 4, "rare", V("bastion_shield", "RUNIC", "RUNIC"),
  "Escudo pesado gravado com runas de muralha. Os golpes perdem a força ao bater nele.",
  fx=[P(damage_reduction_pct=0.02)])
I("north_tower_shield", "Escudo-Torre do Norte", "sh:heavy_shield", "snow", 4, "uncommon", V("tower_shield", "FROST", "FROST"),
  "Escudo-torre de ferro branco, usado nas muralhas de Fortefrio.")
I("blizzard_orb", "Orbe da Nevasca", "sh:focus", "snow", 4, "uncommon", V("frost_orb", "FROST"),
  "Orbe com uma nevasca em miniatura girando dentro.",
  skill="elemental", grants=["ice_lance", "frost_nova", "mana_shield"])
I("frost_hourglass", "Ampulheta Gélida", "sh:focus", "snow", 4, "rare", N("c49", "sun_relic", "GLACIAL", "GLACIAL"),
  "Ampulheta de neve azul. Congela o tempo ao redor por um instante.",
  fx=[P(mana_regen=0.3)], skill="elemental", grants=["frost_nova", "arcane_shield"])
I("arcane_druse", "Drusa Arcana", "sh:focus", "snow", 4, "rare", N("c41", "frost_orb", "VOID"),
  "Aglomerado de cristais violeta tirado das cavernas geladas. Zune com raios.",
  fx=[P(max_mana=15)], skill="elemental", grants=["chain_lightning", "arcane_strike"])
I("yeti_fur_coat", "Casaco de Pele de Iéti", "armor:medium", "snow", 4, "uncommon", N("c56", "leather_armor", "YETI"),
  "Casaco pesado de pele branca. Ninguém morre de frio dentro dele.")
I("north_hunter_cloak", "Manto do Caçador do Norte", "armor:medium", "snow", 4, "rare", N("c58", "leather_armor", "RAVEN"),
  "Couro negro com gola de pele, dos caçadores que seguem os lobos da neve.",
  fx=[P(crit_chance=0.02)])
I("glacial_plate", "Armadura de Placas Glacial", "armor:heavy", "snow", 4, "uncommon", V("plate_armor", "GLACIAL", "GLACIAL"),
  "Placas de aço azul-gelo, frias ao toque mesmo junto à fogueira.")
I("runic_robe", "Túnica Rúnica", "armor:robe", "snow", 4, "uncommon", V("mage_robe", "RUNIC", "FROST"),
  "Túnica azul-escura bordada com runas de prata.")
I("white_wyrm_scale", "Cota de Escamas do Wyrm Branco", "armor:heavy", "snow", 4, "epic", V("obsidian_plate", "YETI", "FROST"),
  "Escamas brancas do Wyrm, mais duras que aço. O frio não atravessa.",
  fx=[P(max_hp=25, damage_reduction_pct=0.04)])
I("fortefrio_horned_helm", "Elmo Chifrudo de Fortefrio", "helmet:heavy", "snow", 4, "uncommon", N("c01", "iron_helmet", "WOLF", "FROST"),
  "Elmo de aço com chifres de carneiro da montanha, tradição dos guardas do norte.")
I("yeti_fur_hood", "Capuz de Pele de Iéti", "helmet:light", "snow", 4, "uncommon", N("c09", "leather_cap", "YETI"),
  "Capuz branco e felpudo. Esconde você na neve.")
I("wool_lined_hood", "Capuz Forrado de Lã", "helmet:light", "snow", 4, "common", N("c11", "leather_cap", "DEER"),
  "Capuz de couro forrado de lã de carneiro. Simples e quente.")
I("runic_horned_helm", "Elmo de Chifres Rúnicos", "helmet:heavy", "snow", 4, "rare", N("c00", "iron_helmet", "BRONZE", "RUNIC"),
  "Elmo de chifres com runas de vigor gravadas na testa.",
  fx=[P(max_hp=15)])
I("runist_hat", "Chapéu do Runista", "helmet:hat", "snow", 4, "uncommon", V("wizard_hat", "RUNIC", "FROST"),
  "Chapéu pontudo azul-escuro com runas de prata.")
I("glacial_greaves", "Grevas Glaciais", "legs:heavy", "snow", 4, "uncommon", V("plate_greaves", "GLACIAL", "GLACIAL"),
  "Grevas de placas azul-gelo, com o metal mais claro nas juntas.")
I("yeti_leggings", "Perneiras de Pele de Iéti", "legs:light", "snow", 4, "uncommon", V("leather_pants", "YETI"),
  "Perneiras felpudas de pele branca, para atravessar nevascas.")
I("runic_leggings", "Calças Rúnicas", "legs:cloth", "snow", 4, "rare", V("cloth_pants", "RUNIC"),
  "Calças de lã azul bordadas com runas que guardam mana.",
  fx=[P(max_mana=15)])
I("yeti_boots", "Botas de Pele de Iéti", "boots:light", "snow", 4, "uncommon", V("leather_boots", "YETI"),
  "Botas largas e felpudas que não escorregam no gelo.")
I("glacial_boots", "Botas Glaciais", "boots:heavy", "snow", 4, "uncommon", V("iron_boots", "GLACIAL", "GLACIAL"),
  "Botas de placas azul-gelo com cravos na sola.")
I("snowstrider_boots", "Botas do Andarilho da Neve", "boots:light", "snow", 4, "rare", V("swift_boots", "FROST", "GLACIAL"),
  "Botas encantadas que deslizam sobre a neve como patins.",
  fx=[P(move_speed_pct=0.04)])
I("yeti_mittens", "Luvas de Pele de Iéti", "gloves:light", "snow", 4, "common", V("leather_gloves", "YETI"),
  "Luvas grossas de pele. Os dedos agradecem.")
I("glacial_gauntlets", "Manoplas Glaciais", "gloves:heavy", "snow", 4, "uncommon", V("iron_gauntlets", "GLACIAL", "GLACIAL"),
  "Manoplas de aço azulado que deixam geada no que tocam.")
I("runic_gloves", "Luvas Rúnicas", "gloves:silk", "snow", 4, "rare", V("silk_gloves", "RUNIC", "FROST"),
  "Luvas de seda azul com runas de concentração nas palmas.",
  fx=[P(cost_reduction_pct=0.04)])
I("glacial_pauldrons", "Ombreiras Glaciais", "shoulders:heavy", "snow", 4, "uncommon", V("iron_pauldrons", "GLACIAL", "GLACIAL"),
  "Ombreiras de placas azul-gelo com bordas esbranquiçadas.")
I("yeti_mantle", "Manto de Pele de Iéti", "shoulders:light", "snow", 4, "uncommon", V("leather_pauldrons", "YETI"),
  "Pele branca de iéti sobre os ombros. Quente como uma lareira.")
I("rune_mantle", "Manto das Runas", "shoulders:mantle", "snow", 4, "rare", V("arcane_mantle", "RUNIC", "FROST"),
  "Capa curta azul com runas de prata. As magias pesam menos na mente.",
  fx=[P(mana_regen=0.4)])
I("yeti_fur_belt", "Cinto de Pele de Iéti", "belt", "snow", 4, "uncommon", V("leather_belt", "YETI", "FROST"),
  "Cinto forrado de pele branca, com fivela de prata.")
I("runic_belt", "Cinturão Rúnico", "belt", "snow", 4, "rare", V("warlord_belt", "RUNIC", "FROST"),
  "Cinturão com placas rúnicas que guardam o calor do corpo.",
  fx=[P(stamina_regen=1.0)])

# ===== CATACLISMO (tier 5) ===================================================
I("obsidian_dagger", "Adaga de Obsidiana", "w:dagger", "cataclysm", 5, "rare", V("iron_dagger", "OBSIDIAN", "OBSIDIAN"),
  "Lasca de vidro vulcânico afiada como nenhum aço consegue ser.",
  fx=[P(crit_chance=0.03)])
I("magma_fang", "Presa de Magma", "w:dagger", "cataclysm", 5, "epic", V("shadow_fang", "MAGMA"),
  "Adaga de rocha derretida que nunca esfria. Queima ao entrar.",
  fx=[EL("fire", 0.1), BURN("fire", 0.15, 4)])
I("star_katana", "Katana Estelar", "w:katana", "cataclysm", 5, "epic", V("moonlit_katana", "STAR", "STAR"),
  "Forjada com metal da estrela caída. A lâmina zune com raios presos.",
  fx=[EL("lightning", 0.08), P(crit_chance=0.02)])
I("obsidian_scimitar", "Cimitarra de Obsidiana", "w:sword", "cataclysm", 5, "rare", N("c26", "iron_sword", "OBSIDIAN", "OBSIDIAN"),
  "Lâmina curva de obsidiana negra, achada na borda da cratera.",
  fx=[P(crit_chance=0.02)])
I("magma_sword", "Espada de Magma", "w:sword", "cataclysm", 5, "epic", V("crypt_blade", "CINDER", "MAGMA"),
  "A lâmina brilha como brasa viva. Cada golpe deixa um rastro de fogo.",
  fx=[EL("fire", 0.1), BURN("fire", 0.15, 4)])
I("ash_spear", "Lança das Cinzas", "w:spear", "cataclysm", 5, "rare", V("dragoon_spear", "CINDER"),
  "Lança enegrecida pela chuva de cinzas da cratera.",
  fx=[P(melee_damage_pct=0.04)])
I("void_axe", "Machado do Vazio", "w:axe", "cataclysm", 5, "rare", V("runic_axe", "VOID"),
  "Machado de runas violetas que puxam a luz para dentro.",
  fx=[EL("shadow", 0.06)])
I("magma_greataxe", "Machado de Batalha Magmático", "w:greataxe", "cataclysm", 5, "epic", V("battle_axe", "CINDER", "MAGMA"),
  "Duas lâminas de magma solidificado. O chão chia onde ele toca.",
  fx=[EL("fire", 0.1), BURN("fire", 0.15, 4)])
I("star_hammer", "Martelo Estelar", "w:warhammer", "cataclysm", 5, "epic", V("thunder_hammer", "STAR", "STAR"),
  "Cabeça de metal estelar que solta raios a cada impacto.",
  fx=[EL("lightning", 0.08), CHAIN(0.15)])
I("obsidian_maul", "Malho de Obsidiana", "w:warhammer", "cataclysm", 5, "rare", V("iron_warhammer", "OBSIDIAN", "OBSIDIAN"),
  "Um bloco de obsidiana num cabo de ferro negro. Simples e devastador.")
I("cinder_greatsword", "Montante das Cinzas", "w:longsword", "cataclysm", 5, "rare", V("obsidian_greatsword", "CINDER"),
  "Espada enorme coberta de cinzas que nunca assentam.",
  fx=[EL("fire", 0.05)])
I("star_wand", "Varinha Estelar", "w:wand", "cataclysm", 5, "rare", V("ember_wand", "STAR"),
  "Uma pequena estrela presa numa haste de prata.",
  fx=[EL("lightning", 0.06)])
I("magma_staff", "Cajado de Magma", "w:staff", "cataclysm", 5, "epic", V("arcane_staff", "MAGMA", "CINDER"),
  "Cajado de rocha vulcânica com um coração de lava pulsando no topo.",
  fx=[EL("fire", 0.1), P(magic_damage_pct=0.05)])
I("abyss_staff", "Cajado do Abismo", "w:staff", "cataclysm", 5, "rare", V("necro_staff", "VOID"),
  "Cajado de ossos violeta do Abismo. Sussurra quando a lua some.",
  fx=[EL("shadow", 0.06)], skill="shadow")
I("meteor_bow", "Arco do Meteoro", "w:bow", "cataclysm", 5, "epic", V("hunter_longbow", "MAGMA"),
  "Arco de madeira petrificada pelo impacto da estrela. As flechas chegam em chamas.",
  fx=[EL("fire", 0.1), BURN("fire", 0.12, 4)])
I("obsidian_bow", "Arco de Obsidiana", "w:bow", "cataclysm", 5, "rare", V("elven_bow", "OBSIDIAN"),
  "Arco negro com lascas de obsidiana nas pontas.",
  fx=[P(crit_chance=0.02)])
I("obsidian_shield", "Escudo de Obsidiana", "sh:shield", "cataclysm", 5, "rare", V("iron_shield", "MAGMA", "OBSIDIAN"),
  "Escudo de vidro vulcânico com o coração em brasa.",
  fx=[P(damage_reduction_pct=0.02)])
I("magma_bastion", "Bastião de Magma", "sh:heavy_shield", "cataclysm", 5, "epic", V("bastion_shield", "MAGMA", "CINDER"),
  "Escudo pesado de rocha negra rachada por veios de lava.",
  fx=[P(damage_reduction_pct=0.03, max_hp=20)])
I("void_crystal", "Cristal do Vazio", "sh:focus", "cataclysm", 5, "epic", N("c40", "frost_orb", "VOID"),
  "Estilhaço do Vazio que zumbe na mão. Chama espectros e bebe vida.",
  fx=[P(max_mana=20)], skill="shadow", grants=["summon_spectre", "life_drain", "shadow_form"])
I("shadow_prism", "Prisma Sombrio", "sh:focus", "cataclysm", 5, "rare", N("c42", "frost_orb", "VOID"),
  "Cristal violeta que dobra a luz. Amaldiçoa quem estiver diante dele.",
  skill="shadow", grants=["weakness_curse", "slowing_hex"])
I("star_fragment", "Fragmento Estelar", "sh:focus", "cataclysm", 5, "epic", N("c52", "ember_stone", "SUN"),
  "Pedaço ainda quente da estrela caída. Faz chover fogo do céu.",
  fx=[P(magic_damage_pct=0.04)], skill="elemental", grants=["meteor", "chain_lightning", "cataclysm"])
I("comet_shard", "Lasca de Cometa", "sh:focus", "cataclysm", 5, "rare", N("c55", "ember_stone", "GLACIAL"),
  "Fragmento azul de um cometa que caiu junto com a estrela.",
  skill="elemental", grants=["ice_lance", "chain_lightning"])
I("obsidian_mail", "Cota de Obsidiana", "armor:medium", "cataclysm", 5, "rare", V("chain_mail", "OBSIDIAN", "OBSIDIAN"),
  "Cota de malha de anéis de vidro negro. Leve, fria e dura.",
  fx=[P(crit_chance=0.02)])
I("magma_plate", "Armadura de Magma", "armor:heavy", "cataclysm", 5, "epic", V("obsidian_plate", "MAGMA", "CINDER"),
  "Placas de rocha negra com lava correndo nas juntas. Quente por dentro, mortal por fora.",
  fx=[P(max_hp=25, damage_reduction_pct=0.04)])
I("star_robe", "Manto Estelar", "armor:robe", "cataclysm", 5, "epic", V("shadow_robe", "STAR", "STAR"),
  "Tecido escuro salpicado de pontos de luz, como o céu antes da queda.",
  fx=[P(mana_regen=0.6, max_mana=20)])
I("cinder_robe", "Túnica das Cinzas", "armor:robe", "cataclysm", 5, "rare", V("mage_robe", "CINDER", "MAGMA"),
  "Túnica de lã cinza com brasas presas na barra. Nunca pega fogo.",
  fx=[P(magic_damage_pct=0.04)])
I("ash_horned_helm", "Elmo Chifrudo de Cinzas", "helmet:heavy", "cataclysm", 5, "rare", N("c02", "iron_helmet", "CINDER", "OBSIDIAN"),
  "Elmo enegrecido com chifres retorcidos. Achado num guerreiro petrificado.",
  fx=[P(max_hp=15)])
I("star_circlet", "Diadema Estelar", "helmet:hat", "cataclysm", 5, "epic", N("c21", "leather_cap", "SUN", "STAR"),
  "Diadema dourado com uma gema que guarda a luz da estrela.",
  fx=[P(mana_regen=0.5, magic_damage_pct=0.04)])
I("obsidian_helm", "Elmo de Obsidiana", "helmet:heavy", "cataclysm", 5, "rare", V("iron_helmet", "OBSIDIAN", "OBSIDIAN"),
  "Elmo fechado de obsidiana polida. O reflexo do inimigo é a última coisa que ele vê.",
  fx=[P(damage_reduction_pct=0.02)])
I("void_hat", "Chapéu do Vazio", "helmet:hat", "cataclysm", 5, "rare", V("wizard_hat", "VOID"),
  "Chapéu violeta com estrelas que não são deste céu.",
  fx=[P(max_mana=15)])
I("obsidian_greaves", "Grevas de Obsidiana", "legs:heavy", "cataclysm", 5, "rare", V("plate_greaves", "OBSIDIAN", "OBSIDIAN"),
  "Grevas negras e lisas de vidro vulcânico.",
  fx=[P(max_hp=10)])
I("magma_greaves", "Grevas de Magma", "legs:heavy", "cataclysm", 5, "epic", V("plate_greaves", "MAGMA", "MAGMAROCK"),
  "Grevas de rocha negra com veios de lava acesa.",
  fx=[P(max_hp=15, damage_reduction_pct=0.03)])
I("star_leggings", "Calças Estelares", "legs:cloth", "cataclysm", 5, "rare", V("cloth_pants", "STAR"),
  "Tecido escuro com pontos de luz que se movem como constelações.",
  fx=[P(mana_regen=0.3)])
I("obsidian_boots", "Botas de Obsidiana", "boots:heavy", "cataclysm", 5, "rare", V("iron_boots", "OBSIDIAN", "OBSIDIAN"),
  "Botas pesadas de placas negras, firmes no chão rachado da cratera.",
  fx=[P(max_hp=10)])
I("blazing_cinder_boots", "Botas das Cinzas Ardentes", "boots:light", "cataclysm", 5, "epic", V("swift_boots", "CINDER", "MAGMA"),
  "Botas que deixam pegadas em brasa. Correm como fogo no capim seco.",
  fx=[P(move_speed_pct=0.05, stamina_regen=1.0)])
I("void_boots", "Botas do Vazio", "boots:light", "cataclysm", 5, "rare", V("leather_boots", "VOID"),
  "Botas violeta que parecem pisar um palmo acima do chão.",
  fx=[P(move_speed_pct=0.03)])
I("obsidian_gauntlets", "Manoplas de Obsidiana", "gloves:heavy", "cataclysm", 5, "rare", V("iron_gauntlets", "OBSIDIAN", "OBSIDIAN"),
  "Manoplas negras com nós de vidro afiado.",
  fx=[P(crit_chance=0.01)])
I("magma_gauntlets", "Manoplas de Magma", "gloves:heavy", "cataclysm", 5, "epic", V("iron_gauntlets", "MAGMA", "MAGMAROCK"),
  "Manoplas de rocha incandescente. Seus golpes queimam.",
  fx=[EL("fire", 0.05), P(crit_chance=0.02)])
I("star_gloves", "Luvas Estelares", "gloves:silk", "cataclysm", 5, "rare", V("silk_gloves", "STAR", "STAR"),
  "Luvas de seda escura com constelações bordadas em prata.",
  fx=[P(cost_reduction_pct=0.05)])
I("obsidian_pauldrons", "Ombreiras de Obsidiana", "shoulders:heavy", "cataclysm", 5, "rare", V("iron_pauldrons", "OBSIDIAN", "OBSIDIAN"),
  "Ombreiras negras com bordas cortantes.",
  fx=[P(damage_reduction_pct=0.02)])
I("magma_pauldrons", "Ombreiras de Magma", "shoulders:heavy", "cataclysm", 5, "epic", V("iron_pauldrons", "MAGMA", "MAGMAROCK"),
  "Ombreiras de rocha vulcânica que fumegam sem parar.",
  fx=[P(max_hp=20, damage_reduction_pct=0.03)])
I("void_mantle", "Manto do Vazio", "shoulders:mantle", "cataclysm", 5, "rare", V("arcane_mantle", "VOID", "VOID"),
  "Capa curta que parece feita de noite sem estrelas.",
  fx=[P(max_mana=20)])
I("obsidian_belt", "Cinturão de Obsidiana", "belt", "cataclysm", 5, "rare", V("warlord_belt", "OBSIDIAN", "OBSIDIAN"),
  "Placas de obsidiana presas em couro negro de cão infernal.",
  fx=[P(damage_reduction_pct=0.02)])
I("star_belt", "Cinturão Estelar", "belt", "cataclysm", 5, "epic", V("warlord_belt", "STAR", "STAR"),
  "Cinturão de metal estelar que pulsa no ritmo do coração da cratera.",
  fx=[P(max_hp=15, max_mana=20, hp_regen=0.5)])

# ===== v14 (Agente G): martelos de uma mão (`mace`) ===========================
# Base: iron_mace (Martelo de Ferro, tier 1, feito à mão em data/items.json;
# camada em pixellab_held.V14_HELD, ícone em tools/build_icons_v14.py).
# No fim da tabela para não mexer na ordem dos itens da v12.
I("grove_mace", "Maça do Bosque", "w:mace", "forest", 2, "uncommon", V("iron_mace", "MOSS", "MOSSIRON"),
  "Martelo curto de ferro velho, com musgo nas frestas da cabeça. Os guardas do bosque juram por ele.")
I("bronze_mace", "Maça de Bronze", "w:mace", "plains", 2, "common", V("iron_mace", "OAK", "BRONZE"),
  "Cabeça de bronze fundido num cabo de freixo. A arma de todo recruta da milícia.")
I("templar_mace", "Martelo do Templário", "w:mace", "plains", 3, "rare", V("iron_mace", "CRIMSON", "WHEAT"),
  "Martelo dos templários de Altarrubra, com a cabeça gravada de preces. Cada golpe ressoa com luz.",
  fx=[EL("holy", 0.05)])
I("sun_mace", "Martelo Solar", "w:mace", "desert", 3, "uncommon", V("iron_mace", "SAND", "SUN"),
  "Martelo de cabeça dourada dos sacerdotes do sol. Brilha ao meio-dia.")
I("rune_mace", "Maça Rúnica", "w:mace", "snow", 4, "rare", V("iron_mace", "RUNIC", "GLACIAL"),
  "Maça de Fortefrio com runas de gelo. Quem leva o golpe sente o frio nos ossos.",
  fx=[SLOW(0.12)])
I("obsidian_mace", "Maça de Obsidiana", "w:mace", "cataclysm", 5, "uncommon", V("iron_mace", "OBSIDIAN", "OBSIDIAN"),
  "Bloco de vidro vulcânico preso num cabo de ferro negro. Pesa mais do que parece.")
I("dawn_mace", "Martelo da Aurora", "w:mace", "cataclysm", 5, "epic", V("iron_mace", "STAR", "SUN"),
  "Martelo de metal estelar que brilha como o primeiro sol. Fere com luz e fecha as feridas de quem o empunha.",
  fx=[EL("holy", 0.08), P(hp_regen=0.4)])


# ---------------------------------------------------------------------------
# Montagem
# ---------------------------------------------------------------------------
TYPE_OF = {"w": "weapon", "sh": "shield", "armor": "armor", "helmet": "helmet", "legs": "legs",
		   "boots": "boots", "gloves": "gloves", "shoulders": "shoulders", "belt": "belt"}


def _round5(v: float) -> int:
	return int(round(v / 5.0)) * 5


def item_entry(it: dict) -> dict:
	kind = it["kind"]
	pre, _, sub = kind.partition(":")
	base_eq, base_mods = stats(kind, it["tier"], it["rarity"])
	slot = TYPE_OF[pre] if pre != "sh" else "shield"
	eq: dict = {"slot": "weapon" if pre == "w" else slot}
	if pre in ("w", "sh"):
		eq["weapon_type"] = sub
	if it["skill"]:
		eq["skill"] = it["skill"]
	if it.get("atk") and "attack" not in base_eq:
		eq["attack"] = it["atk"]
	for k in ("attack", "defense", "magic_power", "ranged"):
		if k in base_eq:
			eq[k] = base_eq[k]
	if it["grants"]:
		eq["grants_spells"] = it["grants"]
	typ = "weapon" if pre == "w" else ("focus" if sub == "focus" else slot)
	effects: list = []
	mods = dict(base_mods)
	for e in it["fx"]:
		if e["type"] == "passive":
			for k, v in e["mods"].items():
				mods[k] = round(float(mods.get(k, 0.0)) + float(v), 4)
		else:
			effects.append(e)
	if mods:
		effects.insert(0, {"type": "passive", "mods": {k: (int(v) if float(v).is_integer() and k.startswith("max_") else v) for k, v in mods.items()}})
	value = max(5, _round5(VALUE[it["tier"] - 1] * VALUE_MULT[it["rarity"]]))
	out = {"name": it["name"], "description": it["desc"], "type": typ, "rarity": it["rarity"],
		   "biome": it["biome"], "value": value, "stack": False, "equip": eq}
	if effects:
		out["effects"] = effects
	return out


def _inline(d) -> str:
	return json.dumps(d, ensure_ascii=False).replace("{", "{ ", 1)[:-1] + " }" if isinstance(d, dict) and d else json.dumps(d, ensure_ascii=False)


def entry_text(iid: str, e: dict, nl: str) -> str:
	lines = [f'\t"{iid}": {{']
	keys = list(e.keys())
	for i, k in enumerate(keys):
		comma = "," if i < len(keys) - 1 else ""
		if k == "equip":
			lines.append(f'\t\t"equip": {_inline(e[k])}{comma}')
		elif k == "effects":
			lines.append('\t\t"effects": [')
			for j, ef in enumerate(e[k]):
				lines.append("\t\t\t" + json.dumps(ef, ensure_ascii=False) + ("," if j < len(e[k]) - 1 else ""))
			lines.append("\t\t]" + comma)
		else:
			lines.append(f'\t\t"{k}": {json.dumps(e[k], ensure_ascii=False)}{comma}')
	lines.append("\t}")
	return nl.join(lines)


def write_items() -> None:
	path = os.path.join(DATA, "items.json")
	text = open(path, encoding="utf-8", newline="").read()
	nl = "\r\n" if "\r\n" in text else "\n"
	first = f'\t"{ITEMS[0]["id"]}": {{'
	if first in text:  # já gerado antes: corta do primeiro item gerado em diante
		text = text[:text.index(first)].rstrip().rstrip(",") + nl + "}" + nl
	body = text.rstrip()
	assert body.endswith("}")
	body = body[:-1].rstrip()
	parts = [entry_text(it["id"], item_entry(it), nl) for it in ITEMS]
	text = body + "," + nl + ("," + nl).join(parts) + nl + "}" + nl
	json.loads(text)
	open(path, "w", encoding="utf-8", newline="").write(text)


# --- distribuição (edição por linha, preserva o estilo dos arquivos) ---------

def _gen_ids() -> set:
	return {it["id"] for it in ITEMS}


def _strip_generated(lines: list[str]) -> list[str]:
	ids = _gen_ids()
	out = []
	for l in lines:
		m = re.search(r'"item_id":\s*"([a-z0-9_]+)"', l)
		if m and m.group(1) in ids and l.count('"item_id"') == 1:
			continue
		out.append(l)
	return out


def _fix_commas(lines: list[str]) -> list[str]:
	"""Garante vírgula entre elementos e nenhuma antes de ] / }."""
	out = list(lines)
	for i in range(len(out) - 1):
		cur = out[i].rstrip()
		nxt = out[i + 1].strip()
		if not cur or not nxt or cur.endswith("[") or cur.endswith("{"):
			continue
		if nxt.startswith("]") or nxt.startswith("}"):
			if cur.endswith(","):
				out[i] = cur[:-1]
		elif cur.endswith("}") or cur.endswith("]") or cur.endswith('"') or cur[-1].isdigit() or cur.endswith("true") or cur.endswith("false"):
			out[i] = cur + ","
	return out


def _category(it: dict) -> str:
	pre, _, sub = it["kind"].partition(":")
	if sub in ("wand", "staff", "focus", "robe", "hat", "cloth", "silk", "mantle"):
		return "magic"
	if pre == "w" or sub in ("heavy", "shield", "heavy_shield", "medium"):
		return "forge"
	return "general"


def shop_plan() -> dict[str, list]:
	plan: dict[str, list] = {}
	for it in ITEMS:
		if it["rarity"] not in SHOP_RARITIES:
			continue
		shops = BIOME_SHOPS.get(it["biome"], {})
		if not shops:
			continue
		cat = _category(it)
		if cat == "forge" and "armory" in shops and not it["kind"].startswith("w:"):
			cat = "armory"  # planícies: armas na Forja Rubra, armaduras/escudos no cais
		targets = list(shops.get(cat, []))
		if it["tier"] <= 2 and it["rarity"] == "common":
			targets += shops.get("village", [])
		price = item_entry(it)["value"] * 2
		for s in dict.fromkeys(targets):
			plan.setdefault(s, []).append({"item_id": it["id"], "price": price})
	return plan


def write_shops() -> None:
	path = os.path.join(DATA, "shops.json")
	text = open(path, encoding="utf-8", newline="").read()
	nl = "\r\n" if "\r\n" in text else "\n"
	lines = _strip_generated(text.split(nl))
	for sid, entries in shop_plan().items():
		start = next(i for i, l in enumerate(lines) if l.startswith(f'\t"{sid}": {{'))
		st = next(i for i in range(start, len(lines)) if '"stock": [' in lines[i])
		end = next(i for i in range(st, len(lines)) if lines[i].strip().startswith("]"))
		new = ["\t\t\t" + "{ " + f'"item_id": "{e["item_id"]}", "price": {e["price"]}' + " }" for e in entries]
		lines[end:end] = new
	text = nl.join(_fix_commas(lines))
	json.loads(text)
	open(path, "w", encoding="utf-8", newline="").write(text)


def chest_plan() -> dict[str, list]:
	"""Por bioma, em rodízio nos baús das masmorras do bioma: todos os épicos
	e raros até CHEST_MAX itens novos por baú (o resto dos raros cai no loot
	e nas lojas)."""
	plan: dict[str, list] = {}
	for biome, chests in BIOME_CHESTS.items():
		pool = [it for it in ITEMS if it["biome"] == biome and it["rarity"] in ("epic", "rare")]
		pool.sort(key=lambda it: (0 if it["rarity"] == "epic" else 1, it["tier"]))
		for i, it in enumerate(pool):
			c = chests[i % len(chests)]
			if it["rarity"] == "epic" or len(plan.get(c, [])) < CHEST_MAX:
				plan.setdefault(c, []).append(it["id"])
	return plan


CHEST_MAX = 5


def write_chests() -> None:
	path = os.path.join(DATA, "chests.json")
	text = open(path, encoding="utf-8", newline="").read()
	nl = "\r\n" if "\r\n" in text else "\n"
	ids = _gen_ids()
	lines = text.split(nl)
	# remove itens gerados das listas de uma linha e das multilinha
	for i, l in enumerate(lines):
		if '"items": [' in l and l.rstrip().endswith("],"):
			pre, _, rest = l.partition('"items": [')
			arr = json.loads("[" + rest.rstrip().rstrip(",")[:-1] + "]")
			arr = [e for e in arr if e["item_id"] not in ids]
			lines[i] = pre + '"items": [' + ", ".join("{ " + f'"item_id": "{e["item_id"]}", "count": {e["count"]}' + " }" for e in arr) + "],"
	lines = _strip_generated(lines)
	for cid, add in chest_plan().items():
		start = next(i for i, l in enumerate(lines) if l.startswith(f'\t"{cid}": {{'))
		it_i = next(i for i in range(start, len(lines)) if '"items": [' in lines[i])
		l = lines[it_i]
		extra = ["{ " + f'"item_id": "{x}", "count": 1' + " }" for x in add]
		if l.rstrip().endswith("],"):
			body = l.rstrip()[:-2]
			lines[it_i] = body + (", " if not body.endswith("[") else "") + ", ".join(extra) + "],"
		else:
			end = next(i for i in range(it_i, len(lines)) if lines[i].strip().startswith("]"))
			lines[end:end] = ["\t\t\t" + x for x in extra]
	text = nl.join(_fix_commas(lines))
	json.loads(text)
	open(path, "w", encoding="utf-8", newline="").write(text)


def write_loot() -> None:
	path = os.path.join(DATA, "loot_tiers.json")
	text = open(path, encoding="utf-8", newline="").read()
	nl = "\r\n" if "\r\n" in text else "\n"
	lines = _strip_generated(text.split(nl))
	for t in range(1, 6):
		start = next(i for i, l in enumerate(lines) if l.strip().startswith(f'"{t}": {{'))
		it_i = next(i for i in range(start, len(lines)) if '"items": [' in lines[i])
		end = next(i for i in range(it_i, len(lines)) if lines[i].strip().startswith("]"))
		new = []
		raw = lambda it: LOOT_WEIGHT[it["rarity"]] * (0.5 if it["kind"] == "w:katana" else 1.0)
		totals: dict = {}
		for it in ITEMS:
			if it["tier"] == t:
				totals[it["biome"]] = totals.get(it["biome"], 0.0) + raw(it)
		for it in ITEMS:
			if it["tier"] != t:
				continue
			# peso total dos itens novos por (tier, bioma) <= LOOT_BIOME_TOTAL
			w = round(raw(it) * min(1.0, LOOT_BIOME_TOTAL / totals[it["biome"]]), 3)
			new.append("\t\t\t\t" + "{ " + f'"item_id": "{it["id"]}", "weight": {w:g}, "rare": true, "biome": "{it["biome"]}"' + " }")
		lines[end:end] = new
	text = nl.join(_fix_commas(lines))
	json.loads(text)
	open(path, "w", encoding="utf-8", newline="").write(text)


# --- arte --------------------------------------------------------------------

def variant_spec(it: dict) -> dict:
	a = it["art"]
	spec = {"base": a["base"]}
	for k in ("ramp", "gray_ramp"):
		if k in a:
			spec[k] = a[k]
	if "ramp" not in spec:
		spec["ramp"] = spec.get("gray_ramp")
	if "icon" in a:
		spec["icon_pixellab"] = a["icon"]
	return spec


def write_variants_json() -> None:
	path = os.path.join(TOOLS, "item_variants.json")
	cur = json.load(open(path, encoding="utf-8"))
	out = {"_doc": cur.get("_doc", "")}
	out["_doc_v12_i"] = ("Gerado por tools/build_items_v12.py (Agente I). icon_pixellab = ícone de forma nova do lote "
						 "PixelLab 4799bc80 (candidato cNN; o gerador de variações refaz só a camada: o ícone vem do "
						 "build_items_v12.py --cands).")
	for it in ITEMS:
		out[it["id"]] = variant_spec(it)
	txt = json.dumps(out, ensure_ascii=False, indent="\t") + "\n"
	open(path, "w", encoding="utf-8", newline="\n").write(txt)


def build_art(cands: str | None) -> dict:
	entries = {}
	for it in ITEMS:
		spec = variant_spec(it)
		entries[it["id"]] = biv.build_variant(it["id"], spec)
		if "icon_pixellab" in spec:
			dst = os.path.join(biv.ICON_DIR, it["id"] + ".png")
			src = os.path.join(cands, spec["icon_pixellab"] + ".png") if cands else None
			if src and os.path.exists(src):
				from PIL import Image
				biv.opaque_only(Image.open(src).convert("RGBA")).save(dst)
			elif not cands:
				raise SystemExit(f"{it['id']}: ícone PixelLab precisa de --cands <pasta com {spec['icon_pixellab']}.png>")
	biv.save_appearance(entries)
	return entries


def main() -> None:
	args = sys.argv[1:]

	def opt(name):
		if name in args:
			i = args.index(name)
			v = args[i + 1]
			del args[i:i + 2]
			return v
		return None

	cands = opt("--cands")
	ids = [it["id"] for it in ITEMS]
	assert len(ids) == len(set(ids)), "ids repetidos"
	names = [it["name"] for it in ITEMS]
	assert len(names) == len(set(names)), "nomes repetidos"
	write_items()
	write_shops()
	write_chests()
	write_loot()
	write_variants_json()
	if "--no-art" not in args:
		build_art(cands)
	print(f"{len(ITEMS)} itens")


if __name__ == "__main__":
	main()
