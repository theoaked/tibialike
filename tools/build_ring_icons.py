"""Desenha os anéis originais em pixel art de 32x32 px. Requer Pillow."""
from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[1] / 'assets/sprites/items'
EDGE = '#1c1826'
# Três sombras, metal base e reflexo.
METAL = {
    'gold': ('46253a', '874222', 'ca7c2a', 'f6c453', 'fff8b2'),
    'steel': ('29243e', '524966', '837c95', 'bdcde1', 'edfaff'),
    'copper': ('492339', '7f3540', 'bf5e39', 'ed9854', 'ffe5a3'),
    'obsidian': ('211929', '3b3152', '594675', '886296', 'c2b9eb'),
    'jade': ('212b36', '295343', '348765', '75c470', 'f0ffbb'),
}
# Metal, quatro tons da gema e tipo de lapidação.
RINGS = {
    'copper': ('copper', '742827 cd5633 ed8a46 ffc284', 'band'),
    'elm': ('jade', '813f14 e88717 f9ba36 fff37f', 'round'),
    'pine': ('copper', '18503e 23724b 76b750 bded79', 'diamond'),
    'clay': ('copper', '6b222f b03c31 d46b4a f7ab61', 'shield'),
    'sail': ('steel', '1c3c70 235cbb 32b1dc 87f2ff', 'diamond'),
    'ink': ('gold', '272153 643294 8c55d4 e3a2ff', 'square'),
    'fox': ('obsidian', '731a1a cf4312 ff761e ffc151', 'eye'),
    'lotus': ('gold', '0e433f 158468 52dcb0 a3ffcc', 'round'),
    'sun': ('gold', '81142e cf281c fc6925 ffc953', 'sun'),
    'oasis': ('copper', '064956 118798 36d6d9 c2fff6', 'star'),
    'snow': ('steel', '353064 534db0 a4aaee f1e7ff', 'shield'),
    'ice': ('steel', '1a3b9a 1f72cd 54bafd d2ffff', 'star'),
    'hour': ('gold', '1e2c81 3e4ec8 579dfa 93efff', 'hourglass'),
    'ash': ('obsidian', '732533 bd331d ff511e ffad40', 'shield'),
    'comet': ('obsidian', '344166 3d81a6 9bd5ed feffed', 'diamond'),
    'void': ('gold', '33166c 7132c2 ba4fe8 e497ff', 'eye'),
}


def draw_ring(metal, palette, cut):
    m = ['#'+c for c in METAL[metal]]
    gem = ['#'+c for c in palette.split()]
    img = Image.new('RGBA', (32, 32))
    p = ImageDraw.Draw(img)
    # Aro alto na frente, com a sombra da borda interna no fundo.
    p.ellipse((3, 7, 27, 29), fill=m[0], outline=EDGE)
    p.ellipse((3, 6, 27, 27), fill=m[2], outline=EDGE)
    p.arc((4, 7, 26, 26), 170, 326, fill=m[4], width=2)
    p.arc((4, 7, 26, 26), 8, 166, fill=m[3], width=2)
    p.arc((5, 9, 25, 28), 24, 138, fill=m[1])
    p.arc((6, 8, 24, 25), 15, 166, fill=m[4])
    p.ellipse((7, 8, 23, 23), fill=m[1], outline=m[0])
    p.ellipse((8, 12, 22, 23), fill=(0, 0, 0, 0), outline=EDGE)
    p.line([(5, 17), (6, 19), (8, 20)], fill=m[4], width=1)
    p.line([(22, 20), (25, 17)], fill=m[4], width=1)
    for x in (6, 23):
        p.rectangle((x, 11, x+2, 13), fill=m[4], outline=m[1])
    if cut == 'band':
        p.rounded_rectangle((10, 6, 20, 11), radius=2, fill=m[3], outline=EDGE)
        p.line((12, 7, 18, 7), fill=m[4])
        p.line((12, 10, 18, 10), fill=m[1])
        return img
    p.rounded_rectangle((8, 4, 22, 13), radius=3, fill=m[3], outline=EDGE)
    p.line((11, 12, 19, 12), fill=m[1])
    if cut in ('diamond', 'star'):
        outline = [(15, 1), (22, 8), (15, 15), (8, 8)]
    elif cut in ('eye', 'round', 'sun'):
        outline = [(12, 2), (18, 2), (21, 5), (21, 10), (18, 13), (12, 13), (9, 10), (9, 5)]
    elif cut == 'shield':
        outline = [(9, 3), (21, 3), (21, 10), (15, 15), (9, 10)]
    else:
        outline = [(9, 3), (21, 3), (21, 13), (9, 13)]
    p.polygon(outline, fill=gem[0], outline=EDGE)
    p.polygon([(15, 3), (20, 8), (15, 12), (10, 8)], fill=gem[1])
    p.polygon([(15, 3), (19, 7), (11, 8)], fill=gem[3])
    p.polygon([(14, 5), (18, 7), (16, 11), (12, 9)], fill=gem[2])
    p.rectangle((13, 5, 14, 6), fill='white')
    p.point((18, 9), fill=gem[3])
    if cut == 'eye':
        p.polygon([(15, 4), (16, 7), (15, 11), (14, 7)], fill=EDGE)
    if cut in ('star', 'sun'):
        p.line((15, 3, 15, 12), fill='white')
        p.line((11, 8, 19, 8), fill='white')
        for x in (7, 23):
            p.polygon([(x, 6), (x+2, 8), (x, 10), (x-2, 8)], fill=gem[2], outline=EDGE)
    if cut == 'shield':
        p.line([(11, 6), (15, 10), (19, 6)], fill=m[4])
    if cut == 'hourglass':
        for left, right in ((11,19), (19,11)):
            p.line((left, 4, right, 12), fill=m[4])
        p.line((11,4,19,4), fill=m[4])
        p.line((11,12,19,12), fill=m[4])
    return img


if __name__ == '__main__':
    for name, spec in RINGS.items():
        draw_ring(*spec).save(OUT / f'ring_{name}.png')
