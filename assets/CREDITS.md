# Créditos de arte

O visual do jogo vem de:

- **Relevo do mundo aberto** — arte original em pixel art desenhada por
  código com Pillow. Para reconstruir os atlas de terreno, transições e
  `tiles/relief.png`, rode `python -B tools/build_relief.py` na raiz e
  reimporte o projeto no Godot. O gerador reaproveita as fontes locais
  da v6 e da v7 para as peças preservadas. Não usa serviços externos.
  `scripts/world/overworld_relief.gd` combina as peças durante o jogo.
  Os NPCs mantêm suas animações e recebem luz de `shaders/npc_light.tres`.

- **Casas** — `python -B tools/build_houses.py` desenha `tiles/houses.png`
  localmente com Pillow. As oito plantas têm dois acabamentos para cada
  bioma habitado (floresta, deserto, neve e planícies), com a mesma projeção
  oblíqua para painéis, vigas e entradas. Após alterar as plantas ou gerar o mundo,
  reimporte o projeto e execute `godot --headless --path . --script res://tools/check_houses.gd`
  para verificar o acesso e a correspondência entre arte e colisões.

- **Player (paper doll das 3 classes)**: arte própria gerada com **PixelLab**
  (pixellab.ai) na conta do dono do projeto, em 2026-12-22 — corpo base,
  roupas, cabelo, armaduras e elmos (`chars/plb_*.png`, personagem
  `5c623572-6924-4f41-8df4-4c3e10168332`), montados por
  `tools/build_pixellab.py`. Uso sujeito aos termos de serviço do PixelLab
  (https://pixellab.ai/termsofservice). Armas, arcos e escudos dessas sheets
  são pixel art desenhada à mão no próprio projeto (`tools/pixellab_held.py`,
  CC0), posicionada pela mão medida com o `estimate_skeleton` do PixelLab.
  Na rodada v6, sem gerar nada: gorro de couro e Manto Sombrio retocados
  por código (`pixellab_held.fix_worn_items`), risco removido do tiro norte
  do `plb_base` e pixels brancos soltos removidos do `plb_hair`
  (`tools/fix_sheets_v6.py hair`). As cores do criador de personagem são
  aplicadas em tempo de jogo por shader (`shaders/palette_swap.gdshader`,
  CC0) — os PNGs não mudam.
- **Ícones de itens e de magias** (44 + 17): arte própria gerada com
  **PixelLab** em 2026-12-22 (rodada v5) — ver a seção "Ícones (rodada v5)".
- **Itens lendários (v7, 15)**: sem gerar nada — derivados por código
  (`tools/build_legendaries.py`, CC0) da arte PixelLab acima: ícones
  `sprites/items/legend_*.png` = ícone do item base com mapa de gradiente,
  brilho laranja e faíscas; camadas `chars/plb_legend_*` = sheet da arma /
  escudo base com troca exata de paleta (`pixellab_held.LEGENDARY_HELD`) ou
  da armadura / elmo base com mapa de gradiente. Mesmos termos do PixelLab.
- **Classes de armas (v11, 25 itens, 10 gerações)**: ícones
  `sprites/items/{rusty_dagger,iron_dagger,shadow_fang,ashigaru_katana,
  moonlit_katana,hunting_spear,iron_spear,dragoon_spear,hatchet,bearded_axe,
  runic_axe,apprentice_wand,ember_wand,void_wand,knight_longsword,war_maul,
  iron_warhammer,thunder_hammer,tower_shield,bastion_shield,apprentice_tome,
  frost_orb,ember_stone,necro_tome,sun_relic}.png` = arte própria gerada com
  **PixelLab** na mesma conta, em 2026-12-23 — um lote de
  `create_1_direction_object` (64 candidatos 32x32, 10 gerações, 4 ícones da
  v5 como referência de estilo), escolhidos e copiados por
  `tools/build_icons_v11.py` (alfa parcial zerado). Mesmos termos de serviço
  do PixelLab. As camadas de mão `chars/plb_<id>.png` (+ `_back`) desses 25
  itens e as facas na mão esquerda para o dual wield
  (`chars/plb_{rusty_dagger,iron_dagger,shadow_fang}_off.png`) são pixel art
  desenhada à mão no próprio projeto (`pixellab_held.V11_HELD`, CC0),
  posta na mão do corpo base PixelLab por `tools/build_weapons_v11.py`
  (0 gerações).
- **Slots novos (v12, 15 itens base, 22 gerações)**, em 2026-12-23:
  - Ícones `sprites/items/{cloth_pants,leather_pants,plate_greaves,
    leather_boots,iron_boots,swift_boots,leather_gloves,iron_gauntlets,
    silk_gloves,leather_pauldrons,iron_pauldrons,arcane_mantle,rope_belt,
    leather_belt,warlord_belt}.png` = arte própria gerada com **PixelLab** na
    mesma conta — um lote de `create_1_direction_object` (64 candidatos
    32x32, 10 gerações, objeto `d27ad6ca-ba96-4728-a94a-92c34a1dc292`, 4
    ícones da v5 como referência de estilo), escolhidos e copiados por
    `tools/build_icons_v12.py` (alfa parcial zerado).
  - Ombreiras e cintos: UMA peça base de cada gerada com **PixelLab**
    (`character_equipment` make_item no personagem base
    `5c623572-6924-4f41-8df4-4c3e10168332`, slots shoulders e waist, 6
    gerações cada; item `508767f2-f0db-4147-8d69-10bedc218b34` e
    `ce6b3ba8-f6bf-47fc-a948-7c31be4c0054`), só as rotações
    (`tools/src_v12/`). Postas em cada quadro das animações **por código**
    (`tools/build_slots_v12.py`, CC0: casamento de modelo no corpo nu,
    contorno) e com os tiers por cor (mapa de gradiente, barra dourada,
    brilho, trama de corda, rebites). Camadas `chars/plb_{leather_pauldrons,
    iron_pauldrons,arcane_mantle,rope_belt,leather_belt,warlord_belt}`.
  - Calças, botas e luvas: **0 gerações**. Calças/botas = as sheets PixelLab
    `plb_pants` / `plb_boots` (roupa inicial) recoloridas e retocadas por
    código (placas das grevas, canos das botas); luvas = os pixels da mão do
    corpo base PixelLab recoloridos por código (mesmo script). Camadas
    `chars/plb_{cloth_pants,leather_pants,plate_greaves,leather_boots,
    iron_boots,swift_boots,leather_gloves,iron_gauntlets,silk_gloves}`.
  - Variações por cor da fase 2: `tools/build_item_variants.py` (CC0),
    sem gerar nada — derivam da arte acima.
  Mesmos termos de serviço do PixelLab.
- **Variedade de itens (v12, parte I, 224 itens, 10 gerações)**, em
  2026-12-23:
  - 177 itens = **variações por cor** (CC0, por código:
    `tools/build_items_v12.py` → `tools/build_item_variants.py`, mapa de
    gradiente por luminância) dos ícones e camadas do boneco que já
    existem, todos arte PixelLab ou por código desta lista. Arquivos
    `sprites/items/<id>.png` e `chars/plb_<id>*.png/.json`.
  - 47 ícones de **forma nova** (`sprites/items/<id>.png` dos itens com
    `icon_pixellab` em `tools/item_variants.json`) = arte própria gerada
    com **PixelLab**: UM lote de `create_1_direction_object` (64
    candidatos 32x32, 10 gerações, objeto
    `4799bc80-c277-4c66-8957-ecbb1312031e`), com 4 ícones do jogo como
    referência de estilo; alfa parcial zerado por código. A camada do
    boneco desses itens é a de uma base parecida recolorida (CC0).
    Mesmos termos de serviço do PixelLab.
- **Soco e martelos de uma mão (v14, Agente G, 0 gerações)**, em
  2026-12-23, tudo por código (CC0) a partir de arte desta lista:
  - `chars/plb_iron_mace*.png/.json` = martelo de uma mão desenhado em
    grade em `tools/pixellab_held.py` (`V14_HELD`) e posto na mão do corpo
    base PixelLab por `tools/build_weapons_v11.py`;
  - `sprites/items/iron_mace.png` = ícone do Martelo de Guerra (v11) com o
    cabo encurtado e `sprites/spells/punch.png` = punho da Palma Refletora
    + linhas da Rajada de Golpes (`tools/build_icons_v14.py`);
  - 7 martelos por cor (`grove_mace`, `bronze_mace`, `templar_mace`,
    `sun_mace`, `rune_mace`, `obsidian_mace`, `dawn_mace`): ícone e camada
    do `iron_mace` recoloridos por `tools/build_item_variants.py`.
- **NPCs, mobs e chefes (v5)**: arte própria gerada com **PixelLab** na
  mesma conta, em 2026-12-22 — `chars/pl_npc_*.png` (6 NPCs) e
  `chars/pl_mob_*.png` (14 mobs/chefes), montadas por
  `tools/build_pixellab.py`. Mesmos termos de serviço do PixelLab.
  Na rodada v6, lobo, esqueleto, Guerreiro Esqueleto, aranha e morcego, os
  4 ícones de arco e o ícone do Escudo Arcano foram **editados por código**
  (`tools/fix_sheets_v6.py`: redução, troca de paleta, quadros ajustados; o
  Escudo Arcano é desenhado do zero, CC0) — mesma origem, sem gerar nada.
- **Variantes de mobs por bioma (v7 parte 3, 16)**: sem gerar nada —
  `chars/pl_mob_{snow_wolf,jackal,plains_wolf,hellhound,frost_skeleton,
  sand_skeleton,ash_skeleton,ice_troll,ash_troll,sand_spider,frost_spider,
  ember_bat,lava_slime,ice_slime,desert_orc,plains_goblin}` e os ícones dos
  materiais delas (`sprites/items/<material>.png`) são as sheets/ícones
  PixelLab dos mobs base (v5/v6) **editados por código**
  (`tools/build_variants_v7.py`: troca de cor por faixas HSV com rampas por
  luminância, brasas/olhos acesos — só cor, sem emissão —, miolo translúcido
  no Slime de Gelo), lidas do git em `0564d68`. 0 gerações. Mesma origem e
  mesmos termos do PixelLab.
- **Mobs de bioma (v7 parte 3, Agente N2, 70 gerações)**: arte própria
  gerada com **PixelLab** na mesma conta, em 2026-12-22 — `chars/pl_mob_mummy`,
  `pl_mob_giant_scorpion`, `pl_mob_yeti`, `pl_mob_frost_wraith`,
  `pl_mob_magma_golem` e `pl_mob_void_horror` (`create_character` v3 /
  `create_character_pro_flash` + `animate_character`), montadas por
  `tools/build_pixellab.py` e retocadas por código em
  `tools/build_mobs_v7_n2.py` (quadros de magia cortados remapeados,
  manchas soltas, espectro translúcido; marca `v7_n2_fix` no manifesto).
  IDs dos personagens no PixelLab: `PIXELLAB_IDS` do mesmo script. Os 6
  ícones de material
  (`sprites/items/mummy_wrappings`, `scorpion_stinger`, `yeti_fur`,
  `frost_essence`, `magma_core`, `void_tendril`) são mapas de gradiente dos
  ícones PixelLab da v5 (mesmo script, 0 gerações). Mesmos termos de serviço
  do PixelLab.
- **Mobs de bioma (v7 parte 3, Agente N1, 63 gerações)**: arte própria
  gerada com **PixelLab** na mesma conta, em 2026-12-22 — `chars/pl_mob_{tribal_warrior,tribal_shaman,blighted_treant,bandit,wild_boar,nomad_raider}.png`
  (`create_character` v3 / Pro Flash com o template `bear` para o javali;
  walk pelo template `walking` e ataque/morte custom, ambos em pixminimax),
  montadas por `tools/build_pixellab.py`. IDs: `2c866179-eb93-4e88-bcc4-5740736e2e5d`,
  `14b87f99-a283-4423-8717-17b705c6a0a7`, `9f61004f-2663-4c0e-a7d9-279509a4092f`,
  `bc289c6a-f327-4c51-91e4-ef126c68536e`, `3a52a13e-5b59-4538-ae2b-84a16bd36861`,
  `894eec97-64db-4454-a065-bd6711c7abcc`. Os ícones dos materiais
  (`sprites/items/{red_fang,ritual_bone,rotten_bark,stolen_pouch,boar_tusk,desert_silk}.png`)
  saíram **por código**, sem gerar nada (`tools/build_mobs_v7_n1_icons.py`):
  mapa de gradiente/pintura sobre os ícones PixelLab da v5 (presa de orc,
  osso, couro de troll); a bolsa é desenhada do zero (CC0). Mesmos termos de serviço do PixelLab.
- **Chefes das dungeons (v7 parte 4)**: 10 chefes são sheets de mobs PixelLab
  existentes editadas por código (`tools/build_bosses_v7.py`: recolor,
  ampliação nearest e contorno); o **Wyrm Branco** é arte própria gerada com
  **PixelLab** (personagem `78e615dc-d37d-4eb5-bec4-a690c10b9aaf`, 13
  gerações). Mesmos termos de serviço do PixelLab.
- **Tiles do mapa (v6)**: arte própria gerada com **PixelLab** na mesma
  conta, em 2026-12-22 — `tiles/world_tiles.png`, montado por
  `tools/build_tiles_v6.py` a partir de `tiles/src_v6/`. Ver a seção
  "Tiles do mapa (rodada v6)". Mesmos termos de serviço do PixelLab.
- **Tiles de bioma (v7)**: arte própria gerada com **PixelLab** na mesma
  conta, em 2026-12-22 — `tiles/biome_tiles.png`, montado por
  `tools/build_biome_tiles.py` a partir de `tiles/src_biomes/`. Ver a seção
  "Tiles de bioma (v7)". Mesmos termos de serviço do PixelLab.
- **Projéteis e sprites estáticos de reserva** (mob/NPC/classe sem sheet
  PixelLab — desde a v6 o retrato da seleção de classe é o próprio paper
  doll): **um pack CC0** (Dungeon Crawl Stone Soup).
- **Interface (tema medieval)**: fontes **SIL OFL 1.1** (Jersey 10 e
  Jacquard 24) + texturas **procedurais** (CC0). Ver a seção "Interface".

Nenhum asset de Tibia/CipSoft ou de outro jogo comercial é usado, e nada
com cláusula NC (não comercial) ou ND.

**Não há mais assets CC-BY-SA/GPL no projeto.** As camadas LPC (Liberated
Pixel Cup, CC-BY-SA 3.0 / GPL 3.0 / OGA-BY 3.0), usadas nos personagens da
rodada v3 até o início da v5, foram **removidas** na rodada v5 por decisão
do usuário (`assets/lpc/`, `assets/lpc/CREDITS_LPC.md` e
`tools/build_lpc.py` apagados), depois que toda a arte de personagem passou
a ser própria (PixelLab). Elas continuam só no histórico do git, com os
créditos por arquivo.

## Pack usado

| Pack | Autor(es) | Licença | URL |
|---|---|---|---|
| Dungeon Crawl Stone Soup — "Dungeon Crawl 32x32 tiles" (arquivo `Dungeon Crawl Stone Soup Full_0.zip`) | Artistas do Dungeon Crawl Stone Soup / RLTiles (lista no README do pack: Eino Keskitalo, David Lawrence Ramsey, Enne Walker, Denzi, Johanna Ploog, David Ploog, Porkchop, Adam Borowski, e outros) | **CC0 1.0** — atribuição não obrigatória, creditamos por cortesia | https://opengameart.org/content/dungeon-crawl-32x32-tiles (também em https://github.com/crawl/tiles) |

A licença foi conferida na página do OpenGameArt (campo "License(s): CC0") e
no `LICENSE.txt` dentro do zip (texto CC0 1.0 Universal).

Só os PNGs efetivamente usados foram copiados/compostos para `assets/` — o
pack inteiro NÃO está no repositório.

Vários arquivos são **derivados** do pack (recolor, rotação, composição de
camadas da "paper doll" do DCSS) — marcados na tabela abaixo.

## Tiles do mapa (rodada v6) — PixelLab

`tiles/world_tiles.png` (atlas 8×6 de tiles 32×32, mesmo layout/nomes de
antes — `TILES` em `tools/build_town_tiles.gd`) é **arte própria gerada com
PixelLab** (pixellab.ai) na conta do dono do projeto, em 2026-12-22. Uso
sujeito aos termos de serviço do PixelLab (https://pixellab.ai/termsofservice).
As fontes baixadas ficam em `tiles/src_v6/` (não precisa de rede para
remontar).

- **Terrenos**: 7 tilesets `create_topdown_tileset` modo standard, 32 px,
  sem transição (`tiles/src_v6/ts_*.png` + `.json`; usamos só os tiles
  "cheios"): grama/terra, água funda/rasa, calçamento/madeira,
  piso da cripta/calcário, muralha/rocha da caverna, tijolo cinza (o par
  "tijolo marrom" saiu liso e não é usado), parede de pedra/parede da cripta.
  IDs: `4b938541-192d-4677-b115-147a97fa47ce`, `82c63462-4335-4635-b41a-398e265effa7`,
  `2ad6c55c-06e6-40b7-988a-7cc6155207b3`, `f69c608f-ec1a-47b3-ad92-5a8fc8fc9251`,
  `adddef4d-fe7a-4897-9148-77e927912d04`, `d9664f58-7128-4096-b21d-0e00b08b9753`,
  `88c9f3b4-859e-4abd-b017-a9993a918d0d`.
- **Objetos** (árvores, pinheiro, arbustos, fonte, estátua, caixote, toco,
  tocha, baú, árvore morta, portas, flores): 1 lote
  `create_1_direction_object` (vista top-down, 32 px, 64 candidatos),
  objeto `59174239-44c0-46c4-8320-a0f1167251a3` (`tiles/src_v6/objects/`).
- **Pós-processo por código** (`tools/build_tiles_v6.py`, CC0): ajuste leve
  de saturação/brilho, variações `_1`/`_2` com detalhes pintados no meio do
  tile (tufos, pedrinhas, rachaduras, musgo, reflexos), gramas com flores
  (flor colada na grama), parede de casa = muralha recolorida, calçamento
  com pedras na metade do tamanho (2×2 reduzido e requantizado na paleta
  original), nicho com caveira (recortado do próprio tileset da cripta),
  portas coladas sobre a muralha e sombra elíptica sob os objetos.

Regenerar: `python tools/build_tiles_v6.py` e depois
`godot --headless --path . --import`. O `tools/build_assets.py` não mexe
mais no atlas.

## Tiles de bioma (v7) — PixelLab

`tiles/biome_tiles.png` (atlas 8×9 de tiles 32×32, source id 1 do TileSet;
nomes e coordenadas fixos em `tiles/biome_tiles.json`) é **arte própria
gerada com PixelLab** (pixellab.ai) na conta do dono do projeto, em
2026-12-22. Uso sujeito aos termos de serviço do PixelLab
(https://pixellab.ai/termsofservice). As fontes baixadas ficam em
`tiles/src_biomes/` (com `.gdignore`; não precisa de rede para remontar).

- **Terrenos e paredes**: 15 tilesets `create_topdown_tileset` modo standard,
  32 px, sem transição (`tiles/src_biomes/ts_*.png` + `.json`; usamos só os
  tiles "cheios"): terra/grama das planícies (`45b834e5-f600-4ce7-a6fb-ee59481904b7`),
  mar fundo/raso (`421b8bce-bc7c-4d2f-acd1-98f8ef723977`), areia de
  praia/cais (`6a713ebe-80b5-4b86-ada9-d67cc71f5da6`), areia do
  deserto/terra rachada (`c9826a93-cd38-43d1-bad4-8e1fb734eb9a`),
  oásis/piso de arenito (`562819fa-c82a-456a-b059-8ca113b0d7cc`),
  adobe/parede de arenito (`888afe12-97f7-4e58-96a0-dcd5d969f5c2`),
  neve/gelo (`b19c45d1-f515-4d26-95e3-70fcf8b0bded`), lago congelado
  (`f9540465-aab2-4374-b5b8-6487b9185836`), muro de pedra nevado/paliçada
  (`12a63b88-72ed-47d8-aac1-9a254b550eec`), muro em ruínas/montanha
  (`88cb679e-d3b9-4b38-9639-d675440a719d`), terra queimada/cinzas
  (`4ba10240-7e42-4983-a7a8-d3487eafabd0`), muro de obsidiana
  (`71c5c951-3286-403e-8e82-e8f41b8b7fff`), lava/basalto
  (`a4e0c7aa-73bc-40d6-967e-d1bb531259d2`), chão da floresta
  (`80ffda7a-71b2-468d-85e5-23e573b6272d`), telhados de barro/ardósia
  (`501c50d4-5b99-473d-87d7-8ce4c6b0aaba`). Três tilesets extras foram
  gerados e descartados (estrada/grama sem textura, neve com manchas,
  calçamento em fileiras de tijolo) e não estão no repositório.
- **Objetos** (pedra do deserto, cactos, palmeira, caveira, pedra nevada,
  cristal de gelo, pinheiros nevados, cristal brilhante, meteorito, árvores
  altas, tenda e totem tribais, fogueira, poço, banca de mercado, placa,
  barril): 1 lote `create_1_direction_object` (vista top-down, 32 px, 64
  candidatos, estilo guiado por 4 objetos da v6), objeto
  `ecdae9e0-a892-41b5-b7d8-84897f0c3ec2` (`tiles/src_biomes/objects/a_NN.png`).
- **Pós-processo por código** (`tools/build_biome_tiles.py`, CC0): ajuste de
  saturação/brilho para o tom sombrio, variações `_1`/`_2` com detalhes no
  meio do tile (tufos, pedrinhas, rachaduras, musgo, reflexos, flores),
  crista de duna, neve = textura do gelo recolorida, trilha na neve =
  textura das cinzas recolorida, piso de obsidiana = basalto recolorido,
  calçamento = pedras do muro em ruínas recoloridas e reduzidas à metade,
  neve no topo das pedras do muro nevado, cercas desenhadas por código e
  sombra elíptica sob os objetos.

Regenerar: `python tools/build_biome_tiles.py` e depois
`godot --headless --path . --import`.

## Como regenerar (sprites DCSS de reserva e projéteis)

1. Baixe e extraia o zip do pack (link acima) numa pasta fora do repo.
2. `pip install pillow`
3. Na raiz do repo: `python tools/build_assets.py "<pasta>/Dungeon Crawl Stone Soup Full"`
   (sobrescreve os PNGs em `assets/sprites/{mobs,player,npcs,fx}`; é
   determinístico; desde a v6 não toca no atlas do mapa nem nos ícones
   de itens/magias).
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
| Classe (só reserva) | `assets/sprites/player/<class_id>.png` | `SpriteLookup.for_class` |
| NPC | `assets/sprites/npcs/<npc_id>.png` | `SpriteLookup.for_npc` |
| Projétil | `assets/sprites/fx/<spell_id>.png` (aponta pra direita, +X) | `SpriteLookup.for_fx` |
| Ícone de magia | `assets/sprites/spells/<spell_id>.png` | `SpriteLookup.for_spell` |

Sprite ausente = placeholder colorido antigo (o jogo não quebra). Para
adicionar arte nova basta salvar um PNG 32x32 com o nome do id e rodar o
import (ou abrir o editor). Sprites de criatura do DCSS olham para a
esquerda; o `CharacterVisual` espelha quando o mob anda para a direita.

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
- Os ícones antigos (DCSS / procedurais) foram substituídos; os scripts de
  ícones da v3 foram apagados na v6 e o `tools/build_assets.py` não gera
  mais ícones. Na v6, os 4 arcos ficaram 1 px mais grossos e o Escudo
  Arcano foi redesenhado do zero por código (`tools/fix_sheets_v6.py
  icons`, que lê os originais do git — rodar de novo dá o mesmo resultado).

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
