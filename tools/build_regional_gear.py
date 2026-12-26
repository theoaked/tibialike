"""Equipamentos das cinco regiões. Rode depois de build_equipped_models.py.

Atualiza somente os registros desta coleção. Usa os limites de atributos
da v12, os ícones locais e as mesmas paletas na roupa e na ficha. As tabelas
de chefes e lendários ficam intactas. Requer Pillow para gerar as sprites.
"""
import json
from pathlib import Path

import build_item_variants as art
from build_items_v12 import BURN, CHAIN, EL, LEECH, P, SLOW, entry_text, item_entry

DATA = Path(__file__).resolve().parents[1] / "data"

# Cada coluna corresponde a uma etapa da exploração. O mesmo tipo de peça
# alterna a especialização ao longo do jogo.
BIOMES = ["forest", "plains", "desert", "snow", "cataclysm"]
NAMES = [
    ("do Espinheiro", "das Nascentes", "da Seiva", "do Salgueiro", "da Vigília"),
    ("do Trovão Seco", "do Poente", "da Travessia", "dos Sete Ventos", "do Estuário"),
    ("do Meio-Dia", "do Sal Vermelho", "do Oásis", "da Tempestade de Areia", "da Serpente"),
    ("da Geada Azul", "do Fiorde", "das Luzes do Norte", "do Degelo", "do Solstício"),
    ("da Fenda", "da Chuva de Fogo", "do Eclipse", "da Órbita", "do Último Fulgor"),
]
# Bases, nome na mochila e estilos em cada região.
MODELS = [
    ("w:sword", "militia_sword", "Espada", "counter blade leech guard spark"),
    ("w:dagger", "iron_dagger", "Adaga", "blade sprint poison leech hunter"),
    ("w:katana", "ashigaru_katana", "Katana", "- spark blade ice counter"),
    ("w:axe", "bearded_axe", "Machadinha", "grit counter burn sprint blade"),
    ("w:greataxe", "battle_axe", "Machado Duplo", "blade grit counter leech burn"),
    ("w:spear", "iron_spear", "Lança", "sprint hunter blade ice spark"),
    ("w:mace", "iron_mace", "Maça", "guard spark grit counter leech"),
    ("w:longsword", "knight_longsword", "Montante", "counter guard blaze grit blade"),
    ("w:warhammer", "iron_warhammer", "Malho", "grit blade spark guard burn"),
    ("w:bow", "elven_bow", "Arco", "hunter spark sprint ice poison"),
    ("w:staff", "arcane_staff", "Cajado", "mana storm burn frost siphon"),
    ("w:wand", "apprentice_wand", "Varinha", "sage mana blaze storm arcane"),
    ("sh:shield", "iron_shield", "Escudo", "guard counter grit sage leech"),
    ("sh:heavy_shield", "tower_shield", "Pavês", "- grit guard counter storm"),
    ("sh:focus", "apprentice_tome", "Códice", "sage storm arcane mana siphon"),
    ("armor:heavy", "plate_armor", "Couraça", "grit guard counter hunter blade"),
    ("helmet:hat", "wizard_hat", "Chapéu", "arcane hunter mana sage frost"),
    ("legs:heavy", "plate_greaves", "Grevas", "guard blade sprint grit counter"),
    ("boots:light", "leather_boots", "Botas", "sprint hunter grit arcane blade"),
    ("gloves:light", "leather_gloves", "Luvas", "blade storm hunter sage counter"),
    ("shoulders:mantle", "arcane_mantle", "Manto", "mana arcane sage frost storm"),
    ("belt", "leather_belt", "Cinturão", "guard sprint hunter mana arcane"),
]
# Nome de perfil -> texto sobre seu papel e paleta do detalhe dominante.
STYLES = {
    "counter": ("Cortes precisos abrem a guarda mesmo nas lutas longas.", "78304a d73b65 ffbb87"),
    "blade": ("A têmpera favorece quem luta ao alcance do braço.", "784931 d39454 ffe696"),
    "leech": ("Uma fração de cada golpe volta ao portador como vida.", "692141 af1e41 ff5e55"),
    "guard": ("As placas sobrepostas amortecem os golpes recebidos.", "364a72 6296be e9fdff"),
    "spark": ("Uma descarga pode saltar de um alvo para o vizinho.", "695fb5 869cee c4f9ff"),
    "sprint": ("O acabamento leve ajuda a alcançar ou despistar a presa.", "106955 30b591 97fbc7"),
    "poison": ("A resina amarga pode envenenar o alvo a cada golpe.", "477120 88c139 c6ff71"),
    "hunter": ("Marcas de distância ajudam a acertar os tiros mais difíceis.", "745427 c28832 ffe3a6"),
    "ice": ("Uma lasca de gelo pode prender os passos da presa.", "266991 49bede bcfeff"),
    "grit": ("O peso bem distribuído permite lutar por mais tempo.", "535d42 88ad56 fde9a1"),
    "burn": ("Pequenas brasas podem incendiar quem sofrer um golpe.", "a1321b ec6428 ffce5e"),
    "blaze": ("O calor acumulado acrescenta fogo aos ataques.", "9f3816 d46423 fff592"),
    "mana": ("Fios de prata conduzem mana de volta ao portador.", "34339a 596fda 9af9ff"),
    "storm": ("Runas de tempestade concentram energia sem esgotar a reserva de mana.", "383e81 8079ca ddc1ff"),
    "frost": ("Inscrições de gelo canalizam magia com menor gasto de energia.", "356781 6aaad5 ccecff"),
    "siphon": ("Um selo sombrio reforça a magia e recupera vida nos golpes.", "491e72 9b41a8 ffd4e7"),
    "sage": ("Gravuras de meditação poupam energia ao usar habilidades.", "4d3490 b072d9 f3bdff"),
    "arcane": ("Cristais lapidados ampliam a força de quem conjura magia.", "29629c 429cf9 a2f1fc"),
}
BOOKS = [
    ("nature", ["summon_wolf", "heal_self"]),
    ("elemental", ["chain_lightning", "arcane_shield"]),
    ("elemental", ["fire_bolt", "meteor"]),
    ("nature", ["storm_totem", "renew"]),
    ("shadow", ["life_drain", "summon_spectre"]),
]


def bonuses(style, tier):
    # As opções mais ofensivas têm menos recursos defensivos e vice-versa.
    pct = .01 * (tier + 1)
    small = .005 * (tier + 2)
    return {
        "counter": [P(crit_chance=small, hp_regen=.12*tier)],
        "blade": [P(melee_damage_pct=pct, max_stamina=tier+2)],
        "leech": [LEECH(.005*tier), P(max_hp=tier*3)],
        "guard": [P(damage_reduction_pct=small, max_hp=tier*3)],
        "spark": [CHAIN(.08+.02*tier), P(crit_chance=.005*tier)],
        "sprint": [P(move_speed_pct=.01*tier, stamina_regen=.22*tier)],
        "poison": [BURN("poison", .16, 1+tier//2), P(crit_chance=.015)],
        "hunter": [P(ranged_damage_pct=pct, max_stamina=2+tier)],
        "ice": [SLOW(.18, .64, 1.7), P(move_speed_pct=.025)],
        "grit": [P(max_stamina=4+tier*2, stamina_regen=.24*tier)],
        "burn": [BURN("fire", .16, tier-1), P(crit_chance=.015)],
        "blaze": [EL("fire", round(.03+tier*.014, 3)), P(stamina_regen=.3)],
        "mana": [P(max_mana=5+tier*3, mana_regen=.13*tier)],
        "storm": [P(magic_damage_pct=small, max_mana=4+tier*3)],
        "frost": [P(magic_damage_pct=small, cost_reduction_pct=small)],
        "siphon": [LEECH(.025), P(magic_damage_pct=.045)],
        "sage": [P(cost_reduction_pct=small, mana_regen=.15*tier)],
        "arcane": [P(magic_damage_pct=pct, max_mana=2+tier*2)],
    }[style]


def collection():
    for order, (kind, base, name, style_list) in enumerate(MODELS):
        for index, style in enumerate(style_list.split()):
            if style == "-":
                continue
            tier = index + 1
            biome = BIOMES[index]
            item_id = "craft_" + biome + "_" + kind.replace(":", "_")
            profile, colors = STYLES[style]
            skill, grants = BOOKS[index] if kind == "sh:focus" else (None, [])
            effects = bonuses(style, tier)
            rare = kind == "w:katana" or any(ef["type"] != "passive" for ef in effects)
            rarity = "rare" if rare or tier >= 4 else "uncommon"
            if tier == 5 and order % 2 == 0 or tier == 4 and order in [6, 10, 15]:
                rarity = "epic"
            item = item_entry(dict(kind=kind, biome=biome, tier=tier, rarity=rarity,
                name=f"{name} {NAMES[index][order % 5]}", desc=profile, skill=skill, grants=grants, fx=effects))
            # Alguns modelos sacrificam um ponto bruto em favor do efeito ao acertar.
            eq = item["equip"]
            if kind.startswith("w:") and kind not in ["w:wand", "w:staff"]:
                eq["attack"] = min([6,10,14,16,17][index], eq["attack"])
                if style in ("leech","ice","spark","burn","poison"):
                    eq["attack"] -= 1
            if kind == "w:wand":
                eq["magic_power"] = max([3,5,7,9,11][index], eq["magic_power"])
            if kind == "belt":
                values = item["effects"][0]["mods"]
                values["max_stamina"] = min(20, values.get("max_stamina", 0))
            # Uma cor de acabamento por região e cor de gema por especialização.
            edge = ["536c32","75463b","975d2c","486993","57326c"][index]
            accent = ["cfefa0","ffdba8","ffe095","b9f4ff","e6a2ff"][index]
            spec = dict(base=base, ramp=["#130f22","#"+edge]+["#"+c for c in colors.split()],
                        gray_ramp=["#100f19","#"+edge, "#"+colors.split()[1], "#"+accent, "#fff8ef"])
            yield tier, item_id, item, spec

# Um exemplar por família em cada região, com acesso garantido a algumas peças.
SHOPS = {
    "vila_floresta": ["forest_w_spear","forest_legs_heavy"],
    "vila_planicies": ["plains_boots_light","plains_gloves_light"],
    "altarrubra_forja": ["plains_w_mace","plains_sh_heavy_shield"],
    "altarrubra_botica": ["plains_w_staff","plains_sh_focus"],
    "porto_armas": ["plains_w_dagger","plains_w_bow"],
    "porto_ervas": ["plains_helmet_hat","plains_shoulders_mantle"],
    "solmorto_forja": ["desert_w_axe","desert_w_longsword","desert_sh_shield"],
    "solmorto_alquimia": ["desert_w_wand","desert_sh_focus"],
    "vila_deserto": ["desert_legs_heavy","desert_belt"],
    "fortefrio_forja": ["snow_w_axe","snow_w_warhammer","snow_w_sword"],
    "fortefrio_runas": ["snow_w_wand","snow_helmet_hat"],
    "vila_neve": ["snow_boots_light","snow_shoulders_mantle"],
}
CHESTS = {
    "ow_picada":"forest_w_dagger", "ow_presa_rubra":"forest_w_axe",
    "ow_toco_podre":"forest_w_staff","ow_uivos":"forest_sh_shield",
    "ow_caravana":"plains_w_sword","ow_vigia":"plains_armor_heavy",
    "ow_estuario":"plains_w_katana","ow_falesia":"plains_w_spear",
    "ow_ossada":"desert_w_bow","ow_miragem":"desert_w_warhammer",
    "ow_lua_seca":"desert_helmet_hat","ow_cranio":"desert_w_staff",
    "ow_pinhal":"snow_sh_focus","ow_geleira":"snow_legs_heavy",
    "ow_abismo_branco":"snow_w_bow","ow_penhasco":"snow_armor_heavy",
    "ow_cinzas":"cataclysm_w_mace","ow_garganta":"cataclysm_w_dagger",
    "ow_meteoro":"cataclysm_w_staff","ow_estrela":"cataclysm_gloves_light",
    "ow_nucleo":"cataclysm_sh_focus",
}


def update_arrays(file, field, groups):
    # Só substitui as listas selecionadas. Repetir o gerador não altera
    # registros de outras coleções, nem duplica itens ou entradas nas lojas.
    path = DATA / (file + ".json")
    text = path.read_text(encoding="utf8")
    for key, entries in groups.items():
        begin = text.index(f'"{key}": {{')
        start = text.index("[", text.index(f'"{field}":', begin))
        old, end = json.JSONDecoder().raw_decode(text, start)
        keep = [r for r in old if not r["item_id"].startswith("craft_")]
        if file == "chests":
            new = json.dumps(keep+entries, ensure_ascii=False)
        else:
            depth = 3 if file == "shops" else 4
            pad = "\n" + "\t"*depth
            formatted = ["{ "+json.dumps(v,ensure_ascii=False)[1:-1]+" }" for v in keep+entries]
            new = "["+pad+(","+pad).join(formatted)+pad[:-1]+"]"
        text = text[:start] + new + text[end:]
    json.loads(text)
    path.write_text(text, encoding="utf8", newline="\n")


def main():
    records = list(collection())
    path = DATA / "items.json"
    text = path.read_text(encoding="utf8")
    old = json.loads(text)
    entries = {name: item for _, name, item, _ in records}
    assert len(entries) == len(records) == 108
    names = [v["name"] for v in (old | entries).values()]
    assert len(set(names)) == len(names), [n for n in names if names.count(n) > 1]
    for name in entries:
        if name in old:
            start = text.index(f'\t"{name}": {{')
            end = text.index("\n\t}",start)+3
            if text[end:end+1] == ",":
                end += 1
            text = text[:start] + text[end+1:]
    text = text.rstrip().removesuffix("}").rstrip().removesuffix(",")
    body = ",\n".join(entry_text(k, v, "\n") for k,v in entries.items())
    text += ",\n"+body+"\n}\n"
    assert json.loads(text) == old | entries
    loot = {str(i):[] for i in range(1,6)}
    shops = {}
    for store, ids in SHOPS.items():
        shops[store] = []
        for key in ids:
            item = entries["craft_"+key]
            assert item["rarity"] not in ("legendary","epic")
            shops[store].append({"item_id":"craft_"+key, "price":item["value"]*2})
    chests = {k:[{"item_id":"craft_"+v,"count":1}] for k,v in CHESTS.items()}
    assert all("craft_"+v in entries for v in CHESTS.values())
    layers = {}
    for tier, name, item, spec in records:
        weight = {"uncommon":.16,"rare":.105,"epic":.035}[item["rarity"]]
        loot[str(tier)].append({"item_id":name,"weight":weight,"rare":True,"biome":item["biome"]})
        layers[name] = art.build_variant(name,spec)
        assert layers[name]["pl"] == ["plb_"+name]
    path.write_text(text,encoding="utf8",newline="\n")
    art.save_appearance(layers)
    update_arrays("shops", "stock", shops)
    update_arrays("loot_tiers", "items", loot)
    update_arrays("chests", "items", chests)
    print(len(entries), "equipamentos,", sum(map(len,shops.values())), "em lojas,", len(chests), "em baús")


if __name__ == "__main__":
    main()
