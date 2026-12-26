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


def held(name, reference, model, colors, vertical=False):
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
            key = (side, angle, reverse)
            if key not in cache:
                art = rows.split()
                if reverse:
                    art = [line[::-1] for line in art]
                cache[key] = form(art, pal, angle)
            part, (gx, gy) = cache[key]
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

# O topo do gorro já acompanha a cabeça em todos os quadros.
def hats():
    brim = "....l...... ...lwh...w. ..lllmmmwl. .lhlhhmwl.. .hhhhmbb... .hmhhmma... llhhllllllh"
    hood = "....ll.... ..llhhmm.. .lhhhmmmh. .lhhhmmhm. hlhhhhhllm hhl....lhm hl......lm hl......lm hl......hm .hm....hm."
    turban = "...llh.... .lllwlhmm. llhlllhhlm llllwlllmm hhhbclhhhm hhmwbmmllm hl......lm hl......mm hl......mh hl......lm .m......h."
    horns = ".l............l. l......ll......l wl...llhlhm...lh lh..lhhhhmmh..hh .hhlhlllhhhmmhm. ..mhhlhhlmhmmm.. .....lllhmh..... .....m....m....."
    plume = "....bbccbb.... ...bbccbaaa... ..bcbaa...ab.. ..baahl....a.. ...alhlhl..... ...lhwhhm..... ..whhlhhmh.... ..lhhlhhhmm... ..mlhlhmmm.... ...hl....m...."
    crown = ".....w..... l....l....l ll.hlwlhl.l .hlhhbhhlh. .lwwbcbwwl. .mhhhlhhhm."
    groups = [
        (brim, {"hunter_hat":OAK.replace("985429","69c148"), "wanderer_hat":OAK.replace("985429","f8dac2"),
                "black_plume_hat":ONYX.replace("783447","dc9349")}),
        (hood, {"wolf_pelt_hood":STEEL,"yeti_fur_hood":STEEL.replace("808691","c3c9d5"),
                "ranger_hood":MOSS,"moss_hood":OAK.replace("ab7d45","89a44c").replace("805234","52742c"),
                "wool_lined_hood":BRONZE}),
        (turban, {"nomad_turban":STEEL.replace("8e6140","db973a").replace("edbe60","c62722"),
                  "silk_dune_turban":BRONZE.replace("a96732","faca83"),"sultan_turban":GOLD}),
        (horns, {"raider_horned_helm":BRONZE,"fortefrio_horned_helm":STEEL,"runic_horned_helm":BLUE,"ash_horned_helm":ONYX}),
        (plume, {"bronze_crest_helm":BRONZE.replace("4a3229 835530 bce5cf","77212a b52825 f84539"),
                 "centurion_helm":GOLD.replace("512828 764827 d12c31","821127 cc232a f03d2f")}),
        (crown, {"star_circlet":GOLD.replace("764827 d12c31","59257a ee96ff"),
                 "forgotten_pharaoh_crown":GOLD.replace("764827 d12c31","4a2164 a152c3"),
                 "crimson_tiara":GOLD.replace("764827 d12c31","90173d e74477")}),
    ]
    base = sheet("leather_cap")
    for model, variants in groups:
        for name, colors in variants.items():
            pal = dict(zip("kmhlwabc", ("#"+col for col in colors.split())))
            out = Image.new("RGBA", base.size)
            for x, y, row, frame in cells(base):
                left, top, right, _ = frame.getbbox()
                lines = model.split()
                if model in (hood, turban):
                    for line in range(5 if model == hood else 6, len(lines)):
                        if row == 0:
                            lines[line] = lines[line].replace("......", "hlmmmm").replace("....", "hmmm")
                        elif row in (1, 3):
                            lines[line] = "lhhm......"
                if model == plume and row == 3:
                    lines = [line[::-1] for line in lines]
                art, _ = rig.grid_image(lines, pal)
                if row == 1:
                    art = ImageOps.mirror(art)
                if row in (1,3) and model == horns:
                    art = art.resize((11,art.height), Image.Resampling.NEAREST)
                part = rig.outline(art)
                dst = Image.new("RGBA",frame.size)
                offset = 6 if model in (hood,horns) else 7 if model in (brim,turban,crown) else 9
                dst.alpha_composite(part, ((left+right-part.width)//2,top+4-offset))
                out.alpha_composite(dst, (x,y))
            out.save(CHARS / f"plb_{name}.png")


if __name__ == "__main__":
    weapons()
    offhand()
    hats()


def headwear():
    # O elmo de ferro fornece apenas a trajetória da cabeça, inclusive nos
    # quadros abaixados. As laterais têm recortes próprios para a face.
    helmets = {
        "raider_horned_helm": "23191a 503328 906047 c59167 ddd4ab 815638 a7b2b2",
        "fortefrio_horned_helm": "151523 354149 75848d afbbc3 f1fff8 98826b e5cc91",
        "runic_horned_helm": "121724 27364a 466383 7898b6 ffe6ae a17c45 d9b66e",
        "ash_horned_helm": "161522 2c2d39 454656 67788d c5d6ea 756858 c9b492",
    }
    hoods = {
        "wolf_pelt_hood": "1d1c26 41332a 706358 bbb6a8 f8ffff 99a6ae d8e0da",
        "wool_lined_hood": "271813 513727 865834 be9061 ffe9bd b9956a e4c99e",
        "ranger_hood": "0c1c11 132a19 224522 375b31 587046 163823 44693b",
        "moss_hood": "141b0e 253516 394720 647633 94a742 495421 738642",
        "yeti_fur_hood": "232332 535863 8c999e b7c3c2 ffffff a6b6c3 e3f2f8",
    }
    horns = ["k..............k", "kw....kkkk....wk", "kck..klwwhk..kck",
             ".kckklhlhhmkkck.", ".kacclhchhmccak.", "..kaahmchhmaak..",
             "...kmmmcmmmk....", "....klhchhmk....", "....km....mk....",
             "....kh....hk....", "....kk....kk...."]
    horn_side = ["..k.......", "..ck......", "..kwkkkk..", "..kclhlhk.",
                 "...kclmhmk", "..klckhmhk", "..kmamhhck", "..kmhmhlkk",
                 "..kmhhhk..", "..kmmmk...", "..kmmhk...","...kkk...."]
    hood = ["...kkkk...", "..khllhk..", ".khhwcclk.", ".khcawwck.", "khwc..acck",
            "khc....awk", "kmc....ack", "kha....cmk", ".kmc..amk.", ".khmcachk.",
            "khmkhammhk"]
    hood_side = ["...kkkk...", "..klhlhk..", ".klhhlclk.", ".khhhhlck.", "khmhhlcwck",
                 "kmhmhc....", "kmhmac....", ".kmhmc....", ".khmhc....", "kmhhmham..",
                 ".kkmlamk.."]
    ref = sheet("iron_helmet")
    for name, colors in {**helmets, **hoods}.items():
        pal = dict(zip("kmhlwac", ("#"+c for c in colors.split())))
        result = Image.new("RGBA", ref.size)
        for x, y, row, frame in cells(ref):
            if y >= 1024:
                result.alpha_composite(frame, (x, y))
                continue
            side = row in (1, 3)
            if name in helmets:
                shape = horn_side if side else horns
            else:
                shape = hood_side if side else hood
            piece = Image.new("RGBA", (len(shape[0]),len(shape)))
            for j, line in enumerate(shape):
                for i, key in enumerate(line):
                    if row == 0 and name in hoods and 3 <= j <= 9 and 2 <= i < 8:
                        piece.paste(pal["m" if j >= 8 else ("l" if i == 2 else "h")], (i,j,i+1,j+1))
                    elif key != ".":
                        piece.paste(pal[key], (i,j,i+1,j+1))
                    elif row == 0 and j >= 4 and abs(i-piece.width/2+.5) < 3:
                        piece.paste(pal["m" if j >= 8 else "h"], (i,j,i+1,j+1))
            if row == 1:
                piece = ImageOps.mirror(piece)
            left, top, right, _ = frame.getbbox()
            result.alpha_composite(piece, (x+(left+right-piece.width)//2, y+top-(1 if name in hoods else 2)))
        result.save(CHARS / f"plb_{name}.png")


if __name__ == "__main__":
    weapons()
    offhand()
    headwear()

