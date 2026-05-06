# Como adicionar conteúdo

Guia de como acrescentar coisas no jogo sem precisar entender a engine inteira.

## Adicionar um novo tipo de inimigo

Por enquanto temos uma cena genérica `scenes/enemies/enemy.tscn` que serve
como base — vários inimigos diferentes podem ser criados só ajustando os
`@export` no inspector ou via "scene inheritance".

### Caminho rápido (instância com tweaks)

1. Abra o mapa onde quer colocar o mob (`scenes/world/world_town.tscn`).
2. Arraste `scenes/enemies/enemy.tscn` para a árvore de nós.
3. Renomeie pra algo descritivo (ex: `Goblin1`).
4. Selecione o nó e ajuste no Inspector:
   - `Enemy Id`: identificador (ex: `goblin`)
   - `Move Speed`, `Aggro Range`, `Attack Range`
   - `Attack Damage`, `Attack Cooldown`
   - `Xp Reward`
5. Selecione o filho `Stats` e ajuste `Max Hp` (mana/stamina podem ficar 0).
6. Selecione `Sprite2D` e mude `Modulate` pra distinguir visualmente.
7. Posicione no mapa arrastando.

### Caminho recomendado (scene inheritance — quando tiver muitos tipos)

1. Project → New Inherited Scene → escolha `scenes/enemies/enemy.tscn`.
2. Salve como `scenes/enemies/goblin.tscn`.
3. Mude os defaults dos `@export` na cena herdada.
4. Substitua o sprite por uma textura específica.
5. Use essa cena no mapa.

> Quando virarmos data-driven na etapa 5+, mobs poderão ser definidos por
> entradas em `data/mobs.json` — aí esta seção será atualizada.

## Adicionar um novo item

1. Abra `data/items.json`.
2. Acrescente uma entrada nova com a chave sendo o `item_id`:
   ```json
   "iron_sword": {
     "name": "Espada de Ferro",
     "description": "Lâmina simples mas funcional.",
     "type": "weapon",
     "value": 75,
     "stack": false
   }
   ```
3. Tipos suportados pela UI/Inventory hoje: `currency`, `potion`, `misc`.
   Outros (`weapon`, `armor`) ficam no inventário mas ainda não fazem nada
   especial — equipamento entra em etapa futura.
4. Para item usável, adicione `"use_effect": { "heal": 25 }` ou
   `"mana": 20`. Ao clicar no slot do inventário, o efeito é aplicado.

## Adicionar loot a um mob

1. Abra `data/mobs.json`.
2. Edite a entrada do mob (chave = `enemy_id` do nó Enemy):
   ```json
   "rat": {
     "name": "Rato",
     "loot": [
       { "item_id": "rat_tail", "count": 1 },
       { "item_id": "gold_coin", "count": 3 }
     ]
   }
   ```
3. `count` é fixo (loot determinístico). Os `item_id` precisam existir
   em `data/items.json`.

## Adicionar uma nova ação de input

1. Project → Project Settings → Input Map.
2. "Add new action", nomeie (ex: `dodge`).
3. Adicione tecla via "+ Add Event".
4. Use `Input.is_action_pressed("dodge")` ou `event.is_action_pressed("dodge")` no script.

## Adicionar um NPC

1. Abra `data/dialogues.json` e crie a entrada de fala:
   ```json
   "blacksmith_greet": {
     "lines": [
       "Forjar lâminas é minha vida.",
       "Procura algo específico?"
     ],
     "choices": [
       { "label": "Mostre suas armas.", "action": "open_shop", "shop_id": "blacksmith_shop" },
       { "label": "Talvez depois.", "action": "close" }
     ]
   }
   ```
   - `action` aceita: `close`, `goto` (com `next: "outra_entrada"`), `open_shop` (com `shop_id`).
2. (Se for vendedor) Abra `data/shops.json` e crie a loja:
   ```json
   "blacksmith_shop": {
     "name": "Forja do Mestre",
     "sell_price_ratio": 0.5,
     "stock": [
       { "item_id": "iron_sword", "price": 75 }
     ]
   }
   ```
   `sell_price_ratio` é a fração do `value` do item paga ao vender (0.5 = metade).
3. No mapa (`scenes/world/world_town.tscn`):
   - Arraste `scenes/npcs/npc.tscn` para a árvore.
   - Renomeie pra algo descritivo (ex: `Blacksmith`).
   - No Inspector, ajuste `Npc Name`, `Dialogue Id` (`"blacksmith_greet"`), e `Shop Id` (`"blacksmith_shop"` — vazio se não vende nada).
   - Posicione na cidade.
4. Rode com F5, chegue perto e aperte `E`.

## Adicionar uma quest

Hoje só `objective.type = "kill"` está implementado. `collect`/`talk` ficam pra depois.

1. Abra `data/quests.json` e crie a entrada:
   ```json
   "wolf_hunt": {
     "name": "Caçada de lobos",
     "description": "Mate 5 lobos na floresta.",
     "giver_npc_id": "ranger",
     "objective": { "type": "kill", "target": "wolf", "count": 5 },
     "reward": { "gold": 120, "xp": 250 }
   }
   ```
   `target` precisa bater com o `enemy_id` do nó Enemy correspondente.

2. Em `data/dialogues.json`, dê 4 árvores ao NPC (ex: `ranger_*`) e use `condition` pra filtrar:
   ```json
   "ranger_greet": {
     "lines": ["..."],
     "choices": [
       { "label": "Vou ajudar.", "action": "goto", "next": "ranger_offer",
         "condition": "quest_status:wolf_hunt:not_started" },
       { "label": "Como vai a caça?", "action": "goto", "next": "ranger_progress",
         "condition": "quest_status:wolf_hunt:active" },
       { "label": "Os lobos foram mortos.", "action": "goto", "next": "ranger_turn_in",
         "condition": "quest_status:wolf_hunt:completable" }
     ]
   },
   "ranger_offer": {
     "lines": ["..."],
     "choices": [
       { "label": "Aceito.", "action": "start_quest", "quest_id": "wolf_hunt", "next": "ranger_accepted" }
     ]
   },
   "ranger_turn_in": {
     "lines": ["..."],
     "choices": [
       { "label": "Receber recompensa.", "action": "turn_in_quest", "quest_id": "wolf_hunt", "next": "ranger_after" }
     ]
   }
   ```

3. No mapa, instancie o NPC com `npc_id = "ranger"` e `dialogue_id = "ranger_greet"` (e `shop_id` vazio se não vende).

## Adicionar uma magia

1. Abra `data/spells.json` e crie a entrada:
   ```json
   "fireball": {
     "name": "Bola de Fogo",
     "type": "projectile",
     "resource": "mana",
     "cost": 25,
     "damage": 30,
     "speed": 280,
     "range": 360,
     "cooldown": 1.0,
     "skill_track": "magic",
     "color": [1.0, 0.45, 0.2]
   }
   ```
   Tipos suportados: `projectile` (precisa `damage`, `speed`, `range`, `color`) e `self_heal` (precisa `amount`). Trilhas de skill: `melee`, `magic`, `ranged`.

2. Pra deixar a spell acessível ao player, edite o `Loadout` do `SpellCaster` no Inspector do `Player.tscn`:
   - `[0]` → tecla `1`
   - `[1]` → tecla `2`
   - `[2]` → tecla `3`

   Substitua um dos IDs pelo novo `"fireball"`.

3. Spell aparece na barra inferior do HUD automaticamente, com tecla, nome, custo e cooldown.

## Adicionar um spawner de mob

1. No mapa (`scenes/world/world_town.tscn`):
   - Arraste `scenes/world/enemy_spawner.tscn` para a árvore.
   - No Inspector, atribua `Enemy Scene` (ex: `scenes/enemies/enemy.tscn` ou uma cena herdada).
   - Ajuste `Respawn Delay` (segundos entre morte e respawn).
2. Posicione no mapa. O spawner cria 1 inimigo no `_ready` e mantém só 1 vivo por vez.
3. Pra um spawn que sai com mob diferente, crie scenes herdadas (ver "Adicionar inimigo, caminho recomendado") e aponte ao `enemy_scene` da spawner.

## Adicionar um sistema com estado salvável

Quando criar um novo componente cujo estado deve persistir entre saves:

1. No script do componente, adicione 2 métodos:
   ```gdscript
   func serialize() -> Dictionary:
       return { ... }  # campos JSON-friendly (sem nodes/refs)

   func deserialize(data: Dictionary) -> void:
       # aplique data, e re-emita signals pra UI atualizar
   ```
2. Em `scripts/globals/save_system.gd`, dentro de `save_game()` e `load_game()`, agregue a entrada nova no JSON. Bump `SAVE_VERSION` se quebrar compatibilidade.
3. Saves antigos com versão diferente disparam um warning mas tentam carregar — se quiser bloquear, retorne `false` quando a versão não bate.

## Adicionar um obstáculo no mapa

Por enquanto o mapa é placeholder. Para um obstáculo:

1. Adicione um `StaticBody2D` no nó `WorldTown`.
2. Filho `CollisionShape2D` com a forma desejada.
3. `collision_layer = 1` (World).

Quando migrarmos para `TileMapLayer`, este passo será substituído por
desenhar tiles no editor.
