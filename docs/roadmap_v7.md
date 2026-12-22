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

1. **Fundação (esta rodada, 0 gerações)** — regiões com faixa de level,
   escala de mobs por level, loot por tier de área, lendários.
2. **Mundo grande** — overworld contínuo bem maior (gerador por script),
   5 biomas com cidades/vilarejos/tribos/estradas, tiles de bioma (PixelLab
   standard), spawners ativados por proximidade (desempenho).
3. **Mobs por bioma** — variantes por código + ~12 mobs novos gerados.
4. **Dungeons por bioma** — gerador reaproveitado, chefes, loot do
   cataclismo.
5. **Vida nas cidades** — NPCs, lojas, viagem rápida (porto/carroça).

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
`370dbca`) e `c32a298` (L, `92f777a`); QA `4db19fa` (merge a definir pelo
coordenador). Documentação: README (testar a v7, F11, regiões, lendários,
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
