# Roadmap v2 — expansão de conteúdo + arte

> **Status: concluída em 2026-12-21** (merges `ab7aa50` — mecânicas e
> `80da903` — arte). Histórico e decisões em [`devlog.md`](devlog.md).
> ✅ = entregue · ⏳ = existe nos dados mas ainda não está no jogo.

Plano compartilhado entre os agentes de trabalho. Os IDs abaixo são o
**contrato**: o agente de mecânicas cria os dados com esses IDs e o agente de
assets cria os sprites com esses mesmos nomes de arquivo.

## Convenção de sprites (lookup por nome, sem editar JSON) ✅

O código procura sprites por convenção de caminho
(`scripts/globals/sprite_lookup.gd`); se o arquivo não existir, cai no
placeholder colorido (ColorRect / body_color).

| Entidade | Caminho |
|---|---|
| Mob | `res://assets/sprites/mobs/<mob_id>.png` |
| Item (ícone) | `res://assets/sprites/items/<item_id>.png` |
| Classe do player | `res://assets/sprites/player/<class_id>.png` |
| NPC | `res://assets/sprites/npcs/<npc_id>.png` |
| Projétil de magia | `res://assets/sprites/fx/<spell_id>.png` (apontando para +X) |
| Projétil de mob | `res://assets/sprites/fx/<ranged.fx>.png` — ver abaixo |
| Ícone de magia (SpellBar) | `res://assets/sprites/spells/<spell_id>.png` (sem ele, usa o `fx/<spell_id>.png`) |
| Tiles | `res://assets/tiles/world_tiles.png` + `world_tileset.tres` |

Tamanho base: **32x32 px** (mobs grandes são escalados pelo
`visual.body_size`, não precisam de PNG maior).

Acréscimos ao contrato feitos durante a rodada:

- **`assets/sprites/spells/<spell_id>.png`** — ícones de magia para a barra
  (criado pelo agente de arte).
- **Campo `ranged.fx` em `data/mobs.json`** — nome do sprite do projétil de
  mobs à distância (`goblin_archer` → `enemy_arrow`, `necromancer` →
  `dark_bolt`). Sem o campo, usa `enemy_arrow`; sem o PNG, usa `ranged.color`.

## Mobs ✅

Existentes: `rat`, `spider`, `wolf`, `skeleton`, `troll`
Novos: ✅ `bat`, ✅ `slime`, ✅ `goblin`, ✅ `goblin_archer` (ataque à distância),
✅ `orc`, ⏳ `necromancer` (chefe; ataca à distância — dados e sprite prontos,
sem spawner no mapa; entra com a dungeon)

## NPCs (npc_id) ✅

Existentes: `merchant` (Vendedor), `villager` (Aldeã)
Novos: ✅ `blacksmith` (Ferreiro — vende armas/armaduras), ✅ `healer`
(Curandeira — poções e quest de coleta), ✅ `guard` (Guarda — quest de
conversa/entrega), ✅ `mage_trainer` (Mestre Arcano — vende pergaminhos de magia)

## Itens (item_id) ✅

Existentes: `gold_coin`, `rat_tail`, `spider_silk`, `wolf_pelt`, `bone`,
`troll_hide`, `small_health_potion`, `small_mana_potion`

Novos (todos em `data/items.json`, com ícone):
- ✅ Poções: `health_potion`, `mana_potion`, `stamina_potion`
- ✅ Armas: `rusty_sword`, `iron_sword`, `battle_axe`, `oak_staff`,
  `arcane_staff`, `short_bow`, `elven_bow`
- ✅ Armaduras (corpo): `leather_armor`, `chain_mail`, `plate_armor`, `mage_robe`
- ✅ Elmos: `leather_cap`, `iron_helmet`, `wizard_hat`
- ✅ Escudos: `wooden_shield`, `iron_shield`
- ✅ Materiais: `bat_wing`, `slime_gel`, `goblin_ear`, `orc_tusk`, `dark_essence`
- ✅ Quest: `healing_herb`, `sealed_letter`, `lost_amulet`
- ✅ Pergaminhos de magia: `scroll_fire_bolt`, `scroll_ice_lance`,
  `scroll_whirlwind`, `scroll_holy_arrow`, `scroll_great_heal`

## Magias (spell_id) ✅

Existentes: `magic_bolt`, `arrow_shot`, `heal_self`
Novas: ✅ `fire_bolt`, ✅ `ice_lance` (projétil + lentidão), ✅ `whirlwind` (área ao
redor do player, stamina), ✅ `holy_arrow` (×2 contra esqueleto/necromante),
✅ `great_heal`

## Quests ✅

✅ `herbal_remedy` (collect), ✅ `urgent_letter` (talk), ✅ `wolf_hunt` (kill),
✅ `troll_amulet` (collect com loot `only_during_quest`), além da antiga
`rat_problem`. Cadeia com `requires`.

## Mecânicas entregues ✅

- ✅ Equipamento (4 slots, restrição por classe, ataque/defesa/poder mágico)
- ✅ Defesa mitigando dano (mínimo 1)
- ✅ Stats por level (`stats_per_level`) e magias por level (`spells_by_level`)
- ✅ Pergaminhos ensinando magias; 5 slots de magia (teclas 1–5)
- ✅ Magia `area`, lentidão (`slow`), bônus por mob (`bonus_vs`)
- ✅ Mobs à distância com projétil hostil (layer 6 `EnemyProjectile`)
- ✅ Loot com `chance` e `only_during_quest`
- ✅ Quests `collect` e `talk`, `requires`, `on_start.give_items`, `reward.items`
- ✅ Tracker multi-quest e toasts
- ✅ TileMap da cidade com colisão + ferramentas em `tools/`

## Fora do escopo desta rodada

- Dungeon (etapa 10d) — fica para a próxima rodada, já com tiles prontos.
- Múltiplos slots de save.
