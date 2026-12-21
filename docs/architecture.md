# Arquitetura

Visão geral de como o código está organizado e por quê.

## Princípios

1. **Dados separados de lógica**: mobs, itens, magias, classes, quests,
   diálogos e lojas vivem em JSON dentro de `data/`. Adicionar conteúdo novo
   quase nunca exige mexer em código.
2. **Comunicação via EventBus**: sistemas (combate, inventário, quests, UI)
   se comunicam por *signals* num autoload global, não por referências
   diretas. Isso evita acoplamento: o QuestLog não conhece o Player, a HUD
   não conhece o SpellCaster etc.
3. **Autoloads como singletons**: estado global e serviços ficam em
   `scripts/globals/` e são acessíveis de qualquer cena.
4. **Componentes como nós-filhos**: o Player é um `CharacterBody2D` com
   filhos `Stats`, `Inventory`, `Equipment`, `SpellCaster`, `MeleeFX`. Cada
   componente acha os irmãos via `get_parent().get_node_or_null(...)`.
5. **Arte separada de gameplay**: os scripts em `scripts/visual/` só trocam
   textura/flip/flash. A lógica (enemy.gd, npc.gd, player.gd) não sabe se há
   sprite ou placeholder.

## Autoloads

Configurados em `project.godot` na seção `[autoload]` (nessa ordem):

- **`GameState`** (`scripts/globals/game_state.gd`)
  `player_class` (vazio = partida nova → tela de seleção) e `quest_flags`
  (`set_flag`/`get_flag`, emite `flag_changed`).

- **`EventBus`** (`scripts/globals/event_bus.gd`) — lista central de signals
  globais (tabela completa abaixo).

- **`ItemDB`** (`scripts/globals/item_db.gd`) — carrega `data/items.json`.
  `get_item(id)`, `has_item`, `all_ids`, e helpers de equipamento:
  `get_equip(id)` (bloco `equip` ou `{}`), `is_equipable`,
  `class_can_equip(item_id, class_id)` e `equip_summary(id)` (texto
  "Ataque 7 · Defesa 2 · Classes: …" usado em tooltips e na loja).

- **`MobDB`** (`scripts/globals/mob_db.gd`) — carrega `data/mobs.json`.
  `get_mob(id)` devolve **tudo** do mob (stats, `ranged`, `defense`,
  `visual`, `loot`); `get_loot(id)` atalho para o array de loot. Os stats
  **vêm do JSON**: `Enemy._apply_mob_config()` sobrescreve os `@export` da
  cena com os valores do MobDB.

- **`DialogueDB`** (`scripts/globals/dialogue_db.gd`) — carrega
  `data/dialogues.json`. `get_dialogue(id)` → `{lines, choices}`.

- **`ShopDB`** (`scripts/globals/shop_db.gd`) — carrega `data/shops.json`.
  `get_shop(id)` → `{name, sell_price_ratio, stock: [{item_id, price}]}`.

- **`QuestDB`** (`scripts/globals/quest_db.gd`) — carrega
  `data/quests.json`. `get_quest(id)` → `{name, description, giver_npc_id,
  requires?, on_start?, objective, reward}`.

- **`QuestLog`** (`scripts/globals/quest_log.gd`) — estado das quests do
  player (ver [Fluxo de quests](#fluxo-de-quests)).

- **`SpellDB`** (`scripts/globals/spell_db.gd`) — carrega
  `data/spells.json`. `get_spell(id)`, `has_spell`, `class_can_learn(spell,
  class)`. `type` ∈ `{projectile, self_heal, area}`.

- **`PlayerClassDB`** (`scripts/globals/player_class_db.gd`) — carrega
  `data/classes.json`. `get_class_def(id)`. (Não se chama `ClassDB` porque
  esse nome já é um singleton nativo do Godot; e o método não é
  `get_class` porque `Object.get_class()` já existe.)

- **`SaveSystem`** (`scripts/globals/save_system.gd`) — lê/escreve
  `user://save_slot_1.json` (ver [Save / Load](#save--load)).

`SpriteLookup` (`scripts/globals/sprite_lookup.gd`) **não** é autoload: é uma
classe estática (`class_name SpriteLookup`, `extends RefCounted`) chamada
como `SpriteLookup.for_mob("rat")`.

## Signals do EventBus

| Signal | Quem emite | Quem escuta |
|---|---|---|
| `player_damaged(amount, source)` | Player (relay de `Stats.damaged`) | — (gancho p/ áudio/UI) |
| `player_died()` | Player | — |
| `enemy_killed(enemy, xp_reward)` | Enemy ao morrer | Player (XP), QuestLog (kill) |
| `item_picked_up(item_id, amount)` | ItemPickup | — |
| `flag_changed(key, value)` | GameState | — |
| `dialogue_requested(npc)` | NPC.interact() | DialoguePanel |
| `dialogue_closed()` | DialoguePanel | — |
| `shop_requested(shop_id)` | DialoguePanel (`open_shop`) | ShopPanel |
| `shop_closed()` | ShopPanel | — |
| `quest_started(id)` / `quest_progress(id, cur, total)` / `quest_completable(id)` / `quest_completed(id)` | QuestLog | HUD (tracker) |
| `spell_cast(spell_id, caster)` | SpellCaster | Projectile (descobre qual sprite de FX usar) |
| `skill_changed(track, level)` | **ninguém ainda** (o `Stats.skill_changed` local não é repassado) | — |
| `game_saved()` / `game_loaded()` | main.gd | HUD (toast, refresh do tracker) |
| `class_applied(class_id)` | Player.apply_class | SpellBar, player_sprite.gd |
| `inventory_changed()` | Player (relay de `Inventory.changed`) | QuestLog (quests `collect`) |
| `equipment_changed(slot, item_id)` | Equipment | — (a UI do inventário usa o signal local `Equipment.changed`) |
| `spell_learned(spell_id)` | SpellCaster.learn_spell | — |
| `loadout_changed()` | SpellCaster (aprender/load), Player.apply_class | SpellBar (reconstrói os slots) |
| `player_leveled_up(level)` | Player (relay de `Stats.leveled_up`) | — |
| `toast_requested(message)` | qualquer sistema | HUD (mensagem no topo) |

**Regra**: quando uma mecânica nova precisar avisar outras, declare o signal
aqui com um comentário de quem emite e quem escuta.

## Cenas

- **`scenes/main.tscn`** + `main.gd` — cena raiz: `World` (world_town), `Player`,
  `HUD`, `InventoryPanel`, `DialoguePanel`, `ShopPanel`. O `main.gd` decide no
  boot entre auto-load do save e tela de seleção de classe, e trata F5/F9.
- **`scenes/player/player.tscn`** — `CharacterBody2D` (layer 2, mask 1) com
  `Sprite2D` (+ `player_sprite.gd`), colisão, `Camera2D`, `Stats`,
  `Inventory`, `MeleeArea` (Area2D, raio 38, mask Enemy), `SpellCaster`,
  `MeleeFX`, `Equipment`. Lógica em `player.gd`.
- **`scenes/world/world_town.tscn`** — o mapa: instância de `TownTiles`
  (TileMap), 4 paredes invisíveis nas bordas (`Walls`), `PlayerSpawn`,
  spawners de mobs, os 6 NPCs e 3 ervas no chão.
- **`scenes/world/town_tiles.tscn`** — TileMap da cidade, 2
  `TileMapLayer`: `Ground` (chão, água, muralha, paredes de casa) e
  `Objects` (árvores, fonte, estátuas, caixas…). Ver [TileMap](#tilemap).
- **`scenes/enemies/enemy.tscn`** — `CharacterBody2D` genérico (layer 3,
  mask 1): `Body` (ColorRect placeholder), `Sprite` (+ `mob_sprite.gd`),
  colisão, `Stats`, `HPBar`, `MeleeFX`. Vira qualquer mob via `enemy_id`.
- **`scenes/npcs/npc.tscn`** — `StaticBody2D` genérico (layer 1): `Body`,
  `Sprite` (+ `npc_sprite.gd`), colisão, `NameLabel`.
- **`scenes/combat/projectile.tscn`** — `Area2D` com `Body` (ColorRect) e
  colisão; script `projectile.gd`.
- **`scenes/ui/hud.tscn`** — barras, ouro, `QuestTracker`, `SpellBar`,
  `Crosshair`, `Toast`.
- **`scenes/ui/inventory_panel.tscn`** — `I` abre/fecha; linha de
  equipamento + resumo de bônus + grade de 20 slots (montados em código).
- **`scenes/ui/dialogue_panel.tscn`** / **`shop_panel.tscn`** — pausam o
  jogo (`get_tree().paused = true`) e têm `process_mode = ALWAYS`.
- **`scenes/ui/class_select.tscn`** — cards de classe montados a partir do
  PlayerClassDB (retrato via SpriteLookup, stats, ganho por level,
  equipamento e magias iniciais).

## Componentes reusáveis

- **`Stats`** (`scripts/combat/stats.gd`) — HP/Mana/Stamina/XP/level,
  defesa, skills. Métodos: `take_damage` (aplica `mitigate`), `heal`,
  `spend_mana`/`spend_stamina`, `gain_mana`/`gain_stamina`, `add_xp`,
  `compute_damage`, `register_skill_use`, `apply_class_stats`, `refresh`.
  Signals locais: `hp_changed`, `mana_changed`, `stamina_changed`,
  `xp_changed`, `damaged`, `healed`, `died`, `skill_changed`, `leveled_up`.
  Não sabe se é player ou inimigo. `is_dead` evita emitir `died` duas vezes.

- **`Equipment`** (`scripts/inventory/equipment.gd`) — 4 slots (`weapon`,
  `armor`, `helmet`, `shield`), cada um guarda só o `item_id`. Os bônus são
  lidos do bloco `equip` do item no ItemDB **na hora** — rebalancear o JSON
  reflete inclusive em saves antigos. Métodos: `equip_from_inventory(index)`,
  `equip_direct(item_id)` (equipamento inicial, ignora classe), `unequip(slot)`,
  `get_attack(track)`, `get_defense()`, `get_magic_power()`, `clear()`.
  A cada mudança empurra a defesa total para `Stats.defense`.

- **`Inventory`** (`scripts/inventory/inventory.gd`) — 20 slots + carteira
  de ouro. `add_item` (devolve o que não coube), `remove_item`,
  `take_from_slot`, `count_item`, `has_item`, `spend_gold`, `use_item`.
  `use_item` decide pelo item: tem `equip` → repassa ao `Equipment`; tem
  `use_effect.learn_spell` → repassa ao `SpellCaster` (só consome se
  aprendeu); `heal`/`mana`/`stamina` → aplica no `Stats`.

- **`SpellCaster`** (`scripts/combat/spell_caster.gd`) — `loadout` de 5
  slots (`MAX_SLOTS`), que é ao mesmo tempo a barra e a lista de magias
  conhecidas. `cast(slot)`, `learn_spell(id, silent)`, `knows_spell`,
  `set_loadout`, `serialize`/`deserialize`.

- **`Enemy`** (`scripts/enemies/enemy.gd`) — IA: parado fora do
  `aggro_range`; persegue; dentro do `attack_range` ataca em cooldown. Melee
  chama `take_damage` no player; mob com bloco `ranged` dispara um
  `Projectile` hostil. `apply_slow(factor, duration)` (Lança de Gelo). Ao
  morrer: loot (com `chance` e `only_during_quest`), `enemy_killed`,
  `queue_free`.

- **`Projectile`** (`scripts/combat/projectile.gd`) — duas "equipes":
  - do player (padrão): layer `PlayerProjectile` (5), mask Enemy + World,
    acerta o grupo `"enemy"`;
  - **hostil** (`hostile = true`, setado **antes** do `add_child`): layer
    `EnemyProjectile` (6), mask Player + World, acerta o grupo `"player"` e
    atravessa os outros mobs.
  Extras: `slow_factor`/`slow_duration`, `bonus_vs` (multiplicador por
  `enemy_id`), `fx_id` (sprite). Some ao acertar, ao bater num
  `StaticBody2D`/`TileMapLayer` ou ao passar de `max_range`.

- **`AreaFX`** (`scripts/combat/area_fx.gd`) — `Node2D` sem cena, criado com
  `AreaFX.new()` pelo SpellCaster nas magias `area`: um anel que expande e
  some em 0,25 s.

- **`MeleeFX`** (`scripts/combat/melee_fx.gd`) — arco do golpe melee (player e mobs).

- **`ItemPickup`** (`scripts/inventory/item_pickup.gd`) — `Area2D` no chão.
  Ícone via SpriteLookup (fallback: quadrado colorido por categoria). Ao
  encostar, `add_item`; o que não couber fica no chão.

- **`NPC`** (`scripts/npcs/npc.gd`) — `npc_id` (usado por quests `talk` e
  pelo sprite), `npc_name`, `dialogue_id`, `shop_id`. `interact()` emite
  `dialogue_requested`. O player acha o NPC mais próximo pelo grupo `"npc"`
  (≤ 56 px), sem física.

- **`EnemySpawner`** (`scripts/world/enemy_spawner.gd`) — `mob_id`,
  `enemy_scene` (padrão `enemy.tscn`), `respawn_delay`, `spawn_on_ready`.
  Mantém 1 mob vivo; seta `enemy_id` **antes** do mob entrar na árvore e o
  adiciona ao mapa (não ao spawner).

- **`SpriteLookup`** (`scripts/globals/sprite_lookup.gd`) — ver
  [Convenção de sprites](#convenção-de-sprites).

- **Scripts visuais** (`scripts/visual/`):
  - `mob_sprite.gd` — sprite do mob; escala proporcional ao
    `visual.body_size` (0,8×–2,2×), flash branco ao tomar dano, espelha
    quando anda para a direita (sprites do DCSS olham para a esquerda).
    Com sprite, esconde o `Body`.
  - `npc_sprite.gd` — sprite do NPC por `npc_id`; com sprite, esconde o `Body`.
  - `player_sprite.gd` — troca a textura pela da classe em `class_applied`;
    espelha conforme o movimento.

## Camadas de física

Definidas em `project.godot` (`[layer_names]`):

| Layer | Valor do bit | Nome | Uso |
|---|---|---|---|
| 1 | 1 | World | Paredes, NPCs, tiles com colisão (muralha, água funda, árvores…) |
| 2 | 2 | Player | Player |
| 3 | 4 | Enemy | Inimigos |
| 4 | 8 | Interactable | Itens no chão |
| 5 | 16 | PlayerProjectile | Projéteis do player |
| 6 | 32 | EnemyProjectile | Projéteis de mobs à distância |

No código, `collision_layer`/`collision_mask` usam o **valor do bit**
(ex.: projétil hostil: layer `32`, mask `2 | 1`).

## Ações de input

Definidas em `project.godot` (edite via *Project Settings → Input Map*):

- `move_up`, `move_down`, `move_left`, `move_right` — WASD + setas
- `attack` — botão esquerdo do mouse
- `interact` — `E`
- `toggle_inventory` — `I`
- `cast_1` … `cast_5` — teclas `1` a `5` (o player faz um loop
  `cast_%d` até `SpellCaster.MAX_SLOTS`)
- `save_game`, `load_game` — `F5` / `F9`
- `ui_cancel` (padrão do Godot, `Esc`) — fecha a loja

## Fórmulas de combate

| O quê | Fórmula | Onde |
|---|---|---|
| Golpe melee do player | `round((melee_damage_da_classe + Equipment.get_attack("melee")) × (1 + melee_skill × 0,02))` | `player.gd::_try_attack` |
| Dano de magia (`projectile`/`area`) | `round((damage + bônus) × (1 + skill_da_trilha × 0,02))`, onde bônus = `magic_power` se trilha `magic`, senão `get_attack(trilha)` | `SpellCaster._spell_damage` |
| Cura (`self_heal`) | `amount + magic_power` (sem bônus de skill) | `SpellCaster._cast_self_heal` |
| `bonus_vs` | dano do projétil × multiplicador do `enemy_id` atingido | `Projectile._on_body_entered` |
| Defesa (mitigação) | se `defense > 0`: `max(1, dano − floor(defense × 0,5))` | `Stats.mitigate` |
| Skill-up | +1 nível a cada 10 usos da trilha | `Stats.register_skill_use` |
| XP para subir | `level × 100` | `Stats.xp_to_next_level` |
| Máximos por level | `base_da_classe + (level − 1) × stats_per_level` | `Stats._recompute_max_stats` |

`Equipment.get_attack(track)`: armas com `"ranged": true` (arcos) só contam
na trilha `ranged`; as demais só na `melee`; a trilha `magic` não usa ataque.

Uso de skill: o melee só conta se acertou alguém; magias contam ao lançar.

## Fluxo de classe (partida nova e load)

1. `main.gd::_ready`: se `SaveSystem.has_save()` → `_auto_load`; senão abre
   `class_select.tscn` (jogo pausado).
2. Escolha → `GameState.player_class = id` → `Player.apply_class(id)`
   (stats base + `stats_per_level`, dano melee, custo de stamina, loadout;
   emite `class_applied` e `loadout_changed`) → `grant_starting_inventory(id)`
   (limpa o equipamento, `equip_direct` do `starting_equipment`, adiciona
   `starting_inventory`).
3. No load, `apply_class` roda **antes** do `deserialize` do player (os
   máximos precisam estar certos antes de restaurar HP/mana).

## Fluxo de combate

1. Player segura `attack` → `_try_attack()` respeitando `attack_cooldown`.
2. `Stats.spend_stamina` falha → o golpe não sai.
3. `MeleeFX.play`, calcula o dano e chama `take_damage` em cada corpo do
   grupo `"enemy"` dentro da `MeleeArea`.
4. `Stats` do mob zera → `died` → `Enemy._on_died`: loot, `enemy_killed`,
   `queue_free` → o spawner arma o timer de respawn.
5. Player ouve `enemy_killed` → `add_xp` (pode emitir `leveled_up` → toast +
   magias de `spells_by_level`).
6. Mob melee → `take_damage` no Stats do player. Mob ranged → `Projectile`
   hostil → `take_damage` ao acertar. Defesa do player mitiga.
7. HP do player chega a 0 → `player_died` e volta ao spawn com HP cheio.

## Fluxo de equipamento

1. Clique num item com bloco `equip` na mochila → `Inventory.use_item` →
   `Equipment.equip_from_inventory(index)`.
2. `can_equip` checa o slot e `ItemDB.class_can_equip(item, GameState.player_class)`.
   Falhou → toast "Sua classe não pode usar …".
3. Tira 1 unidade daquele slot da mochila, coloca no slot de equipamento e
   devolve o item anterior (se havia) para a mochila.
4. `_on_equipment_changed` → `Stats.defense = get_defense()`, emite o signal
   local `changed` (InventoryPanel redesenha) e `EventBus.equipment_changed`.
5. Clique no slot de equipamento → `unequip(slot)`; falha com toast se a
   mochila estiver cheia.
6. Ataque e poder mágico **não** são cacheados: player e SpellCaster leem
   `get_attack`/`get_magic_power` a cada golpe/magia.

## Fluxo de magias

1. Teclas `1`–`5` → `player._unhandled_input` → `SpellCaster.cast(slot)`.
2. Valida slot vazio, cooldown e recurso (`spend_mana`/`spend_stamina`).
3. Arma o cooldown e registra uso na trilha (`skill_track`).
4. Despacha por `type`:
   - `projectile`: instancia `Projectile` na direção do mouse, aplica
     `slow` e `bonus_vs` se existirem, adiciona em `current_scene`;
   - `self_heal`: `stats.heal(amount + magic_power)`;
   - `area`: dano em todos do grupo `"enemy"` dentro de `radius` (por
     distância, sem física) + `AreaFX`.
5. Emite `EventBus.spell_cast(spell_id, caster)`. O projétil recém-criado
   ouve esse signal (uma vez) para descobrir o próprio sprite
   (`assets/sprites/fx/<spell_id>.png`).

## Fluxo de aprender magia

Duas origens, mesmo método (`SpellCaster.learn_spell`):

- **Pergaminho**: item com `use_effect.learn_spell` → `Inventory.use_item`
  → `learn_spell(id)`. Só consome o pergaminho se retornar `true`.
- **Level-up**: `Player._on_leveled_up` → `_grant_level_spells(level)` →
  `learn_spell(id, silent=true)` para cada entrada de `spells_by_level` com
  level ≤ atual. Também roda no load do save (cobre magias adicionadas ao
  JSON depois que o save foi feito).

`learn_spell` falha (com toast, se não for `silent`) quando: a magia não
existe, já é conhecida, a classe não está em `classes` da magia, ou não há
slot vazio. Sucesso: ocupa o primeiro `""` do loadout, toast "Nova magia: X
(tecla N)", emite `spell_learned` e `loadout_changed` (SpellBar reconstrói).

## Fluxo de diálogo e loja

1. `E` → `_try_interact()` → NPC mais próximo ≤ 56 px → `NPC.interact()` →
   `EventBus.dialogue_requested(npc)`.
2. `DialoguePanel` lê `DialogueDB.get_dialogue(npc.dialogue_id)`, pausa o
   jogo e mostra as `lines` e as `choices` cuja `condition` passa. Se
   nenhuma passar, mostra um "Tchau." de segurança.
3. Condições (string, ou **array = todas precisam passar**):
   - `quest_status:<id>:<not_started|active|completable|completed>`
   - `quest_available:<id>` — not_started **e** `requires` cumpridos
   - `quest_locked:<id>` — not_started **e** `requires` **não** cumpridos
   - `has_item:<item_id>[:<n>]` — player tem pelo menos n (padrão 1)
4. Ações: `close`, `goto` (`next`), `open_shop` (`shop_id`),
   `start_quest`, `turn_in_quest`, `talk_quest_target` (todas com
   `quest_id`; as três últimas seguem para `next` se houver, senão fecham).
5. `ShopPanel` ouve `shop_requested`: comprar gasta ouro (`spend_gold`) e
   adiciona o item (se a mochila estiver cheia, devolve o ouro); vender
   paga `max(1, round(value × sell_price_ratio))` por unidade. Itens
   `currency` e `quest` não aparecem na lista de venda. Equipáveis de outra
   classe aparecem em cinza com "(outra classe)".
6. `Esc`, `E` ou "Fechar" saem da loja e despausam.

## Fluxo de quests

Estados: `not_started` → `active` → `completable` → `completed`. Várias
quests podem estar `active` ao mesmo tempo (`get_active_ids()`).

1. **Oferta**: o diálogo usa `quest_available:<id>` / `quest_locked:<id>` /
   `quest_status:...` para mostrar a escolha certa.
2. **Início** (`start_quest`): só funciona se `is_available` (not_started +
   `requires` cumpridos — `requires` pode ser string ou array). Entrega os
   itens de `on_start.give_items`, emite `quest_started`/`quest_progress` e
   toast "Nova quest: …". Para `collect`, já conta o que o player tem.
3. **Progresso**, por `objective.type`:
   - `kill`: `QuestLog._on_enemy_killed` compara `enemy.enemy_id` com
     `target` e soma 1.
   - `collect`: a cada `EventBus.inventory_changed`, progresso =
     `min(count_item(target), count)`. Pode **voltar** de completable para
     active se o player vender/usar os itens.
   - `talk`: o diálogo do NPC alvo tem uma choice `talk_quest_target`.
     `QuestLog.talk_to(npc_id, quest_id)` confere se o `npc_id` do NPC atual
     é o `target`; se o objetivo tem `item`, remove 1 do inventário (sem o
     item → toast "Você não tem: …" e não avança). Sucesso → `completable`.
4. Ao bater o objetivo: status `completable` + `quest_completable`.
5. **Entrega** (`turn_in_quest` → `complete_quest`): para `collect`, confere
   e remove os itens (se sumiram, volta para active e o diálogo fecha).
   Aplica reward: `gold` (como item `gold_coin`), `reward.items` e `xp`.
   Itens que não cabem caem no chão aos pés do player. Toast "Quest
   concluída: …".
6. HUD redesenha o tracker inteiro a cada evento, lendo
   `QuestLog.describe_progress(id)` ("Rato: 2 / 3", "Erva Curativa: 1 / 5",
   "Falar com Ferreiro", "Concluído — entregar!").

Loot de quest: uma entrada de loot com `only_during_quest: "<id>"` só cai
enquanto aquela quest está `active` (ex.: Amuleto Perdido do Troll).

## Save / Load

Padrão **componentes serializáveis**: cada nó com estado salvável expõe
`serialize() -> Dictionary` e `deserialize(data)`. O `SaveSystem` só junta
as partes.

Schema atual (`SAVE_VERSION = 1`):

```json
{
  "version": 1,
  "class": "knight",
  "player": {
    "position": [x, y],
    "stats": { "hp", "mana", "stamina", "xp", "level",
               "melee_skill", "magic_skill", "ranged_skill",
               "melee_uses", "magic_uses", "ranged_uses" },
    "inventory": { "slots": [{ "index", "item_id", "count" }], "gold" },
    "equipment": { "slots": { "weapon", "armor", "helmet", "shield" } },
    "spells": { "loadout": ["heal_self", "whirlwind", "", "", ""] }
  },
  "quests": { "quests": { "<quest_id>": { "status": 0-3, "progress": n } } },
  "flags": { }
}
```

- `status` é o enum `QuestLog.Status` (0 not_started, 1 active,
  2 completable, 3 completed).
- **Max HP/mana/stamina não são salvos**: vêm da classe + level.
- **Ordem do load** (`SaveSystem.load_game`): classe → `apply_class` →
  `player.deserialize` (stats → inventory → equipment → spells → magias por
  level) → `QuestLog.deserialize` (precisa do inventário já restaurado para
  recalcular quests `collect`) → flags.
- **Tolerância**: save sem `equipment`/`spells` (anterior à v2) carrega com
  equipamento vazio e loadout padrão da classe; item/magia removidos do JSON
  viram slot vazio. A versão é só checada com um warning.
- Ao deserializar, os componentes re-emitem signals (`refresh()`,
  `changed`, `quest_*`, `loadout_changed`, `equipment_changed`) para a UI se
  atualizar sozinha.
- **Não é salvo**: mobs vivos, cooldowns, itens no chão (as ervas da cidade
  voltam ao reabrir o jogo), estado de UI.

## Convenção de sprites

Lookup por **convenção de caminho**, sem campo no JSON
(`scripts/globals/sprite_lookup.gd`):

| Entidade | Caminho | Função | Quem usa |
|---|---|---|---|
| Mob | `res://assets/sprites/mobs/<mob_id>.png` | `for_mob` | `mob_sprite.gd` |
| Item | `res://assets/sprites/items/<item_id>.png` | `for_item` | inventário, loja, item no chão |
| Classe | `res://assets/sprites/player/<class_id>.png` | `for_class` | `player_sprite.gd`, seleção de classe |
| NPC | `res://assets/sprites/npcs/<npc_id>.png` | `for_npc` | `npc_sprite.gd` |
| Projétil | `res://assets/sprites/fx/<id>.png` (aponta para +X) | `for_fx` | `Projectile` (id da magia, ou `ranged.fx` do mob) |
| Ícone de magia | `res://assets/sprites/spells/<spell_id>.png` | `for_spell` (fallback: o `fx`) | SpellBar |

Arquivo ausente → função devolve `null` → quem chama mantém o placeholder
(ColorRect/cor). **Por quê**: os agentes de mecânica e de arte trabalharam
em paralelo; o contrato era só o ID. Conteúdo novo sem arte nunca quebra.

Tamanho base 32×32 px; filtro de textura **Nearest** (pixel art) já é o
padrão do projeto (`rendering/textures/canvas_textures/default_texture_filter=0`).

## TileMap

- Atlas: `assets/tiles/world_tiles.png` (8 × 6 tiles de 32 px), gerado por
  `tools/build_assets.py`. Inclui tiles de cidade **e de dungeon** (pisos e
  paredes de dungeon/cripta, porta, baú, tocha) já prontos para a etapa 10d.
- TileSet: `assets/tiles/world_tileset.tres` — 1 physics layer na
  layer **World (1)**; tiles de parede/água funda têm colisão do tile
  inteiro, objetos (árvore, fonte, estátua, caixa…) uma caixa menor. Custom
  data `name` (string) com o nome do tile.
- Cena: `scenes/world/town_tiles.tscn` (`Ground` + `Objects`), instanciada
  em `world_town.tscn` como `TownTiles`. Interior jogável dentro da muralha:
  células x −19..18, y −10..9 (≈ −608..607 px × −320..319 px).
- Gerada por `tools/build_town_tiles.gd` — **rodar de novo sobrescreve** a
  cena e o TileSet. Depois de editar o mapa no editor, a cena passa a ser a
  fonte da verdade.
- `tools/check_tile_collisions.gd` confere se algum NPC/spawner/PlayerSpawn
  ficou dentro ou colado (14 px) em tile sólido; sai com código 1 se achar.
- Projéteis somem ao tocar um `TileMapLayer` com colisão.

Comandos e passo a passo de edição: ver `docs/adding_content.md`.

## Próximos sistemas (planejados)

- **Dungeon (10d)**: nova cena de mapa com os tiles de dungeon do atlas,
  transição cidade ↔ dungeon, Necromante como chefe (já existe em
  `mobs.json`, sem spawner).
- **Múltiplos slots de save**: hoje é 1 slot fixo.
- **UI de magias**: reorganizar a barra / esquecer magia.
- **Persistência do mundo**: itens no chão e mobs mortos (hoje não vão no save).
- **Feedback visual**: lentidão (Lança de Gelo), skill-ups (o
  `EventBus.skill_changed` ainda não é emitido), tema de UI.
