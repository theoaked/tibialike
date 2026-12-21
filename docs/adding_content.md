# Como adicionar conteúdo

Receitas passo a passo para acrescentar coisas ao jogo. Quase tudo é só
editar JSON em `data/`; os passos no editor do Godot estão indicados.

**Regras gerais**

- IDs (`item_id`, `mob_id`, `spell_id`, `quest_id`, `npc_id`…) são
  `snake_case`, sem acento e sem espaço. Eles ligam tudo: JSON ↔ JSON, JSON ↔
  cena, JSON ↔ nome do PNG.
- Textos que o jogador vê (`name`, `description`, `lines`, `label`) podem
  ter acento normalmente.
- JSON não aceita vírgula sobrando no último item nem comentários. Depois de
  editar, valide (ver [Validações](#rodar-as-validações-headless)).
- O Godot lê os JSON ao iniciar o jogo: basta rodar de novo (F5) — não
  precisa reabrir o editor.
- Saves antigos continuam funcionando: item/magia removidos viram slot vazio.

Sumário:
[Item comum](#item-comum-ou-poção) ·
[Item equipável](#item-equipável) ·
[Pergaminho](#pergaminho-de-magia) ·
[Magia](#magia-nova) ·
[Mob](#mob-novo) ·
[Spawner](#colocar-o-mob-no-mapa-spawner) ·
[NPC com loja](#npc-com-loja) ·
[Quests](#quests) ·
[Condições de diálogo](#condições-e-ações-de-diálogo) ·
[Classe](#ajustar-ou-criar-classe) ·
[Sprite](#adicionar-um-sprite) ·
[Mapa de tiles](#editar-o-mapa-de-tiles-no-editor) ·
[Validações](#rodar-as-validações-headless)

---

## Item comum ou poção

1. Abra `data/items.json` e acrescente uma entrada (a chave é o `item_id`):
   ```json
   "elixir": {
     "name": "Elixir",
     "description": "Restaura 100 HP e 40 de mana.",
     "type": "potion",
     "value": 120,
     "stack": true,
     "use_effect": { "heal": 100, "mana": 40 }
   }
   ```
2. Campos:
   - `type`: `currency` (vai pra carteira), `potion`, `misc` (material),
     `quest` (não pode ser vendido), `scroll`, `weapon`/`armor`/`helmet`/`shield`.
   - `value`: base do preço de **venda** (loja paga `value × sell_price_ratio`,
     hoje 50%). Garanta que o preço de **compra** na loja seja maior que
     isso, senão o jogador lucra comprando e revendendo.
   - `stack`: `true` empilha até 99 por slot.
   - `use_effect` (opcional): `heal` (HP), `mana`, `stamina`, `learn_spell`.
     Clicar no item no inventário aplica e consome 1.
3. (Opcional) ícone: `assets/sprites/items/elixir.png` (ver
   [Adicionar um sprite](#adicionar-um-sprite)).
4. Para o jogador conseguir o item: coloque numa loja
   ([NPC com loja](#npc-com-loja)), no loot de um mob ([Mob](#mob-novo)) ou
   como recompensa de quest.

## Item equipável

1. Em `data/items.json`, acrescente o bloco `equip`:
   ```json
   "steel_sword": {
     "name": "Espada de Aço",
     "description": "Bem balanceada.",
     "type": "weapon",
     "value": 300,
     "stack": false,
     "equip": { "slot": "weapon", "attack": 10, "classes": ["knight", "paladin"] }
   }
   ```
2. Campos de `equip`:
   - `slot` (obrigatório): `weapon`, `armor`, `helmet` ou `shield`.
   - `attack`: soma no dano corpo a corpo (e no Redemoinho).
   - `"ranged": true`: o `attack` passa a contar **só** para a trilha
     `ranged` (Disparo, Flecha Sagrada) — use em arcos.
   - `defense`: cada 2 pontos reduzem 1 de dano recebido (mínimo 1).
   - `magic_power`: soma no dano e na cura das magias da trilha `magic`.
   - `classes`: quem pode equipar (`knight`, `mage`, `paladin`). Sem o campo
     ou com lista vazia = todas.
3. Use `"stack": false` (equipamento não empilha — a troca de equipamento
   conta com isso).
4. Coloque à venda (ex.: em `blacksmith_shop` de `data/shops.json`) ou no
   loot de um mob.
5. Teste: F5 → compre/pegue → `I` → clique no item → ele vai para o slot e
   o resumo "Ataque · Distância · Defesa · Poder mágico" muda.

> Os bônus são lidos do JSON na hora; mudar o `attack` de um item já vale
> para quem está com ele equipado (inclusive em saves antigos).

## Pergaminho de magia

1. A magia precisa existir em `data/spells.json` (ver [Magia nova](#magia-nova)).
2. Em `data/items.json`:
   ```json
   "scroll_meteor": {
     "name": "Pergaminho: Meteoro",
     "description": "Ensina a magia Meteoro. Somente magos.",
     "type": "scroll",
     "value": 300,
     "stack": true,
     "use_effect": { "learn_spell": "meteor" }
   }
   ```
3. Coloque na loja do Mestre Arcano (`mage_shop` em `data/shops.json`) com
   `price` maior que `value × 0,5`.
4. Quem pode aprender é definido pelo campo `classes` **da magia**, não do
   pergaminho. Se a classe não puder, se já conhecer ou se a barra (5 slots)
   estiver cheia, aparece um aviso e o pergaminho **não** é gasto.

## Magia nova

1. Abra `data/spells.json` e escolha o `type`.

   **Projétil** (`projectile`):
   ```json
   "meteor": {
     "name": "Meteoro",
     "type": "projectile",
     "resource": "mana",
     "cost": 40,
     "damage": 50,
     "speed": 260,
     "range": 360,
     "cooldown": 2.0,
     "skill_track": "magic",
     "color": [1.0, 0.3, 0.1],
     "classes": ["mage"]
   }
   ```
   Opcionais do projétil:
   - `"slow": { "factor": 0.5, "duration": 2.5 }` — deixa o alvo mais lento
     (0.5 = metade da velocidade) por N segundos.
   - `"bonus_vs": { "skeleton": 2.0 }` — multiplica o dano contra esses `mob_id`.

   **Cura própria** (`self_heal`):
   ```json
   "regen": {
     "name": "Regeneração", "type": "self_heal",
     "resource": "mana", "cost": 30, "amount": 50, "cooldown": 2.0,
     "skill_track": "magic", "color": [0.4, 1.0, 0.6],
     "classes": ["paladin"]
   }
   ```
   A cura final é `amount + poder mágico do equipamento`.

   **Área ao redor do player** (`area`):
   ```json
   "ground_slam": {
     "name": "Pisão", "type": "area",
     "resource": "stamina", "cost": 30, "damage": 18, "radius": 90,
     "cooldown": 3.0, "skill_track": "melee", "color": [0.8, 0.6, 0.3],
     "classes": ["knight"]
   }
   ```
   Acerta todos os mobs a até `radius` pixels e desenha um anel (AreaFX).

2. Campos comuns:
   - `resource`: `mana` ou `stamina`; `cost`; `cooldown` (segundos).
   - `skill_track`: `magic`, `ranged` ou `melee`. Define qual skill aumenta o
     dano **e** qual bônus de equipamento entra (`magic` → poder mágico;
     `ranged` → ataque de arco; `melee` → ataque corpo a corpo).
   - `color`: `[r, g, b]` de 0 a 1 — cor do projétil/anel quando não há sprite.
   - `classes`: quem pode aprender. Sem o campo = todas.
3. Escolha **como o jogador ganha a magia** (pelo menos uma):
   - **Inicial**: em `data/classes.json`, ponha o id no `loadout` da classe
     (array de 5 posições; `""` = slot vazio). Só vale para partida nova.
   - **Por level**: em `data/classes.json`, `"spells_by_level": { "6": "meteor" }`.
     Também é concedida ao carregar um save que já passou desse level.
   - **Pergaminho**: ver [Pergaminho de magia](#pergaminho-de-magia).
4. (Opcional) arte:
   - sprite do projétil: `assets/sprites/fx/meteor.png` (desenhado apontando
     para a **direita**);
   - ícone da barra: `assets/sprites/spells/meteor.png` (sem ele, a barra usa
     o sprite do `fx`).
5. Teste: F5 → aprenda a magia → aperte a tecla do slot (1–5).

## Mob novo

Todos os mobs usam a mesma cena `scenes/enemies/enemy.tscn`; o que muda é a
entrada em `data/mobs.json`.

1. Em `data/mobs.json`:
   ```json
   "zombie": {
     "name": "Zumbi",
     "max_hp": 90,
     "move_speed": 45.0,
     "aggro_range": 220.0,
     "attack_range": 28.0,
     "attack_damage": 9,
     "attack_cooldown": 1.5,
     "xp_reward": 80,
     "defense": 2,
     "visual": {
       "body_color": [0.4, 0.55, 0.35, 1.0],
       "body_size": [22, 28]
     },
     "loot": [
       { "item_id": "bone", "count": 1 },
       { "item_id": "gold_coin", "count": 12 },
       { "item_id": "iron_helmet", "count": 1, "chance": 0.05 }
     ]
   }
   ```
2. Campos:
   - `max_hp`, `move_speed` (px/s), `aggro_range` (distância em que começa a
     perseguir), `attack_range`, `attack_damage`, `attack_cooldown` (s),
     `xp_reward`.
   - `defense` (opcional): reduz o dano que o mob recebe (2 de defesa = −1).
   - `visual.body_color` `[r,g,b,a]`: cor do retângulo quando não há sprite.
   - `visual.body_size` `[largura, altura]`: tamanho da **colisão** e da
     barra de HP. Também define a escala do sprite (maior lado ÷ 24, entre
     0,8× e 2,2×).
3. **Loot**: cada entrada tem `item_id` e `count`. Opcionais:
   - `chance`: de 0.0 a 1.0 (0.05 = 5%). Sem o campo = sempre cai.
   - `only_during_quest: "<quest_id>"`: só cai enquanto a quest está ativa
     (ex.: o Amuleto Perdido do Troll).
4. **Mob que ataca à distância**: acrescente o bloco `ranged` e aumente
   `attack_range` (é a distância de onde ele para e atira):
   ```json
   "attack_range": 200.0,
   "ranged": {
     "projectile_speed": 260.0,
     "projectile_range": 300.0,
     "color": [0.75, 0.6, 0.35],
     "fx": "enemy_arrow"
   }
   ```
   - O dano do projétil é o `attack_damage`.
   - `fx` é o nome do sprite em `assets/sprites/fx/<fx>.png`. Já existem
     `enemy_arrow` (flecha) e `dark_bolt` (bola sombria). Sem `fx`, usa
     `enemy_arrow`; sem PNG, usa a `color`.
5. (Opcional) sprite: `assets/sprites/mobs/zombie.png`, desenhado olhando para a
   **esquerda** (o jogo espelha quando o mob anda para a direita).
6. Ponha o mob no mapa com um spawner (próxima seção).

## Colocar o mob no mapa (spawner)

1. No Godot, abra `scenes/world/world_town.tscn` (duplo clique no FileSystem).
2. No painel **Scene**, selecione o nó raiz `WorldTown`.
3. Arraste `scenes/world/enemy_spawner.tscn` do FileSystem para dentro do
   `WorldTown` (ou clique com o direito em `WorldTown` → *Instantiate Child
   Scene…*).
4. Renomeie (F2) para algo como `ZombieSpawn`.
5. No **Inspector**:
   - `Mob Id`: `zombie` (igual à chave em `mobs.json`);
   - `Respawn Delay`: segundos até renascer depois de morrer;
   - `Enemy Scene`: pode deixar vazio (usa `enemy.tscn`).
6. Posicione: arraste no viewport 2D ou digite `Position` no Inspector.
   1 tile = 32 px; o interior da muralha vai de aproximadamente
   x −600..600 e y −310..310. Evite paredes, água funda, árvores e casas.
7. **Ctrl+S** para salvar a cena.
8. Rode `check_tile_collisions` (ver [Validações](#rodar-as-validações-headless))
   para garantir que o spawner não ficou dentro de um tile sólido — senão o
   mob nasce preso.

## NPC com loja

1. **Loja** em `data/shops.json`:
   ```json
   "fisher_shop": {
     "name": "Peixaria",
     "sell_price_ratio": 0.5,
     "stock": [
       { "item_id": "small_health_potion", "price": 20 },
       { "item_id": "stamina_potion", "price": 35 }
     ]
   }
   ```
   - `price` = preço de compra. Mantenha `price > value × sell_price_ratio`
     para não dar lucro de revenda.
   - `sell_price_ratio` = quanto do `value` a loja paga quando o jogador vende.
2. **Diálogo** em `data/dialogues.json`:
   ```json
   "fisher_greet": {
     "lines": ["O rio está generoso hoje.", "Quer comprar algo?"],
     "choices": [
       { "label": "Mostre o que tem.", "action": "open_shop", "shop_id": "fisher_shop" },
       { "label": "Até mais.", "action": "close" }
     ]
   }
   ```
3. **No mapa** (`scenes/world/world_town.tscn`):
   - Arraste `scenes/npcs/npc.tscn` para dentro de `WorldTown`, renomeie
     (ex.: `Fisher`).
   - Inspector: `Npc Id` = `fisher`, `Npc Name` = `Pescador` (aparece acima
     dele), `Dialogue Id` = `fisher_greet`, `Shop Id` = `fisher_shop` (vazio
     se não vende).
   - Posicione num lugar livre dentro da cidade e salve (Ctrl+S).
4. (Opcional) sprite: `assets/sprites/npcs/fisher.png`.
5. Rode o `check_tile_collisions` e teste: F5, chegue perto, `E`.

## Quests

Todas em `data/quests.json`. Estrutura comum:

```json
"quest_id": {
  "name": "Nome no tracker",
  "description": "Texto descritivo.",
  "giver_npc_id": "npc_que_da",
  "requires": "outra_quest",
  "on_start": { "give_items": [{ "item_id": "...", "count": 1 }] },
  "objective": { "type": "kill | collect | talk", "target": "...", "count": 1 },
  "reward": { "gold": 100, "xp": 200, "items": [{ "item_id": "...", "count": 1 }] }
}
```

- `requires` (opcional): um `quest_id` ou um array (`["a", "b"]` = todas
  precisam estar concluídas).
- `on_start.give_items` (opcional): itens entregues ao aceitar.
- `reward.items` (opcional): itens além de ouro/XP. Se a mochila estiver
  cheia, caem no chão aos pés do jogador.

### Tipo `kill`

```json
"zombie_hunt": {
  "name": "Mortos que andam",
  "description": "Mate 5 zumbis no cemitério.",
  "giver_npc_id": "guard",
  "requires": "wolf_hunt",
  "objective": { "type": "kill", "target": "zombie", "count": 5 },
  "reward": { "gold": 200, "xp": 400 }
}
```
`target` = `mob_id` (chave em `mobs.json`). Só conta abates feitos **depois**
de aceitar.

### Tipo `collect`

```json
"silk_order": {
  "name": "Encomenda de seda",
  "description": "Traga 4 sedas de aranha.",
  "giver_npc_id": "merchant",
  "objective": { "type": "collect", "target": "spider_silk", "count": 4 },
  "reward": { "gold": 40, "xp": 80, "items": [{ "item_id": "health_potion", "count": 1 }] }
}
```
`target` = `item_id`. O progresso é **quantos o jogador tem na mochila
agora** (se já tiver ao aceitar, já conta). Se vender/usar, o progresso cai.
Na entrega os itens são removidos. Dica: para itens que só fazem sentido na
quest, use `"type": "quest"` no item (não pode ser vendido).

### Tipo `talk` (levar recado/entrega)

```json
"package_delivery": {
  "name": "Pacote do Vendedor",
  "description": "Leve o pacote à Curandeira e volte.",
  "giver_npc_id": "merchant",
  "on_start": { "give_items": [{ "item_id": "sealed_package", "count": 1 }] },
  "objective": { "type": "talk", "target": "healer", "target_name": "Curandeira", "item": "sealed_package", "count": 1 },
  "reward": { "gold": 30, "xp": 60 }
}
```
- `target` = `npc_id` do NPC com quem falar; `target_name` = nome exibido no
  tracker ("Falar com Curandeira").
- `item` (opcional): item que é **entregue** (removido) ao falar com o alvo.
  Normalmente é dado no `on_start`.
- O NPC alvo precisa de uma escolha com a ação `talk_quest_target` no
  diálogo dele (passo 3 abaixo).

### Diálogos da quest (passo a passo)

1. **No NPC que dá a quest**, na entrada raiz do diálogo, crie uma escolha
   para cada estado:
   ```json
   "merchant_greet": {
     "lines": ["Bem-vindo, aventureiro!"],
     "choices": [
       { "label": "Precisa de ajuda?", "action": "goto", "next": "merchant_pkg_locked",
         "condition": "quest_locked:package_delivery" },
       { "label": "Precisa de ajuda?", "action": "goto", "next": "merchant_pkg_offer",
         "condition": "quest_available:package_delivery" },
       { "label": "Sobre o pacote...", "action": "goto", "next": "merchant_pkg_progress",
         "condition": "quest_status:package_delivery:active" },
       { "label": "Entreguei o pacote.", "action": "goto", "next": "merchant_pkg_turn_in",
         "condition": "quest_status:package_delivery:completable" },
       { "label": "Até mais.", "action": "close" }
     ]
   },
   "merchant_pkg_offer": {
     "lines": ["Pode levar este pacote à Curandeira?"],
     "choices": [
       { "label": "Levo sim.", "action": "start_quest", "quest_id": "package_delivery", "next": "merchant_pkg_accepted" },
       { "label": "Agora não.", "action": "close" }
     ]
   },
   "merchant_pkg_turn_in": {
     "lines": ["Obrigado! Aqui está."],
     "choices": [
       { "label": "Receber recompensa.", "action": "turn_in_quest", "quest_id": "package_delivery", "next": "merchant_after" }
     ]
   }
   ```
   (Crie também as entradas `merchant_pkg_locked`, `_accepted`, `_progress`,
   `merchant_after` com `lines` e um `close`. Se a quest não tem
   `requires`, a escolha `quest_locked` pode ser omitida.)
2. Use `quest_available:<id>` (e não `quest_status:<id>:not_started`) quando
   a quest tem `requires` — assim a oferta só aparece quando o jogador pode
   aceitar.
3. **Só para `talk`**: no diálogo do NPC alvo, acrescente:
   ```json
   { "label": "Trago um pacote do Vendedor.", "action": "talk_quest_target",
     "quest_id": "package_delivery", "next": "healer_package",
     "condition": "quest_status:package_delivery:active" }
   ```
   e a entrada `healer_package` com a resposta.
4. Se o NPC que dá a quest ainda não está no mapa, crie-o
   ([NPC com loja](#npc-com-loja), passo 3, deixando `Shop Id` vazio).
5. Teste: F5 → aceite → veja o tracker → cumpra → entregue. Para repetir o
   teste do zero, apague o save.

## Condições e ações de diálogo

**Condições** (`condition` numa escolha; string ou array — no array **todas**
precisam ser verdadeiras):

| Condição | Verdadeira quando |
|---|---|
| `quest_status:<id>:not_started` / `active` / `completable` / `completed` | a quest está nesse estado |
| `quest_available:<id>` | não iniciada **e** requisitos (`requires`) cumpridos |
| `quest_locked:<id>` | não iniciada **e** requisitos **não** cumpridos |
| `has_item:<item_id>` ou `has_item:<item_id>:<n>` | o jogador tem pelo menos 1 (ou n) do item |

Exemplo com array (só aparece depois das ervas e enquanto o amuleto está bloqueado):
```json
"condition": ["quest_status:herbal_remedy:completed", "quest_locked:troll_amulet"]
```

**Ações** (`action`):

| Ação | Campos | O que faz |
|---|---|---|
| `close` | — | fecha o diálogo |
| `goto` | `next` | mostra outra entrada |
| `open_shop` | `shop_id` (ou usa o `Shop Id` do NPC) | fecha o diálogo e abre a loja |
| `start_quest` | `quest_id`, `next` opcional | aceita a quest |
| `turn_in_quest` | `quest_id`, `next` opcional | entrega e dá a recompensa (fecha se falhar) |
| `talk_quest_target` | `quest_id`, `next` opcional | conta o objetivo `talk` com **este** NPC (fecha se falhar) |

Se nenhuma escolha passar no filtro, o jogo mostra um "Tchau." automático.
Condição com nome errado gera um warning no console e é tratada como verdadeira.

## Ajustar ou criar classe

Em `data/classes.json` (a tela de seleção monta um card por entrada):
`name`, `description`, `stats` (`max_hp`, `max_mana`, `max_stamina`,
`mana_regen_per_sec`, `stamina_regen_per_sec`), `stats_per_level`,
`melee_damage`, `attack_stamina_cost`, `loadout` (5 posições),
`spells_by_level`, `starting_equipment` (`{slot: item_id}`),
`starting_inventory`. Para uma classe nova, lembre de incluir o id dela nos
`classes` dos itens e magias que ela deve usar, e de criar
`assets/sprites/player/<class_id>.png`.

## Adicionar um sprite

O jogo procura o PNG pelo **id**; não precisa editar JSON nem cena.

1. Desenhe/obtenha um PNG **32×32 px** com fundo transparente (pixel art).
   Mobs grandes podem ter mais, mas o jogo já escala pelo `body_size`.
2. Salve na pasta certa, com o nome **exatamente igual ao id**:

   | Para… | Salve em |
   |---|---|
   | mob | `assets/sprites/mobs/<mob_id>.png` (olhando para a esquerda) |
   | ícone de item | `assets/sprites/items/<item_id>.png` |
   | classe do player | `assets/sprites/player/<class_id>.png` |
   | NPC | `assets/sprites/npcs/<npc_id>.png` |
   | projétil | `assets/sprites/fx/<spell_id ou ranged.fx>.png` (apontando para a direita) |
   | ícone de magia | `assets/sprites/spells/<spell_id>.png` |

3. **Reimport**: volte para o editor do Godot — ele detecta o arquivo novo
   e importa sozinho (aparece um `.png.import` ao lado; esse arquivo **vai
   para o git**). Sem o editor aberto, rode o import headless (ver
   [Validações](#rodar-as-validações-headless)).
4. Rode o jogo (F5). Se o PNG não for encontrado, o placeholder colorido
   continua aparecendo — confira nome e pasta.
5. **Licença**: só use arte que você fez ou com licença livre (ex.: CC0).
   Registre a origem em `assets/CREDITS.md` (tabela "Origem de cada arquivo").
   Não use sprites do Tibia.

> Os sprites atuais foram gerados por `tools/build_assets.py` a partir do
> pack CC0 Dungeon Crawl Stone Soup (instruções em `assets/CREDITS.md`).
> Rodar esse script de novo **sobrescreve** os PNGs que ele gera — se você
> trocar um desses arquivos à mão, não rode o script depois (ou ajuste o
> script).

## Editar o mapa de tiles no editor

O mapa da cidade é a cena `scenes/world/town_tiles.tscn`, com 2 camadas
(`TileMapLayer`):

- **`Ground`** — chão (grama, terra, pedra, madeira), água, muralha e paredes das casas;
- **`Objects`** — coisas por cima do chão (árvores, arbustos, fonte, estátuas, caixas, baús, tochas).

A colisão já vem do TileSet: paredes, muralha, água funda, árvores, fonte,
estátuas, caixas, tocos e baús bloqueiam; grama, chão, água rasa, arbustos,
porta aberta e tocha não.

> ⚠️ **Não rode `tools/build_town_tiles.gd` depois de editar o mapa à mão.**
> Ele gera o mapa do zero e **sobrescreve** `town_tiles.tscn` (e o TileSet),
> apagando tudo que você pintou. Depois da primeira edição manual, a cena é
> a fonte da verdade. Faça um commit antes de editar, para poder voltar.

Passo a passo:

1. No painel **FileSystem** (canto inferior esquerdo), dê duplo clique em
   `scenes/world/town_tiles.tscn`.
2. No painel **Scene**, clique em `Ground` ou `Objects` (a camada que vai
   pintar).
3. No rodapé da tela abre o painel **TileMap**. Na aba **Tiles** aparece o
   atlas `world_tiles.png`; clique no tile que quer usar.
4. Escolha a ferramenta na barra do painel TileMap:
   - **Paint** (lápis, atalho `D`): clique/arraste para pintar.
   - **Line** (`L`) e **Rect** (`R`): linha e retângulo.
   - **Bucket** (`B`): preenche uma área.
   - **Picker** (`P`): pega o tile que está no mapa.
   - **Eraser** (`E`) — ou **botão direito** com o lápis: apaga.
5. Navegue no viewport: roda do mouse = zoom; botão do meio (ou espaço +
   arrastar) = mover a vista.
6. Regras práticas:
   - Chão sempre em `Ground`; objetos em `Objects` (assim a árvore fica por
     cima da grama e você pode apagar a árvore sem apagar o chão).
   - Não feche a muralha sem deixar saída, e não pinte tile sólido em cima de
     NPC, spawner ou do `PlayerSpawn` (centro, 0,0).
   - Os tiles de dungeon (pisos/paredes de cripta, porta, baú) estão no mesmo
     atlas, prontos para a futura dungeon.
7. **Ctrl+S** para salvar.
8. Para ver NPCs/spawners junto com os tiles, abra `scenes/world/world_town.tscn`
   (o `TownTiles` aparece lá dentro). Mova NPCs/spawners **nessa** cena, não
   na de tiles.
9. Rode a checagem de colisão (próxima seção) e o jogo (F5). Para enxergar as
   colisões durante o jogo: menu **Debug → Visible Collision Shapes** antes do F5.

## Rodar as validações headless

"Headless" = rodar o Godot sem abrir janela, só no terminal. Use o
executável **`_console.exe`** (ele mostra as mensagens no terminal).

No **PowerShell**, na pasta do projeto (onde está o `project.godot`):

```powershell
# Caminho do Godot (ajuste se estiver em outro lugar)
$godot = "C:\Users\eduar\Downloads\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe"

# 1) Importar assets (PNGs novos, primeira vez após clonar, depois de trocar sprites)
& $godot --headless --path . --import

# 2) NPC/spawner/PlayerSpawn em cima de tile sólido? (0 = ok, 1 = problema)
& $godot --headless --path . --script res://tools/check_tile_collisions.gd
"código de saída: $LASTEXITCODE"

# 3) Smoke test: roda o jogo por ~2 s (120 frames) e fecha.
#    Erros de script (parse) e de JSON aparecem como "ERROR"/"SCRIPT ERROR".
& $godot --headless --path . --quit-after 120

# 4) JSON válido? (não imprime nada se estiver ok; erro aponta o arquivo)
foreach ($f in Get-ChildItem data\*.json) { try { Get-Content $f.FullName -Raw -Encoding UTF8 | ConvertFrom-Json | Out-Null } catch { "ERRO em $($f.Name): $($_.Exception.Message)" } }
```

Saída esperada do passo 2 quando está tudo certo:
`21 pontos checados, 0 problema(s).` Cada problema aparece como
`PROBLEMA: <Nó> em (x, y) encosta no tile '<tile>'` — mova o nó em
`world_town.tscn` para um lugar livre.

Observações:
- O passo 1 pode marcar vários `*.png.import` como modificados no
  `git status` só por fim de linha (CRLF/LF). Se `git diff` não mostrar
  mudança real, descarte com `git checkout -- assets`.
- Só se você quiser **recriar o mapa do zero** (perdendo edições manuais):
  `& $godot --headless --path . --script res://tools/build_town_tiles.gd`
- Regenerar os PNGs a partir do pack: ver `assets/CREDITS.md`
  (`python tools/build_assets.py "<pasta do pack>"`).

---

## Adicionar uma nova ação de input

1. *Project → Project Settings → Input Map*.
2. Digite o nome (ex.: `dodge`) e clique em **Add**.
3. Clique no **+** da ação e aperte a tecla.
4. No script: `Input.is_action_pressed("dodge")` ou
   `event.is_action_pressed("dodge")`.

Para um **6º slot de magia**: crie a ação `cast_6` e aumente
`SpellCaster.MAX_SLOTS` (`scripts/combat/spell_caster.gd`) para 6 — o player
já faz o loop `cast_1..cast_N`.

## Adicionar um sistema com estado salvável

1. No script do componente, crie:
   ```gdscript
   func serialize() -> Dictionary:
       return { ... }  # só valores JSON (números, strings, arrays, dicts)

   func deserialize(data: Dictionary) -> void:
       # aplique data e re-emita signals pra UI atualizar
   ```
2. Se o componente é filho do Player, chame-o em `Player.serialize()` /
   `deserialize()` (`scenes/player/player.gd`), como `equipment` e `spells`.
   Se é global, agregue em `SaveSystem.save_game()` / `load_game()`.
3. Trate a chave ausente (`data.has(...)`) para saves antigos continuarem
   carregando. Só aumente `SAVE_VERSION` se quebrar compatibilidade.
