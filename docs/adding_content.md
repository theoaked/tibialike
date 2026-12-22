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
- **Tudo que você coloca num mapa** (NPC, spawner, baú, escada, erva no
  chão, spawn point) vai no **centro de um tile**: `célula × 32 + 16`
  (ver [Posicionar no centro do tile](#posicionar-no-centro-do-tile-npc-spawner-baú)).
- **Testes headless mexem no save** se você não isolar o `APPDATA` — ver
  [Validações](#rodar-as-validações-headless).

Sumário:
[Item comum](#item-comum-ou-poção) ·
[Item equipável](#item-equipável) ·
[Descrição e raridade](#descrição-e-raridade-tier-de-item) ·
[Magia](#magia-nova) ·
[Efeito visual](#efeito-visual-novo-vfx) ·
[Talento (perk)](#talento-perk) ·
[Mob](#mob-novo) ·
[Chefe](#chefe-boss) ·
[Spawner](#colocar-o-mob-no-mapa-spawner) ·
[Centro do tile](#posicionar-no-centro-do-tile-npc-spawner-baú) ·
[Aparência LPC](#aparência-lpc-paper-doll) ·
[Escala](#ajustar-a-escala-de-um-mob-ou-personagem) ·
[NPC com loja](#npc-com-loja) ·
[Quests](#quests) ·
[Condições de diálogo](#condições-e-ações-de-diálogo) ·
[Classe](#ajustar-ou-criar-classe) ·
[Sprite estático](#adicionar-um-sprite-estático) ·
[Mapa/dungeon novo](#novo-mapa-ou-dungeon) ·
[Baú](#baú-de-recompensa) ·
[Mapa de tiles](#editar-o-mapa-de-tiles-no-editor) ·
[Tema da UI](#mudar-o-tema-da-ui-cores-bordas-fonte) ·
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
6. Teste: F5 → compre/pegue → `I` → passe o mouse (ou o foco) no item: o
   painel de detalhes mostra os stats e a comparação "▲/▼" com o que está
   equipado → clique no item → ele vai para o slot, o resumo "Ataque ·
   Distância · Defesa · Poder mágico" muda e o personagem troca de visual.

> Os bônus são lidos do JSON na hora; mudar o `attack` de um item já vale
> para quem está com ele equipado (inclusive em saves antigos).

## Descrição e raridade (tier) de item

O texto do tooltip e do painel de detalhes é montado por
`ItemDB.describe` (stats, classes, preço, uso) — você **não** escreve os
números. O que vem do `items.json`:

```json
"steel_sword": {
  "name": "Espada de Aço",
  "description": "Lâmina equilibrada da forja da cidade. Melhor que a de ferro, sem chegar ao machado.",
  "lore": "Dizem que o ferreiro a temperou no rio.",
  "tier": "rare",
  ...
}
```

- `description`: uma ou duas frases **úteis para decidir** (de onde vem,
  para quem serve, com o que comparar). Aparece em itálico no fim.
- `lore` (opcional): frase de sabor, aparece entre aspas depois da
  descrição.
- `tier` (opcional): `common`, `uncommon`, `rare`, `epic` ou `quest`. Muda
  a **cor do nome** (marrom-escuro, verde, azul, roxo, dourado) e o texto
  "· Raro". **Sem o campo**, a raridade sai do `value`: ≤ 50 comum, ≤ 200
  incomum, ≤ 500 raro, acima disso épico; `"type": "quest"` = missão. Hoje
  nenhum item usa `tier` — todos estão no automático. Use o campo só para
  forçar (ex.: item barato mas especial).
- Cores e nomes ficam em `TIERS` (`scripts/globals/item_db.gd`). Para uma
  raridade nova (ex.: `legendary`), acrescente lá `"legendary":
  ["Lendário", "#b8860b"]` e use no JSON. As cores precisam ser legíveis
  no pergaminho (escuras).
- A comparação (▲ verde / ▼ vermelho) é automática para todo item com
  `equip`: compara com o item equipado **no mesmo slot**.

Teste: F5 → `I` (ou uma loja) → passe o mouse/foco no item.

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
   `radius` px (o raio é em px, **não** em tiles: 32 px = 1 tile) e mostra
   o efeito `vfx.area` (sem ele, um anel simples). `slow` é opcional.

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
   - `vfx` (opcional, mas recomendado): efeitos visuais por fase, ids de
     `data/vfx.json` — ex.: `"vfx": {"cast": "fire_cast", "trail":
     "fire_trail", "impact": "fire_explosion"}`. Ver [Efeito visual
     novo](#efeito-visual-novo-vfx). Sem `vfx`, a magia funciona igual,
     só com o anel/sprite simples.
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

## Efeito visual novo (VFX)

Os efeitos ficam em `data/vfx.json` (biblioteca) e as magias apontam para
eles pelo campo `vfx` do `data/spells.json`. É só visual: errar aqui
nunca muda dano nem quebra o jogo (id inexistente = nada aparece).

### 1. Reaproveitar um efeito que já existe

O jeito mais rápido. Na magia, preencha as fases que fazem sentido:

| Fase | Para qual `type` | Quando aparece |
|---|---|---|
| `cast` | todas | no conjurador, ao lançar |
| `trail` | `projectile` | rastro que segue o projétil |
| `impact` | `projectile` | onde o projétil acerta (ou bate na parede) |
| `area` | `area` | no centro da área (recebe o `radius` da magia) |
| `self` | `self_heal` | no conjurador, depois da cura |
| `aura` | `buff` | presa ao conjurador **enquanto o buff durar** |
| `status` | com `slow` | presa em cada alvo lento, pela duração do `slow` |

```json
"poison_dart": {
  ...
  "vfx": {"cast": "bow_cast", "trail": "arrow_trail", "impact": "arrow_impact"}
}
```

Ids prontos (veja `data/vfx.json`): conjuração `arcane_cast`, `fire_cast`,
`ice_cast`, `holy_cast`, `heal_cast`, `great_heal_cast`, `bow_cast`,
`battle_cry_cast`, `iron_skin_cast`; rastros `arcane_trail`, `fire_trail`,
`ice_trail`, `holy_trail`, `arrow_trail`, `dark_trail`; impactos
`arcane_impact`, `fire_explosion`, `fire_explosion_small`, `ice_shatter`,
`holy_impact`, `arrow_impact`, `dark_impact`; áreas `whirlwind`,
`frost_nova`, `ground_slam`, `meteor`, `arrow_rain`; cura `heal_glow`,
`great_heal_glow`; auras `battle_cry_aura`, `iron_skin_aura`,
`arcane_shield_aura`, `blessing_aura`; status `frost_slow`, `daze`.

### 2. Criar um efeito novo

Exemplo: um impacto venenoso verde. Em `data/vfx.json` → `effects`,
copie um parecido (ex.: `arcane_impact`) e mude o nome e as cores:

```json
"poison_impact": {
  "parts": [
    {"kind": "flash", "size": 26, "color": [0.4, 1.0, 0.3, 0.6], "time": 0.2},
    {"kind": "particles", "texture": "smoke", "amount": 10, "life": 0.5,
     "speed": [10, 30], "scale": [0.3, 0.5], "color": [0.3, 0.8, 0.2, 0.8]},
    {"kind": "ring", "radius": 12, "from": 0.2, "color": [0.4, 1.0, 0.3, 0.8], "width": 2, "time": 0.3}
  ]
}
```

- **`parts`**: lista de pedaços; cada um tem `kind` e, opcional, `delay`
  (s) para começar depois. O efeito some sozinho quando o último termina.
- **Kinds mais usados**: `flash` (brilho: `size`, `color`, `time`),
  `particles` (partículas — chaves no comentário de `VFX.make_particles`
  em `scripts/vfx/vfx.gd`: `texture`, `amount` até 64, `life`, `speed`
  `[min,max]`, `spread` em graus, `direction` (`"up"`, `"down"`,
  `"param"` = direção da mira, ou `[x,y]`), `gravity`, `scale`, `color`,
  `color_end`, `additive`, `emission` `point/circle/ring/rect`…), `ring`
  (anel que cresce: `radius` ou `radius_mult` × raio da magia, `from`,
  `width`, `fill`, `ellipse`), `sigil` (círculo mágico girando), `shake`
  (`strength` em px, `time`) e `spawn` (`id` de outro efeito, `offset`).
  Os demais (`cracks`, `swirl`, `crystals`, `pillar`, `shadow`, `faller`)
  estão descritos no `_doc` do topo do arquivo.
- **`layer`**: `"top"` (padrão, por cima dos personagens) ou `"ground"`
  (no chão, por baixo deles — use para círculos e marcas). Um efeito
  "top" pode puxar uma parte "ground" com `{"kind": "spawn", "id": ...}`.
- **Efeito de área** escala com a magia usando `radius_mult` (ex.:
  `"radius_mult": 1.0` = exatamente o `radius` da magia).
- **Texturas**: `soft`, `glow`, `ring`, `spark`, `star`, `plus`, `shard`,
  `smoke`, `rock` (`assets/vfx/`, brancas — a cor vem do `color`) ou um
  caminho `res://...png`.
- **Cores** `[r, g, b, a]` de 0 a 1. `"additive": true` deixa brilhante
  (bom para fogo/magia; ruim para fumaça).
- **Aura/status** (preso ao personagem): `"type": "aura"` (ou
  `"status"`) com `color` e blocos opcionais `ring`, `bubble`, `halo`,
  `orbit`, `particles` e `tint` (cor que tinge o personagem). Copie
  `blessing_aura` ou `frost_slow` como base.
- **Rastro**: `"type": "trail"` com as chaves de partículas direto no
  efeito + `glow` opcional (`arcane_trail` de base).
- Depois ligue na magia: `"vfx": {"impact": "poison_impact"}`.
- **Projétil de mob** (sem magia): em `vfx.json` → `projectiles`, use a
  chave do `ranged.fx` do mob: `"poison_spit": {"trail": "...",
  "impact": "poison_impact"}`.

### 3. Testar

1. Valide o JSON ([Validações](#rodar-as-validações-headless), passo 4).
2. F5, lance a magia. Erros de digitação no **id** não dão erro nenhum —
   o efeito simplesmente não aparece; confira o nome nos dois arquivos.
3. Ajuste fino: mude números, salve o `.json` e rode F5 de novo (o JSON
   é lido ao iniciar).

> Limites: no máximo 140 efeitos e 40 números ao mesmo tempo; acima
> disso, efeitos novos são ignorados. Efeitos pesados (muitas partículas
> × muitos alvos) podem bater nesse teto em lutas grandes.
>
> Textura de partícula nova: desenhe em `tools/build_vfx_textures.py`
> (ou salve um PNG branco com alfa em `assets/vfx/`), rode
> `python tools/build_vfx_textures.py`, importe no Godot e registre em
> `assets/CREDITS.md`.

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
   - `max_hp`, `move_speed` (px/s; ÷ 32 = tiles por segundo — 64 = 2
     tiles/s; o player anda 140), `aggro_range` (px; distância em que
     começa a perseguir), `attack_range`, `attack_damage`,
     `attack_cooldown` (s), `xp_reward`.
   - **Grade (v4)**: mob corpo a corpo ataca quando está num dos **8
     tiles vizinhos** do player — o `attack_range` dele **não é usado**
     (pode deixar ~28 por compatibilidade). Só os mobs `ranged` usam o
     `attack_range` (distância de tiro, em px).
   - `defense` (opcional): reduz o dano que o mob recebe (2 de defesa = −1).
   - `visual.body_color` `[r,g,b,a]`: cor do retângulo quando não há arte.
   - `visual.body_size` `[largura, altura]`: tamanho da colisão (limitada a
     26 px para caber no tile; só serve para projéteis e áreas — o
     movimento é pela grade). Sem LPC, também define a **escala do sprite**
     estático: maior lado ÷ 28, entre 0,7× e 1,4× (ver
     [Escala](#ajustar-a-escala-de-um-mob-ou-personagem)).
3. **Loot** (vai para o **corpo**): cada entrada tem `item_id` e `count`.
   Opcionais:
   - `chance`: de 0.0 a 1.0 (0.05 = 5%). Sem o campo = sempre cai.
   - `only_during_quest: "<quest_id>"`: só cai enquanto a quest está ativa.
4. **Mob que ataca à distância**: acrescente o bloco `ranged` e aumente
   `attack_range` (é a distância de onde ele atira, se tiver **linha de
   visão**; se o player chegar a menos de 4 tiles, ele recua):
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
   das magias, ex.: `fire_bolt`, usado pelo Xamã Orc). O rastro e o
   impacto desse projétil vêm de `data/vfx.json` → `projectiles.<fx>` (ver
   [Efeito visual](#efeito-visual-novo-vfx)); `fx` sem entrada lá = sem
   rastro.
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
     px, cria `count` lacaios (`mob_id`) em **tiles livres** em volta (até 2
     tiles de distância; sem tile livre, invoca menos), com no máximo
     `max_alive` vivos ao mesmo tempo.
   - Efeitos visuais automáticos: aura vermelha na fúria (`boss_enrage`),
     portal no chão na invocação (`boss_summon`) e explosão na morte
     (`boss_death`) — qualquer mob com bloco `boss` ganha.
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
6. Posicione **no centro de um tile** (ver a próxima seção). **Na
   cidade, só fora dos muros** — nas clareiras da floresta. Dentro da
   `SafeZone` o mob nunca fica (e o checador acusa erro). Evite paredes,
   água funda e árvores.
7. **Ctrl+S** para salvar a cena.
8. Rode `check_tile_collisions` ([Validações](#rodar-as-validações-headless)).

## Posicionar no centro do tile (NPC, spawner, baú)

Desde a v4 tudo anda numa grade de **32 px**. Cada coisa fixa no mapa
precisa ficar no **centro** de um tile, e só uma por tile.

**Fórmula**: centro (px) = `célula × 32 + 16`, em X e em Y.

| Célula | Centro (px) |
|---|---|
| 0 | 16 |
| 1 | 48 |
| 10 | 336 |
| −1 | −16 |
| −5 | −144 |

Para achar a célula de uma posição: `floor(px ÷ 32)`. Ex.: um NPC em
`(330, −150)` está na célula `(10, −5)` → centro `(336, −144)`.

**No editor** (jeito fácil): com a cena `world_<mapa>.tscn` aberta, ligue
o **snap** na barra de cima da viewport 2D (ícone de ímã *Use Grid Snap*,
ou `Shift+G`). Em *Configure Snap…* ponha **Grid Offset = 16, 16** e
**Grid Step = 32, 32**. Arrastando, o nó cai sempre num centro de tile.
Ou digite a posição no Inspector (*Transform → Position*).

O que acontece se errar:

- **NPC** e **spawner** se centralizam sozinhos ao rodar (`Grid.snap`),
  mas podem cair num tile diferente do que você imaginou (ex.: em cima de
  outro NPC).
- **Baú**, **escada** (`MapExit`), **erva no chão** e **spawn points**
  **não** se ajustam — ficam tortos na grade.
- Em qualquer caso o **checador acusa**: rode
  `check_tile_collisions` ([Validações](#rodar-as-validações-headless)).
  Ele imprime, por exemplo:
  ```
  [res://scenes/world/world_town.tscn] PROBLEMA: Fisher em (330.0, -150.0) fora do centro do tile (sugestão: (336.0, -144.0))
  [res://scenes/world/world_town.tscn] PROBLEMA: Fisher e Guard no mesmo tile (10, -5)
  ```
  A sugestão já é o centro **andável** mais próximo (sem parede, sem
  casa). Copie para o Inspector e salve.

NPCs e baús são corpos sólidos: o tile deles fica **bloqueado** para
andar. Deixe pelo menos um tile livre na frente (o player interage nos 8
tiles em volta).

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
  da parte para esse corpo). `scale`: tamanho **relativo** — multiplica a
  escala base de todos os personagens (0,7; ver
  [Escala](#ajustar-a-escala-de-um-mob-ou-personagem)). Goblin 0,85,
  orc 1,1, troll 1,3, chefes 1,35–1,4.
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

## Personagem gerado no PixelLab (spritesheet pronta)

Desde 2026-12-22 o **cavaleiro** usa arte própria gerada no
[PixelLab](https://pixellab.ai) (32 px, estilo medieval sombrio), no lugar
das camadas LPC. Em vez do paper doll, é **uma spritesheet só**, desenhada
em escala 1:1 (sem a redução de 0,7 que distorce os pixels do LPC) e
**sem camadas de equipamento** por cima.

1. No PixelLab, crie o personagem (32 px, vista "low top-down") e as
   animações com estes nomes: `walk`, `slash`, `cast`, `death`. Basta gerar
   sul, norte e leste: o oeste é o espelho do leste. `death` pode ter só o
   sul (vale para todas as direções).
2. Baixe o ZIP do personagem (no site: "Download"; ou
   `https://api.pixellab.ai/mcp/characters/<id>/download`).
3. Gere a sheet:
   ```
   python tools/build_pixellab.py personagem.zip pl_<nome>
   ```
   Isso cria `assets/chars/pl_<nome>.png` e atualiza
   `assets/chars/sheets.json` (mesmo formato do `parts.json` do LPC, mais o
   campo `foot`, que alinha o pé no tile).
4. No `data/appearance.json`, aponte a entrada para a sheet com
   `"native": true`:
   ```json
   "knight": {"body": "male", "native": true, "layers": ["pl_knight"]}
   ```
   Funciona igual em `classes`, `npcs` e `mobs`.
5. Abra o projeto no Godot (para importar o PNG) e teste com F5.

Ressalva: com `native`, os itens equipados **não aparecem** no boneco
(continuam funcionando nos stats). Itens visíveis voltam quando houver
camadas de equipamento do PixelLab (ferramenta `character_equipment`, que
exige plano pago).

## Ajustar a escala de um mob ou personagem

Desde a v4 os personagens cabem em **~1 tile** (32 px). Três botões, do
mais específico ao mais geral — todos em JSON:

1. **Um mob/NPC/classe com LPC**: `data/appearance.json` → a entrada dele
   → `"scale"`. É **relativo**: escala final = `0,7 × scale`.
   ```json
   "troll": {"body": "muscular", "scale": 1.3, "layers": [...]}
   ```
   - 1,0 = tamanho padrão (~1 tile); 1,3 ≈ troll; 1,4 = chefes.
   - **Não passe de ~1,5 tile** (`scale` ≈ 1,45): o corpo invade os tiles
     vizinhos, a placa de nome fica longe e o golpe parece "errar".
   - O corpo no chão (loot) usa a mesma escala sozinho.
2. **Um mob sem LPC** (sprite DCSS: rato, morcego, slime, aranha, lobo):
   `data/mobs.json` → `visual.body_size`. Escala do sprite = maior lado
   ÷ 28, limitada entre 0,7 e 1,4. Ex.: `[22, 28]` → 28 ÷ 28 = 1,0.
   (O `body_size` também é a colisão, limitada a 26 px.)
3. **Todos de uma vez**: `data/appearance.json` → `defaults.scale`:
   ```json
   "defaults": {"scale": {"lpc": 0.7, "static_div": 28.0}}
   ```
   `lpc` = escala base de todo personagem LPC (player, NPCs, mobs
   humanoides). `static_div` = divisor dos sprites DCSS (maior = menores).

Teste: F5 e compare o personagem com um tile do chão (a grama/pedra do
mapa tem exatamente 1 tile). O pé fica perto da borda de baixo do tile.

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
   - Posicione num lugar livre **dentro dos muros**, **no centro de um
     tile** (`célula × 32 + 16` — ver [Centro do
     tile](#posicionar-no-centro-do-tile-npc-spawner-baú)), e salve
     (Ctrl+S). O NPC bloqueia o tile dele: deixe espaço para o player
     chegar ao lado.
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
2. No mapa, instancie `scenes/world/chest.tscn`, preencha `Chest Id` =
   `mine_reward` e posicione **no centro de um tile** (o baú não se ajusta
   sozinho — ver [Centro do tile](#posicionar-no-centro-do-tile-npc-spawner-baú)).
   Salve e rode o checador.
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
   - **Por onde se anda** (v4) sai destes tiles: tile com colisão (em
     qualquer camada) ou sem chão em `Ground` = bloqueado para player e
     mobs. Uma passagem precisa ter **1 tile inteiro** livre; na
     diagonal, os dois tiles do lado também precisam estar livres (não dá
     para passar "espremido" entre duas quinas).
7. **Ctrl+S**.
8. Para ver NPCs/spawners junto, abra `world_<mapa>.tscn` e mova os nós
   **nessa** cena, não na de tiles.
9. Rode o checador e o jogo. Para ver colisões no jogo: **Debug → Visible
   Collision Shapes** antes do F5.

## Mudar o tema da UI (cores, bordas, fonte)

O visual dos menus é **gerado por script** em duas etapas:

1. `tools/build_ui_textures.py` (Python + Pillow) **desenha** os PNGs de
   `assets/ui/textures/` (pergaminho, madeira, botões, moldura de foco,
   tooltip, scrollbar, barras).
2. `tools/build_ui_theme.gd` (Godot headless) monta os dois temas a
   partir desses PNGs e das fontes:
   `assets/ui/medieval_theme.tres` (global) e
   `assets/ui/medieval_hud_theme.tres` (HUD).

> ⚠️ **Não edite os `.tres` à mão** (nem pelo painel Theme do editor) se
> pretende rodar o script de novo: o `build_ui_theme.gd` **sobrescreve os
> dois arquivos** e o ajuste manual se perde. Mude as constantes dos
> scripts e regenere.

**O que mudar e onde**

| Quero mudar… | Arquivo | O quê |
|---|---|---|
| Cor do texto, títulos, texto dos botões | `tools/build_ui_theme.gd` | constantes `INK`, `INK_MUTED`, `INK_TITLE`, `INK_HEADER`, `BTN_TEXT*`, `LIGHT_TEXT`, `GOLD` |
| Tamanho da letra | `tools/build_ui_theme.gd` | `BODY_SIZE` (Jersey 10: **use múltiplos de 10**, senão borra) e `TITLE_SIZE` |
| Fonte | `assets/ui/fonts/` + `tools/build_ui_theme.gd` | troque `FONT_BODY`/`FONT_TITLE`. Só fontes livres (OFL/CC0) — copie o arquivo de licença junto e registre em `assets/CREDITS.md` |
| Cor do pergaminho/madeira/dourado das bordas | `tools/build_ui_textures.py` | paleta no topo (`WOOD*`, `GOLD*`, `PARCH*`, `OUTLINE`) |
| Espessura da borda / desenho do painel | `tools/build_ui_textures.py` (`parchment_panel(border=...)`, `button(...)`…) **e** `tools/build_ui_theme.gd` (`_sbt(arquivo, margem, ...)`) | a margem 9-slice no `.gd` (px, já ampliados 2×) **tem que bater** com a borda desenhada no `.py` |
| Respiro interno dos painéis | `tools/build_ui_theme.gd` | o `Vector4(esq, cima, dir, baixo)` do `_sbt` |
| Nova variação (ex.: `DangerLabel`) | `tools/build_ui_theme.gd` → `_build_main` | `t.set_type_variation("DangerLabel", "Label")` + `t.set_color("font_color", "DangerLabel", Color(...))`; no nó: Inspector → *Theme Type Variation* = `DangerLabel` |

**Regenerar** (PowerShell, na pasta do projeto, com o `$godot` e o
`APPDATA` isolado da seção [Validações](#rodar-as-validações-headless)):

```powershell
python tools/build_ui_textures.py
& $godot --headless --path . --import
& $godot --headless --path . --script res://tools/build_ui_theme.gd
```

A última linha deve imprimir `build_ui_theme: ... -> OK | ... -> OK`.
Depois abra o jogo (F5) e confira inventário, loja, diálogo e HUD.

- Precisa do Pillow (`pip install pillow`). As texturas são
  determinísticas (semente fixa): rodar de novo sem mudar nada gera os
  mesmos PNGs.
- O `--import` vem **antes** do `build_ui_theme.gd` porque o tema carrega
  os PNGs importados. Na primeira importação depois de clonar podem
  aparecer erros do tema (texturas ainda não importadas): rode o
  `--import` de novo e eles somem.
- Ajuste só para testar? Pode mexer no `.tres` pelo editor, ver o
  resultado e depois **passar o valor para o script**.
- Para um Control específico sem mexer no tema: Inspector → *Theme
  Overrides*. Prefira variação de tipo se for reaproveitar.

## Adicionar uma ação de input (teclado + gamepad)

1. *Project → Project Settings → Input Map*.
2. Digite o nome (ex.: `dodge`) e clique em **Add**.
3. Clique no **+** da ação e aperte a tecla. Clique no **+** de novo e
   aperte o botão no controle (ou escolha em *Joypad Buttons*/*Joypad
   Axes*). Botões já usados: A, B, X, Y, LB, RB, LT, RT, Back, Start, L3;
   **livres**: R3 e o botão Guide.
4. No script: `Input.is_action_pressed("dodge")` (polling) ou
   `event.is_action_pressed("dodge")` em `_unhandled_input`.
5. Se a ação abrir um painel, trate `ui_cancel` para fechar e chame
   `get_viewport().set_input_as_handled()` — senão o mesmo botão também
   chega no player.
6. Painéis novos: dê foco ao primeiro botão com
   `UIFocus.focus_first(painel)` para o controle conseguir navegar. Se o
   painel deve pausar o jogo, use `process_mode = ALWAYS`,
   `UIPause.acquire(self)` ao abrir e `UIPause.release(self)` ao fechar
   (e não abra se `UIPause.is_blocked(self)`). Se a lista for reconstruída
   depois de um clique, use `UIFocus.remember`/`restore` para o foco não
   sumir (ver `scenes/ui/shop_panel.gd`).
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

> ⚠️ **Proteja o seu save antes.** O Godot guarda o save em `user://`
> (`%APPDATA%\Godot\app_userdata\TibiaLikeRPG\`), e essa pasta é **a
> mesma** para o jogo no editor, para o jogo headless e para qualquer
> cópia do projeto (inclusive os worktrees dos agentes). Um teste que
> salva, carrega ou apaga o save mexe no **seu** `save_slot_1.json` — na
> rodada v4 um teste de agente moveu esse arquivo (ver o devlog). Por
> isso, **em todo terminal de teste**, aponte o `APPDATA` para uma pasta
> descartável **antes** de rodar o Godot. Vale só para aquele terminal; o
> jogo aberto normalmente continua usando o save de verdade.

No **PowerShell**, na pasta do projeto (onde está o `project.godot`):

```powershell
# Caminho do Godot (ajuste se estiver em outro lugar)
$godot = "C:\Users\eduar\Downloads\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe"

# 0) user:// isolado (só neste terminal): o save de teste vai para cá
$appdataReal = $env:APPDATA   # guarda o original pra voltar depois
$env:APPDATA = "$env:TEMP\tibialike_test_appdata"
New-Item -ItemType Directory -Force $env:APPDATA | Out-Null

# 1) Importar assets (PNGs novos, primeira vez após clonar, depois de trocar sprites/LPC)
#    Na 1ª vez depois de clonar podem sair erros do tema (texturas ainda não
#    importadas): rode de novo — na segunda eles somem.
& $godot --headless --path . --import

# 2) Pontos do mapa: em cima de tile sólido, spawner dentro da cidade,
#    fora do centro do tile ou dois no mesmo tile? (0 = ok, 1 = problema)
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
segura", "fora do centro do tile (sugestão: …)", "<A> e <B> no mesmo
tile") — mova o nó na cena `world_<mapa>.tscn` (ver [Centro do
tile](#posicionar-no-centro-do-tile-npc-spawner-baú)).

Observações:
- O `$env:APPDATA` vale só para aquele terminal, até fechá-lo. Para
  voltar ao normal sem fechar: `$env:APPDATA = $appdataReal`. Nunca rode
  os testes num terminal onde você não isolou o `APPDATA` (confira com
  `$env:APPDATA`).
- Para ver o save de teste:
  `Get-ChildItem "$env:APPDATA\Godot\app_userdata\TibiaLikeRPG"`. Para
  começar do zero, apague essa pasta (é descartável).
- Agentes/scripts automáticos devem **sempre** isolar o `APPDATA` (cada
  um com a sua pasta) **e** usar o save alternativo:
  - Argumento (depois do `--`): `--save-path=<caminho>`. Ex.:
    `& $godot --path . -- --save-path=C:/temp/qa/save.json`, ou numa
    suíte: `& $godot --headless --path . --script res://_tmp/x.gd -- --save-path=C:/temp/qa/`
  - Variável de ambiente: `$env:TIBIA_SAVE_PATH = "C:/temp/qa/"`.
  - Prioridade: argumento → variável → padrão `user://save_slot_1.json`.
    O caminho pode ser um arquivo `.json` ou uma pasta (aí o save fica em
    `save_slot_1.json` dentro dela); caminho relativo é relativo a
    `user://`. Com ele ativo, o jogo imprime
    `SaveSystem: usando save alternativo em …`.
  - Em testes, confira `SaveSystem.is_default_path()` e aborte se for
    `true` (as suítes da QA fazem isso).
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
  "<pasta do pack>"`); LPC → [Adicionar uma parte nova](#adicionar-uma-parte-nova-com-licença-e-créditos);
  partículas de VFX → `python tools/build_vfx_textures.py` + `--import`;
  tema da UI → [Mudar o tema da UI](#mudar-o-tema-da-ui-cores-bordas-fonte).
