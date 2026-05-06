# Arquitetura

Visão geral de como o código está organizado e por quê.

## Princípios

1. **Dados separados de lógica**: mobs, items, quests e diálogos vivem em JSON dentro de `data/`. Adicionar conteúdo novo não exige mexer em código.
2. **Comunicação via EventBus**: sistemas (combate, inventário, quests) se comunicam por *signals* num autoload global, não por referências diretas. Isso evita acoplamento.
3. **Autoloads como singletons**: estado global e serviços ficam em `scripts/globals/` e são acessíveis de qualquer cena.

## Autoloads

Configurados em `project.godot` na seção `[autoload]`:

- **`GameState`** (`scripts/globals/game_state.gd`)
  Estado da partida atual: classe do player, level, XP, flags de quest. É o que o `SaveSystem` serializa.

- **`EventBus`** (`scripts/globals/event_bus.gd`)
  Lista central de signals globais. Quando uma mecânica nova precisar avisar outras (ex: `enemy_killed`), declare o signal aqui.

- **`SaveSystem`** (`scripts/globals/save_system.gd`)
  Lê/escreve `user://save_slot_1.json`. No Windows, `user://` resolve para `%APPDATA%\Godot\app_userdata\TibiaLikeRPG\`. Orquestra `save_game()`/`load_game()` chamando `serialize()`/`deserialize()` no Player (que delega ao Stats e Inventory) e no QuestLog. JSON inclui campo `version` para evolução de schema.

- **`ItemDB`** (`scripts/globals/item_db.gd`)
  Carrega `data/items.json` no boot. `ItemDB.get_item(id)` → dicionário com `name`, `description`, `type`, `value`, `stack`, `use_effect`.

- **`MobDB`** (`scripts/globals/mob_db.gd`)
  Carrega `data/mobs.json`. `MobDB.get_loot(id)` → array `[{item_id, count}, …]`. Stats dos mobs ainda vêm do `@export` na cena por enquanto.

- **`DialogueDB`** (`scripts/globals/dialogue_db.gd`)
  Carrega `data/dialogues.json`. `DialogueDB.get_dialogue(id)` → `{lines, choices}`.

- **`ShopDB`** (`scripts/globals/shop_db.gd`)
  Carrega `data/shops.json`. `ShopDB.get_shop(id)` → `{name, sell_price_ratio, stock}`.

- **`QuestDB`** (`scripts/globals/quest_db.gd`)
  Carrega `data/quests.json`. `QuestDB.get_quest(id)` → `{name, description, giver_npc_id, objective, reward}`.

- **`QuestLog`** (`scripts/globals/quest_log.gd`)
  Estado das quests do player: `not_started`/`active`/`completable`/`completed` + progresso. Ouve `EventBus.enemy_killed` e incrementa quests com `objective.type == "kill"`. Métodos: `start_quest`, `complete_quest`, `get_status`, `get_progress`, `get_active_id`. Aplica reward (gold/xp) ao entregar.

- **`SpellDB`** (`scripts/globals/spell_db.gd`)
  Carrega `data/spells.json`. `SpellDB.get_spell(id)` → `{name, type, resource, cost, cooldown, skill_track, ...}`. `type` ∈ `{projectile, self_heal}`.

## Cenas

- **`scenes/main.tscn`** — cena raiz, instancia o mapa atual, o player, a HUD e os painéis (inventário, diálogo, loja).
- **`scenes/player/player.tscn`** — `CharacterBody2D` + sprite + colisão + câmera + filho `Stats` + `MeleeArea` (Area2D para detectar inimigos no swing). Movimento, ataque, respawn, interação E em `player.gd`.
- **`scenes/world/world_town.tscn`** — mapa placeholder (chão verde + 4 paredes + 2 ratos + 2 NPCs). Será substituído por TileMap real quando tivermos tiles.
- **`scenes/ui/hud.tscn`** — `CanvasLayer` com barras de HP/Mana/Stamina/XP. Acha o player via grupo `"player"` e se conecta aos signals do `Stats` dele.
- **`scenes/ui/inventory_panel.tscn`** — toggle com `I`, mostra 20 slots, click usa item.
- **`scenes/ui/dialogue_panel.tscn`** — escuta `EventBus.dialogue_requested`, pausa o jogo, mostra linhas + choices clicáveis.
- **`scenes/ui/shop_panel.tscn`** — escuta `EventBus.shop_requested`, lista comprar/vender, integrado com `Inventory.gold`.
- **`scenes/enemies/enemy.tscn`** — `CharacterBody2D` genérico de inimigo (sprite vermelho + Stats + HPBar acima). AI em `scripts/enemies/enemy.gd`.
- **`scenes/npcs/npc.tscn`** — `StaticBody2D` genérico no grupo `"npc"`. Configure `npc_name`, `dialogue_id`, `shop_id` no inspector ao instanciar.

## Componentes reusáveis

- **`Stats`** (`scripts/combat/stats.gd`, `class_name Stats`)
  Node que mantém HP/Mana/Stamina/XP/level. Métodos: `take_damage`, `heal`,
  `spend_mana`, `spend_stamina`, `add_xp`, `refresh`. Emite signals locais
  (`hp_changed`, `damaged`, `died` etc) — quem precisa de eventos globais
  (player relayando `damaged` para `EventBus.player_damaged`) faz fora daqui.
  Stats não sabe se a entidade é player ou inimigo. Flag `is_dead` evita
  duplo-emit de `died` quando dois mobs batem no mesmo frame.

- **`Enemy`** (`scripts/enemies/enemy.gd`, `class_name Enemy`)
  AI: parado fora do aggro range; persegue dentro dele; bate em melee
  com cooldown. Ao morrer dropa loot (lendo `MobDB.get_loot(enemy_id)`),
  emite `EventBus.enemy_killed(self, xp_reward)` e dá `queue_free`. Para
  criar uma espécie nova, instancie `enemy.tscn` e ajuste os `@export` no
  inspector (max_hp via Stats, attack_damage, xp_reward, enemy_id que
  bate com a chave em `data/mobs.json`).

- **`Inventory`** (`scripts/inventory/inventory.gd`, `class_name Inventory`)
  20 slots + carteira de ouro separada. `add_item`/`remove_item`/
  `has_item`/`use_item`/`spend_gold`. Stack até 99 por slot. Ao usar item
  com `use_effect.heal` ou `use_effect.mana`, busca um `Stats` irmão e
  aplica. Signal `changed` → UI redraw, `gold_changed` → HUD.

- **`ItemPickup`** (`scripts/inventory/item_pickup.gd`)
  Area2D no chão. `_on_body_entered(player)` → `inventory.add_item`. Se
  inventário cheio, fica no chão com a quantidade que sobrou.

- **`NPC`** (`scripts/npcs/npc.gd`, `class_name NPC`)
  StaticBody2D no grupo `"npc"`. Tem `npc_id`, `npc_name`, `dialogue_id`,
  `shop_id` exportados. `interact()` emite `EventBus.dialogue_requested(self)`
  — quem abre a UI é o `DialoguePanel`. Player descobre o NPC mais próximo via
  `get_tree().get_nodes_in_group("npc")` quando aperta `E`, com raio de 56px.

- **`SpellCaster`** (`scripts/combat/spell_caster.gd`, `class_name SpellCaster`)
  Filho do player. `loadout: Array[String]` com IDs de spells. `cast(slot)`
  valida custo (`mana`/`stamina`) no `Stats` irmão, dispara cooldown,
  registra skill-up via `Stats.register_skill_use(track)` e roda o efeito
  conforme `type` da spell. Para `projectile`, instancia `Projectile` na
  direção do mouse e adiciona em `current_scene` (não no player — projétil
  não acompanha movimento do dono).

- **`Projectile`** (`scripts/combat/projectile.gd`, `class_name Projectile`)
  Area2D em layer 16 (PlayerProjectile, bit 4) com mask Enemy + World.
  Voa em `direction * speed`, `queue_free` ao colidir com enemy (deal
  damage no Stats) ou bater em parede ou exceder `max_range`.

- **`EnemySpawner`** (`scripts/world/enemy_spawner.gd`, `class_name EnemySpawner`)
  Node2D com `enemy_scene` + `respawn_delay`. Mantém 1 inimigo vivo. Ouve
  `tree_exited` do mob; após delay, instancia outro na mesma posição. O
  inimigo é adicionado ao `get_parent()` (mapa), não ao spawner, pra não
  ser afetado por transforms/visibility do spawner.

## Fluxo de combate

1. Player segura `attack` → `_try_attack()` em cooldown.
2. `Stats.spend_stamina` retorna `false` se não houver stamina suficiente; o swing falha sem consumir.
3. Caso contrário, percorre `MeleeArea.get_overlapping_bodies()` e chama `take_damage` no Stats de cada inimigo no grupo `"enemy"`.
4. Quando o `Stats` do inimigo zera HP, emite `died` → `Enemy._on_died` emite `EventBus.enemy_killed` e remove o nó.
5. Player escuta `EventBus.enemy_killed` e dá `add_xp`.
6. Inimigo bate no player chamando `take_damage` no Stats do player; player relaya para `EventBus.player_damaged`. Quando HP do player chega a 0, ele respawna no spawn inicial.

## Camadas de física

Definidas em `project.godot`:

| Layer | Nome | Uso |
|---|---|---|
| 1 | World | Paredes, obstáculos estáticos |
| 2 | Player | Player |
| 3 | Enemy | Inimigos |
| 4 | Interactable | NPCs, items no chão, alavancas |
| 5 | PlayerProjectile | Magias/projéteis do player |

## Ações de input

Definidas em `project.godot` (edite via *Project Settings → Input Map*):

- `move_up`, `move_down`, `move_left`, `move_right` — WASD + setas
- `attack` — botão esquerdo do mouse
- `interact` — tecla `E`
- `toggle_inventory` — tecla `I`
- `cast_1`, `cast_2`, `cast_3` — teclas `1`/`2`/`3` (slots do SpellCaster)
- `save_game`, `load_game` — teclas `F5`/`F9`

## Fluxo de diálogo e loja

1. Player aperta `E` → `_try_interact()` busca NPC mais próximo no grupo `"npc"` ≤56px.
2. `NPC.interact()` emite `EventBus.dialogue_requested(self)`.
3. `DialoguePanel` ouve, lê `DialogueDB.get_dialogue(npc.dialogue_id)`, pausa o jogo (`get_tree().paused = true`) e mostra. O painel está com `process_mode = ALWAYS` para continuar respondendo a clicks com o jogo pausado.
4. Click numa choice executa a `action`:
   - `close` → fecha, despausa, emite `EventBus.dialogue_closed`.
   - `goto` → muda pra outra entrada (campo `next`).
   - `open_shop` → fecha o diálogo e emite `EventBus.shop_requested(shop_id)`.
5. `ShopPanel` ouve `shop_requested`, lê `ShopDB.get_shop(shop_id)`, busca o `Inventory` do player via grupo `"player"`. Comprar gasta `gold` via `Inventory.spend_gold` e adiciona o item; vender remove o item e adiciona ouro a `value * sell_price_ratio`.
6. `Esc` ou botão "Fechar" sai da loja, despausa, emite `EventBus.shop_closed`.

## Fluxo de quest

1. Player fala com NPC. As `choices` do diálogo têm `condition: "quest_status:<id>:<status>"` — só aparecem se o status bater. Isso dá árvores diferentes pra mesmo NPC: oferecer (`not_started`) → progresso (`active`) → entregar (`completable`) → pós-quest (`completed`).
2. Choice action `start_quest` chama `QuestLog.start_quest(quest_id)` → emite `quest_started`.
3. Player mata mob alvo. `Enemy._on_died` emite `EventBus.enemy_killed(self, xp)` (passando o nó). `QuestLog._on_enemy_killed` lê `enemy.enemy_id` e incrementa quests ativas com objetivo correspondente. Emite `quest_progress`. Ao bater o `count`, status vira `completable` e emite `quest_completable`.
4. Player volta ao NPC. Choice `turn_in_quest` chama `QuestLog.complete_quest(quest_id)` → aplica reward (`gold` no `Inventory`, `xp` no `Stats`) e emite `quest_completed`.
5. HUD ouve os 4 signals e atualiza o tracker no canto superior direito.

## Fluxo de magias

1. Player aperta `1`/`2`/`3` → `_unhandled_input` chama `SpellCaster.cast(slot)`.
2. `SpellCaster` lê `loadout[slot]` → consulta `SpellDB.get_spell(id)`.
3. Valida cooldown e custo (`Stats.spend_mana` ou `spend_stamina`). Falha cedo se faltar.
4. Registra uso na trilha (`stats.register_skill_use("magic"/"ranged")`) — sobe nível a cada 10 usos.
5. Despacha por `type`:
   - `projectile`: instancia `Projectile`, `setup(direction, damage_com_skill_bonus, speed, range, source, color)`, adiciona em `current_scene`.
   - `self_heal`: chama `stats.heal(amount)`.
6. Emite `EventBus.spell_cast(spell_id, caster)` — HUD/UI/áudio escutam quando precisarem.

## Skill-up por uso

`Stats` tem 3 trilhas (`melee_skill`, `magic_skill`, `ranged_skill`) e contadores de usos. Cada `HITS_PER_SKILL_UP` (10) usos sobe 1 nível na trilha e emite `skill_changed(track, level)`. Dano de saída sai por `Stats.compute_damage(base, track) → base * (1 + skill * 0.02)`. O player chama `compute_damage` antes de aplicar `take_damage` no inimigo, pra que o skill afete tanto melee quanto projéteis.

## Save / Load

Padrão **componentes serializáveis**: cada nó com estado salvável expõe `serialize() -> Dictionary` e `deserialize(data: Dictionary)`. Isso evita acoplar o `SaveSystem` aos campos internos.

- `Stats.serialize()` → hp/mana/stamina/xp/level + 3 skills + counters de uso.
- `Inventory.serialize()` → array compacto `[{index, item_id, count}, …]` (só slots ocupados) + `gold`.
- `QuestLog.serialize()` → `{quests: {id: {status, progress}}}`.
- `Player.serialize()` → `{position, stats, inventory}` (delega aos componentes).

`SaveSystem.save_game()` agrega tudo em `{version, player, quests, flags}` e escreve em `user://save_slot_1.json`. O `load_game()` faz o caminho inverso. Hotkeys F5/F9 e auto-load no boot vivem em `scenes/main.gd` (script da cena raiz).

Ao deserializar, os componentes re-emitem signals (`refresh()` no Stats, `changed`/`gold_changed` no Inventory, `quest_started`/`quest_progress`/`quest_completable` no QuestLog) — isso garante que HUD/UI/diálogos reconfigurem automaticamente sem precisar `_ready` de novo.

**O que NÃO é salvo**: spawners e inimigos atuais (re-spawnam ao recarregar o mapa), cooldowns de spell, NPCs (fixos), HUD/UI state.

## Próximos sistemas (planejados)

- **Quest types extras**: `collect` (escutar `item_picked_up` ou checar inventário) e `talk` (escutar `dialogue_closed`).
- **Classes**: `data/classes.json` define base stats + spells iniciais; `SpellCaster.loadout` vem da classe. Tela de seleção no início.
- **Múltiplos slots de save**: hoje é 1 slot fixo. UI de slot picker + save/load por slot id.
- **TileMap real**: criar TileSet via editor a partir de spritesheets em `assets/tiles/`.
