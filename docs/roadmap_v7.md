# Roadmap v7 — mundo grande, biomas, level por área e lendários

Plano iniciado em 2026-12-22. Mesmo modelo das rodadas anteriores: cada
agente é dono de arquivos; fora deles, só mudanças mínimas e localizadas.
Merge local na `main` pelo coordenador (sem push).

## Pedido do usuário

- Aumentar bastante o mapa (sem foco em quests por enquanto).
- Biomas, cada um com dungeons e mobs espalhados:
  - **Floresta**: 1 cidade grande, 3 vilarejos, tribos da floresta.
  - **Deserto**: 1 cidade grande, 5 vilarejos, tribos do deserto.
  - **Planícies**: 2 cidades grandes (uma portuária), 6 vilarejos.
  - **Neve**: 2 cidades grandes (uma é ruína abandonada), 3 vilarejos.
  - **Cataclismo** (cratera de meteoro milenar): sem cidades; só dungeons e
    mobs; área proibida e muito forte, com loot melhor.
- **Itens lendários únicos** com habilidades próprias (podem ser cosméticas:
  ex. espada com dano de fogo e golpe laranja).
- **Mobs com level orientado à área**: certas áreas são muito difíceis para
  personagem de level baixo.
- **Itens sem level requerido**: quem sobreviver a uma área alta pode sair
  com item muito forte para o seu level (estímulo à exploração arriscada,
  inclusive passar sem lutar).

Orçamento PixelLab do plano inteiro (decisão do usuário): **até ~300
gerações** para arte de biomas (tiles/objetos ~60 + ~12 mobs novos
marcantes); o resto por código (variantes por recolor). Regra da v6 continua:
código e ferramentas grátis primeiro, `estimate` antes de gerar, teto por
agente.

## Partes

1. ✅ **Fundação (0 gerações)** — regiões com faixa de level,
   escala de mobs por level, loot por tier de área, lendários.
2. ✅ **Mundo grande** — overworld contínuo bem maior (gerador por script),
   5 biomas com cidades/vilarejos/tribos/estradas, tiles de bioma (PixelLab
   standard), spawners ativados por proximidade (desempenho).
3. ✅ **Mobs por bioma** — variantes por código + ~12 mobs novos gerados.
4. ✅ **Dungeons por bioma** — gerador reaproveitado, chefes, loot do
   cataclismo.
5. ✅ **Vida nas cidades** — NPCs, lojas, viagem rápida (porto/carroça).

---

## Parte 1 — Fundação

Ainda não existe o mapa grande: tudo aqui é sistema + dados, testado nos
mapas atuais (cidade = floresta nv 1–8, Cripta nv 5–14, Caverna nv 12–22).

### Agente A — regiões, level por área e loot por tier

Dono de: `data/regions.json` (novo), `data/loot_tiers.json` (novo),
`data/mobs.json`, `scripts/enemies/enemy.gd`, `scripts/world/enemy_spawner.gd`,
novo autoload `scripts/globals/world_regions.gd` (registrar em
`project.godot`), `data/debug.json` + trecho de debug em `scenes/main.gd`,
nova checagem `tools/check_regions_v7.gd`.

- A1. `data/regions.json`: regiões com `id`, `name`, `biome`
  (`forest|desert|plains|snow|cataclysm|dungeon`), `level` `[min,max]`,
  `loot_tier` (1–5), e área (por mapa: retângulos em células; mapa de
  dungeon inteiro pode ser uma região). API no autoload `WorldRegions`:
  `region_at(map_id, cell)`, `level_range`, `biome`, `tier`.
- A2. Mob com **level próprio**: o spawner sorteia o level na faixa da
  região (ou usa um `@export` fixo). Stats escalam a partir do `level` base
  do `mobs.json` por fórmula única e documentada (HP, dano, XP; velocidade
  quase fixa). Fórmula pensada para níveis 1–100: um nv 60 tem que matar um
  personagem nv 10 em poucos golpes; um nv 10 bem equipado ainda consegue
  fugir. Placa de nome já mostra level — usar o level real.
- A3. Loot por tier: `data/loot_tiers.json` com tabelas extras por tier
  (ouro, poções, itens; tier 5 = cataclismo, bem melhor), somadas ao loot
  fixo do mob. Bônus de raridade escala com a diferença entre level do mob e
  do player (matar acima do seu level rende mais). Lendários: sorteados
  daqui (ver contrato com L abaixo).
- A4. Aviso ao entrar numa região de level bem acima do player (toast com
  nome da região e faixa; cor de perigo). Sem bloquear a passagem.
- A5. Debug: no `data/debug.json` campo `f11_levels` (F11 sobe N levels
  do player, para testar áreas altas). Itens continuam **sem level
  requerido** (conferir que nada no código exige level para equipar; a
  restrição por classe continua).

### Agente L — itens lendários

Dono de: `data/items.json`, novo `scripts/combat/item_effects.gd` (ou
componente equivalente), `scripts/combat/melee_fx.gd`,
`scripts/combat/projectile.gd`, `scripts/vfx/*`, `data/vfx.json`, UI de
tooltip/inventário (`scenes/ui/inventory_panel.*`, comparação de itens),
novo autoload `scripts/globals/legendary_registry.gd` (registrar em
`project.godot`), ícones `assets/sprites/items/<id>.png`, camadas do paper
doll dos lendários (`tools/pixellab_held.py` → `assets/chars/plb_<id>*`),
nova checagem `tools/check_legendaries_v7.gd`.

- L1. Esquema data-driven: item com `"rarity": "legendary"`,
  `"biome": "<bioma>"`, `"effects": [...]`. Tipos de efeito mínimos:
  `elemental` (fogo/gelo/raio/veneno/sagrado/sombra: dano extra % + cor do
  golpe/projétil/número de dano), `on_hit` (queimar DoT, lentidão, roubo de
  vida, corrente de raio, chance de crítico), `aura`/passivo (regen,
  velocidade, resistência). Efeitos cosméticos (cor/brilho do VFX) contam.
- L2. **~15 lendários** (3 por bioma: floresta, deserto, planícies, neve,
  cataclismo), cobrindo as 3 classes; nomes e descrições em pt-BR com
  sabor medieval sombrio. Stats acima dos melhores itens atuais (cataclismo
  no topo). Sem level requerido.
- L3. **Únicos por save**: `LegendaryRegistry` lembra quais já caíram
  (salvo no save; save antigo = nenhum). Lendário já obtido não cai de novo.
- L4. Visual: nome/borda laranja no inventário e no tooltip, brilho no item
  do chão e no ícone; ícones por código (recolor/brilho de ícones
  existentes + detalhes), **0 gerações**. Paper doll: variante recolorida da
  arma base gerada pelo `pixellab_held.py` (mesma pose, cor/brilho próprios).
- L5. Integração com o dano: o efeito `elemental`/`on_hit` entra no fluxo do
  `Stats.compute_damage`/acerto melee e projétil, com hook mínimo no
  `enemy.gd` (status: queimar/lentidão já existe `apply_slow`). Se precisar
  mexer no `enemy.gd`, só adicionar um hook pequeno e avisar no relatório
  (o dono é A).

### Contrato A ↔ L

- L expõe `ItemDB.legendaries(biome: String) -> Array[String]` (ou função
  equivalente em `LegendaryRegistry`) e `LegendaryRegistry.is_found(id)` /
  `mark_found(id)`.
- A sorteia lendário no loot: chance pequena por tier (tier 5 maior;
  chefes maior), só da lista do bioma da região (região `dungeon` usa o
  bioma declarado nela), excluindo `is_found`. Ao entregar o item ao corpo
  chama `mark_found`. Enquanto L não estiver mesclado, A usa
  `has_method` para não quebrar.

### Validação (ambos)

Testes nunca tocam no save real (`APPDATA=<scratch>` e
`-- --save-path=<scratch>/`). `--import` 2×, `--quit-after 600`,
`check_tile_collisions`, `check_paperdoll`, `check_journey_v5`,
`check_appearance_v6` e a checagem nova do agente.

## Status da parte 1 (2026-12-22)

Parte 1 concluída. Merges na `main` local, sem push: `fa3ce0b` (A,
`370dbca`) e `c32a298` (L, `92f777a`); QA `4db19fa` (merge
`c077484`). Documentação: README (testar a v7, F11, regiões, lendários,
checagens), `docs/architecture.md`, `docs/adding_content.md` (receitas de
região, tier de loot, lendário e level base) e a seção "Rodada v7 — parte
1" do `docs/devlog.md`.

Gerações: **0** (A, L, QA e docs só código).

Checagens finais (todas 0 falhas, save isolado): jornada 1041, aparência
171, regiões 279, lendários 406, integração 52, paper doll ok, colisões 0.

| Pedido / item do contrato | Status | Onde |
|---|---|---|
| A1. Regiões com bioma, faixa de level, tier e área por mapa | ✅ (cidade 1–8 com 9 sub-regiões + muralhas seguras, Cripta 5–14, Caverna 12–22) | `data/regions.json`, autoload `WorldRegions` (`region_at`, `level_range`, `biome`, `loot_biome`, `tier`, `is_safe`) |
| A2. Mob com level próprio; fórmula única 1–100 | ✅ | `scripts/enemies/enemy.gd` (topo: `f(L)`, `level_ratio`, `stats_at_level`), `enemy_spawner.gd` (`fixed_level`, `roll_spawn_level`); level base reajustado em `data/mobs.json` |
| A2. Placa com o level real | ✅ | `scenes/ui/nameplate.gd` |
| A3. Loot por tier somado ao fixo; bônus por level acima | ✅ | `data/loot_tiers.json`, `WorldRegions.roll_tier_loot` / `level_bonus_mult`, `Enemy._add_region_loot` |
| A3. Lendário sorteado do bioma (chefe/elite maior) | ✅ (só floresta tem regiões por enquanto) | `WorldRegions.roll_legendary` / `legendary_pool`; rank `boss` ×15, `elite` ×3 |
| A4. Aviso de região perigosa, sem bloquear | ✅ | `WorldRegions.check_danger` (`DANGER_LEVEL_GAP` 4, 60 s por região) |
| A5. F11 sobe N levels; itens sem level requerido | ✅ | `data/debug.json` (`f11_levels`), `scenes/main.gd` (`debug_add_levels`); nenhum requisito de level no código |
| L1. Esquema `effects` (elemental, on_hit, passivo) | ✅ | `scripts/combat/item_effects.gd` (esquema no topo), `Stats.set_equip_modifiers`, `damage_reduction_pct` (teto 60%) |
| L2. ~15 lendários, 3 por bioma, 3 classes, sem level | ✅ 15 | `data/items.json` (`legend_*`) |
| L3. Únicos por save (save antigo = nenhum) | ✅ | autoload `LegendaryRegistry`, campo `legendaries` do save |
| L4. Visual laranja; ícones e paper doll por código | ✅ 0 gerações | `item_button.gd`, `item_pickup.gd`, `tools/build_legendaries.py`, `pixellab_held.LEGENDARY_HELD` |
| L5. Efeitos no fluxo de dano (melee, projétil) | ✅ | `ItemEffects.deal_hit` em `player.gd` e `projectile.gd`; `enemy.gd` sem hook do L |
| Contrato A ↔ L | ✅ | `ItemDB.legendaries(biome)`, `LegendaryRegistry.is_found` / `mark_found` / `release` / `available` |
| QA: magia de área com efeitos de lendário | ✅ | `spell_caster.gd` (`_apply_area_damage` → `deal_hit`) |
| QA: lendário não se perde no corpo | ✅ | `corpse.gd` (300 s, `_exit_tree` → `release`), `LegendaryRegistry.serialize` |
| QA: passivos somem após `Equipment.clear()` | ✅ | `scripts/inventory/equipment.gd` |
| QA: checagem de integração | ✅ 52 ok | `tools/check_v7_integration.gd` |
| Documentação | ✅ | README, `architecture.md`, `adding_content.md`, devlog |

Pendências para a parte 2:

- **Loja vende lendário sem confirmação** (`scenes/ui/shop_panel.gd:198`,
  `_on_sell_pressed`) — o item é único; pedir confirmação.
- **Indexar `region_at` por mapa** (hoje percorre todas as regiões; com o
  mapa grande e spawners por proximidade isso pesa).
- Regiões dos outros biomas (deserto, planícies, neve, cataclismo) — só
  então os lendários desses biomas passam a cair.
- Respawn usa o level base do mob, não o sorteado.

---

## Parte 2 — Mundo grande (contrato)

Iniciada em 2026-12-22. Teto de gerações PixelLab da parte: **60** (só
agente B). Base: `main` em `b0d1c72`.

### Decisões do coordenador

- **Um overworld contínuo** novo (`scenes/world/world_overworld.tscn`, id de
  mapa `overworld`), ~**600 × 450 células** (32 px; ~2 min e 15 s para
  atravessar de ponta a ponta a 140 px/s). Cripta e Caverna continuam mapas
  separados ligados por `MapExit`. Dungeons novas = parte 4 (aqui só ficam
  as **entradas reservadas**, marcadas e fechadas: "Em breve").
- A **cidade atual vira a cidade grande da Floresta** (mesmo layout de
  `build_town_tiles.gd`, colado no overworld com deslocamento), com as
  entradas da Cripta e da Caverna preservadas.
- Biomas e levels (faixa da região; sub-regiões variam dentro dela):

  | Bioma | Onde | Levels | Tier | Assentamentos |
  |---|---|---|---|---|
  | Floresta | oeste (início) | 1–20 | 1–2 | 1 cidade grande (a atual), 3 vilarejos, 2–3 acampamentos tribais (hostis) |
  | Planícies | centro/leste, costa leste | 10–35 | 2–3 | 2 cidades grandes (uma **portuária** na costa), 6 vilarejos |
  | Deserto | sul | 25–50 | 3 | 1 cidade grande, 5 vilarejos, 2–3 acampamentos tribais (hostis) |
  | Neve | norte | 40–70 | 4 | 2 cidades grandes (uma **ruína abandonada**, com mobs e sem NPCs), 3 vilarejos |
  | Cataclismo | extremo nordeste, cratera cercada por montanhas com 1–2 passagens | 70–100 | 5 | nenhum |

- Estradas ligam as cidades/vilarejos; perto das estradas o level é o mínimo
  da faixa, longe delas sobe (explorar fora da estrada é mais perigoso).
  Zona segura (`safe`) dentro das muralhas das cidades e no centro dos
  vilarejos. Cidade-ruína **não** é segura.
- Mobs desta parte: só os **existentes**, escalados pelo level da região.
  A parte 3 troca por mobs de bioma — então cada spawner tem `mob_id` e a
  lista de mobs por bioma/sub-região fica em **dados**
  (`data/world_layout.json` → `biome_mobs`), não no gerador.
- NPCs nas cidades novas = parte 5. Aqui: placa com o nome do lugar.

### Tiles novos — atlas `assets/tiles/biome_tiles.png` (source id 1 do TileSet)

8 colunas × 9 linhas de 32 px. **Nomes e coordenadas fixos** em
`assets/tiles/biome_tiles.json` (criado pelo coordenador; B e G só leem):
o agente G pinta por nome antes da arte existir; o agente B entrega a arte
nesse layout. Colisão: `full` = tile inteiro, `obj` = caixa menor, vazio =
livre.

| Linha | Col 0–7 |
|---|---|
| 0 | plains_grass_0, plains_grass_1, plains_grass_2, plains_flowers, road_cobble_0, road_cobble_1, road_dirt_0, road_dirt_1 |
| 1 | sand_0, sand_1, beach_sand, sea_shallow, sea_deep_0 (full), sea_deep_1 (full), dock_wood_0, dock_wood_1 |
| 2 | desert_sand_0, desert_sand_1, desert_sand_2, dune_ridge, desert_rock (obj), cracked_earth, oasis_water (full), sandstone_floor |
| 3 | sandstone_wall_0 (full), sandstone_wall_1 (full), adobe_wall_0 (full), adobe_wall_1 (full), cactus_0 (obj), cactus_1 (obj), palm_tree (obj), desert_skull |
| 4 | snow_0, snow_1, snow_2, ice_0, frozen_water (full), snow_path, snow_rock (obj), ice_crystal (obj) |
| 5 | snow_stone_wall_0 (full), snow_stone_wall_1 (full), timber_wall_0 (full), timber_wall_1 (full), pine_snow_0 (obj), pine_snow_1 (obj), ruin_wall_0 (full), ruin_wall_1 (full) |
| 6 | scorched_earth_0, scorched_earth_1, ash_0, obsidian_0, obsidian_wall (full), lava (full), crystal_glow (obj), meteor_rock (obj) |
| 7 | forest_floor_0, forest_floor_1, tall_tree_0 (obj), tall_tree_1 (obj), tribal_tent (obj), tribal_totem (obj), campfire (obj), mountain_wall (full) |
| 8 | well (obj), market_stall (obj), signpost (obj), barrel (obj), fence_h (full), fence_v (full), house_roof_0 (full), house_roof_1 (full) |

### Agente G — gerador do overworld

Dono de: novo `tools/build_overworld.gd`, `scenes/world/world_overworld.tscn`
(+ cena de tiles), `data/world_layout.json` (novo: biomas, assentamentos com
nome/posição/tipo, estradas, entradas reservadas, `biome_mobs`),
`data/regions.json` (regiões do overworld; manter Cripta/Caverna; migrar as
do mapa `town`), `scripts/world/world_manager.gd`,
`scripts/globals/save_system.gd` (migração), `scenes/world/world_town.tscn`
(aposentar), `tools/check_tile_collisions.gd` (incluir o overworld),
`assets/tiles/world_tileset.tres` (adicionar a source 1 com colisões lidas do
JSON), placeholder do atlas, nova checagem `tools/check_overworld_v7.gd`.

- G1. Gerador por script, determinístico (seed fixa): bordas orgânicas entre
  biomas (ruído), estradas, rios/lagos, costa com mar a leste e sul,
  montanhas em volta da cratera, cidades com muralha e casas, vilarejos com
  cerca/casas, acampamentos tribais (tendas, totem, fogueira, mobs mais
  fortes), entradas reservadas de dungeon (2–3 por bioma, marcadas).
- G2. Se `biome_tiles.png` ainda não existir, gerar um **placeholder** por
  código (cores chapadas por nome) no mesmo layout — B substitui depois.
- G3. Regiões do overworld (bioma + sub-regiões: estrada, mata fechada,
  acampamentos, ruína, cratera), `safe` nas cidades/vilarejos.
- G4. Spawners espalhados (várias centenas), `mob_id` vindo de
  `biome_mobs`, level pela região.
- G5. Migração de save: mapa `town` → `overworld` na posição equivalente.
  Player novo nasce na cidade da Floresta.
- G6. Checagem: tamanho, toda cidade/vilarejo alcançável a pé a partir do
  spawn (BFS), Cripta/Caverna funcionando, regiões cobrindo o mapa, nenhum
  spawner em tile bloqueado, save antigo migrado.

### Agente B — arte dos biomas (teto: 60 gerações)

Dono de: `assets/tiles/biome_tiles.png`, `assets/tiles/src_biomes/`, novo
`tools/build_biome_tiles.py`, `assets/CREDITS.md` (seção de tiles de bioma).

- B1. Mesmo método do agente T da v6: `create_topdown_tileset` standard (1
  geração) para terrenos, tiles "cheios" recortados, variações por código;
  objetos por `create_1_direction_object` em lote (~10 gerações por lote de
  até 64). Estilo medieval sombrio, coerente com `world_tiles.png`.
- B2. Entregar exatamente o layout acima. Prévia: atlas ampliado e mosaico
  por bioma com um personagem por cima.

### Agente P — desempenho e mapa

Dono de: `scripts/world/enemy_spawner.gd`, `scripts/globals/world_regions.gd`,
`scenes/ui/minimap.*`, nova tela de mapa-múndi (`scenes/ui/world_map.*`,
tecla **M**; ação no `project.godot`), `scripts/world/grid.gd` (só se
preciso), nova checagem `tools/check_perf_v7.gd`.

- P1. Spawners **dormentes** longe do player (ex.: > 40 células): não
  instanciam mob; ao se afastar, mob fora de combate é recolhido. Respawn
  usa o level real (pendência da parte 1).
- P2. `WorldRegions.region_at` indexado por mapa (e grade espacial se
  preciso) — centenas de regiões sem custo por frame.
- P3. Minimapa num mapa de 600 × 450 (pré-render por chunk ou só a
  vizinhança), com marcador de quest.
- P4. Mapa-múndi (M): overworld inteiro com nomes de cidades/vilarejos,
  biomas, posição do player e névoa de áreas visitadas (salva no save).
  Teclado/gamepad.
- P5. Checagem de desempenho headless: overworld com todos os spawners,
  tempo de frame médio/máximo andando de ponta a ponta; mobs vivos limitados.

### Validação (todos)

Save real nunca tocado (`APPDATA=<scratch>`, `-- --save-path=<scratch>/`).
`--import` 2×, `--quit-after 600`, todas as checagens existentes + as novas.

## Status da parte 2 (2026-12-22)

Parte 2 concluída. Merges na `main` local, sem push: `6db9d96` (G,
`d8aaff0`), `19ad37e` (P, `73b9661`), `b80707f` (B, `1080c08`); hook do
`MapFog` no save `49b10a0` e uid `f05b713` (coordenador); cursor do mouse
com o jogo pausado `f55d035` (coordenador); QA `b1baed5` (merge a definir
pelo coordenador). Documentação: README (testar a parte 2, controles M/N,
mapa e lugares por bioma, checagens com o comando do perf),
`docs/architecture.md` (seção "Mundo grande"), `docs/adding_content.md`
(receitas do gerador, assentamento, estrada, bioma, `biome_mobs`, cidade
inicial, abrir entrada de dungeon, arte dos biomas) e a seção "Rodada v7 —
parte 2" do `docs/devlog.md`.

Gerações: **28** de 60 (B: 18 tilesets standard, 3 descartados, + 1 lote
de objetos de 10). Saldo PixelLab ~1028.

Checagens finais (todas 0 falhas, save isolado): aparência 171, jornada
1041, lendários 406, overworld 197, paper doll ok, desempenho 55 (`--fixed-fps
60`), regiões 770, colisões 0, integração 52.

| Item do contrato | Status | Onde |
|---|---|---|
| Overworld contínuo ~600 × 450, Cripta/Caverna por `MapExit` | ✅ 600 × 450, origem (−110, −230) | `scenes/world/world_overworld.tscn` + `overworld_tiles.tscn` (~4,7 MB), gerados |
| Cidade atual = cidade grande da Floresta, entradas preservadas | ✅ colada **sem** deslocamento (Bastião do Carvalho); `world_town.tscn` apagado | `build_overworld.gd` (`TOWN_NODES`, `TOWN_SPAWNERS`, `TOWN_CORRIDORS`, `TOWN_SIGN_CELL`) |
| Biomas, levels e tiers da tabela | ✅ faixas `road`/`wild`/`deep` por distância da estrada (14/34); cratera `pass`/`rim`/`core` | `data/world_layout.json` → `biomes`, `band_distance` |
| Assentamentos por bioma | ✅ Floresta 1+3, Planícies 2 (porto)+6, Deserto 1+5, Neve 2 (ruína)+3; 6 acampamentos (3 Floresta, 3 Deserto) | `world_layout.json` → `settlements`, `camps` |
| Estradas, zona segura nas cidades/vilarejos, ruína não segura | ✅ 28 estradas; 22 zonas seguras; Valgelo nv 58–68 | `roads`, `SafeZone_<id>`, regiões `ow_safe_*`, `ow_ruin_valgelo` |
| Mobs existentes por bioma em dados | ✅ 491 spawners + 21 do Bastião, `metadata/mob_pool` | `world_layout.json` → `biome_mobs` |
| Placa com o nome do lugar | ✅ grupo `place_sign` | `Placa_<id>` |
| G1. Gerador determinístico, ruído, rios/lagos, costa, cratera com passagens | ✅ ~8 s; 2 passagens | `tools/build_overworld.gd` (`--tileset`, `--placeholder`, `--preview=`) |
| G2. Placeholder do atlas | ✅ | `_make_placeholder` |
| G3. Regiões do overworld | ✅ 54 (safe 100, ruína 50, acampamentos 20, passagens 15, clareiras 10, arredores 5, fundo 0) | `data/regions.json` (reescritas pelo gerador) |
| G4. Spawners espalhados com level da região | ✅ | idem |
| G5. Migração do save; player novo na cidade da Floresta | ✅ save v3, `migrate()`; `MAP_ALIASES` town→overworld | `save_system.gd`, `world_manager.gd` |
| G6. Checagem | ✅ 197 ok | `tools/check_overworld_v7.gd` |
| Entradas reservadas "Em breve" (2–3 por bioma) | ✅ 11 | `Dungeon_<id>` (`map_exit.gd`, abre ao registrar o mapa) |
| B1/B2. Atlas 8 × 9 no layout fixo, arte PixelLab | ✅ 28 gerações | `assets/tiles/biome_tiles.png`, `tools/build_biome_tiles.py`, `assets/tiles/src_biomes/` |
| P1. Spawners dormentes; respawn com level real | ✅ raio 40, folga 8, só mapa com lado > 160 | `enemy_spawner.gd` (`dormancy_enabled`) |
| P2. `region_at` indexado | ✅ baldes de 16 células, `region_at_linear` de referência | `world_regions.gd` |
| P3. Minimapa em 600 × 450 com marcador de quest | ✅ pré-render compartilhado; tecla **N** / L3 | `map_render.gd`, `minimap.gd` |
| P4. Mapa-múndi (M) com nomes, biomas, player, névoa salva | ✅ tecla **M** / R3; névoa no save (`map_fog`) | `world_map.gd/.tscn`, autoload `MapFog` |
| P5. Checagem de desempenho | ✅ 55 ok (exige `--fixed-fps 60`) | `tools/check_perf_v7.gd` |
| Grade rápida (extra) | ✅ ~3× | `grid.gd` (`_fast_walk`) |
| Cursor nos menus (extra) | ✅ | `scenes/ui/crosshair.gd` |

Números do QA: carga a frio do overworld ~2,8 s no 1º frame
(`TileMapLayer` 600 × 450); volta de dungeon ~1,85 s sob o fade; ~120 FPS
andando.

Pendências para as próximas partes:

- **Travada de carga** do overworld: chunks/streaming do `TileMapLayer` ou
  manter o overworld em memória durante as dungeons.
- Transições entre biomas em escadinha; chão da ruína ruidoso.
- Aviso de região perigosa persiste alguns segundos após sair
  (`world_regions.gd:403`).
- Cais do Porto da Bruma não conferido em tela.
- Placas de mobs vizinhos sobrepostas (`nameplate.gd`).
- HUD cobre o canto do minimapa grande.
- Spawn (0,0) vs `PlayerSpawn` (−1,−1) — conferir o ponto de partida.
- Herdadas da parte 1: loja vende lendário sem confirmação.
- Parte 3: trocar `biome_mobs` por mobs de bioma e gerar de novo. Parte 4:
  abrir as entradas (`WorldManager.MAPS` + `PlayerSpawn` na dungeon +
  saída de volta + `Marker2D` de volta no overworld; receita em
  `docs/adding_content.md`). Parte 5: NPCs nas cidades novas.

---

## Parte 3 — Mobs por bioma (contrato)

Iniciada em 2026-12-22. Base: `main` em `febf0d3`. Teto de gerações da
parte: **240** (N1 110 + N2 130; V 0). Saldo no início: ~1028.

### Decisões do coordenador

- Cada bioma ganha mobs próprios: **12 novos gerados** (PixelLab, receita da
  v5 em `docs/adding_content.md`: `create_character` + `animate_character`,
  `tools/build_pixellab.py`, ~13 gerações por mob na v5) e **variantes por
  código** (recolor/ajuste de sheets existentes, 0 gerações).
- Tamanho pelo porte (32 / 40 / 48 px), escala 1:1, vista low top-down,
  estilo medieval sombrio. Animações: walk, ataque (slash/shoot/cast),
  death; oeste = espelho do leste.
- Cada mob novo/variante: entrada em `data/mobs.json` (com `level` base =
  level em que os stats valem; ver fórmula no topo de `enemy.gd`), em
  `data/appearance.json` (`native`), loot fixo próprio (material do bioma +
  ouro) e **material novo** no `data/items.json` com ícone por código
  (recolor/edição de ícones existentes, 0 gerações) — exceto se o agente
  julgar que um lote `create_1_direction_object` (~10 gerações) vale a pena,
  dentro do teto.
- Conflito em `mobs.json`/`appearance.json`/`items.json` entre agentes é
  esperado: cada agente só **acrescenta** chaves novas; o coordenador junta
  por JSON.
- Integração no mundo (troca do `biome_mobs` do `data/world_layout.json`,
  mobs dos acampamentos tribais, regerar o overworld) fica para a etapa de
  integração depois do merge (coordenador/QA), não para N1/N2/V.

### Agente N1 — mobs novos: floresta, planícies, tribos (teto 110)

| id | nome (pt-BR) | bioma | porte | ataque | level base |
|---|---|---|---|---|---|
| `tribal_warrior` | Guerreiro Presa-Rubra | floresta (acampamentos) | 32 | melee | 15 |
| `tribal_shaman` | Xamã Presa-Rubra | floresta (acampamentos) | 32 | à distância (magia, projétil) | 16 |
| `blighted_treant` | Árvore Apodrecida | floresta funda | 48 | melee lento e forte | 18 |
| `bandit` | Bandoleiro | planícies | 32 | melee | 20 |
| `wild_boar` | Javali Selvagem | planícies | 32–40 (quadrúpede) | investida melee | 14 |
| `nomad_raider` | Saqueador das Dunas | deserto (acampamentos) | 32 | melee | 42 |

### Agente N2 — mobs novos: deserto, neve, cataclismo (teto 130)

| id | nome (pt-BR) | bioma | porte | ataque | level base |
|---|---|---|---|---|---|
| `mummy` | Múmia | deserto | 32 | melee | 35 |
| `giant_scorpion` | Escorpião Gigante | deserto | 40 (quadrúpede/aracnídeo) | melee (ferrão) | 38 |
| `yeti` | Yeti | neve | 48 | melee forte | 55 |
| `frost_wraith` | Espectro Gélido | neve (e ruína) | 32 | à distância (magia gelo) | 60 |
| `magma_golem` | Golem de Magma | cataclismo | 48 | melee forte | 85 |
| `void_horror` | Horror do Vazio | cataclismo (coração) | 48 | à distância (magia sombra) | 92 |

### Agente V — variantes por código (0 gerações)

Script reprodutível novo `tools/build_variants_v7.py` (mesmo estilo de
`tools/fix_sheets_v6.py`: lê sheets do git/arquivo, recolore por faixas de
cor, grava `assets/chars/pl_mob_<variante>.png/.json`). Pelo menos:

| id | base | bioma | ideia |
|---|---|---|---|
| `snow_wolf` | wolf | neve | pelagem branca/azulada |
| `jackal` | wolf | deserto | areia/caramelo, mais magro se der |
| `plains_wolf` | wolf | planícies | cinza-pardo |
| `frost_skeleton` | skeleton | neve | osso azulado, olhos ciano |
| `sand_skeleton` | skeleton | deserto | osso amarelado, trapos |
| `ash_skeleton` | skeleton | cataclismo | carvão com brasas |
| `ice_troll` | troll | neve | pele azul-gelo |
| `ash_troll` | cave_troll | cataclismo | pele cinza com rachaduras laranja |
| `sand_spider` | spider | deserto | caramelo |
| `ember_bat` | bat | cataclismo | asas avermelhadas |
| `lava_slime` | slime | cataclismo | laranja brilhante |
| `ice_slime` | slime | neve | ciano translúcido |
| `desert_orc` | orc | deserto | pele/armadura areia |
| `plains_goblin` | goblin | planícies | tons terrosos |

Stats/levels das variantes: a partir do mob base, com `level` base no meio
da faixa do bioma de destino (ver tabela da parte 2) e nomes pt-BR.

### Validação (todos)

Save real nunca tocado (`APPDATA=<subpasta própria do scratch>`,
`-- --save-path=<mesma subpasta>/`). **Cada agente usa só a sua subpasta no
scratchpad** (é compartilhado). `--import` 2×, `--quit-after 600`, todas as
checagens `tools/check_*.gd` (perf com `--fixed-fps 60`) + checagem nova
do agente (`tools/check_mobs_v7_<agente>.gd`: cada mob carrega, anima,
ataca, morre, solta loot, nameplate com level, cadáver 1:1).

## Status da parte 3 (2026-12-22)

Parte 3 concluída. Merges na `main` local, sem push: `d1132e6` (V,
`8cf7eb2`), `bc577af` (N2, `a5d1eb0`), `339fca2` (N1, `40f9c96`);
integração/QA `aee38b9`, `2e4b60b`, `d614a3b` (merge merge `4656ba3`). Antes do contrato: godmode (F12) e teleporte no mapa-múndi
(`febf0d3`). Documentação: README (mobs por bioma, testar a parte 3 com
F12/teleporte, checagens novas), `docs/architecture.md` (seção "Mobs por
bioma"), `docs/adding_content.md` (receitas de variante por código, custos
reais de mob PixelLab, colocar mob num bioma, simulação de balanceamento)
e a seção "Rodada v7 — parte 3" do `docs/devlog.md`.

Gerações: **133** de 240 (N1 63, N2 70; V, QA e docs 0). Saldo PixelLab
~895.

Checagens finais (todas 0 falhas, save isolado): aparência 171, jornada
1069, lendários 406, mobs N1 295, N2 223, V 498, overworld 197, paper doll
ok, desempenho 55 (`--fixed-fps 60`), regiões 784, colisões 0, integração
52, `sim_balance_v7` 0 alertas.

| Item do contrato | Status | Onde |
|---|---|---|
| 12 mobs novos gerados (N1 + N2), porte 32/40/48, walk/ataque/death, oeste espelhado | ✅ 12 (133 gerações) | `assets/chars/pl_mob_{tribal_warrior,tribal_shaman,blighted_treant,bandit,wild_boar,nomad_raider,mummy,giant_scorpion,yeti,frost_wraith,magma_golem,void_horror}` |
| Variantes por código (≥ 14) | ✅ 16 (+ `hellhound`, `frost_spider`) | `tools/build_variants_v7.py` (`--no-data`, `--preview=`, ids; `mods`) |
| Entradas em `mobs.json` (level base), `appearance.json` (`native`) | ✅ 28 | `data/mobs.json`, `data/appearance.json` |
| Material novo por mob, ícone por código | ✅ 28 materiais, 0 gerações | `data/items.json`; ícones por `build_variants_v7.py`, `build_mobs_v7_n2.py icons`, `build_mobs_v7_n1_icons.py` |
| Conjuradores à distância | ✅ Xamã (`fire_bolt` vermelho), Espectro (`ice_lance`, VFX novo), Horror (`dark_bolt`) | `mobs.json` → `visual.projectile`, `data/vfx.json` |
| Retoques por código das sheets N2 | ✅ marca `v7_n2_fix` | `tools/build_mobs_v7_n2.py fix` |
| Checagem por agente | ✅ N1 295, N2 223, V 498 | `tools/check_mobs_v7_{n1,n2,v}.gd` |
| Integração: `biome_mobs` por bioma/faixa/acampamento/ruína/cratera | ✅ elites com peso menor; ordem da lista conta | `data/world_layout.json` → `biome_mobs` |
| Integração: pools pequenos | ✅ `spawn_min` + `_reinforce_spawners()` (RNG seed + 7); 491 → 505 spawners | `world_layout.json` → `spawn_min`, `tools/build_overworld.gd` |
| Balanceamento | ✅ 5 mobs ajustados; 0 alertas | `tools/sim_balance_v7.gd`; `mods` no `build_variants_v7.py`; `mobs.json` |
| Modo de teste para a parte (extra) | ✅ F12 godmode, teleporte com botão direito / T / Y no mapa-múndi | `scripts/globals/debug_mode.gd`, `scenes/main.gd`, `scenes/ui/world_map.gd` |
| Documentação | ✅ | README, `architecture.md`, `adding_content.md`, devlog, CREDITS |

Mobs por bioma (level base; faixa de level do pool entre parênteses):

| Bioma | Mobs |
|---|---|
| Floresta | antigos perto da estrada e nos ermos; profundezas (11–20): Árvore Apodrecida 18 + Lobo, Goblins, Orc, Troll; acampamentos (13–20): Guerreiro 15 e Xamã 16 Presa-Rubra |
| Planícies (10–35) | Lobo Pardo 22, Goblin Pardo 22, Javali Selvagem 14, Bandoleiro 20 (ermos/profundezas), Orc e Troll |
| Deserto (25–50) | Chacal 37, Aranha das Areias 37, Esqueleto das Areias 37, Orc do Deserto 37, Múmia 35, Escorpião Gigante 38 (profundezas); acampamentos (43–50): Saqueador das Dunas 42 + Orc do Deserto |
| Neve (40–70) | Lobo da Neve 55, Aranha Gélida 55, Slime de Gelo 55, Esqueleto Gélido 55, Troll do Gelo 55 (elite), Espectro Gélido 60, Yeti 55 (elite); ruína (58–68): Esqueleto Gélido + Espectro |
| Cataclismo (70–100) | Cão Infernal 85, Esqueleto de Cinzas 85, Morcego de Brasa 85, Slime de Lava 85; bordas/coração: Troll de Cinzas 85 e Golem de Magma 85 (elites); coração (86–100): Horror do Vazio 92 (elite) |

Pendências para as próximas partes:

- **Skill sem teto** (`scripts/combat/stats.gd:322`, `compute_damage`):
  o bônus de dano por skill (`SKILL_DAMAGE_PER_LEVEL`) não tem limite;
  em level alto pode desequilibrar (o sim só estima o skill).
- **Mago frágil no cataclismo**: pela simulação, o mago do mesmo level
  perde para vários mobs da cratera sem curar (o cavaleiro passa).
- **Placas de nome sobrepostas** com mobs vizinhos
  (`scenes/ui/nameplate.gd:124`) — mais visível agora, com mobs grandes
  em grupo.
- **Pools pequenos sensíveis ao sorteio**: Escorpião Gigante (2
  spawners), Xamã Presa-Rubra (3), Horror do Vazio (4) dependem da seed,
  do peso e da ordem na lista.
- **Cor do projétil do xamã**: é o `fire_bolt` com cor vermelha; falta
  conferir/ajustar em tela.
- **Arte (ressalvas dos agentes)**: Xamã perde o cajado no cast lateral;
  rastro no golpe para oeste do Bandoleiro; cadáver achatado do
  Saqueador; Javali de costas anda pouco; Escorpião escuro demais na
  areia; Golem de costas parece de frente; Chacal é só recolor do lobo
  (não ficou mais magro); brasas das variantes do cataclismo são só cor
  (sem emissão/luz real).
- Herdadas: travada de carga do overworld, transições em escadinha,
  aviso de região que persiste, HUD sobre o minimapa grande, loja vende
  lendário sem confirmação.
- Parte 4: dungeons por bioma (abrir as 11 entradas, chefes, loot do
  cataclismo) — os mobs de bioma já servem de população. Parte 5: NPCs
  nas cidades novas.

## Status da parte 4 (2026-12-23)

Parte 4 concluída na rodada noturna. Merge na `main` local, sem push:
`9e30d2a` (Agente D, `247d44b`); crédito do Wyrm em `10fd22c`.
Documentação: README ("Dungeons e chefes", "Testar a v7 parte 4"),
`docs/architecture.md` ("Dungeons por bioma"), `docs/adding_content.md`
("Dungeon nova por bioma"), devlog ("Rodada v7 — parte 4").

Gerações: **13** (Wyrm Branco). Saldo PixelLab ~882.

Checagens: dungeons 496, colisões 0 em 14 mapas, overworld 227 (entradas
abertas) — 0 falhas.

| Item | Status | Onde |
|---|---|---|
| Abrir as 11 entradas "Em breve" | ✅ `Dungeon_<id>` abertos, volta em `FromDungeon_<id>` | `tools/build_overworld.gd`, `WorldManager.MAPS` |
| Dungeons geradas | ✅ 11, determinísticas por tema | `tools/build_dungeons_v7.gd` (`THEMES`), `world_layout.json` → `dungeons`, `scenes/world/world_dg_<id>.tscn` |
| Chefes por bioma | ✅ 10 por recolor/escala/aura + Wyrm Branco PixelLab | `tools/build_bosses_v7.py` (`BOSSES`, `MODS`), `mobs.json` |
| Loot forte; cataclismo com o melhor | ✅ baús `dg_<id>_reward` por tier (cataclismo 7500–8000 ouro + melhor equipamento) | `data/chests.json` |
| Regiões das dungeons | ✅ `dg_<id>`, `dg_<id>_deep`, sala do chefe | `data/regions.json` (gerado) |
| Checagem | ✅ | `tools/check_dungeons_v7.gd` |

| Dungeon | Bioma | Faixa | Chefe |
|---|---|---|---|
| Toca das Raízes | Floresta | 12–16 → 15–19 | Raiz-Mãe Apodrecida (nv 20) |
| Mina dos Anões Perdidos | Floresta | 14–18 → 17–21 | Capataz Pedra-Negra (nv 22) |
| Catacumbas de Altarrubra | Planícies | 24–28 → 27–32 | Bispo Ossudo de Altarrubra (nv 33) |
| Forte dos Bandidos | Planícies | 26–30 → 29–34 | Barão Corvo (nv 35) |
| Farol Afogado | Planícies | 33–37 → 36–40 | Capitão Afogado (nv 42) |
| Tumba do Rei Sem Nome | Deserto | 34–40 → 39–46 | O Rei Sem Nome (nv 48) |
| Ninho das Escorpiãs | Deserto | 40–45 → 44–50 | Rainha Escorpiã (nv 52) |
| Cripta Congelada | Neve | 68–72 → 71–76 | Arquilich Gélido (nv 78) |
| Caverna do Wyrm Branco | Neve | 69–74 → 73–78 | Wyrm Branco (nv 80) |
| Coração da Cratera | Cataclismo | 92–96 → 95–99 | Coração da Estrela Caída (nv 100) |
| Abismo de Cinzas | Cataclismo | 88–93 → 92–97 | Arauto das Cinzas (nv 100) |

Pendências: chefes morrem rápido para builds fortes da v9; o conteúdo
do baú escolhe a variante pelo arquétipo (`chest_class`).

## Status da parte 5 (2026-12-23)

Parte 5 concluída. Merge `2da6d28` (Agente C, `7305b07`). Documentação:
README ("NPCs, lojas e viagem", "Testar a v7 parte 5"),
`docs/architecture.md` ("Cidades, NPCs e viagem"),
`docs/adding_content.md` ("NPC, loja e rota de viagem"), devlog.

Gerações: **0**. Checagens: cidades 886, overworld 227 — 0 falhas.

| Item | Status | Onde |
|---|---|---|
| NPCs nas cidades e vilarejos (recolor) | ✅ 65 NPCs, 18 sheets por recolor | `world_layout.json` → `npcs`, `tools/build_npcs_v7.py`, `appearance.json` |
| Lojas por cidade | ✅ 12 novas (2 por cidade grande + 1 por bioma nos vilarejos) | `data/shops.json` |
| Carroça entre cidades | ✅ 5 cidades grandes | `scripts/world/travel.gd`, `world_layout.json` → `travel.cart` |
| Barco no porto | ✅ Porto da Bruma → Enseada do Sol Poente, Cabo Gelado | `travel.boat`, `travel.landings` |
| Confirmação ao vender lendário (pendência) | ✅ | `scenes/ui/shop_panel.gd` |
| Tecla de teste com os 15 lendários (pendência) | ✅ F8 | `scenes/main.gd` |
| Checagem | ✅ | `tools/check_cities_v7.gd` |

Pendências: NPCs novos sem quests. As herdadas da parte 3 (carga do
overworld, placas sobrepostas, aviso persistente, transições, xamã) foram
resolvidas nas pendências da v9 (`2fe700f`); "skill sem teto" e "mago
frágil no cataclismo" viraram a v9 (teto 100; mago puro ainda frágil
contra chefes). Ressalvas de arte da parte 3 continuam.
