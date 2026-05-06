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
  Lê/escreve `user://save_slot_1.json`. No Windows, `user://` resolve para `%APPDATA%\Godot\app_userdata\TibiaLikeRPG\`.

- **`ItemDB`** (`scripts/globals/item_db.gd`)
  Carrega `data/items.json` no boot. `ItemDB.get_item(id)` → dicionário com `name`, `description`, `type`, `value`, `stack`, `use_effect`.

- **`MobDB`** (`scripts/globals/mob_db.gd`)
  Carrega `data/mobs.json`. `MobDB.get_loot(id)` → array `[{item_id, count}, …]`. Stats dos mobs ainda vêm do `@export` na cena por enquanto.

## Cenas

- **`scenes/main.tscn`** — cena raiz, instancia o mapa atual, o player e a HUD.
- **`scenes/player/player.tscn`** — `CharacterBody2D` + sprite + colisão + câmera + filho `Stats` + `MeleeArea` (Area2D para detectar inimigos no swing). Movimento, ataque, respawn em `player.gd`.
- **`scenes/world/world_town.tscn`** — mapa placeholder (chão verde + 4 paredes + 2 ratos instanciados). Será substituído por TileMap real quando tivermos tiles.
- **`scenes/ui/hud.tscn`** — `CanvasLayer` com barras de HP/Mana/Stamina/XP. Acha o player via grupo `"player"` e se conecta aos signals do `Stats` dele.
- **`scenes/enemies/enemy.tscn`** — `CharacterBody2D` genérico de inimigo (sprite vermelho + Stats + HPBar acima). AI em `scripts/enemies/enemy.gd`.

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

## Ações de input

Definidas em `project.godot` (edite via *Project Settings → Input Map*):

- `move_up`, `move_down`, `move_left`, `move_right` — WASD + setas
- `attack` — botão esquerdo do mouse
- `interact` — tecla `E`

## Próximos sistemas (planejados)

- **Stats/Combate**: componente `Health`, `Stamina`, `Mana` reusável; hitboxes via Area2D.
- **Inventário**: `Inventory` resource serializável; slots de equipamento.
- **Quests**: máquina de estados simples lendo de `data/quests.json`; flags em `GameState.quest_flags`.
- **Diálogo**: árvore de nós em `data/dialogues.json`; UI em `scenes/ui/dialogue_box.tscn`.
- **TileMap real**: criar TileSet via editor a partir de spritesheets em `assets/tiles/`.
