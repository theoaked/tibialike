# Como adicionar conteúdo

Receitas passo a passo para acrescentar coisas ao jogo. Quase tudo é só
editar JSON em `data/`; os passos no editor do Godot estão indicados.

**Regras gerais**

- IDs (`item_id`, `mob_id`, `spell_id`, `perk_id`, `quest_id`, `npc_id`,
  `chest_id`, `map_id`…) são `snake_case`, sem acento e sem espaço. Eles
  ligam tudo: JSON ↔ JSON, JSON ↔ cena, JSON ↔ nome do PNG.
- Textos que o jogador vê (`name`, `description`, `lines`, `label`) podem
  ter acento normalmente.
- JSON não aceita vírgula sobrando no último item nem comentários. Depois de
  editar, valide (ver [Validações](#rodar-as-validações-headless)).
- O Godot lê os JSON ao iniciar o jogo: basta rodar de novo (F5) — não
  precisa reabrir o editor.
- Saves antigos continuam funcionando: item/magia/talento removidos viram
  slot vazio (talento removido devolve o ponto).

Sumário:
[Item comum](#item-comum-ou-poção) ·
[Item equipável](#item-equipável) ·
[Magia](#magia-nova) ·
[Talento (perk)](#talento-perk) ·
[Mob](#mob-novo) ·
[Chefe](#chefe-boss) ·
[Spawner](#colocar-o-mob-no-mapa-spawner) ·
[Aparência LPC](#aparência-lpc-paper-doll) ·
[NPC com loja](#npc-com-loja) ·
[Quests](#quests) ·
[Condições de diálogo](#condições-e-ações-de-diálogo) ·
[Classe](#ajustar-ou-criar-classe) ·
[Sprite estático](#adicionar-um-sprite-estático) ·
[Mapa/dungeon novo](#novo-mapa-ou-dungeon) ·
[Baú](#baú-de-recompensa) ·
[Mapa de tiles](#editar-o-mapa-de-tiles-no-editor) ·
[Input/gamepad](#adicionar-uma-ação-de-input-teclado--gamepad) ·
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
     `quest` (não pode ser vendido), `weapon`/`armor`/`helmet`/`shield`.
   - `value`: base do preço de **venda** (loja paga `value × sell_price_ratio`,
     hoje 50%). Garanta que o preço de **compra** na loja seja maior que
     isso, senão o jogador lucra comprando e revendendo.
   - `stack`: `true` empilha até 99 por slot.
   - `use_effect` (opcional): `heal` (HP), `mana`, `stamina`. Clicar no item
     no inventário aplica e consome 1. (Não existe mais `learn_spell`:
     magias novas vêm só da [árvore de talentos](#talento-perk).)
3. (Opcional) ícone: `assets/sprites/items/elixir.png` (ver
   [Sprite estático](#adicionar-um-sprite-estático)).
4. Para o jogador conseguir o item: coloque numa loja
   ([NPC com loja](#npc-com-loja)), no loot de um mob ([Mob](#mob-novo)),
   num [baú](#baú-de-recompensa) ou como recompensa de quest.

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
   - `attack`: soma no dano corpo a corpo (e nas magias da trilha `melee`).
   - `"ranged": true`: o `attack` passa a contar **só** para a trilha
     `ranged` (Disparo, Tiro Triplo, Flecha Sagrada, Chuva de Flechas) — use em arcos.
   - `defense`: cada 2 pontos reduzem 1 de dano recebido (mínimo 1).
   - `magic_power`: soma no dano e na cura das magias da trilha `magic`.
   - `classes`: quem pode equipar (`knight`, `mage`, `paladin`). Sem o campo
     ou com lista vazia = todas.
3. Use `"stack": false` (equipamento não empilha — a troca de equipamento
   conta com isso).
4. **Aparência no personagem**: adicione o item em `data/appearance.json` →
   `items` (ver [Aparência LPC](#aparência-lpc-paper-doll)). Sem isso o item
   funciona, só não aparece desenhado no player.
5. Coloque à venda (ex.: `blacksmith_shop` em `data/shops.json`), no loot de
   um mob ou num baú.
6. Teste: F5 → compre/pegue → `I` → clique no item → ele vai para o slot, o
   resumo "Ataque · Distância · Defesa · Poder mágico" muda e o personagem
   troca de visual.

> Os bônus são lidos do JSON na hora; mudar o `attack` de um item já vale
> para quem está com ele equipado (inclusive em saves antigos).

## Magia nova

1. Abra `data/spells.json` e escolha o `type`.

   **Projétil** (`projectile`):
   ```json
   "poison_dart": {
     "name": "Dardo Venenoso",
     "type": "projectile",
     "resource": "stamina",
     "cost": 18,
     "damage": 15,
     "speed": 380,
     "range": 360,
     "cooldown": 1.0,
     "skill_track": "ranged",
     "color": [0.4, 0.9, 0.3],
     "classes": ["paladin"]
   }
   ```
   Opcionais do projétil:
   - `"count": 3` + `"spread_deg": 14` — dispara `count` projéteis em leque,
     separados por `spread_deg` graus (ex.: Tiro Triplo).
   - `"fx": "arrow_shot"` — usa o sprite de outro id
     (`assets/sprites/fx/<fx>.png`) em vez de `fx/<spell_id>.png`.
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

   **Área** (`area`) — por padrão em volta do player:
   ```json
   "thunder_stomp": {
     "name": "Trovão", "type": "area",
     "resource": "stamina", "cost": 30, "damage": 18, "radius": 90,
     "cooldown": 3.0, "skill_track": "melee", "color": [0.8, 0.6, 0.3],
     "slow": { "factor": 0.6, "duration": 1.5 },
     "classes": ["knight"]
   }
   ```
   Com **`"at_aim": true`** + `"range": 260`, o centro da área é o **ponto
   mirado** (cursor, limitado a `range` px; no gamepad, 150 px na direção da
   mira) — ex.: Meteoro e Chuva de Flechas. Acerta todos os mobs a até
   `radius` px e desenha um anel (AreaFX). `slow` é opcional.

   **Buff temporário** (`buff`):
   ```json
   "war_hymn": {
     "name": "Hino de Guerra", "type": "buff",
     "resource": "mana", "cost": 30, "cooldown": 20.0,
     "skill_track": "magic", "color": [1.0, 0.9, 0.5],
     "buff": { "duration": 10.0, "melee_damage_pct": 0.15, "defense": 4 },
     "classes": ["paladin"]
   }
   ```
   O bloco `buff` tem `duration` (s) e qualquer chave de modificador
   ([lista na seção de talentos](#efeitos-possíveis-passivos-e-buffs)). Os
   valores somam enquanto o buff dura; um toast "Nome (Ns)" avisa.

2. Campos comuns:
   - `resource`: `mana` ou `stamina`; `cost`; `cooldown` (segundos).
     Talentos de `cost_reduction_pct` reduzem o custo.
   - `skill_track`: `magic`, `ranged` ou `melee`. Define qual skill aumenta o
     dano, qual bônus de equipamento entra (`magic` → poder mágico;
     `ranged` → ataque de arco; `melee` → ataque corpo a corpo), qual
     `<trilha>_damage_pct` dos talentos vale e qual animação toca
     (`ranged`+projétil = atirar, `melee` = golpe, resto = conjurar).
   - `color`: `[r, g, b]` de 0 a 1 — cor do projétil/anel quando não há sprite.
   - `classes`: quem pode aprender. Sem o campo = todas.
3. **Como o jogador ganha a magia** (uma das duas):
   - **Inicial**: em `data/classes.json`, ponha o id no `loadout` da classe
     (array de 5 posições; `""` = slot vazio). Só vale para partida nova.
   - **Talento ativo**: crie um nó `active` com `"spell": "<spell_id>"` na
     árvore da classe (ver [Talento](#talento-perk)). É o caminho padrão
     desde a v3 — não existem mais pergaminhos nem `spells_by_level`.
4. (Opcional) arte:
   - sprite do projétil: `assets/sprites/fx/<spell_id>.png` (desenhado
     apontando para a **direita**);
   - ícone da barra: `assets/sprites/spells/<spell_id>.png` (sem ele, a barra
     usa o sprite do `fx`).
5. Teste: F5 → compre o talento (P) → aperte a tecla/botão do slot.

## Talento (perk)

Todos em `data/perks.json`, uma árvore por classe:

```json
"knight": {
  "branches": ["Armas", "Defesa", "Vigor"],
  "nodes": {
    "k_weapon_training": { ... },
    "k_whirlwind": { ... }
  }
}
```

`branches` = nome de cada coluna (col 0, 1, 2). A tela da árvore foi
desenhada para **3 colunas × 5 linhas** (`row` 0..4); mais que isso
precisa ajustar `TREE_SIZE` em `scenes/ui/perk_tree.gd`.

**Passivo** (bônus permanente):
```json
"k_thick_hide": {
  "name": "Couro Grosso",
  "description": "Aumenta o HP máximo e a defesa.",
  "type": "passive",
  "effects": { "max_hp": 10, "defense": 1 },
  "max_rank": 3, "cost": 1,
  "requires": ["k_toughness"], "min_level": 4,
  "col": 1, "row": 2
}
```

**Ativo** (ensina uma magia de `spells.json`):
```json
"k_thunder_stomp": {
  "name": "Trovão",
  "description": "Golpeia o chão e atordoa os inimigos.",
  "type": "active",
  "spell": "thunder_stomp",
  "max_rank": 1, "cost": 1,
  "requires": ["k_thick_hide"], "min_level": 6,
  "col": 1, "row": 3
}
```

Campos:
- `name`, `description`: texto da árvore/modal.
- `type`: `passive` (soma `effects` × rank) ou `active` (concede `spell`).
  Ativo deve ter `max_rank: 1`.
- `max_rank` (padrão 1): quantas vezes dá pra comprar; cada rank soma os
  `effects` de novo.
- `cost` (padrão 1): pontos por rank. Lembre: o jogador ganha 1 ponto por
  level (no level 10, 9 pontos no total).
- `requires` (opcional): lista de `perk_id` que precisam ter **rank ≥ 1**.
  Vira uma linha ligando os nós na árvore.
- `min_level` (opcional): level mínimo.
- `col`, `row`: posição na tela.
- Na magia do talento ativo, inclua a classe em `classes` (senão
  `learn_spell` recusa).

### Efeitos possíveis (passivos e buffs)

| Chave | Exemplo | Efeito |
|---|---|---|
| `melee_damage_pct` | `0.05` | +5% de dano corpo a corpo (golpe e magias `melee`) |
| `ranged_damage_pct` | `0.05` | +5% de dano à distância |
| `magic_damage_pct` | `0.05` | +5% de dano mágico |
| `crit_chance` | `0.04` | 4% de chance de crítico (×1,5) em qualquer dano do player |
| `defense` | `2` | +2 de defesa |
| `max_hp` / `max_mana` / `max_stamina` | `20` | +20 no máximo (o atual sobe junto) |
| `hp_regen` / `mana_regen` / `stamina_regen` | `1.0` | +1 por segundo |
| `cost_reduction_pct` | `0.1` | −10% no custo de magias e do golpe (teto: −60% somando tudo) |
| `move_speed_pct` | `0.05` | +5% de velocidade de movimento |

Chave desconhecida é ignorada pelo jogo (e aparece crua no texto da árvore).
Para criar um efeito novo é preciso código: adicione a chave em
`Stats.MODIFIER_KEYS` (`scripts/combat/stats.gd`), leia-a com
`stats.get_mod("chave")` onde fizer sentido e dê um rótulo em
`PerkSystem.EFFECT_LABELS`.

Teste: apague o save (ou use um personagem com pontos), F5, suba de level
ou abra a árvore com `P`, compre e confira o efeito/toast.

## Mob novo

Todos os mobs usam a mesma cena `scenes/enemies/enemy.tscn`; o que muda é a
entrada em `data/mobs.json`.

1. Em `data/mobs.json`:
   ```json
   "zombie": {
     "name": "Zumbi",
     "level": 6,
     "rank": "normal",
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
   - `level` (int): aparece na placa e define a **cor** do nome comparada ao
     level do player; também alonga o respawn (+9 s por level).
   - `rank`: `normal`, `elite` (placa prateada, respawn 300 s) ou `boss`
     (placa dourada, barra de chefe no topo, respawn só ao reentrar no mapa).
   - `max_hp`, `move_speed` (px/s), `aggro_range` (distância em que começa a
     perseguir), `attack_range`, `attack_damage`, `attack_cooldown` (s),
     `xp_reward`.
   - `defense` (opcional): reduz o dano que o mob recebe (2 de defesa = −1).
   - `visual.body_color` `[r,g,b,a]`: cor do retângulo quando não há arte.
   - `visual.body_size` `[largura, altura]`: tamanho da **colisão**. Sem LPC,
     também define a escala do sprite estático (maior lado ÷ 24, entre
     0,8× e 2,2×).
3. **Loot** (vai para o **corpo**): cada entrada tem `item_id` e `count`.
   Opcionais:
   - `chance`: de 0.0 a 1.0 (0.05 = 5%). Sem o campo = sempre cai.
   - `only_during_quest: "<quest_id>"`: só cai enquanto a quest está ativa.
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
   O dano do projétil é o `attack_damage`. `fx` = sprite em
   `assets/sprites/fx/<fx>.png` (existem `enemy_arrow`, `dark_bolt` e os
   das magias, ex.: `fire_bolt`, usado pelo Xamã Orc).
5. **Visual**: se o mob for humanoide, dê uma aparência LPC
   ([Aparência LPC](#aparência-lpc-paper-doll) → `mobs`). Senão, um sprite
   estático `assets/sprites/mobs/<mob_id>.png` olhando para a **esquerda**
   (animado por código). Ids compostos herdam a arte do "parente": um
   `cave_spider` sem arte própria usa a da `spider`.
6. Ponha o mob no mapa com um [spawner](#colocar-o-mob-no-mapa-spawner).

A placa (nome, nível, vida), o ponto no minimapa, o corpo e o marcador de
quest funcionam sozinhos para qualquer mob novo.

## Chefe (boss)

1. No mob, use `"rank": "boss"` e acrescente o bloco `boss` (tudo opcional):
   ```json
   "rank": "boss",
   "boss": {
     "enrage_below": 0.5,
     "enrage_speed_mult": 1.3,
     "enrage_cooldown_mult": 0.6,
     "summon": { "mob_id": "skeleton", "count": 2, "interval": 12.0, "max_alive": 4, "range": 300.0 }
   }
   ```
   - **Fúria**: quando o HP cai abaixo de `enrage_below` (fração), multiplica
     `move_speed` e `attack_cooldown` (menor = ataca mais rápido), deixa o
     chefe avermelhado e mostra "X entra em fúria!".
   - **Invocação**: a cada `interval` s, se o player estiver a até `range`
     px, cria `count` lacaios (`mob_id`) em volta, com no máximo
     `max_alive` vivos ao mesmo tempo.
2. Coloque o spawner do chefe na última sala da dungeon (nome sugerido
   `BossSpawn`), com um [baú](#baú-de-recompensa) e um `MapExit` de volta
   por perto.
3. Matar o chefe registra a vitória no save (`bosses_defeated`) e mostra
   "Chefe derrotado: X!". Ele volta quando o jogador sai e entra de novo.

## Colocar o mob no mapa (spawner)

1. No Godot, abra o mapa: `scenes/world/world_town.tscn` (arredores),
   `world_crypt.tscn` ou `world_cave.tscn`.
2. No painel **Scene**, selecione o nó raiz (`WorldTown`, `WorldCrypt`…).
3. Arraste `scenes/world/enemy_spawner.tscn` do FileSystem para dentro dele
   (ou botão direito → *Instantiate Child Scene…*).
4. Renomeie (F2) para algo como `ZombieSpawn1`.
5. No **Inspector**:
   - `Mob Id`: `zombie` (igual à chave em `mobs.json`);
   - `Respawn Delay`: deixe **−1** (automático pelo rank/level) ou ponha
     segundos fixos;
   - `Leash Range`: distância máxima que o mob persegue antes de voltar
     (padrão 360 px; 0 = sem leash);
   - `Enemy Scene`: pode deixar vazio (usa `enemy.tscn`).
6. Posicione (1 tile = 32 px). **Na cidade, só fora dos muros** — nas
   clareiras da floresta. Dentro da `SafeZone` o mob nunca fica (e o
   checador acusa erro). Evite paredes, água funda e árvores.
7. **Ctrl+S** para salvar a cena.
8. Rode `check_tile_collisions` ([Validações](#rodar-as-validações-headless)).

## Aparência LPC (paper doll)

Os personagens animados são montados em camadas do **LPC (Liberated Pixel
Cup)**. Três peças:

- `assets/lpc/parts/<parte>.png` (+ `<parte>_bg.png`): atlas de cada parte
  (corpo, cabeça, cabelo, roupa, arma…), com as animações walk, slash,
  thrust, spellcast, shoot e hurt nas 4 direções.
- `assets/lpc/parts.json`: manifesto (onde cada animação está no atlas).
  **Gerado** — não edite à mão.
- `data/appearance.json`: quem usa quais partes. **É aqui que você mexe.**

### Usar partes que já existem

Os nomes disponíveis são as chaves de `PARTS` em `tools/build_lpc.py`
(ex.: `body_human`, `head_male`, `hair_long_red`, `shirt_blue`,
`armor_plate`, `helmet_nasal`, `sword_iron`, `staff_arcane`, `bow_long`,
`shield_iron`, `hood_black`…). O jogo procura `<parte>_<body>` e depois
`<parte>` — então escreva só `shirt_blue`, sem o sufixo do corpo.

- **Item equipável** (`items`):
  ```json
  "steel_sword": { "layers": ["sword_iron"] },
  "oak_staff": { "layers": ["staff_oak"], "attack_anim": "thrust" },
  "mage_robe": { "layers": ["robe_purple"], "layers_male": ["shirt_purple"] }
  ```
  `attack_anim` troca a animação do golpe (padrão `slash`; cajados usam
  `thrust`). `layers_<body>` (ex.: `layers_male`) substitui `layers` para
  aquele tipo de corpo — útil quando a peça só existe para um corpo.
- **NPC** (`npcs`, chave = `npc_id`) e **classe** (`classes`): corpo completo.
  ```json
  "fisher": { "body": "male", "layers": ["body_human", "head_male", "hair_plain_brown", "shirt_navy", "pants_tan", "boots_brown"] }
  ```
- **Mob** (`mobs`, chave = `mob_id`):
  ```json
  "zombie": { "body": "male", "scale": 1.1, "layers": ["body_zombie", "head_zombie", "pants_brown"] }
  ```
  `body`: `male`, `female`, `teen` ou `muscular` (precisa existir a variante
  da parte para esse corpo). `scale`: tamanho (chefes usam 1,15–1,4).
- A ordem de desenho vem do `z` de cada parte (do gerador LPC), não da
  ordem na lista. Parte com nome errado é **ignorada** (o resto aparece).
- Teste: F5 e olhe o personagem; para equipamento, equipe pelo inventário.

### Adicionar uma parte nova (com licença e créditos)

Requer Python 3 + Pillow (`pip install pillow`) e git.

1. Clone o gerador (esparso, sem baixar tudo):
   ```powershell
   git clone --depth 1 --filter=blob:none --sparse https://github.com/LiberatedPixelCup/Universal-LPC-Spritesheet-Character-Generator C:\lpc-gen
   ```
2. Ache a peça em `C:\lpc-gen\sheet_definitions\` (JSON por peça; o site
   do gerador ajuda a ver como ela fica). **Confira a licença** no campo
   `credits` do JSON: só servem as aprovadas — CC0, CC-BY, CC-BY-SA,
   GPL 2/3, OGA-BY. **NC/ND nunca.**
3. Em `tools/build_lpc.py`, acrescente em `PARTS`:
   ```python
   "cape_red": {"def": "cape/cape_solid.json", "bodies": HUMAN,
                "recolor": [("cloth", "white", "red")]},
   ```
   - `def`: caminho dentro de `sheet_definitions/`;
   - `bodies`: corpos a gerar (`male`, `female`, `teen`, `muscular`; com
     mais de um, o id vira `cape_red_male`, `cape_red_female`…);
   - `variant` (opcional): nome do arquivo da variante de cor que já vem
     pronta no gerador;
   - `recolor` (opcional): `(material, cor_base, cor_alvo)` com material
     `body`, `cloth`, `hair` ou `metal` e cores das paletas do gerador.
4. Liste e baixe só os PNGs necessários:
   ```powershell
   python tools/build_lpc.py C:\lpc-gen --plan > lpc_files.txt
   Get-Content lpc_files.txt | git -C C:\lpc-gen sparse-checkout set --no-cone --stdin
   ```
5. Gere: `python tools/build_lpc.py C:\lpc-gen`. Ele recria
   `assets/lpc/parts/`, `parts.json` e **`assets/lpc/CREDITS_LPC.md`**
   (autores e licenças por arquivo). O script **aborta** se a camada não
   tiver crédito ou tiver licença fora da lista — não contorne isso.
6. Importe no Godot (abra o editor ou `--import`, ver Validações).
7. Use a parte em `data/appearance.json`.
8. Se for uma fonte nova (não o gerador LPC), registre em `assets/CREDITS.md`.
9. Commit incluindo os PNGs, os `.png.import`, `parts.json` e
   `CREDITS_LPC.md`. **A atribuição é obrigatória** pela licença
   CC-BY-SA/GPL — nunca apague linhas de crédito.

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
   Mantenha `price > value × sell_price_ratio` para não dar lucro de revenda.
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
   - Posicione num lugar livre **dentro dos muros** e salve (Ctrl+S).
4. **Aparência**: entrada em `appearance.json` → `npcs` → `fisher`
   ([Aparência LPC](#aparência-lpc-paper-doll)); sem ela, usa
   `assets/sprites/npcs/fisher.png` ou o retângulo colorido.
5. Rode o `check_tile_collisions` e teste: F5, chegue perto, `E`.

Os ícones "!"/"?" sobre o NPC e o marcador de quest aparecem sozinhos
quando ele for `giver_npc_id` ou alvo de alguma quest.

## Quests

Todas em `data/quests.json`. Estrutura comum:

```json
"quest_id": {
  "name": "Nome no tracker",
  "description": "Texto descritivo.",
  "giver_npc_id": "npc_que_da",
  "requires": "outra_quest",
  "marker_map": "crypt",
  "on_start": { "give_items": [{ "item_id": "...", "count": 1 }] },
  "objective": { "type": "kill | collect | talk", "target": "...", "count": 1 },
  "reward": { "gold": 100, "xp": 200, "items": [{ "item_id": "...", "count": 1 }] }
}
```

- `requires` (opcional): um `quest_id` ou um array (todas concluídas).
- `marker_map` (opcional): `map_id` onde o objetivo está (ver
  [Quest de dungeon](#quest-de-dungeon)).
- `on_start.give_items` (opcional): itens entregues ao aceitar.
- `reward.items` (opcional): se a mochila estiver cheia, caem no chão.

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
`target` = `mob_id`. Só conta abates feitos **depois** de aceitar.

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
`target` = `item_id`. Progresso = **quantos o jogador tem na mochila
agora**. Na entrega os itens são removidos. Itens só de quest: use
`"type": "quest"` no item (não pode ser vendido).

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
- `target` = `npc_id` do alvo; `target_name` = nome no tracker.
- `item` (opcional): entregue (removido) ao falar com o alvo.
- O NPC alvo precisa de uma escolha `talk_quest_target` no diálogo (passo 3
  abaixo).

### Quest de dungeon

Igual a uma `kill` normal, com o chefe como alvo e `marker_map`:

```json
"crypt_warrior": {
  "name": "O Guerreiro da Cripta",
  "description": "Desça pela escada da cripta (noroeste da cidade) e derrote o Guerreiro Esqueleto.",
  "giver_npc_id": "guard",
  "requires": "wolf_hunt",
  "marker_map": "crypt",
  "objective": { "type": "kill", "target": "skeleton_warrior", "count": 1 },
  "reward": { "gold": 400, "xp": 900, "items": [{ "item_id": "health_potion", "count": 3 }] }
}
```

Como o marcador do minimapa decide (sem você programar nada):
- quest **ativa** e você **fora** do `marker_map` → aponta para o `MapExit`
  cujo `target_map` é o `marker_map` (a escada da dungeon);
- dentro do `marker_map` → aponta para o spawner do `target`;
- quest **completable** → aponta para o NPC que deu a quest (e, se você
  estiver na dungeon, para a saída rumo à cidade).

Sem `marker_map` funciona igual para alvos na cidade. Escreva na
`description` onde fica a entrada — ajuda quem não olha o minimapa.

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
   (Crie também `merchant_pkg_locked`, `_accepted`, `_progress` e
   `merchant_after` com `lines` e um `close`.)
2. Use `quest_available:<id>` (e não `quest_status:<id>:not_started`) quando
   a quest tem `requires`.
3. **Só para `talk`**: no diálogo do NPC alvo, acrescente:
   ```json
   { "label": "Trago um pacote do Vendedor.", "action": "talk_quest_target",
     "quest_id": "package_delivery", "next": "healer_package",
     "condition": "quest_status:package_delivery:active" }
   ```
4. Teste: F5 → aceite → veja o tracker e o marcador → cumpra → entregue.

## Condições e ações de diálogo

**Condições** (`condition` numa escolha; string ou array — no array **todas**
precisam ser verdadeiras):

| Condição | Verdadeira quando |
|---|---|
| `quest_status:<id>:not_started` / `active` / `completable` / `completed` | a quest está nesse estado |
| `quest_available:<id>` | não iniciada **e** requisitos cumpridos |
| `quest_locked:<id>` | não iniciada **e** requisitos **não** cumpridos |
| `has_item:<item_id>` ou `has_item:<item_id>:<n>` | o jogador tem pelo menos 1 (ou n) do item |
| `perks_spent` | o jogador tem algum talento comprado |

**Ações** (`action`):

| Ação | Campos | O que faz |
|---|---|---|
| `close` | — | fecha o diálogo |
| `goto` | `next` | mostra outra entrada |
| `open_shop` | `shop_id` (ou o `Shop Id` do NPC) | fecha o diálogo e abre a loja |
| `start_quest` | `quest_id`, `next` opcional | aceita a quest |
| `turn_in_quest` | `quest_id`, `next` opcional | entrega e dá a recompensa (fecha se falhar) |
| `talk_quest_target` | `quest_id`, `next` opcional | conta o objetivo `talk` com **este** NPC |
| `reset_perks` | `next` opcional | cobra `max(100, level × 40)` de ouro e devolve todos os pontos de talento (fecha com aviso se não há talentos ou ouro) |

**Placeholders** em `lines` e `label`: `{reset_cost}` (preço do reset) e
`{perk_points}` (pontos livres). Exemplo real: diálogo `mage_trainer_*`.

Se nenhuma escolha passar no filtro, aparece um "Tchau." automático.
Condição com nome errado gera warning no console e é tratada como verdadeira.

## Ajustar ou criar classe

Em `data/classes.json` (a tela de seleção monta um card por entrada):
`name`, `description`, `stats` (`max_hp`, `max_mana`, `max_stamina`,
`mana_regen_per_sec`, `stamina_regen_per_sec`), `stats_per_level`,
`melee_damage`, `attack_stamina_cost`, `loadout` (5 posições — as magias
iniciais), `starting_equipment` (`{slot: item_id}`), `starting_inventory`.

Para uma classe nova, também:
- uma árvore em `data/perks.json` com a mesma chave;
- o id nos `classes` dos itens e magias que ela deve usar;
- a aparência em `data/appearance.json` → `classes` (sem ela, usa a do
  cavaleiro);
- o retrato `assets/sprites/player/<class_id>.png` (tela de seleção).

## Adicionar um sprite estático

Para ícones, projéteis e mobs/NPCs **sem** LPC. O jogo procura o PNG pelo
**id**; não precisa editar JSON nem cena.

1. PNG **32×32 px** com fundo transparente (pixel art).
2. Salve com o nome **exatamente igual ao id**:

   | Para… | Salve em |
   |---|---|
   | mob sem LPC | `assets/sprites/mobs/<mob_id>.png` (olhando para a esquerda) |
   | ícone de item | `assets/sprites/items/<item_id>.png` |
   | retrato de classe | `assets/sprites/player/<class_id>.png` |
   | NPC sem LPC | `assets/sprites/npcs/<npc_id>.png` |
   | projétil | `assets/sprites/fx/<spell_id ou fx>.png` (apontando para a direita) |
   | ícone de magia | `assets/sprites/spells/<spell_id>.png` |

3. Volte ao editor (importa sozinho e cria o `.png.import`, que **vai para o
   git**) ou rode o import headless.
4. **Licença**: só arte sua ou com licença livre aprovada (CC0, CC-BY,
   CC-BY-SA/GPL com créditos). Registre a origem em `assets/CREDITS.md`.
   Não use sprites do Tibia nem de outros jogos comerciais.

> Os sprites DCSS foram gerados por `tools/build_assets.py` (e os ícones v3
> por `tools/build_item_icons_v3.py`). Rodar esses scripts de novo
> **sobrescreve** os PNGs que eles geram.

## Novo mapa ou dungeon

Exemplo: uma dungeon `mine` (Mina). Todo mapa é uma cena
`scenes/world/world_<map_id>.tscn` com `game_map.gd` na raiz.

1. **Tiles** — duas opções:
   - **Gerar** (recomendado para dungeon): em `tools/build_dungeons.gd`,
     copie a entrada `crypt` de `DUNGEONS` com a chave `mine`: `scene`
     (`res://scenes/world/mine_tiles.tscn`), `root_name` (`MineTiles`),
     `size` (células), `seed`, `room_shape` (`rect` ou `ellipse`), `floor`
     e `wall` (`[[tiles], [pesos]]`), `torch_chance`, `corner_decor`,
     `rooms` (`[canto_min, canto_max]` em células; a 1ª é a entrada e a
     última a do chefe) e `corridors` (polilinhas, 3 tiles de largura).
     Rode:
     ```powershell
     & $godot --headless --path . --script res://tools/build_dungeons.gd -- mine
     ```
     O gerador põe o `Ground` no grupo **`minimap_ground`** sozinho.
   - **Pintar à mão**: crie uma cena com um `Node2D` e duas `TileMapLayer`
     (`Ground` e `Objects`) usando `assets/tiles/world_tileset.tres`.
     Selecione `Ground` → aba **Node → Groups** → adicione
     `minimap_ground` (sem isso o minimapa fica vazio e a câmera sem limite).
2. **Cena do mapa**: *Scene → New Scene* → `Node2D` chamado `WorldMine`.
   - Inspector → Script: `res://scripts/world/game_map.gd`. Preencha
     `Map Id` = `mine`, `Display Name` = `Mina`, `Is Dungeon` = ligado
     (morrer lá leva à cidade).
   - Instancie `mine_tiles.tscn` como filho.
   - **Spawn points**: `Marker2D` filhos, cada um no grupo **`spawn_point`**
     (Node → Groups). O nome do nó é o id: crie pelo menos `PlayerSpawn`
     (perto da entrada). Centro de uma célula em px = `célula × 32 + 16`.
   - **Saída**: um `Area2D` com o script `res://scripts/world/map_exit.gd`
     (não precisa de CollisionShape — ele cria). `Target Map` = `town`,
     `Target Spawn` = `FromMine`, `Prompt` = `E para sair`,
     `Stairs Style` = `up`. O grupo `map_exit` é adicionado pelo script.
   - Spawners (seção [Spawner](#colocar-o-mob-no-mapa-spawner)), chefe e
     baú.
   - Salve como `scenes/world/world_mine.tscn`.
3. **Registre o mapa** (pequena mudança de código):
   - `scripts/world/world_manager.gd` → `MAPS`:
     `"mine": "res://scenes/world/world_mine.tscn",`
   - `tools/check_tile_collisions.gd` → `WORLDS`: acrescente o caminho.
4. **Entrada na cidade** (`world_town.tscn`):
   - um `Marker2D` `FromMine` (grupo `spawn_point`) ao lado da entrada;
   - um `Area2D` com `map_exit.gd`: `Target Map` = `mine`,
     `Target Spawn` = `PlayerSpawn`, `Prompt` = `E para descer à Mina`,
     `Stairs Style` = `down`. Fora dos muros (e fora da `SafeZone`).
5. Rode o checador de colisões e teste: F5 → vá até a escada → `E`.
6. Quests lá dentro: use `"marker_map": "mine"`.

## Baú de recompensa

1. Em `data/chests.json`:
   ```json
   "mine_reward": {
     "name": "Baú da Mina",
     "gold": 300,
     "items": [{ "item_id": "health_potion", "count": 3 }],
     "by_class": {
       "knight": [{ "item_id": "steel_sword", "count": 1 }],
       "mage": [{ "item_id": "arcane_staff", "count": 1 }],
       "paladin": [{ "item_id": "elven_bow", "count": 1 }]
     }
   }
   ```
   Todos recebem `gold` + `items`; `by_class` acrescenta itens só para a
   classe do jogador.
2. No mapa, instancie `scenes/world/chest.tscn` e preencha `Chest Id` =
   `mine_reward`. Salve.
3. Abre **uma vez por save** (`opened_chests`). Para testar de novo, apague
   o save.

## Editar o mapa de tiles no editor

Cada mapa tem uma cena de tiles com 2 camadas (`TileMapLayer`):
`town_tiles.tscn`, `crypt_tiles.tscn`, `cave_tiles.tscn`.

- **`Ground`** — chão (grama, terra, pedra, piso de dungeon), água, muralha
  e paredes;
- **`Objects`** — por cima do chão (árvores, arbustos, fonte, estátuas,
  caixas, tochas, lápides).

A colisão já vem do TileSet: paredes, muralha, água funda, árvores, fonte,
estátuas, caixas, tocos e baús bloqueiam; grama, chão, água rasa, arbustos,
porta aberta e tocha não.

> ⚠️ **Não rode os geradores depois de editar à mão.**
> `tools/build_town_tiles.gd` sobrescreve `town_tiles.tscn` (e o TileSet,
> se passar `-- --tileset`); `tools/build_dungeons.gd` sobrescreve
> `crypt_tiles.tscn`/`cave_tiles.tscn`. Depois da primeira edição manual, a
> cena é a fonte da verdade. Faça um commit antes de editar.

Passo a passo:

1. No **FileSystem**, dê duplo clique na cena de tiles.
2. No painel **Scene**, clique em `Ground` ou `Objects`.
3. No rodapé abre o painel **TileMap**; na aba **Tiles** clique no tile.
4. Ferramentas: **Paint** (`D`), **Line** (`L`), **Rect** (`R`),
   **Bucket** (`B`), **Picker** (`P`), **Eraser** (`E` ou botão direito).
5. Roda do mouse = zoom; botão do meio (ou espaço + arrastar) = mover a vista.
6. Regras práticas:
   - Chão sempre em `Ground`; objetos em `Objects`.
   - Não feche a muralha sem saída e não pinte tile sólido em cima de NPC,
     spawner, baú, escada ou spawn point.
   - Os portões da cidade são ao norte, sul e leste; a `SafeZone` cobre o
     interior dos muros (`size` 1280×704 em `world_town.tscn`). Se mudar a
     muralha, ajuste o `size` dela.
7. **Ctrl+S**.
8. Para ver NPCs/spawners junto, abra `world_<mapa>.tscn` e mova os nós
   **nessa** cena, não na de tiles.
9. Rode o checador e o jogo. Para ver colisões no jogo: **Debug → Visible
   Collision Shapes** antes do F5.

## Adicionar uma ação de input (teclado + gamepad)

1. *Project → Project Settings → Input Map*.
2. Digite o nome (ex.: `dodge`) e clique em **Add**.
3. Clique no **+** da ação e aperte a tecla. Clique no **+** de novo e
   aperte o botão no controle (ou escolha em *Joypad Buttons*/*Joypad
   Axes*). Botões já usados: A, B, X, Y, LB, RB, Back, Start, L3, RT;
   **livres**: LT, R3 e o botão Guide.
4. No script: `Input.is_action_pressed("dodge")` (polling) ou
   `event.is_action_pressed("dodge")` em `_unhandled_input`.
5. Se a ação abrir um painel, trate `ui_cancel` para fechar e chame
   `get_viewport().set_input_as_handled()` — senão o mesmo botão também
   chega no player.
6. Painéis novos: dê foco ao primeiro botão com
   `UIFocus.focus_first(painel)` para o controle conseguir navegar.
7. Atualize as tabelas de controles do README e do `docs/architecture.md`.

> Ao salvar o Input Map, o Godot reescreve o `project.godot` inteiro.
> Confira o `git diff` antes de commitar.

Para um **6º slot de magia**: crie `cast_6` (tecla `6` + um botão livre),
aumente `SpellCaster.MAX_SLOTS` (`scripts/combat/spell_caster.gd`) para 6 e
acrescente o nome do botão em `PAD_BUTTONS` (`scenes/ui/spell_bar.gd`).

## Adicionar um sistema com estado salvável

1. No script do componente:
   ```gdscript
   func serialize() -> Dictionary:
       return { ... }  # só valores JSON (números, strings, arrays, dicts)

   func deserialize(data: Dictionary) -> void:
       # aplique data e re-emita signals pra UI atualizar
   ```
2. Filho do Player → chame em `Player.serialize()`/`deserialize()`
   (`scenes/player/player.gd`), como `equipment`, `spells` e `perks`.
   Global → agregue em `SaveSystem.save_game()`/`load_game()`, como o
   `world` do WorldManager. Atenção à **ordem** do load (ver
   `docs/architecture.md` → Save / Load).
3. Trate a chave ausente (`data.get("x", padrão)`) para saves antigos
   continuarem carregando. Só aumente `SAVE_VERSION` se quebrar compatibilidade.

## Rodar as validações headless

"Headless" = rodar o Godot sem abrir janela, só no terminal. Use o
executável **`_console.exe`** (ele mostra as mensagens no terminal).

No **PowerShell**, na pasta do projeto (onde está o `project.godot`):

```powershell
# Caminho do Godot (ajuste se estiver em outro lugar)
$godot = "C:\Users\eduar\Downloads\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe"

# 1) Importar assets (PNGs novos, primeira vez após clonar, depois de trocar sprites/LPC)
& $godot --headless --path . --import

# 2) Algo em cima de tile sólido ou spawner dentro da cidade? (todos os mapas; 0 = ok, 1 = problema)
& $godot --headless --path . --script res://tools/check_tile_collisions.gd
"código de saída: $LASTEXITCODE"

# 3) Smoke test: roda o jogo por ~2 s (120 frames) e fecha.
#    Erros de script (parse) e de JSON aparecem como "ERROR"/"SCRIPT ERROR".
& $godot --headless --path . --quit-after 120

# 4) JSON válido? (não imprime nada se estiver ok; erro aponta o arquivo)
foreach ($f in Get-ChildItem data\*.json) { try { Get-Content $f.FullName -Raw -Encoding UTF8 | ConvertFrom-Json | Out-Null } catch { "ERRO em $($f.Name): $($_.Exception.Message)" } }
```

Saída do passo 2 quando está tudo certo: uma linha por mapa
(`[res://scenes/world/world_town.tscn] N pontos checados (M spawners), 0
problema(s).`) e no fim `TOTAL: 0 problema(s) em 3 mapa(s).` Cada problema
aparece como `[<mapa>] PROBLEMA: <Nó> em (x, y) encosta no tile '<tile>'`
(ou "dentro de uma casa", "fora da área pintada", "spawner … dentro da zona
segura") — mova o nó na cena `world_<mapa>.tscn`.

Observações:
- O passo 1 pode marcar vários `*.png.import` como modificados no
  `git status` só por fim de linha (CRLF/LF). Se `git diff` não mostrar
  mudança real, descarte com `git checkout -- assets`.
- **Não abra `.md` na aba Script do Godot.** O editor troca os espaços por
  tabs ao salvar (opção *Editor de Texto > Comportamento > Arquivos >
  Convert Indent on Save*) e quebra a indentação do `README.md`. Feche o
  arquivo na aba Script ou desligue essa opção. O `--import` headless não
  causa isso. Antes de commitar, rode `git diff` e descarte o que você não
  mudou de propósito (`git checkout -- README.md`).
- Regenerar mapas do zero (perde edições manuais):
  `& $godot --headless --path . --script res://tools/build_town_tiles.gd`
  (cidade) e `... --script res://tools/build_dungeons.gd` (dungeons; passe
  `-- crypt` ou `-- cave` para gerar só uma).
- Regenerar arte: DCSS → `assets/CREDITS.md` (`python tools/build_assets.py
  "<pasta do pack>"`); LPC → [Adicionar uma parte nova](#adicionar-uma-parte-nova-com-licença-e-créditos).
