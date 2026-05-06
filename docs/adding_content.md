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

## Adicionar um obstáculo no mapa

Por enquanto o mapa é placeholder. Para um obstáculo:

1. Adicione um `StaticBody2D` no nó `WorldTown`.
2. Filho `CollisionShape2D` com a forma desejada.
3. `collision_layer = 1` (World).

Quando migrarmos para `TileMapLayer`, este passo será substituído por
desenhar tiles no editor.
