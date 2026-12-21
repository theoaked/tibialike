# Arquitetura

Visão geral de como o código está organizado e por quê. Atualizado na
rodada v3 (mapas/dungeons, talentos, corpos lootáveis, animação LPC, HUD
nova, gamepad).

## Princípios

1. **Dados separados de lógica**: mobs, itens, magias, talentos, classes,
   quests, diálogos, lojas, baús e aparência vivem em JSON dentro de `data/`.
   Adicionar conteúdo novo quase nunca exige mexer em código.
2. **Comunicação via EventBus**: sistemas (combate, inventário, quests, UI,
   mundo) se comunicam por *signals* num autoload global, não por referências
   diretas. O QuestLog não conhece o Player, a HUD não conhece o SpellCaster,
   o LootPanel não conhece o Enemy etc.
3. **Autoloads como singletons**: estado global e serviços ficam em
   `scripts/globals/` (e o `WorldManager` em `scripts/world/`) e são
   acessíveis de qualquer cena.
4. **Componentes como nós-filhos**: o Player é um `CharacterBody2D` com
   filhos `Stats`, `Inventory`, `Equipment`, `SpellCaster`, `MeleeFX`,
   `Visual`. Cada componente acha os irmãos via
   `get_parent().get_node_or_null(...)`.
5. **Arte separada de gameplay**: o `CharacterVisual` (nó `Visual`) só
   desenha e anima. A lógica (enemy.gd, npc.gd, player.gd) chama métodos
   opcionais nele (`_visual_call`) e funciona igual sem ele.
6. **Interfaces por grupo + duck typing**: em vez de herança, "coisas com que
   o player interage" entram no grupo `interactable` e expõem `interact()`
   (ver [Interface interactable](#interface-interactable)). Placas de inimigo
   e minimapa descobrem mobs pelo grupo `enemy`. Isso deixou 4 agentes
   trabalharem em paralelo sem editar os arquivos uns dos outros.

## Autoloads

Configurados em `project.godot` na seção `[autoload]` (nessa ordem):

- **`GameState`** (`scripts/globals/game_state.gd`)
  `player_class` (vazio = partida nova → tela de seleção) e `quest_flags`
  (`set_flag`/`get_flag`, emite `flag_changed`).

- **`EventBus`** (`scripts/globals/event_bus.gd`) — lista central de signals
  globais (tabela completa abaixo).

- **`ItemDB`** (`scripts/globals/item_db.gd`) — carrega `data/items.json`.
  `get_item(id)`, `has_item`, `all_ids`, e helpers de equipamento:
  `get_equip(id)`, `is_equipable`, `class_can_equip(item_id, class_id)` e
  `equip_summary(id)` (texto usado em tooltips e na loja).

- **`MobDB`** (`scripts/globals/mob_db.gd`) — carrega `data/mobs.json`.
  `get_mob(id)` devolve **tudo** do mob (stats, `level`, `rank`, `ranged`,
  `defense`, `boss`, `visual`, `loot`); `get_loot(id)` atalho para o loot.
  `Enemy._apply_mob_config()` sobrescreve os `@export` da cena com o JSON.

- **`DialogueDB`** (`scripts/globals/dialogue_db.gd`) — `data/dialogues.json`.
- **`ShopDB`** (`scripts/globals/shop_db.gd`) — `data/shops.json`.
- **`QuestDB`** (`scripts/globals/quest_db.gd`) — `data/quests.json`.
  `get_quest(id)` → `{name, description, giver_npc_id, requires?,
  marker_map?, on_start?, objective, reward}`.
- **`QuestLog`** (`scripts/globals/quest_log.gd`) — estado das quests do
  player (ver [Fluxo de quests](#fluxo-de-quests)).
- **`SpellDB`** (`scripts/globals/spell_db.gd`) — `data/spells.json`.
  `get_spell(id)`, `has_spell`, `class_can_learn(spell, class)`. `type` ∈
  `{projectile, self_heal, area, buff}`.
- **`PlayerClassDB`** (`scripts/globals/player_class_db.gd`) —
  `data/classes.json`. `get_class_def(id)`. (Não se chama `ClassDB` porque
  esse nome já é um singleton nativo do Godot.)
- **`SaveSystem`** (`scripts/globals/save_system.gd`) — lê/escreve
  `user://save_slot_1.json` (ver [Save / Load](#save--load)).

- **`PerkSystem`** (`scripts/globals/perk_system.gd`) — **novo na v3**.
  Árvore de talentos (`data/perks.json`), pontos livres e ranks comprados.
  - Dados: `get_tree_def(class)`, `get_nodes(class)`, `get_branches(class)`,
    `get_perk(id)`.
  - Estado: `ranks` (perk_id → rank), `points`; `get_rank`, `max_rank`,
    `perk_cost`, `spent_points`.
  - Regras: `buy_block_reason(id)` (texto do motivo ou `""`), `can_buy`,
    `is_unlocked` (requires + level, ignorando pontos), `available_perks()`.
  - `buy(id)`: gasta pontos, soma 1 rank, reaplica passivos e, se ativo,
    ensina a magia (`SpellCaster.learn_spell`; barra cheia → signal local
    `spell_needs_slot(spell_id)` para a árvore pedir o slot).
  - `known_spells()`: loadout base da classe + magias dos perks ativos.
  - `compute_modifiers()` → soma dos `effects` dos passivos × rank;
    `apply_to_player()` empurra para `Stats.set_modifiers` (**substitui**,
    não soma — recalculado do zero, então load/reset não acumulam erro).
  - Reset: `reset_cost()` = `max(100, level × 40)`, `reset_tree()`,
    `reset_with_gold()` (ação de diálogo `reset_perks`), `reset_state()`
    (partida nova / `apply_class`).
  - Ouve `EventBus.player_leveled_up` → `points += 1`.
  - Signals locais: `points_changed`, `perks_changed`, `spell_needs_slot`.
  - `serialize()` / `deserialize(data, level)` (ver Save).

- **`WorldManager`** (`scripts/world/world_manager.gd`) — **novo na v3**.
  Troca o mapa atual (nó `World` dentro de `main.tscn`) mantendo Player,
  HUD e painéis, e guarda o estado do mundo que vai no save.
  - `MAPS`: `town`, `crypt`, `cave` → `scenes/world/world_<id>.tscn`.
  - `change_map(map_id, spawn_name)` — com fade (assíncrono, seguro dentro
    de `body_entered`); `load_map_now(map_id, spawn_name)` — sem fade
    (load do save); `attach_initial_map()` (boot); `get_current_map()`,
    `current_map_id`, `is_changing()`.
  - Baús: `get_chest(id)`, `get_chest_items(id, class)`, `is_chest_opened`,
    `mark_chest_opened` (lê `data/chests.json`).
  - Chefes: `register_boss_kill(mob_id)` (toast + `boss_defeated`),
    `boss_kills(mob_id)`.
  - Morte do player num mapa com `is_dungeon = true` → volta para `town`.
  - `serialize()` / `deserialize()` / `reset()`.

`SpriteLookup` (`scripts/globals/sprite_lookup.gd`), `LpcAppearance`
(`scripts/visual/lpc_appearance.gd`), `QuestTarget`
(`scenes/ui/quest_target.gd`) e `UIFocus` (`scenes/ui/ui_focus.gd`) **não**
são autoloads: são classes estáticas (`extends RefCounted` + `class_name`)
chamadas como `SpriteLookup.for_mob("rat")`.

## Signals do EventBus

| Signal | Quem emite | Quem escuta |
|---|---|---|
| `player_damaged(amount, source)` | Player (relay de `Stats.damaged`) | — (gancho p/ áudio/UI) |
| `player_died()` | Player | WorldManager (sai da dungeon) |
| `enemy_killed(enemy, xp_reward)` | Enemy ao morrer | Player (XP), QuestLog (kill), EnemySpawner (chefe) |
| `item_picked_up(item_id, amount)` | ItemPickup | — |
| `flag_changed(key, value)` | GameState | — |
| `dialogue_requested(npc)` | `NPC.interact()` | DialoguePanel |
| `dialogue_closed()` | DialoguePanel | — |
| `shop_requested(shop_id)` | DialoguePanel (`open_shop`) | ShopPanel |
| `shop_closed()` | ShopPanel | — |
| `quest_started` / `quest_progress` / `quest_completable` / `quest_completed` | QuestLog | HUD (tracker) |
| `spell_cast(spell_id, caster)` | SpellCaster | Projectile (sprite do FX) |
| `skill_changed(track, level)` | Player (relay de `Stats.skill_changed`) | — (o Player também mostra toast) |
| `game_saved()` / `game_loaded()` | main.gd | HUD (toast, tracker) |
| `class_applied(class_id)` | `Player.apply_class` | SpellBar, CharacterVisual (aparência da classe) |
| `inventory_changed()` | Player (relay de `Inventory.changed`) | QuestLog (quests `collect`) |
| `equipment_changed(slot, item_id)` | Equipment | — (UI e Visual usam o signal local `Equipment.changed`) |
| `spell_learned(spell_id)` | `SpellCaster.learn_spell` | — |
| `loadout_changed()` | SpellCaster, PerkSystem, `Player.apply_class` | SpellBar, PerkTree |
| `player_leveled_up(level)` | Player (relay de `Stats.leveled_up`) | PerkSystem (+1 ponto), PerkLevelUp (modal) |
| `toast_requested(message)` | qualquer sistema | HUD (mensagem no topo) |
| **`perk_purchased(perk_id, rank)`** | `PerkSystem.buy` | — (gancho) |
| **`perk_tree_requested(place_spell_id)`** | PerkLevelUp ("Ver árvore") | PerkTree (abre; com id = modo "escolher slot") |
| **`loot_requested(corpse)`** | `Corpse.interact()` | LootPanel |
| **`loot_closed()`** | LootPanel | — |
| **`map_changed(map_id)`** | WorldManager (depois de posicionar o player) | Minimapa (troca o fundo) |
| **`chest_opened(chest_id, items)`** | `Chest.open()` | — (gancho) |
| **`boss_defeated(mob_id, map_id)`** | `WorldManager.register_boss_kill` | — (gancho) |

Em negrito: signals novos da v3. **Regra**: quando uma mecânica nova
precisar avisar outras, declare o signal no `event_bus.gd` com um comentário
de quem emite e quem escuta, e acrescente aqui.

## Cenas

- **`scenes/main.tscn`** + `main.gd` — cena raiz: `World` (o mapa atual,
  começa como `world_town`), `Player`, `HUD`, `InventoryPanel`,
  `DialoguePanel`, `ShopPanel`. O Player instancia em runtime, ao lado dele,
  `LootPanel`, `PerkTreePanel` e `PerkLevelUpPanel` (assim o agente de
  sistemas não precisou editar `main.tscn`). O `main.gd` decide no boot entre
  auto-load do save e tela de seleção de classe, chama
  `WorldManager.attach_initial_map()` e trata F5/F9.
- **`scenes/player/player.tscn`** — `CharacterBody2D` (layer 2, mask 1) com
  `Sprite2D` (legado, escondido pelo Visual), `Visual` (CharacterVisual),
  colisão, `Camera2D` (limites ajustados ao mapa pelo WorldManager), `Stats`,
  `Inventory`, `MeleeArea` (raio 38, mask Enemy), `SpellCaster`, `MeleeFX`,
  `Equipment`. Lógica em `player.gd`.
- **`scenes/enemies/enemy.tscn`** — `CharacterBody2D` genérico (layer 3,
  mask 1): `Body` (ColorRect placeholder), `Visual`, colisão, `Stats`,
  `HPBar` (invisível — a Nameplate substitui), `MeleeFX`. Vira qualquer mob
  via `enemy_id`.
- **`scenes/npcs/npc.tscn`** — `StaticBody2D` (layer 1): `Body`, `Visual`,
  colisão, `NameLabel`.
- **`scenes/combat/corpse.tscn`** — `Node2D` com `Sprite` (script `corpse.gd`).
- **`scenes/combat/projectile.tscn`** — `Area2D` (script `projectile.gd`).
- **Mapas** (`scenes/world/world_<map_id>.tscn`, raiz com `game_map.gd`):
  - `world_town.tscn` — `TownTiles`, paredes invisíveis nas bordas,
    `SafeZone` (dentro dos muros), spawn points `PlayerSpawn`, `FromCrypt`,
    `FromCave`, saídas `CryptEntrance` e `CaveEntrance`, os 6 NPCs, spawners
    nas clareiras e 4 ervas no chão.
  - `world_crypt.tscn` / `world_cave.tscn` — `CryptTiles`/`CaveTiles`,
    `PlayerSpawn`, `ExitToTown` (entrada), `ExitBossRoom` (atalho de volta
    depois do chefe), spawners, `BossSpawn` e `RewardChest`.
- **TileMaps**: `town_tiles.tscn`, `crypt_tiles.tscn`, `cave_tiles.tscn` —
  cada um com `Ground` (no grupo `minimap_ground`) e `Objects`.
- **`scenes/world/chest.tscn`** (`StaticBody2D` + `Sprite2D` + `Label`),
  `enemy_spawner.tscn`, `item_pickup.tscn`.
- **UI** (`scenes/ui/`): `hud.tscn` (barras, `Nameplates`, `Minimap`,
  `QuestTracker`, `BossBar`, `SpellBar`, `Crosshair`, `Toast`),
  `inventory_panel`, `dialogue_panel`, `shop_panel`, `loot_panel`,
  `perk_tree`, `perk_level_up`, `class_select`. Painéis que pausam o jogo
  (`get_tree().paused = true`) usam `process_mode = ALWAYS`.

## Componentes reusáveis

### Combate e personagem

- **`Stats`** (`scripts/combat/stats.gd`) — HP/Mana/Stamina/XP/level,
  defesa, skills e, na v3, **modificadores**:
  - `MODIFIER_KEYS`: `melee_damage_pct`, `ranged_damage_pct`,
    `magic_damage_pct`, `crit_chance`, `defense`, `max_hp`, `max_mana`,
    `max_stamina`, `hp_regen`, `mana_regen`, `stamina_regen`,
    `cost_reduction_pct`, `move_speed_pct`.
  - `set_modifiers(mods)` (perks, substitui), `add_timed_modifier(mods,
    duration)` (buffs), `get_mod(key)` (perks + buffs ativos),
    `get_total_defense()`, `cost_multiplier()` (desconto máx. 60%).
  - `compute_damage(base, track)` aplica skill + `<track>_damage_pct` e
    sorteia crítico (`crit_chance`, ×1,5; `last_hit_crit`).
  - Comprar +HP máximo também sobe o HP atual na mesma quantia.
  - Signals locais: `hp_changed`, `mana_changed`, `stamina_changed`,
    `xp_changed`, `damaged`, `healed`, `died`, `skill_changed`,
    `leveled_up`, `modifiers_changed`.

- **`SpellCaster`** (`scripts/combat/spell_caster.gd`) — barra de 5 slots
  (`loadout`, `MAX_SLOTS`). `cast(slot)`, `learn_spell(id, silent)` (primeiro
  slot vazio), `set_slot(slot, id)` (troca se já estava em outro slot),
  `swap_slots(a, b)`, `effective_cost(spell)`. Despacha por `type`:
  `projectile` (com `count`/`spread_deg`/`fx` opcionais), `self_heal`,
  `area` (com `at_aim` opcional), `buff`. A direção vem de
  `dono.get_aim_direction()` e o ponto de `dono.get_aim_point(range)`.
  **Só o SpellCaster dispara a animação de magia** (`_play_visual`:
  `play_shoot` para projétil `ranged`, `play_attack` para trilha `melee`,
  `play_cast` no resto), com a direção da mira.

- **`Equipment`** (`scripts/inventory/equipment.gd`) — 4 slots (`weapon`,
  `armor`, `helmet`, `shield`), guarda só o `item_id`; bônus lidos do
  ItemDB na hora. Signal local `changed` (InventoryPanel e Visual ouvem).

- **`Inventory`** (`scripts/inventory/inventory.gd`) — 20 slots + carteira.
  `use_item`: tem `equip` → Equipment; `heal`/`mana`/`stamina` → Stats.
  (`learn_spell` foi removido junto com os pergaminhos.)

- **`Enemy`** (`scripts/enemies/enemy.gd`) — IA: parado fora do
  `aggro_range`; persegue; ataca em cooldown (melee ou `Projectile` hostil
  se tiver bloco `ranged`). `apply_slow(factor, duration)`. Morte: ver
  [Fluxo de morte → corpo → loot](#fluxo-de-morte--corpo--loot). `roll_loot()`
  é público (testes).

- **`Corpse`** (`scripts/combat/corpse.gd`, **novo**) — `mob_id` + `loot`
  (`[{item_id, count}]`). Grupos `interactable` e `corpse`. `interact()` →
  `EventBus.loot_requested(self)`; `take(index, inventory)`,
  `take_all(inventory)`, `is_empty()`, `get_interact_label()` ("Saquear
  Rato"). Some após `LIFETIME` (60 s) ou `EMPTY_LINGER` (10 s) depois de
  vazio. Textura: `SpriteLookup.for_corpse(mob_id)`.

- **`Projectile`** — inalterado na essência: equipe do player (layer 5,
  acerta `enemy`) ou hostil (`hostile = true`, layer 6, acerta `player`);
  `slow_*`, `bonus_vs`, `fx_id`; some em parede/`TileMapLayer`/alcance.

- **`AreaFX`** / **`MeleeFX`** — anel de área/buff e arco do golpe.

- **`NPC`** (`scripts/npcs/npc.gd`) — `npc_id`, `npc_name`, `dialogue_id`,
  `shop_id`. Grupos `npc` e `interactable`. `interact()` →
  `dialogue_requested`.

- **`ItemPickup`** — item no chão (ervas); pego ao encostar.

### Visual (agente de arte)

- **`CharacterVisual`** (`scripts/visual/character_visual.gd`, **novo**) —
  nó filho **`Visual`** de player/enemy/npc. Descobre sozinho o tipo do pai
  (`enemy_id` → mob, `npc_id` → NPC, senão player). Dois modos:
  - **LPC (paper doll)**: várias `Sprite2D` (corpo, cabeça, cabelo, roupa,
    armadura, elmo, arma, escudo…) recortando atlas de `assets/lpc/parts/`.
    Um único relógio dirige todas as camadas (ficam sincronizadas).
    Animações: `walk` (parado = quadro 0), `slash`, `thrust`, `spellcast`,
    `shoot`, `hurt` (também é a morte). 4 direções.
  - **Procedural** (fallback): sprite estático do `SpriteLookup` animado
    por código (balanço ao andar, investida, pulso no cast, flash, tombar na
    morte). Sem sprite nenhum, o `Body` (ColorRect) do pai continua visível.
  - API (contrato v3): `set_motion(velocity)`, `play_attack(dir)`,
    `play_cast(dir)`, `play_shoot(dir)`, `play_hurt()`, `play_death()` →
    `signal death_finished`, `set_class(class_id)`,
    `set_equipment(equipped)`, `face(dir)`.
  - No player ouve `class_applied` e `Equipment.changed` (troca as camadas
    de equipamento: ordem `armor`, `helmet`, `shield`, `weapon`). A animação
    de ataque depende da arma (`attack_anim` em appearance.json; ex.: cajado
    = `thrust`).
  - Por padrão lê `velocity` do pai todo frame (`auto_motion`).

- **`LpcAppearance`** (`scripts/visual/lpc_appearance.gd`, **novo**) —
  cache estático de `assets/lpc/parts.json` (manifesto gerado por
  `tools/build_lpc.py`) e `data/appearance.json`. `entry(section, id)` com
  seções `classes`, `items`, `npcs`, `mobs`; `mob_entry(mob_id)` com
  fallback por pedaço do id (`cave_troll` → `troll`); nome de parte
  resolvido como `<parte>_<body>` e depois `<parte>`; parte inexistente é
  ignorada. `corpse_texture(mob_id)` = último quadro da morte.

- **`SpriteLookup`** — continua para ícones/sprites estáticos; ganhou
  `for_mob_fallback(id)` (mesmo fallback por pedaço do id) e
  `for_corpse(mob_id)` (LPC caído → sprite DCSS deitado e escurecido →
  mancha genérica; nunca `null`).

- **Removidos na v3**: `scripts/visual/player_sprite.gd`, `mob_sprite.gd`
  e `npc_sprite.gd`. O `CharacterVisual` faz o papel dos três (incluindo
  o flash de dano e o espelhamento dos sprites DCSS).

### HUD (agente D)

- **`NameplateLayer`** (`scenes/ui/nameplate_layer.gd`) — `Control` dentro
  do HUD. Observa `SceneTree.node_added` e, para cada nó do grupo `enemy`,
  cria uma `Nameplate` **em runtime** (nenhuma edição em enemy.tscn/enemy.gd).
  Também desenha "!"/"?" sobre NPCs (`npc_quest_icon(npc_id)`) e expõe
  `get_engaged_boss()` (chefe perto/ferido → barra do chefe).
- **`Nameplate`** (`scenes/ui/nameplate.gd`) — nome + "Nv X" + vida + rank,
  em espaço de tela (texto nítido com o zoom da câmera). Cor por diferença
  de level (≤ −5 cinza, −4..−2 verde, −1..+1 amarelo, +2..+3 laranja,
  ≥ +4 vermelho). Elite: estrela/moldura prateada; boss: dourada dupla +
  nome maior. Visível se ferido, a ≤ 180 px, com mouse em cima, ou sempre
  (boss).
- **`Minimap`** (`scenes/ui/minimap.gd`) — fundo gerado do `TileMapLayer`
  no grupo `minimap_ground` (1 px por tile, cor pela custom data `name` do
  TileSet; cache por mapa). Pontos: player, NPCs (`npc`), inimigos (`enemy`,
  cor por rank), saídas (`map_exit`) e marcadores de quest. Modos MINI →
  BIG → HIDDEN (`toggle_minimap`).
- **`QuestTarget`** (`scenes/ui/quest_target.gd`) — resolve para onde aponta
  o marcador de cada quest ativa: `completable` → NPC `giver_npc_id`;
  `talk` → NPC alvo; `kill` → spawner mais próximo do mob (ou mob vivo);
  `collect` → item no chão ou spawner de mob que dropa o item; alvo em
  outro mapa (`marker_map`) → `MapExit` cujo `target_map` leva até lá; alvo
  inexistente fora da cidade → saída para `town`.
- **HUD** (`scenes/ui/hud.gd`) — barras, tracker (cor de cada quest = cor do
  marcador), toast, barra do chefe (`_update_boss_bar`), alterna o minimapa.

### Mundo (agente B)

- **`GameMap`** (`scripts/world/game_map.gd`) — raiz de cada mapa:
  `map_id`, `display_name` (toast na troca), `is_dungeon`.
  `get_ground()`, `get_world_rect()` (limites da câmera),
  `get_spawn_point(name)`.
- **`MapExit`** (`scripts/world/map_exit.gd`) — `Area2D` (layer
  Interactable, mask Player), grupos `map_exit` e `interactable`.
  `target_map`, `target_spawn`, `prompt`, `auto_trigger`, `stairs_style`
  (`down`/`up`/`none` — desenha a escada por código), `area_size`. Com o
  player dentro mostra o prompt; `interact()` → `activate()` →
  `WorldManager.change_map`.
- **`SafeZone`** (`scripts/world/safe_zone.gd`) — retângulo sem física
  (`size`, centro = posição), grupo `safe_zone`; `contains(point)`.
- **`EnemySpawner`** (`scripts/world/enemy_spawner.gd`) — mantém 1 mob
  vivo. `respawn_delay < 0` = automático pelo rank/level (normal 90 s +
  9 s/level acima do 1, máx. 180 s; elite 300 s; boss 600 s). **Leash**: se
  o mob passar de `leash_range` (360 px) do spawner ou entrar numa
  `SafeZone`, o spawner desliga a física dele, leva-o de volta andando
  (teleporta se travar 4 s) e cura. Pendura `BossBehavior` se o mob tiver
  bloco `boss`. Chefe morto → `WorldManager.register_boss_kill`.
- **`BossBehavior`** (`scripts/world/boss_behavior.gd`) — nó filho do chefe.
  Fúria (`enrage_below`, `enrage_speed_mult`, `enrage_cooldown_mult`) e
  invocação (`summon`: `mob_id`, `count`, `interval`, `max_alive`, `range`).
  Só mexe em propriedades públicas do Enemy; não altera a IA.
- **`Chest`** (`scripts/world/chest.gd`) — `chest_id`, grupos `chest` e
  `interactable`. `open()` dá os itens de `WorldManager.get_chest_items`
  (o que não cabe cai no chão), marca como aberto e emite `chest_opened`.
  Sprite = tile "chest" do atlas (escurece quando vazio).

### UI de sistemas (agente C)

- **`LootPanel`** (`scenes/ui/loot_panel.*`) — abre em `loot_requested`,
  pausa; "Pegar" por item, "Pegar tudo", "Fechar" (B/Esc/E).
- **`PerkLevelUp`** (`scenes/ui/perk_level_up.*`) — modal no level-up
  (espera outro painel que esteja pausando fechar antes de abrir).
- **`PerkTree`** (`scenes/ui/perk_tree.*`) — tela da árvore (P/Start),
  nós por `col`/`row`, linhas de `requires`, painel de detalhes, barra de
  magias no rodapé (trocar slots / colocar magia conhecida).
- **`UIFocus`** (`scenes/ui/ui_focus.gd`) — helpers de foco para gamepad
  (`focus_first`, `is_joypad`, estilo de painel opaco).

## Interface `interactable`

Tudo com que o player interage (NPC, corpo, baú, escada) segue o mesmo
contrato, verificado por duck typing em `Player._try_interact()`:

| Membro | Obrigatório | Para quê |
|---|---|---|
| nó `Node2D` no grupo `"interactable"` | sim | o player procura nesse grupo |
| `interact(player: Node)` | sim | o que acontece ao interagir |
| `can_interact(player: Node) -> bool` | não | `false` = ignorado (ex.: MapExit só com o player dentro da área) |
| `interact_range: float` | não | alcance (padrão 56 px; baú 52, MapExit 64) |
| `get_interact_label() -> String` | não | texto de prompt ("Falar com Ferreiro", "Saquear Rato") |

- `E` / botão `A` → `_try_interact()` escolhe **o mais próximo** dentro do
  alcance (sem física; só 1 alvo, mesmo com vários sobrepostos).
- **Clique esquerdo** → `_try_click_interact()`: interactable a ≤ 22 px do
  ponto clicado e a ≤ 80 px do player. Se achou, o clique não vira golpe
  até soltar o botão (`_suppress_attack`).
- **Por quê**: antes cada coisa tratava `interact` no próprio
  `_unhandled_input` e dois alvos próximos reagiam juntos. Centralizar no
  player resolve isso e deixa qualquer cena nova "interagível" só entrando
  no grupo.

## Camadas de física

| Layer | Valor do bit | Nome | Uso |
|---|---|---|---|
| 1 | 1 | World | Paredes, NPCs, baús, tiles com colisão |
| 2 | 2 | Player | Player |
| 3 | 4 | Enemy | Inimigos |
| 4 | 8 | Interactable | Itens no chão, MapExit |
| 5 | 16 | PlayerProjectile | Projéteis do player |
| 6 | 32 | EnemyProjectile | Projéteis de mobs à distância |

No código, `collision_layer`/`collision_mask` usam o **valor do bit**.

## Ações de input

Definidas em `project.godot` (`[input]`; edite via *Project Settings →
Input Map*). Números de botão = enum `JoyButton` do Godot (padrão Xbox).

| Ação | Teclado/mouse | Gamepad |
|---|---|---|
| `move_up/down/left/right` | WASD + setas | analógico esquerdo (eixos 0/1) + d-pad |
| `aim_up/down/left/right` | — (mouse) | analógico direito (eixos 2/3, deadzone 0,25) |
| `attack` | botão esquerdo | RT (eixo 5) |
| `interact` | `E` | A (0) |
| `toggle_inventory` | `I` | Back (4) |
| `toggle_perks` | `P` | Start (6) |
| `toggle_minimap` | `M` | L3 (7) |
| `cast_1` … `cast_5` | `1` … `5` | X (2), Y (3), LT (eixo 4), LB (9), RB (10) |
| `save_game` / `load_game` | `F5` / `F9` | — |
| `ui_accept` | Enter, Espaço | A |
| `ui_cancel` | `Esc` | B |

- **Mira** (`Player.get_aim_direction()`): analógico direito se estiver
  inclinado; senão o mouse, se foi o último dispositivo usado; senão a
  última direção do analógico (por 0,6 s) e depois a última direção de
  movimento. `get_aim_point(range)`: mouse = ponto do cursor (limitado ao
  alcance); gamepad = 150 px na direção da mira. A `Crosshair` segue.
- Com gamepad e foco numa UI que não pausa (inventário), o d-pad move o
  foco e não o personagem (`_pad_navigating_ui`).
- `B` é só `ui_cancel` (fechar/cancelar). A magia 3 (`cast_3`) fica no `LT`
  (gatilho = eixo 4; conta só quando é apertado). Antes da QA da v3, o `B`
  acumulava as duas funções.

## Fórmulas de combate

| O quê | Fórmula | Onde |
|---|---|---|
| Golpe melee do player | `compute_damage(melee_damage_da_classe + Equipment.get_attack("melee"), "melee")` | `player.gd::_try_attack` |
| `compute_damage(base, track)` | `round(base × (1 + skill × 0,02 + mod[track_damage_pct]) × (1,5 se crítico))` | `Stats.compute_damage` |
| Dano de magia | `compute_damage(damage + bônus, trilha)`; bônus = `magic_power` (trilha `magic`) ou `get_attack(trilha)` | `SpellCaster._spell_damage` |
| Cura (`self_heal`) | `amount + magic_power` (sem skill/crítico) | `SpellCaster._cast_self_heal` |
| Custo (magia e golpe) | `cost × (1 − min(cost_reduction_pct, 0,6))` | `Stats.cost_multiplier` |
| `bonus_vs` | dano do projétil × multiplicador do `enemy_id` atingido | `Projectile` |
| Defesa | `defense` (equipamento/mob) + `mod[defense]` (perks/buffs); dano = `max(1, dano − floor(defesa × 0,5))` | `Stats.mitigate` |
| Velocidade do player | `speed × (1 + mod[move_speed_pct])` | `player.gd` |
| Skill-up | +1 nível a cada 10 usos da trilha | `Stats.register_skill_use` |
| XP para subir | `level × 100` | `Stats.xp_to_next_level` |
| Máximos | base da classe + crescimento por level + `mod[max_*]` | `Stats._recompute_max_stats` |
| Respawn automático | normal `clamp(90 + 9 × (level − 1), 90, 180)`; elite 300; boss 600 | `EnemySpawner.get_respawn_delay` |
| Reset da árvore | `max(100, level × 40)` de ouro | `PerkSystem.reset_cost` |

## Fluxo de classe (partida nova e load)

1. `main.gd::_ready`: `WorldManager.attach_initial_map()` (deferred); se
   `SaveSystem.has_save()` → `_auto_load`; senão abre `class_select.tscn`.
2. Escolha → `GameState.player_class = id` → `Player.apply_class(id)`
   (stats, dano melee, custo, loadout base, **`PerkSystem.reset_state()`**;
   emite `class_applied` e `loadout_changed`) → `grant_starting_inventory(id)`.

## Fluxo de level-up → talento

1. `Stats.add_xp` → `leveled_up(lv)` (uma vez por level) → Player relaya
   `EventBus.player_leveled_up` + toast.
2. `PerkSystem._on_player_leveled_up` → `points += 1`.
3. `PerkLevelUp` abre (se nada estiver pausando; senão espera) e lista
   `PerkSystem.available_perks()`.
4. Comprar → `PerkSystem.buy(id)` → `apply_to_player()` (passivos →
   `Stats.set_modifiers`) e, se ativo, `SpellCaster.learn_spell`. Barra
   cheia → `spell_needs_slot` → a `PerkTree` abre em modo "escolher slot" e
   usa `SpellCaster.set_slot`.
5. "Depois" fecha; `P`/Start abre a árvore a qualquer momento.
6. **Reset** (Mestre Arcano, ação `reset_perks`): `reset_with_gold()` →
   cobra ouro → `reset_tree()` devolve `spent_points()`, limpa ranks e volta a
   barra ao loadout da classe.

## Fluxo de combate e magias

1. `attack` (segurado) → `_try_attack()` respeitando o cooldown (ignora se o
   mouse está sobre UI). Gasta stamina × `cost_multiplier`, toca `MeleeFX` e
   `Visual.play_attack(mira)`, `take_damage` em cada `enemy` na `MeleeArea`.
2. `cast_N` → `SpellCaster.cast(N−1)`: valida slot/cooldown/recurso, registra
   skill, despacha por `type`:
   - `projectile`: `count` projéteis espalhados em `spread_deg`, sprite `fx`
     (ou o id da magia), `slow`, `bonus_vs`;
   - `self_heal`: `heal(amount + magic_power)`;
   - `area`: centro no player ou, com `at_aim`, no ponto mirado (até
     `range`); dano em todos os `enemy` a ≤ `radius` + `slow` opcional + `AreaFX`;
   - `buff`: `Stats.add_timed_modifier(buff sem duration, duration)` + toast.
3. Anima o `Visual` com a direção da mira e emite `spell_cast`.

## Fluxo de morte → corpo → loot

1. `Stats` do mob zera → `died` → `Enemy._on_died()`.
2. **Rola o loot primeiro** (`roll_loot`: `chance`, `only_during_quest`) —
   precisa ver a quest ainda `active`, porque o próprio abate pode completá-la.
3. Emite `enemy_killed` (XP, quests `kill`, chefe no spawner).
4. Sai do grupo `enemy`, desliga colisão, `Visual.play_death()`; espera
   `death_finished` (ou 2 s de garantia).
5. `_finish_death`: instancia `Corpse` (`mob_id`, `loot`) na mesma posição,
   **no mapa** (pai do mob) → `queue_free` do mob → o spawner arma o respawn.
6. Player interage (E/A/clique) → `Corpse.interact()` →
   `EventBus.loot_requested(corpse)` → `LootPanel` (pausa) → `take`/`take_all`
   → ouro na carteira, resto na mochila; o que não cabe fica no corpo.
7. Corpo vazio escurece e some em 10 s; cheio some em 60 s.

**Por quê corpos?** Pedido do usuário (estilo Tibia) e resolve dois
problemas da v2: itens espalhados no chão sendo pegos sem querer e loot
sumindo debaixo de outros mobs.

## Troca de mapa

1. Player entra na área de um `MapExit` → prompt; `E`/`A` → `activate()` →
   `WorldManager.change_map(target_map, target_spawn)`.
2. Fade-out (0,25 s) → espera um `physics_frame` (fora do flush de física,
   onde liberar corpos é seguro).
3. `_swap_map`: remove nós soltos no Main (projéteis/FX do player) e
   corpos, libera o `World` antigo inteiro (mobs, corpos, drops e projéteis
   inimigos moram nele), instancia o novo como `World` na mesma posição da
   árvore, posiciona o player no `Marker2D` do grupo `spawn_point` com o nome
   pedido (fallback `PlayerSpawn`), zera a velocidade, ajusta os limites da
   câmera (`GameMap.get_world_rect()`), toast com `display_name` e
   `EventBus.map_changed(map_id)`.
4. Fade-in. Como o mapa é recriado, **mobs e chefe renascem** ao entrar de
   novo — é assim que o chefe "respawna ao reentrar".
5. Player morre numa dungeon → `WorldManager` chama `change_map("town")`.

## Fluxo de diálogo e loja

1. `NPC.interact()` → `dialogue_requested(npc)` → `DialoguePanel` (pausa).
2. Mostra `lines` e as `choices` cuja `condition` passa (ou "Tchau." de
   segurança). Condições: `quest_status:<id>:<status>`,
   `quest_available:<id>`, `quest_locked:<id>`, `has_item:<item>[:<n>]`,
   **`perks_spent`** (tem algum talento comprado). Array = todas.
3. Ações: `close`, `goto`, `open_shop`, `start_quest`, `turn_in_quest`,
   `talk_quest_target`, **`reset_perks`**.
4. Placeholders em `lines`/`label`: **`{reset_cost}`**, **`{perk_points}`**.
5. ShopPanel: comprar/vender como na v2 (venda = `value × sell_price_ratio`).

## Fluxo de quests

Estados `not_started` → `active` → `completable` → `completed`; várias
ativas ao mesmo tempo. Objetivos `kill` (por `enemy_id`), `collect`
(contagem atual da mochila; pode voltar para active) e `talk` (choice
`talk_quest_target` no NPC alvo; `item` opcional é entregue). Recompensa:
`gold`, `xp`, `items` (o que não cabe cai no chão). Loot com
`only_during_quest` só cai com a quest ativa.

Campo novo opcional **`marker_map`** (`"crypt"`, `"cave"`): o objetivo está
naquele mapa — fora dele o marcador do minimapa aponta para a escada que
leva até lá. Não altera a lógica do QuestLog.

## Save / Load

Padrão **componentes serializáveis**: cada parte expõe
`serialize() -> Dictionary` e `deserialize(data)`; o `SaveSystem` só junta.

Schema atual (`SAVE_VERSION = 1` — os campos novos são opcionais, então a
versão não mudou):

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
    "spells": { "loadout": ["heal_self", "whirlwind", "", "", ""] },
    "perks": { "ranks": { "k_weapon_training": 2, "k_whirlwind": 1 }, "points": 1 }
  },
  "quests": { "quests": { "<quest_id>": { "status": 0-3, "progress": n } } },
  "flags": { },
  "world": {
    "map_id": "crypt",
    "opened_chests": { "crypt_reward": true },
    "bosses_defeated": { "skeleton_warrior": 1 }
  }
}
```

**Ordem do load** (`SaveSystem.load_game`):

1. `WorldManager.deserialize(world)` — carrega o mapa salvo **sem fade**
   (a posição do player é restaurada dentro dele). Sem `world` = `town`.
2. classe → `apply_class` (máximos certos; zera perks).
3. `player.deserialize`: **perks antes dos stats** (o +HP máximo dos
   passivos precisa existir antes de restaurar o HP salvo) → stats →
   inventário → equipamento → loadout → `PerkSystem.sanitize_loadout()`
   (tira da barra magias que não vêm da classe nem de perk).
4. `QuestLog.deserialize` (precisa do inventário para `collect`) → flags.

Tolerância: save sem `perks` (pré-v3) ganha `level − 1` pontos; perks
removidos do JSON devolvem o custo como ponto; sempre garante
`pontos + gastos ≥ level − 1`. Save sem `world` cai na cidade. Item/magia
removidos viram slot vazio.

**Não é salvo**: mobs vivos, corpos, buffs, cooldowns, itens no chão,
estado de UI. Max HP/mana/stamina também não (vêm de classe + level + perks).

## Aparência LPC e sprites

- **Personagens** (classes, itens equipáveis, NPCs, mobs humanoides):
  `data/appearance.json` → lista de partes de `assets/lpc/parts.json` →
  atlas em `assets/lpc/parts/<parte>.png` (e `<parte>_bg.png` para o que
  fica atrás do corpo). Gerado por `tools/build_lpc.py` a partir do
  Universal LPC Spritesheet Character Generator, com créditos por arquivo
  em `assets/lpc/CREDITS_LPC.md`. Detalhes e receita em
  `docs/adding_content.md`.
- **Sprites estáticos** (convenção de caminho, `SpriteLookup`):

| Entidade | Caminho | Função |
|---|---|---|
| Mob (fallback sem LPC) | `assets/sprites/mobs/<mob_id>.png` | `for_mob` / `for_mob_fallback` |
| Item | `assets/sprites/items/<item_id>.png` | `for_item` |
| Classe (retrato na seleção) | `assets/sprites/player/<class_id>.png` | `for_class` |
| NPC (fallback sem LPC) | `assets/sprites/npcs/<npc_id>.png` | `for_npc` |
| Projétil | `assets/sprites/fx/<id>.png` (aponta para +X) | `for_fx` |
| Ícone de magia | `assets/sprites/spells/<spell_id>.png` | `for_spell` |
| Corpo | (derivado) | `for_corpse` |

Arquivo ausente → `null` → quem chama mantém o placeholder. Filtro Nearest
(pixel art) é o padrão do projeto.

## TileMaps

- Atlas `assets/tiles/world_tiles.png` (gerado por `tools/build_assets.py`)
  e TileSet compartilhado `assets/tiles/world_tileset.tres` (1 physics
  layer em World; custom data `name`, usada pelo minimapa).
- Cidade + arredores: `town_tiles.tscn`, gerada por
  `tools/build_town_tiles.gd` (cidade murada no centro — interior x −19..18,
  y −10..9 em células —, portões N/S/L, estrada em anel, floresta com
  clareiras; mapa total de células −50..49 × −40..39). **Rodar de novo
  sobrescreve** a cena.
- Dungeons: `crypt_tiles.tscn` e `cave_tiles.tscn`, geradas por
  `tools/build_dungeons.gd` (salas + corredores escavados num bloco de
  parede; Cripta com salas retangulares, Caverna com salas elípticas).
- `Ground` de cada TileMap está no grupo `minimap_ground`.
- `tools/check_tile_collisions.gd` confere **todos os mapas**: NPC/spawner/
  item/baú/escada/spawn point em cima de tile sólido, e spawner dentro de
  `SafeZone`. Sai com código 1 se achar problema.

Comandos e passo a passo: `docs/adding_content.md`.

## Próximos sistemas (planejados)

- **Múltiplos slots de save** (hoje é 1 slot fixo).
- **Penalidade de morte** (hoje só volta à cidade).
- **Persistência fina do mundo**: itens no chão (ervas).
- **Feedback**: ícone de buff/lentidão na HUD, painel de skills, sons.
- **Tema de UI** e fontes próprias.
- **Validação de IDs** entre JSONs (script que confere referências).
