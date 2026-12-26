# Arquitetura

Visão geral de como o código está organizado e por quê. **Rodada noturna
(2026-12-23)**: [personagem sem classe](#personagem-sem-classe-v9) (10
skills no `Stats`, arquétipos informativos, save v4), [árvore livre e
habilidades](#árvore-livre-e-habilidades-v9) (16 ramos em
`data/perks/*.json`, scripts em `scripts/abilities/`, aliados em
`scripts/allies/`), [dungeons por bioma](#dungeons-por-bioma-v7-parte-4),
[cidades, NPCs e viagem](#cidades-npcs-e-viagem-v7-parte-5) e [carga do
overworld por streaming](#carga-do-overworld-placas-e-transições-pendências-da-v9)
(pedaços de tiles, cache em disco, transições de bioma). **v8**
(controles e interface): HUD estilo Diablo sem janela de level-up (ver
[HUD](#hud-agente-d)), ataque padrão como slot do `SpellCaster`
(`primary`), [travar mira](#travar-mira-v8) e o [menu de
personagem](#menu-de-personagem-v8) com abas e contrato de provedor.
**v9** (base): `PerkSystem`/`SpellDB` também leem `data/perks/*.json`
e `data/spells/*.json`, e magias `"type": "ability"` rodam um script
próprio (ver [`docs/roadmap_v9.md`](roadmap_v9.md)). **v7 parte 2**:
um overworld contínuo de 600 × 450 células gerado por script
(`tools/build_overworld.gd` + `data/world_layout.json`), regiões em
escala com índice espacial, spawners dormentes, pré-render de mapa
(`MapRender`), mapa-múndi com névoa (`MapFog`) e save v3 — ver [Mundo
grande](#mundo-grande-overworld-v7-parte-2). **v7 parte 1**:
regiões com faixa de level, mob com level próprio e loot por tier
(`WorldRegions`), lendários únicos com efeitos (`LegendaryRegistry`,
`ItemEffects`) — ver [Regiões e level dos mobs](#regiões-e-level-dos-mobs-v7),
[Loot por tier](#loot-por-tier-e-lendários-v7) e [Efeitos de
itens](#efeitos-de-itens-itemeffects-v7). Atualizado antes na
rodada v5 (arte própria do PixelLab: paper doll do player em sheets
`native`, NPCs/mobs em sheets inteiras, placa de nome no topo real da arte;
LPC removido — ver [Personagens PixelLab](#personagens-pixellab-v5)). A v4
trouxe grade de tiles, escala ~1 tile, pausa compartilhada da UI, tema
medieval, descrição/comparação de itens e efeitos visuais; a v3,
mapas/dungeons, talentos, corpos lootáveis, animação em camadas, HUD nova
e gamepad.

## Princípios

1. **Dados separados de lógica**: mobs, itens, magias, talentos, arquétipos,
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
  (`set_flag`/`get_flag`, emite `flag_changed`). **v6**: `appearance` =
  `{skin, hair, outfit}` (ids de `data/character_options.json`, sempre
  completa — começa no padrão); `set_appearance(app)` normaliza
  (`LpcAppearance.normalize_appearance`) e emite
  `appearance_changed(appearance)`, que o `CharacterVisual` do player
  escuta para recolorir na hora. Ver [Criador de
  personagem](#criador-de-personagem-v6).

- **`EventBus`** (`scripts/globals/event_bus.gd`) — lista central de signals
  globais (tabela completa abaixo).

- **`ItemDB`** (`scripts/globals/item_db.gd`) — carrega `data/items.json`.
  `get_item(id)`, `has_item`, `all_ids`, e helpers de equipamento:
  `get_equip(id)`, `is_equipable`, `class_can_equip(item_id, class_id)` e
  `equip_summary(id)` (resumo curto de uma linha).
  **Novo na v4** — texto rico para a UI (BBCode de `RichTextLabel`, cores
  pensadas para o fundo de pergaminho):
  - `describe(item_id, class_id = "", sell_ratio = 0.5) -> String`: nome na
    cor da raridade, tipo · raridade, stats, classes (vermelho "(não é a
    sua)" se `class_id` — padrão = classe do player — não pode usar), efeito
    de uso, preço de venda, `description` e `lore` (opcional).
  - `tier(item_id)` / `tier_color(item_id)`: campo opcional `tier`
    (`common`/`uncommon`/`rare`/`epic`/`quest`); sem ele, `quest` para itens
    de missão e o resto pelo `value` (≤ 50, ≤ 200, ≤ 500, acima). Tabela
    `TIERS` = nome + cor.
  - `equip_stats(item_id)` → `{Ataque, Distância, Defesa, Poder mágico}`
    (arma `ranged` conta em Distância, igual ao `Equipment.get_attack`).
  - `compare_with_equipped(item_id, equipment) -> Array` →
    `[{label, delta, current, value}]`, uma linha por stat que o novo **ou**
    o equipado no mesmo slot tenham; `delta = novo − atual`; slot vazio
    compara com 0; vazio se não for equipável ou `equipment` for `null`.
  - `compare_bbcode(item_id, equipment)`: o bloco "Comparado com: X" +
    `▲ +N` verde / `▼ -N` vermelho / `= (igual)`; "Equipado." se for o
    próprio item.
  - `sell_price(item_id, ratio)`, `describe_use_effect(effect)`.
  **Novo na v7** — lendários: `is_legendary(id)` (`"rarity":
  "legendary"`), `legendaries(biome = "")` (ids do bioma na ordem do
  `items.json`; `""` = todos — é daqui que o loot sorteia), `get_effects(id)`
  (lista `effects`, vazia se não tiver), `BIOMES`, `BIOME_NAMES`,
  `LEGENDARY_COLOR` (laranja da borda/brilho). `tier()` devolve
  `"legendary"` para eles (entrada nova em `TIERS`), e o `describe` acrescenta
  o bioma, as linhas de efeito (`ItemEffects.describe_lines`) e "Único".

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
  Árvores de talentos (`data/perks/*.json`), pontos livres e ranks comprados.
  - Dados: `get_tree_def(class)`, `get_nodes(class)`, `get_branches(class)`,
    `get_perk(id)`.
  - Estado: `ranks` (perk_id → rank), `points`; `get_rank`, `max_rank`,
    `perk_cost`, `spent_points`.
  - Regras: `buy_block_reason(id)` (texto do motivo ou `""`), `can_buy`,
    `is_unlocked` (requires + level, ignorando pontos), `available_perks()`.
  - `buy(id)`: gasta pontos, soma 1 rank, reaplica passivos e, se ativo,
    ensina a magia (`SpellCaster.learn_spell`; barra cheia → signal local
    `spell_needs_slot(spell_id)` para a árvore pedir o slot).
  - `known_spells()` reúne as habilidades iniciais, as aprendidas na árvore
    e as concedidas pelos equipamentos, incluindo os dois espaços de anéis.
  - `compute_modifiers()` soma os efeitos gerais das passivas por rank.
    `apply_to_player()` recalcula os modificadores de `Stats` ao comprar,
    carregar ou redefinir os talentos.
  - `rank_mods_for()` consulta o campo `cooldown_perk` da ativa e aplica
    `technique_cooldown_pct` apenas a ela. O fator de recarga do rank,
    a Cadência e o bônus global de equipamento se multiplicam, com piso
    de 30% do tempo original. Menu e lançamento usam o mesmo cálculo.
  - Reset: `reset_cost()` = `max(100, level × 40)`, `reset_tree()`,
    `reset_with_gold()` (ação de diálogo `reset_perks`), `reset_state()`
    (partida nova / `apply_class`).
  - Cada `EventBus.player_leveled_up` concede dois pontos.
  - **v9**: além do `data/perks.json`, carrega e soma todo
    `data/perks/*.json` (mesmo formato; um arquivo por grupo de ramos). O
    `SpellDB` faz o mesmo com `data/spells/*.json`.
  - Signals locais: `points_changed`, `perks_changed`, `spell_needs_slot`.
  - `serialize()` / `deserialize(data, level)` (ver Save).

- **`WorldManager`** (`scripts/world/world_manager.gd`) — **novo na v3**.
  Troca o mapa atual (nó `World` dentro de `main.tscn`) mantendo Player,
  HUD e painéis, e guarda o estado do mundo que vai no save.
  - `MAPS`: `overworld`, `crypt`, `cave` → `scenes/world/world_<id>.tscn`.
    **v7 parte 2**: `MAP_ALIASES = {"town": "overworld"}` —
    `resolve_map_id()` traduz o id antigo (saves e saídas antigas);
    `has_map(id)` diz se o mapa existe (o `MapExit` usa para as entradas
    "Em breve"). `DEFAULT_MAP = "overworld"`.
  - `change_map(map_id, spawn_name)` — com fade (assíncrono, seguro dentro
    de `body_entered`); `load_map_now(map_id, spawn_name)` — sem fade
    (load do save); `attach_initial_map()` (boot); `get_current_map()`,
    `current_map_id`, `is_changing()`.
  - Baús: `get_chest(id)`, `get_chest_items(id, class)`, `is_chest_opened`,
    `mark_chest_opened` (lê `data/chests.json`).
  - Chefes: `register_boss_kill(mob_id)` (toast + `boss_defeated`),
    `boss_kills(mob_id)`.
  - Morte do player num mapa com `is_dungeon = true` → volta para
    `DEFAULT_MAP` (`overworld`, spawn `PlayerSpawn` no Bastião).
  - `serialize()` / `deserialize()` / `reset()`.
  - Na troca de mapa também limpa o grupo `vfx` (efeitos soltos no Main).

- **`Grid`** (`scripts/world/grid.gd`) — **novo na v4**. A grade de tiles
  estilo Tibia (detalhes em [Grade de tiles](#grade-de-tiles-v4)):
  conversão célula ↔ mundo, walkability por mapa, ocupação (1 criatura
  por tile), A* e linha de visão.

- **`VFX`** (`scripts/vfx/vfx.gd`) — **novo na v4**. Efeitos visuais
  data-driven (`data/vfx.json`), números de dano e tremor de tela
  (detalhes em [Efeitos visuais](#efeitos-visuais-v4)). Depende do
  `EventBus`, `SpellDB` e `MobDB`. **v7**: `mark_hit_element(alvo,
  elemento)` pinta o próximo número/faísca com a cor do elemento e
  `mark_hit_dot(alvo)` marca o tique de queimadura.

- **`LegendaryRegistry`** (`scripts/globals/legendary_registry.gd`) —
  **novo na v7**. Lendários são **únicos por save**.
  - `is_found(id)`, `mark_found(id)` (idempotente; só aceita lendário do
    `items.json`; emite o signal local `legendary_found(id)`),
    `release(id)` (devolve ao sorteio — não faz nada se o player tem o
    item no inventário ou equipado), `available(biome)` (do bioma, ainda
    não encontrados), `found_ids()`, `reset()`.
  - `serialize()` → `[ids]`, **sem** os lendários que ainda estão num
    corpo não saqueado (grupo `corpse`, `Corpse.legendary_ids()`), salvo se
    o player também tiver um; `deserialize(data)` — `null`/ausente = nenhum,
    ids que sumiram do `items.json` são descartados.
  - Ouve `EventBus.item_picked_up` (pegar um lendário marca, por garantia,
    e mostra o toast "Item lendário: X!") e `EventBus.equipment_changed`
    → `refresh_player_passives()`: recalcula
    `ItemEffects.passive_mods(player)` e chama
    `Stats.set_equip_modifiers`.

- **`MapFog`** (`scripts/globals/map_fog.gd`) — **novo na v7 parte 2**.
  Névoa do mapa-múndi: lembra quais áreas de cada mapa o jogador já viu.
  Detalhes em [MapFog](#mapfog-névoa).

- **`WorldRegions`** (`scripts/globals/world_regions.gd`) — **novo na
  v7**. Regiões (`data/regions.json`), loot por tier
  (`data/loot_tiers.json`) e aviso de região perigosa. Ver [Regiões e level
  dos mobs](#regiões-e-level-dos-mobs-v7).

- **`GameAudio`** (`scripts/globals/game_audio.gd`) conecta os eventos do
  jogo e de `WorldRegions` aos canais Efeitos, Interface e Ambiente.
  `GameAudio.at()` posiciona efeitos no mundo e limita repetições em área.
  `SPELLS` agrupa as habilidades por som e `DUNGEONS` indica o ambiente
  de cada mapa. Os volumes ficam em `GameOptions`. Os arquivos importados
  em `assets/audio` podem ser recriados com `python tools/build_audio.py`,
  `python tools/build_footsteps.py` e `python tools/build_enemy_sounds.py`
  usando NumPy, SciPy e SoundFile. O sinal `gait_frame` do personagem
  aciona `player_footsteps.gd` nos quadros de contato com a superfície.
  `enemy_voice.gd` limita sobreposições por criatura e por família.
  Valide com `tools/check_audio.gd`, `tools/check_footsteps.gd` e
  `tools/check_enemy_sounds.gd` usando uma pasta de save temporária.

`ItemEffects` (`scripts/combat/item_effects.gd`, v7), `SpriteLookup`
(`scripts/globals/sprite_lookup.gd`), `LpcAppearance`
(`scripts/visual/lpc_appearance.gd`), `QuestTarget`
(`scenes/ui/quest_target.gd`), `UIFocus` (`scenes/ui/ui_focus.gd`),
`UIPause` (`scenes/ui/ui_pause.gd`), `ItemInfo` (`scenes/ui/item_info.gd`)
e `GridMover` (`scripts/world/grid_mover.gd`, este instanciável) **não**
são autoloads: são classes (`extends RefCounted` + `class_name`) chamadas
como `SpriteLookup.for_mob("rat")` ou `GridMover.new(self)`.

## Signals do EventBus

| Signal | Quem emite | Quem escuta |
|---|---|---|
| `player_damaged(amount, source)` | Player (relay de `Stats.damaged`) | GameAudio |
| `player_died()` | Player | WorldManager (sai da dungeon) |
| `enemy_killed(enemy, xp_reward)` | Enemy ao morrer | Player (XP), QuestLog (kill), EnemySpawner (chefe) |
| `item_picked_up(item_id, amount)` | ItemPickup | — |
| `flag_changed(key, value)` | GameState | — |
| `dialogue_requested(npc)` | `NPC.interact()` | DialoguePanel |
| `dialogue_closed()` | DialoguePanel | — |
| `shop_requested(shop_id)` | DialoguePanel (`open_shop`) | ShopPanel |
| `shop_closed()` | ShopPanel | — |
| `quest_started` / `quest_progress` / `quest_completable` / `quest_completed` | QuestLog | HUD (tracker) |
| `spell_cast(spell_id, caster)` | SpellCaster | Projectile (sprite do FX e, na v4, o `vfx` da magia → rastro) |
| `skill_changed(track, level)` | Player (relay de `Stats.skill_changed`) | — (o Player também mostra toast) |
| `game_saved()` / `game_loaded()` | main.gd | HUD (toast, tracker) |
| `class_applied(class_id)` | `Player.apply_class` | SpellBar, CharacterVisual (aparência da classe) |
| `inventory_changed()` | Player (relay de `Inventory.changed`) | QuestLog (quests `collect`) |
| `equipment_changed(slot, item_id)` | Equipment | — (UI e Visual usam o signal local `Equipment.changed`) |
| `spell_learned(spell_id)` | `SpellCaster.learn_spell` | — |
| `loadout_changed()` | SpellCaster (inclusive `set_primary`, v8), PerkSystem, `Player.apply_class` | SpellBar (redesenha também o slot do ataque padrão), PerkTree |
| `player_leveled_up(level)` | Player (relay de `Stats.leveled_up`) | PerkSystem (+1 ponto), HUD (faixa "Nível N" + selo de pontos; v8 — a janela PerkLevelUp e o toast do Player foram removidos) |
| `toast_requested(message)` | qualquer sistema | HUD (mensagem no topo) |
| **`perk_purchased(perk_id, rank)`** | `PerkSystem.buy` | — (gancho) |
| **`perk_tree_requested(place_spell_id)`** | HUD (`open_talents`, só se não houver CharacterMenu — fallback) | PerkTree (abre; com id = modo "escolher slot"; desde a v8 abre pela aba Talentos do menu) |
| **`loot_requested(corpse)`** | `Corpse.interact()` | LootPanel |
| **`loot_closed()`** | LootPanel | — |
| **`map_changed(map_id)`** | WorldManager (depois de posicionar o player) | Minimapa (troca o fundo); v4: `Grid` (recalcula walkability/ocupação), Player (`grid_sync`: centraliza e reserva o tile), `VFX` (descarta efeitos atrasados, solta a câmera) |
| **`chest_opened(chest_id, items)`** | `Chest.open()` | — (gancho) |
| **`boss_defeated(mob_id, map_id)`** | `WorldManager.register_boss_kill` | — (gancho) |

Em negrito: signals novos da v3. A v4 **não criou signals globais**: os
números de dano escutam os signals **locais** de cada `Stats`
(`damaged`/`healed`/`died`) e Player/Enemy têm o signal local
`stepped(cell)` (fim de cada passo na grade). **Regra**: quando uma mecânica nova
precisar avisar outras, declare o signal no `event_bus.gd` com um comentário
de quem emite e quem escuta, e acrescente aqui.

## Cenas

- **`scenes/main.tscn`** + `main.gd` — cena raiz: `World` (o mapa atual,
  começa como `world_overworld` desde a v7 parte 2), `Player`, `HUD`, `InventoryPanel`,
  `DialoguePanel`, `ShopPanel`. O Player instancia em runtime, ao lado dele,
  `LootPanel`, `PerkTreePanel` e (v8) `AttackPicker` (assim o agente de
  sistemas não precisou editar `main.tscn`; o `PerkLevelUpPanel` saiu na
  v8). O `main.gd` decide no boot entre
  auto-load do save e tela de seleção de classe, chama
  `WorldManager.attach_initial_map()` e trata F5/F9. **v6**: também o
  [modo de teste](#modo-de-teste-v6) (`data/debug.json`, tecla F10).
- **`scenes/player/player.tscn`** — `CharacterBody2D` (layer 2, mask 1) com
  `Sprite2D` (legado, escondido pelo Visual), `Visual` (CharacterVisual),
  colisão (20×22, cabe no tile), `Camera2D` (zoom 2; limites ajustados ao
  mapa pelo WorldManager), `Stats`, `Inventory`, `SpellCaster`, `MeleeFX`,
  `Equipment`. Lógica em `player.gd`. (A antiga `MeleeArea` foi removida no
  fim da v4: o golpe usa `melee_cells`.)
- **`scenes/enemies/enemy.tscn`** — `CharacterBody2D` genérico (layer 3,
  mask 1): `Body` (ColorRect placeholder), `Visual`, colisão, `Stats`,
  `HPBar` (invisível — a Nameplate substitui), `MeleeFX`. Vira qualquer mob
  via `enemy_id`. Na v4 a colisão é limitada a 26 px (cabe no tile) e só
  serve para projéteis/áreas — quem decide por onde o mob anda é o `Grid`.
- **`scenes/npcs/npc.tscn`** — `StaticBody2D` (layer 1): `Body`, `Visual`,
  colisão, `NameLabel`. No `_ready` o NPC se centraliza no tile
  (`Grid.snap`) e, por ser corpo estático, bloqueia aquele tile. O
  `NameLabel` (e o rótulo do baú em `chest.tscn`) tem **cor clara e
  contorno próprios** (override na cena, QA v6): o `Label` do tema global
  usa tinta escura, pensada para pergaminho, e sumia em cima do mapa.
  Rótulo novo desenhado no mundo precisa do mesmo override.
- **`scenes/combat/corpse.tscn`** — `Node2D` com `Sprite` (script `corpse.gd`).
- **`scenes/combat/projectile.tscn`** — `Area2D` (script `projectile.gd`).
- **Mapas** (`scenes/world/world_<map_id>.tscn`, raiz com `game_map.gd`):
  - `world_overworld.tscn` (v7 parte 2, **gerada** por
    `tools/build_overworld.gd` — não edite à mão) — `OverworldTiles`; os
    nós da antiga cidade nas mesmas posições (`SafeZone` dos muros,
    spawn points `PlayerSpawn`, `FromCrypt`, `FromCave`, saídas
    `CryptEntrance` e `CaveEntrance`, os 6 NPCs, 4 ervas, 21 spawners das
    clareiras); `SafeZone_<id>` de cada cidade/vilarejo novo;
    `Dungeon_<id>` (entradas reservadas, `MapExit` fechado); `Placa_<id>`
    (`Label` no grupo `place_sign`, metadata `place_id`/`place_kind`) e
    491 spawners `metadata/mob_pool`. O antigo `world_town.tscn` foi
    **apagado**.
  - `world_crypt.tscn` / `world_cave.tscn` — `CryptTiles`/`CaveTiles`,
    `PlayerSpawn`, `ExitToTown` (entrada; desde a v7 parte 2 aponta para
    `overworld`/`FromCrypt` ou `FromCave`), `ExitBossRoom` (atalho de
    volta depois do chefe), spawners, `BossSpawn` e `RewardChest`.
- **TileMaps**: `overworld_tiles.tscn` (~4,7 MB), `crypt_tiles.tscn`,
  `cave_tiles.tscn` — cada um com `Ground` (no grupo `minimap_ground`) e
  `Objects`. `town_tiles.tscn` continua no projeto só como **fonte** da
  cidade copiada para o overworld.
- **`scenes/world/chest.tscn`** (`StaticBody2D` + `Sprite2D` + `Label`),
  `enemy_spawner.tscn`, `item_pickup.tscn`.
- **UI** (`scenes/ui/`): `hud.tscn` (v8: `HPOrb`, `ManaOrb`, `XPLine`,
  `LevelBadge`, `Gold`, `TalentSeal`, `LevelBanner`; e `Nameplates`,
  `Minimap`, `QuestTracker`, `BossBar`, `SpellBar`, `Crosshair`, `Toast`,
  `CharacterMenu`), `character_menu` (v8), `inventory_panel`,
  `dialogue_panel`, `shop_panel`, `loot_panel`, `perk_tree`, `world_map`,
  `class_select`; sem `.tscn`: `attack_picker.gd`, `skills_tab.gd`,
  `quest_log_tab.gd` (v8). O `perk_level_up` foi apagado na v8. Painéis que pausam o jogo
  usam `process_mode = ALWAYS` e, desde a v4, pausam pelo `UIPause`
  (ver [UI da v4](#ui-v4-pausa-foco-tema-e-descrições)). O tema global
  vem do `project.godot` (`gui/theme/custom`); o HUD usa um tema próprio
  no nó `HUD/Root`.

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
  - **v8 — ataque padrão (`primary`)**: um slot à parte, disparado pela
    ação `attack` (clique esquerdo / RT). Guarda um `spell_id`; vazio =
    padrão da classe. API: `get_primary()` (valida: se a escolha deixou de
    estar nas opções — reset da árvore, troca de classe — volta para
    `class_default_primary(classe)`, que lê `primary_attack` do
    `classes.json`, com `melee_strike` de reserva), `set_primary(id)`
    (false se não está nas opções; emite `loadout_changed`),
    `primary_options()` (magias com `"basic": true` que a classe pode
    aprender + `PerkSystem.known_spells()`), `get_primary_spell()`,
    `primary_is_melee()`, `get_primary_cooldown()` e `cast_primary()`.
    Se o primário também está na barra, usa o cooldown daquele slot; senão
    um cooldown próprio (`_primary_cd`). Magia `"type": "melee"` (o Golpe)
    **não** é lançada aqui: `cast_primary` devolve false e o player faz o
    golpe de sempre (`_try_attack`). O lançamento comum foi extraído para
    `_cast_spell(id)` (devolve o cooldown ou -1), usado por `cast(slot)`
    e `cast_primary()`. `serialize()` grava `primary`; save sem o campo fica
    com o padrão da classe (o `apply_class` zera `primary` antes do load).
  - **v8 — `gear_scale`** (opcional, padrão 1): fração do bônus do
    equipamento (poder mágico ou ataque da trilha) que entra no dano, para
    os ataques básicos não escalarem como magias.
  - **v9 — `"type": "ability"`**: magia com lógica própria em
    `"script": "res://scripts/abilities/<nome>.gd"`, que expõe
    `static func cast(caster, spell, stats, dir, target)`. Detalhes em
    [`docs/roadmap_v9.md`](roadmap_v9.md).

- **`Equipment`** (`scripts/inventory/equipment.gd`) — 4 slots (`weapon`,
  `armor`, `helmet`, `shield`), guarda só o `item_id`; bônus lidos do
  ItemDB na hora. Signal local `changed` (InventoryPanel e Visual ouvem).

- **`Inventory`** (`scripts/inventory/inventory.gd`) — 20 a 60 espaços e carteira.
  `bag_upgrades` registra as compras de 10 espaços no save. A ausência
  do campo equivale a zero compras. Use `slots.size()` como capacidade.
  `use_item`: tem `equip` → Equipment; `heal`/`mana`/`stamina` → Stats.
  (`learn_spell` foi removido junto com os pergaminhos.)

- **`Enemy`** (`scripts/enemies/enemy.gd`) — IA na grade (v4): parado
  fora do `aggro_range` (px); senão `_think()` decide, **só quando está
  parado no centro de um tile**:
  - **melee**: alvo num dos 8 tiles vizinhos (`Grid.cell_distance ≤ 1`) →
    ataca em cooldown; senão dá um passo do caminho A*
    (`_advance_toward`). O `attack_range` não é usado pelos mobs melee.
  - **ranged** (bloco `ranged`): a ≤ `attack_range` px **e** com
    `Grid.has_line_of_sight` → atira; se o alvo estiver a menos de
    `RANGED_MIN_TILES` (4) e o ataque em recarga, recua um tile
    (`_step_away`, preferindo tiles com linha de visão); sem visão, anda.
  - Caminho: `Grid.find_path` recalculado quando o alvo muda de tile, a
    cada `PATH_REFRESH_STEPS` (4) passos ou quando o próximo passo é
    bloqueado; sem caminho, espera `REPATH_FAIL_WAIT` (0,35 s) antes de
    tentar de novo (não roda A* todo frame). Sem mapa: passo guloso.
  - Velocidade = `move_speed × slow` px/s (÷ 32 = tiles/s);
    `apply_slow(factor, duration)`.
  - `get_cell()`, `current_cell`, `is_moving()`, `signal stepped(cell)`,
    `return_tick(delta, home, speed_mult)` (leash) e `grid_teleport(pos)`.
  - Morte: libera o tile na hora (`Grid.release_all`); ver
    [Fluxo de morte → corpo → loot](#fluxo-de-morte--corpo--loot).
    `roll_loot()` é público (testes).

- **`Corpse`** (`scripts/combat/corpse.gd`, **novo**) — `mob_id` + `loot`
  (`[{item_id, count}]`). Grupos `interactable` e `corpse`. `interact()` →
  `EventBus.loot_requested(self)`; `take(index, inventory)`,
  `take_all(inventory)`, `is_empty()`, `get_interact_label()` ("Saquear
  Rato"). Some após `LIFETIME` (60 s) ou `EMPTY_LINGER` (10 s) depois de
  vazio. Textura: `SpriteLookup.for_corpse(mob_id)`.

- **`Projectile`** — equipe do player (layer 5, acerta `enemy`) ou hostil
  (`hostile = true`, layer 6, acerta `player`); `slow_*`, `bonus_vs`,
  `fx_id`; some em parede/`TileMapLayer`/alcance. **Continua livre** (não
  anda pela grade). v4: `vfx` (o bloco `vfx` da magia; vazio = padrão
  `projectiles.<fx_id>` do `vfx.json`) e `crit` (o crítico foi sorteado no
  lançamento — repassado ao número de dano por `VFX.mark_hit_crit`). Ao
  sumir chama `_finish(impact)`: efeito de impacto + solta o rastro.

- **`AreaFX`** — anel simples de área/buff. Desde a v4 só aparece como
  **fallback**, quando a magia não tem `vfx.area`/`vfx.aura` (ou o id não
  existe no `vfx.json`).
- **`MeleeFX`** — arco do golpe que varre de um lado ao outro. No player o
  ângulo é arredondado para múltiplos de 45° (cobre exatamente os 3 tiles
  de `melee_cells`).

- **`NPC`** (`scripts/npcs/npc.gd`) — `npc_id`, `npc_name`, `dialogue_id`,
  `shop_id`. Grupos `npc` e `interactable`. `interact()` →
  `dialogue_requested`.

- **`ItemPickup`** — item no chão (ervas); pego ao encostar.

### Visual (agente de arte)

- **`CharacterVisual`** (`scripts/visual/character_visual.gd`) — nó filho
  **`Visual`** de player/enemy/npc. Descobre sozinho o tipo do pai
  (`enemy_id` → mob, `npc_id` → NPC, senão player). Dois modos:
  - **Sheets PixelLab (`native`, v5)**: várias `Sprite2D` (corpo, calça,
    botas, armadura, cabelo/elmo, arma, escudo…) recortando os atlas de
    `assets/chars/`. Um único relógio dirige todas as camadas (ficam
    sincronizadas). Animações: `walk` (parado = quadro 0), `slash`,
    `spellcast`, `shoot`, `hurt` (também é a morte). 4 direções. Detalhes
    em [Personagens PixelLab](#personagens-pixellab-v5).
  - **Procedural** (fallback): sprite estático do `SpriteLookup` animado
    por código (balanço ao andar, investida, pulso no cast, flash, tombar na
    morte). Sem sprite nenhum, o `Body` (ColorRect) do pai continua visível.
  - API (contrato v3): `set_motion(velocity)`, `play_attack(dir)`,
    `play_cast(dir)`, `play_shoot(dir)`, `play_hurt()`, `play_death()` →
    `signal death_finished`, `set_class(class_id)`,
    `set_equipment(equipped)`, `face(dir)`; na v5, `visual_top()` (topo
    real da arte, usado pela placa de nome e, na v6, pelos números de
    dano); na v6, `set_appearance(app)` (só troca o material das camadas,
    sem remontar o rig nem reiniciar a animação).
  - No player ouve `class_applied` e `Equipment.changed` e remonta as
    camadas (slots na ordem `armor`, `helmet`, `shield`, `weapon`). Ataque
    native é sempre `slash` (o cajado também); `play_shoot` usa `shoot` se
    a sheet tiver a animação **e** (no player) houver arco equipado — senão
    `spellcast`. Mob atirador (Goblin Arqueiro) usa o `shoot` da própria
    sheet.
  - Por padrão lê `velocity` do pai todo frame (`auto_motion`). Na grade
    o pai copia `GridMover.velocity()` para o `velocity`, então o walk
    continua tocando durante o passo.
  - **Escala**: todo personagem cabe ~1 tile (chefes/troll ≤ ~1,5). Sheet
    native é desenhada **1:1** (o tamanho vem da arte; o `scale` da
    entrada multiplica, mas distorce os pixels). Sprite estático de mob
    usa `static_scale_for_mob(mob_id)` = maior lado do `visual.body_size`
    ÷ `defaults.scale.static_div` (28), entre 0,7 e 1,4. O pé fica em
    `FOOT_Y` = 12 px abaixo do centro do tile (o tile vai até +16). O
    `Corpse` usa as mesmas regras (corpo do mesmo tamanho do mob vivo).

- **`LpcAppearance`** (`scripts/visual/lpc_appearance.gd`) — cache
  estático das sheets e do `data/appearance.json` (o nome vem da v3,
  quando a arte era LPC; ver [Personagens PixelLab](#personagens-pixellab-v5)).
  `entry(section, id)` com seções `classes`, `items`, `npcs`, `mobs`,
  `defaults`; `mob_entry(mob_id)` com fallback por pedaço do id
  (`skeleton_archer` → `skeleton`); `native_slot_layers(item_id, slot,
  defaults)`; `resolve(nomes, body)` → camadas ordenadas por `z`;
  `content_top(camada, anim)` (topo opaco medido na imagem, cacheado);
  `corpse_texture(mob_id)` = último quadro da `hurt` de todas as camadas.
  Sheet inexistente é ignorada. **v6**: também carrega
  `data/character_options.json` — `appearance_options(grupo)`,
  `default_appearance()`, `normalize_appearance(app)`,
  `palette_material(part, app)` (ver [Criador de
  personagem](#criador-de-personagem-v6)).

- **`SpriteLookup`** — continua para ícones/sprites estáticos; ganhou
  `for_mob_fallback(id)` (mesmo fallback por pedaço do id) e
  `for_corpse(mob_id)` (sheet caída → sprite estático deitado e
  escurecido → mancha genérica; nunca `null`).

- **Removidos na v3**: `scripts/visual/player_sprite.gd`, `mob_sprite.gd`
  e `npc_sprite.gd`. O `CharacterVisual` faz o papel dos três (incluindo
  o flash de dano e o espelhamento dos sprites DCSS). **Removido na v5**:
  o LPC inteiro (`assets/lpc/`, `tools/build_lpc.py`, animação `thrust`
  dos cajados, campos `layers`/`layers_male`/`attack_anim` dos itens).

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
  (boss). **v8**: alvo da mira travada (grupo `target_locked`) fica sempre
  visível, com moldura laranja na barra e setas ao lado do nome
  (`is_locked()`).
- **`Minimap`** (`scenes/ui/minimap.gd`) — fundo gerado do `TileMapLayer`
  no grupo `minimap_ground` (1 px por tile; desde a v7 parte 2 a **cor
  média** do tile via [`MapRender`](#maprender-minimapa-e-mapa-múndi), com
  fallback para a cor pela custom data `name` do TileSet; cache por mapa).
  Pontos: player, NPCs (`npc`), inimigos (`enemy`, cor por rank), saídas
  (`map_exit`) e marcadores de quest. Modos MINI → BIG → HIDDEN
  (`toggle_minimap`, tecla **N**; no controle era L3 e desde a v8 é o
  botão 15 — Share/Misc1); no BIG, névoa do `MapFog`. **v8**: `big_rect`
  (Rect2 em coordenadas da tela do HUD) define onde fica o modo BIG; o HUD
  calcula (`compute_big_map_rect`) o maior retângulo no meio da tela que
  não encosta em nada de `HUD.reserved_rects()` e recalcula quando a
  janela ou algum elemento muda de tamanho. Vazio = o antigo `BIG_SIZE`
  centralizado.
- **`WorldMap`** (`scenes/ui/world_map.gd/.tscn`, instanciado no
  `hud.tscn`) — mapa-múndi (v7 parte 2, ação `world_map`, tecla M / R3).
  Desde a v8 é a aba `map` do [CharacterMenu](#menu-de-personagem-v8);
  zoom do controle no analógico direito (`STICK_ZOOM_PER_SEC`).
  Ver [MapRender, minimapa e mapa-múndi](#maprender-minimapa-e-mapa-múndi).
- **`Crosshair`** (`scenes/ui/crosshair.gd`) — `process_mode = ALWAYS`:
  com o jogo rodando esconde o cursor do sistema e desenha a mira; com a
  árvore **pausada** (qualquer painel via `UIPause`, mapa-múndi) some e
  devolve o cursor (`Input.MOUSE_MODE_VISIBLE`) para clicar na UI
  (`f55d035`). **v8**: com mira travada fica em cima do alvo, maior e
  laranja.
- **`QuestTarget`** (`scenes/ui/quest_target.gd`) — resolve para onde aponta
  o marcador de cada quest ativa: `completable` → NPC `giver_npc_id`;
  `talk` → NPC alvo; `kill` → spawner mais próximo do mob (ou mob vivo);
  `collect` → item no chão ou spawner de mob que dropa o item; alvo em
  outro mapa (`marker_map`) → `MapExit` cujo `target_map` leva até lá; alvo
  inexistente fora da cidade → saída para `overworld` (`HOME_MAP`; era
  `town`).
- **HUD** (`scenes/ui/hud.gd`) — tracker (cor de cada quest = cor do
  marcador), toast, barra do chefe (`_update_boss_bar`), alterna o minimapa.
  **v8 (estilo Diablo, Agente H)**: o painel `StatsPanel` com barras saiu.
  - `HPOrb` / `ManaOrb` (`scenes/ui/hud_orb.gd`): desenham 3 texturas
    (`orb_back`, `orb_fill_hp`/`orb_fill_mana`, `orb_frame`, geradas por
    `tools/build_ui_textures.py` → `hud_v8()`); o líquido é recortado de
    cima conforme `set_values(cur, max, texto)`. Arco opcional
    (`arc_side`, `set_arc`) — o orbe de vida usa para o **vigor**. Número
    pequeno no orbe; texto completo no `tooltip_text`.
  - `XPLine` (`scenes/ui/hud_xp_line.gd`): linha fina na base,
    desenhada em código; a área de mouse é um pouco mais alta para o
    tooltip.
  - `LevelBadge` (número do nível), `Gold` (moeda `hud_coin` + número).
  - **Level-up sem janela**: ouve `EventBus.player_leveled_up` →
    `LevelBanner` ("Nível N" + "+1 ponto de talento…", tween que some
    em ~3 s, não pausa) e `_refresh_talent_seal` com `call_deferred` (o
    PerkSystem pode ainda não ter somado o ponto, depende da ordem dos
    ouvintes). `TalentSeal` (TextureButton `talent_seal`) aparece com
    `PerkSystem.points > 0`, pulsa em `_process` e chama `open_talents()`
    → `CharacterMenu.open_tab("talents")` (fallback:
    `perk_tree_requested`). Ouve também `PerkSystem.points_changed` e
    `class_applied`.
  - `reserved_rects()` / `compute_big_map_rect()` / `relayout_big_map()`:
    ver Minimap acima.
  - `_style_tooltips()`: copia `TooltipPanel`/`TooltipLabel` do tema
    principal para o tema do HUD (que não tinha tooltip).
  - Pendência: os orbes e a `XPLine` têm `mouse_filter = PASS` (para o
    tooltip), então `gui_get_hovered_control()` não é null em cima deles
    e o player não ataca ao clicar ali.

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
  `SafeZone`, o spawner desliga a física dele e chama `Enemy.return_tick`
  todo frame, que anda **pela grade** até o tile do spawner (para ao lado
  se o tile de casa estiver ocupado) e cura. Se não chegar a tempo
  (`max(4 s, distância ÷ velocidade de volta × 1,8)`), teleporta para o
  tile livre mais perto de casa. v4: o spawner se centraliza no tile
  (`Grid.snap`) e o mob nasce já no centro (ou no tile livre mais
  próximo). Pendura `BossBehavior` se o mob tiver bloco `boss`. Chefe
  morto → `WorldManager.register_boss_kill`.
- **`BossBehavior`** (`scripts/world/boss_behavior.gd`) — nó filho do chefe.
  Fúria (`enrage_below`, `enrage_speed_mult`, `enrage_cooldown_mult`) e
  invocação (`summon`: `mob_id`, `count`, `interval`, `max_alive`, `range`).
  Só mexe em propriedades públicas do Enemy; não altera a IA. v4: cada
  lacaio nasce num **tile livre** em volta do chefe (anéis de raio 1 e 2) e
  o tile já é reservado antes do `add_child` (senão dois lacaios
  disputariam o mesmo); efeitos `boss_enrage` e `boss_summon`.
- **`Chest`** (`scripts/world/chest.gd`) — `chest_id`, grupos `chest` e
  `interactable`. `open()` dá os itens de `WorldManager.get_chest_items`
  (o que não cabe cai no chão), marca como aberto e emite `chest_opened`.
  Sprite = tile "chest" do atlas (escurece quando vazio).

### UI de sistemas (agente C)

- **`LootPanel`** (`scenes/ui/loot_panel.*`) — abre em `loot_requested`,
  pausa; "Pegar" por item, "Pegar tudo", "Fechar" (B/Esc/E). v4: painel de
  detalhes ao lado e foco preservado ao pegar (`UIFocus.remember/restore`).
- ~~`PerkLevelUp`~~ — modal de level-up, **apagado na v8** (o HUD
  mostra a faixa e o selo).
- **`PerkTree`** (`scenes/ui/perk_tree.*`) — tela da árvore (P/Start),
  nós por `col`/`row`, linhas de `requires`, painel de detalhes, barra de
  magias no rodapé (trocar slots / colocar magia conhecida). v8: aba
  `talents` do CharacterMenu; botão "Ataque: …" abre o AttackPicker;
  `tab_cancel()` sai do modo "escolher slot".
- **`AttackPicker`** (`scenes/ui/attack_picker.gd`, v8, sem `.tscn`) —
  CanvasLayer (layer 12) criado pelo player em `_spawn_ui`, grupo
  `attack_picker`. `open_picker()` lista `SpellCaster.primary_options()`;
  escolher = `set_primary` + toast. Pausa via UIPause e pode abrir por
  cima do menu (devolve o foco ao fechar). Quem abre: clique no
  `PrimarySlot` da `SpellBar` e o botão da PerkTree.
- **`SpellBar`** (`scenes/ui/spell_bar.gd`) — barra de magias do HUD. v8:
  o 1º filho é sempre o `PrimarySlot` (ataque padrão, moldura dourada,
  legenda `[Clique · RT]`, clique abre o AttackPicker), seguido dos 5
  slots do `loadout`. Só aparece com classe aplicada.
- **`UIFocus`** (`scenes/ui/ui_focus.gd`) — helpers de foco para gamepad
  (`focus_first`, `find_first`, `focus_index`, `grab_deferred`,
  `is_joypad`; na v4, `remember`/`restore` — ver abaixo). O estilo de
  painel saiu daqui: agora vem do tema global.

## Grade de tiles (v4)

Pedido do usuário: "mapa em tiles e movimentação sempre dentro dos tiles,
inclusive mobs", como no Tibia. Três peças:

### `Grid` (autoload, `scripts/world/grid.gd`)

- **Tamanho**: `TILE = 32`, alinhado ao TileMap. A célula `c` vai de
  `c × 32` a `c × 32 + 32`; o **centro** é `c × 32 + 16`.
  `world_to_cell(pos)`, `cell_to_world(cell)` (centro), `snap(pos)`
  (centro do tile que contém `pos`), `is_centered(pos)`,
  `cell_distance(a, b)` (Chebyshev: diagonal conta 1), `dir8(v)` (vetor →
  uma das 8 direções), `DIRS8` e `DIRS8_RING` (os 8 vizinhos; no `RING`,
  vizinhos consecutivos no array são vizinhos no anel — usado no arco do
  golpe).
- **Walkability (estática, cacheada por mapa)**: uma célula é andável se
  1) tem chão na camada `minimap_ground`; 2) **nenhuma** `TileMapLayer` do
  mapa tem polígono de colisão naquela célula (parede, árvore, água funda,
  fonte…); 3) não está coberta por um `StaticBody2D` da layer World (bit
  1) — paredes invisíveis, **NPCs e baús**. Um corpo estático só bloqueia
  se invadir mais de `STATIC_INSET` (4 px) o tile (bordas encostadas não
  contam). O cálculo roda uma vez por cena de mapa e fica em `_cache`
  (chave = caminho da cena). É refeito quando `EventBus.map_changed` chega
  ou o nó do mapa sai da árvore; `invalidate(true)` força (ex.: depois de
  mexer em paredes em runtime).
- **Ocupação (dinâmica)**: no máximo **1 criatura por célula**.
  `reserve(cell, who)` (falha se outro ocupa; libera a célula anterior de
  `who`), `release(cell, who)`, `release_all(who)`, `is_occupied(cell,
  except)`, `occupant(cell)`, `can_enter(cell, who)` (andável + livre),
  `can_step(from, dir, who)` (diagonal só com os dois ortogonais
  andáveis — não corta quina), `nearest_free(cell, who)` (anéis até 8).
  Nó liberado/na fila de deleção não ocupa nada; a ocupação é zerada ao
  trocar de mapa.
- **Pathfinding**: um `AStarGrid2D` por mapa (sólidos = não andáveis,
  `DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES`, heurística octile).
  `find_path(from, to, who)` marca as células ocupadas por **outras**
  criaturas como sólidas só durante a busca e desfaz depois; se o destino
  é sólido/ocupado (o próprio player), o caminho termina ao lado.
  `has_line_of_sight(a, b)` = Bresenham sem tile não andável no meio
  (criaturas não bloqueiam a visão).
- **Sem mapa** (cena de teste solta): tudo é andável e não há A* (o
  Enemy cai no passo guloso).

### `GridMover` (`scripts/world/grid_mover.gd`)

Um `RefCounted` que Player e Enemy criam (`GridMover.new(self)`) e chamam
no `_physics_process`:

```gdscript
if mover.needs_sync(): mover.sync()      # spawn, load, teleporte, troca de mapa
var left := mover.tick(delta)            # >= 0: terminou um passo agora
if not mover.moving: mover.try_step(dir, px_por_segundo)
velocity = mover.velocity()              # só pro Visual animar o walk
```

- `try_step` reserva o tile de destino **no início do passo** (por isso
  duas criaturas nunca entram no mesmo tile) e interpola a posição de
  centro a centro. Duração = `32 ÷ velocidade` (× `DIAGONAL_COST` 1,4 na
  diagonal).
- O tempo que sobrou do passo (`left`) é usado no passo seguinte —
  segurar a direção anda sem "soluço".
- `needs_sync()` detecta posição mudada por fora (load, `change_map`,
  respawn, leash, testes) ou reserva perdida; `sync()` centraliza no tile
  livre mais próximo e reserva. Teleporte no meio do passo abandona o
  passo.
- O `CharacterBody2D` **não usa mais `move_and_slide`**: a posição é
  escrita direto. A colisão continua existindo só para projéteis e áreas.

### Player e Enemy na grade

- **Player** (`player.gd`): `get_input_dir()` lê teclado/d-pad/analógico
  (deadzone 0,3; analógico vira 8 direções com `Grid.dir8(v, 0.5)`, um
  pouco a favor do ortogonal). Bloqueado = só vira (`Visual.face`).
  Diagonal bloqueada tenta o ortogonal do eixo mais inclinado.
  Velocidade `get_move_speed()` = `speed × (1 + move_speed_pct)`.
  `current_cell`/`get_cell()` = tile lógico (o **destino** durante o
  passo), `signal stepped(cell)`, `grid_sync()` (chamado em
  `map_changed`, morte e load). O save grava o centro do tile lógico.
- **Golpe**: `melee_cells(aim)` = tile vizinho na direção da mira (8
  direções; mira nula = última direção andada) + os 2 vizinhos dele no
  anel. Acerta todo `enemy` cuja `Grid.cell_of` está nessa lista.
- **Interação**: `INTERACT_RANGE` = 48 px (1,5 tile: alcança os 8
  vizinhos, inclusive diagonal ≈ 45 px, mas não 2 tiles adiante).
- **Enemy**: ver [Enemy](#combate-e-personagem) acima.
- **Por quê "destino durante o passo"?** A IA, o golpe e o save precisam
  de um tile só. Usar o destino (já reservado) evita que o player
  "escape" de um golpe no meio do passo ou que um mob ataque o tile que
  ele acabou de deixar.

### Escala e posições no mapa

- Personagens ~1 tile (ver CharacterVisual → Escala). Colisões: player
  20×22, mobs ≤ 26 px, NPC círculo de raio 14 (cabem no tile).
- **Pontos fixos no centro do tile**: NPC e `EnemySpawner` se
  centralizam sozinhos (`Grid.snap` no `_ready`); Player/Enemy via
  `GridMover.sync`. Baú, `MapExit`, `ItemPickup` e spawn points **não**
  se ajustam em runtime — por isso o `tools/check_tile_collisions.gd`
  exige que **todos** esses pontos estejam em `célula × 32 + 16` e que
  dois deles não dividam o mesmo tile (ver [TileMaps](#tilemaps)).

## UI (v4): pausa, foco, tema e descrições

### `UIPause` (`scenes/ui/ui_pause.gd`)

Pausa **compartilhada** entre os painéis modais (inventário, loja,
diálogo, saque, level-up, árvore). Cada painel chama
`UIPause.acquire(self)` ao abrir e `UIPause.release(self)` ao fechar; o
jogo só despausa quando **nenhum** painel visível segura a pausa.
`is_blocked(self)` = "o jogo está pausado por outra coisa" → o painel não
abre por cima (ex.: `I` com a loja aberta não faz nada). Quem segura é
guardado por `WeakRef` e só conta enquanto está visível — um painel
escondido por outro caminho não trava a pausa para sempre. A seleção de
classe (`main.gd`) ainda pausa direto com `get_tree().paused`, e o
`is_blocked` respeita isso.

**Por quê**: antes cada painel fazia `paused = true/false`; fechar um
painel despausava o jogo mesmo com outro aberto. E o inventário passou a
pausar (pedido do usuário).

### `UIFocus.remember` / `restore`

Bug que motivou: na loja, com controle, depois de vender um item o foco
sumia — vender emite **dois** `changed` (tira o item e soma o ouro), a
lista era reconstruída duas vezes e o botão que ia receber o foco já
tinha sido destruído.

Correção (`shop_panel.gd`, `loot_panel.gd`):

1. A reconstrução é **adiada e agrupada** (`call_deferred`; na loja,
   flag `_refresh_queued`): vários `changed` no mesmo frame = uma reconstrução.
2. Antes de reconstruir, `UIFocus.remember(root)` fotografa o foco:
   `{key, list, index, root_index}`. `key` = meta `focus_key` do botão
   (`UIFocus.set_key(btn, "sell:bone")`), `list` = ancestral marcado com
   a meta `focus_list` (as VBox de comprar/vender/saque).
3. Depois, `UIFocus.restore(root, memo)` devolve o foco, nesta ordem: o
   botão com a mesma chave (mesmo item; aceita botão desabilitado, ex.
   "Comprar" sem ouro) → o vizinho na mesma posição da mesma lista (o
   item acabou) → a mesma posição geral → o primeiro focável. Tudo via
   `grab_deferred` (ignora Control que saiu da árvore).

### Tema global

- **Dois temas**, gerados por `tools/build_ui_theme.gd` a partir das
  texturas de `assets/ui/textures/` (desenhadas por
  `tools/build_ui_textures.py`) e das fontes de `assets/ui/fonts/`:
  - `assets/ui/medieval_theme.tres` — **global** (`project.godot` →
    `[gui] theme/custom`): pergaminho com moldura de madeira
    (`StyleBoxTexture` 9-slice), botões de madeira, moldura dourada de
    foco, tooltip de pergaminho, scrollbars, texto cor de tinta. Fonte
    Jersey 10 em 20 px (é pixel, grade de 10 px: use múltiplos de 10) e
    Jacquard 24 (gótica) em 36 px nos títulos.
  - `assets/ui/medieval_hud_theme.tres` — aplicado só no `HUD/Root`
    (`hud.tscn`): madeira escura semitransparente e texto claro com
    sombra. O que ele não define cai no tema global.
- **Variações de tipo** (Inspector → *Theme → Theme Type Variation*, ou
  `theme_type_variation = &"..."` no código), em vez de
  `add_theme_*_override` espalhado pelos painéis:

  | Variação | Base | Uso |
  |---|---|---|
  | `TitleLabel` | Label | título gótico do painel |
  | `HeaderLabel` | Label | título de seção |
  | `MutedLabel` | Label | texto secundário |
  | `LightLabel` | Label | texto claro sobre fundo escuro |
  | `InsetPanel` | PanelContainer | área rebaixada (listas, detalhes) |
  | `WoodPanel` | PanelContainer | madeira escura |
  | `BannerPanel` | PanelContainer | faixa de título |
  | `SlotButton` | Button | slot de item (texto à esquerda) |

- **Os `.tres` são gerados**: editar à mão funciona, mas rodar o
  `build_ui_theme.gd` de novo sobrescreve. Receita em
  `docs/adding_content.md` → "Mudar o tema da UI".
- A loja ficou sem scroll horizontal: `horizontal_scroll_mode = 0`
  (desligado) e linhas `ícone | nome (cortado com "…") + preço | botão`.

### Descrição e comparação de itens

- **`ItemInfo`** (`scenes/ui/item_info.gd`, estático): `bbcode(item_id,
  sell_ratio)` = `ItemDB.describe` + separador + `ItemDB.compare_bbcode`
  contra o `Equipment` do player; `tooltip(...)` monta o `RichTextLabel`
  do tooltip e **mede a altura antes** (o Godot posiciona o tooltip pelo
  tamanho mínimo na hora de abrir; sem isso ele vazava da tela).
- **`ItemButton`** (`Button`) e **`ItemLabel`** (`Label`): têm `item_id` e
  `sell_ratio`, sobrescrevem `_make_custom_tooltip` (tooltip rico) e
  emitem `item_hovered(item_id)` no foco (gamepad) ou no mouse.
- **`ItemDetails`** (`PanelContainer`, variação `InsetPanel`): painel
  lateral do inventário, da loja e do saque. Os painéis ligam
  `item_hovered → details.show_item(id)`; `refresh()` quando o equipamento
  muda (a comparação muda). É o que torna a comparação usável no controle,
  onde não há tooltip.

## Menu de personagem (v8)

`CharacterMenu` (`scenes/ui/character_menu.gd/.tscn`, `class_name
CharacterMenu`, CanvasLayer layer 9, `process_mode = ALWAYS`,
instanciado no `hud.tscn`, grupo `character_menu`) — **uma** janela com
abas no lugar dos painéis separados de inventário, talentos e mapa.

- **Abas** (`TAB_IDS`, nessa ordem): `inventory`, `talents`, `skills`,
  `map`, `quests`. Botões de aba com `focus_mode = NONE` (o d-pad fica no
  conteúdo; abas só por clique, `Q`/`E` ou LB/RB).
- **Atalhos** (`SHORTCUTS`): `toggle_inventory` → `inventory`,
  `toggle_perks` → `talents`, `world_map` → `map`. Fechado: abre na aba.
  Aberto: atalho de outra aba troca; da aba atual fecha (`toggle_tab`).
  `menu_tab_prev`/`menu_tab_next` trocam (pulando abas que recusam);
  `ui_cancel` pergunta antes à aba (`tab_cancel`) e senão fecha.
- **API**: `CharacterMenu.open_at(id)` (estática; usa
  `CharacterMenu.instance()` = primeiro nó do grupo), `open_tab(id) ->
  bool` (false se a aba não existe, outro modal está aberto ou a aba
  recusou), `close()`, `toggle_tab(id)`, `next_tab()`/`prev_tab()`,
  `is_open()`, `current_tab()`, `is_tab_open(id)`, `has_tab`,
  `get_provider`, `get_page`. Signals locais `tab_changed(id)`, `opened`,
  `closed`.
- **Pausa**: o menu segura o `UIPause` enquanto está aberto (os painéis
  embutidos **não** pausam sozinhos) e não abre se `UIPause.is_blocked`
  (loja, diálogo, saque).
- **Toasts**: com o menu aberto, `toast_requested` aparece no rodapé dele
  (`Status`), porque o toast do HUD fica atrás.
- A aba `talents` mostra "Talentos (N)" com pontos livres (ouve
  `PerkSystem.points_changed`/`perks_changed`).

### Contrato de aba ("provedor")

Cada aba tem um **provedor**: um objeto que entrega o conteúdo e recebe
avisos. Inventário, Talentos e Mapa continuam sendo os painéis antigos
(`InventoryPanel` no `main.tscn`, `PerkTreePanel` criado pelo player,
`WorldMap` no HUD): eles têm `const TAB_ID`, entram no grupo
`character_menu_tab` e chamam `register_tab(TAB_ID, self)` (ou o menu os
adota em `_adopt_existing`, deferred). O menu **move** o Control do
conteúdo para dentro da página da aba (`MarginContainer`); a lógica fica
toda no painel original, cujo CanvasLayer fica escondido. Skills
(`skills_tab.gd`) e Missões (`quest_log_tab.gd`) são Controls criados
pelo próprio menu (são provedor e conteúdo ao mesmo tempo).

| Método do provedor | Obrigatório | Para quê |
|---|---|---|
| `get_tab_content() -> Control` | sim | o conteúdo da aba |
| `attach_menu(menu)` | não | recebe o menu; a partir daí `open()/close()/is_open()` do painel passam a falar com o menu (compat com código e checagens antigas) |
| `can_show_tab() -> bool` | não | false = não abre agora (ex.: mapa sem chão); `tab_unavailable_reason()` vira mensagem no rodapé |
| `on_tab_shown()` / `on_tab_hidden()` | não | atualizar, pôr foco / limpar estado (ex.: desarmar o "Soltar") |
| `tab_cancel() -> bool` | não | `Esc`/`B`: true = a aba consumiu (talentos saem do modo "escolher slot") |
| `tab_input(event) -> bool` | não | teclas próprias (inventário: X/Delete soltar, Y ordenar; mapa: zoom, centralizar, teleporte de teste) |

Sem menu (cena de teste sem HUD), os três painéis antigos ainda abrem
sozinhos como antes, pausando via `UIPause`.

- **Inventário** (`inventory_panel.gd`, refeito na v8): três colunas —
  lista (linha por pilha; `sort_mode` `type`/`name`/`rarity`/`value`,
  `filter` `all`/`equip`/`use`/`misc`/`quest`), boneco (`CharacterVisual`
  em 4×, slots em `DOLL_SLOTS` em volta) e `ItemDetails` + ações. Soltar
  pede confirmação (`DROP_CONFIRM_TIME` 3 s) e cai num tile livre ao
  lado. Loja e saque continuam usando `ItemButton`/`ItemDetails`.
- **Skills** (`skills_tab.gd`): lê tudo do `Stats` (`*_skill`, usos do
  `serialize()`, `HITS_PER_SKILL_UP`, `SKILL_DAMAGE_PER_LEVEL`,
  `get_mod("<trilha>_damage_pct")`, exemplo `compute_damage(100, trilha,
  false)`) — nenhum número copiado.
- **Missões** (`quest_log_tab.gd`): só lê `QuestLog`/`QuestDB`.

## Travar mira (v8)

Tudo em `scenes/player/player.gd` (ação `target_lock`, Tab / L3).

- `cycle_target_lock()`: sem alvo, trava no inimigo de
  `lock_candidates()` mais perto do **ponto de mira livre**
  (`_free_aim_point`: mouse ou 150 px à frente do analógico/movimento);
  com alvo, marca o atual como visitado (`_lock_visited`) e vai para o
  mais perto ainda não visitado; sem nenhum, `release_target_lock()`.
- `lock_candidates()`: grupo `enemy`, vivo (`Stats.is_dead`), até
  `LOCK_RANGE` (320 px = 10 tiles) e **na tela** (`_on_screen`, rect
  visível da viewport).
- `_update_target_lock()` (todo `_physics_process`): solta se o alvo
  morreu/sumiu, passou de `LOCK_BREAK_RANGE` (416 px ≈ 13 tiles) ou saiu
  da tela. `apply_class` e a morte do player também soltam.
- Com alvo, `get_aim_direction()`/`get_aim_point(range)` apontam para ele
  — então ataque padrão, magias (inclusive "no ponto mirado") e golpe vão
  nele sem mudar nada no SpellCaster.
- **Indicadores**: `TargetMarker` (`scripts/combat/target_marker.gd`,
  Node2D filho do inimigo — some junto com ele — com cantoneiras
  pulsando e seta; tamanho pelo `visual_top` do `CharacterVisual` ou pelo
  `body_size` do `mobs.json`); o inimigo entra no grupo `target_locked`
  (a `Nameplate` lê); a `Crosshair` lê `player.get_locked_target()`.
- API: `get_locked_target()`, `cycle_target_lock()`,
  `release_target_lock()`, `lock_candidates()`.

## Efeitos visuais (v4)

Tudo em `scripts/vfx/` + `data/vfx.json` + `assets/vfx/`. **Só visual**:
nada aqui muda dano, custo, recarga ou posição física de ninguém, e
efeito inexistente **não faz nada** (nunca quebra).

### API do autoload `VFX`

| Função | O que faz |
|---|---|
| `spawn(effect_id, pos, params = {})` | cria o efeito `effects.<id>` do `vfx.json` em `pos`. `params`: `radius` (área), `dir` (mira), `target` (nó seguido: aura/status/cura), `duration`, `mods` (o Dictionary do buff). Id vazio/desconhecido → `null` |
| `spell_vfx(spell, fase)` | id do efeito da fase de uma magia (campo `vfx` do `spells.json`) |
| `projectile_vfx(fx_id)` | trail/impact padrão de projéteis de **mob** (`projectiles.<fx_id>`) |
| `attach_trail(id, node)` / `detach_trail(node)` | rastro de partículas que segue o projétil; ao sumir, as partículas terminam o voo no lugar |
| `damage_number(pos, amount, kind)` | número flutuante: `normal` (branco), `crit` (amarelo, maior, "N!"), `heal` (verde "+N"), `player_hit` (vermelho) |
| `screen_shake(strength, duration)` | tremor da câmera (soma tremores até um teto de 8 px) |
| `mark_hit_crit(target, crit)` | o próximo número desse alvo usa este crítico |

### Tipos de efeito (`data/vfx.json`)

- **Efeito comum** (`effects.<id>` com `parts`) → `vfx_effect.gd`: um
  `Node2D` que monta as partes e se libera quando a última termina. Cada
  parte tem `kind` e `delay` opcional. Kinds desenhados no `_draw`:
  `ring`, `sigil` (círculo mágico), `cracks`, `swirl`, `crystals`,
  `pillar`, `shadow`, `faller` (objeto que cai — meteoro, flechas); com
  nó filho: `flash` (sprite aditivo), `particles` (`CPUParticles2D`); de
  ação: `shake` (tremor) e `spawn` (outro efeito — ex.: a parte "no chão"
  de um efeito "por cima"). O formato de cada kind está no `_doc` do topo
  do `vfx.json` e as chaves de partículas em `VFX.make_particles`.
- **`type: "trail"`**: bloco de partículas contínuo + `glow` opcional,
  preso ao projétil.
- **`type: "aura"` / `"status"`** → `vfx_aura.gd`: filho do alvo; anel
  no chão atrás do personagem e um filho `Front` (z +1) com partículas,
  `bubble`, `halo`, `orbit`; `tint` muda o `modulate` do `Visual` do alvo
  enquanto dura (azulado na lentidão, metálico na Pele de Ferro). Some
  quando `duration` acaba, quando o `Stats` do alvo não tem mais aquele
  modificador temporizado (`mods`: buff expirou ou foi limpo na morte)
  ou, com `persistent` (fúria do chefe), quando o alvo sai do grupo
  `enemy`. Lançar de novo **renova** em vez de empilhar.

### Camadas, limites e limpeza

- **`layer: "top"`** (padrão): filho do Main, por cima dos personagens
  (`z_index` 5; números 20). **`layer: "ground"`**: dentro do `World`
  (mapa atual), logo depois das camadas de tile — por baixo dos
  personagens (círculos mágicos, rachaduras, sombra do meteoro).
- **Limites**: `MAX_ACTIVE` = 140 efeitos ao mesmo tempo (acima disso,
  novos são ignorados — melhor perder uma faísca que travar) e
  `MAX_NUMBERS` = 40 números (o mais antigo sai). Partículas por bloco
  limitadas a 64.
- **Grupo `vfx`**: todo efeito, número e rastro solto entra nele; o
  `WorldManager` libera o grupo na troca de mapa. Efeitos com atraso
  conferem `map_serial()` e não nascem no mapa novo.
- Texturas de partícula: nome curto (`soft`, `glow`, `ring`, `spark`,
  `star`, `plus`, `shard`, `smoke`, `rock` → `assets/vfx/<nome>.png`) ou
  caminho `res://`. São brancas com alfa; a cor vem do efeito.

### Onde cada fase da magia é disparada

| Fase (`vfx.<fase>`) | Quem chama | Onde |
|---|---|---|
| `cast` | `SpellCaster.cast` | no conjurador (todas as magias) |
| `trail` / `impact` | `Projectile` | rastro no voo; impacto ao acertar ou bater em parede (some no fim do alcance sem impacto) |
| `status` | `Projectile` (acerto com `slow`) e `SpellCaster._cast_area` (alvos com `slow`) | no alvo, pela duração da lentidão |
| `self` | `SpellCaster._cast_self_heal` | no conjurador |
| `area` | `SpellCaster._cast_area` | no centro da área, com `radius`; sem ele → `AreaFX` |
| `aura` | `SpellCaster._cast_buff` | no conjurador, com `duration` e `mods`; sem ele → `AreaFX` |

Outros: `BossBehavior` (`boss_enrage`, `boss_summon`), mortes
(`death_puff`, `boss_death`), acertos (`hit_spark`, `hit_crit`,
`hit_player`).

### Fluxo dano → número

1. `VFX._ready` liga `SceneTree.node_added`: todo `Stats` que entra na
   árvore tem `damaged`, `healed` e `died` conectados. **O `stats.gd` não
   sabe que o VFX existe** (contrato da rodada: V não editou `stats.gd`).
2. `damaged(amount, source)`:
   - alvo no grupo `player` → número `player_hit` + `hit_player`;
   - senão, crítico? Primeiro a meta `_vfx_crit` do alvo (projéteis: o
     dano foi sorteado **no lançamento**, então o `Projectile` chama
     `mark_hit_crit` antes do `take_damage`); senão `last_hit_crit` do
     `Stats` de quem bateu (golpe melee e magias de área sorteiam na
     hora). → número `crit`/`normal`, `hit_crit`/`hit_spark`, e no crítico
     `screen_shake(1.5, 0.12)`.
   - "Tranco": o nó `Visual` do alvo é empurrado 3 px para longe da
     origem e volta (o corpo e o tile não mudam).
3. `healed(amount)` → número `heal` (só se curou de fato: HP cheio não
   emite).
4. `died` → `death_puff` ou, se o mob tem bloco `boss`, `boss_death`.
5. Posição (`_number_pos` / `_number_height` em `scripts/vfx/vfx.gd`):
   - **v6**: com sheet, o número nasce acima do **topo real da arte**
     (`Visual.visual_top()`, já cacheado) — chefes de 48 px tinham o
     número no meio do corpo. Folga: `NUMBER_HEAD_GAP` (4 px) no player;
     em inimigo, que tem placa de nome por cima do mundo, `NUMBER_PLATE_GAP`
     (18 px) e `NUMBER_BOSS_PLATE_GAP` (23 px, chefe — placa maior), para o
     número não nascer escondido atrás da placa. O tranco em curso do
     `Visual` é descontado (o número não pula junto). Sem sheet
     (`visual_top()` = `NAN`): `NUMBER_HEIGHT` fixo (20 px), que também é
     a altura mínima.
   - Números seguidos no mesmo alvo (< 0,35 s, `NUMBER_STACK_TIME`) sobem
     em degraus de 7 px e alternam ±7 px de lado. (Ressalva v6: com
     números largos, dois seguidos ainda se encostam.)
6. `damage_number.gd`: fonte padrão do Godot (não a do tema, para os
   números ficarem limpos), rasterizada no dobro e com escala 0,5 — com
   o zoom 2 da câmera o texto sai 1:1 e nítido.

### Tremor de tela

`screen_shake` mexe no `offset` da `Camera2D` atual e restaura no fim
(também na troca de mapa). Desligar: `VFX.screen_shake_enabled = false`
em código, ou a configuração de projeto `game/vfx/screen_shake = false`
(não existe no `project.godot` por padrão; sem ela vale `true`).

## Interface `interactable`

Tudo com que o player interage (NPC, corpo, baú, escada) segue o mesmo
contrato, verificado por duck typing em `Player._try_interact()`:

| Membro | Obrigatório | Para quê |
|---|---|---|
| nó `Node2D` no grupo `"interactable"` | sim | o player procura nesse grupo |
| `interact(player: Node)` | sim | o que acontece ao interagir |
| `can_interact(player: Node) -> bool` | não | `false` = ignorado (ex.: MapExit só com o player dentro da área) |
| `interact_range: float` | não | alcance (padrão 48 px = 1,5 tile, os 8 vizinhos; baú 52, MapExit 64) |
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
| `attack` | botão esquerdo | RT (eixo 5) — dispara o **ataque padrão** (v8) |
| `interact` | `E` | A (0) |
| `toggle_inventory` | `I` | Back (4) — v8: abre o menu na aba `inventory` |
| `toggle_perks` | `P` | Start (6) — v8: aba `talents` |
| `toggle_minimap` | `N` (era `M` até a v7 parte 1) | **Misc1/Share (15)** desde a v8 (era L3) |
| `world_map` (v7 parte 2) | `M` | R3 (8) — v8: aba `map` |
| `target_lock` (v8) | `Tab` | L3 (7) |
| `menu_tab_prev` / `menu_tab_next` (v8) | `Q` / `E` | LB (9) / RB (10) |
| `cast_1` … `cast_5` | `1` … `5` | X (2), Y (3), LT (eixo 4), LB (9), RB (10) |
| `save_game` / `load_game` | `F5` / `F9` | — |
| `ui_accept` | Enter, Espaço | A |
| `ui_cancel` | `Esc` | B |
| (sem ação) modo de teste | `F10` (tecla física, lida direto em `main.gd`) | — |
| (sem ação) modo de teste, +níveis (v7) | `F11` (tecla física, `main.gd` → `debug_add_levels(player, f11_levels)`) | — |

- **Mira** (`Player.get_aim_direction()`): analógico direito se estiver
  inclinado; senão o mouse, se foi o último dispositivo usado; senão a
  última direção do analógico (por 0,6 s) e depois a última direção de
  movimento. `get_aim_point(range)`: mouse = ponto do cursor (limitado ao
  alcance); gamepad = 150 px na direção da mira. A `Crosshair` segue.
- Com gamepad e algum Control com foco, o d-pad move o foco e não o
  personagem (`_pad_navigating_ui`). Desde a v4 o inventário também pausa,
  então isso virou só uma proteção extra.
- Movimento (v4): `move_*` vira uma das 8 direções da grade (deadzone 0,3
  no analógico) — ver [Grade de tiles](#grade-de-tiles-v4).
- `B` é só `ui_cancel` (fechar/cancelar). A magia 3 (`cast_3`) fica no `LT`
  (gatilho = eixo 4; conta só quando é apertado). Antes da QA da v3, o `B`
  acumulava as duas funções.
- **Teclas repetidas de propósito (v8)**: `menu_tab_*` usa `Q`/`E` e
  LB/RB, que também são `interact` (`E`) e `cast_4`/`cast_5` (LB/RB). Não
  há conflito porque as ações de aba só são lidas pelo `CharacterMenu`
  **aberto** (jogo pausado; o player não processa). O
  `check_controls_v8.gd` ignora `ui_*` e `menu_tab_*` na busca de teclas
  repetidas. O `CharacterMenu._ensure_input()` registra as duas ações em
  runtime se o `project.godot` não as tiver.
- **Mira travada (v8)**: com alvo travado, `get_aim_direction()` e
  `get_aim_point()` apontam para ele (ver [Travar
  mira](#travar-mira-v8)); `is_aiming_with_mouse()` devolve false.
- **`Player.mouse_world_position()` (v8)**: posição do mouse no mundo a
  partir do último `InputEventMouse` visto em `_input` (igual a
  `get_global_mouse_position()` no jogo, mas também funciona com eventos
  simulados nas checagens headless).

## Fórmulas de combate

| O quê | Fórmula | Onde |
|---|---|---|
| Golpe melee do player | `compute_damage(melee_damage (16, adventurer) + Equipment.get_attack("melee"), "melee", crit, skill_da_arma)` (sem arma = `unarmed`) | `player.gd::_try_attack` |
| `compute_damage(base, track, crit, skill)` (v9) | `round(base × skill_mult(skill) × (1 + mod[track_damage_pct]) × (1,5 se crítico))`; sem `skill` explícita não escala (habilidades multiplicam por fora) | `Stats.compute_damage` |
| `skill_mult(id)` (v9) | `1 + pontos × 0,05` (teto 100 pontos = ×6) | `Stats.skill_mult` |
| Defesa da skill (v9) | defesa do equipamento × `1 + pontos(defense) × 0,02` | `Stats.defense_mult` / `get_total_defense` |
| Cura (v9) | `(amount + magic_power) × heal_mult(skill)`; `heal_mult = 1 + pontos × 0,025` | `SpellCaster._cast_self_heal`, `heal_area.gd` |
| Dano de magia | `compute_damage(damage + bônus, trilha, crit, skill)`; bônus = `magic_power` (trilha `magic`) ou `get_attack(trilha)`; `skill` = campo da magia (String; Array = a mais alta; `"weapon"` = a da arma) | `SpellCaster._spell_damage` / `_spell_skill` |
| Habilidade `ability` (v9) | `ability_util.damage(...)`: base (+ arma) × `power(stats, spell)` (= `skill_mult` da skill da magia) × modificadores próprios | `scripts/abilities/ability_util.gd` |
| Atributos por skill (v9) | `max_hp = base + (nível − 1) × por_nível + Σ pontos × SKILL_GROWTH[id].hp (+ mods)`; idem mana/vigor | `Stats._recompute_max_stats` |
| Regeneração por skill (v9) | mana `+0,15/s` por ponto mágico (teto +8); vigor `+0,8/s` por ponto físico (teto +24) | `Stats` |
| Crítico/velocidade por skill (v9) | crítico `0,2%/pt` Lâminas + `0,5%/pt` Furtividade (teto 25%); velocidade `0,3%/pt` Furtividade (teto 15%) | `Stats.get_mod` |
| Custo (magia e golpe) | `cost × (1 − min(cost_reduction_pct, 0,6))` | `Stats.cost_multiplier` |
| `bonus_vs` | dano do projétil × multiplicador do `enemy_id` atingido | `Projectile` |
| Defesa | `defense` (equipamento/mob) + `mod[defense]` (perks/buffs); dano = `max(1, dano − floor(defesa × 0,5))` | `Stats.mitigate` |
| Resistência (v7) | depois da defesa: `max(1, round(dano × (1 − clamp(mod[damage_reduction_pct], 0, 0,6))))` (`MAX_DAMAGE_REDUCTION`) | `Stats.mitigate` |
| Dano elemental (v7) | `dano + round(dano × soma dos pct elementais equipados)` | `ItemEffects.deal_hit` |
| Queimadura/veneno (v7) | a cada 1 s: `max(1, round(dps)) + floor(defesa do alvo × 0,5)` (compensa a defesa = ignora armadura) | `ItemEffects.Burn.tick` |
| Level do mob (v7) | `f(L) = 1 + 0,04(L−1) + 0,002(L−1)²`; razão = `f(level)/f(base)`; HP/dano/XP × razão, defesa × √razão, velocidade × `clamp(1 + 0,003(level − base), 0,9, 1,15)` | `Enemy.level_ratio` / `_apply_mob_config` |
| Bônus de level no loot (v7) | `1 + min(0,05 × max(0, mob − player), 1,5)` | `WorldRegions.level_bonus_mult` |
| Velocidade do player | `speed × (1 + mod[move_speed_pct])` px/s (mín. 10%); ÷ 32 = tiles/s | `Player.get_move_speed` |
| Duração de um passo | `32 ÷ velocidade` (× 1,4 na diagonal) | `GridMover.try_step` |
| Alcance melee | tile mirado + 2 vizinhos (mobs: 8 vizinhos) | `Player.melee_cells`, `Enemy._think` |
| Skill-up | **acabou na v9** (`register_skill_use` é no-op); skills só sobem por pontos (+1 por nível) | `Stats.spend_skill_point` |
| XP para subir | `level × 100` | `Stats.xp_to_next_level` |
| Máximos | base `adventurer` + crescimento por level + skills (`SKILL_GROWTH`) + `mod[max_*]` | `Stats._recompute_max_stats` |
| Respawn automático | normal `clamp(90 + 9 × (level − 1), 90, 180)` (level **base** do `mobs.json`); elite 300; boss 600 | `EnemySpawner.get_respawn_delay` |
| Reset da árvore | `max(100, level × 40)` de ouro | `PerkSystem.reset_cost` |

## Fluxo de criação de personagem (v9; partida nova e load)

1. `main.gd::_ready`: `WorldManager.attach_initial_map()` (deferred); se
   `SaveSystem.has_save()` → `_auto_load`; senão abre `class_select.tscn`
   (o arquivo manteve o nome, mas é a **criação por pontos**).
2. `class_select.gd`: aparência (v6) + 10 pontos nas skills (máx. 5) +
   "Sugestão" (`PlayerClassDB.archetype_profile(id)`) → resultado ao vivo
   (`PlayerClassDB.closest_archetype`, cosseno) → "Começar aventura" emite
   `character_created(skills)` (e, por compatibilidade, `class_chosen`).
3. `main.gd::_on_character_created` → `Player.start_new_character(skills)`:
   aplica a base `adventurer` de `classes.json`, `Stats.set_skills`,
   `GameState.set_archetype` (`player_class` = arquétipo, informativo),
   `PerkSystem.reset_state()` e o **kit** (`skill_kits`: a skill mais alta
   dá `main` + `extra`, a segunda só `extra`). Com o modo de teste, soma
   `start_gold`/`start_perk_points`.
4. `PlayerClassDB` (autoload) lê `data/classes.json` (só a base) e
   `data/archetypes.json` (16 perfis: `name`, `description`, `profile`,
   `chest_class`). `chest_class(arquétipo)` decide a variante
   knight/mage/paladin do baú (`chest.gd`).

## Fluxo de level-up → talento

1. `Stats.add_xp` → `leveled_up(lv)` (uma vez por level) → Player relaya
   `EventBus.player_leveled_up` (desde a v8 **sem** toast — o HUD já
   mostra a faixa; havia mensagem duplicada).
2. Ouvintes: `PerkSystem._on_player_leveled_up` → `points += 1`;
   `Stats` soma `skill_points += SKILL_POINTS_PER_LEVEL` (v9) e emite
   `skills_changed`; e o **HUD** → faixa "Nível N" + selo de pontos
   (`TalentSeal`, deferred; v9: número = talentos, bolinha azul = skills;
   só skills → abre a aba Skills). O
   jogo **não pausa** e nenhuma janela abre (a `PerkLevelUp` foi apagada
   na v8).
3. Clique no selo / `P` / Start → `CharacterMenu` na aba `talents`
   (`PerkTree`).
4. Comprar → `PerkSystem.buy(id)` → `apply_to_player()` (passivos →
   `Stats.set_modifiers`) e, se ativo, `SpellCaster.learn_spell`. Barra
   cheia → `spell_needs_slot` → a `PerkTree` abre em modo "escolher slot" e
   usa `SpellCaster.set_slot`.
5. Os pontos ficam guardados até serem gastos (o selo some com 0).
6. **Reset** (Mestre Arcano, ação `reset_perks`): `reset_with_gold()` →
   cobra ouro → `reset_tree()` devolve `spent_points()`, limpa ranks e volta a
   barra ao loadout base. A aba Talentos tem o mesmo reset (confirmação
   dupla).

## Fluxo de combate e magias

1. `attack` (segurado) → (v8) `Player._primary_attack()`: se o ataque
   padrão é `melee` (Golpe) → `_try_attack()` respeitando o cooldown; senão
   `SpellCaster.cast_primary()` (segue como o passo 2). Ignora se o
   mouse está sobre UI. `_try_attack()`: Gasta stamina × `cost_multiplier`, toca `MeleeFX` e
   `Visual.play_attack(mira)`, e acerta cada `enemy` cujo tile está
   em `melee_cells(mira)` (v4; antes era a `MeleeArea`). **v7**: o acerto
   passa por `ItemEffects.deal_hit(player, alvo, dano)` em vez de
   `Stats.take_damage` direto (ver [Efeitos de
   itens](#efeitos-de-itens-itemeffects-v7)); o arco do `MeleeFX` pega a
   cor do elemento (`ItemEffects.attack_color`).
2. `cast_N` → `SpellCaster.cast(N−1)`: valida slot/cooldown/recurso, registra
   skill, despacha por `type`:
   - `projectile`: `count` projéteis espalhados em `spread_deg`, sprite `fx`
     (ou o id da magia), `slow`, `bonus_vs`;
   - `self_heal`: `heal(amount + magic_power)`;
   - `area`: centro no player ou, com `at_aim`, no ponto mirado (até
     `range`); dano em todos os `enemy` a ≤ `radius` + `slow` opcional + `AreaFX`
     (v7: crítico sorteado e marcado **por alvo** e dano via
     `ItemEffects.deal_hit`, então lendários valem nas magias de área);
   - `buff`: `Stats.add_timed_modifier(buff sem duration, duration)` + toast.
3. Anima o `Visual` com a direção da mira, `VFX.spawn(vfx.cast)` no
   conjurador e emite `spell_cast`. Os outros efeitos (rastro, impacto,
   área, aura, status) estão em [Efeitos visuais](#efeitos-visuais-v4).
4. Todo `take_damage`/`heal` vira número flutuante sozinho (VFX observa os
   `Stats`).

## Fluxo de morte → corpo → loot

1. `Stats` do mob zera → `died` → `Enemy._on_died()`.
2. **Rola o loot primeiro** (`roll_loot`: `chance`, `only_during_quest`) —
   precisa ver a quest ainda `active`, porque o próprio abate pode completá-la.
   **v7**: `_add_region_loot` soma o loot do tier da região
   (`WorldRegions.roll_tier_loot`) e, para chefes, talvez um lendário
   (`roll_legendary`); se cair, chama `mark_legendary_found` **na hora**
   (o lendário já está "fora do sorteio" enquanto espera no corpo). Fora
   de região ou em zona segura não soma nada.
3. Emite `enemy_killed` (XP, quests `kill`, chefe no spawner).
4. Sai do grupo `enemy`, **libera o tile** (corpo no chão não bloqueia),
   desliga colisão, `Visual.play_death()` (o VFX solta `death_puff`); termina
   o passo em andamento e espera `death_finished` (ou 2 s de garantia).
5. `_finish_death`: instancia `Corpse` (`mob_id`, `loot`) **no centro do
   tile lógico** do mob, **no mapa** (pai do mob) → `queue_free` do mob →
   o spawner arma o respawn.
6. Player interage (E/A/clique) → `Corpse.interact()` →
   `EventBus.loot_requested(corpse)` → `LootPanel` (pausa) → `take`/`take_all`
   → ouro na carteira, resto na mochila; o que não cabe fica no corpo.
7. Corpo vazio escurece e some em 10 s; cheio some em 60 s; com lendário
   (v7) em **300 s** (`LEGENDARY_LIFETIME`).
8. **Ciclo de vida do lendário** (v7, QA): `mark_found` ao cair no corpo →
   o player pega (`item_picked_up` marca de novo, idempotente) **ou** o
   corpo sai da árvore (tempo, troca de mapa) com o lendário dentro →
   `Corpse._exit_tree` → `LegendaryRegistry.release(id)` → volta ao
   sorteio. O save ignora lendário que ainda está num corpo. Vendido na
   loja continua `found` (não volta).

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
   `EventBus.map_changed(map_id)` — que faz o `Grid` recalcular o mapa
   (walkability/A*; ocupação zerada) e o Player chamar `grid_sync()`
   (centraliza no tile livre mais próximo do spawn point e reserva).
4. Fade-in. Como o mapa é recriado, **mobs e chefe renascem** ao entrar de
   novo — é assim que o chefe "respawna ao reentrar".
5. Player morre numa dungeon → `WorldManager` chama
   `change_map("overworld", "PlayerSpawn")`.
6. (v7 parte 2) `MapExit` cujo `target_map` não está em
   `WorldManager.MAPS` (`has_map` falso) desenha grades e só mostra o
   toast "Em breve: …" — são as entradas reservadas das dungeons da parte
   4. Ids antigos passam por `MAP_ALIASES` (`town` → `overworld`).
7. Custo da troca para o overworld: instanciar o `TileMapLayer` de 600 ×
   450 leva **~2,8 s a frio** (1º frame) e ~1,85 s ao voltar de dungeon
   (escondido pelo fade). Pendência: carregar por pedaços (chunks) ou
   manter o overworld em memória enquanto o player está numa dungeon.

## Fluxo de diálogo e loja

1. `NPC.interact()` → `dialogue_requested(npc)` → `DialoguePanel` (pausa).
2. Mostra `lines` e as `choices` cuja `condition` passa (ou "Tchau." de
   segurança). Condições: `quest_status:<id>:<status>`,
   `quest_available:<id>`, `quest_locked:<id>`, `has_item:<item>[:<n>]`,
   **`perks_spent`** (tem algum talento comprado). Array = todas.
3. Ações: `close`, `goto`, `open_shop`, `start_quest`, `turn_in_quest`,
   `talk_quest_target`, **`reset_perks`**, **`travel_menu`** (v7 parte 5: menu de viagem do NPC com `travel_net`/`travel_stop`).
4. Placeholders em `lines`/`label`: **`{reset_cost}`**, **`{perk_points}`**.
5. ShopPanel: comprar/vender como na v2 (venda = `value × sell_price_ratio`); lendário pede confirmação (v7 parte 5).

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

Schema atual (`SAVE_VERSION = 3` desde a v7 parte 2). Versão 1 = até a
v5; a 2 (v6) acrescentou `appearance`; a 3 trocou o mapa `town` pelo
`overworld`. Os campos novos são opcionais: save v1 carrega normalmente
(sem `appearance` = aparência padrão). Save de versão **maior** que a do
jogo dá só um aviso e tenta carregar.

**Migração (`SaveSystem.migrate(data)`, estática, sem efeitos
colaterais)** — chamada no começo do `load_game`. Para `version < 3`:
`world.map_id` `"town"` (ou ausente) vira `"overworld"`, e as chaves de
`world.collected_pickups` `"town:<nó>"` viram `"overworld:<nó>"`. A
posição do player **não muda**: a cidade foi colada no overworld nas
mesmas coordenadas (célula 0,0 = centro da cidade nos dois mapas). O
`WorldManager` também aceita `town` em qualquer lugar via `MAP_ALIASES`.
O arquivo só vira v3 no próximo save.

```json
{
  "version": 3,
  "class": "knight",
  "appearance": { "skin": "clara", "hair": "castanho", "outfit": "linho" },
  "player": {
    "position": [x, y],   // v4: sempre o centro do tile lógico
    "stats": { "hp", "mana", "stamina", "xp", "level",
               "melee_skill", "magic_skill", "ranged_skill",
               "melee_uses", "magic_uses", "ranged_uses" },
    "inventory": { "slots": [{ "index", "item_id", "count" }], "gold" },
    "equipment": { "slots": { "weapon", "armor", "helmet", "shield" } },
    "spells": { "loadout": ["heal_self", "whirlwind", "", "", ""],
                "primary": "melee_strike" },   // v8: ataque padrão
    "perks": { "ranks": { "k_weapon_training": 2, "k_whirlwind": 1 }, "points": 1 }
  },
  "quests": { "quests": { "<quest_id>": { "status": 0-3, "progress": n } } },
  "flags": { },
  "world": {
    "map_id": "crypt",
    "opened_chests": { "crypt_reward": true },
    "bosses_defeated": { "skeleton_warrior": 1 }
  },
  "legendaries": ["legend_thornfang"],  // v7, LegendaryRegistry
  "map_fog": { "v": 1, "cell": 4, "maps": { "overworld": {
    "origin": [x, y], "size": [w, h], "len": n, "data": "<base64(deflate)>" } } }
                                        // v7 parte 2, MapFog
}
```

`legendaries` (v7) e `map_fog` (v7 parte 2) são opcionais: save sem o
campo = nenhum lendário encontrado / nada visitado. `spells.primary` (v8)
também: sem ele (ou com um id que sumiu do `spells.json`) fica o
`primary_attack` da classe.

**Ordem do load** (`SaveSystem.load_game`):

1. `WorldManager.deserialize(world)` — carrega o mapa salvo **sem fade**
   (a posição do player é restaurada dentro dele). Sem `world` =
   `overworld` (depois do `migrate`).
2. aparência → `GameState.set_appearance(data.appearance)` **antes** da
   classe, para o Visual já remontar recolorido (id desconhecido ou campo
   ausente = padrão); depois classe → `apply_class` (máximos certos; zera
   perks).
3. `player.deserialize`: **perks antes dos stats** (o +HP máximo dos
   passivos precisa existir antes de restaurar o HP salvo) → stats →
   inventário → equipamento → loadout → `PerkSystem.sanitize_loadout()`
   (tira da barra magias que não vêm da classe nem de perk).
4. `QuestLog.deserialize` (precisa do inventário para `collect`) → flags.
5. (v7) `LegendaryRegistry.deserialize(data.legendaries)` →
   `refresh_player_passives()` (os passivos dos lendários equipados voltam
   para o `Stats`). `Equipment.clear()` também emite
   `equipment_changed` por slot (correção do QA: sem isso os passivos
   ficavam ativos depois de limpar o equipamento).
6. (v7 parte 2) `MapFog.deserialize(data.map_fog)` — no código fica entre
   o `LegendaryRegistry.deserialize` e o `refresh_player_passives` (hook
   do coordenador, `49b10a0`).

Tolerância: save sem `perks` (pré-v3) ganha `level − 1` pontos; perks
removidos do JSON devolvem o custo como ponto; sempre garante
`pontos + gastos ≥ level − 1`. Save sem `world` cai na cidade. Item/magia
removidos viram slot vazio.

**Save alternativo** (para testes): argumento `-- --save-path=<arquivo
ou pasta/>` ou variável `TIBIA_SAVE_PATH` (prioridade nessa ordem; ver
`SaveSystem.resolve_save_path`). Pasta terminada em `/` →
`save_slot_1.json` dentro dela; a pasta é criada ao salvar.
`is_default_path()` diz se está no save real — as suítes de teste abortam
se for `true`.

**Onde fica**: `user://` = `%APPDATA%\Godot\app_userdata\TibiaLikeRPG\`
no Windows. Essa pasta é **a mesma para toda cópia do projeto** (editor,
jogo, worktrees, testes headless) — o Godot a escolhe pelo nome do
projeto, não pela pasta. Por isso testes automatizados devem rodar com a
variável `APPDATA` apontando para uma pasta descartável (ver
`docs/adding_content.md` → Validações e o devlog da v4).

**Não é salvo**: mobs vivos, corpos, buffs, cooldowns, itens no chão,
estado de UI. Max HP/mana/stamina também não (vêm de classe + level + perks
+ passivos de equipamento). Level dos mobs também não (sorteado de novo a
cada spawn).

## Regiões e level dos mobs (v7)

### `data/regions.json`

Lista `regions`, cada uma:

| Campo | O quê |
|---|---|
| `id`, `name` | id e nome pt-BR (aparece no aviso) |
| `map` | `map_id` do `WorldManager` (`overworld`, `crypt`, `cave`) |
| `biome` | `forest`, `desert`, `plains`, `snow`, `cataclysm` ou `dungeon` |
| `loot_biome` | só para `dungeon`: de qual bioma saem os lendários (padrão `forest`) |
| `level` | `[min, max]` — o spawner sorteia o level do mob nessa faixa |
| `loot_tier` | 1–5 (ver `data/loot_tiers.json`) |
| `priority` | maior vence quando retângulos se sobrepõem; empate = a que vem antes no arquivo |
| `safe` | `true` = zona segura: sem aviso, mob no level base, sem loot de tier |
| `rects` | `[[x, y, largura, altura], …]` em **células** (32 px, `Grid.world_to_cell`); vazio/ausente = **o mapa inteiro** (região de fundo) |

Padrão usado nas dungeons: uma região "de fundo" com `rects: []` e
`priority: 0`, e sub-regiões com `priority` 10 (e 20 para a sala do
chefe). No **overworld** (v7 parte 2, 54 regiões, **geradas** pelo
`build_overworld.gd` — ver [Mundo grande](#mundo-grande-overworld-v7-parte-2))
não há região sem `rects`: o fundo é bioma × faixa em retângulos. Regiões
atuais:

| Mapa | Fundo | Sub-regiões |
|---|---|---|
| `overworld` (54) | 14 regiões `ow_<bioma>_<faixa>` (priority 0): faixa `road`/`wild`/`deep` pela distância da estrada; na cratera `rim`/`core` | priority 100: `town_walls` (Bastião) + 21 `ow_safe_<id>` (safe); 50: `ow_ruin_valgelo` 58–68; 20: 6 `ow_camp_<id>`; 15: 2 `ow_pass_<id>` 70–76; 10: as 8 clareiras do Bastião (`town_*`, iguais às da v7 parte 1); 5: `town_outskirts` 1–3 (bloco da cidade) |
| `crypt` (dungeon/floresta, nv 5–14) | Cripta 5–7 (tier 2) | Profundezas 7–9 (tier 2), Câmara do Guardião 12–14 (tier 3) |
| `cave` (dungeon/floresta, nv 12–22) | Caverna 12–13 (tier 3) | Salão dos Orcs 13–15, Galerias do Nordeste 14–15, Toca do Troll 15–16 (tier 3), Santuário do Necromante 20–22 (tier 4) |

### Autoload `WorldRegions`

- Consulta: `region_at(map_id, cell)` (`{}` = nenhuma),
  `region_at_world(map_id, pos)`, `region_of_node(node)` (usa o mapa do
  nó), `current_region()`, `get_region(id)`.
- Leitura de uma região: `level_range(r) -> Vector2i` (x = min, y = max),
  `biome(r)`, `loot_biome(r)` (em `dungeon`, o declarado), `tier(r)`
  (clamp 1–5), `is_safe(r)`.
- Sorteios: `roll_level(r, rng)` (uniforme na faixa),
  `roll_tier_loot(tier, rank, mob_level, player_level, rng)` →
  `[{item_id, count}]` (ouro como `gold_coin`),
  `legendary_chance(...)`, `roll_legendary(r, rank, mob_level,
  player_level, rng)` → id ou `""`, `legendary_pool(biome)` (do bioma,
  sem os já encontrados), `mark_legendary_found(id)`,
  `level_bonus_mult(mob_level, player_level)`.
- O contrato com o `LegendaryRegistry`/`ItemDB` é feito por
  `has_method`/`get_node_or_null`: sem eles, nada cai e nada quebra.
- Signals: `region_entered(region)`, `danger_warning(region,
  player_level)`.
- **Aviso de perigo**: `_process` checa a região do player a cada
  `POLL_INTERVAL` (0,25 s); ao **mudar** de região emite
  `region_entered` e `check_danger`: se não é `safe` e `min − level do
  player ≥ DANGER_LEVEL_GAP` (4), mostra o texto vermelho
  (`DANGER_COLOR`) num `CanvasLayer` próprio por `WARNING_SHOW_TIME`
  (3,5 s). A mesma região só avisa de novo após `WARNING_COOLDOWN` (60 s).
  `warning_text()` serve para testes.
- **Índice espacial (v7 parte 2)**: `region_at` não percorre mais a
  lista. `rebuild_index()` separa as regiões por mapa e, dentro do mapa,
  em **baldes de 16 × 16 células** (`BUCKET`); cada balde guarda só os
  retângulos que encostam nele, já na ordem de prioridade (`rank` =
  posição em `regions`, ordenada por `priority` desc. e ordem do arquivo).
  A consulta olha 1 balde + a 1ª região "mapa inteiro" do mapa. Resultado
  **idêntico** à busca antiga, que ficou como `region_at_linear()` (o
  `check_perf_v7` compara as duas). `set_regions(list)` troca as regiões
  (testes, mapa sintético) e reindexa; `reload()` relê o JSON;
  `rebuild_index()` é chamado sozinho quando a Array muda de tamanho ou é
  trocada (mexeu dentro dela à mão? chame você).

### Level do mob (`scripts/enemies/enemy.gd`)

A fórmula e a explicação estão no **topo do `enemy.gd`**:

```
f(L)   = 1 + 0,04·(L−1) + 0,002·(L−1)²      (f(1) = 1)
razão  = f(level) / f(level_base)
HP, dano, XP × razão      defesa × √razão
velocidade × clamp(1 + 0,003·(level − base), 0,9, 1,15)
cooldown de ataque, alcance e aggro não mudam
```

`f(L)`: 1 → 1,00 · 5 → 1,19 · 10 → 1,52 · 20 → 2,48 · 30 → 3,84 · 60 →
10,32 · 100 → 24,56. Nos níveis baixos cresce ~5%/level (parecido com o HP
do player, que sobe linear), então luta "do mesmo level" fica parelha; o
termo quadrático faz um mob nv 60 matar um player nv 10 em poucos golpes.

Exemplo (HP / dano / XP; valores conferidos pelo `check_regions_v7.gd`):

| Mob (level base) | nv 1 | nv 10 | nv 30 | nv 60 | nv 100 |
|---|---|---|---|---|---|
| Rato (1) | 30 / 4 / 25 | 46 / 6 / 38 | 115 / 15 / 96 | 310 / 41 / 258 | 737 / 98 / 614 |
| Troll (8) | 181 / 13 / 160 | 276 / 20 / 243 | 697 / 50 / 613 | 1873 / 135 / 1648 | 4456 / 321 / 3921 |
| Necromante (21) | 538 / 8 / 769 | 820 / 12 / 1171 | 2069 / 30 / 2955 | 5558 / 79 / 7940 | 13226 / 189 / 18894 |

**Regra**: o `level` do `mobs.json` é **o level em que aqueles stats
valem**. Para os stats antigos continuarem valendo no meio da faixa nova
das dungeons, a v7 subiu o level base de: Goblin 4 → 6, Goblin Arqueiro
5 → 7, Esqueleto 5 → 6, Orc 7 → 9, Xamã Orc 8 → 14, Troll das Cavernas
9 → 15, Guerreiro Esqueleto 5 → 13, Necromante 10 → 21.

Qual level o mob usa (`Enemy._resolve_level`):

1. pré-setado pelo `EnemySpawner` (`last_level = roll_spawn_level()`:
   `fixed_level` > 0, senão sorteio na região; fora de região ou em zona
   segura = level base). Desde a v7 parte 2 o tempo de respawn
   (`get_respawn_delay`) usa esse `last_level`, não o level base;
2. sem level pré-setado (lacaio de chefe, mob posto à mão): o level base
   **puxado para dentro** da faixa da região (clamp);
3. fora de qualquer região: level base.

Helpers estáticos: `Enemy.level_factor(lv)`, `level_ratio(lv, base)`,
`speed_mult(lv, base)`, `stats_at_level(mob_id, lv)` (previsão para
UI/testes). A placa (`nameplate.gd`) mostra o `level` real do nó.

**Itens sem level requerido**: nada no código exige level para equipar
(só a classe, `ItemDB.class_can_equip`) — conferido pelas checagens.

## Loot por tier e lendários (v7)

`data/loot_tiers.json`, **somado** ao loot fixo do mob:

- `tiers."1".."5"`: `gold [min,max]` (sempre cai), `rolls` (tentativas
  de item), `item_chance` (por tentativa), `legendary_chance` (base) e
  `items` (`{item_id, weight, rare?, count?}`, sorteio por peso).
  Base de lendário: 0,0003 · 0,0008 · 0,002 · 0,004 · 0,012.
- Apenas `boss` participa do sorteio de lendários (×15). Chefes dão ouro
  ×6 e mais dois sorteios de itens. Elites dão ouro ×2,5 e mais um sorteio.
- Em `data/chests.json`, `cell` posiciona um baú no mapa aberto antes de
  construir o Grid. O campo `legendary` habilita uma recompensa do bioma em
  área hostil de nível mínimo 55 ou superior. O registro de itens únicos é
  compartilhado com os chefes. A mochila precisa comportar o lote inteiro.
- `level_bonus`: `mult = 1 + min(0,05 × diferença, 1,5)` (diferença =
  level do mob − do player, só positiva). Ouro e `item_chance` × `mult`
  (`item_chance` no máximo 0,95); peso dos `rare` × `1 + (mult−1) × 3`;
  chance de lendário × `1 + (mult−1) × 2`.

Chance final de lendário = `base do tier × rank × bônus de lendário`
(clamp 0–1), sorteado só da lista `legendary_pool(loot_biome)`.

## Efeitos de itens (ItemEffects, v7)

`scripts/combat/item_effects.gd` (`class_name ItemEffects`, só funções
estáticas). O **esquema completo** do campo `effects` está documentado no
topo do arquivo. Resumo:

| Bloco | Faz |
|---|---|
| `{"type": "elemental", "element", "pct"}` | dano extra (% do acerto) + cor do golpe/projétil/número |
| `{"type": "on_hit", "kind": "burn", "element", "chance", "dps", "duration"}` | queimadura/veneno (nó filho `ItemBurn` no alvo; renova; ignora defesa) |
| `{"type": "on_hit", "kind": "slow", "chance", "factor", "duration"}` | lentidão (`apply_slow` do alvo) |
| `{"type": "on_hit", "kind": "lifesteal", "pct"}` | cura o atacante em % do dano causado (com HP cheio não cura) |
| `{"type": "on_hit", "kind": "chain", "chance", "jumps", "pct", "radius"}` | corrente para até `jumps` inimigos vivos no raio, `pct` do dano, sem novos efeitos |
| `{"type": "on_hit", "kind": "crit", "chance"}` | vira o modificador `crit_chance` (passivo) |
| `{"type": "passive", "mods": {...}, "element"?}` | modificadores do `Stats` enquanto equipado (mesmas chaves dos perks + `damage_reduction_pct`); `element` = só a cor |

Elementos (`ELEMENTS`): `fire`, `ice`, `lightning`, `poison`, `holy`,
`shadow` — cada um com nome, cor no mundo, cor na UI, faísca (`hit_*`) e
status (`burn_*`, `frost_slow`, `shock`) em `data/vfx.json`.

**Fluxo de dano com ItemEffects**:

```
melee (player.gd) ─┐
Projectile (player)├─► ItemEffects.deal_hit(atacante, alvo, dano)
SpellCaster (área) ┘      ├─ efeitos = equipped_effects(atacante) (Equipment)
                          ├─ total = dano + dano × pct elemental
                          ├─ VFX.mark_hit_element(alvo, elemento)
                          ├─ alvo.Stats.take_damage(total)  ← defesa/resistência
                          └─ on_hit: burn / slow (não em alvo já morto),
                             lifesteal, chain
```

Projéteis **hostis** continuam com `take_damage` direto. Passivos não
passam por aqui: `LegendaryRegistry` → `ItemEffects.passive_mods(player)`
→ `Stats.set_equip_modifiers(mods)` — um canal **separado** dos perks
(`_perk_mods`, que o `PerkSystem` substitui inteiro); `get_mod` soma perks
+ equipamento + buffs. `damage_reduction_pct` entra no `Stats.mitigate`
depois da defesa, com teto `MAX_DAMAGE_REDUCTION` (0,6).
`ItemEffects.force_procs = true` (testes) faz todo efeito com `chance`
acontecer.

Visual: `MeleeFX` e `Projectile` usam `attack_color(atacante)`;
`item_button.gd` desenha nome e borda laranja; `item_pickup.gd` põe
brilho e faíscas no lendário do chão. Arte por código:
`tools/build_legendaries.py` (ícone = ícone da base com mapa de
gradiente + contorno laranja; camada do paper doll = sheet da base com
troca exata de paleta, paletas em `pixellab_held.LEGENDARY_HELD`, ou
rampa por luminância para armaduras/elmos).

**Testes com `--script` e `class_name`**: num `extends SceneTree` rodado
com `--script`, o arquivo compila **antes** dos autoloads existirem. Por
isso as checagens da v7 carregam `ItemEffects`, `Stats` e `enemy.gd` com
`load("res://…")` em runtime, em vez de usar o `class_name` direto (que
dá erro de parse por citar autoloads).

## Mundo grande (overworld, v7 parte 2)

### Visão geral

```
data/world_layout.json ──► tools/build_overworld.gd (headless, ~8 s, seed fixa)
scenes/world/town_tiles.tscn ─┘   │
assets/tiles/biome_tiles.json ────┤
                                  ├─► scenes/world/overworld_tiles.tscn  (Ground + Objects)
                                  ├─► scenes/world/world_overworld.tscn  (nós: cidade da v6,
                                  │      zonas seguras, placas, entradas, spawners)
                                  ├─► data/regions.json  (só as regiões do overworld)
                                  └─► assets/tiles/world_tileset.tres  (source 1; só se faltar
                                         ou com --tileset)
```

- **Mapa**: id `overworld`, 600 × 450 células (32 px), origem na célula
  `(-110, -230)` (`size`/`origin` do layout). ~2 min e 15 s de ponta a
  ponta a 140 px/s. Cripta e Caverna continuam mapas à parte.
- **Determinístico**: o mesmo `world_layout.json` gera exatamente o mesmo
  mapa (`seed` do layout alimenta o `RandomNumberGenerator` e 4
  `FastNoiseLite`). Mudar a entrada pode mudar sorteios seguintes
  (decoração, spawners) — confira o diff.
- **Cidade da v6 sem deslocamento**: as células de `town_tiles.tscn`
  (bloco −50..49 × −40..39) são copiadas para as **mesmas** células
  globais (centro em 0,0), menos uma borda de 3 células que vira floresta
  do overworld; 4 corredores (`TOWN_CORRIDORS` N/S/L/O) ligam a estrada em
  anel às estradas novas. Os nós da antiga `world_town.tscn` (NPCs,
  ervas, escadas, spawn points, `SafeZone`) estão nas constantes
  `TOWN_NODES` e `TOWN_SPAWNERS` do gerador, nas mesmas posições. Por isso
  a migração do save é só trocar o `map_id`. A placa do Bastião fica num
  poste na praça (`TOWN_SIGN_CELL = (-4, -5)`, QA).
- **Etapas do gerador** (`_run`): tabela de tiles (source 0 = atlas da v6,
  source 1 = biomas, por nome) → `_compute_terrain` (bioma por posição +
  ruído: neve no norte, deserto no sul, floresta no oeste, planícies no
  resto, cratera por distância do centro; mar a leste e sul, montanhas na
  borda, rios e lagos do layout) → `_plan_structures` (cidade da v6,
  cidades com muralha/casas/poço/barracas, porto com cais, ruína,
  vilarejos com cerca, acampamentos com tendas/totem/fogueira, entradas
  de dungeon) → `_build_roads` (A* com custo por terreno; ponte sobre
  água) → `_compute_road_distance` (BFS) → pintura → `_decorate` →
  andabilidade + alcance (BFS a partir do spawn) → `_place_spawners` →
  regiões → cenas.
- **Faixas por distância da estrada** (`band_distance`): ≤ 14 células =
  `road`, ≤ 34 = `wild`, além = `deep`; cada bioma declara level e tier de
  cada faixa. Cratera: `pass`/`rim`/`core`.
- **Atlas**: `biome_tiles.png` é a **source 1** do TileSet
  `world_tileset.tres` (a source 0 continua `world_tiles.png` da v6); a
  colisão de cada tile vem de `assets/tiles/biome_tiles.json` (`full` =
  tile inteiro, `obj` = caixa menor). O gerador pinta **por nome**, então
  trocar a arte não exige gerar de novo. Objetos com fundo transparente
  (árvores, cactos, tendas…) vão na camada `Objects`, por cima do chão.
- **Placeholder**: se `biome_tiles.png` não existe, a 1ª execução grava um
  atlas de cores chapadas no mesmo layout (`PH_COLORS`) e pede
  `godot --headless --path . --import`; rodando de novo, gera o mapa.
- **Opções** (depois de `--`): `--tileset` (regrava a source 1),
  `--placeholder` (regrava o PNG placeholder e sai), `--preview=<pasta>`
  (PNG do mapa inteiro 1 px/célula + recortes 1:1 de uma cidade e de um
  vilarejo).
- **Saída da cena**: os nós da cidade da v6; `SafeZone_<id>` por
  cidade/vilarejo (ruína não); `Dungeon_<id>` (`MapExit` com
  `target_map = <map_id>` do layout, `target_spawn = PlayerSpawn`, prompt
  `E: <nome>`); `Placa_<id>` (`Label`, grupo `place_sign`, z 20, texto
  claro com contorno, metadata `place_id`/`place_kind`); 505 spawners
  `Spawn_<pool>_NNN` (491 do sorteio por chunk + 14 do `spawn_min`, parte
  3) com `mob_id` sorteado de `biome_mobs` e `metadata/mob_pool` (a chave
  da lista). Ver [Mobs por bioma](#mobs-por-bioma-v7-parte-3).
- **Pool de mob por lugar** (`_pool_at`): dentro de acampamento = o
  `mob_pool` dele (`<bioma>_tribe`); na ruína = `snow_ruin`; nas passagens
  da cratera = `cataclysm_pass`; senão `<bioma>_<faixa>` do chunk.
- **Regiões geradas** (`_write_regions`): reescreve só as do overworld e
  migra as do antigo mapa `town` (ids `town_*`, que ficam); Cripta e
  Caverna são mantidas como estão. Prioridades: cidades/vilarejos `safe`
  100, ruína 50, acampamentos 20, passagens 15, clareiras do Bastião 10,
  arredores do Bastião 5, fundo bioma × faixa 0 (retângulos de chunks de
  10 células fundidos).
- **Checagem**: `tools/check_overworld_v7.gd` (layout do contrato,
  tamanho, atlas 8 × 9 e colisões do JSON, BFS do spawn até toda
  cidade/vilarejo/acampamento/entrada e Cripta/Caverna, cratera com 1–2
  passagens, regiões cobrindo todo tile andável, spawners em tile livre e
  da lista certa, placas, "Em breve", descer/voltar das dungeons e save v2
  migrado).

### Spawners dormentes (`enemy_spawner.gd`)

Em mapa cujo maior lado passa de `DORMANT_MIN_MAP_CELLS` (160 células —
só o overworld) o spawner só mantém mob vivo com o player a até
`active_radius` (40) células, distância de Chebyshev. Longe disso fica
**dormente**: não instancia; se o player passa de `active_radius +
despawn_margin` (48), o mob **fora de combate** (vida cheia, sem estar
voltando ao spawn) é recolhido em silêncio (sem loot/XP/timer) e renasce
na hora quando o player volta. Timer de respawn que vence com o spawner
dormente fica **pendente** até o player chegar. A checagem roda 2×/s por
spawner (Timer com fase aleatória). Mapas pequenos (dungeons) ficam
sempre ativos. `EnemySpawner.dormancy_enabled = false` (estático) desliga
tudo — usado em testes.

### Grade (`grid.gd`, caminho rápido)

`_build_static` agora tenta `_fast_walk`: quando todas as camadas usam
tiles de 32 px sem escala/rotação e com deslocamento múltiplo de 32,
varre só as **células usadas** de cada camada e guarda "tem colisão?"
por tipo de tile (cache), em vez de consultar N camadas em cada célula do
retângulo; os sólidos do A* são marcados com `PackedByteArray.find(0)`.
Mesmo resultado, ~3× mais rápido no 600 × 450. Fora do padrão, volta ao
laço antigo.

### MapRender, minimapa e mapa-múndi

- **`MapRender`** (`scenes/ui/map_render.gd`, `RefCounted` estático):
  pré-render do mapa inteiro com **1 pixel por célula** e a **cor média**
  do tile (média dos pixels do atlas pesada pelo alfa, saturação ×1,25).
  O `Ground` (grupo `minimap_ground`) pinta a base; as `TileMapLayer`
  irmãs (`Objects`) misturam por cima pela cobertura do tile. Sem a imagem
  do atlas, cai nas cores por categoria (`Minimap.classify_tile`). Cache
  **estático compartilhado** (`get_map(ground, key)`) — o overworld é
  renderizado uma vez por sessão; `clear_cache()`.
- **Minimapa**: a cada frame desenha só o recorte visível da imagem
  (`draw_texture_rect_region`) e só os mobs dentro da moldura. No modo BIG
  aplica a névoa do `MapFog` e esconde saídas/mobs na névoa (QA).
- **Mapa-múndi** (`WorldMap`, `CanvasLayer`, pausa via `UIPause`): mapa
  atual inteiro do `MapRender`, névoa (`MapFog.fog_image`), nomes de bioma
  (`world_layout.json` → `biomes`; sem o arquivo, calculados das
  regiões), cidades/vilarejos/acampamentos/entradas do layout **só se já
  visitados**, saídas, marcadores de quest e player. Zoom 1–16 (×1,5 por
  passo; roda ×1,2 no ponto do cursor), pan 700 px/s, centralizar,
  arrastar. Abre/fecha pela ação `world_map` (M / R3); fecha também com
  `ui_cancel`.

### MapFog (névoa)

Autoload `MapFog` (`scripts/globals/map_fog.gd`). O mapa é dividido em
quadradinhos de `CELL` = 4 × 4 células; a cada `POLL` (0,2 s), se o
player mudou de célula, os quadradinhos num raio de `REVEAL_RADIUS` (14
células) viram "visitados" (1 byte cada; o overworld dá 150 × 113 ≈ 17
mil bytes, poucas centenas comprimidos). API: `reveal`, `is_revealed`,
`revealed_ratio`, `fog_image(map_id, origin, size)`, `reset`,
`serialize`/`deserialize` (formato no [Save](#save--load); deflate +
base64). Signal `revealed(map_id)`. O `SaveSystem` grava em `map_fog`.

### Números (QA da parte 2)

- Carga a frio do overworld: **~2,8 s** no 1º frame (instanciar o
  `TileMapLayer` 600 × 450); volta de dungeon ~1,85 s sob o fade.
- Andando no overworld: ~120 FPS.
- `check_perf_v7.gd` (mapa sintético 600 × 450, 400 spawners, ~330
  regiões): 55 ok — **só roda com `--fixed-fps 60`** (cada frame vale
  1/60 s de jogo, senão a caminhada de ponta a ponta não termina no limite
  de frames; sem a opção a checagem recusa e sai com código 1).

## Mobs por bioma (v7 parte 3)

28 mobs novos em `data/mobs.json` (+ `appearance.json` `native` e um
material novo cada em `items.json`): 16 **variantes por código** e 12
**mobs novos PixelLab**. Nenhum sistema novo no jogo — mob de bioma é um
mob comum (`enemy.tscn` + `mob_id`), com o level da região e o loot por
tier de sempre. O que mudou foi a **produção** (scripts em `tools/`) e a
**distribuição** no mapa (gerador).

### Variantes por código (`tools/build_variants_v7.py`)

```
git show 0564d68:assets/chars/pl_mob_<base>.png/.json ─┐
git show 0564d68:assets/sprites/items/<mat base>.png ──┤
                         VARIANTS (no script) ─────────┴─► build_variants_v7.py
     ├─► assets/chars/pl_mob_<variante>.png/.json   (sheet recolorida)
     ├─► assets/sprites/items/<material>.png        (ícone recolorido)
     └─► data/mobs.json, appearance.json, items.json (só as chaves das variantes)
```

- **Entrada sempre do git** (`SRC_REV = "0564d68"`, a `main` no início da
  parte 3, já com as correções da v6): rodar de novo dá o mesmo resultado,
  igual ao `fix_sheets_v6.py`.
- **Recolor por grupos**: cada cor única da sheet cai num grupo (pelagem,
  osso, pele, armadura…) por faixas HSV; a cor é trocada por uma **rampa**
  de destino indexada pela **luminância** da cor original. Sombreamento e
  contorno (quase preto, fora dos grupos) ficam iguais; a silhueta não
  muda. "Brilho" (brasas, olhos acesos) = rampa que sobe para cores
  saturadas — é só cor, não há emissão de luz. Slime de Gelo: miolo com
  alfa 205.
- **Stats** (`--no-data` desliga a escrita): os do mob base escalados pela
  fórmula de level do `enemy.gd` até o `level` da variante (meio da faixa
  do bioma: `BIOME_LEVEL` = floresta 10, planícies 22, deserto 37, neve 55,
  cataclismo 85) e depois multiplicados por `mods` (`hp`, `dmg`, `xp`,
  `speed`; `defense` é somada). É no `mods` que se ajusta o balanceamento
  de uma variante (o QA da parte 3 mexeu no Lobo da Neve, Cão Infernal e
  Troll de Cinzas por lá). Escreve só as chaves das variantes, sem
  reformatar o resto dos JSON.
- **Opções**: ids (`python tools/build_variants_v7.py snow_wolf jackal`),
  `--no-data` (só imagens), `--preview=<pasta>` (prévias ampliadas base ×
  variante).
- **Checagem**: `tools/check_mobs_v7_v.gd` (mesmo layout/silhueta da base
  com cores diferentes, nasce, anda, ataca, morre, cadáver, loot).

### Mobs novos PixelLab (N1, N2)

Mesma receita da v5 (`create_character` + `animate_character`, ZIP →
`tools/build_pixellab.py` → `assets/chars/pl_mob_<id>.png/.json`); walk
pelo template `walking`, ataque (`slash`/`cast`) e morte em pixminimax,
sul/norte/leste com oeste espelhado. Extras da parte 3:

- **`tools/build_mobs_v7_n2.py`** (N2): `icons` grava os 6 ícones de
  material por mapa de gradiente sobre ícones da v5 (lidos do git); `fix`
  retoca as sheets dos 6 mobs **depois** do `build_pixellab.py` (quadros de
  magia cortados remapeados em `FRAME_MAPS`, manchas soltas removidas,
  Espectro translúcido). O manifesto ganha `"v7_n2_fix"` e uma sheet que já
  tem a marca é pulada — para refazer, rode o `build_pixellab.py` de novo
  antes. Os IDs no PixelLab estão em `PIXELLAB_IDS`.
- **`tools/build_mobs_v7_n1_icons.py`** (N1): os 6 ícones de material do
  N1 (recolor/pintura sobre `orc_tusk`, `bone`, `troll_hide`; a bolsa é
  desenhada). Determinístico.
- **Projéteis dos conjuradores**: Xamã Presa-Rubra usa `fx: fire_bolt` com
  cor vermelha; Espectro Gélido `fx: ice_lance` (no `data/vfx.json`,
  `projectiles.ice_lance` = rastro `ice_trail` + impacto novo
  `ice_shatter_small`, QA); Horror do Vazio `fx: dark_bolt`.
- **Checagens**: `tools/check_mobs_v7_n1.gd` e `check_mobs_v7_n2.gd`
  (dados, spawner com `fixed_level`, animações nas 4 direções, placa com
  level, ataque/projétil no player, morte, cadáver 1:1, loot).

### Pools, ordem e `spawn_min` (gerador)

- O gerador (`tools/build_overworld.gd`) sorteia o mob de cada spawner na
  lista `biome_mobs[<pool>]` (`_add_spawner`: soma dos pesos, `r =
  randf() × total`, percorre a lista **na ordem** subtraindo os pesos).
  Como a seed é fixa, os números sorteados são sempre os mesmos e **a
  ordem da lista também conta**: trocar a ordem faz o mesmo número cair em
  outro mob. Com poucos spawners num pool isso decide quem aparece (o QA
  pôs o Horror do Vazio primeiro na lista do coração — saiu 4 vezes em vez
  de 1). Mudar peso/ordem não mexe nas posições, mas pode mudar os mobs
  sorteados depois no mesmo RNG.
- **`spawn_min`** (`{pool: mínimo}` no `world_layout.json`; hoje
  `cataclysm_core` 10, `cataclysm_pass` 6, `forest_deep` 12): sub-regiões
  pequenas recebem poucos spawners pelo sorteio por chunk.
  `_reinforce_spawners()` roda **depois** de todos os outros e completa o
  mínimo em células andáveis e alcançáveis do pool, com um **RNG próprio**
  (`seed + 7`) — assim mudar o mínimo não mexe em posição, nome ou mob dos
  spawners anteriores. Se não couber, `push_warning("spawn_min: …")`.
- Resultado: 491 + 14 = **505 spawners** de bioma (fora os 21 do
  Bastião). Acampamentos e a ruína são preenchidos primeiro, em posições
  fixas dentro da estrutura (pools `<bioma>_tribe` e `snow_ruin`), e
  ficam fora do sorteio por chunk.

### Simulação de balanceamento (`tools/sim_balance_v7.gd`)

Não é checagem de regressão: imprime, para cada pool de `biome_mobs` no
**meio da faixa**, uma linha por mob com HP, dano/cooldown e a luta 1 × 1
contra um **cavaleiro** e um **mago** do mesmo level, com equipamento
típico da faixa (`GEAR`) e skill estimado (abates necessários por level),
usando as funções do jogo (`Enemy.stats_at_level`, `Stats.mitigate`,
`compute_damage`, `PlayerClassDB`). Modelo: sem poção/cura/crítico;
cavaleiro 1 golpe a cada 0,6 s, mago `fire_bolt` a cada 1,0 s.

- **margem** = tempo para o player morrer ÷ tempo para matar o mob (> 1: o
  player vence sem curar).
- Depois, o cataclismo contra cavaleiros nv 55 e 65 (margem média, pior e
  tempo para morrer contra 2 mobs).
- **Alertas** (sai com 1): margem do cavaleiro < 1,0 num mob normal (< 0,5
  num elite) no mesmo level; coração da cratera vencível na média por um
  nv 55; borda com **todos** os mobs vencíveis por um nv 55.
- Balanceamento do QA da parte 3 com base nela: Cão Infernal dano 176 →
  153, Lobo da Neve 74 → 65, Troll de Cinzas 227 → 216, Escorpião Gigante
  52 → 46, Golem de Magma 240 → 220 (normais não passam o DPS dos elites;
  elites do cataclismo deixam ~6 golpes ao cavaleiro do mesmo level).

## Personagens PixelLab (v5)

Toda a arte de personagem é própria, gerada no PixelLab e montada por
`tools/build_pixellab.py` (receitas em `docs/adding_content.md`).

### Arquivos

- `assets/chars/<sheet_id>.png` — atlas: as animações empilhadas
  (`walk`, `slash`, `spellcast`, `shoot`, `hurt`), 4 linhas por animação
  (cima, esquerda, baixo, direita; `hurt` pode ter 1 linha só), quadros
  quadrados (32 px de arte num quadro de 40–76 px; o paper doll do player
  usa 64 px).
- `assets/chars/<sheet_id>.json` — manifesto **um por sheet** (dois agentes
  nunca editam o mesmo arquivo):
  ```json
  {"foot": 15.0,
   "layers": [{"texture": "res://assets/chars/plb_iron_sword.png", "z": 40,
               "anims": {"walk": [0, 0, 64, 9, 4], "slash": [0, 256, 64, 8, 4], "...": []}},
              {"texture": "res://assets/chars/plb_iron_sword_back.png", "z": -1, "anims": {}}]}
  ```
  `anims[anim] = [x, y, tamanho_do_quadro, colunas, linhas]`; `foot` =
  px do centro do quadro até a sola do pé (rotação sul). Sheet de arma ou
  escudo tem **duas camadas** (frente z 40, `_back` z −1).
- `data/appearance.json` — quem usa quais sheets (`"native": true`).

### Correções por código (`tools/fix_sheets_v6.py`, v6)

Retoques em sheets e ícones PixelLab **sem gerar nada**: lobo reduzido
(quadro 76 → 60 px, `foot` recalculado), esqueleto sem tom avermelhado,
Guerreiro Esqueleto com capa menos saturada e walk sul com passo, bote da
aranha, morcego legível de perfil, cabelo do player sem pixels brancos
soltos, 4 ícones de arco mais grossos e Escudo Arcano redesenhado.

- **Entrada sempre do histórico**: o script lê a sheet com
  `git show <SRC_REV>:assets/chars/<id>.png` (e o `.json`), com
  `SRC_REV = 3c14878` (sheets originais da v5), e sobrescreve o arquivo
  em `assets/`. Rodar de novo dá o mesmo resultado (não acumula). O
  manifesto ganha `"v6_fix"` com o que foi feito.
- Uso: `python tools/fix_sheets_v6.py` (tudo) ou com ids (`wolf`,
  `skeleton`, `skeleton_warrior`, `spider`, `bat`, `icons`, `hair`).
- **Cuidado ao regenerar**: se um desses mobs for gerado de novo no
  PixelLab, tire o id do `FIXES` — senão o script volta a gravar a versão
  antiga corrigida por cima. O mesmo vale para o `plb_hair`: o `hair` lê o
  cabelo do `SRC_REV`; se o cabelo mudar de verdade no PixelLab, troque o
  `SRC_REV` (ou adapte o `fix_hair`) antes de rodar.

### Criador de personagem (v6)

Cores de pele, cabelo e roupa inicial **por troca de paleta**, sem arte
nova (decisão do usuário: só código, corpo único).

- **Dados**: `data/character_options.json`.
  - `rules[sheet]`: quais pixels da sheet são recoloridos — faixa HSV
    (`hue` 0..1 e `hue_width` = metade da faixa, ≥ 0,5 ignora o matiz;
    `sat`/`val` = `[min, max]`) — e `src` = **cores-chave** da arte
    original, do escuro para o claro. Só 4 sheets têm regra: `plb_base`
    (pele), `plb_hair`, `plb_tunic`, `plb_pants`.
  - `options.skin|hair|outfit`: `[{id, name, swatch, ramps}]` (6 / 6 / 5).
    `ramps[sheet]` = rampa de destino, **mesmo número de cores** de `src`;
    sem rampa = cor original. `outfit` recolore túnica **e** calça.
  - `defaults`: `clara` / `castanho` / `linho` = arte original (rampas
    vazias → **sem shader**).
- **Shader** `assets/shaders/palette_swap.gdshader` (`canvas_item`): se o
  pixel cai na faixa HSV, ele é trocado pela rampa de acordo com a
  **luminância** (interpolando entre as cores-chave), então sombra continua
  sombra. Contorno, roupa de baixo e cinto ficam fora da faixa e não
  mudam. Até 8 cores-chave (`MAX_STOPS`).
- **`LpcAppearance.palette_material(part, app)`** devolve um
  `ShaderMaterial` cacheado por sheet + rampa, ou `null` (sheet sem regra
  ou cor original). O `CharacterVisual` aplica em cada `Sprite2D` no
  `_rebuild` e em `set_appearance`. Itens equipados e botas não têm regra
  → nunca mudam de cor.
- **⚠️ As faixas e cores-chave valem para as PNGs atuais** de `plb_base`,
  `plb_hair`, `plb_tunic` e `plb_pants`. Se alguma for regerada no
  PixelLab, refaça a análise das cores (faixa e `src`) e rode
  `tools/check_appearance_v6.gd`, que acusa vazamento (contorno/roupa de
  baixo/cinto mudando de cor). O check emula a conta do shader na CPU:
  mudou o shader, mude o check.
- **Tela** (`scenes/ui/class_select.gd`): painel "Aparência" com botões de
  cor por grupo, prévia animada (3×, anda e gira as 4 direções, segue o
  card em foco/sob o mouse, `CheckButton` "Ver equipamento inicial") e o
  retrato de cada card = **paper doll da própria classe** (equipamento
  inicial + cores escolhidas, parado de frente, 2× inteiro, centralizado
  por `visual_top()`). Prévia e retratos usam `_make_visual_holder` (um
  `Node2D` com `CharacterVisual` dentro de um `Control`). O
  `SpriteLookup.for_class` (sprite DCSS) virou só **reserva** do
  `CharacterVisual` para classe sem sheets. Ao escolher a classe:
  `GameState.set_appearance` → `class_chosen`. Teclado/gamepad pelo foco
  do tema (`ui_accept`).
- **Fluxo**: `GameState.appearance` → save (`appearance`, versão 2) →
  load (`set_appearance` antes da classe). Morrer/respawnar mantém.

### Modo de teste (v6)

`data/debug.json` (lido por `scenes/main.gd`, `_debug_config`; arquivo
ausente ou inválido = desligado):

| Campo | Efeito |
|---|---|
| `enabled` | liga/desliga tudo |
| `start_gold`, `start_perk_points` | dados na **partida nova** (`_on_class_chosen`, depois do inventário inicial) |
| `f10_gold`, `f10_perk_points` | dados ao apertar **F10** (`_unhandled_input`, tecla física), a qualquer momento — vale também em save existente |

`_grant_debug` põe o ouro como item `gold_coin` (igual ao loot), soma em
`PerkSystem.points` (+ `points_changed`) e mostra um toast. O que foi dado
vai para o save normalmente. **Desligue `enabled` antes de distribuir.**

### Como o `LpcAppearance` carrega

Na primeira consulta (`_ensure`), lê **todos** os `.json` de
`assets/chars/` (`DirAccess.get_files_at`) e guarda cada um em `_parts`
com o **nome do arquivo** como id (`plb_iron_sword.json` → `plb_iron_sword`),
mais o `data/appearance.json`. `resolve(nomes, body)` troca cada nome pelas
camadas do manifesto (`{part, texture, z, anims, foot, order}`), pula nome
ou textura que não existe e ordena por `z` (empate: ordem pedida). Não há
mais `parts.json`: criar uma sheet nova é só gerar o par `.png`/`.json` e
importar.

### Como o `CharacterVisual` monta as camadas (`_rebuild`)

1. **Base**: `layers` da entrada (classe, NPC ou mob). No player:
   `plb_base`, `plb_pants`, `plb_boots`.
2. **Slots** (só player), na ordem `armor`, `helmet`, `shield`, `weapon`:
   `LpcAppearance.native_slot_layers(item_id, slot, slot_defaults)` →
   o `pl` do item equipado; se o slot estiver vazio ou o item não tiver
   `pl`, `slot_defaults[slot]` da classe (`armor` → `plb_tunic`, `helmet`
   → `plb_hair`); sem default, nada. (Elmo **troca** o cabelo, não vai por
   cima.)
3. **Ordem z** (do manifesto): arma/escudo de trás −1, corpo 0, calça 10,
   botas 11, armadura 12, cabelo 13, elmo 14, arma/escudo da frente 40.
4. **Pé**: o `foot` da **primeira parte pedida** (o corpo base), não da
   camada de menor z (seria a `_back` da arma). O rig fica em
   `FOOT_Y − foot × escala`, arredondado para o pixel.
5. Uma `Sprite2D` por camada, com `region_rect` no quadro atual. Camada
   sem a animação atual mostra o quadro parado do `walk` (some só na
   `hurt`). `_clear_rig` remove os sprites velhos **na hora**
   (`remove_child` + `queue_free`): trocar 4 itens no mesmo frame (load do
   save) empilhava as camadas até o fim do frame.
6. **`visual_top()`**: o quadro é bem maior que a arte (lobo: quadro 76 px,
   bicho ~38), então o topo do quadro não serve como "cabeça". Para cada
   camada, `LpcAppearance.content_top(camada, "walk")` mede na imagem o
   pixel opaco mais alto de todos os quadros do walk (cache por textura);
   o maior vira `_content_top`, e `visual_top()` devolve o y no espaço do
   pai. A placa de nome (`scenes/ui/nameplate.gd`) usa isso + 3 px; sem
   sheet devolve `NAN` e a placa volta à regra antiga.

O `Corpse` (`corpse.gd`) segue as mesmas regras para mob native: escala 1
e pé do manifesto; textura = `corpse_texture` (último quadro da `hurt`).
Checagens: `tools/check_paperdoll.gd` (camadas, defaults, sincronia) e
`tools/check_journey_v5.gd` (jornada inteira, 1026 checagens na entrega da
v5); na v6, `tools/check_appearance_v6.gd` (criador de personagem).

### O que o `build_pixellab.py` faz

- `python tools/build_pixellab.py <zip> <sheet_id>` → personagem inteiro
  numa sheet (NPC, mob, chefe).
- `python tools/build_pixellab.py --outfit <zip> plb` → corpo nu
  (`plb_base`) + uma sheet por item do outfit (`plb_<nome>`) + as armas e
  escudos desenhados por `tools/pixellab_held.py`, todas com o **mesmo**
  tamanho de quadro e o mesmo número de quadros.
- Animação reconhecida pelo nome (`walk`, `slash`, `cast` → `spellcast`,
  `shoot`, `death` → `hurt`; dígitos e `-<id>` no fim ignorados). O gerador
  preserva o perfil oeste quando disponível. Depois de recriar a base do
  jogador, rode `godot --headless --path . --script res://tools/build_west_profile.gd`
  para aplicar o desenho do braço, da manga e do cabelo à esquerda.
  Animação com nº ímpar de quadros perde o 1º (quadro de
  referência do PixelLab).
- **Alinhamento de pé**: o PixelLab às vezes gera a animação 1–3 px acima
  ou abaixo da pose parada; o script mede no corpo e aplica o mesmo
  deslocamento em todas as camadas.
- **Armas** (`pixellab_held.py`, refeito na v6): pixel art em texto
  "apontando para cima", **sem contorno**, com o ponto de empunhadura `G`.
  Em cada quadro é girada em **16 direções** (passos de 22,5°) e **só
  depois** ganha o contorno escuro de 1 px (`outline`, cor `OUTLINE`) —
  assim o contorno sai limpo em qualquer ângulo. Colada na mão medida em
  `tools/pixellab_hands.json` (ombro/cotovelo/pulso por quadro, do
  `estimate_skeleton`; quadro sem medida = média dos vizinhos ou rotação
  deslocada pelo bbox). Mão direita atrás do corpo no norte; mão esquerda
  (arco, escudo) atrás no norte e no leste (`BACK_DIRS`).
  Depois de gerar as variantes, `python tools/build_equipped_models.py`
  também executa `tools/build_unique_models.py`. Este último desenha
  os modelos específicos de cada formato de ícone, mantendo os encaixes
  e as paletas regionais. Os elmos especiais têm grades próprias para a
  nuca. A etapa final em `tools/build_rear_gear.py` desenha as outras
  peças de costas, usando a cintura e a cabeça para seguir o movimento.
  A face interna dos escudos fica em `plb_<id>_back.png`. Essa etapa
  só modifica as linhas norte e preserva a última linha de dano, inclusive
  nos atlas sem disparo. `python tools/build_unique_models.py --check`
  compara as silhuetas frontais e detecta costas vazias, idênticas à
  frente ou espelhadas em roupas, elmos e escudos.
  `tools/check_equipped_designs.gd` valida os atlas no Godot e exercita
  os equipamentos em quatro direções. Com janela e `--shots=<pasta>/`,
  salva uma prévia dos conjuntos.
  Em jogo, `scripts/visual/held_pose.gd` posiciona os itens de acordo com
  o pulso em cada quadro, recorta a mão sobre o cabo e inverte a ordem das
  camadas no oeste. `bow_release_point` fornece a origem visual da flecha
  sem mudar a linha de colisão. Testes em `tools/check_player_motion.gd`.
  - **Ângulo** (`plan_angles`): andar/parado = ângulo fixo por direção
    (`KINDS[kind].idle`); no golpe/conjuração (`follow`) segue o
    antebraço, suavizado (média circular com os vizinhos, peso 1-2-1) e
    com **histerese** (`HYSTERESIS` = 14°: mudança menor mantém o ângulo
    anterior). O 1º quadro do `slash` leste/oeste fica no meio do caminho
    entre a pose parada e o quadro 1, passando pela frente. Na morte, do
    quadro `DEATH_DROP_FRAME` em diante a arma fica deitada.
  - **Arco**: a grade é só a madeira (vista leste, barriga à direita); a
    **corda** é desenhada à parte (`_draw_string`, cor `s` da paleta) entre
    as pontas (1ª e última linha). No `shoot`, se a mão direita estiver do
    lado da corda, ela vira um V até a mão (até `STRING_MAX_PULL` = 9 px);
    senão fica reta. No tiro para o norte com os braços erguidos o arco
    inclina `BOW_NORTH_CANT` (−35°) e desloca 2 px para a esquerda.
  - **Escudo**: `art` (frente/sul), `back` (costas/norte) e `side` (vista
    **3/4**, leste: aro + face), encostado na frente do peito pelo
    contorno do corpo em cada quadro (`_body_front`,
    `SHIELD_SIDE_OVERLAP`).
  - **Retoques sem gerar** (`fix_worn_items`, antes de montar): gorro de
    couro sem as abas que pareciam cabelo, manto sombrio sem capuz (pastas
    `items/<item>-v6`, o original do ZIP fica intacto) e
    `fix_bare_shoot_north` (apaga o risco acima da cabeça no `shoot` norte
    do corpo nu, `plb_base`).
- **Depois do `--outfit`**: rode `python tools/fix_sheets_v6.py hair` (o
  build remonta o `plb_hair` sem a limpeza dos pixels brancos soltos).

## Sprites estáticos

- **Escala global**: `appearance.json → defaults.scale.static_div` (28)
  vale para sprites estáticos de mob (ver CharacterVisual → Escala). O
  `defaults.scale.lpc` ainda existe no arquivo, mas só afeta entradas
  **não** native — e hoje não há nenhuma.
- **Convenção de caminho** (`SpriteLookup`):

| Entidade | Caminho | Função |
|---|---|---|
| Mob (fallback sem sheet) | `assets/sprites/mobs/<mob_id>.png` | `for_mob` / `for_mob_fallback` |
| Item (ícone PixelLab, 32×32) | `assets/sprites/items/<item_id>.png` | `for_item` |
| Classe (só reserva: desde a v6 o retrato da seleção é o paper doll) | `assets/sprites/player/<class_id>.png` | `for_class` |
| NPC (fallback sem sheet) | `assets/sprites/npcs/<npc_id>.png` | `for_npc` |
| Projétil | `assets/sprites/fx/<id>.png` (aponta para +X) | `for_fx` |
| Ícone de magia (PixelLab, 32×32) | `assets/sprites/spells/<spell_id>.png` | `for_spell` |
| Corpo | (derivado) | `for_corpse` |

Arquivo ausente → `null` → quem chama mantém o placeholder. Filtro Nearest
(pixel art) é o padrão do projeto.

## TileMaps

- Atlas `assets/tiles/world_tiles.png` (8×6 tiles de 32 px, arte PixelLab
  desde a v6) e TileSet compartilhado `assets/tiles/world_tileset.tres` (1
  physics layer em World; custom data `name`, usada pelo minimapa).
- **O atlas é montado por `tools/build_tiles_v6.py`** a partir de
  `assets/tiles/src_v6/` (fontes PixelLab baixadas: `ts_<nome>.png/.json`
  de 7 tilesets `create_topdown_tileset` standard e `objects/frame_NN.png`
  de 1 lote `create_1_direction_object`; a pasta tem `.gdignore`, o Godot
  não importa). Do tileset só se usam os tiles "cheios" (4 cantos iguais);
  `TERRAINS` diz qual lado (`lower`/`upper`) é qual terreno (o PixelLab às
  vezes troca), `OBJECTS` qual candidato vira qual objeto, e as variações
  `_1`/`_2`, flores, parede de casa, nicho com caveira, portas e sombras são
  feitas por código no meio do tile (bordas intactas → emendam). Semente
  fixa: determinístico, sem rede. O `LAYOUT` (nome → coluna/linha) é **o
  mesmo** de `TILES` em `tools/build_town_tiles.gd` e de `T` em
  `tools/build_dungeons.gd` — trocar a arte não exige repintar mapas nem
  refazer colisão. O `tools/build_assets.py` **não gera mais** o atlas nem
  os ícones (só sprites DCSS de reserva e projéteis).
- Cidade + arredores: `town_tiles.tscn`, gerada por
  `tools/build_town_tiles.gd` (cidade murada no centro — interior x −19..18,
  y −10..9 em células —, portões N/S/L, estrada em anel, floresta com
  clareiras; bloco de células −50..49 × −40..39). **Rodar de novo
  sobrescreve** a cena. Desde a v7 parte 2 ela não é mais um mapa jogável:
  é a **fonte** do Bastião, copiada pelo `build_overworld.gd` — mudou a
  cidade, rode o `build_overworld.gd` depois. `build_town_tiles.gd --
  --tileset` recria o TileSet **só com a source 0**: rode em seguida
  `build_overworld.gd -- --tileset` para pôr a source 1 de volta.
- Overworld: `overworld_tiles.tscn` (~4,7 MB), gerada por
  `tools/build_overworld.gd` (ver [Mundo
  grande](#mundo-grande-overworld-v7-parte-2)); usa as duas sources do
  TileSet. Atlas dos biomas `assets/tiles/biome_tiles.png` (8 × 9, layout
  fixo em `biome_tiles.json`), montado por `tools/build_biome_tiles.py` a
  partir de `assets/tiles/src_biomes/` (15 tilesets standard + 1 lote de
  objetos; mesmo método do `build_tiles_v6.py`).
- Dungeons: `crypt_tiles.tscn` e `cave_tiles.tscn`, geradas por
  `tools/build_dungeons.gd` (salas + corredores escavados num bloco de
  parede; Cripta com salas retangulares, Caverna com salas elípticas).
  `floor`/`wall` de cada dungeon são `[[tiles], [pesos]]`; o `_pick` gasta
  **1 `randf` por célula** seja qual for o peso, então mudar só os pesos
  troca qual tile sai em cada célula mas mantém salas, tochas e colisão
  (na v6 o nicho com caveira `brick_gray_1` da Cripta caiu de 6/1/1 para
  6/1,75/0,25 — 166 → 38 paredes). Mudar `seed`, salas ou corredores
  muda o mapa.
- `Ground` de cada TileMap está no grupo `minimap_ground`.
- `tools/check_tile_collisions.gd` confere **todos os mapas**: NPC/spawner/
  item/baú/escada/spawn point em cima de tile sólido, spawner dentro de
  `SafeZone` e, desde a v4, ponto **fora do centro do tile** (`célula × 32
  + 16`; sugere o centro andável mais próximo) ou **dois pontos no mesmo
  tile**. Sai com código 1 se achar problema.
- A walkability do `Grid` é calculada a partir **destes mesmos tiles**
  (camada com colisão = não andável). Pintar/apagar uma parede no editor
  muda por onde player e mobs andam, sem outro passo.

Comandos e passo a passo: `docs/adding_content.md`.

## Personagem sem classe (v9)

Merge `f8a240b` (Agente S, `3e50b4f`); QA `0efe216`.

### Skills no `Stats` (`scripts/combat/stats.gd`)

- `SKILL_IDS` (ordem canônica: UI, perfis, save), `SKILL_INFO` (nome,
  `track` compatível com os `<track>_damage_pct` antigos, descrição),
  `MAGIC_SKILLS`/`PHYSICAL_SKILLS`, `SKILL_CAP = 100`,
  `CREATION_POINTS = 10`, `CREATION_MAX_PER_SKILL = 5`,
  `SKILL_POINTS_PER_LEVEL = 1`.
- API: `get_skill(id)`, `skill_mult(id)` (1 + 5%/pt), `defense_mult()`
  (2%/pt), `heal_mult(id)` (2,5%/pt), `skill_cap()`, `skill_points`,
  `spend_skill_point(id)`, `set_skills(values, free_points)`,
  `get_archetype()`, `resolve_skill(...)`; sinal `skills_changed`. O
  antigo `skill_changed` (skill-up por uso) saiu no QA.
- Constantes de balanceamento (todas comentadas no arquivo):
  `SKILL_GROWTH` (vida/mana/vigor por ponto), `MANA_REGEN_PER_MAGIC_POINT`
  0,15 (teto 8), `STAMINA_REGEN_PER_PHYSICAL_POINT` 0,8 (teto 24),
  `SKILL_CRIT`/`SKILL_SPEED` com tetos. Para rebalancear, mude aqui e rode
  `tools/sim_balance_v9.gd`.
- **Itens**: `items.json` → `equip.skill` nas armas; `Equipment.weapon_skill()`
  devolve a skill da arma (`unarmed` sem arma). Não há mais `classes` nos
  itens nem `SpellDB.class_can_learn`.
- **Magias**: campo `skill` — String, Array (usa a mais alta do player) ou
  `"weapon"` (a da arma). `skill_track` continua para os modificadores
  `<track>_damage_pct`.

### Arquétipos

`data/archetypes.json` (16): `name`, `description`, `profile` (pesos por
skill) e `chest_class`. `PlayerClassDB.closest_archetype(skills)` =
similaridade de cosseno entre o vetor de pontos e cada `profile`;
`GameState.set_archetype` guarda o id em `GameState.player_class` (nome
herdado). Mostrado na criação, na aba Skills (`SkillUI` lê `get_archetype()`
ou calcula o cosseno sozinho) e recalculado a cada mudança de skill.
Único efeito em jogo: `chest.gd` → `PlayerClassDB.chest_class`.

### Save v4 e migração (`scripts/globals/save_system.gd`)

`SAVE_VERSION = 4`. `_migrate_v4` roda para saves ≤ 3: a classe antiga
vira pontos (`LEGACY_CLASS_SKILLS`), soma 1 ponto de skill **livre** por
nível já ganho, zera os ranks da árvore (pontos = nível − 1; as magias de
talento saem da barra pelo `sanitize_loadout`) e descarta o skill-up
antigo. `class` fica com o id antigo (também é um arquétipo; o load
recalcula). Consequência conhecida: o personagem migrado começa com a vida
das skills fixas até gastar os pontos livres.

## Árvore livre e habilidades (v9)

Merges `e295679` (U, `909ee0d`), `2854470` (T1, `79d31db`), `b11060d`
(T2, `447534c`); carregamento de pastas `1e77505`/`b224863`; QA `0efe216`.

### Dados

- `PerkSystem` e `SpellDB` leem o arquivo principal **e** todos os
  `data/perks/*.json` / `data/spells/*.json` (mesmo formato; chaves
  somadas). `data/perks.json` é `{}`; os ramos ficam em
  `data/perks/physical.json` (warrior, knight, paladin, barbarian, monk,
  archer, thief, assassin) e `data/perks/arcane.json` (mage, battlemage,
  sorcerer, necromancer, warlock, druid, shaman, healer). Id do ramo = id
  do arquétipo.
- Formato do ramo: `{"branches": ["Nome"], "skill": "<skill>", "nodes":
  {id: {name, description, type: active|passive, skill, spell?, effects?,
  max_rank, cost, col, row, requires?, min_level?}}}`.
- **Árvore livre**: `PerkSystem` trata todas as árvores como disponíveis;
  `requires` só vale dentro do ramo.
- **Rótulos pt-BR dos efeitos** (`PerkSystem.describe_effects`):
  `EFFECT_LABELS` (chave → texto), `PERCENT_KEYS` (frações sem `_pct` no
  nome mostradas em %), `NEGATIVE_KEYS` (sinal de menos) e `FLAG_LABELS`
  (liga/desliga, só texto). **Toda chave nova de `effects` precisa de
  rótulo** — sem ele o jogador lê o id cru ("summon limit").
- `Stats.get_mod(key)` aceita qualquer chave: passivo novo não mexe no
  `stats.gd`. Buff temporário: `add_timed_modifier`.

### Tipo de magia `"ability"`

`SpellCaster._cast_ability`: magia com `"type": "ability"` e `"script":
"res://scripts/abilities/<x>.gd"`; o script expõe
`static func cast(caster, spell, stats, dir, target)` (target = ponto
mirado, já com a mira travada). Flag `keeps_stealth: true` = lançar não
quebra a invisibilidade.

- **T1** (`ability_util.gd`: `power`, `mod`, `damage`, `enemies_in_*`,
  `front_cells`, `stun`/`slow`/`bleed`, `set_flag`, `move_to_cell`…):
  `invisibility.gd` (meta `v9_invisible`; hook no `Enemy._think` tira o
  aggro), `weapon_enchant.gd` (7 elementos, inclusive `blood`; entra no
  `item_effects.gd` junto dos efeitos dos itens), `traps.gd`,
  `movement.gd` (investida/rolamento/salto/piscar/passo sombrio na
  grade), `strike.gd` (frontal, giro, rajada, martelo, executor, pelas
  costas — meta `v9_backstab` —, sangramento, furto), `volley.gd`
  (disparo múltiplo/chuva), `shout.gd` (gritos, provocação — meta
  `v9_taunted`: o mob persegue fora do aggro —, auras, posturas),
  `counter.gd` (contra-ataque/aparar), `ability_effects.gd`.
- **T2** (`arcane_util.gd`): `summon.gd` + `scripts/allies/ally.gd`
  (aliados com IA na grade, layer 7 "Ally"; `MAX_ALLIES = 4` no total;
  hooks: `enemy.gd` escolhe entre player e aliados, `projectile.gd` hostil
  acerta aliados), `transmutation.gd` (`CharacterVisual.morph/unmorph`:
  tint/escala ou sheet do mob alvo no Mimetismo), `portal.gd` +
  `scenes/ui/portal_picker.gd` + `portal_gate.gd` (portal de volta),
  `curse.gd`, `heal_area.gd`, `chain.gd`, `drain.gd`, `arcane_strike.gd`,
  `arcane_hooks.gd` (anexado ao player: escudo de mana, esquiva,
  ressurreição, mana/vida por abate, explosão em cadeia).
- VFX só acrescentados em `data/vfx.json` (64 efeitos novos); ícones por
  `tools/build_icons_v9_t1.py` / `build_icons_v9_t2.py`.

### Interface (U + QA)

- `scenes/ui/perk_tree.gd`: lista dos ramos em 2 colunas, grafo do ramo,
  busca, filtro por skill, tooltip com "Escala com", compra, barra,
  botão de ataque, reset com confirmação dupla. `PerkTree.fit_font`
  encolhe a fonte em vez de cortar nomes.
- `scenes/ui/skills_tab.gd` (aba Skills) e `scenes/ui/skill_ui.gd`
  (`SkillUI`: nomes/cores/ícones das skills, leitura defensiva da API do
  `Stats`, arquétipo).
- `player.get_locked_target` usa `is_instance_valid` (alvo liberado sem
  morrer comparava igual a null e quebrava a crosshair).

## Dungeons por bioma (v7 parte 4)

Merge `9e30d2a` (`247d44b`); crédito do Wyrm `10fd22c`.

- **Dados**: `data/world_layout.json` → `dungeons` (id, name, biome,
  `cell` da entrada no overworld, `map_id` = `dg_<id>`, `level`,
  `deep_level`, `tier`, `boss`, `boss_level`, `boss_tier`, `mobs` com
  pesos).
- **Gerador**: `tools/build_dungeons_v7.gd` (determinístico; `THEMES` por
  bioma = tiles de chão/parede/decoração/poças): grade de salas, árvore +
  laços, sala do chefe no fundo; grava `scenes/world/dg_<id>_tiles.tscn`,
  `scenes/world/world_dg_<id>.tscn` e as regiões `dg_<id>*` em
  `data/regions.json`. `WorldManager.MAPS` registra os 11 mapas.
- **Chefes**: `tools/build_bosses_v7.py` (`BOSSES` = base, level, cor,
  escala, aura, lacaio, loot; `MODS` = multiplicadores sobre o mob base
  escalado pelo rank: chefe ~4× a vida de um normal do mesmo level). Lê
  a sheet base do git em `SRC_REV` (reprodutível); grava
  `assets/chars/pl_mob_<chefe>.png/.json` e atualiza só as chaves dos
  chefes em `mobs.json`/`appearance.json`. O Wyrm Branco tem sheet
  PixelLab própria (`build_pixellab.py`); o script só põe os dados.
- **Baús**: `data/chests.json` → `dg_<id>_reward` (tier → ouro/itens;
  `by_class` knight/mage/paladin).
- **Overworld**: o gerador abre as entradas (`Dungeon_<id>` sem "em
  breve") e cria o ponto de volta `FromDungeon_<id>` na frente de cada uma.
- Checagem: `tools/check_dungeons_v7.gd`; `check_tile_collisions.gd`
  inclui os mapas novos (14 no total).

## Cidades, NPCs e viagem (v7 parte 5)

Merge `2da6d28` (`7305b07`).

- **NPCs**: `world_layout.json` → `npcs` (chave = id do assentamento;
  cada NPC: `id`, `name`, `at` relativo ao centro, `dialogue`, `shop?`,
  `travel?`). O `build_overworld.gd` instancia `npc.tscn` (se `at` não for
  andável, usa a célula livre mais próxima dentro da zona segura e avisa).
  Os do Bastião continuam no `TOWN_NODES` do gerador. Aparência em
  `appearance.json` → `npcs.<id>`; 18 sheets por recolor por bioma
  (`tools/build_npcs_v7.py`). Diálogos em `dialogues.json`, lojas em
  `shops.json` (12 novas).
- **Viagem**: `scripts/world/travel.gd` + bloco `travel` (`cart` e `boat`:
  `base`, `per_cell`, `stops`, `always_open`; `landings` = desembarques
  com NPC e placa; `names`). NPC de viagem tem metas `travel_net` e
  `travel_stop`; a escolha `{"action": "travel_menu"}` do diálogo abre o
  menu no `DialoguePanel`. Preço = `base + distância_em_células ×
  per_cell` (múltiplo de 5); destinos = paradas visitadas (`MapFog`) +
  `always_open`. Chegada com fade e `Grid.nearest_free` ao lado do NPC da
  parada.
- **Venda de lendário**: `shop_panel.gd` abre uma confirmação
  (`pending_legendary()`, `confirm_legendary_sale(bool)` para testes).
- **F8**: `main.gd::debug_grant_legendaries` (só com `DebugMode.enabled()`).
- Checagem: `tools/check_cities_v7.gd`.

## Carga do overworld, placas e transições (pendências da v9)

Merge `2fe700f` (`d38b9bb`, `d74edc8`, `abbf9c3`, `6126285`, `71a4821`).

- **Streaming de tiles** (`scripts/world/tile_streamer.gd`): no overworld
  as `TileMapLayer` mestras (`Ground`, `Objects`) ficam com `enabled =
  false` (só dados — Grid, MapRender, minimapa e checagens leem delas) e
  o `TileStreamer` cria pedaços `CHUNK = 32` células perto do player
  (`RADIUS = 2` chunks; anel `SYNC_RADIUS = 1` no mesmo frame; o resto com
  orçamento `BUDGET_US = 4000` por frame; saem além de `KEEP = 3`). Pedaços
  no grupo `tile_chunk` (Grid/MapRender ignoram), mesma colisão (projéteis
  batem). **Ao procurar tiles por nome na cena, ignore o grupo
  `tile_chunk`.**
- **WorldManager**: PackedScene do overworld carregada em **thread** no
  boot (`ResourceLoader.load_threaded_request`) e mantida em memória
  durante as dungeons; streaming ligado no `node_added`; tempos da troca
  em `last_swap_ms`.
- **Cache em disco** (`user://cache/`): `Grid` guarda a parte dos tiles da
  walkability (`user://cache/grid`, um arquivo por mapa com assinatura) e
  o `MapRender` a imagem do mapa grande. Assinatura diferente = refaz.
- **Números** (headless): 1º frame do boot 1,5 s → 0,4 s (0,85 s a frio);
  volta de dungeon 1,6 s → 0,3 s.
- **Placas** (`scenes/ui/nameplate_layer.gd`): empilha para cima as que
  colidem (prioridade alvo travado > hover > chefe > mais perto), esconde
  além de 3 andares.
- **Aviso de perigo**: `WorldRegions` some com fade de 0,2 s ao entrar em
  região `safe` (ou sem perigo).
- **Transições de bioma**: `tools/build_biome_blend.py` gera 210 tiles de
  mistura (borda ondulada + pontilhado) → `assets/tiles/biome_blend.png`
  (+ `.json`), **source 2** do TileSet. O `build_overworld.gd` pinta duas
  camadas sem colisão entre o chão e os objetos, `BlendEdges` e
  `BlendCorners`, pela prioridade neve > gelo > deserto > terra rachada >
  mata fechada > floresta > planície. Pipeline: `build_biome_blend.py` →
  `--import` → `build_overworld.gd`.
- **HUD**: orbes e linha de XP com `mouse_filter = IGNORE` (clique passa);
  o resumo foi para o tooltip do selo de nível. Xamã Presa-Rubra com a
  cor do `fire_trail`.
- Checagem: `tools/check_pending_v9.gd`.

## Próximos sistemas (planejados)

- **Múltiplos slots de save** (hoje é 1 slot fixo).
- **Penalidade de morte** (hoje só volta à cidade).
- **Persistência fina do mundo**: itens no chão (ervas).
- **Feedback**: ícone de buff/lentidão na HUD. (O painel de skills
  veio na v8, aba Skills do menu.)
  (Auras/status no personagem já existem desde a v4.)
- **Opções no jogo** (tremor de tela, volume) — hoje o tremor só desliga
  por configuração de projeto.
- **Validação de IDs** entre JSONs (script que confere referências,
  incluindo os ids de `vfx` das magias).
- **Efeito real (ou nenhum) do arquétipo**: hoje só o baú usa
  (`PlayerClassDB.chest_class`); trocar por loot pela skill mais alta ou
  manter — decisão do usuário.
- **Dificuldade dos chefes** das dungeons por bioma (morrem rápido para
  builds fortes) e **builds frágeis** (assassino/arqueiro/mago puro
  dependem de poção contra chefes) — ver `tools/sim_balance_v9.gd`.
- **Ramo para as magias órfãs** do `spells.json` (Redemoinho, Pisão,
  Tiro Triplo, Bênção, Grande Cura, Nova de Gelo, Escudo Arcano, Flecha
  Sagrada, Grito de Guerra, Pele de Ferro, Chuva de Flechas antiga): nenhum
  nó as ensina desde que `data/perks.json` virou `{}`.
