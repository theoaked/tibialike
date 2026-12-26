"""Recria modelos equipados sem depender do ZIP de origem.

Execute python tools/build_equipped_models.py após a geração de variantes.
Cada família usa as poses de uma peça de referência que não é regravada.
As máscaras de pixellab_held recuperam posição e rotação exatas do punho,
inclusive para as folhas de trás e os golpes. Requer Pillow.
"""
from functools import lru_cache
from pathlib import Path

from PIL import Image, ImageOps

import pixellab_held as rig

CHARS = Path(__file__).resolve().parents[1] / "assets/chars"
FS = 64


def sheet(name):
    return Image.open(CHARS / f"plb_{name}.png").convert("RGBA")


def cells(im):
    for y in range(0, im.height, FS):
        for x in range(0, im.width, FS):
            frame = im.crop((x, y, x+FS, y+FS))
            if frame.getbbox():
                row = y//FS % 4 if y < 1024 else 2
                yield x, y, row, frame


def form(rows, pal, angle):
    return render(tuple(rows), tuple(pal.items()), angle)


@lru_cache(None)
def render(rows, colors, angle):
    pal = dict(colors)
    image, grip = rig.grid_image(rows, pal)
    image, grip, _ = rig.rotate(image, grip, angle)
    image = rig.outline(image)
    x, y, w, h = image.getbbox()
    return image.crop((x, y, w, h)), (grip[0]-x, grip[1]-y)


def silhouette(image):
    bounds = image.getbbox()
    mask = image.getchannel("A").crop(bounds)
    return mask.size, mask.tobytes()


@lru_cache(None)
def anchors(name, suffix):
    template = rig.WEAPONS[name]
    models = {}
    poses = []
    for x, y, row, frame in cells(sheet(name+suffix)):
        if row == 1:
            frame = ImageOps.mirror(frame)
        direction = ("north", "east", "south", "east")[row]
        if direction not in models:
            models[direction] = {}
            rows = rig._view_art(template, direction)
            for index in range(16):
                angle = index * rig.STEP
                shape, (gx, gy) = form(rows, template["pal"], angle)
                models[direction].setdefault(silhouette(shape), (gx, gy, angle))
        gx, gy, angle = models[direction][silhouette(frame)]
        left, top = frame.getbbox()[:2]
        poses.append((x, y, row, left+gx, top+gy, angle))
    return poses


def held(name, reference, model, colors, vertical=False, *, fit=False):
    pal = {k: "#" + v for k, v in zip("kmhlwabcG", colors.split())}
    pal.setdefault("G", pal["m"])
    assert reference != name
    cache = {}
    for suffix in ["", "_back"]:
        result = Image.new("RGBA", sheet(reference+suffix).size)
        for i, (x, y, row, px, py, angle) in enumerate(anchors(reference, suffix)):
            if name.endswith("_wand") and 512 <= y < 768:
                angle = anchors("iron_sword", suffix)[i][-1]
            side = row in (1, 3)
            if vertical and side and not 256 <= y < 512:
                angle = 0.0
            if vertical and side and 256 <= y < 512 and x == 0:
                angle = 0.0  # início do golpe com lança ou cajado
            rows = model["side" if side else "main"] if isinstance(model, dict) else model
            # A curva aponta para o lado do corte. Conserve o punho como pivô.
            reverse = name.endswith("_scimitar") and row != 2
            # Em golpes altos, incline a ponta até ela caber no quadro,
            # preservando o punho e os passos angulares do atlas.
            for delta in ([0, 1, -1, 2, -2, 3, -3, 4, -4] if fit else [0]):
                direction = (angle + delta * rig.STEP) % 360
                key = (side, direction, reverse)
                if key not in cache:
                    art = rows.split()
                    if reverse:
                        art = [line[::-1] for line in art]
                    cache[key] = form(art, pal, direction)
                part, (gx, gy) = cache[key]
                if not fit or (0 < px-gx < FS-part.width and 0 < py-gy < FS-part.height):
                    break
            else:
                raise ValueError(f"{name} não cabe no quadro {x//FS}, {y//FS}")
            frame = Image.new("RGBA", (FS, FS))
            frame.alpha_composite(part, (px-gx, py-gy))
            if row == 1:
                frame = ImageOps.mirror(frame)
            result.alpha_composite(frame, (x, y))
        result.save(CHARS / f"plb_{name}{suffix}.png")

# k, m, h, l, w em ordem de luminosidade + a, b, c para detalhes de
# couro, pedras, esmalte e reflexos. G marca o centro da empunhadura.
STEEL = "242433 50505d 808691 bec4cb f7f7ec 593b2a 8e6140 edbe60"
FROST = "101c3e 20437b 3a77ac 87d6ee e2ffff 39305a 3374ad 6ddcff"
LAVA = "2a101b 682026 ad3822 f87920 ffd559 23162b 64334a de2218"
GOLD = "421927 804226 b97928 f3bb42 ffe493 512828 764827 d12c31"
BRONZE = "391922 703f28 a96732 ce9554 ffe09a 4a3229 835530 bce5cf"
MOSS = "182921 2b4d37 5d7c34 9dbc4c e1dc82 4e3724 936735 b6d0a0"
DUSK = "1c122d 352350 653796 a766d9 f4bafe 372247 7c3094 7093f7"
WOOD = "281421 5b2f28 885132 bd7e46 ffd589 265786 38a9d5 df5733"
BLUE = "131b38 202e51 324b7d 5288c7 bbeaff 2c334e 4c73a4 91e2ff"
ONYX = "120e1c 24192a 433449 796578 bbadc1 382034 783447 ff4629"
SUN = "471c25 974030 e78939 f3c846 fff6ad 845432 e98f21 ffe468"
OAK = "261827 4c3227 805234 ab7d45 f6cd8b 704931 985429 439953"


def series(reference, model, variants, vertical=False):
    for item, palette in variants.items():
        held(item, reference, model, palette, vertical)


def weapons():
    # A mão direita tem as mesmas posições em machados, lanças e cajados.
    # A folha curta do machado não perde a ponta no recorte do golpe.
    axe = "bearded_axe"
    trident = """
        ....w.... ....l.... h...lh..h l...lh..l l...lh..l lh..lh.lh
        .lh.lh.lh ..lhllhm. ...hhmm.. ....b.... ...abc... ....a....
        ....a.... ....b.... ....a.... ....a.... ....a.... ....G....
        ....G.... ....a.... ....a.... ....a.... ....a.... ....b.... ....m....
    """
    series(axe, trident, {"swamp_trident": MOSS, "harbor_trident": STEEL, "glacial_trident": FROST}, True)
    axe_head = """
        .w...l. .lh.hm. .whlhl. wlhmhll wlhmhll wlhmhll .whlhl. .lh.hm. .w...l.
    """
    series(axe, axe_head + "...a... ...b... ...a... ...G... ...a... ...h...", {
        "runic_axe":"182237 205467 1c8196 2ac3b5 aaffef 643c2b b27141 4acaf6",
        "void_axe":DUSK, "frost_axe":FROST})
    double = """
        l.......h wl..l..hm wlhhwhhlm wlmmhmmhm wlmmhmmhm wlmmhmmhm wlhhlhhhm
        wl..l..hm l...h...h ....a.... ....b.... ....a.... ....a.... ....a....
        ....b.... ....G.... ....a.... ....h....
    """
    series(axe, double, {"battle_axe":STEEL, "legend_frostbite":FROST, "lumber_greataxe":STEEL,
                         "north_greataxe":BLUE, "crimson_greataxe":LAVA,
                         "crescent_greataxe":GOLD, "magma_greataxe":LAVA})
    mace = """
        ...h... wlllllh lhmmmhk lhhlhhk lhmmmhk hhhmhhm ...a... ...a... ...b...
        ...a... ...G... ...a... ...h...
    """
    series(axe, mace, {"iron_mace":STEEL, "grove_mace":MOSS, "bronze_mace":BRONZE,
            "templar_mace":BRONZE, "sun_mace":GOLD, "rune_mace":BLUE,
            "obsidian_mace":ONYX, "dawn_mace":SUN})
    hammer = """
        ...h.... lhlwlhlm wlhmhhlm wlhchhlm wlhchhlm wlhmhhlm lhlhlhlm ...b....
        ...a.... ...a.... ...a.... ...b.... ...a.... ...a.... ...b.... ...G....
        ...G.... ...a.... ...b.... ...h....
    """
    series(axe, hammer, {"iron_warhammer":STEEL, "militia_warhammer":ONYX, "bishop_hammer":STEEL,
              "thunder_hammer":GOLD.replace("d12c31","6cf2ff"), "pharaoh_hammer":GOLD,
              "glacier_hammer":FROST, "star_hammer":DUSK})
    curved = """
        ......w. .....wl. ....wllm ...wllhm ...wlhm. ..wllhm. ..wlhm.. ..lhm...
        ..lhm... ..lhm... ..lhm... ..lhm... hbblbbh. ...G.... ...a.... ..bh....
    """
    series("iron_sword", curved, {"crypt_blade":STEEL, "altar_blade":LAVA, "dune_scimitar":STEEL,
                "caliph_scimitar":STEEL, "winter_sword":FROST, "obsidian_scimitar":ONYX,
                "magma_sword":LAVA, "legend_sunscorch":SUN})
    skull = """
        ..lll.. .wlllh. wllllhh wlmlmhh .hhkhm. .lhlhm. ..bbb.. ...a... ...a... ...b...
        ...a... ...a... ...a... ...b... ...a... ...G... ...G... ...a... ...a... ...a...
        ...b... ...a... ...a... ...h...
    """
    series(axe, skull, {"necro_staff":"241a26 342f17 767354 c2c394 efe7ba 484a20 718239 d3f966",
            "frost_lich_staff":FROST, "abyss_staff":DUSK, "legend_glacial_heart":FROST}, True)
    series(axe, """
        ...l... ..wl... .hlwb.. h.wlh.m hhlllhm .hhmhm. ..bbb.. ...a... ...b... ...a... ...G... ...a... ...h...
    """, {"ember_wand":LAVA, "storm_wand":BLUE, "amber_wand":GOLD,
             "eternal_ice_wand":FROST, "star_wand":DUSK})
    series(axe, """
        ...whl .w.hl. .hhm.. ..h... .bhhh. ..b... ..a... ..a... ..G... ..a... ..h...
    """, {"apprentice_wand":BRONZE, "moss_wand":MOSS})
    series(axe, """
        ..lll.. .lhhhl. lhkkmhb lhkkkhb lhkkkhb .lhhhl. ..hhh.. ...b... ...a... ...a... ...G... ...a... ...m...
    """, {"void_wand":DUSK, "scarab_wand":"102023 133132 195654 20a597 81fff6 332c4d 806b66 af2bf1"})


def offhand():
    ref = "frost_orb"
    totem = """
        .....w..... ...alhlc... ...bhlhb... ....lhl.... lhhwwlwwhhl .cblkmklbc.
        .bmhlhlhmb. .c.mhGhm.c. ...blllb... ....mkm.... ....lhl.... ....hmh....
    """
    series(ref, totem, {"grove_totem":WOOD, "redfang_totem":"20192a 683832 a65b44 d7964f ffdf97 315586 3dbee7 9f2228"})
    held("owl_idol", ref, "h.....h .lhlhl. .kwkwk. .hhlhh. hmlwhmh hlmGlmh hmhwhmh m.hhham ..m.m..", BRONZE)
    series(ref, "hlllllh .hwwwh. .mclcm. .m.c.m. ..mGm.. .m.c.m. .mchcm. .mclcm. lhhhhhl",
           {"dune_hourglass":GOLD, "frost_hourglass":FROST.replace("6ddcff","f5c15d")})
    series(ref, ".......l ......ll ....llh. ...llh.. ..wlch.. .wllh... .lwGhm.. ..lhm...",
           {"star_fragment":SUN,"comet_shard":FROST})
    series(ref, "....l... ...wl... h..wlh.. .hlwlh.l .hllhlm. .lmGmh.. mhhlhlhm ...hh...",
           {"arcane_druse":DUSK,"void_crystal":DUSK.replace("a766d9","c281ff")})
    held("shadow_prism",ref, "...w... ..wll.. .wlmhl. lhmmkmh lhkmkmh lhkmGmh .hmkmm. ..hlm.. ...h...",DUSK)
    kite = {"main": "..lll.. .lwllh. llllhhh llllhhm lhlGhhm lhlmhhm .hlmhm. .hlmhm. ..hlm.. ...h...",
            "side": ".ll. lhlh lhlh lhmh lGmh lhmh lhmh .hmh .hh. ..h."}
    series("tower_shield",kite,{"iron_shield":STEEL,"glacial_shield":BLUE,
                              "obsidian_shield":ONYX,"legend_dawn_aegis":GOLD})
    buckler = {"main": "..lll.. .lwmhl. lwmhmhl lmhGhmh lhmhmhm .hhmhm. ..mmm..",
               "side": ".hl. lhlh lhmh lGmh lhmh .hmh ..h."}
    series("tower_shield",buckler,{"bronze_buckler":BRONZE, "dune_buckler":BRONZE, "scarab_buckler":OAK,
                                  "bark_shield":MOSS, "wooden_shield":OAK})

if __name__ == "__main__":
    weapons()
    offhand()
    import build_unique_models
    build_unique_models.main()

