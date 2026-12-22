# Roadmap v4 — grade de tiles, UI medieval e efeitos visuais

Contrato da rodada v4 (iniciada 2026-12-21). Mesmo modelo da v3: cada
agente é dono de arquivos; fora deles, só mudanças mínimas e localizadas.

**Status: ✅ entregue e validado pelo QA** — ver [Status da
entrega](#status-da-entrega-2026-12-21) no fim.

## Pedidos do usuário

1. Diminuir NPCs, mobs e personagens.
2. Inventário aberto **pausa** o jogo.
3. Loja no controle: só um item pode ser vendido e depois o cursor (foco) some.
4. Loja com barras de scroll horizontais.
5. Fundo dos menus com temática medieval.
6. Descrições dos itens que permitam comparar (ex.: um cajado vs. outro).
7. Mapa em tiles e movimentação sempre dentro dos tiles (inclusive mobs).
8. Magias e habilidades com mais efeitos visuais.

## Decisões do coordenador

- **Grade estilo Tibia**: `TILE = 32` px, alinhada ao TileMap existente
  (centro da célula = `célula * 32 + 16`). Segurar a direção anda tile a
  tile com interpolação suave; diagonal permitida (custo ×1,4 no tempo do
  passo) e só se os dois ortogonais estiverem livres (sem cortar quina).
  Uma criatura por tile (ocupação reservada no início do passo). Velocidade
  = tiles/s derivada do `speed`/`move_speed` atual.
- **Mobs** andam pela grade com `AStarGrid2D` por mapa (sólidos do
  TileMap + ocupação dinâmica), recalculado com moderação. Melee = alvo
  num tile adjacente (8 vizinhos). Ranged mantém distância em tiles.
  Leash/SafeZone continuam funcionando.
- **Projéteis e mira continuam livres** (não presos à grade). Magias de
  área continuam por raio em px.
- **Escala**: personagens cabem ~1 tile (LPC ~0,7; chefes/troll um pouco
  maiores, mas ≤ 1,5 tile), corpos e nameplates acompanham.
- **Tema medieval**: um `Theme` global (`assets/ui/medieval_theme.tres`
  aplicado em `project.godot` → `gui/theme/custom`), pergaminho/madeira com
  bordas (StyleBoxTexture 9-slice), fonte pixel com licença livre (OFL/CC0)
  se couber; assets CC0 ou gerados por script, com créditos.
- **Descrição de item**: tooltip rico + painel de detalhes (funciona no
  gamepad pelo foco), com stats, classe permitida, valor e **comparação
  com o item equipado no mesmo slot** (setas/cores verde/vermelho).

## Agentes e donos

| Agente | Dono de |
|---|---|
| **G — Grade/Movimento/Escala** | `scenes/player/player.gd` (movimento), `scripts/enemies/enemy.gd` (movimento/IA), `scripts/world/enemy_spawner.gd`, `scripts/world/boss_behavior.gd`, novo `scripts/world/grid*.gd` (autoload `Grid` se necessário), escala em `scripts/visual/character_visual.gd`/`data/appearance.json`, `scripts/combat/corpse.gd` (escala/posição), `scripts/npcs/npc.gd` (snap), cenas de mapa só para alinhar posições ao centro dos tiles, `tools/check_tile_collisions.gd` |
| **U — UI** | `scenes/ui/**` (exceto `hud.*`, `minimap.*`, `nameplate*`, que só recebem o tema), `assets/ui/**`, `project.godot` (só `gui/theme/custom` e fontes), `scripts/globals/item_db.gd` (texto de descrição/comparação), `data/items.json` (só campo `description`/`lore`) |
| **V — Efeitos visuais** | novo `scripts/vfx/**` + `scenes/vfx/**`, `assets/vfx/**`, partes visuais de `scripts/combat/spell_caster.gd`, `scripts/combat/projectile.gd`, `scripts/combat/area_fx.gd`, `scripts/combat/melee_fx.gd`, campo `vfx` em `data/spells.json`, números de dano flutuantes, tremor de câmera |

Depois: **QA** e **Documentação**.

## Interfaces

- `Grid` (G): `world_to_cell(pos) -> Vector2i`, `cell_to_world(cell) -> Vector2`,
  `is_walkable(cell)`, `is_occupied(cell)`, `reserve(cell, who)`, `release(cell, who)`.
  Player e Enemy expõem `current_cell: Vector2i` e `signal stepped(cell)`.
- VFX (V): autoload ou classe estática `VFX` com `spawn(effect_id, pos, params := {})`,
  `damage_number(pos, amount, kind)` (`kind`: normal/crit/heal/player_hit),
  `screen_shake(strength, duration)`. Sem arte/efeito → não faz nada (nunca quebra).
  Números de dano: V conecta em `Stats.damaged`/`healed` de forma genérica (ex.
  observando o grupo `enemy`/`player`), sem editar `stats.gd`.
- Descrição (U): `ItemDB.describe(item_id) -> String` e
  `ItemDB.compare_with_equipped(item_id, equipment) -> Array[{label, delta}]`.

## Status da entrega (2026-12-21)

Rodada concluída e mesclada na `main` (merges `7dec4da` U, `bc1500d` G,
`bf6bc6b` V — sem conflito no coordenador; o V trouxe a `main` para a
branch dele em `97e0483`). QA pós-merge: `9371544`, `c34690f`, `868ebea`. Documentação:
README, `docs/architecture.md`, `docs/adding_content.md` e a seção
"Rodada v4" do `docs/devlog.md`.

| Pedido / item do contrato | Status | Onde |
|---|---|---|
| 1. Diminuir personagens (~1 tile; chefes/troll ≤ ~1,5) | ✅ | `appearance.json` → `defaults.scale` (LPC 0,7; DCSS ÷ 28), `CharacterVisual.base_scale/static_scale_for_mob`, `corpse.gd`, colisões menores |
| 2. Inventário pausa | ✅ | `UIPause` (pausa compartilhada entre todos os painéis), `inventory_panel.gd` |
| 3. Foco da loja no controle | ✅ | reconstrução adiada + `UIFocus.remember/restore` (`shop_panel.gd`, `loot_panel.gd`) |
| 4. Loja sem scroll horizontal | ✅ | linhas ícone \| nome + preço \| botão; só scroll vertical |
| 5. Menus com tema medieval | ✅ | `assets/ui/medieval_theme.tres` (global) + `medieval_hud_theme.tres`, gerados por `tools/build_ui_textures.py` + `tools/build_ui_theme.gd`; fontes OFL |
| 6. Descrição para comparar itens | ✅ | `ItemDB.describe/compare_with_equipped/compare_bbcode`, `ItemInfo`, `ItemDetails`, `ItemButton`/`ItemLabel`; raridade por `tier` ou `value` |
| 7. Movimento em tiles (player e mobs) | ✅ | autoload `Grid` (walkability, ocupação, A*, linha de visão), `GridMover`, `player.gd`, `enemy.gd`, spawner/leash/lacaios por tile |
| 8. Mais efeitos visuais nas magias | ✅ | autoload `VFX`, `data/vfx.json`, campo `vfx` em todas as 17 magias, projéteis de mob, golpe, chefes |
| Interface `Grid` (`world_to_cell`, `cell_to_world`, `is_walkable`, `is_occupied`, `reserve`, `release`) | ✅ | `scripts/world/grid.gd` (+ `can_step`, `find_path`, `has_line_of_sight`, `nearest_free`…) |
| `current_cell` + `signal stepped(cell)` em Player e Enemy | ✅ | `player.gd`, `enemy.gd` |
| Interface `VFX` (`spawn`, `damage_number`, `screen_shake`; sem efeito → nada) | ✅ | `scripts/vfx/vfx.gd` |
| Números de dano sem editar `stats.gd` | ✅ | `VFX` observa `SceneTree.node_added` e conecta `damaged`/`healed`/`died` |
| Pontos do mapa no centro do tile, 1 por tile | ✅ | `world_town.tscn` etc.; `tools/check_tile_collisions.gd` confere |
| Projéteis/mira/raio de área livres | ✅ (mantido) | — |

Extras além do contrato: tremor de tela configurável
(`game/vfx/screen_shake`), auras de buff e status (lentidão, atordoamento,
fúria) presas ao personagem, "tranco" visual no acerto, mobs à distância
que recuam e só atiram com linha de visão, leash com tempo proporcional à
distância.

Pendências/ressalvas (detalhes no devlog): tremor sem opção dentro do
jogo (só em Configurações do Projeto); nenhum item com `tier` explícito.
Resolvidos pelo QA: `MeleeArea` removido; save alternativo para testes
(`--save-path=` / `TIBIA_SAVE_PATH`); `impact_delay` no Meteoro/Chuva.
