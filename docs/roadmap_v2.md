# Roadmap v2 — expansão de conteúdo + arte

Plano compartilhado entre os agentes de trabalho. Os IDs abaixo são o
**contrato**: o agente de mecânicas cria os dados com esses IDs e o agente de
assets cria os sprites com esses mesmos nomes de arquivo.

## Convenção de sprites (lookup por nome, sem editar JSON)

O código procura sprites por convenção de caminho; se o arquivo não existir,
cai no placeholder colorido atual (ColorRect / body_color).

| Entidade | Caminho |
|---|---|
| Mob | `res://assets/sprites/mobs/<mob_id>.png` |
| Item (ícone) | `res://assets/sprites/items/<item_id>.png` |
| Classe do player | `res://assets/sprites/player/<class_id>.png` |
| NPC | `res://assets/sprites/npcs/<npc_id>.png` |
| Projétil de magia | `res://assets/sprites/fx/<spell_id>.png` |
| Tiles | `res://assets/tiles/...` (TileSet próprio) |

Tamanho base: **32x32 px** (mobs grandes como troll/boss podem ser 64x64).

## Mobs

Existentes: `rat`, `spider`, `wolf`, `skeleton`, `troll`
Novos: `bat`, `slime`, `goblin`, `goblin_archer` (ataque à distância),
`orc`, `necromancer` (chefe; ataca à distância)

## NPCs (npc_id)

Existentes: `merchant` (Vendedor), `villager` (Aldeã)
Novos: `blacksmith` (Ferreiro — vende armas/armaduras), `healer`
(Curandeira — poções e quest de coleta), `guard` (Guarda — quest de
conversa/entrega), `mage_trainer` (Mestre Arcano — vende pergaminhos de magia)

## Itens (item_id)

Existentes: `gold_coin`, `rat_tail`, `spider_silk`, `wolf_pelt`, `bone`,
`troll_hide`, `small_health_potion`, `small_mana_potion`

Novos:
- Poções: `health_potion`, `mana_potion`, `stamina_potion`
- Armas: `rusty_sword`, `iron_sword`, `battle_axe`, `oak_staff`,
  `arcane_staff`, `short_bow`, `elven_bow`
- Armaduras (corpo): `leather_armor`, `chain_mail`, `plate_armor`, `mage_robe`
- Elmos: `leather_cap`, `iron_helmet`, `wizard_hat`
- Escudos: `wooden_shield`, `iron_shield`
- Materiais: `bat_wing`, `slime_gel`, `goblin_ear`, `orc_tusk`, `dark_essence`
- Quest: `healing_herb`, `sealed_letter`, `lost_amulet`
- Pergaminhos de magia: `scroll_fire_bolt`, `scroll_ice_lance`,
  `scroll_whirlwind`, `scroll_holy_arrow`, `scroll_great_heal`

## Magias (spell_id)

Existentes: `magic_bolt`, `arrow_shot`, `heal_self`
Novas: `fire_bolt`, `ice_lance` (projétil + lentidão), `whirlwind` (área ao
redor do player, stamina), `holy_arrow`, `great_heal`

## Fora do escopo desta rodada

- Dungeon (etapa 10d) — fica para a próxima rodada, já com tiles prontos.
- Múltiplos slots de save.
