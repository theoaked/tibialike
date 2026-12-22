# Créditos de arte

O visual do jogo vem de:

- **Personagens animados**: camadas **LPC (Liberated Pixel Cup)** —
  CC-BY-SA 3.0 / GPL 3.0 / OGA-BY 3.0 (licença aprovada pelo usuário na
  rodada v3). **Atribuição obrigatória**: ver a seção "LPC" abaixo e a lista
  completa por arquivo em [`lpc/CREDITS_LPC.md`](lpc/CREDITS_LPC.md).
- **Player (paper doll das 3 classes)**: arte própria gerada com **PixelLab**
  (pixellab.ai) na conta do dono do projeto, em 2026-12-22 — corpo base,
  roupas, cabelo, armaduras e elmos (`chars/plb_*.png`, personagem
  `5c623572-6924-4f41-8df4-4c3e10168332`), montados por
  `tools/build_pixellab.py`. Uso sujeito aos termos de serviço do PixelLab
  (https://pixellab.ai/termsofservice). Armas, arcos e escudos dessas sheets
  são pixel art desenhada à mão no próprio projeto (`tools/pixellab_held.py`,
  CC0), posicionada pela mão medida com o `estimate_skeleton` do PixelLab.
- **Ícones de itens e de magias** (44 + 17): arte própria gerada com
  **PixelLab** em 2026-12-22 (rodada v5) — ver a seção "Ícones (rodada v5)".
- **NPCs, mobs e chefes (v5)**: arte própria gerada com **PixelLab** na
  mesma conta, em 2026-12-22 — `chars/pl_npc_*.png` (6 NPCs) e
  `chars/pl_mob_*.png` (14 mobs/chefes), montadas por
  `tools/build_pixellab.py`. Mesmos termos de serviço do PixelLab.
- **Mapa, projéteis e mobs sem LPC**: **um pack CC0**
  (Dungeon Crawl Stone Soup) + alguns desenhos **procedurais**.
- **Interface (tema medieval)**: fontes **SIL OFL 1.1** (Jersey 10 e
  Jacquard 24) + texturas **procedurais** (CC0). Ver a seção "Interface".

Nenhum asset de Tibia/CipSoft ou de outro jogo comercial é usado, e nada
com cláusula NC (não comercial) ou ND.

## Pack usado

| Pack | Autor(es) | Licença | URL |
|---|---|---|---|
| Dungeon Crawl Stone Soup — "Dungeon Crawl 32x32 tiles" (arquivo `Dungeon Crawl Stone Soup Full_0.zip`) | Artistas do Dungeon Crawl Stone Soup / RLTiles (lista no README do pack: Eino Keskitalo, David Lawrence Ramsey, Enne Walker, Denzi, Johanna Ploog, David Ploog, Porkchop, Adam Borowski, e outros) | **CC0 1.0** — atribuição não obrigatória, creditamos por cortesia | https://opengameart.org/content/dungeon-crawl-32x32-tiles (também em https://github.com/crawl/tiles) |

A licença foi conferida na página do OpenGameArt (campo "License(s): CC0") e
no `LICENSE.txt` dentro do zip (texto CC0 1.0 Universal).

Só os PNGs efetivamente usados foram copiados/compostos para `assets/` — o
pack inteiro NÃO está no repositório.

## Gerados proceduralmente

Desenhados por `tools/build_assets.py` (Pillow); liberados como CC0 junto
com o projeto:

- Tiles: `wood_0` e `wood_1` (piso de madeira) dentro de `tiles/world_tiles.png`

Vários outros arquivos são **derivados** do pack (recolor, rotação,
composição de camadas da "paper doll" do DCSS) — marcados na tabela abaixo.

## Como regenerar

1. Baixe e extraia o zip do pack (link acima) numa pasta fora do repo.
2. `pip install pillow`
3. Na raiz do repo: `python tools/build_assets.py "<pasta>/Dungeon Crawl Stone Soup Full"`
   (sobrescreve os PNGs em `assets/sprites/**` e `assets/tiles/world_tiles.png`;
   é determinístico).
4. `godot --headless --path . --import`
5. Só se quiser recriar os mapas do zero:
   `godot --headless --path . --script res://tools/build_town_tiles.gd`
   (**sobrescreve** `scenes/world/town_tiles.tscn`; o `tiles/world_tileset.tres`
   só é regravado com `-- --tileset` ou se não existir) e
   `godot --headless --path . --script res://tools/build_dungeons.gd`
   (**sobrescreve** `crypt_tiles.tscn` e `cave_tiles.tscn`). Ambos perdem
   edições feitas à mão no editor.
6. Conferir, em todos os mapas, se NPC/spawner/baú/escada/spawn point ficou
   colado em parede/água/árvore (ou spawner dentro da cidade):
   `godot --headless --path . --script res://tools/check_tile_collisions.gd`

## Convenção de caminhos (lookup em `scripts/globals/sprite_lookup.gd`)

| Entidade | Caminho | Função |
|---|---|---|
| Mob | `assets/sprites/mobs/<mob_id>.png` | `SpriteLookup.for_mob` |
| Item (ícone) | `assets/sprites/items/<item_id>.png` | `SpriteLookup.for_item` |
| Classe | `assets/sprites/player/<class_id>.png` | `SpriteLookup.for_class` |
| NPC | `assets/sprites/npcs/<npc_id>.png` | `SpriteLookup.for_npc` |
| Projétil | `assets/sprites/fx/<spell_id>.png` (aponta pra direita, +X) | `SpriteLookup.for_fx` |
| Ícone de magia | `assets/sprites/spells/<spell_id>.png` | `SpriteLookup.for_spell` |

Sprite ausente = placeholder colorido antigo (o jogo não quebra). Para
adicionar arte nova basta salvar um PNG 32x32 com o nome do id e rodar o
import (ou abrir o editor). Sprites de criatura do DCSS olham para a
esquerda; o `CharacterVisual` espelha quando o mob anda para a direita.

## LPC — personagens animados (paper doll)

| Fonte | Autores | Licenças | URL |
|---|---|---|---|
| Universal LPC Spritesheet Character Generator (camadas em `spritesheets/`, créditos por arquivo em `sheet_definitions/*.json` e `CREDITS.csv`) | Vários artistas LPC — lista **por arquivo** em `lpc/CREDITS_LPC.md` (todos: AntumDeluge, Benjamin K. Smith (BenCreating), bluecarrot16, Carlo Enrico Victoria (Nemisys), dalonedrau, Daniel Eddeland (daneeklu), DarkwallLKE, Dr. Jamgo, Durrani, Eliza Wyatt (ElizaWy), Evert, gr3yh47, JaidynReiman, Joe White, Johannes Sjölund (wulax), laetissima, Lanea Zimmerman (Sharm), Luke Mehl, Manuel Riecke (MrBeast), Matthew Krohn (makrohn), Michael Whitlock (bigbeargames), MuffinElZangano, Napsio (Vitruvian Studio), Nila122, Pierre Vigier (pvigier), Sander Frenken (castelonia), Stephen Challener (Redshrike), Thane Brimhall (pennomi), TheraHedwig, Tuomo Untinen (reemax), William.Thomsponj, Zi Ye) | CC-BY-SA 3.0, GPL 3.0, OGA-BY 3.0 (por camada; algumas também CC-BY 3.0/4.0 ou CC0) | https://github.com/LiberatedPixelCup/Universal-LPC-Spritesheet-Character-Generator |

- Arquivos: `lpc/parts/<parte>.png` (+ `_bg.png` = pedaço desenhado atrás do
  corpo) e o manifesto `lpc/parts.json`. São **derivados**: subcamadas
  combinadas em atlas e recoloridas por paleta (pele, tecido, cabelo, metal).
  Obras derivadas de CC-BY-SA seguem CC-BY-SA 3.0.
- `tools/build_lpc.py` aborta se uma camada não tiver crédito ou tiver
  licença fora da lista aprovada (NC/ND sempre recusadas).
- Regenerar: clone esparso do gerador (`git clone --depth 1 --filter=blob:none
  --sparse <url>`), `python tools/build_lpc.py <clone> --plan` lista os PNGs
  necessários (`git sparse-checkout set --no-cone --stdin`), depois
  `python tools/build_lpc.py <clone>`.
- Quais partes cada classe/item/NPC/mob usa: `data/appearance.json`.

## Efeitos visuais (rodada v4)

Texturas de partícula em `vfx/` (`soft`, `glow`, `ring`, `spark`, `star`,
`plus`, `shard`, `smoke`, `rock`): **geradas por código** em
`tools/build_vfx_textures.py` (Pillow, semente fixa) — liberadas como
**CC0** junto com o projeto. São brancas/cinza com alfa; a cor vem do
efeito (`data/vfx.json`). O meteoro e a chuva de flechas reaproveitam
`sprites/fx/fire_bolt.png` e `sprites/fx/arrow_shot.png` (DCSS, CC0, abaixo).
Regenerar: `python tools/build_vfx_textures.py` e depois o import do Godot.

## Ícones (rodada v5) — PixelLab

Todos os ícones de item (`sprites/items/<item_id>.png`, 44) e de magia
(`sprites/spells/<spell_id>.png`, 17) são **arte própria gerada com PixelLab**
(pixellab.ai) na conta do dono do projeto, em 2026-12-22: 32×32, fundo
transparente, estilo medieval sombrio. Uso sujeito aos termos de serviço do
PixelLab (https://pixellab.ai/termsofservice).

- Ferramenta: `create_1_direction_object` (vista `sidescroller`, 32 px, lote de
  64 candidatos com uma descrição por item), mesma descrição-base em todos os
  lotes para manter estilo e paleta.
- Objetos de revisão no PixelLab: `69e66e8e-0c3b-4f28-8f29-f98e6ae598a5`
  (teste), `7cee7b4d-23b2-427d-953e-e48f0df82dc4` (lote A),
  `e298f8a6-7927-414d-bbb6-82d27d75ed2e` (lote B),
  `4f7c2f5c-8db1-44e4-b3b5-ae8b895714f9` (lote C: arcos e escudo arcano).
- Pós-processo: só o alfa foi binarizado (≥128 opaco, senão transparente);
  nenhum redimensionamento.
- Os ícones antigos (DCSS / procedurais / `tools/build_item_icons_v3.py` e
  `tools/build_spell_icons_v3.py`) foram substituídos. Rodar de novo
  `tools/build_assets.py` ou esses scripts **sobrescreve** os ícones PixelLab.

## Interface — tema medieval (rodada v4)

### Fontes (`assets/ui/fonts/`)

| Arquivo | Fonte | Autor(es) | Licença | URL |
|---|---|---|---|---|
| `Jersey10-Regular.ttf` | Jersey 10 (texto da UI: pixel, grade de 10 px — usada em 20 px) | Sarah Cadigan-Fried / The Soft Type Project Authors | **SIL OFL 1.1** (`Jersey10-OFL.txt`) | https://fonts.google.com/specimen/Jersey+10 (fonte: https://github.com/google/fonts/tree/main/ofl/jersey10) |
| `Jacquard24-Regular.ttf` | Jacquard 24 (títulos, gótica pixelada) | Sarah Cadigan-Fried / The Soft Type Project Authors | **SIL OFL 1.1** (`Jacquard24-OFL.txt`) | https://fonts.google.com/specimen/Jacquard+24 (fonte: https://github.com/google/fonts/tree/main/ofl/jacquard24) |

A OFL permite usar, embutir e redistribuir a fonte (inclusive em jogo
comercial), desde que o texto da licença vá junto (os `*-OFL.txt` ao lado
das fontes) e a fonte não seja vendida sozinha. Os arquivos não foram
modificados. Setas ▲/▼ da comparação de itens não existem na Jersey 10 —
o Godot desenha com a fonte do sistema (fallback).

### Texturas (`assets/ui/textures/`) — geradas por script, CC0

Todas desenhadas por `tools/build_ui_textures.py` (Pillow, determinístico):
pergaminho com moldura de madeira, madeira escura do HUD, área rebaixada,
botões de madeira (normal/hover/pressed/disabled), moldura dourada de foco,
tooltip, barra de rolagem, barras de progresso e a moldura do minimapa.
Liberadas como CC0 junto com o projeto.

### Temas (`assets/ui/*.tres`)

`medieval_theme.tres` (global, `project.godot` → `gui/theme/custom`) e
`medieval_hud_theme.tres` (aplicado no `HUD/Root`) são gerados por
`tools/build_ui_theme.gd`. Para regenerar:

1. `python tools/build_ui_textures.py`
2. `godot --headless --path . --import`
3. `godot --headless --path . --script res://tools/build_ui_theme.gd`

## Origem de cada arquivo (pack DCSS)

Caminhos relativos a `assets/`. "DCSS x" = arquivo `x` dentro do pack.

| Arquivo | Origem |
|---|---|
| `sprites/mobs/rat.png` | DCSS monster/animals/rat.png |
| `sprites/mobs/spider.png` | DCSS monster/animals/spider.png |
| `sprites/mobs/wolf.png` | DCSS monster/animals/wolf.png |
| `sprites/mobs/skeleton.png` | DCSS monster/undead/skeletons/skeleton_humanoid_small_new.png |
| `sprites/mobs/troll.png` | DCSS monster/troll.png |
| `sprites/mobs/bat.png` | DCSS monster/animals/bat.png |
| `sprites/mobs/goblin.png` | DCSS monster/goblin_new.png |
| `sprites/mobs/orc.png` | DCSS monster/orc_warrior_new.png |
| `sprites/mobs/necromancer.png` | DCSS monster/necromancer_new.png |
| `sprites/mobs/slime.png` | DCSS monster/amorphous/azure_jelly_new.png (recolor) |
| `sprites/mobs/goblin_archer.png` | DCSS paper doll: base/lorc_male_3, legs/pants_short_darkbrown, body/leather_armor, head/hood_green, hand_right/bow |
| `sprites/player/knight.png` | DCSS paper doll: base/human_male, boots/middle_gray, legs/leg_armor_0, body/plate, gloves/gauntlet_blue, head/helm_plume, hand_left/shield_knight_blue, hand_right/long_sword |
| `sprites/player/mage.png` | DCSS paper doll: base/human_male, boots/short_purple, body/robe_blue, beard/short_white, head/wizard_blue, hand_right/great_staff |
| `sprites/player/paladin.png` | DCSS paper doll: cloak/white, base/human_male, boots/middle_brown, legs/pants_brown, body/chainmail, hair/short_yellow, head/iron_1, hand_right/bow_2 |
| `sprites/npcs/merchant.png` | DCSS paper doll: base/human_male, boots/short_brown, legs/pants_brown, body/coat_red, beard/short_black, head/turban_brown |
| `sprites/npcs/villager.png` | DCSS paper doll: base/human_female, boots/short_brown_2, body/dress_green, hair/pigtails_brown |
| `sprites/npcs/blacksmith.png` | DCSS paper doll: base/human_male, boots/middle_brown_2, legs/pants_black, body/leather_heavy, hair/short_black, beard/long_black, hand_right/hammer_new |
| `sprites/npcs/healer.png` | DCSS paper doll: base/human_female, boots/short_brown, body/robe_white_red, hair/fem_red, head/healer |
| `sprites/npcs/guard.png` | DCSS paper doll: base/human_male, boots/middle_gray, legs/metal_gray, body/half_plate, head/iron_2, hand_left/shield_round_2, hand_right/halberd_new |
| `sprites/npcs/mage_trainer.png` | DCSS paper doll: cloak/magenta, base/human_male, body/robe_purple, beard/long_white, head/wizard_purple, hand_right/quarterstaff |
| `sprites/fx/magic_bolt.png` | DCSS effect/magic_bolt_1.png |
| `sprites/fx/arrow_shot.png` | DCSS effect/arrow_2.png |
| `sprites/fx/fire_bolt.png` | DCSS effect/magic_bolt_4.png |
| `sprites/fx/ice_lance.png` | DCSS effect/icicle_0.png (rotacionado) |
| `sprites/fx/holy_arrow.png` | DCSS effect/arrow_2.png (recolor + brilho) |
| `sprites/fx/enemy_arrow.png` | DCSS effect/stone_arrow_2.png |
| `sprites/fx/dark_bolt.png` | DCSS effect/magic_bolt_8.png (recolor) |
| `tiles/world_tiles.png` | Atlas 8 colunas x 6 linhas de 32x32. DCSS dungeon/floor/grass/*, dungeon/floor/{rect_gray (clareado), limestone, grey_dirt, tomb}, dungeon/water/{shallow_water, deep_water, deep_water_2}, dungeon/wall/{stone_brick, brick_brown, stone_gray, brick_gray, stone_dark, catacombs}, dungeon/doors/*, dungeon/trees/tree_*_yellow (recolor verde), dungeon/trees/mangrove_1, monster/fungi_plants/bush_2/3, dungeon/{sparkling_fountain, large_box, chest}, dungeon/statues/{statue_ancient_hero, granite_stump_new}, dungeon/wall/torches/torch_0; `wood_0`/`wood_1` procedurais |
| `tiles/world_tileset.tres` | Gerado por tools/build_town_tiles.gd a partir do atlas |
