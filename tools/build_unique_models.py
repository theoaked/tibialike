"""Desenhos de equipamento para os ícones com formato próprio.

Execute depois dos geradores de variantes. Só escreve camadas plb, com o
mesmo layout de animação. As referências para os movimentos são imutáveis.
As sombras dos materiais usam k m h l w. As letras a b c são adornos.
"""
from functools import partial
import json

from PIL import Image, ImageDraw, ImageOps
import build_equipped_models as models
from build_rear_gear import build_backs, check_backs
from build_equipped_models import (CHARS, cells, sheet, rig, STEEL, BRONZE,
                                   GOLD, ONYX, MOSS, DUSK, SUN, FROST, OAK, BLUE)

ROOT = CHARS.parents[1]
ITEMS = json.loads((ROOT / "data/items.json").read_text(encoding="utf8"))
RED_GOLD = "2c1620 894023 c67b26 f5bd44 fff795 761429 c4252b ff543a"
HIDE = "201423 492a20 815136 ba7948 f1bb71 79634e d0af8d fff7da"
WINTER = "171527 4c5068 8492aa bfd7e6 fffbf6 332534 835d41 d38b49"
FIRE = "220e20 602020 c53c10 ff8317 fff578 3e1924 962119 ffbe31"
GROVE = "142021 254735 49793a 93c84f f9ff9e 69411e d68821 ffdd58"
ROYAL = "2b1528 8d4323 cf8030 f6c448 fff7ae 431451 9a3ca6 f4afff"


def sprite(lines, colors):
    pal = dict(zip("kmhlwabc", ["#" + s for s in colors.split()]))
    return rig.outline(rig.grid_image(lines.split(), pal)[0])


def save(name, image):
    if not name.endswith("_back"):
        anims = json.loads((CHARS / f"plb_{name}.json").read_text(encoding="utf8"))["layers"][0]["anims"]
        # Alguns atlas antigos pulam as quatro linhas de disparo.
        if image.height == 1088 and anims["hurt"][1] == 768:
            image.paste(image.crop((0,1024,576,1088)),(0,768))
            image = image.crop((0,0,576,832))
        assert image.height == anims["hurt"][1]+64, name
    image.save(CHARS / ("plb_" + name + ".png"))


def hat(name, colors, front, side, back, visor, shift=0):
    """'visor' é a altura da sobrancelha na grade, sem o contorno."""
    sides = sprite(side, colors)
    views = [sprite(back, colors), ImageOps.mirror(sides), sprite(front, colors), sides]
    ref = sheet("iron_helmet")
    result = Image.new("RGBA", ref.size)
    for x, y, row, frame in cells(ref):
        left, top, right, _ = frame.getbbox()
        art = views[row]
        cx = (left + right) // 2 + [0, -shift, 0, shift][row]
        anchor = top + 4
        if y >= 1024 and x >= 3*64:
            art = art.transpose(Image.Transpose.ROTATE_90)
            pos = (cx - visor, top + 3 - art.height//2)
        else:
            pos = (cx-art.width//2, anchor-visor-1)
        result.alpha_composite(art, (x+pos[0], y+pos[1]))
    save(name, result)


def helmets():
    # A crista romana passa do topo até a nuca. Faceira articulada e
    # viseira dourada deixam uma abertura escura na altura dos olhos.
    hat("centurion_helm", RED_GOLD,
        "...cbba... ..bccbba.. ..bcbaba.. ..abcbba.. ...hllh... ..hlwwlh.. .hllwwlhm. .lhhllhhm. hwwllllhlh .mkkllkkm. .hlmhhmhm. .mhl..lhm. ..hl..hm.. ..m....m..",
        "....bbccbb.... ..bbcccccbb... .bcbcbcbbaa... .cbababahhh... bbbahhhlllhl.. .baahllwwllh.. .bahllhhlwwlh. abaahhlllllhh. .aamhlwhlllhl. .a.mhmhkkkkl.. a..mhlhhllm... ...hhmhhlhl... ..mh..mhhll... ......mhhh....",
        "...cbba... ..bccbba.. ..bcbaba.. .acbbbaa.. .bcbabam.. .bcbabahl. .bbabahhm. .abbbahlm. .habahhhm. .wlmmhlwm. .mmhhmhmh. hlllllhhlh mhmmhhmmhm .hlhhhhhm.",
        8, -2)
    hat("bronze_crest_helm", "321a22 783b28 ab6335 e3a057 ffe9b5 6b1922 ac2522 e7432c",
        "...ba... ..bcca.. ..bcba.. ...hh... ..lhhl.. .lwllhh. .llhhhm. hllwllhm m..hl..m h..hh..h hm....hm h.....hm",
        "...cbbaa.. ..bccbba.. .bbcbaa... .bahhlh... baalwllh.. .ahllwhhm. .amllhlhh. .amhlwlll. ..mhm..... ..hhh..h.. .hh.hlm... ....mh....",
        "...ba... ..bcca.. ..bcba.. ..bbba.. ..haba.. .lhabam. .lhhbam. .hlhmah. .wmhhmw. .hmmmhm. lllhhhhl .mmhhmm.",7,-1)
    hat("legend_winter_warden", "0d1631 20375b 447aa9 88c4ea e6ffff 316c9b 4a9ae4 88fbff",
        "....ww.... ...lwwh... ..lhlclh.. .lwhlbhhm. .llhlblhh. whllllllhl mhh.ll.hhm .lh.ll.hm. .hm....mh. .hm....mh. .l......h.",
        "....ww.... ...lwhl... ..lhlwhl.. .lwhllhlh. .llhhlclh. whlllllhhl mhlm....hl .lhh....h. .hmml..... .hml...... .l........",
        "....ww.... ...lwwh... ..lwhhlh.. .lwhhhlhm. .llhhhlhm. lhhlhhhlhm mhccllcbhm .mmhbbmmm. .lhmhhmhl. .mllhhllm. ..mllllm..",5)

    # Os quatro pares de chifres têm contornos e encaixes diferentes.
    cold = "1a1a26 353744 606270 a3b2c1 edf9ff 805634 d8ac69 ffe8ab"
    dark = "100f19 2c2b38 544963 988486 edc99e 753338 c84023 ff9627"
    def horns(name, colors, pair, profile, ridge, face, cheek):
        # Os espaços vazios no centro dos chifres recebem a calota.
        mid = len(pair.split())-1
        for side in [False, True]:
            lines = (profile if side else pair).split()
            width = len(lines[0])
            body = ("..lhhh.. .llhlhm. hlhlhlhm mhllllhl hhl..... hhmm.... mhhmh... .mh....."
                    if side else "..lhhl.. .lhllhm. hlhllhhm mllllllm hm....mh lh....hh hm....mh .m....m.")
            if not side:
                body = body.replace("mllllllm", ridge).replace("lh....hh",face)
            else:
                body = body.replace("mhhmh...",cheek)
            def layer(rear=False):
                rows = lines[:] + ["."*width]*5
                for j,line in enumerate(body.split()):
                    if rear:
                        line = ["..lhhm..", ".lhhlhm.", "bhhhlhhb", "mhhmmhhm",
                                "lhmlhhmh", "mmlhhmmm", "hmmllmmh", "mhllllhm"][j]
                        if name == "ash_horned_helm" and j in (4, 5):
                            line = ["hhmbamhh", "mmmabmmm"][j-4]
                        elif name == "runic_horned_helm" and j == 6:
                            line = "blmbbmlb"
                    i = mid-2+j
                    pad = (width-len(line))//2
                    rows[i] = rows[i][:pad] + line + rows[i][pad+len(line):]
                return " ".join(rows)
            if side:
                east = layer()
            else:
                south, north = layer(), layer(True)
        hat(name, colors, south, east, north, mid+1)
    horns("raider_horned_helm", "21151b 523530 926340 d59654 ffe59d 95704a d7b87c fff3b0",
          "c..............b cb............bb bc............ba .cb..........ba. .bca........ba.. ..aba......ba...",
          "c........... bc.......... .cb......... .acb........ ..aba....... ...bb.......",
          "allwwlla","lb....bh","hhmlla..")
    horns("fortefrio_horned_helm", cold,
          "................ c..............b cb............cb .bc..........cb. ..bba......abb..",
          "............ c........... cb.......... .bc......... ..bba.......",
          "mllwwllm","lhm..mhh","mhhhlm..")
    horns("runic_horned_helm", cold.replace("606270","36577a"),
          "..c..........c.. .bc..........cb. .cb..........bc. .cb..........bc. .bc..........cb. ..cb........cb.. ...aa......aa...",
          "...c........ ..bc........ ..cb........ ..cb........ ..bc........ ...cb....... ....aa......",
          "blbccblb","bm.bb.mb","bhmbl...")
    horns("ash_horned_helm", dark,
          ".l............h. ..hl........lh.. ..lm........mh.. .lh..........hl. .hm..........mh. .mha........ahm.",
          "..l......... ...hl....... ...lm....... ..lh........ ..hm........ ..mha.......",
          "mhbccbhm","lm.aa.ml","mhbha...")


def headwear():
    # As abas e a posição das penas acompanham a cabeça ao virar.
    hat("hunter_hat", "281921 51301a 885132 c1854c ebac69 214521 53ab2c c4fb43",
        "...........c. ....llll..cb. ...lhhhhmab.. ..lhhhhmba... ..maaaaba.... .lllhhhmmmh.. llhllllhhhlhh",
        "c............ .bc.llll..... ..bblhhhm.... ...bahhhm.... ..maaaaam.... .mhlhhhmmmh.. .llllhhllllll",
        ".c........... .bc..lhhh.... ..balhlhhm... ...ahhhmhm... ....ambaaam.. ..hhmmammhh.. hhllllhhhhhmh",6)
    hat("wanderer_hat", HIDE,
        "...........c.. ..........cc.. ....l....cbc.. ...lhhhmcca... ..hlhhhbbam... ..mmmaabmmm... ..mmwkhmmmm... llhhlhhhlhhhhl",
        "..c........... ..cc.......... ...bc...l..... ...abcchhmm... ...mabbhlhh... ...mmaaabmm... ..hmmhmkwmmm.. .hlllhhhhhlhhl",
        "..c........... ..cc.......... ..cbc.....h... ...accllhhm... ...mablhhhmh.. ...mmhmammhm.. ..hmmamhammm.. hhlllhhhhhhhhm",7)
    hat("black_plume_hat", "131320 272338 434058 7b7383 cdb39a 873423 e66b20 ffd363",
        "..........bbcc. ....lhhm.baa.bb ...lhhhmac..... ...llhhabm..... ..hmaabbbmm.... lhhlllllhhhmhll .mhmmmmmmmmmhh.",
        ".ccbb.......... bb.aab.mhhl.... ...ccbamhlhh... ....babmhhlh... ....mmbaaamh... .lhhmmllllhhmll ..mhmmmmmmmhhh.",
        ".ccbb.......... bb.aab.lhhh.... .....calhhhm... .....bbhhhmm... ....maabmammm.. llhhlhhaabhhhhm .hmmmmmaammmmh.",5)
    hat("legend_druid_crown", GROVE,
        "........lh.. .......lwlm. ......llmhhl ......lh.... .....lwlh... ....lllhh... ...llwhhl... ...lhcllhh.. ..hhlhhhhm.. ..habccbah.. lhwllllhhhlh",
        "....lh...... ...llwh..... ..llmhl..... ..h..ll..... .....hhl.... .....lhhl... ....lhhwl... ....llhhlh.. ...llbhhhh.. ..habccbah.. lhlhhllllhhl",
        "..hl........ .mlwl....... lhhmll...... ....hl...... ...lhhl..... ...hlhhm.... ...lhhlhm... ..hhlhhhl... ..maahhaam.. ..hhlbbhhm.. hlhhmaahlhlh",10)

    # Capuzes e gorros com forros, pontas ou pelagem desenhados pixel a pixel.
    # Dobras, costuras da nuca e caudas dos turbantes na vista norte.
    hat("wolf_pelt_hood",HIDE,
         "..b......a.. ..abcbbcca.. ..bccwwccb.. .hbcbaabbca. .bcb....bca. .cb......bb. .ba......bb. .bc......cb. ..ca....bc.. .hlbcaacbah. hhmhbcbbmhmm",
         "...a....b... ..abhhbcca.. ..hmmhbbcc.. .lhhhbbcbbc. .lhhbbbc.... .hmhhbc..... .mhhmbb..... .mhmmcb..... .mmmhbc..... .hmmhbccba.. mhhmmmahbbba",
         "..b......a.. ..abcbbcca.. ..bccbcbbb.. .abcbcbbcba. .bcbbabbbaa. .bbcabahbaa. .abbbabhaah. .hbahabahhm. ..ahbhaahm.. .hhbahbhham. hhmhahamhmmm",4)
    hat("ranger_hood", "12171b 182f20 285332 498644 8cc951 6c5534 ab8649 ffc957",
         "....ll.... ...lllh... ..llhhhm.. .llhmmhhm. .lh....hm. hh......hm hm......mm hm......mm .h......m. .mhh..hhm. ..mhbbhm..",
         "....ll.... ...lllh... ..llhhhm.. .llhhhhhm. .lhhhmm... .lhhmm.... .lhhm..... .hhmmm.... .mhmmm.... .mmhhhm... ..mhhbhm..",
         "....ll.... ...llhh... ..llhhhm.. .llhlhhhm. .lhhlhhhm. hhhhlhhmmm hhhhmhhmmm hmhmmmhmkm .mhmmhmkm. .hmmmmhhm. ..mhhmmm..",4)
    hat("moss_hood", "191e10 343923 606526 8a9b35 d8ef67 414d18 a5bc48 b8df43",
         ".....lh..... ...hblhlh... ..blhlbhhm.. .bhlhhmlhmh. .hhla..amlh. .bhm....mhm. lh........ha .hm......ab. .mh......hm. .hbhh..mhbh. lhllhhhlhhlh .h.m..h..h..",
         "....lh...... ..blhlh..... ..hhlhhblm.. .llhmlhhhlh. .hmhhmhhhlm. .bhhhhm..... .mhmhma..... hhmhmhm..... .hbhhmh..... .hhlhhhb.... hhhlhmhbhh.. .h.h..m..h..",
         ".....lh..... ...hblhlh... ..blhlbhhm.. .bhlhhmlhmh. .hllhhmhhbh. .bhhlhhmhmh. lhhhmhlhhhma .hbhhmhmmab. .mhhbhmhhhm. .hmbhhmhmbh. lhhmmbmhhlhm .h.m..h..m..",4)
    hat("yeti_fur_hood", WINTER,
         "....wlwl.... ..wlwlwlwh.. .wlwwwlllhw. .lwlhlhhllh. wllh....hlwl llh......hll wh........lh lh........hl .wh......ll. .hwl....lhm. ..llhhhlhl.. .llwllhhhlh.",
         "....wlwl.... ..wlwlwlwh.. .wlwwwlllhw. .lwlhlhlllh. wllwllhhhlwl llhlllh..... whllhl...... lhlhlhh..... .whlhlh..... .hwlhlhl.... ..llhmhlhl.. .llwllhhhlh.",
         "....wlwl.... ..wlwlwlwh.. .lwwllwllhw. .lwlllhwllh. wllwlhlhlhwl lhlhlllhllhh whllhlhlhllh lhhlhlhlhhlm .lhhlhlhlhm. .hlhhhlhhmh. ..lhlhhhmm.. .llhlhlhhlh.",4)
    hat("wool_lined_hood", HIDE,
         "....ccb..... ...ccbcbb... ..bcchhlcb.. .bccbmmmbcb. .bcb....bca. hbc......bc. hbc......bc. .bc......ba. .hbc....aba. .hccbbabbch. hcclbaccbbah",
         "....ccb..... ...ccbcbb... ..bclhlccb.. .bcllhhhbcb. .bllhhmhbca. hbllhmbb.... hblhhmba.... .bhhhmbb.... .hhmhmbc.... .hbhhmbccb.. hcclbaccbbah",
         "....ccb..... ...cbhlbb... ..cbllhhbb.. .cbllhlhhba. .blhhhlhhha. hblhhmhhmhba hbhhmhhhmhba .bhmhhhmmba. .hbmmhmmabh. .hbbaamabbh. hcbhbcbbabam",4)
    hat("nomad_turban", "171525 58515a 978e85 dcd7c5 fffbea 925526 e0a349 db2221",
         "....lllh.... ..llwlhllh.. .lwwhhllhhm. llhhlbbhllhh hlwlbcbhllhm hhllhbllllhm .lh......hm. .mh......hm. .hm......lh. .hhl....llm. .mlhllllhm.. ..hlllhhm...",
         "....lllh.... ..llwlhllh.. .lwwhhllhhm. llhhlhllbbhh hlwllhlhbcbm hhllmhlllbhl .lhhhm...... .mhhmh...... .hhlmhh..... .mhhllhh.... .mlhllllhm.. ..hlllhhm...",
         "....lllh.... ..llwlhlhh.. .lwhhllhhhm. lhlllhhhllhm hhhhllllhhmm llhlhhhmhhhl .hllhhlmlhm. .mhhmlllhhm. .lhlmmllhhm. .hhlhmmlhhm. .mlhhlmhhm.. ..hlmllmm...",5)
    hat("silk_dune_turban", "3d2331 94633d c89357 facd86 fff2c7 b84720 db9324 c92526",
         "...llllh.... ..llwlhlwh.. .wlhlbhhllh. lllhhcbllhlh hhlhlbhllhhm .hl......hm. .lh......hl. .lh......hl. .hl......hm. .lh......hm. .lh......lh. .m........h.",
         "...llllh.... ..llwlhlwh.. .wlhlbhhllh. lllhhblllclh hhlhlhlhlbhm .hllm....... .lhhm....... .lhh........ .hlh........ .lhh........ .lh......... .m..........",
         "...llllh.... ..llwlhlhh.. .wllhhlhlhm. llhhlllhlhhm hhlllhlhhmmm .hmhhmllhhm. .lllhmhhllh. .lhlhhlhhhm. .hlhhlmhhhm. .lhhlhmhhmh. .lhhlhmhhlm. .h.mhhhm..m.",4)
    hat("sultan_turban", ROYAL,
         "....ahba.... ...lhlblh... ..lwllhalh.. .lhllhblhlh. lllhlbcbllhh mhllhlblhllm .hm......lm. .mh......lh. .ahl....hhm. .hlhlllllhm. hllhlhhhlhlh .hmllhlhlhm.",
         "....ahba.... ...lhlblh... ..lwllhalh.. .lhllhlhlbh. lllhlhllbcbh mhllhlhllblm .hmhh....... .mhhm....... .ahlhh...... .hlhlllllhm. hllhlhhhlhlh .hmllhlhlhm.",
         "....ahba.... ...lhhblh... ..lwllhhlh.. .lhhhlllhhm. lllhlhhllhhm mhllhlhhllhm .hmmabbammh. .mhlaabahlm. .ahlhabmhhm. .hlhmabahlm. hllhlamalhlh .hmmhaahmhm.",5)

    hat("crimson_tiara", ROYAL,
        "l........h lh..ba..hl .hlbcbblh. ...hlhm...", ".......h.. .......bl. hlhllllcbh .......h..",
        "l........h hh......hm .lhhmmhhl. ...mbbm... ....aa....",3)
    hat("forgotten_pharaoh_crown",ROYAL,
        ".....ll..... ..l..hh..l.. h.lh.ww.hl.h llhhlbbhlhhl .hllabballh. .llllcblhlh. ...mhhlhm...",
        ".....ll..... ..l..hh..l.. h.lh.ww.hl.h llhhlhlhlhhl .hllhlhlabm. .lllhlllhcl. ...mhhlhh...",
        "..l......h.. ..hm....mh.. h.hhlhllhm.h lhhlaaaahlhm .hmlabbaamh. .llhaaaahlh. ...maabam... ....abma.... ....a..a....",5)
    hat("star_circlet",ROYAL,
        "..l...w...h.. .ll.h.l.l.hl. lhhlhlwlhlhhl .lhllbcblhlh. ...hlblblh...",
        "..l...w...h.. .ll.h.l.l.hl. lhhlhlwlhlhhl .lhllhlhlbch. ...hlhlhlb...",
        "..l.......h.. .lh.h...h.hm. lhhlhhmhhhlhm .mhlhmlmhlhm. ...mlh.hlm...",4)


def weapons():
    sword = "iron_sword"
    axe = "bearded_axe"
    held = partial(models.held, fit=True)
    # As cimitarras conservam a inversão da curva nas três vistas do rig.
    held("dune_scimitar", sword,
         ".......w ......wl .....wlh .....lh. ....wlm. ....lh.. ...wlh.. ...lhm.. ...lh... ..wlm... ..lh.... w.h..l.. .lbhl... ..G..... ..a..... ..b..... ..h.....", STEEL.replace("593b2a 8e6140","724521 d99840"))
    held("caliph_scimitar", sword,
         ".......w. ......wl. .....wlh. ....wlhl. ...wllmh. ...whlhm. ...wlhm.. ..wlhlh.. ..whlh... ..wlhm... ..lhm.... h.lh..w.. .bcbbl... ..G...... ..a...... ..b...... .lh......", "181c31 474058 9297a0 cad6db fffce2 72371b d39940 ffed96")
    held("obsidian_scimitar", sword,
         "......l. .....hlh .....hlm ....lhhm ....hhm. ...lhmm. ...lhhm. ...hmm.. ..hhmm.. ..hmm... ..hm.... a.h..a.. .mchm... ..G..... ..a..... ..m.....",ONYX)
    held("legend_sunscorch",sword,
         ".......w. ......wc. .....wcl. .....clh. ....wchh. ...wclhm. ...wclhm. ..wclhh.. ..wlhhm.. ..wlhm... ..wlh.... l.ll..h.. hllwllh.. .hcbhm... ..G...... ..a...... .hcl..... ..h......", FIRE)
    held("legend_thornfang",sword,
         "....w.... ...lwh... ...wlh... ..lwlhh.. ...wlh... ..lwlhh.. ...wlh... ...wlh... ..lwlhh.. ...wlh... l..wlh..l .hbclcbh. ..mblbm.. ....G.... ....a.... ....b.... ...lch... ....m....", GROVE)
    held("legend_starfall",sword,
         ".....c..... ....cwh.... ...llclh... ...lhbhm... ...lhchm... ...lhblm... ...lhbhm... ...lhchm... ...lhbhm... ...lhbhm... ...lhchm... ...lhbhm... h..lhbhm..h hl.hlclh.lh .llhlwlhll. ...mhlhm... .....G..... .....a..... .....a..... ....hlh.... ....mcm....", FIRE)
    # Montantes compartilham o mesmo ícone delgado, com metais locais.
    for name, colors in [("knight_longsword", STEEL),("baron_longsword", RED_GOLD),
                         ("howling_longsword", FROST),("runic_greatsword", BLUE)]:
        held(name,sword,
             "....w.... ...wl.... ...wlh... ...wlh... ...lhh... ...lhm... ...lhm... ...lhm... ...lhm... ...lhm... ...lhm... ...lhm... l..lhm..l hllwlhlhh ...mlm... ....G.... ....a.... ....b.... ....a.... ....h....",colors)
    held("legend_frostbite",axe,
         "...wl.....lw... ..wlh..w..hlw.. .wlhm.lch.mhlw. wlhlhhlwhhhlhlw wlhmmhhchhmmhlw lhh..blhlb..hhl lh...hhlhh...hl h.....bcb.....h .......b....... .......a....... .......b....... .......a....... .......a....... .......b....... .......a....... .......G....... .......a....... .......a....... .......c.......",FROST)
    head = "...w...c...l. ..cwhllwlhlhc .hhlcbchbclhm lhlhbhwhhblhm .hlhchhlhclh. ..cblllhhl.c. .w....b...c.."
    for name,colors in [("thunder_hammer",GOLD.replace("d12c31","84faff")),
                        ("pharaoh_hammer",BRONZE),("star_hammer",DUSK)]:
        held(name,axe,head+" ......a...... ......a...... ......b...... ......a...... ......a...... ......b...... ......a...... ......G...... ......a...... ......a...... .....blh.....",colors)
    def shaft(n, tail):
        return " ".join("."*n+s+"."*n for s in tail+"Gaaaaaabh")
    held("swamp_trident",axe,
         "....w.... ....l.... .l..h..h. lh..h..hl lh..h..hl h...h...h hh..h..hh .lhhlhhm. ..hmhhm.. ....b.... "+shaft(4,"aabaa"),GROVE, True)
    held("glacial_trident",axe,
         ".....w..... ....lwl.... w....l....w l..w.l.w..l hl..wlw..lh .h...l...h. .lh..l..lh. ..hllwllh.. ...hlclh... ..b.hlh.b.. .....l..... "+shaft(5,"bbab"),FROST,True)
    # Olhos, cristais e ossos nos cajados lendários.
    held("legend_stormcaller",axe,
         "...w... ..wl... .wclh.. .wclhh. h.wlh.h hlcllhm .hlbhm. ..hlh.. ...c... "+shaft(3,"abbcba"),"191537 272665 475ae6 87a6ff f1fdff 462162 615afa 8cebff",True)
    held("legend_glacial_heart",axe,
         "..wllw.. .wwlllh. wlhlhlhl wlkmhkmh .llhllh. ..hkhh.. ..hlcl.. ...lh... ..lh.... ...h.... ...bh... ...ah... ...b.... ...a.... ...b.... ...G.... ...a.... ...ab... ....b... ....h... ...h.... ...l....",FROST,True)
    held("legend_void_eye",axe,
         ".......w. ..l...wc. ..hlhlc.. h.lwlhl.. hlbwcblh. .hlhlhl.. ..hhlhm.. ...bcb... ....h.... "+shaft(4,"cbaabb"),"1c112a 3d185b 7931ae bc78e5 fff3ff 6d3292 9756bf f39cff",True)


def bows():
    # Os entalhes seguem a inclinação dos dois braços de cada arco, inclusive
    # durante a puxada. A corda animada e a empunhadura ficam no lugar.
    for name, base, colors in [("legend_elderwood_bow","elven_bow",GROVE),
                               ("legend_dune_viper_bow","hunter_longbow","21161e 443516 8b6e19 e1a733 ffe385 467123 89b02b c7ff54")]:
        wood = base == "elven_bow"
        pal = dict(zip("kmhlwabc", ["#"+v for v in colors.split()]))
        src = rig.WEAPONS[base]["pal"]
        for suffix in ["","_back"]:
            atlas = sheet(base+suffix)
            result = Image.new("RGBA", atlas.size)
            for x,y,row,frame in cells(atlas):
                pixels = frame.load()
                part = Image.new("RGBA",frame.size)
                d = ImageDraw.Draw(part)
                grip = []
                string = []
                x0,y0,x1,y1 = frame.getbbox()
                for j in range(y0,y1):
                    for i in range(x0,x1):
                        c = pixels[i,j]
                        if c == rig._hex(src["s"]):
                            string.append((i,j))
                        elif c == rig._hex(src["G"]):
                            grip.append((i,j))
                        elif c[3] and c != rig._hex(rig.OUTLINE):
                            d.point((i,j),pal["h"])
                assert grip and string
                gx,gy = (sum(k)/len(k) for k in zip(*grip))
                for end in (string[0],string[-1]):
                    ex,ey=end
                    dx,dy=ex-gx,ey-gy
                    length=max(1,(dx*dx+dy*dy)**.5)
                    sign=1 if (gy-ey)*(1 if row in [0,1] else -1)>0 else -1
                    def point(t, offset=0):
                        return round(gx+dx*t-sign*dy*offset/length),round(gy+dy*t+sign*dx*offset/length)
                    if wood:
                        d.line([point(.12),point(.42,1),point(.82),end],pal["l"],2)
                        for t in [.35,.72]:
                            d.line([point(t),point(t+.21,2)],pal["l"],2)
                            d.point(point(t+.18,2),pal["w"])
                        d.point(point(.45),pal["c"])
                    else:
                        d.line([point(.1),point(.55,1),point(.9),end],pal["l"],2)
                        d.line([point(.2),point(.58,2),point(.84,2)],pal["b"],2)
                        d.point(point(.64,2),pal["w"])
                        d.point(point(.8,2),"#ff6132")
                    d.point(end,pal["w"])
                d.point(grip,pal["a"])
                part=rig.outline(part)
                ImageDraw.Draw(part).point(string,rig._hex(src["s"]))
                result.alpha_composite(part,(x,y))
            save(name+suffix,result)


def guards():
    # Quatro escudos heráldicos e três broquéis. A crista vista de perfil
    # indica a espessura do aro e o relevo do broquel.
    def shield(name, colors, face, edge):
        models.held(name, "tower_shield", dict(main=face,side=edge),colors)
    shield("bronze_buckler",BRONZE,
           "...hh... .llhlhh. lhwwlhhm llhwlmhm lhlGhhhm lhhmhmhm .hhmhmh. ...mm...",
           "l. hl hl hG hl hh h.")
    shield("dune_buckler",HIDE,
           "..lhlhl.. .hlmbmhb. lmlhhhlmm hhhlllhhl lblhGhhbl hhhmhhhmh lmlhhhlmm .bhmmmlb. ..hblbh..",
           "h.. hl. hlh hhl hlG hhh hhm ll. h..")
    shield("scarab_buckler", "29181b 694535 ab7455 f2c18b ffe6bd 77382b c26636 eeae64",
           "...lllll... .hhlbmbllh. .hlhbhbhlm. lllmblbmlhl llhbbwcbbhm hmmmwGcmmlh hllcchccblm .lhmbbbmhl. .hlhlmlhlm. ...hhlhh...",
           ".h.. hl.. hhh. hlm. hlch hlGb hlah hhh. hl.. .h..")
    wood_cross = "29191e 644230 976543 b88b60 e8b880 7e221d be3623 df552e"
    ivory = "301825 945e47 b79d84 dfc8a4 fff1c9 9f2221 d04631 f6755b"
    shield("oak_kite_shield",wood_cross,
           "...lwh... lhhlblhhl lhmhbhmhm hhhhhhhhm hbbbbbbbm hhmhGhmhm .hhhbhlm. .hmhbhmm. ..hhbhm.. ...lbh... ....h....",
           "..h. .hl. .lh. .hl. .hbb .lhG .lh. .lh. .hh. ..h. ..m.")
    shield("militia_kite_shield",ivory,
           ".llhcchll. lwwlbbllhl hlhlbblhlm llbcbbcbbl hbbbcGbbbh hlhlbblhlm .lwlbbllm. .hhlbblhm. ..hhbbhm.. ...hbbm... ....hh....",
           ".lh. hlh. hllh hllh hlbG hlbh hlhh .lh. .hh. .lm. .h..")
    shield("altar_kite_shield",RED_GOLD,
           ".....w..... .llhlblhll. lwwllcllwwl lhlllclllhl lllbbcbbllh hbbbcGcbbbh hlllbcblllh .hlwlclwlh. .hlhlclhmh. ..hlhcllh.. ...lhblh... ....hlh.... .....h.....",
           "..w.. .lh.. .llh. .lhh. .lhb. .lhcb .llGb .lhh. .lhh. ..lh. ..lh. ..hl. ..h..")
    shield("frostsilver_kite","191c31 3f5068 798799 b7cdd9 f2f8ff 8a544b b56b5f ee9c7f",
           "....lwl.... .lhlhbhmhl. wllhlblhhhl lhwwhbhhlhm lhlbbcbbhlm hhbbbGbbbmh .hlhlbhmlm. .lhwlbhlmh. ..lhhbhmm.. ...lhbhh... ....hbm.... .....m.....",
           ".w.. .lh. lwhh lhhm llbh hlGb hllh hlhm .lh. .lm. .h.. .m..")
    shield("legend_dawn_aegis", GOLD,
           "lwhllllllwhl llwwwwwlllhm lwhlhhllhlhm lwlllhhhllhm lhlhhllhhllm hlhlhlGhhhlm .lhlhllhllm. .lhhhlhhllm. ..llhlhllm.. ...llhhlm... ....lllm.... .....lh.....",
           "llh. lwhh lllm llhm lhhl hlGh hlhh llhm .lh. .lh. .hl. ..h.")

    def focus(name, colors, face):
        models.held(name, "frost_orb", face, colors)
    focus("redfang_totem","231627 682e24 b85e2a e6b056 fff1bb 395780 6394b9 ec3b24",
          "......c...... ...b.chc.b... .c.b.hlh.b.c. .bba.wlw.abb. ..aalllllaa.. wblahhhhhalbw .c.hmkGkmh.c. ..a.hmllh.a.. .bb.hlhlh.bb. .c..amkka..c. ...a.lhl.a... .....mhm.....")
    focus("frost_hourglass","251526 905327 c68c32 f2c659 fff5c3 4781be 9ed8ff 4487ff",
          "...lwl... hlllllllh l.abbba.l l.accca.l l..aca..l .l..G..l. l...b...l l..aba..l l.abcca.l l.abbba.l hlllllllh ...hlh...")
    focus("void_crystal", DUSK,
          ".........l .h.....hlw .h...llwh. ..h.hllh.. ...hlllm.. ...hlGmh.h .hhhlhmh.. ..hlh..hh. .hhm.h.... hh....h...")
    focus("comet_shard",FROST,
          ".........w. ....l...hl. .......lh.. ......lhl.. ..h..hlw..l ....llh.... ..llGlh.... .lwllh..l.. hlwwl...... .llh.......")
    focus("ember_stone",FIRE,
          "..hmhlh.. .hmmclhm. hhhhclmml hlclhhlmm hhmhGchmh mhchmhlcl .clmmmhc. .hmhmhlm. ...hhm...")
    for name, colors in [("necro_tome","101320 252032 433652 7c6f84 bff1c7 377477 62cbbc f7e595"),
                         ("storm_tome",BLUE)]:
        focus(name,colors,
              ".lhhhhhh. hlmmmmmhl hmaabbamh hmabwwbmh hmbwkkwmh hmabGwbmh hmmbaabmh hmmmmmmmh hmllllllm hwwwwwwlm .hmmmmmhm")


def torso():
    # A ombreira do casaco de couro marca o pescoço durante a passada.
    # Use essa referência também nas ações em que um braço fica erguido.
    ref = sheet("leather_armor")
    pieces = {
        "bear_hide_coat": ("leather_armor", HIDE, "cbbc....bbcc .cbca..bcba. ..aba..baa.. ...abbbb...."),
        "north_hunter_cloak": ("leather_armor","110f18 201b24 34282a 524039 895e42 574332 896e55 ccab87",
                               ".bcbba....abbcb. bcbbcba..abbabc bbaabbb..bbabaa .ba.aab..ba.ab. .a...a....a..a."),
        "ash_wanderer_coat": ("leather_armor","141621 23212a 414044 655f5d 98958d 523c34 967556 b3a68d",
                             "lhm....hlm .llhm.hlm. ..hlhlhh.. ...llh...."),
        "yeti_fur_coat": ("leather_armor",WINTER,
                          "..wl......lw.. wllwl....wlwlw lwwllw..lwwlwl .ll.wllllh.ll. .l...lhhl...l."),
        "legend_crater_heart": ("obsidian_plate", FIRE, "h........h hl..h...ll .hlhl..lh. ..hlhllh.. ...lwlh... ..mmclhm.. ..hl..hm.. .hm....h.."),
        "legend_sandking_robe": ("shadow_robe",RED_GOLD, "ll......hl hll....hlh .hlh..hlh. ..hlwwlh.. ...hbhh... ....lh...."),
        "legend_windrunner_mail": ("ranger_mail",FROST,"llh......hll .hlhl..lhlh. ..hlwwwwlh.. ...hcllch... ..llh..hll.."),
    }
    for name,(base,colors,collar) in pieces.items():
        pal = dict(zip("kmhlwabc",["#"+s for s in colors.split()]))
        # Não recolorir a própria saída; o recorte original fornece os
        # movimentos dos cotovelos e a abertura para a mão de perfil.
        source = sheet(name)
        shape = sheet(base)
        source.putalpha(shape.getchannel("A"))
        result = Image.new("RGBA",shape.size)
        for x,y,row,body in cells(ref):
            if shape.height == 832:
                if 768 <= y < 1024:
                    continue
                if y == 1024:
                    result.alpha_composite(source.crop((x,768,x+64,832)),(x,768))
                    continue
            frame = source.crop((x,y,x+64,y+64))
            left,top,right,bottom = body.getbbox()
            center = (left+right)//2
            side = row in (1,3)
            if row == 1:
                frame = ImageOps.mirror(frame)
                center = 64-center
            if y >= 1024 and x >= 128:
                result.alpha_composite(frame,(x,y))
                continue
            draw = ImageDraw.Draw(frame)
            if base=="leather_armor":
                width = 4 if side else 6
                long = name in ("north_hunter_cloak","ash_wanderer_coat")
                tail = bottom + (3 if long else 1)
                # Barras dos casacos, forradas em pele ou rematadas em couro.
                trim = "l" if name=="yeti_fur_coat" else ("c" if name=="bear_hide_coat" else "h")
                for sign in [-1,1]:
                    if side and sign>0:
                        continue
                    start = center+sign
                    edge = center+sign*width
                    draw.polygon([(start,bottom-4),(edge-sign,bottom-4),(edge,tail-1),(start+sign,tail)],
                                 fill=pal["m"],outline=pal["k"])
                    draw.line((start+sign,tail-1,edge-sign,tail-2),pal[trim])
                if side:
                    draw.line((center-3,top+3,center-width,tail-2),pal["m"],2)
                elif row==2:
                    draw.line((center-1,top+4,center-1,bottom-4),pal["k"])
                    draw.line((center,top+4,center,bottom-4),pal[trim])
                    if name=="bear_hide_coat":
                        draw.line((center+3,top+2,center-3,top+9),pal["a"],2)
                        draw.point((center,top+5),pal["w"])
            elif base=="obsidian_plate":
                if side:
                    draw.polygon([(center-4,top-3),(center+2,top),(center+2,top+4),(center-3,top+4)],pal["a"],pal["k"])
                else:
                    for sign in [-1,1]:
                        edge = center+sign*9
                        draw.polygon([(edge,top-5),(edge-sign*6,top),(edge-sign,top+3)],pal["m"],pal["k"])
                        draw.line((edge-sign,top-3,edge-sign*3,top),pal["l"])
            elif base=="shadow_robe":
                # Estola bordada até a bainha da túnica.
                for sign in ([1] if side else [-1,1]):
                    point = center+sign*2
                    draw.line((point,top+3,point+sign*2,bottom+5),pal["a"],2)
                    draw.line((point,top+4,point+sign*2,bottom+5),pal["l"])
                    for j in range(3):
                        draw.point((point+sign*j,top+7+j*4),pal["w"])
                if row == 0:  # A frente da estola fica aberta entre os pés.
                    draw.line((center-5,bottom+6,center+4,bottom+6),pal["h"])
            elif base=="ranger_mail":
                for sign in ([-1] if side else [-1,1]):
                    for j in range(3):
                        edge = center+sign*(8-j)
                        draw.line((edge,top-1+2*j,center+sign*2,top+2+2*j),pal["h"],2)
                        draw.point((edge,top-1+2*j),pal["l"])
                if not side:
                    for j in (6,9,12):
                        draw.line([(center-3,top+j),(center,top+j+1),(center+3,top+j)],pal["h"])
            art = sprite(collar,colors)
            if side:
                art = art.resize((max(6,art.width*2//3),art.height), Image.Resampling.NEAREST)
            frame.alpha_composite(art, (center-art.width//2,top-2))
            if row == 1:
                frame = ImageOps.mirror(frame)
            result.alpha_composite(frame,(x,y))
        save(name,result)


def icon_shape(name):
    with Image.open(ROOT / f"assets/sprites/items/{name}.png") as im:
        return im.convert("RGBA").getchannel("A").tobytes()


def append_trim(name, base, design):
    # Use o recorte de referência para localizar os membros mesmo quando
    # há sobreposição. As cores adicionais vêm do próprio ícone do item.
    with Image.open(ROOT / f"assets/sprites/items/{name}.png") as im:
        colors = sorted([rgb for n,rgb in im.convert("RGBA").getcolors(1024) if rgb[3] and n>=2],
                        key=lambda rgb: rgb[0]*.3+rgb[1]*.6+rgb[2]*.1)
    dark, mid, light, shine = [colors[int((len(colors)-1)*t)] for t in (0,.42,.82,1)]
    ref = sheet(base)
    atlas = sheet(name)
    atlas.putalpha(ref.getchannel("A"))
    for x,y,row,frm in cells(ref):
        if y>=1024 and x>=128:
            continue
        frame = atlas.crop((x,y,x+64,y+64))
        left,top,right,bottom = frm.getbbox()
        midx = (left+right)//2
        side = row in (1,3)
        d = ImageDraw.Draw(frame)
        if design=="leather_belt":
            # Fivela quadrada com a ponta da tira pendurada.
            if row==2:
                d.rectangle((midx-2,top,midx+1,top+3),outline=shine)
            bx = (left+1 if row==3 else right-2)
            d.line((bx,bottom-2,bx,bottom+1),mid,2)
            d.point((bx,bottom+1),dark)
        elif design=="warlord_belt":
            if row==2:
                d.ellipse((midx-3,top-1,midx+2,top+4),mid,dark)
                d.rectangle((midx-2,top,midx+1,top+2),light)
                d.line((midx-1,top+3,midx,top+3),shine)
                d.point([(midx-2,top+1),(midx+1,top+1)],dark)
                d.point((midx-1,top),shine)
            else:
                d.rectangle((left-1,top+1,right,bottom-1),mid,dark)
                d.line((left,top+1,right-1,top+1),light)
        elif design=="iron_pauldrons":
            for edge,sign in ((left,1),(right-1,-1)):
                if side and ((row==3)==(edge==right-1)):
                    continue
                d.polygon([(edge,top+2),(edge+sign*3,top),(edge+sign*2,top+6),(edge-sign,top+5)],mid,dark)
                d.line((edge,top+2,edge+sign*3,top),light)
                d.point((edge+sign,top+3),shine)
        elif design=="arcane_mantle":
            # Os painéis de tecido descem atrás dos ombros com friso de ouro.
            for edge,sign in ((left,1),(right-1,-1)):
                if side and ((row==3)==(edge==right-1)):
                    continue
                d.polygon([(edge,top+3),(edge+sign*3,top+5),(edge+sign,top+9),(edge-sign,top+8)],mid,dark)
                d.line((edge+sign*2,top+5,edge+sign,top+8),light)
                d.point((edge,top+7),shine)
            if row==2:
                d.line([(midx-4,top+1),(midx,top+4),(midx+3,top+1)],light)
        else:
            # Os pulsos e tornozelos nem sempre estão na mesma altura.
            # Componentes separados são medidos em cada quadro.
            pix = frm.load()
            points = {(i,j) for j in range(top,bottom) for i in range(left,right) if pix[i,j][3]}
            while points:
                stack=[points.pop()]
                for i,j in stack:
                    for q in [(i-1,j),(i+1,j),(i,j-1),(i,j+1)]:
                        if q in points:
                            points.remove(q)
                            stack.append(q)
                if len(stack)<3:
                    continue
                xs,ys = zip(*stack)
                a,b,c,e = min(xs),min(ys),max(xs),max(ys)
                if design=="silk_gloves":
                    wrist = round(sum(i for i,j in stack if j==b)/ys.count(b))
                    d.line((wrist-1,b-1,wrist+1,b-1),light)
                    d.point((wrist,b-2),shine)
                elif design=="swift_boots":
                    direction = -1 if row==3 else 1 if row==1 else (-1 if a<midx else 1)
                    bx = a if direction==-1 else c
                    d.line((bx,b+3,bx+direction*3,b),light)
                    d.line((bx,b+4,bx+direction*2,b+3),shine)
                    d.point((bx+direction,b+1),shine)
                elif design=="iron_boots":
                    cuff=[i for i,j in stack if j==b]
                    d.line((min(cuff)-1,b-1,max(cuff)+1,b-1),dark)
                    d.line((min(cuff),b-1,max(cuff),b-1),light)
                    d.point((min(cuff),b),shine)
                elif design in ("plate_greaves","leather_pants"):
                    height=round(b+(e-b)*.63)
                    line=sorted(i for i,j in stack if j==height)
                    knees=[]
                    for i in line:
                        if not knees or i>knees[-1][-1]+1:
                            knees.append([])
                        knees[-1].append(i)
                    for knee in knees:
                        bx = (knee[0]+knee[-1])//2
                        if design=="plate_greaves":
                            d.ellipse((bx-2,height-2,bx+3,height+2),mid,dark)
                            d.line((bx-1,height-1,bx+1,height-1),light)
                            d.point((bx-1,height),shine)
                            d.point((knee[-1]+1,height),mid)
                        else:
                            edge=knee[-1] if bx>=midx else knee[0]
                            d.line((edge,height-3,edge,height+1),mid)
                            d.line((edge+(-1 if edge==knee[0] else 1),height-2,edge+(-1 if edge==knee[0] else 1),height),dark)
                            d.point((edge,height-2),light)
        atlas.paste(frame,(x,y))
    save(name,atlas)


def trim():
    variants = {
        "leather_belt":"rope_belt","warlord_belt":"rope_belt",
        "iron_pauldrons":"leather_pauldrons","arcane_mantle":"leather_pauldrons",
        "silk_gloves":"leather_gloves","iron_boots":"leather_boots",
        "swift_boots":"leather_boots","plate_greaves":"cloth_pants",
        "leather_pants":"cloth_pants",
    }
    designs = {icon_shape(name): name for name in variants}
    for name, item in ITEMS.items():
        if item["type"] in {"boots","gloves","shoulders","legs","belt"}:
            design = designs.get(icon_shape(name))
            if design:
                append_trim(name, variants[design],design)


def regional_swords():
    from build_regional_gear import collection
    from build_item_variants import recolor
    for _, name, _, spec in collection():
        if spec["base"] == "knight_longsword":
            for suffix in ("","_back"):
                save(name+suffix,recolor(sheet(spec["base"]+suffix),spec,"layer"))


def check_models():
    """Compare as silhuetas sem considerar paleta ou deslocamento no quadro."""
    items = json.loads((ROOT/"data/appearance.json").read_text(encoding="utf8"))["items"]
    shapes = {}
    for name, entry in items.items():
        if not entry.get("pl"):
            continue
        face = Image.new("RGBA",(64,64))
        for layer in entry["pl"]:
            with Image.open(CHARS/(layer+".png")) as atlas:
                face.alpha_composite(atlas.convert("RGBA").crop((0,128,64,192)))
        if not face.getbbox():
            raise ValueError(f"{name} sem arte de frente")
        signature = models.silhouette(face)
        previous = shapes.setdefault(signature, name)
        if previous != name and icon_shape(previous) != icon_shape(name):
            raise ValueError(f"Ícones distintos usando a mesma silhueta: {previous}, {name}")
    print(f"{len(items)} equipamentos, {len(shapes)} silhuetas frontais")
    check_backs(ITEMS, items)


def main():
    helmets()
    headwear()
    weapons()
    bows()
    guards()
    regional_swords()
    torso()
    trim()
    build_backs(ITEMS, icon_shape)
    check_models()


if __name__ == "__main__":
    import sys
    if "--check" in sys.argv:
        check_models()
    else:
        main()
