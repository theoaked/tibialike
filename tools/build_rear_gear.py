"""Arte norte dos equipamentos. Executado por build_unique_models.py.

As referências de movimento usam a silhueta da roupa, da cintura e do
escudo. Mantê-las permite regenerar o atlas sem deslocar os encaixes.
"""
from PIL import ImageColor, ImageDraw, ImageOps
from build_equipped_models import CHARS, sheet

SLOTS = {"shield","helmet","armor","shoulders","belt","legs","boots","gloves"}


def rgb(code):
    return ImageColor.getcolor("#" + code, "RGBA")


def palette(front):
    # Os tons vêm da frente intacta, inclusive para as variantes regionais.
    def light(c):
        return 3*c[0]+6*c[1]+c[2]

    colors = sorted([c for n, c in front.getcolors(4096)
                     if n >= 2 and c[3] and light(c) > 180 and c != rgb("1d1a22")], key=light)
    dark, mid, high, shine = [colors[round((len(colors)-1)*v)] for v in (0, .38, .7, 1)]
    def tint(a, b):
        return tuple((x+y)//2 for x,y in zip(a,b))
    return dict(k=tint(dark,rgb("100e19")), m=dark, h=mid, l=high, w=shine,
                a=rgb("45242a"), b=rgb("94522d"), c=rgb("f4bc66"))


def shield(frame, design, pal):
    # O aro conserva o metal da face externa. Por dentro aparecem a
    # madeira, as braçadeiras rebitadas e a empunhadura de couro enrolado.
    woods = {
        "wooden_shield": "49251d 895132 b87a46", "iron_shield": "35212a 644239 956143",
        "legend_dawn_aegis": "491e28 8d4026 b95e27", "tower_shield": "44222a 81442d b07649",
        "bastion_shield": "39202a 643732 96583e", "oak_kite_shield": "402027 784127 c4894c",
        "militia_kite_shield": "44282a 91513a c88859", "altar_kite_shield": "4e1522 841c25 c14b2c",
        "bronze_buckler": "4b2421 713a25 9f562b", "dune_buckler": "472121 88502b c08649",
        "scarab_buckler": "162329 285050 447172", "frostsilver_kite": "192035 30435c 506582",
    }
    seam, board, edge = map(rgb, woods[design].split())
    mask = frame.getchannel("A")
    d = ImageDraw.Draw(frame)
    outline = rgb("1d1a22")
    def inside(x, y):
        return 0 <= x < frame.width and 0 <= y < frame.height and mask.getpixel((x,y))

    for y in range(frame.height):
        for x in range(frame.width):
            if not inside(x,y):
                continue
            if not all(inside(x+i,y+j) for i,j in [(1,0),(-1,0),(0,1),(0,-1)]):
                color = outline
            elif not all(inside(x+i,y+j) for i,j in [(2,0),(-2,0),(0,2),(0,-2)]):
                color = pal["l" if x < 3 or y < 3 else "h"]
            else:
                color = (edge, board, seam)[(y if "buckler" in design else x)%3]
            d.point((x,y), color)
    w,h = frame.size
    cx, cy = w//2, (h-1)//2
    if design in ("tower_shield","bastion_shield","legend_dawn_aegis"):
        for y in (3,h-5 if design!="tower_shield" else h-4):
            d.line((2,y,w-3,y),pal["m"])
            d.point([(2,y),(w-3,y)],pal["w"])
    elif w >= 11:
        d.point([(2,3),(w-3,3)],pal["w"])
    # A mão cobre parte do lado direito no rig da vista norte.
    for x in ([cx-2,cx+2] if w>=11 else [cx-1]):
        length = 3 if h>=13 else 2
        a, b = cy-length, cy+length
        d.rectangle((x,a,x+1,b),outline)
        d.line((x,a+1,x,b-1),rgb("da9251"))
        d.point((x,cy),rgb("8e4a32"))
        d.point([(x,a),(x,b)],pal["c"] if w<=10 else pal["w"])
    frame.putalpha(mask)


# k,m,h,l,w são sombras e luzes do próprio material. a,b,c são detalhes.
# As linhas são centradas no corpo. Um ponto deixa a manga original visível.
PANELS = {
    "leather_armor": """
        lh....hl hhlmkmbl mhhlkblk mhhmbckm hhmbbkmh
        hmbbkmhm mbbkmh bckmhk bkmhmk
        mhhhhhhm hmllmmllmh hhlhmmhlhm mhhmkkmhhm mhlhmmhlhm mhmmhm
    """,
    "chain_mail": """
        bmh..hmb hbmhhmbh hhbmmblh mhlbbmlm hmabcahh
        lmbkmbml mbhlhbm amlmhlma mhhlhlhm
        kmhhhmkm hlhlhlhlhl mlhmlhmlhm hlhlhlhlhl mhmlhmlhmm hlhlhlhlhl
    """,
    "plate_armor": """
        hl....lh llhmmhhl lwlhhllh hllhhllm mhlllhhm
        wmhllhmw lhmhhmhl mhlmmlhm kmhllhmk hlhmmhlh
        mhhhhhhm klhllllhlk mhhmmmmhhm .hm....mh.
    """,
    "mage_robe": """
        hhlmmllh llhllhlh hllhllhh mhhlhhmm kmhhhmkm
        hmkhkmhh hhmmmhlm hmhchhmh mhhbhhhm
        mhhmhhmm mhlhmhlhhm mhlhmhhhlm mhlhhmhhlm mhlhhmmhlm
        mhlhhmmhlhhm mhlhlhmhlhhm mhlhlhhhlhhm mhlhmbhmhlhm mhhmbcbmhhhm
        .mmmbhhbmmm. .bbchhhhcbb. ..mmmbbmmm..
    """,
    "shadow_robe": """
        hlhmmhlh hllhhlhm mhhhlhhm hlmhhmmh hhmhmmmh
        mlhmmhlm hmklhkmh mhkmhkmh mhkmhkhm mhhmhhmm
        mhhlmhmhlm mhlhmhmlhm mhlhmhmlhm mhhhmhmhlm
        mhlhmhhmhlhm mhlhmhhmhlhm mhllmmhmhlhm mhhlmmhmhhhm mhhmhmmhmhhm
        .hmhmmhhmhm. .mh.mmhh.hm.
    """,
    "obsidian_plate": """
        lh......hl hlhhmmhhlh mhlhkkhlhm .mlhmmhlm. .kmhllhmk.
        hlmhhmlh mhlmmhlm kmhllhmk hlmhhmlh mhlmmhlm kmhllhmk
        hhmhhmhh mllhhllm mhmmmmhm
    """,
    "ranger_mail": """
        bh....hh lbmhhlhh hbbmhhmh mlcbmhhm hhmabmhk
        mlhmbbkm hhlhmbbm mlhlhmbb mhhmlhmb
        mmahhamm hlhmhhmhlh mlhlmmhlhm hhlhmmhlhh mhhmhhmhhm mhlmhhmlhm
    """,

    "legend_windrunner_mail": """
        hl........lh lclh....hlcl .hlclhhhlch. ..mhlcclhm.. .clmmhhmmlc.
        .hlclmmhclh. ..mhllclhm.. .llmmhhmmll. .mhlhmmhlhm. ..mhlcllhm..
        mhmmmmhm hhllhhllhh mhhllllhhm hhmhhhhmhh mllmhhmllm mhllllllhm .mhhllhhm.
    """,
    "legend_sandking_robe": """
        lh......hl hlhmmmmhlh mhlhbbhlhm .mhllllhm. .abmhhmba.
        aabbbbba abbaabba abbllbba abbhhbba abbbbbba
        maahhaam abbbbbba aabbbbabaa abbbabbbaa abbbabbbaa
        abbbabbabbba abbbabbabbba abbahllhabba abbhlbblhbba abhlbbbblhba
        ahlbbhhbblha hlbbhllhbblh mlllhhhhlllm .mmhllllhmm.
    """,
    "legend_crater_heart": """
        hl........lh mhl......lhm .mhhm..mhhm. .kmhhaahhmk. .hkmhbbhmkh.
        ..hmmhhmmh.. kmhhahhm mhkhlmhm hmkmhhkm kmhmklhm
        mhhhmmhm hmkmmhkh kmmhhmmk hhmkkmhh mmhhhhmm
    """,
    "bear_hide_coat": """
        cbbc....bbcc bbccbbbbccbb abcbccbcbbba .habbcbcbaa. ..haabbbaa..
        ...mhabah... hhmlmahh mhmlhhmh hhllhhmh mhhmhhmm
        hmhhmmhhmh mhlhmhhhlm mhlhmhhhlm mhhhmhmhhm mhlhmhmhlm
        mhhlhmhlhhhm mhhhmhmhhmhm abamhahhabba .bbccbbbcbb.
    """,
    "yeti_fur_coat": """
        wllw....lwlw llwlwwllwwll hlwlwlwwwllh .lhllwllhlh. ..hllhlhlh..
        .hmhlhlhhm. mhhmhhlm hhhmlllh mhhhhlhm hmmhhmmh
        mhlhmmhlhm mhllmhhlhm mhhlmhllhm mhlhmhhlhm mhlhmhhlhm
        mhlhlmhhlhlm lhlhlhhllhhl wllhllhlhlwl .lwlhllhlwl.
    """,
    "ash_wanderer_coat": """
        hlh....lhh hlhllhllhm mhllhhlhhm .hmhllhmh. ..hmhhmh..
        hhmhmmhh mhhlmhhm hlhmhhmh hmhhlhmh mhhhlhhm
        mhhmhhmm mhhmhhmhhm mhlmhhmhlm mhlmhhmhlm hhlmhmmhlh hhlmhmmhlh
        mhlhmhmmhlhm mhlhmhmmhlhm mhhmhhmmhlhm mhhmhmmmhmmm .hm.mmhh.hm.
    """,
    "north_hunter_cloak": """
        bcbba....abbcb bcbbbcbbbcbbab bbacbbbbbcabbb .baabbcbbaaab. .a.aaabbaba.a.
        ..mhmbaamhm. hhlhmaahhm mhlhmhmhlm mhlhmhmhlm hhlhmhmhlh
        mhlhmhhmhlhm mhlhmhhmhlhm mhlhmhhmhlhm mhlhmhhmhlhm mhlhmhhmhlhm
        mhlhlmhhmhlhhm mhlhlmhhmhlhhm mhhlhmhhmhhlhm mhhmhhmmhhmhhm mhhmhhmmhhmhhm .mmhmmmmmmhmm.
    """,
}

# Paletas específicas quando o metal, tecido ou pelo utiliza várias cores.
SPECIAL = {
    "legend_windrunner_mail": "132340 20437b 326087 65a3c9 e2ffff 20437b 3a77ac 87d6ee",
    "legend_sandking_robe": "210d21 5e251c c67b26 f5bd44 fff795 410e18 841623 c4252b",
    "legend_crater_heart": "100b17 321728 77242a ff8317 fff578 b73918 f06019 ffbe31",
    "bear_hide_coat": "120e16 2e1a18 583425 815136 f1bb71 79634e d0af8d fff7da",
    "yeti_fur_coat": "171527 35374d 667089 bfd7e6 fffbf6 332534 835d41 d38b49",
    "ash_wanderer_coat": "141621 23212a 414044 655f5d 98958d 523c34 967556 b3a68d",
    "north_hunter_cloak": "110f18 181523 2e293d 424057 895e42 574332 896e55 ccab87",
}

# Evitar que o couro de um cinto ou de uma fivela tinja o metal e o tecido.
MATERIAL = {
    "plate_armor": "20202d 333340 5a6065 8d9090 b6b8b8",
    "chain_mail": "21212a 353237 555351 72716f a48f6a",
    "ranger_mail": "142122 253b2b 305038 46734d 69696b",
    "mage_robe": "1e132e 291937 442b4e 694578 a9a7a6",
}


def draw_panel(frame, lines, pal, center, top, lean=0, clip=False):
    mask = frame.getchannel("A") if clip else None
    for i, row in enumerate(lines.split()):
        x = center - len(row)//2 + round(lean*max(0,9-i)/9)
        for j, key in enumerate(row):
            if key != "." and 0 <= x+j < frame.width and 0 <= top+i < frame.height:
                if mask is not None and not mask.getpixel((x+j,top+i)):
                    continue
                frame.putpixel((x+j,top+i),pal[key])


TRIM = {
    "leather_cap": "....hh.... ...lhhm... ..hhlhhm.. .lhhlhhmm. .hmmhmmhm. .mmhhmhmm. .hlhmmhlm. mmmhhhhmmm",
    "iron_helmet": "...ll... ..llhh.. .lllhhm. .lhhlhm. .hhmmhm. .mhlhlm. .whmmhw. .hllllh. mhmmmmhm",
    "wizard_hat": "......ll........ .....lhlh....... ....llhlhm...... ....lhhlhhm..... ...lhhmhlhhm.... ....lhhmmhmm.... ..lhmmmmmhhmmm.. .hhhhllllhhhhmm. hllllhhmmmhhhlhm .hhmmmmhhmmmmhm. ...mmhhhhhmmm... ......mmmm......",
    "leather_pauldrons": """
        ...hlh......lhh... ..hhhm......mhhh.. .hllhm.....mhhhmm.
        hhhhmhh...hhmhhmmm mmmhhlhhhhhlhhmmmm .lhhmmmmmmmmmmhhl. .mmm..........mmm.
    """,
    "iron_pauldrons": """
        ....llh......hlh.... ..hllhm......mhlhh.. .hlhhmm......mmhllh.
        lhhmmhlm....mlhmmhhl mmlhhlmhhhhhhmlhhlmm .whhmk.mmmmm..kmhhw. .mmlh..........hlmm.
    """,
    "arcane_mantle": """
        ....hlh......hlh.... ...hlhh......hhlh... ..hlhhhm....mhhhlh..
        .hlhhmmhhhhhmmhhhlh. hhmmhhlhhmmhhlhhmmhh mhhlmmhhllllhhmmlhhm
        .mhhlh.mhhhhm.hlhhm. .mhlh...mllm...hlhm. .mhl.....mm.....lhm. ..hm............mh..
    """,
    "rope_belt": "hlhhlhlh mhmmhmhm",
    "leather_belt": "hlmhhmlh mhhmmhhm ......hm ......mh",
    "warlord_belt": ".mhmmmmhm. lhmllhlmhl mhmmmmmmhm",
}


def limbs(frame, design, pal):
    # Siga cada perna e cada mão pelo seu próprio contorno animado.
    pix = frame.load()
    for y in range(frame.height):
        x = 0
        while x < frame.width:
            if not pix[x,y][3]:
                x += 1
                continue
            start = x
            while x < frame.width and pix[x,y][3]:
                x += 1
            size = x-start
            if design.endswith(("pants","greaves")):
                if y < frame.height-6:
                    continue
                rows = ("mhhhm","kmmmk","abbba","kmmmk","mhlhm","mhhhm") if design=="plate_greaves" else (
                    "mhhlm","mhhhm","hmmmh","mhhhm","mhhlm","mhlhm")
            elif design.endswith("boots"):
                if y < frame.height-4 or size<3:
                    continue
                rows = ("mlhhm","mhlhm","mhhhm","kkkkk")
            else:
                if y < frame.height-3:
                    continue
                rows = ("mlhm","mhhm","kmmk")
            row = rows[y-frame.height]
            for j in range(size):
                pix[start+j,y] = pal[row[round(j*(len(row)-1)/max(1,size-1))]]


def northern_cells(atlas):
    # A última linha é 'hurt' de frente. Alguns atlas omitem o disparo.
    for y in range(0,atlas.height-64,256):
        for x in range(0,576 if y==0 else 512,64):
            yield (x,y,x+64,y+64)


def check_backs(items, appearances):
    count = 0
    for name, entry in appearances.items():
        kind = items[name]["type"]
        if kind not in SLOTS or not entry.get("pl"):
            continue
        for layer in entry["pl"]:
            key = layer.removeprefix("plb_")
            face = sheet(key)
            rear = sheet(key+"_back") if kind == "shield" else face
            for x,y,u,v in northern_cells(rear):
                north = rear.crop((x,y,u,v))
                south = face.crop((x,y+128,u,v+128))
                if not north.getbbox():
                    raise ValueError(f"{name} sem costas em {x},{y}")
                # Uma luva pode ficar totalmente oculta no disparo frontal.
                if south.getbbox():
                    south = south.crop(south.getbbox())
                    if north.crop(north.getbbox()) in (south, ImageOps.mirror(south)):
                        raise ValueError(f"{name} repetindo a frente nas costas em {x},{y}")
                count += 1
    print(f"{count} quadros de costas verificados")


def build_backs(items, icon_shape):
    shields = ("wooden_shield","iron_shield","legend_dawn_aegis","tower_shield",
               "bastion_shield","oak_kite_shield","militia_kite_shield","altar_kite_shield",
               "bronze_buckler","dune_buckler","scarab_buckler","frostsilver_kite")
    parts = ("cloth_pants","leather_pants","plate_greaves","leather_boots","swift_boots",
             "iron_boots","leather_gloves","silk_gloves","iron_gauntlets")
    designs = {(items[k]["type"], icon_shape(k)):k for k in (*shields,*TRIM,*PANELS,*parts)}
    waist, head = sheet("rope_belt"), sheet("iron_helmet")
    for name, item in items.items():
        if item["type"] not in SLOTS:
            continue
        design = designs.get((item["type"],icon_shape(name)))
        # Os elmos especiais usam diretamente a grade norte de hat().
        if not design:
            if item["type"] != "helmet":
                raise ValueError(f"Desenho sem costas: {name}")
            continue
        held = design in shields
        layer = name + ("_back" if held else "")
        atlas = sheet(layer)
        front = (sheet(name) if held else atlas).crop((0,128,64,192))
        pal = palette(front)
        if design in SPECIAL:
            pal.update(zip("kmhlwabc",map(rgb,SPECIAL[design].split())))
        if name in MATERIAL:
            pal.update(zip("kmhlw",map(rgb,MATERIAL[name].split())))
        for rect in northern_cells(atlas):
            frame = atlas.crop(rect)
            box = frame.getbbox()
            if not box:
                continue
            if design in PANELS:
                left, y, right, _ = waist.crop(rect).getbbox()
                cx = (left+right)//2
                l, _, r, _ = head.crop(rect).getbbox()
                lean = (l+r)//2-cx
                top = y-9
                if design in SPECIAL:
                    top -= 2
                elif design in ("plate_armor","obsidian_plate"):
                    top -= 1
                draw_panel(frame,PANELS[design],pal,cx,top,lean,clip=design not in SPECIAL)
            else:
                cut = frame.crop(box)
                if held:
                    shield(cut,design,pal)
                elif design in TRIM:
                    draw_panel(cut,TRIM[design],pal,cut.width//2,0,clip=True)
                else:
                    limbs(cut,design,pal)
                frame.paste(cut,box)
            atlas.paste(frame,rect)
        atlas.save(CHARS / f"plb_{layer}.png")

