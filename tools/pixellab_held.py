"""Armas e escudos do paper doll PixelLab (itens "de mão") + retoques de itens vestidos.

O PixelLab só faz item de mão com `take_apart` de um personagem já desenhado
segurando a arma (≈ 10 gerações do estado + 26 do take_apart, antes de vestir
as animações) — caro demais para 15 armas/escudos. Então as armas são pixel
art desenhada aqui, em grade, e posta na mão do corpo base quadro a quadro:

  - `tools/pixellab_hands.json`: ombro, cotovelo e pulso de cada braço em
    cada quadro (px do quadro), medidos com `estimate_skeleton` do PixelLab
    nos quadros do corpo nu. Chave `<animação>/<direção>/<quadro>`
    (`rot/<direção>/0` = rotação parada). Quadro sem medida usa a rotação
    deslocada pelo bbox do corpo (walk sul/norte: braço quase parado).
  - A arma é desenhada "apontando para cima", SEM contorno, com o ponto da
    empunhadura (`G`). Em cada quadro ela é girada (16 direções, passos de
    22,5°) e só depois ganha o contorno escuro de 1 px — assim o contorno
    fica limpo em qualquer ângulo. É colada com a empunhadura na mão.
  - Ângulo (v6): no golpe/conjuração a arma segue o antebraço, com
    suavização entre quadros (média com os vizinhos + histerese), para não
    pular de direção. O 1º quadro do slash de lado (leste/oeste) fica no
    meio do caminho entre a pose parada e o quadro 1, passando pela frente
    (no corpo, o antebraço aponta para trás nesse quadro).
  - Arco: a corda é desenhada à parte (não faz parte da grade). No `shoot`
    ela vai das pontas do arco até a mão direita quando a mão está puxando
    (do lado da corda); senão fica reta. Olhando para o norte com os braços
    erguidos, o arco fica inclinado para a esquerda (senão vira só um risco
    acima da cabeça).
  - Escudo de lado (leste/oeste): vista 3/4 (aro + face) encostada na frente
    do peito, calculada pelo contorno do corpo em cada quadro.
  - Cada arma vira DUAS camadas: frente (sul/leste) e atrás do corpo (norte;
    e leste para a mão esquerda, que fica do lado de lá). O build_pixellab
    junta as duas no mesmo manifesto (z alto e z negativo).

Retoques (v6, sem gerar nada no PixelLab): `fix_worn_items` reescreve dois
itens vestidos do outfit numa pasta `<item>-v6` antes de montar as sheets:
  - leather_cap: tira as abas que desciam como cabelo, recolore para couro,
    marca a aba (faixa clara) e põe contorno;
  - shadow_robe: tira o capuz caído (volume acima dos ombros, gola de forro
    turquesa e a dobra do capuz nas costas).

Chamado pelo `build_pixellab.py --outfit` (escreve os itens na pasta do
outfit, no mesmo formato do ZIP do PixelLab, antes de montar as sheets).
"""
from __future__ import annotations

import json
import math
import os
import re
import shutil

from PIL import Image

HANDS_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "pixellab_hands.json")
DIRS = ["south", "east", "north"]
OUTLINE = "#1d1a22"

# Direções (tela, y para baixo), em graus a partir de "cima", sentido horário.
UP, UP_RIGHT, RIGHT, DOWN_RIGHT, DOWN = 0, 45, 90, 135, 180
STEP = 22.5          # quantização do ângulo (16 direções)
HYSTERESIS = 14.0    # mudança menor que isso (em graus) mantém o ângulo anterior

# ---------------------------------------------------------------------------
# Arte. Grade "apontando para cima", SEM contorno (é posto depois de girar).
# "." = vazio; "G" = empunhadura (pixel onde fica a mão; desenhado com a cor
# de "G" da paleta). kind: sword | axe | staff | bow | shield (v11: + dagger,
# dagger_off, spear, wand, hammer, focus — ver V11_HELD)
# Arcos: vista de lado (leste), barriga à direita, SEM a corda (desenhada à
# parte entre as pontas: 1ª e última linha, pixel mais à esquerda).
# ---------------------------------------------------------------------------

WEAPONS: dict[str, dict] = {
	"rusty_sword": {
		"kind": "sword",
		"pal": {"a": "#b3a28e", "m": "#8a7664", "b": "#5e4a3a", "r": "#9a5430", "w": "#d8cbb6",
				"d": "#6e5c4a", "k": "#4a3a2c", "G": "#3b2a20", "e": "#3b2a20", "p": "#7a6a58"},
		"art": [
			"..w..",
			"..ab.",
			"..ab.",
			"..rb.",
			"..ab.",
			"..ar.",
			"..ab.",
			"..rb.",
			"..ab.",
			"kdddk",
			"..G..",
			"..e..",
			"..p..",
		],
	},
	"iron_sword": {
		"kind": "sword",
		"pal": {"a": "#e2e6ea", "m": "#a9afb8", "b": "#6c727c", "w": "#ffffff",
				"d": "#9aa0a8", "k": "#5c6068", "G": "#4a3426", "e": "#5a3e2c", "p": "#9aa0a8"},
		"art": [
			"..w..",
			"..wb.",
			"..ab.",
			"..ab.",
			"..ab.",
			"..ab.",
			"..ab.",
			"..ab.",
			"..ab.",
			"..ab.",
			"..ab.",
			"kdddk",
			"..G..",
			"..e..",
			".ppp.",
		],
	},
	"crypt_blade": {
		"kind": "sword",
		"pal": {"a": "#c4d0bc", "m": "#7f8c80", "b": "#435049", "g": "#7fe0a0", "w": "#eaffee",
				"d": "#d4ccb2", "k": "#8a826c", "G": "#2a2230", "e": "#2a2230", "p": "#d4ccb2"},
		"art": [
			"..w..",
			".wab.",
			".agb.",
			".amb.",
			".amb.",
			".agb.",
			".amb.",
			".amb.",
			".agb.",
			".amb.",
			".amb.",
			".agb.",
			"kdgdk",
			".dGd.",
			"..e..",
			".ppp.",
		],
	},
	"obsidian_greatsword": {
		"kind": "sword",
		"pal": {"a": "#9a90b8", "b": "#5a5274", "c": "#342e42", "g": "#c890ff", "w": "#e4d8fa",
				"d": "#5a5068", "k": "#3a3246", "G": "#2b1f1a", "e": "#2b1f1a", "p": "#7e7494"},
		"art": [
			"...w...",
			"..wbc..",
			"..abc..",
			"..abc..",
			"..gbc..",
			"..abc..",
			"..abc..",
			"..abc..",
			"..gbc..",
			"..abc..",
			"..abc..",
			"..abc..",
			"..gbc..",
			"..abc..",
			"..abc..",
			"..abc..",
			"kdddddk",
			"...G...",
			"...e...",
			"...e...",
			"..ppp..",
		],
	},
	"battle_axe": {
		"kind": "axe",
		"pal": {"h": "#6e4e36", "k": "#4a3424", "a": "#b9bec4", "m": "#8e949c", "b": "#5e646c", "w": "#eef2f6",
				"s": "#9aa0a8", "G": "#3a2a20", "e": "#3a2a20"},
		"art": [
			"..s.....",
			"..h.....",
			"bbhmab..",
			".bhmaab.",
			"..hmaaaw",
			"..hmaaaw",
			"..hmaaaw",
			".bhmaab.",
			"bbhmab..",
			"..h.....",
			"..k.....",
			"..h.....",
			"..h.....",
			"..k.....",
			"..h.....",
			"..G.....",
			"..e.....",
			"..s.....",
		],
	},
	"oak_staff": {
		"kind": "staff",
		"pal": {"h": "#9a7650", "k": "#6a4a32", "l": "#b8966a", "n": "#4a3424", "g": "#7aa040", "G": "#3a2a20"},
		"art": [
			".llh.",
			"lh.nh",
			"h..kh",
			"gh.k.",
			"..hk.",
			"..h..",
			"..k..",
			"..h..",
			"..h..",
			"..h..",
			"..n..",
			"..h..",
			"..h..",
			"..h..",
			"..h..",
			"..G..",
			"..G..",
			"..h..",
			"..h..",
			"..h..",
			"..n..",
			"..h..",
			"..h..",
			"..k..",
		],
	},
	"arcane_staff": {
		"kind": "staff",
		"pal": {"h": "#7a6484", "k": "#4c3a52", "c": "#4fb8f0", "C": "#d0f4ff", "b": "#2a5fa0", "s": "#c0c6ce", "t": "#7e848c", "G": "#2a2030"},
		"art": [
			"..C..",
			".cCb.",
			"cCCbb",
			"cCcbb",
			".cbb.",
			"s.b.s",
			"st.ts",
			".sts.",
			"..h..",
			"..h..",
			"..h..",
			"..h..",
			"..s..",
			"..h..",
			"..h..",
			"..G..",
			"..G..",
			"..s..",
			"..h..",
			"..h..",
			"..h..",
			"..h..",
			"..s..",
			"..s..",
		],
	},
	"bone_staff": {
		"kind": "staff",
		"pal": {"a": "#e4dcc0", "b": "#a89e84", "x": "#2a2026", "G": "#4a3426"},
		"art": [
			".aaa.",
			"aaaab",
			"axaxb",
			"aaaab",
			".abb.",
			".bab.",
			"..a..",
			"..a..",
			"..a..",
			"..a..",
			".aab.",
			"..a..",
			"..a..",
			"..a..",
			"..a..",
			"..G..",
			"..G..",
			"..a..",
			"..a..",
			"..a..",
			".aab.",
			"..a..",
			"..a..",
			"..b..",
		],
	},
	"necro_staff": {
		"kind": "staff",
		"pal": {"h": "#6a5474", "k": "#3a2a40", "m": "#3fc060", "n": "#c8ffd0", "d": "#1e7a3a", "G": "#1e1620"},
		"art": [
			"h...k",
			"hk.kk",
			".kmk.",
			"kmnmk",
			"kmmdk",
			".kdk.",
			"..k..",
			"..h..",
			"..h..",
			"..h..",
			"..h..",
			".khk.",
			"..h..",
			"..h..",
			"..h..",
			"..G..",
			"..G..",
			"..h..",
			"..h..",
			"..h..",
			"..h..",
			".khk.",
			"..h..",
			"..k..",
		],
	},
	"short_bow": {
		"kind": "bow",
		"pal": {"w": "#8a6440", "l": "#5a3e26", "t": "#c8b898", "s": "#b8b0a0", "G": "#3a2a1c"},
		"art": [
			"t.....",
			".ww...",
			"..wl..",
			"...wl.",
			"...wl.",
			"....wl",
			"....GG",
			"....GG",
			"....wl",
			"...wl.",
			"...wl.",
			"..wl..",
			".ww...",
			"t.....",
		],
	},
	"elven_bow": {
		"kind": "bow",
		"pal": {"w": "#d8c8a0", "l": "#a0906a", "v": "#6fa888", "t": "#8fc8a8", "s": "#c4c8bc", "G": "#4a6a58"},
		"art": [
			"tv.....",
			".ww....",
			"..wl...",
			"..vl...",
			"...wl..",
			"...wl..",
			"....vl.",
			"....wl.",
			".....GG",
			".....GG",
			"....wl.",
			"....vl.",
			"...wl..",
			"...wl..",
			"..vl...",
			"..wl...",
			".ww....",
			"tv.....",
		],
	},
	"bone_bow": {
		"kind": "bow",
		"pal": {"w": "#e0d8bc", "l": "#a89e84", "x": "#3a2a2a", "t": "#f0ead8", "s": "#b8ac98", "G": "#3a2a2a"},
		"art": [
			"t.t...",
			".ww...",
			"..wl..",
			"..xwx.",
			"...wl.",
			"....wl",
			"....GG",
			"....GG",
			"....wl",
			"...wl.",
			"..xwx.",
			"..wl..",
			".ww...",
			"t.t...",
		],
	},
	"hunter_longbow": {
		"kind": "bow",
		"pal": {"w": "#6e5038", "l": "#4a3424", "g": "#2e4a2a", "t": "#b0a080", "s": "#c0b8a0", "G": "#2a1e16"},
		"art": [
			"t......",
			".ww....",
			"..wl...",
			"..wl...",
			"...wl..",
			"...wl..",
			"....wl.",
			"....wl.",
			"....gl.",
			".....GG",
			".....GG",
			"....gl.",
			"....wl.",
			"....wl.",
			"...wl..",
			"...wl..",
			"..wl...",
			"..wl...",
			".ww....",
			"t......",
		],
	},
	# Escudos: "art" = frente (vista sul); "back" = verso (norte); "side" = perfil 3/4 (leste),
	# com o aro (coluna 0 = borda de trás, última = borda da frente) e a face aparecendo.
	"wooden_shield": {
		"kind": "shield",
		"pal": {"r": "#6e7278", "R": "#a4a8ae", "w": "#8a6644", "v": "#674a30", "b": "#b0b4ba", "G": "#b0b4ba",
				"y": "#4a3424", "z": "#3a2a1c", "t": "#2a1e16"},
		"art": [
			".RRRRR.",
			"RwvwvwR",
			"rwvwvwr",
			"rwvbvwr",
			"rwbGbwr",
			"rwvbvwr",
			"rwvwvwr",
			".rwvwr.",
			"..rrr..",
		],
		"back": [
			".rrrrr.",
			"rzyzyzr",
			"rzyzyzr",
			"rzyzyzr",
			"rttGttr",
			"rzyzyzr",
			"rzyzyzr",
			".rzyzr.",
			"..rrr..",
		],
		"side": [
			".RR.",
			"rwvR",
			"rwvR",
			"rwvR",
			"rwbb",
			"rGbb",
			"rwvR",
			"rwvR",
			"rwvR",
			".rr.",
		],
	},
	"iron_shield": {
		"kind": "shield",
		"pal": {"a": "#b4bac2", "A": "#dde2e8", "b": "#6e747c", "c": "#7a2a2a", "C": "#a84040", "G": "#7a2a2a",
				"y": "#4a4e54", "z": "#3a3e44", "t": "#3a2a1c"},
		"art": [
			"AAAcbbb",
			"aaaCbbb",
			"aaaCbbb",
			"cCCGCCc",
			"aaaCbbb",
			".aaCbb.",
			".aaCbb.",
			"..aCb..",
			"...c...",
		],
		"back": [
			"zzzyzzz",
			"zzzyzzz",
			"ttttttt",
			"zzzGzzz",
			"ttttttt",
			".zzyzz.",
			".zzyzz.",
			"..zyz..",
			"...y...",
		],
		"side": [
			"bAA.",
			"bacA",
			"bacA",
			"bCCA",
			"bGCA",
			"bacA",
			"bacA",
			".bcA",
			".bA.",
			"..A.",
		],
	},
}

# ---------------------------------------------------------------------------
# Lendários (v7): MESMA arte (grade) da arma/escudo base, paleta própria.
# `groups`: [(letras da grade, rampa escuro -> claro)]; cada cor da base nas
# letras do grupo vira a cor da rampa pela posição da sua luminância entre as
# cores do grupo. Letras fora dos grupos ficam como na base (empunhadura).
# Como a arte é a mesma, a camada pronta pode ser recolorida direto da sheet
# da base (tools/build_legendaries.py, 0 gerações) — e um rebuild do outfit
# (`build_pixellab.py --outfit`) gera exatamente as mesmas camadas.
# ---------------------------------------------------------------------------

LEGENDARY_HELD: dict[str, dict] = {
	"legend_thornfang": {"base": "iron_sword", "groups": [
		("ambwdkp", ["#1c3a10", "#2f6b1a", "#4f9e2a", "#8fd651", "#dcffb4"])]},
	"legend_elderwood_bow": {"base": "elven_bow", "groups": [
		("wl", ["#3a2a14", "#5e4a22"]), ("vt", ["#4f9e2a", "#a8f060"])]},
	"legend_stormcaller": {"base": "arcane_staff", "groups": [
		("cCb", ["#2a3590", "#5a72ff", "#b4c2ff", "#f4f6ff"]), ("hk", ["#1e2030", "#3a3d52"])]},
	"legend_dawn_aegis": {"base": "iron_shield", "groups": [
		("aAb", ["#8a6410", "#d8a830", "#fff0a0"]), ("cCG", ["#fff2c0", "#ffffff"]), ("yz", ["#4a3a14", "#6a5420"])]},
	"legend_sunscorch": {"base": "crypt_blade", "groups": [
		("ambgw", ["#7a1e08", "#c8400c", "#f07a1a", "#ffb43c", "#fff0b0"]), ("dkp", ["#7a5410", "#e0b050"])]},
	"legend_dune_viper_bow": {"base": "hunter_longbow", "groups": [
		("wlg", ["#1f3a10", "#3d6a1c", "#6aa83a"]), ("t", ["#d8ff8a"])]},
	"legend_frostbite": {"base": "battle_axe", "groups": [
		("ambws", ["#1f4f7a", "#3f8ac0", "#7fc8f0", "#c8f0ff", "#ffffff"]), ("hk", ["#2a3448", "#4a5c7a"])]},
	"legend_glacial_heart": {"base": "necro_staff", "groups": [
		("dmn", ["#2a7ab8", "#7fd0ff", "#eafcff"]), ("hk", ["#3a4a66", "#7a8eae"])]},
	"legend_starfall": {"base": "obsidian_greatsword", "groups": [
		("abcgw", ["#3a0e08", "#8a2a0c", "#e05a14", "#ffa030", "#fff0b0"]), ("dkp", ["#3a2a20", "#c89a3a"])]},
	"legend_void_eye": {"base": "bone_staff", "groups": [
		("ab", ["#3a1f5c", "#7a4ab8"]), ("x", ["#f0c8ff"])]},
}


def _lum_hex(c: str) -> float:
	c = c.lstrip("#")
	r, g, b = int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16)
	return 0.299 * r + 0.587 * g + 0.114 * b


def legendary_palette(lid: str) -> dict[str, str]:
	"""Paleta do lendário a partir da paleta da base e dos grupos de rampa."""
	ld = LEGENDARY_HELD[lid]
	base_pal = WEAPONS[ld["base"]]["pal"]
	pal = dict(base_pal)
	for chars, ramp in ld["groups"]:
		cols = sorted({base_pal[ch] for ch in chars if ch in base_pal}, key=_lum_hex)
		for ch in chars:
			if ch not in base_pal:
				continue
			i = cols.index(base_pal[ch])
			k = 0 if len(cols) == 1 else round(i * (len(ramp) - 1) / (len(cols) - 1))
			pal[ch] = ramp[k] if len(cols) > 1 else ramp[-1]
	return pal


for _lid, _ld in LEGENDARY_HELD.items():
	WEAPONS[_lid] = {**WEAPONS[_ld["base"]], "pal": legendary_palette(_lid), "base": _ld["base"]}


# ---------------------------------------------------------------------------
# Classes de armas (v11): 25 itens novos, mesma técnica (grade sem contorno,
# girada e colada na mão). Tipos novos de desenho (`kind`, ver KINDS):
#   dagger      faca (curta), mão direita
#   dagger_off  a mesma faca na mão ESQUERDA (dual wield: `plb_<id>_off`)
#   spear       lança (longa, empunhadura abaixo do meio, como o cajado)
#   wand        varinha (curta, ponta para cima)
#   hammer      martelo/marreta de 2 mãos (cabeça pesada, cabo longo)
#   focus       foco mágico na mão esquerda (orbe, pedra, tomo, relíquia):
#               sem girar, colado no pulso como o escudo
# Machados de 1 mão usam `axe` (menores que o Machado de Batalha); katanas e
# espada longa usam `sword` (katana: lâmina fina e curva; espada longa:
# lâmina de 3 px e cabo de 2 mãos); escudos pesados usam `shield` com grade
# maior (9x13 em vez de 7x9). Cores tiradas dos ícones (PixelLab, v11).
# ---------------------------------------------------------------------------

V11_HELD: dict[str, dict] = {
	# --- facas ---
	"rusty_dagger": {
		"kind": "dagger",
		"pal": {"a": "#b3a28e", "b": "#6e5c4a", "r": "#9a5430", "w": "#d8cbb6", "k": "#4a3a2c",
				"h": "#7a5236", "G": "#3b2a20"},
		"art": [
			"..w..",
			"..ab.",
			"..rb.",
			"..ab.",
			"..rb.",
			".kkk.",
			"..G..",
			"..h..",
		],
	},
	"iron_dagger": {
		"kind": "dagger",
		"pal": {"a": "#e2e6ea", "b": "#7c828c", "w": "#ffffff", "d": "#9aa0a8", "k": "#5c6068",
				"G": "#5a3e2c", "e": "#7a5236", "p": "#9aa0a8"},
		"art": [
			"..w..",
			"..wb.",
			"..ab.",
			"..ab.",
			"..ab.",
			"kdddk",
			"..G..",
			"..e..",
			"..p..",
		],
	},
	"shadow_fang": {
		"kind": "dagger",
		"pal": {"c": "#221a2e", "m": "#3e3052", "g": "#a050e0", "w": "#e8c8ff", "d": "#4a3a5e",
				"k": "#2a2236", "G": "#1a1420", "e": "#2a2236", "p": "#a050e0"},
		"art": [
			"...w.",
			"...g.",
			"..gm.",
			"..gm.",
			".gmc.",
			".gmc.",
			"kdddk",
			"..G..",
			"..e..",
			"..p..",
		],
	},
	# --- katanas (raras): lâmina de 2 px, curva (a ponta vai para trás) ---
	"ashigaru_katana": {
		"kind": "sword",
		"pal": {"a": "#dfe4ea", "b": "#868d97", "w": "#ffffff", "t": "#3a3236", "h": "#a02a2a",
				"x": "#2a1e1e", "G": "#2a1e1e"},
		"art": [
			"w....",
			"ab...",
			".ab..",
			".ab..",
			".ab..",
			"..ab.",
			"..ab.",
			"..ab.",
			"..ab.",
			"..ab.",
			".ttt.",
			"..G..",
			"..h..",
			"..x..",
			"..h..",
		],
	},
	"moonlit_katana": {
		"kind": "sword",
		"pal": {"a": "#eef6ff", "b": "#8aa8d0", "w": "#ffffff", "t": "#c0c8d8", "h": "#2a3a6a",
				"x": "#151c33", "G": "#151c33"},
		"art": [
			"w....",
			"ab...",
			".ab..",
			".ab..",
			".ab..",
			"..ab.",
			"..ab.",
			"..ab.",
			"..ab.",
			"..ab.",
			"..ab.",
			".ttt.",
			"..G..",
			"..h..",
			"..x..",
			"..h..",
		],
	},
	# --- espada longa (2 mãos) ---
	"knight_longsword": {
		"kind": "sword",
		"pal": {"a": "#e8ecf0", "b": "#a9b0ba", "c": "#6c727c", "w": "#ffffff", "d": "#d8a830",
				"k": "#8a6410", "G": "#24345e", "e": "#2a3a6a", "p": "#d8a830"},
		"art": [
			"...w...",
			"..wbc..",
			"..abc..",
			"..abc..",
			"..abc..",
			"..abc..",
			"..abc..",
			"..abc..",
			"..abc..",
			"..abc..",
			"..abc..",
			"..abc..",
			"..abc..",
			"..abc..",
			"..abc..",
			"..abc..",
			"kdddddk",
			"...G...",
			"...e...",
			"...e...",
			"..ppp..",
		],
	},
	# --- lanças: longas, empunhadura abaixo do meio ---
	"hunting_spear": {
		"kind": "spear",
		"pal": {"a": "#a8a496", "b": "#5e5c54", "l": "#b08a5a", "h": "#8a6440", "k": "#5a3e26", "G": "#3a2a1c"},
		"art": [
			"..a..",
			".aab.",
			".aab.",
			"..ab.",
			".lll.",
			"..h..",
			"..l..",
			"..h..",
			"..h..",
			"..h..",
			"..h..",
			"..h..",
			"..h..",
			"..h..",
			"..h..",
			"..h..",
			"..G..",
			"..G..",
			"..h..",
			"..h..",
			"..h..",
			"..h..",
			"..h..",
			"..h..",
			"..k..",
		],
	},
	"iron_spear": {
		"kind": "spear",
		"pal": {"a": "#e2e6ea", "b": "#8a9099", "w": "#ffffff", "c": "#5c6068", "h": "#5a4030",
				"k": "#3a2a1e", "G": "#2a1e16"},
		"art": [
			"..w..",
			"..ab.",
			".aab.",
			".aab.",
			".aab.",
			"..ab.",
			".ccc.",
			"..h..",
			"..h..",
			"..h..",
			"..h..",
			"..h..",
			"..h..",
			"..h..",
			"..h..",
			"..h..",
			"..h..",
			"..G..",
			"..G..",
			"..h..",
			"..h..",
			"..h..",
			"..h..",
			"..h..",
			"..h..",
			"..c..",
		],
	},
	"dragoon_spear": {
		"kind": "spear",
		"pal": {"r": "#d83a1a", "R": "#ffb040", "y": "#e8b840", "Y": "#8a6410", "h": "#7a1e1e",
				"k": "#4a1010", "G": "#2e0c0c"},
		"art": [
			"...R...",
			"..rRy..",
			"..rRy..",
			"..rRy..",
			"y.rRy.y",
			"yy.Y.yy",
			".yyYyy.",
			"...Y...",
			"...h...",
			"...h...",
			"...h...",
			"...h...",
			"...y...",
			"...h...",
			"...h...",
			"...h...",
			"...h...",
			"...G...",
			"...G...",
			"...h...",
			"...h...",
			"...h...",
			"...h...",
			"...h...",
			"...y...",
			"...Y...",
		],
	},
	# --- machados de 1 mão (menores que o Machado de Batalha) ---
	"hatchet": {
		"kind": "axe",
		"pal": {"h": "#7a5236", "k": "#4a3424", "a": "#c4c8cc", "m": "#8e949c", "b": "#5e646c",
				"w": "#eef2f6", "G": "#3a2a20", "e": "#3a2a20"},
		"art": [
			"..h...",
			"..hab.",
			"..hmaw",
			"..hmaw",
			"..hab.",
			"..h...",
			"..h...",
			"..k...",
			"..h...",
			"..G...",
			"..e...",
		],
	},
	"bearded_axe": {
		"kind": "axe",
		"pal": {"h": "#6e4e36", "k": "#4a3424", "a": "#c4c9ce", "m": "#8e949c", "b": "#5e646c",
				"w": "#eef2f6", "s": "#9aa0a8", "G": "#3a2a20", "e": "#3a2a20"},
		"art": [
			"..s.....",
			"..hmab..",
			"..hmaaw.",
			"..hmaaaw",
			"..h.baaw",
			"..h..baw",
			"..h...bw",
			"..h.....",
			"..k.....",
			"..h.....",
			"..h.....",
			"..G.....",
			"..e.....",
			"..s.....",
		],
	},
	"runic_axe": {
		"kind": "axe",
		"pal": {"a": "#5e6a80", "m": "#3a4254", "b": "#262c3a", "w": "#9adfff", "r": "#40e0ff",
				"h": "#6e4e36", "l": "#3a2a20", "s": "#8a94a8", "G": "#2a1e16", "e": "#2a1e16"},
		"art": [
			"..s.....",
			"..hmab..",
			"..hmaab.",
			"..hmarab",
			"..hmaraw",
			"..hmarab",
			"..hmaab.",
			"..hmab..",
			"..h.....",
			"..l.....",
			"..h.....",
			"..l.....",
			"..G.....",
			"..l.....",
			"..s.....",
		],
	},
	# --- varinhas: curtas, ponta para cima ---
	"apprentice_wand": {
		"kind": "wand",
		"pal": {"C": "#ffffff", "c": "#a8e8ff", "h": "#b8966a", "k": "#7a5a3a", "g": "#6aa040", "G": "#5a3e26"},
		"art": [
			".C.",
			"cCc",
			".k.",
			"gh.",
			".h.",
			".h.",
			".h.",
			".G.",
			".h.",
			".k.",
		],
	},
	"ember_wand": {
		"kind": "wand",
		"pal": {"F": "#ffe070", "f": "#ff8a1a", "r": "#c83a10", "y": "#e8b840", "h": "#7a2a1e",
				"k": "#4a1610", "G": "#2e0c08"},
		"art": [
			".F.",
			"fFf",
			"rfr",
			"yry",
			".h.",
			".h.",
			".h.",
			".h.",
			".G.",
			".h.",
			".y.",
		],
	},
	"void_wand": {
		"kind": "wand",
		"pal": {"v": "#6a2ab8", "V": "#d0a0ff", "x": "#0c0814", "h": "#2a2236", "k": "#15101c", "G": "#0c0814"},
		"art": [
			".vvv.",
			"vxVxv",
			"vxxxv",
			".vvv.",
			"..h..",
			"..h..",
			"..h..",
			"..h..",
			"..G..",
			"..h..",
			"..k..",
		],
	},
	# --- martelos de 2 mãos: cabeça pesada, cabo longo ---
	"war_maul": {
		"kind": "hammer",
		"pal": {"w": "#8a6644", "v": "#674a30", "i": "#6e7278", "I": "#a4a8ae", "h": "#7a5236",
				"k": "#4a3424", "G": "#3a2a1c"},
		"art": [
			"IwvwvwI",
			"iwvwvwi",
			"IwvwvwI",
			"iwvwvwi",
			"IwvwvwI",
			"...h...",
			"...h...",
			"...k...",
			"...h...",
			"...h...",
			"...h...",
			"...h...",
			"...k...",
			"...h...",
			"...h...",
			"...G...",
			"...G...",
			"...h...",
			"...h...",
			"...k...",
		],
	},
	"iron_warhammer": {
		"kind": "hammer",
		"pal": {"a": "#c4c8cc", "A": "#eef2f6", "m": "#8e949c", "b": "#5e646c", "s": "#9aa0a8",
				"h": "#4a4e54", "k": "#2e3238", "l": "#5a3e2c", "G": "#2a1e16"},
		"art": [
			"...s...",
			"bmAAAmb",
			"bmaaamb",
			"bmaaamb",
			"bmaaamb",
			"..kkk..",
			"...h...",
			"...h...",
			"...h...",
			"...h...",
			"...h...",
			"...h...",
			"...h...",
			"...l...",
			"...l...",
			"...G...",
			"...G...",
			"...l...",
			"...l...",
			"...k...",
		],
	},
	"thunder_hammer": {
		"kind": "hammer",
		"pal": {"y": "#f0c850", "Y": "#8a6410", "a": "#d8dde2", "b": "#7a8494", "c": "#7fd8ff",
				"C": "#ffffff", "h": "#3a4a6a", "k": "#1e2840", "G": "#141c30"},
		"art": [
			"YyyyyyY",
			"aacCaab",
			"aaaCcab",
			"aacCaab",
			"aaaCcab",
			"YyyyyyY",
			"...Y...",
			"...h...",
			"...h...",
			"...h...",
			"...y...",
			"...h...",
			"...h...",
			"...h...",
			"...h...",
			"...G...",
			"...G...",
			"...h...",
			"...h...",
			"...y...",
		],
	},
	# --- escudos pesados (9x13, maiores que os 7x9 dos escudos) ---
	"tower_shield": {
		"kind": "shield",
		"pal": {"a": "#a4aab2", "A": "#d0d6dc", "b": "#6e747c", "c": "#464a52", "v": "#eef2f6",
				"G": "#a4aab2", "y": "#3a3e44", "z": "#2e3238", "t": "#3a2a1c"},
		"art": [
			"ccccccccc",
			"cAaAaAabc",
			"cvaAaAavc",
			"cAaAaAabc",
			"cAaAaAabc",
			"cAaAaAabc",
			"cvaAGAavc",
			"cAaAaAabc",
			"cAaAaAabc",
			"cAaAaAabc",
			"cvaAaAavc",
			"cAaAaAabc",
			"ccccccccc",
		],
		"back": [
			"ccccccccc",
			"czyzyzyzc",
			"czyzyzyzc",
			"czyzyzyzc",
			"ctttttttc",
			"czyzyzyzc",
			"czyzGzyzc",
			"czyzyzyzc",
			"ctttttttc",
			"czyzyzyzc",
			"czyzyzyzc",
			"czyzyzyzc",
			"ccccccccc",
		],
		"side": [
			"cAAc",
			"cabA",
			"cabA",
			"cvbA",
			"cabA",
			"cabA",
			"cGbA",
			"cabA",
			"cabA",
			"cvbA",
			"cabA",
			"cabA",
			"cAAc",
		],
	},
	"bastion_shield": {
		"kind": "shield",
		"pal": {"a": "#b4bac2", "A": "#e0e4ea", "b": "#6e747c", "y": "#e8b840", "Y": "#8a6410",
				"c": "#5e646c", "C": "#eef2f6", "G": "#5e646c", "z": "#3a3e44", "w": "#4a4e54", "t": "#3a2a1c"},
		"art": [
			"YyyyyyyyY",
			"yAAAyaaby",
			"yAaayaaby",
			"yAacCcaby",
			"yyycGcyyy",
			"yAacccaby",
			"yAaayaaby",
			"yAaayaaby",
			".yaayaby.",
			".yaayaby.",
			"..yayby..",
			"...yyy...",
			"....Y....",
		],
		"back": [
			"YyyyyyyyY",
			"yzzzwzzzy",
			"yzzzwzzzy",
			"yttttttty",
			"yzzzGzzzy",
			"yttttttty",
			"yzzzwzzzy",
			"yzzzwzzzy",
			".yzzwzzy.",
			".yzzwzzy.",
			"..yzwzy..",
			"...yyy...",
			"....Y....",
		],
		"side": [
			"Yyy.",
			"yaAy",
			"yaAy",
			"yaCy",
			"yGCy",
			"yaCy",
			"yaAy",
			"yaAy",
			"yaAy",
			".yAy",
			".yAy",
			"..yy",
			"..Y.",
		],
	},
	# --- focos mágicos (mão esquerda; `G` = onde fica a mão) ---
	"apprentice_tome": {
		"kind": "focus",
		"pal": {"b": "#8a5a34", "B": "#5e3a20", "y": "#ffd84a", "p": "#e8dcc0", "G": "#8a5a34"},
		"art": [
			"BbbbbB",
			"Bbbybb",
			"Bbyyyb",
			"Bbbybb",
			"BbbGbb",
			"Bbbbbb",
			"pppppp",
		],
	},
	"necro_tome": {
		"kind": "focus",
		"pal": {"b": "#2e2a36", "B": "#16141c", "s": "#d0e8d8", "x": "#3fc060", "p": "#bfb8a0", "G": "#2e2a36"},
		"art": [
			"BbbbbB",
			"Bbsssb",
			"Bbxsxb",
			"Bbbsbb",
			"BbbGbb",
			"Bbbbbb",
			"pppppp",
		],
	},
	"frost_orb": {
		"kind": "focus",
		"pal": {"b": "#2a6aa0", "c": "#6fc8f4", "C": "#d0f4ff", "W": "#ffffff", "G": "#6fc8f4"},
		"art": [
			".bccb.",
			"bcCWCc",
			"bcCCcb",
			"bccGcb",
			".bccb.",
			"..bb..",
		],
	},
	"ember_stone": {
		"kind": "focus",
		"pal": {"d": "#3a2a26", "r": "#5a443a", "o": "#ff8a1a", "O": "#ffd060", "G": "#5a443a"},
		"art": [
			".rrd.",
			"rodrd",
			"rrOod",
			"dGrod",
			".ddd.",
		],
	},
	"sun_relic": {
		"kind": "focus",
		"pal": {"y": "#ffd84a", "Y": "#c8901a", "o": "#fff4b0", "r": "#d83a1a", "G": "#c8901a"},
		"art": [
			"y..y..y",
			".yYyYy.",
			"..YoY..",
			"yyoroyy",
			"..YoY..",
			".yYGYy.",
			"y..y..y",
		],
	},
}
# Faca na mão esquerda (dual wield): mesma arte, `kind` dagger_off.
for _did in ("rusty_dagger", "iron_dagger", "shadow_fang"):
	V11_HELD[_did + "_off"] = {**V11_HELD[_did], "kind": "dagger_off"}
WEAPONS.update(V11_HELD)

# v14 (Agente G) — martelo de UMA mão (`mace`): menor que os de duas mãos
# (cabeça 5x4, cabo curto), mesma pegada/ângulos do `hammer`. Sem PixelLab.
# Sheets: `python tools/build_weapons_v11.py <outfit> iron_mace`; as
# variações por cor saem do build_item_variants.py (base iron_mace).
V14_HELD: dict[str, dict] = {
	"iron_mace": {
		"kind": "hammer",
		"pal": {"a": "#c4c8cc", "A": "#eef2f6", "m": "#8e949c", "b": "#5e646c", "s": "#9aa0a8",
				"k": "#2e3238", "l": "#6a4a32", "h": "#4a4e54", "G": "#2a1e16"},
		"art": [
			"..s..",
			"bmAmb",
			"bmamb",
			"bmamb",
			"bmamb",
			".kkk.",
			"..h..",
			"..l..",
			"..l..",
			"..G..",
			"..l..",
			"..k..",
		],
	},
}
WEAPONS.update(V14_HELD)


# Mão e orientação por tipo. idle = ângulo fixo (andar/parado) por direção;
# follow = animações em que a arma segue o antebraço.
KINDS = {
	"sword": {"hand": "r", "idle": {"south": DOWN, "east": DOWN_RIGHT, "north": DOWN}, "follow": {"slash", "cast", "death"}},
	"axe": {"hand": "r", "idle": {"south": UP, "east": UP_RIGHT, "north": UP}, "follow": {"slash", "death"}},
	"staff": {"hand": "r", "idle": {"south": UP, "east": UP, "north": UP}, "follow": {"slash", "death"}},
	"bow": {"hand": "l", "idle": {"south": UP, "east": UP, "north": UP}, "follow": set()},
	"shield": {"hand": "l", "idle": {"south": UP, "east": UP, "north": UP}, "follow": set()},
	# v11
	"dagger": {"hand": "r", "idle": {"south": DOWN, "east": DOWN_RIGHT, "north": DOWN}, "follow": {"slash", "cast", "death"}},
	"dagger_off": {"hand": "l", "idle": {"south": DOWN, "east": DOWN_RIGHT, "north": DOWN}, "follow": {"slash", "death"}},
	"spear": {"hand": "r", "idle": {"south": UP, "east": UP, "north": UP}, "follow": {"slash", "death"}},
	"wand": {"hand": "r", "idle": {"south": UP, "east": UP_RIGHT, "north": UP}, "follow": {"slash", "cast", "death"}},
	"hammer": {"hand": "r", "idle": {"south": UP, "east": UP_RIGHT, "north": UP}, "follow": {"slash", "death"}},
	"focus": {"hand": "l", "idle": {"south": UP, "east": UP, "north": UP}, "follow": set()},
}
# Camada de trás do corpo, por mão: direita só no norte; esquerda no norte e no
# leste (do lado de lá do corpo).
BACK_DIRS = {"r": {"north"}, "l": {"north", "east"}}
DEATH_DROP_FRAME = 3   # a partir deste quadro da morte a arma fica deitada
SHIELD_SIDE_OVERLAP = 1  # px do escudo de lado que ficam atrás do peito
BOW_NORTH_CANT = -35   # arco inclinado (graus) no tiro para o norte com os braços erguidos
BOW_NORTH_DX = -2      # e deslocado para a esquerda, para sair de trás da cabeça
STRING_MAX_PULL = 9.0  # px máximos que a corda estica
FRONT_Z = 40
BACK_Z = -1


def _hex(c: str) -> tuple[int, int, int, int]:
	c = c.lstrip("#")
	return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16), 255)


def grid_image(rows: list[str], pal: dict[str, str]) -> tuple[Image.Image, tuple[int, int]]:
	"""Grade -> imagem RGBA (com 1 px de margem para o contorno) + ponto da
	empunhadura (centro dos pixels G)."""
	w = max(len(r) for r in rows)
	img = Image.new("RGBA", (w + 2, len(rows) + 2))
	gs = []
	for y, row in enumerate(rows):
		for x, ch in enumerate(row):
			if ch == ".":
				continue
			if ch == "G":
				gs.append((x, y))
			img.putpixel((x + 1, y + 1), _hex(pal[ch]))
	if not gs:
		gs = [(w // 2, len(rows) // 2)]
	gx = int(math.floor(sum(p[0] for p in gs) / len(gs) + 0.5))
	gy = int(math.floor(sum(p[1] for p in gs) / len(gs) + 0.5))
	return img, (gx + 1, gy + 1)


def outline(img: Image.Image, color: str = OUTLINE) -> Image.Image:
	"""Contorno de 1 px (vizinhança 4) em volta dos pixels opacos."""
	out = img.copy()
	src = img.load()
	dst = out.load()
	w, h = img.size
	col = _hex(color)
	for y in range(h):
		for x in range(w):
			if src[x, y][3]:
				continue
			for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
				nx, ny = x + dx, y + dy
				if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3]:
					dst[x, y] = col
					break
	return out


def rotate(img: Image.Image, grip: tuple[int, int], angle: float,
		   points: list[tuple[float, float]] | None = None):
	"""Gira em torno da empunhadura (sentido horário, graus). 90/180/270 são
	exatos; os outros usam amostragem 4x4 com voto da cor. Devolve imagem,
	empunhadura na imagem nova e os `points` (px da grade) já girados."""
	angle %= 360
	w, h = img.size
	r = int(math.ceil(math.hypot(w, h))) + 2
	size = 2 * r + 1
	out = Image.new("RGBA", (size, size))
	a = math.radians(angle)
	ca, sa = math.cos(a), math.sin(a)
	src = img.load()
	exact = abs(angle % 90) < 1e-6
	samples = [(0.5, 0.5)] if exact else [((i + 0.5) / 4, (j + 0.5) / 4) for i in range(4) for j in range(4)]
	gx, gy = grip
	for oy in range(size):
		for ox in range(size):
			votes: dict = {}
			for sx, sy in samples:
				dx = ox + sx - (r + 0.5)
				dy = oy + sy - (r + 0.5)
				# inversa da rotação horária (tela: y para baixo)
				ux = dx * ca + dy * sa
				uy = -dx * sa + dy * ca
				px = int(math.floor(gx + 0.5 + ux))
				py = int(math.floor(gy + 0.5 + uy))
				c = src[px, py] if 0 <= px < w and 0 <= py < h else (0, 0, 0, 0)
				votes[c] = votes.get(c, 0) + 1
			best = max(votes.items(), key=lambda kv: kv[1])[0]
			if not exact and best[3] == 0:
				# vazio venceu: mantém traço fino se ao menos 6/16 amostras forem cor
				solid = [(n, c) for c, n in votes.items() if c[3] > 0]
				if solid and sum(n for n, _ in solid) >= 6:
					best = max(solid)[1]
			if best[3]:
				out.putpixel((ox, oy), best)
	moved = []
	for px, py in points or []:
		dx, dy = px - gx, py - gy
		moved.append((r + dx * ca - dy * sa, r + dx * sa + dy * ca))
	return out, (r, r), moved


def _view_art(wdef: dict, view: str) -> list[str]:
	if wdef["kind"] == "shield":
		return wdef["art"] if view == "south" else wdef["back"] if view == "north" else wdef["side"]
	if wdef["kind"] == "bow" and view == "north":
		# de costas a mão esquerda fica à esquerda da tela: arco espelhado.
		w = max(len(r) for r in wdef["art"])
		return [row.ljust(w, ".")[::-1] for row in wdef["art"]]
	return wdef["art"]


def _bow_nocks(rows: list[str]) -> list[tuple[float, float]]:
	"""Pontas do arco onde a corda prende (px da imagem da grade, com margem):
	1ª e última linha, no pixel mais perto do lado da corda."""
	w = max(len(r) for r in rows)
	gxs = [x for r in rows for x, ch in enumerate(r) if ch == "G"]
	string_left = sum(gxs) / max(1, len(gxs)) > (w - 1) / 2  # empunhadura à direita -> corda à esquerda
	out = []
	for y in (0, len(rows) - 1):
		xs = [x for x, ch in enumerate(rows[y]) if ch != "."]
		out.append(((min(xs) if string_left else max(xs)) + 1, y + 1))  # +1: margem da grid_image
	return out


class Hands:
	def __init__(self, path: str = HANDS_PATH):
		with open(path, encoding="utf-8") as fh:
			self.data = json.load(fh)

	def get(self, anim: str, d: str, i: int, frame: Image.Image, rot: Image.Image) -> dict | None:
		key = f"{anim}/{d}/{i}"
		if key in self.data:
			return self.data[key]
		# Sem medida: interpola entre os quadros medidos mais próximos.
		prev = next((self.data[f"{anim}/{d}/{j}"] for j in range(i - 1, -1, -1) if f"{anim}/{d}/{j}" in self.data), None)
		nxt = next((self.data[f"{anim}/{d}/{j}"] for j in range(i + 1, i + 4) if f"{anim}/{d}/{j}" in self.data), None)
		if prev and nxt:
			return {"size": prev["size"], "r": [(a + b) / 2 for a, b in zip(prev["r"], nxt["r"])],
					"l": [(a + b) / 2 for a, b in zip(prev["l"], nxt["l"])]}
		base = self.data.get(f"rot/{d}/0")
		if base is None or frame.getbbox() is None or rot.getbbox() is None:
			return None
		# Sem medida: a rotação deslocada pelo bbox do corpo (centro x, topo).
		fb, rb = frame.getbbox(), rot.getbbox()
		fx = (fb[0] + fb[2]) / 2 - frame.width / 2
		rx = (rb[0] + rb[2]) / 2 - rot.width / 2
		dx = fx - rx
		dy = (fb[1] - frame.height / 2) - (rb[1] - rot.height / 2)
		off_x = frame.width / 2 - base["size"] / 2 + dx
		off_y = frame.height / 2 - base["size"] / 2 + dy
		shift = lambda pts: [pts[k] + (off_x if k % 2 == 0 else off_y) for k in range(6)]
		return {"size": frame.width, "r": shift(base["r"]), "l": shift(base["l"])}


# ---------------------------------------------------------------------------
# Ângulos
# ---------------------------------------------------------------------------

def _forearm_angle(hand: list[float]) -> float | None:
	_, _, ex, ey, wx, wy = hand
	vx, vy = wx - ex, wy - ey
	if math.hypot(vx, vy) < 1.5:
		return None
	return math.degrees(math.atan2(vx, -vy)) % 360  # 0 = cima, horário


def _adiff(a: float, b: float) -> float:
	"""Diferença angular a - b em (-180, 180]."""
	return (a - b + 180.0) % 360.0 - 180.0


def _circ_mean(pairs: list[tuple[float, float]]) -> float:
	x = sum(w * math.sin(math.radians(a)) for a, w in pairs)
	y = sum(w * math.cos(math.radians(a)) for a, w in pairs)
	return math.degrees(math.atan2(x, y)) % 360


def plan_angles(game: str, d: str, hands: list[dict | None], hand_key: str, wkind: str) -> list[float]:
	"""Ângulo da arma em cada quadro de uma animação/direção."""
	kind = KINDS[wkind]
	idle = kind["idle"][d]
	n = len(hands)
	if wkind in ("bow", "shield"):
		out = [float(UP)] * n
		if wkind == "bow" and game == "shoot" and d == "north":
			for i, h in enumerate(hands):
				if h and h["l"][5] < h["l"][1]:  # pulso acima do ombro: braços erguidos
					out[i] = float(BOW_NORTH_CANT % 360)
		return out
	if game not in kind["follow"]:
		return [float(idle)] * n
	raw: list[float] = []
	last = float(idle)
	for h in hands:
		a = _forearm_angle(h[hand_key]) if h else None
		last = a if a is not None else last
		raw.append(last)
	if game == "slash" and d == "east" and n > 1:
		# 1º quadro: no meio entre a pose parada e o quadro 1, pela frente.
		raw[0] = (idle + _adiff(raw[1], idle) / 2.0) % 360
	smooth = []
	for i in range(n):
		if 0 < i < n - 1:
			smooth.append(_circ_mean([(raw[i - 1], 1.0), (raw[i], 2.0), (raw[i + 1], 1.0)]))
		else:
			smooth.append(raw[i])
	out = []
	prev = None
	for i, a in enumerate(smooth):
		q = (round(a / STEP) * STEP) % 360
		if prev is not None and abs(_adiff(a, prev)) < HYSTERESIS:
			q = prev
		if game == "death" and i >= DEATH_DROP_FRAME:
			q = float(RIGHT)  # caído: a arma fica deitada no chão
		out.append(q)
		prev = q
	return out


# ---------------------------------------------------------------------------
# Colagem
# ---------------------------------------------------------------------------

def _line(img: Image.Image, a: tuple[int, int], b: tuple[int, int], col: tuple) -> None:
	x0, y0 = a
	x1, y1 = b
	dx, dy = abs(x1 - x0), -abs(y1 - y0)
	sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
	err = dx + dy
	while True:
		if 0 <= x0 < img.width and 0 <= y0 < img.height:
			img.putpixel((x0, y0), col)
		if x0 == x1 and y0 == y1:
			break
		e2 = 2 * err
		if e2 >= dy:
			err += dy
			x0 += sx
		if e2 <= dx:
			err += dx
			y0 += sy


def _body_front(frame: Image.Image, y: float) -> int | None:
	"""x mais à direita do corpo (vista leste) perto da altura y."""
	px = frame.load()
	best = None
	for yy in range(int(y) - 3, int(y) + 4):
		if not 0 <= yy < frame.height:
			continue
		for x in range(frame.width - 1, -1, -1):
			if px[x, yy][3]:
				best = x if best is None else max(best, x)
				break
	return best


def place(frame: Image.Image, wdef: dict, view: str, h: dict, hand_key: str, angle: float,
		  game: str, other: dict | None = None) -> Image.Image:
	"""Camada do tamanho do quadro com a arma na mão."""
	wkind = wdef["kind"]
	rows = _view_art(wdef, view)
	img, grip = grid_image(rows, wdef["pal"])
	sx, sy, ex, ey, wx, wy = h[hand_key]
	fx, fy = wx - ex, wy - ey
	n = math.hypot(fx, fy) or 1.0
	hx, hy = wx + fx / n * 1.0, wy + fy / n * 1.0  # punho = um pouco além do pulso
	if wkind in ("shield", "focus"):
		hx, hy = wx, wy
		if view == "east":  # escudo/foco de lado: encostado na frente do peito (senão o corpo esconde)
			front = _body_front(frame, wy)
			if front is not None:  # coluna 0 do escudo encostada atrás da frente do peito
				hx = front - SHIELD_SIDE_OVERLAP + (grip[0] - 1)
	if wkind == "bow" and view == "north" and angle % 360 != 0:
		hx += BOW_NORTH_DX
	nocks = _bow_nocks(rows) if wkind == "bow" else []
	rimg, (rgx, rgy), pts = rotate(img, grip, angle, nocks)
	rimg = outline(rimg)
	ox, oy = int(math.floor(hx)) - rgx, int(math.floor(hy)) - rgy
	out = Image.new("RGBA", frame.size)
	out.paste(rimg, (ox, oy), rimg)  # recorta na borda
	if wkind == "bow" and len(pts) == 2:
		_draw_string(out, wdef, [(ox + p[0], oy + p[1]) for p in pts], (ox + rgx, oy + rgy),
					 other if game == "shoot" else None)
	return out


def _draw_string(out: Image.Image, wdef: dict, nocks: list[tuple[float, float]], grip: tuple[int, int],
				 puller: dict | None) -> None:
	"""Corda do arco: reta entre as pontas, ou em V até a mão que puxa."""
	col = _hex(wdef["pal"]["s"])
	(tx, ty), (bx, by) = nocks
	t = (int(math.floor(tx)), int(math.floor(ty)))
	b = (int(math.floor(bx)), int(math.floor(by)))
	pull = None
	if puller is not None:
		px, py = puller["r"][4], puller["r"][5]
		lx, ly = bx - tx, by - ty
		ln = math.hypot(lx, ly) or 1.0
		nx, ny = -ly / ln, lx / ln  # normal da corda
		side_grip = (grip[0] - tx) * nx + (grip[1] - ty) * ny
		dist = (px - tx) * nx + (py - ty) * ny
		along = ((px - tx) * lx + (py - ty) * ly) / ln
		if side_grip != 0 and dist * side_grip < 0 and 1.5 <= abs(dist) and 0 <= along <= ln:
			k = min(abs(dist), STRING_MAX_PULL) / abs(dist)
			fx_, fy_ = tx + lx / ln * along, ty + ly / ln * along
			pull = (int(math.floor(fx_ + (px - fx_) * k)), int(math.floor(fy_ + (py - fy_) * k)))
	if pull is None:
		_line(out, t, b, col)
	else:
		_line(out, t, pull, col)
		_line(out, pull, b, col)


def _anim_key(folder_name: str) -> tuple[str, str]:
	"""'slash2-00381b23' -> ('slash2', 'slash')."""
	name = re.sub(r"-[0-9a-f]{8}$", "", folder_name)
	return name, re.sub(r"(_skel)?\d*$", "", name.lower())


def _save(img: Image.Image, path: str) -> None:
	os.makedirs(os.path.dirname(path), exist_ok=True)
	img.save(path)


def add_held_items(folder: str, meta: dict, only: list[str] | None = None) -> None:
	"""Escreve cada arma/escudo como item (frente + atrás) na pasta do outfit e
	acrescenta as entradas em meta["items"]. Antes, aplica `fix_worn_items`."""
	fix_worn_items(folder, meta)
	hands = Hands()
	bare = os.path.join(folder, "bare")
	rots = {d: Image.open(os.path.join(bare, "rotations", d + ".png")).convert("RGBA") for d in DIRS}
	anim_root = os.path.join(bare, "animations")
	anims = sorted(os.listdir(anim_root)) if os.path.isdir(anim_root) else []
	# quadros do corpo: (rel, d, frame, hands, game) agrupados por animação/direção
	groups: list[tuple[str, str, list]] = []
	for d in DIRS:
		groups.append(("walk", d, [(os.path.join("rotations", d + ".png"), rots[d], hands.get("rot", d, 0, rots[d], rots[d]))]))
	for an in anims:
		pl_name, game = _anim_key(an)
		for d in sorted(os.listdir(os.path.join(anim_root, an))):
			if d not in DIRS:
				continue
			files = sorted(f for f in os.listdir(os.path.join(anim_root, an, d)) if f.endswith(".png"))
			seq = []
			for i, f in enumerate(files):
				frame = Image.open(os.path.join(anim_root, an, d, f)).convert("RGBA")
				seq.append((os.path.join("animations", an, d, f), frame, hands.get(pl_name, d, i, frame, rots[d])))
			groups.append((game, d, seq))
	for name, wdef in WEAPONS.items():
		if only and name not in only:
			continue
		kind = KINDS[wdef["kind"]]
		hand_key = kind["hand"]
		layers = {"front": os.path.join(folder, "items", f"held-{name}"),
				  "back": os.path.join(folder, "items", f"held-{name}-back")}
		for game, d, seq in groups:
			angles = plan_angles(game, d, [h for _, _, h in seq], hand_key, wdef["kind"])
			side = "back" if d in BACK_DIRS[hand_key] else "front"
			for (rel, frame, h), angle in zip(seq, angles):
				empty = Image.new("RGBA", frame.size)
				layer = empty if h is None else place(frame, wdef, d, h, hand_key, angle, game, h)
				_save(layer if side == "front" else empty, os.path.join(layers["front"], rel))
				_save(layer if side == "back" else empty, os.path.join(layers["back"], rel))
		meta.setdefault("items", []).append({
			"item_id": f"held-{name}", "slot": "held", "name": name, "worn": True,
			"folder": f"items/held-{name}", "back_folder": f"items/held-{name}-back",
			"z": FRONT_Z, "back_z": BACK_Z, "drawn": True,
		})


# ---------------------------------------------------------------------------
# Retoques de itens vestidos (gorro de couro, manto sombrio)
# ---------------------------------------------------------------------------

CAP_RAMP = ["#3a2a1e", "#503b2a", "#664c34", "#7c5e40", "#93714c"]
CAP_BRIM = "#a8875c"
ROBE_RAMP = ["#100f1a", "#22222b", "#2a2833", "#353439"]  # tons do manto (contorno -> claro)
ROBE_BAND = {"south": 1, "east": 5, "north": 6}  # linhas a partir do topo da túnica trocadas pelo recorte dela


def _lum(c: tuple) -> float:
	return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def _frames_of(item_dir: str) -> list[str]:
	out = []
	for root, _, files in os.walk(item_dir):
		for f in files:
			if f.endswith(".png"):
				out.append(os.path.relpath(os.path.join(root, f), item_dir))
	return sorted(out)


def _view_of(rel: str) -> str:
	parts = rel.replace("\\", "/").split("/")
	return parts[-1][:-4] if parts[0] == "rotations" else parts[-2]


def fix_leather_cap(img: Image.Image) -> Image.Image:
	"""Gorro de couro: só a copa (sem as abas que descem como cabelo),
	recolorido para couro, com a aba clara e contorno."""
	if img.getbbox() is None:
		return img
	src = img.load()
	w, h = img.size
	widths = {y: sum(1 for x in range(w) if src[x, y][3]) for y in range(h)}
	maxw = max(widths.values())
	crown = [y for y, n in widths.items() if n >= math.ceil(0.75 * maxw)]
	brim = max(crown)
	cols = sorted({src[x, y][:3] for y in range(h) for x in range(w) if src[x, y][3] and y <= brim}, key=_lum)
	remap = {c: _hex(CAP_RAMP[min(len(CAP_RAMP) - 1, i * len(CAP_RAMP) // max(1, len(cols)))]) for i, c in enumerate(cols)}
	out = Image.new("RGBA", img.size)
	dst = out.load()
	for y in range(min(brim + 1, h)):
		for x in range(w):
			if src[x, y][3]:
				dst[x, y] = remap[src[x, y][:3]]
	xs = [x for x in range(w) if src[x, brim][3]]
	for x in range(min(xs) - 1, max(xs) + 2):  # aba: faixa clara 1 px mais larga
		if 0 <= x < w:
			dst[x, brim] = _hex(CAP_BRIM)
	return outline(out)


def fix_shadow_robe(img: Image.Image, tunic: Image.Image | None, view: str,
					body: Image.Image | None = None) -> Image.Image:
	"""Manto sombrio sem capuz: na faixa dos ombros (as primeiras linhas a
	partir do topo da túnica; mais funda de costas e de lado, onde o capuz
	caído aparece) o manto ganha o recorte da túnica, recolorido com os tons
	do manto. Também troca o forro turquesa da gola por tom escuro."""
	if img.getbbox() is None or tunic is None or tunic.getbbox() is None:
		return img
	out = img.copy()
	src = img.load()
	dst = out.load()
	tun = tunic.load()
	w, h = img.size
	top = tunic.getbbox()[1]
	band = top + ROBE_BAND.get(view, 1)
	tcols = sorted({tun[x, y][:3] for y in range(top, min(band, h)) for x in range(w) if tun[x, y][3]}, key=_lum)
	ramp = [_hex(c) for c in ROBE_RAMP]
	remap = {c: ramp[0] if i == 0 else ramp[min(len(ramp) - 1, 1 + (i - 1) * (len(ramp) - 1) // max(1, len(tcols) - 1))]
			 for i, c in enumerate(tcols)}
	# coluna da cabeça/pescoço (onde fica o capuz): largura do corpo nu logo acima da túnica
	c0, c1 = 0, w - 1
	if body is not None:
		bpx = body.load()
		xs = [x for y in range(max(0, top - 4), top) for x in range(w) if bpx[x, y][3]]
		if xs:
			c0, c1 = min(xs) - 2, max(xs) + 2
	for y in range(min(band, h)):
		for x in range(w):
			t = tun[x, y]
			if t[3]:
				keep = src[x, y]
				# mantém os detalhes claros do manto (laço da frente) dentro do recorte
				dst[x, y] = keep if keep[3] and _lum(keep) > 150 else remap[t[:3]]
			elif not (c0 <= x <= c1):
				dst[x, y] = src[x, y]  # manga (fora da coluna da cabeça/pescoço): fica
			else:
				dst[x, y] = (0, 0, 0, 0)
	dark = _hex(ROBE_RAMP[1])
	for y in range(h):
		for x in range(w):
			r, g, b, a = dst[x, y]
			if a and b > r + 20 and g > r + 10:  # forro turquesa da gola/capuz
				dst[x, y] = dark
	return out


def fix_bare_shoot_north(folder: str, hair_folder: str | None) -> None:
	"""O corpo nu do PixelLab tem um traço fino (flecha) acima da cabeça no
	tiro para o norte. Apaga, no `bare/`, as linhas finas (<= 2 px) acima do
	topo do cabelo do mesmo quadro (o cabelo/elmo cobre o resto). Idempotente."""
	root = os.path.join(folder, "bare", "animations")
	if not hair_folder or not os.path.isdir(root):
		return
	for an in os.listdir(root):
		if _anim_key(an)[1] != "shoot":
			continue
		d_dir = os.path.join(root, an, "north")
		if not os.path.isdir(d_dir):
			continue
		for f in sorted(os.listdir(d_dir)):
			hp = os.path.join(folder, hair_folder, "animations", an, "north", f)
			if not f.endswith(".png") or not os.path.exists(hp):
				continue
			hair = Image.open(hp).convert("RGBA").getbbox()
			path = os.path.join(d_dir, f)
			img = Image.open(path).convert("RGBA")
			px = img.load()
			changed = False
			for y in range(hair[1] if hair else 0):
				xs = [x for x in range(img.width) if px[x, y][3]]
				if 0 < len(xs) <= 2:
					for x in xs:
						px[x, y] = (0, 0, 0, 0)
					changed = True
			if changed:
				img.save(path)


def fix_worn_items(folder: str, meta: dict) -> None:
	"""Reescreve leather_cap e shadow_robe em `items/<pasta>-v6` (o original do
	ZIP fica intacto; rodar de novo dá o mesmo resultado) e tira o traço acima
	da cabeça do corpo nu no tiro para o norte."""
	by_name = {it["name"]: it for it in meta.get("items", [])}
	tunic = by_name.get("tunic")
	fix_bare_shoot_north(folder, by_name.get("hair", {}).get("folder"))
	for name in ("leather_cap", "shadow_robe"):
		it = by_name.get(name)
		if it is None:
			continue
		src_rel = re.sub(r"-v6$", "", it["folder"])
		src_dir = os.path.join(folder, src_rel)
		dst_dir = os.path.join(folder, src_rel + "-v6")
		if not os.path.isdir(src_dir):
			continue
		if os.path.isdir(dst_dir):
			shutil.rmtree(dst_dir)
		for rel in _frames_of(src_dir):
			img = Image.open(os.path.join(src_dir, rel)).convert("RGBA")
			if name == "leather_cap":
				new = fix_leather_cap(img)
			else:
				tp = os.path.join(folder, tunic["folder"], rel) if tunic else ""
				tun = Image.open(tp).convert("RGBA") if tp and os.path.exists(tp) else None
				bp = os.path.join(folder, "bare", rel)
				body = Image.open(bp).convert("RGBA") if os.path.exists(bp) else None
				new = fix_shadow_robe(img, tun, _view_of(rel), body)
			_save(new, os.path.join(dst_dir, rel))
		it["folder"] = src_rel + "-v6"
