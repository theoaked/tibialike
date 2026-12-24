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
[Item lendário](#item-lendário-efeitos--arte-por-código) ·
[Magia](#magia-nova) ·
[Ataque padrão (v8)](#ataque-padrão-novo-v8) ·
[Efeito visual](#efeito-visual-novo-vfx) ·
[Habilidade "ability" (v9)](#habilidade-nova-com-script-type-ability) ·
[Ramo novo (v9)](#ramo-novo-na-árvore) ·
[Arquétipo novo (v9)](#arquétipo-novo) ·
[Fórmulas das skills (v9)](#ajustar-as-fórmulas-das-skills) ·
[Talento (perk)](#talento-perk) ·
[Mob](#mob-novo) ·
[Chefe](#chefe-boss) ·
[Spawner](#colocar-o-mob-no-mapa-spawner) ·
[Região nova](#região-nova-faixa-de-level) ·
[Tier de loot](#tier-de-loot-novo-ou-ajustado) ·
[Level base de mob](#ajustar-o-level-base-de-um-mob) ·
[Centro do tile](#posicionar-no-centro-do-tile-npc-spawner-baú) ·
[Aparência (PixelLab)](#aparência-dos-personagens-pixellab) ·
[Armadura/elmo novo](#receita-a1-armadura-ou-elmo-novo-pixellab) ·
[Arma/escudo novo](#receita-a2-arma-ou-escudo-novo-pixellab_heldpy) ·
[Mob/NPC novo (arte)](#receita-b-mob-ou-npc-novo-pixellab) ·
[Retocar sheet por código](#receita-b2-retocar-uma-sheet-ou-ícone-por-código-fix_sheets_v6py) ·
[Ícone novo](#receita-c-ícone-novo-3232) ·
[Cor nova no criador](#receita-d-cor-nova-no-criador-de-personagem) ·
[Escala](#ajustar-a-escala-de-um-mob-ou-personagem) ·
[NPC com loja](#npc-com-loja) ·
[Quests](#quests) ·
[Condições de diálogo](#condições-e-ações-de-diálogo) ·
[Base e kits (v9)](#ajustar-a-base-do-personagem-e-os-kits-v9) ·
[Sprite estático](#adicionar-um-sprite-estático) ·
[Mundo grande: gerador](#mundo-grande-overworld-v7-parte-2) ·
[Assentamento novo](#novo-assentamento-cidade-vilarejo-porto) ·
[Estrada/rio/lago](#nova-estrada-rio-ou-lago) ·
[Mobs de um bioma](#mudar-os-mobs-de-um-bioma-biome_mobs) ·
[Bioma novo](#novo-bioma) ·
[Cidade inicial](#mudar-a-cidade-inicial-bastião-do-carvalho) ·
[Abrir entrada de dungeon](#abrir-uma-entrada-de-dungeon-parte-4) ·
[Dungeon nova por bioma](#dungeon-nova-por-bioma-gerador-build_dungeons_v7gd-v7-parte-4) ·
[NPC/loja/viagem](#npc-loja-e-rota-de-viagem-v7-parte-5) ·
[Regerar overworld com transições](#regerar-o-overworld-com-as-transições-de-bioma) ·
[Arte dos biomas](#trocar-a-arte-dos-biomas-build_biome_tilespy) ·
[Mapa/dungeon novo](#novo-mapa-ou-dungeon) ·
[Baú](#baú-de-recompensa) ·
[Mapa de tiles](#editar-o-mapa-de-tiles-no-editor) ·
[Arte dos tiles](#trocar-a-arte-dos-tiles-pixellab-build_tiles_v6py) ·
[Pesos de dungeon](#pesos-dos-tiles-de-uma-dungeon) ·
[Tema da UI](#mudar-o-tema-da-ui-cores-bordas-fonte) ·
[Input/gamepad](#adicionar-uma-ação-de-input-teclado--gamepad) ·
[Aba nova no menu (v8)](#adicionar-uma-aba-nova-ao-menu-de-personagem-v8) ·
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
     "equip": { "slot": "weapon", "weapon_type": "sword", "skill": "blades", "attack": 10 }
   }
   ```
2. Campos de `equip`:
   - `slot` (obrigatório): `weapon`, `armor`, `helmet`, `shield` (na tela,
     `shield` é a **mão oposta**: escudo, foco mágico ou faca do dual wield)
     ou, desde a v12, `legs` (calças), `boots` (botas), `gloves` (luvas),
     `shoulders` (ombros) ou `belt` (cinto). Use o mesmo id no `type` do
     item (`"type": "boots"`) — é o que aparece no tooltip ("Botas") e na
     ordenação por tipo. Os slots v12 escalam com Defesa.
   - `weapon_type` (v11, armas e mão oposta): id de `data/weapon_types.json`
     — `dagger`, `katana`, `sword`, `wand`, `spear`, `axe`, `longsword`,
     `staff`, `greataxe`, `warhammer`, `bow`, `shield`, `heavy_shield` ou
     `focus`. Decide mãos, velocidade e dano por golpe, crítico, alcance,
     atordoar e peso (ver [Tipo de arma novo](#tipo-de-arma-novo-v11)).
     Sem o campo o tipo é deduzido (arco, cajado, espada ou escudo), mas a
     checagem `check_weapons_v11.gd` exige o campo em todo item novo.
   - `skill`: skill que escala o item (sem o campo, a `skill` do tipo).
   - `grants_spells` (v11, focos): lista de ids de magia (`data/spells.json`
     / `data/spells/*.json`) que o item **ensina enquanto equipado** — entram
     nas magias conhecidas, vão para os slots livres da barra ao equipar e
     saem dela ao desequipar.
   - `move_speed_pct` (v11, opcional): peso próprio do item, somado ao do
     tipo (ex.: `-0.03` = anda 3% mais devagar).
   - `attack`: soma no dano corpo a corpo (e nas magias da trilha `melee`).
   - `"ranged": true`: o `attack` passa a contar **só** para a trilha
     `ranged` (Disparo, Tiro Triplo, Flecha Sagrada, Chuva de Flechas) — use em arcos.
   - `defense`: cada 2 pontos reduzem 1 de dano recebido (mínimo 1).
   - `magic_power`: soma no dano e na cura das magias da trilha `magic`.
   - `classes`: OBSOLETO desde a v9 (sem trava de classe; ignorado).
   - **Bônus que não são de `equip`** (velocidade das botas, crítico das
     luvas, vida/vigor do cinto…): ponha em `effects` como passivo —
     `"effects": [{"type": "passive", "mods": {"move_speed_pct": 0.04}}]`.
     As chaves são as de [efeitos possíveis](#efeitos-possíveis-passivos-e-buffs)
     (`move_speed_pct`, `crit_chance`, `max_hp`, `max_stamina`, `max_mana`,
     `hp_regen`…). Entram no Stats enquanto o item está equipado (sem
     acumular ao reequipar), aparecem no tooltip (◆), no resumo da linha da
     mochila e na comparação ▲/▼. **Não** repita `move_speed_pct` no
     `equip` de uma peça de roupa (ali ele é o peso de arma/escudo e
     somaria duas vezes).
3. Use `"stack": false` (equipamento não empilha — a troca de equipamento
   conta com isso).
4. **Aparência no personagem**: gere a camada do item e ligue em
   `data/appearance.json` → `items` → `"pl"` (ver as receitas
   [armadura/elmo](#receita-a1-armadura-ou-elmo-novo-pixellab) e
   [arma/escudo](#receita-a2-arma-ou-escudo-novo-pixellab_heldpy)). Sem
   isso o item funciona, só não aparece desenhado no player (o slot mostra
   a roupa padrão da classe: túnica ou cabelo).
5. Coloque à venda (ex.: `blacksmith_shop` em `data/shops.json`), no loot de
   um mob ou num baú.
6. Teste: F5 → compre/pegue → `I` → passe o mouse (ou o foco) no item: o
   painel de detalhes mostra os stats e a comparação "▲/▼" com o que está
   equipado → clique no item → ele vai para o slot, o resumo "Ataque ·
   Distância · Defesa · Poder mágico" muda e o personagem troca de visual.

> Os bônus são lidos do JSON na hora; mudar o `attack` de um item já vale
> para quem está com ele equipado (inclusive em saves antigos).

### Slot de equipamento novo (v12)

Os slots ficam em `Equipment.SLOTS` (`scripts/inventory/equipment.gd`).
Para criar mais um (ex.: `ring`):

1. Acrescente o id **no fim** de `SLOTS` (a ordem é a do save; save antigo
   carrega o slot novo vazio sozinho) e o rótulo em `SLOT_NAMES`.
2. Tudo que soma atributos já itera `SLOTS`: defesa, poder mágico, ataque,
   passivos (`ItemEffects.passive_mods`), magias de foco, LegendaryRegistry
   e o save. Nada mais a mudar ali.
3. UI: posição do botão em `DOLL_SLOTS` (`scenes/ui/inventory_panel.gd`;
   quadro útil 320×344, slot 56×56, rótulo 18 px acima); tipo na
   `TYPE_ORDER` (ordenação) e nome em `ItemDB.TYPE_NAMES`.
4. Boneco: o slot na `EQUIP_ORDER` de `scripts/visual/character_visual.gd`
   (desempate de camadas com o mesmo `z`); a arte vem do campo `pl` do item
   e, com o slot vazio, de `slot_defaults[<slot>]` da classe no
   `data/appearance.json`. O `z` de cada camada fica no manifesto da sheet
   (`assets/chars/<sheet>.json`): base 0, calças 10, botas 11,
   armadura/túnica 12, cabelo 13, elmo 14, cinto 15, luvas 16, ombreiras 17,
   arma/escudo 40 (e −1 atrás do corpo). Item com `pl` próprio tira do
   boneco a roupa padrão daquele slot, mesmo que ela esteja nas `layers`
   base da classe.
5. Itens do slot: `"equip": {"slot": "ring", ...}` + `"type": "ring"`.
6. Rode `tools/check_v12_slots.gd` (ajuste a lista de slots dela) e
   `tools/check_paperdoll.gd`.

### Tipo de arma novo (v11)

Os tipos ficam em `data/weapon_types.json` (lidos por
`scripts/inventory/weapon_types.gd`, classe `WeaponTypes`). Para criar um
tipo novo (ex.: `rapier`), acrescente em `types`:

```json
"rapier": { "name": "Florete", "slot": "weapon", "hands": 1, "cooldown": 0.48, "dps_mult": 0.95, "crit_chance": 0.1, "skill": "blades", "family": "blades" }
```

- `slot`: `weapon` (mão principal) ou `shield` (mão oposta).
- `hands`: 1 ou 2. Com 2, equipar devolve a mão oposta (e vice-versa).
- `offhand: true`: a arma também vai na mão oposta (dual wield), mas só
  com outra arma `offhand` na principal — hoje só a faca.
- `cooldown`: recarga do golpe (s). `dps_mult`: fator de dano por segundo.
  O **dano por golpe** = (golpe base + `attack`) × `cooldown` ÷
  `reference_cooldown` (0,6) × `dps_mult` — golpe base = `melee_damage` da
  base `adventurer` em `classes.json` (16); golpe lento = golpe maior; o DPS
  fica ≈ (16 + `attack`) ÷ 0,6 × `dps_mult`. Mantenha o `dps_mult` perto do da família
  (±15%; armas de 2 mãos ~+10%) e rode a simulação.
- `crit_chance` / `crit_mult`: crítico só no golpe (somado à chance do
  personagem; `crit_mult` troca o ×1,5 padrão).
- `reach`: tiles em linha à frente (lança = 2). Sem o campo = arco de 3.
- `stun_chance` / `stun_time`: chance de atordoar no golpe e duração.
- `melee: false`: não golpeia (arco — o golpe vira soco).
- `cooldown_mult` (mão oposta): multiplica a recarga do golpe (escudo
  pesado 1,1).
- `mods`: modificadores do Stats enquanto equipado (`move_speed_pct`
  negativo = peso; `damage_reduction_pct` = bloqueio).
- `skill`: skill padrão de itens do tipo sem `skill` própria.
- Rótulo/tooltip saem sozinhos do `name` e dos campos acima.
- **Arte**: a camada na mão vem do `pl` do item no `data/appearance.json`
  (receita a2). Faca na **mão oposta** usa `pl_off` do item ou, sem o
  campo, a sheet `plb_<id>_off` (`LpcAppearance.native_slot_layers`); sem
  nenhuma das duas, a mão oposta fica vazia no desenho.

Depois rode `tools/check_weapons_v11.gd` (dados, ordem faca < espada <
espada longa no golpe e o inverso na velocidade, simulação de DPS sem
alertas, regras de mão, focos, peso, save e UI).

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
- `rarity` (v12): `common`, `uncommon`, `rare`, `epic` ou `legendary`. Muda
  a **cor do nome** (marrom-escuro, verde, azul, roxo, laranja) e o texto
  "· Raro". Os 224 itens de variedade da v12 usam esse campo. O campo
  antigo `tier` (mesmos valores + `quest`) continua valendo (as katanas da
  v11 usam). **Sem nenhum dos dois**, a raridade sai do `value`: ≤ 50
  comum, ≤ 200 incomum, ≤ 500 raro, acima disso épico; `"type": "quest"` =
  missão.
- `biome` (opcional, v12): `forest`, `plains`, `desert`, `snow` ou
  `cataclysm`. O tooltip mostra "Botas · Raro · Neve".
- **Lendário** (v7) **não** usa `tier`: é `"rarity": "legendary"` (ver
  [Item lendário](#item-lendário-efeitos--arte-por-código)), que sempre
  ganha a raridade "Lendário" (laranja `#c25400`).
- Cores e nomes ficam em `TIERS` (`scripts/globals/item_db.gd`). Para uma
  raridade nova, acrescente lá `"<id>": ["Nome", "#rrggbb"]` e use no
  JSON. As cores precisam ser legíveis no pergaminho (escuras).
- A comparação (▲ verde / ▼ vermelho) é automática para todo item com
  `equip`: compara com o item equipado **no mesmo slot**.

Teste: F5 → `I` (ou uma loja) → passe o mouse/foco no item.

## Variedade de itens por bioma (v12)

Os itens de variedade (armas de todos os tipos, mão oposta, armadura, elmo
e os 5 slots da v12) saem de UMA tabela em `tools/build_items_v12.py`.
Cada linha:

```python
I("glacial_greaves", "Grevas Glaciais", "legs:heavy", "snow", 4, "uncommon",
  V("plate_greaves", "GLACIAL", "GLACIAL"),
  "Grevas de placas azul-gelo, com o metal mais claro nas juntas.",
  fx=[P(max_hp=10)])
```

- `kind` = slot:subtipo — `w:<weapon_type>`, `sh:shield|heavy_shield|focus`,
  `armor:heavy|medium|robe`, `helmet:heavy|light|hat`,
  `legs:heavy|light|cloth`, `boots:heavy|light`, `gloves:heavy|light|silk`,
  `shoulders:heavy|light|mantle`, `belt`.
- tier 1–5 (= tier do loot da região) e raridade dão os atributos
  (tabelas `stats()`/`WATK`, com tetos abaixo dos lendários). `fx` soma
  efeitos: `P(**mods)` passivo, `EL(elemento, pct)`, `BURN`, `SLOW`,
  `LEECH`, `CHAIN` (elemental/on_hit só em raro/épico, leves).
- Focos: `skill=` e `grants=[magias]` (magias que existem, não básicas).
- Arte: `V(base, rampa, rampa_do_metal)` = variação por cor da base
  (ícone + camada do boneco); `N("cNN", base_da_camada, ...)` = ícone de
  forma nova do lote PixelLab de 2026-12-23 + camada de uma base parecida.
  As rampas ficam em `R` (uma por material/bioma).
- Distribuição automática: lojas do bioma (forja / geral / magia; comum de
  tier 1–2 também no vilarejo), baús das
  masmorras do bioma (épicos e alguns raros) e loot do tier com `"biome"`
  (só cai em região daquele bioma; peso somado ≤ 3 por bioma e tier).
  Em `data/shops.json`, lojas fora de Bastião podem ter equipamentos
  incomuns e raros. O filtro de `ShopDB` reserva épicos e lendários para loot.

Rodar:

```
python tools/build_items_v12.py --cands <pasta com cNN.png>   # tudo
python tools/build_items_v12.py --no-art                       # só dados
```

Depois `godot --headless --path . --import` (2×) e
`tools/check_v12_items.gd` (faixas, origem, arte, resumo por slot/bioma).
A especificação da arte também vai para `tools/item_variants.json`, então
`python tools/build_item_variants.py <id>` refaz só a camada/ícone de um
item.

## Item lendário (efeitos + arte por código)

Lendário = item equipável comum + 3 campos. Ele é **único por save**
(`LegendaryRegistry`) e vem de chefes ou de baús especiais do **bioma** dele.
O personagem pode equipá-lo em qualquer nível.

1. Em `data/items.json` (id começando com `legend_` por convenção):
   ```json
   "legend_ember_fang": {
     "name": "Presa de Brasa",
     "description": "Uma lâmina que nunca esfria. Para cavaleiros.",
     "lore": "Encontrada no ninho de um dragão que ninguém viu.",
     "type": "weapon",
     "rarity": "legendary",
     "biome": "desert",
     "value": 4000,
     "stack": false,
     "equip": { "slot": "weapon", "attack": 21, "classes": ["knight"] },
     "effects": [
       { "type": "elemental", "element": "fire", "pct": 0.25 },
       { "type": "on_hit", "kind": "burn", "element": "fire", "chance": 0.4, "dps": 5, "duration": 3.0 }
     ]
   }
   ```
   - `rarity: "legendary"` — nome/borda laranja, tooltip com efeitos e
     "Único", brilho no chão.
   - `biome`: `forest`, `desert`, `plains`, `snow` ou `cataclysm`. O loot
     de uma região sorteia só os lendários do `loot_biome` dela
     (`ItemDB.legendaries(biome)`). Hoje só existem regiões de floresta,
     então lendários de outro bioma ainda não caem no jogo.
   - `effects`: lista de blocos. **O esquema completo está no topo de
     `scripts/combat/item_effects.gd`**:

     | Bloco | Exemplo |
     |---|---|
     | dano elemental extra + cor | `{"type": "elemental", "element": "ice", "pct": 0.25}` |
     | queimadura/veneno (ignora defesa) | `{"type": "on_hit", "kind": "burn", "element": "poison", "chance": 0.35, "dps": 3, "duration": 4}` |
     | lentidão | `{"type": "on_hit", "kind": "slow", "chance": 0.5, "factor": 0.6, "duration": 2}` |
     | roubo de vida | `{"type": "on_hit", "kind": "lifesteal", "pct": 0.05}` |
     | corrente | `{"type": "on_hit", "kind": "chain", "chance": 0.3, "jumps": 2, "pct": 0.5, "radius": 96}` |
     | chance de crítico | `{"type": "on_hit", "kind": "crit", "chance": 0.06}` |
     | passivo | `{"type": "passive", "mods": {"hp_regen": 1.0, "damage_reduction_pct": 0.06}, "element": "holy"}` |

     Elementos: `fire`, `ice`, `lightning`, `poison`, `holy`, `shadow`.
     Chaves de `mods`: as mesmas dos talentos (`hp_regen`, `mana_regen`,
     `stamina_regen`, `move_speed_pct`, `max_hp`, `max_mana`,
     `max_stamina`, `crit_chance`, `melee_damage_pct`,
     `ranged_damage_pct`, `magic_damage_pct`, `defense`,
     `cost_reduction_pct`) + `damage_reduction_pct` (teto total 60%).
     `chance` é de 0 a 1; sem `chance` = sempre.
   - **Equilíbrio**: os lendários atuais ficam acima dos melhores itens
     comuns, e os do cataclismo no topo (ex.: espadas 18 → 28 de ataque).
     O `check_legendaries_v7.gd` confere isso.
2. **Arte por código (0 gerações)**:
   - **Arma ou escudo**: em `tools/pixellab_held.py`, acrescente em
     `LEGENDARY_HELD` a base (uma arma de `WEAPONS`) e os grupos de
     letras da grade com a rampa nova (escuro → claro):
     ```python
     "legend_ember_fang": {"base": "iron_sword", "groups": [
         ("ambwdkp", ["#3a0e08", "#a8340c", "#f07a1a", "#ffc050", "#fff4c8"])]},
     ```
     A mesma arte, só com as cores trocadas (letras fora dos grupos, como a
     empunhadura, ficam iguais à base).
   - **Armadura ou elmo**: não precisa do passo acima; a camada sai de um
     mapa de gradiente na sheet da base (campo `ramp` do passo seguinte).
   - Em `tools/build_legendaries.py`, acrescente em `LEGENDARIES`:
     ```python
     "legend_ember_fang": {"base": "iron_sword", "icon": ["#3a0e04", "#a8340c", "#f07a1a", "#ffc050", "#fff4c8"]},
     ```
     `base` = item cujo ícone/camada é recolorido; `icon` = rampa do
     ícone. Para armadura/elmo acrescente também `"ramp": [6 cores]` (e,
     se quiser, `"keep_dark": 14` — cores mais escuras que isso ficam,
     para manter contorno/sombra).
   - Rode (precisa do Pillow):
     ```powershell
     python tools/build_legendaries.py --preview C:/temp/prev_lendarios
     ```
     Gera `assets/sprites/items/<id>.png` (ícone com contorno laranja),
     `assets/chars/plb_<id>.png` (+ `_back.png` em armas/escudos) e
     `plb_<id>.json`. A pasta do `--preview` recebe prévias ampliadas
     (ícone ao lado da base + um quadro no corpo) — abra e confira. O
     script recusa rodar se algum lendário do `items.json` não tiver
     entrada em `LEGENDARIES`. Rodar de novo dá o mesmo resultado.
   - Em `data/appearance.json` → `items`: `"legend_ember_fang": {"pl":
     ["plb_legend_ember_fang"]}`.
   - `& $godot --headless --path . --import` (2× na primeira vez) para
     gerar os `.import`.
3. Registre a origem no `assets/CREDITS.md` (seção dos lendários).
4. Valide: `check_legendaries_v7.gd` (esquema, ícone, camada, efeitos,
   3 por bioma — se você passar de 3 num bioma, ajuste a checagem) e
   `check_paperdoll.gd` ([Validações](#rodar-as-validações-headless)).
5. Use `check_v7_integration.gd` para testar os chefes e `check_progression.gd`
   para validar os baús. Em `data/chests.json`, use `"legendary": true` em
   um baú com `cell` de região hostil de nível mínimo 55 ou superior.
   O jogo escolhe um item ainda disponível no bioma ao abrir o baú.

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
   - `gear_scale` (opcional, v8, padrão `1.0`): quanto do bônus do
     equipamento (poder mágico ou ataque da trilha) entra no dano. `0.5` =
     metade. Use em ataques fracos/baratos para não escalarem como as
     magias de verdade (Faísca do Vento usa `0.5`, Flecha Simples `0.6`).
   - `basic` (opcional, v8): `true` = é um **ataque básico** — aparece no
     seletor do [ataque padrão](#ataque-padrão-novo-v8) para as classes de
     `classes`, mesmo sem ser aprendido por talento. Ver abaixo.
   - `requires_weapon` (opcional, v12): lista de tipos de arma
     (`data/weapon_types.json`) que precisam estar na **mão principal** —
     ex.: `"requires_weapon": ["bow"]` em toda magia que dispara flecha.
     Sem a arma a magia fica indisponível: some da barra (o id continua no
     slot e ela volta ao reequipar), do seletor de ataque padrão e de
     "fora da barra"; a tecla só avisa "Precisa de um arco equipado.". Um
     ataque padrão assim vira o Golpe enquanto a arma não volta. Magia
     nova de flecha **tem** de ter o campo — `tools/check_v12_slots.gd`
     reclama de magia com visual de flecha (`fx`/`vfx` com "arrow") sem
     ele. Regra no código: `SpellCaster.weapon_ok` / `is_spell_available`.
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

> **v9**: dá para pôr magias novas num arquivo próprio em
> `data/spells/<nome>.json` (mesmo formato do `spells.json`; o `SpellDB`
> soma todos). E `"type": "ability"` + `"script":
> "res://scripts/abilities/<nome>.gd"` roda uma lógica própria — ver
> `docs/roadmap_v9.md`.

### Ataque padrão novo (v8)

O ataque padrão é o que sai no clique esquerdo / `RT`. Qualquer magia que
o jogador conhece pode ser escolhida no seletor; os **ataques básicos**
aparecem mesmo sem talento. Para criar um:

1. Em `data/spells.json`, uma magia comum com `"basic": true` (e, de
   preferência, custo baixo/zero e `gear_scale` < 1):
   ```json
   "stone_throw": {
     "name": "Pedrada",
     "type": "projectile",
     "basic": true,
     "resource": "stamina",
     "cost": 2,
     "damage": 6,
     "gear_scale": 0.4,
     "speed": 360,
     "range": 220,
     "cooldown": 0.5,
     "skill_track": "ranged",
     "color": [0.6, 0.55, 0.5],
     "classes": ["knight"]
   }
   ```
   Sem `classes` = todas as classes veem no seletor (é o caso do Golpe,
   `melee_strike`). `"type": "melee"` é especial: não lança nada, o player
   faz o golpe corpo a corpo de sempre (dano/custo de `melee_damage` e
   `attack_stamina_cost` da classe).
2. Para ser o **padrão de uma classe**, em `data/classes.json` ponha
   `"primary_attack": "stone_throw"` na classe. Sem o campo (ou com um id
   que não existe) a classe usa `melee_strike`. Saves antigos sem ataque
   escolhido pegam esse padrão; saves que já escolheram outro mantêm.
3. Ícone da barra: `assets/sprites/spells/<id>.png` (os três básicos da
   v8 são desenhados por `tools/build_icons_v8.py`). Efeitos: `vfx` como
   qualquer magia.
4. Teste: F5, clique no 1º slot (dourado) da barra → escolha → segure o
   clique. Rode o `check_controls_v8.gd` (passo 16 das validações).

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

## Árvore livre (v9): ramos, habilidades e arquétipos

Desde a v9 não há classe: os talentos ficam em **ramos** (um por
arquétipo) em `data/perks/physical.json` e `data/perks/arcane.json`, e as
habilidades em `data/spells/physical.json` e `data/spells/arcane.json`. O
jogo lê **todos** os `.json` dessas pastas e soma as chaves — dá para
criar um arquivo seu (ex.: `data/perks/meus.json`) sem mexer nos outros.
`data/perks.json` está vazio (`{}`); a receita [Talento (perk)](#talento-perk)
abaixo continua valendo para os campos de cada nó.

### Habilidade nova com script (`"type": "ability"`)

Use quando a mecânica não existe nos tipos prontos (`projectile`, `aoe`,
`buff`, `self_heal`…). Exemplo: "Grito Gélido" que deixa lentos os mobs
em volta.

1. **Script** `scripts/abilities/frost_shout.gd` (GDScript com **tabs**):
   ```gdscript
   extends RefCounted
   ## Grito Gélido: lentidão em volta do conjurador.
   const U := preload("res://scripts/abilities/ability_util.gd")

   static func cast(caster: Node, spell: Dictionary, stats: Stats, _dir: Vector2, _target: Vector2) -> void:
       var origin := (caster as Node2D).global_position
       var radius := float(spell.get("radius", 96.0))
       var dur := float(spell.get("duration", 3.0)) + U.mod(stats, "frost_shout_duration")
       for e in U.enemies_in_radius(caster.get_tree(), origin, radius):
           U.hit(caster, stats, e, U.damage(caster, spell, stats))
           U.slow(e, float(spell.get("slow", 0.5)), dur)
       VFX.spawn("frost_nova", origin)
       U.toast(spell, dur)
   ```
   (no arquivo real, a indentação é com tab). `U.power(stats, spell)` =
   `skill_mult` da skill da magia; `U.mod(stats, "chave")` lê um
   modificador de passivo (0 se não houver). Veja os prontos em
   `scripts/abilities/` antes — quase sempre um deles já faz o que você
   quer só com outros números no JSON (`strike.gd`, `volley.gd`,
   `shout.gd`, `traps.gd`, `summon.gd`, `transmutation.gd`…).
2. **Magia** em `data/spells/physical.json` (ou `arcane.json`):
   ```json
   "frost_shout": {
       "name": "Grito Gélido",
       "description": "Grito que causa 10 de dano e deixa os inimigos em 3 tiles 50% mais lentos por 3 s. Escala com Defesa.",
       "type": "ability",
       "script": "res://scripts/abilities/frost_shout.gd",
       "skill": "defense",
       "skill_track": "melee",
       "resource": "stamina",
       "cost": 25,
       "cooldown": 12,
       "damage": 10,
       "radius": 96,
       "duration": 3,
       "slow": 0.5,
       "vfx": {"cast": "ice_cast"}
   }
   ```
   `skill` = skill que escala (String; Array = a mais alta; `"weapon"` = a
   da arma). `keeps_stealth: true` se não deve quebrar a invisibilidade.
   Ícone: `assets/sprites/spells/<id>.png` (32×32; gere por código como
   `tools/build_icons_v9_t1.py`).
3. **Nó ativo** no ramo (ver abaixo) com `"spell": "frost_shout"`.
4. **Rótulo de efeito**: se um passivo usar uma **chave nova** (aqui
   `frost_shout_duration`), acrescente em `scripts/globals/perk_system.gd`
   → `EFFECT_LABELS` (`"frost_shout_duration": "s de Grito Gélido"`). Se
   for fração sem `_pct` no nome, ponha também em `PERCENT_KEYS`; se for
   liga/desliga, em `FLAG_LABELS`; se reduz algo, em `NEGATIVE_KEYS`.
   **Sem rótulo, a árvore mostra o id cru.** `Stats.get_mod` já aceita
   qualquer chave — não precisa mexer no `stats.gd`.
5. **Teste**: modo de teste ligado, save alternativo, F5, F10 (pontos),
   aba Talentos → busca "Grito" → compre → use na barra contra mobs. Rode
   `check_abilities_v9_t1.gd` / `_t2.gd` e `check_v9_integration.gd` (o
   último falha com qualquer erro de script).

### Ramo novo na árvore

1. Escolha um id (de preferência o de um arquétipo; ramo sem arquétipo
   também funciona) e crie o bloco num `data/perks/*.json`:
   ```json
   "frost_warden": {
       "branches": ["Guardião Gélido"],
       "skill": "defense",
       "nodes": {
           "fw_cold_skin": {"name": "Pele Fria", "description": "+1 de defesa e +5 HP por rank.",
               "type": "passive", "skill": "defense", "effects": {"defense": 1, "max_hp": 5},
               "max_rank": 3, "cost": 1, "col": 0, "row": 0},
           "fw_frost_shout": {"name": "Grito Gélido", "description": "…",
               "type": "active", "spell": "frost_shout", "skill": "defense",
               "max_rank": 1, "cost": 1, "col": 0, "row": 1,
               "requires": ["fw_cold_skin"], "min_level": 3}
       }
   }
   ```
2. `branches[0]` = nome mostrado na lista; `skill` do ramo = ícone/cor e
   filtro; `skill` de cada nó = "Escala com". `col`/`row` = posição no
   grafo (ramos longos viram 2 colunas sozinhos). `requires` só vale
   dentro do ramo.
3. Teste como acima e rode `check_ui_v9.gd` (árvore, busca, filtro).

### Arquétipo novo

1. Em `data/archetypes.json`, acrescente:
   ```json
   "frost_warden": {"name": "Guardião Gélido",
       "description": "Tanque que congela quem chega perto.",
       "profile": {"defense": 5, "elemental": 3, "heavy": 2},
       "chest_class": "knight"}
   ```
   `profile` = pesos por skill (só a proporção importa: cosseno);
   `chest_class` = variante do baú (`knight`, `mage` ou `paladin`).
2. Ele aparece sozinho na lista **Sugestão** da criação e no cálculo do
   arquétipo (criação e aba Skills). Perfis parecidos demais com um
   existente "roubam" jogadores dele — confira com algumas distribuições.
3. Rode `check_skills_v9.gd` (arquétipo, criação).
4. Kit inicial é por **skill**, não por arquétipo: `data/classes.json` →
   `adventurer.skill_kits.<skill>` (`main`: `weapon`, `primary`, `spells`;
   `extra`: `equipment`, `items`).

### Ajustar as fórmulas das skills

Tudo em `scripts/combat/stats.gd` (constantes comentadas):
`SKILL_DAMAGE_PER_POINT`, `SKILL_DEFENSE_PER_POINT`,
`SKILL_HEAL_PER_POINT`, `SKILL_GROWTH`, `MANA_REGEN_PER_MAGIC_POINT`,
`SKILL_CAP`, `CREATION_POINTS`… Depois rode `tools/sim_balance_v9.gd`
(9 builds contra todos os pools e chefes; alerta se uma build ficar inútil
ou trivial) e `check_skills_v9.gd`.

## Talento (perk)

Desde a v9 os talentos ficam nos **ramos** de `data/perks/*.json` (ver
[Árvore livre](#árvore-livre-v9-ramos-habilidades-e-arquétipos)); o
formato de cada árvore/nó é o mesmo de antes (o exemplo abaixo é o
formato antigo de `data/perks.json`, hoje vazio):

```json
"knight": {
  "branches": ["Armas", "Defesa", "Vigor"],
  "nodes": {
    "k_weapon_training": { ... },
    "k_whirlwind": { ... }
  }
}
```

`branches` = nome do ramo (v9: um nome só por ramo). Na árvore livre da
v9 cada ramo é desenhado sozinho; ramos com muitas linhas viram 2 colunas
automaticamente.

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
- `skill` (v9): skill que o nó escala/mostra em "Escala com".
- Desde a v9 não há `classes` nas magias: qualquer personagem aprende.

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

Os ramos da v9 usam também chaves próprias (`stealth_duration`,
`summon_limit`, `curse_power`, `self_resurrect`…; lista com o texto de
cada uma em `PerkSystem.EFFECT_LABELS`/`FLAG_LABELS`). Desde a v9
`Stats.get_mod(key)` aceita **qualquer** chave: para um efeito novo, leia-o
com `stats.get_mod("chave")` (ou `U.mod(stats, "chave")` numa habilidade)
onde fizer sentido e **dê um rótulo** em `PerkSystem.EFFECT_LABELS` (e
`PERCENT_KEYS`/`FLAG_LABELS`/`NEGATIVE_KEYS` se for o caso) — sem rótulo
ela aparece crua no texto da árvore.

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
   - `level` (int): **level base** — o level em que os números deste
     bloco (`max_hp`, `attack_damage`, `xp_reward`, `defense`) valem (v7).
     No jogo o mob nasce com o level da região e os stats escalam pela
     fórmula (ver [Level base de mob](#ajustar-o-level-base-de-um-mob)).
     Também alonga o respawn (+9 s por level base). A placa mostra o level
     real e a **cor** do nome compara com o level do player.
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
     movimento é pela grade). Sem sheet PixelLab, também define a
     **escala do sprite** estático: maior lado ÷ 28, entre 0,7× e 1,4× (ver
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
5. **Visual**: gere a arte no PixelLab e dê uma entrada `native` em
   `appearance.json` → `mobs` ([receita (b)](#receita-b-mob-ou-npc-novo-pixellab)).
   Sem isso, cai num sprite estático `assets/sprites/mobs/<mob_id>.png`
   olhando para a **esquerda** (animado por código) ou no retângulo
   colorido. Ids compostos herdam a arte do "parente": um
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

> **No mundo (overworld)** os spawners são **gerados**: não ponha à mão em
> `world_overworld.tscn` (o gerador apaga). Para mudar quais mobs
> aparecem num bioma, edite `biome_mobs` ([receita](#mudar-os-mobs-de-um-bioma-biome_mobs));
> para os 21 spawners das clareiras do Bastião, edite `TOWN_SPAWNERS` no
> `tools/build_overworld.gd` (`["ZombieSpawn1", Vector2(816, 784),
> "zombie"]`, posição em px no centro de um tile) e rode o gerador. A
> receita abaixo vale para as **dungeons** (e mapas feitos à mão).

1. No Godot, abra o mapa: `world_crypt.tscn` ou `world_cave.tscn`.
2. No painel **Scene**, selecione o nó raiz (`WorldCrypt`, `WorldCave`…).
3. Arraste `scenes/world/enemy_spawner.tscn` do FileSystem para dentro dele
   (ou botão direito → *Instantiate Child Scene…*).
4. Renomeie (F2) para algo como `ZombieSpawn1`.
5. No **Inspector**:
   - `Mob Id`: `zombie` (igual à chave em `mobs.json`);
   - `Respawn Delay`: deixe **−1** (automático pelo rank/level) ou ponha
     segundos fixos;
   - `Leash Range`: distância máxima que o mob persegue antes de voltar
     (padrão 360 px; 0 = sem leash);
   - `Enemy Scene`: pode deixar vazio (usa `enemy.tscn`);
   - `Fixed Level` (v7): **0** = sorteia o level na faixa da região onde o
     spawner está (o normal); > 0 = sempre esse level.
   - `Active Radius` (40) / `Despawn Margin` (8) (v7 parte 2): só valem
     em mapa com lado > 160 células (o overworld) — o spawner dorme com o
     player mais longe que isso. Em dungeon não mudam nada.
6. Posicione **no centro de um tile** (ver a próxima seção). Nunca dentro
   de uma `SafeZone` (o mob não fica lá e o checador acusa erro). Evite
   paredes, água funda e árvores.
7. **Ctrl+S** para salvar a cena.
8. Rode `check_tile_collisions` ([Validações](#rodar-as-validações-headless)).
9. Confira se o spawner caiu na **região** certa (a faixa de level vem
   dela) — ver a próxima receita.

## Região nova (faixa de level)

As regiões ficam em `data/regions.json` (autoload `WorldRegions`). Elas
dizem o level dos mobs que nascem ali, o tier do loot, o bioma dos
lendários e se a área avisa "Região perigosa".

1. **Ache as células** do retângulo. Célula = posição ÷ 32 (arredondando
   para baixo). No editor, posicione o mouse no canto do mapa e leia a
   posição no rodapé da viewport 2D, ou selecione um nó e veja `Position`
   no Inspector: `(640, -352)` → célula `(20, -11)`. Os mapas usam as
   mesmas células do TileMap (o bloco do Bastião vai de −50..49 ×
   −40..39; o mundo inteiro de −110..489 × −230..219). No mundo, o
   `--preview` do gerador ajuda a achar as células.

   > ⚠️ **Mapa `overworld`**: o `build_overworld.gd` **reescreve** as
   > regiões desse mapa a cada execução. Só sobrevivem as de id começando
   > com **`town_`** (as do Bastião, herdadas do mapa antigo). Para uma
   > região à mão no mundo, use `"id": "town_<algo>"` — ou, melhor, mude o
   > gerador/`world_layout.json` (faixas de bioma, acampamento).
2. Acrescente em `regions` (a ordem não importa, a `priority` decide):
   ```json
   {
     "id": "town_bandit_road",
     "name": "Estrada dos Bandidos",
     "map": "overworld",
     "biome": "forest",
     "level": [5, 7],
     "loot_tier": 2,
     "priority": 10,
     "rects": [[10, 20, 12, 8]]
   }
   ```
   - `rects`: lista de `[x, y, largura, altura]` em células (x, y = canto
     de cima à esquerda). Vários retângulos = uma região em "L" etc.
     `rects: []` = **o mapa inteiro** (use para a região de fundo do mapa,
     com `priority: 0`).
   - `priority`: quando retângulos se sobrepõem, vence o maior (convenção:
     0 = fundo, 10 = áreas, 20 = sala do chefe / acampamento, 100 = cidade
     segura; no mundo também 50 = ruína, 15 = passagem da cratera, 5 =
     arredores do Bastião).
   - `biome`: `forest`, `desert`, `plains`, `snow`, `cataclysm` ou
     `dungeon`. Em `dungeon`, ponha também `"loot_biome": "<bioma>"` (de
     qual bioma saem os lendários; padrão `forest`).
   - `safe: true`: zona segura — sem aviso, mob no level base, sem loot de
     tier.
   - `level`: `[min, max]`. O aviso vermelho aparece para quem tem level
     ≤ `min − 4`.
3. Mapa novo? O `map` é o `map_id` do `WorldManager`
   ([Mapa/dungeon novo](#novo-mapa-ou-dungeon)). Dê a ele pelo menos uma
   região de fundo; sem região, os mobs nascem no level base e não há
   loot de tier.
4. Teste: `check_regions_v7.gd` (JSON e ranges) e, no jogo, entre na área
   com um personagem de level baixo (aviso) e olhe o nível nas placas.

## Tier de loot novo ou ajustado

`data/loot_tiers.json` tem o loot **extra** que cada região soma ao loot
fixo do mob. Para mudar o que cai numa faixa de áreas:

1. Em `tiers."<n>"` (1 a 5):
   ```json
   "2": {
     "gold": [2, 8],
     "rolls": 1,
     "item_chance": 0.15,
     "legendary_chance": 0.0008,
     "items": [
       { "item_id": "health_potion", "weight": 3 },
       { "item_id": "iron_sword", "weight": 1, "rare": true }
     ]
   }
   ```
   - `gold`: ouro extra (sempre cai), `[min, max]`.
   - `rolls` × `item_chance`: quantas tentativas de item e a chance de
     cada uma dar item; o item sai da lista `items` por **peso**.
   - `rare: true`: o peso desse item cresce quando o mob tem level acima
     do player (×`1 + (mult−1) × 3`).
   - `legendary_chance`: chance base de um lendário do bioma (antes dos
     multiplicadores de rank e de level).
2. `rank` (mesmo arquivo): multiplicadores por rank do mob — `gold`,
   `extra_rolls` e `legendary` (apenas o chefe tem chance de lendário, ×15).
3. `level_bonus`: `per_level` (0,05) e `max` (1,5) definem
   `mult = 1 + min(0,05 × (mob − player), 1,5)`; `rare_weight_scale` e
   `legendary_scale` dizem quanto isso pesa nos raros e no lendário.
4. **Tier novo (6+)**: o código limita a 1–5 (`WorldRegions.tier` e
   `_tier_cfg` fazem clamp). Para mais tiers, mude o `5` nesses dois
   lugares de `scripts/globals/world_regions.gd`.
5. Use o tier numa região (`"loot_tier": n`). Item novo na lista precisa
   existir no `items.json` (id desconhecido é ignorado sem erro — confira
   o nome).
6. Teste: `check_regions_v7.gd` (sorteia o loot milhares de vezes e
   confere ouro, itens e bônus de level). Se você mudou números que a
   checagem espera (ex.: chances), ajuste a checagem junto.

## Ajustar o level base de um mob

Regra: **o `level` do `mobs.json` é o level em que aqueles stats valem.**
O mob que nasce em outro level escala por
`f(L) = 1 + 0,04(L−1) + 0,002(L−1)²` (HP/dano/XP × `f(level)/f(base)`,
defesa × raiz disso, velocidade quase igual — detalhes no topo de
`scripts/enemies/enemy.gd` e em `docs/architecture.md`).

- **Quer o mob mais forte em todo lugar?** Aumente `max_hp`/`attack_damage`
  (os números), não o `level`.
- **Mudou o mob de área** (ex.: um mob nv 4 que agora vive numa dungeon
  nv 12–14)? Suba o `level` para perto do **meio da faixa** onde ele mais
  aparece — assim os números do JSON continuam sendo o que o jogador vê
  ali, e nas outras áreas ele escala. Foi o que a v7 fez: Goblin 4 → 6,
  Goblin Arqueiro 5 → 7, Esqueleto 5 → 6, Orc 7 → 9, Xamã Orc 8 → 14,
  Troll das Cavernas 9 → 15, Guerreiro Esqueleto 5 → 13, Necromante
  10 → 21.
- Subir o `level` sem mexer nos números deixa o mob **mais fraco** nos
  levels abaixo do novo base (a razão fica < 1). Ex.: o Necromante (base
  21) num level 10 teria ~59% da vida (820 em vez de 1400).
- Previsão sem jogar: `Enemy.stats_at_level("orc", 15)` devolve `{hp,
  damage, xp, defense, speed}` (use num script de teste).
- O respawn automático usa o level base (+9 s por level).
- Mudar a **fórmula** (constantes `LEVEL_LINEAR`, `LEVEL_QUAD`,
  `LEVEL_SPEED_*` no `enemy.gd`) muda todos os mobs: atualize a tabela
  `TABLE` do `tools/check_regions_v7.gd` e o README.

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
  [res://scenes/world/world_overworld.tscn] PROBLEMA: Fisher em (330.0, -150.0) fora do centro do tile (sugestão: (336.0, -144.0))
  [res://scenes/world/world_overworld.tscn] PROBLEMA: Fisher e Guard no mesmo tile (10, -5)
  ```
  A sugestão já é o centro **andável** mais próximo (sem parede, sem
  casa). Copie para o Inspector e salve.

NPCs e baús são corpos sólidos: o tile deles fica **bloqueado** para
andar. Deixe pelo menos um tile livre na frente (o player interage nos 8
tiles em volta).

## Aparência dos personagens (PixelLab)

Desde a rodada v5, **toda a arte de personagem é própria**, gerada no
[PixelLab](https://pixellab.ai) (estilo medieval sombrio, vista "low
top-down", desenhada em escala **1:1** — nunca reduza nem amplie um sprite,
isso distorce os pixels). Três peças:

- `assets/chars/<sheet_id>.png`: atlas com as animações de uma sheet.
- `assets/chars/<sheet_id>.json`: manifesto da sheet (onde cada animação
  está no atlas, `z` de cada camada e `foot`). **Gerado** pelo
  `tools/build_pixellab.py` — não edite à mão. Um arquivo por sheet: o jogo
  lê todos os `.json` da pasta e usa o nome do arquivo como id.
- `data/appearance.json`: quem usa quais sheets. **É aqui que você mexe.**
  Toda entrada tem `"native": true`.

Dois tipos de sheet:

| Prefixo | O que é | Como é feita |
|---|---|---|
| `plb_base` | corpo base único do player (nu, careca, roupa de baixo) | `build_pixellab.py --outfit` |
| `plb_pants`, `plb_boots` | calça e botas, sempre por baixo (`layers` da classe) | idem |
| `plb_tunic`, `plb_hair` | roupa padrão do slot vazio (`slot_defaults`: armadura → túnica, elmo → cabelo) | idem |
| `plb_<item_id>` | uma camada por item equipável (7 armaduras, 3 elmos do PixelLab; 12 armas e 2 escudos desenhados em código) | idem |
| `pl_npc_<npc_id>` | NPC inteiro numa sheet (só `walk`) | `build_pixellab.py <zip> <id>` |
| `pl_mob_<mob_id>` | mob/chefe inteiro numa sheet | idem |

Exemplos no `data/appearance.json`:

```json
"classes": {
  "knight": {"body": "male", "native": true,
             "layers": ["plb_base", "plb_pants", "plb_boots"],
             "slot_defaults": {"armor": ["plb_tunic"], "helmet": ["plb_hair"]}}
},
"items": {
  "iron_sword": {"pl": ["plb_iron_sword"]}
},
"mobs": {
  "wolf": {"native": true, "layers": ["pl_mob_wolf"]}
}
```

- `layers` (classe, NPC, mob): sheets sempre desenhadas.
- `pl` (item): sheets que entram no slot quando o item está equipado.
- `slot_defaults` (classe): sheets do slot quando ele está **vazio** (ou o
  item não tem `pl`). Slot sem nada aqui fica sem camada.
- A ordem de desenho vem do `z` de cada camada (no manifesto), não da ordem
  na lista: corpo 0, calça 10, botas 11, armadura 12, cabelo 13, elmo 14,
  arma/escudo 40 na frente e −1 atrás do corpo. Sheet com nome errado é
  **ignorada** (o resto aparece).
- Teste: F5 e olhe o personagem; para equipamento, equipe pelo inventário.
  Headless: `check_paperdoll.gd` ([Validações](#rodar-as-validações-headless)).

### O personagem base no PixelLab

| O quê | ID no PixelLab |
|---|---|
| Corpo base 32 px (todas as classes) | `5c623572-6924-4f41-8df4-4c3e10168332` |
| Animação `walk` (S/N/L) | grupo `d69236a4-6dd0-4588-a79c-3ba0b73cf775` |
| Animação `slash2` (skeleton-v3, S/N/L) | grupo `00381b23-9ea5-4801-84da-b8f72c63dc4e` |
| Animação `cast2` (skeleton-v3, S/N/L) | grupo `d62d3870-42bf-4d1b-a5d7-79aa164ea665` |
| Animação `death` (só S) | grupo `c8181920-0763-4d5e-a8b2-f2502715432f` |
| Animação `shoot` (skeleton-v3 `shoot_bow`, S/N/L) | veja o grupo com `get_character` |

O mesmo corpo serve às 3 classes; elas se diferenciam pelo equipamento
inicial (`data/classes.json`).

### Custos e lições (leia antes de gastar)

A conta tem **2000 gerações por mês** (Tier 1, 8 jobs simultâneos). Custos
aproximados observados na v5:

| Operação | Gerações |
|---|---|
| `make_item` (armadura/elmo nas rotações) | ≈ 6 |
| `dress_animation` (vestir 1 item em 1 animação) | ≈ 6–10 |
| Armadura/elmo completo (`make_item` + 5 animações) | ≈ 36–56 |
| Mob/NPC inteiro (personagem + animações) | ≈ 5–15 (v5); **≈ 10–12** na v7 parte 3 (walk + ataque + morte em pixminimax) |
| Lote de 64 candidatos de ícone (ou de objetos de mapa) | ≈ 10 |
| Tileset do mapa (`create_topdown_tileset`, modo **standard**) | **1** por tileset (v6) |
| `take_apart` (arma "de mão" pelo PixelLab) | ≈ 26 + ≈ 10 do estado — por isso as armas são desenhadas em código |

Lições:
- **Sempre `estimate=true` antes** de algo caro: a ferramenta só diz o
  preço, não gera. Depois rode de verdade.
- Ataque/magia no **corpo nu** (paper doll): use **skeleton-v3 com `move`**
  (`slash`, `cast`, `shoot_bow`…). O pixminimax "inventa" uma espada grudada
  no corpo, que aparece embaixo de qualquer arma — inaceitável para camadas.
- O oeste é sempre o **espelho do leste**: gere só sul, norte e leste.
- `wait_for_jobs` libera os slots; o limite de 8 jobs é da conta inteira.
- Inspecione cada resultado (`pixelart_workbench inspect`) e refaça o que
  ficou ruim (apague antes com `delete_animation` / `delete_character`).
- Prompts descrevem o **estilo**, nunca pedem para copiar personagem de
  outro jogo. Registre o que gerou em `assets/CREDITS.md` (seção PixelLab).

### Nomes das animações

O `build_pixellab.py` reconhece a animação pelo **nome** que você deu no
PixelLab (dígitos e `_skel` no fim são ignorados — `slash2` vale como
`slash`):

| Nome no PixelLab | Vira no jogo | Uso |
|---|---|---|
| `walk` | `walk` | andar; o quadro 0 é a pose parada (rotação) |
| `slash` | `slash` | golpe corpo a corpo (todo ataque native, cajado inclusive) |
| `cast` | `spellcast` | magia |
| `shoot` | `shoot` | tiro (arco equipado no player; mob atirador usa sempre) |
| `death` | `hurt` | morte; pode ter só o sul (vale para todas as direções) |

Outros nomes são ignorados (o script avisa). Camada sem uma animação mostra
a pose parada do `walk` durante ela.

### Receita (a1): armadura ou elmo novo (PixelLab)

Exemplo: item `steel_helmet` (já criado em `data/items.json`, ver
[Item equipável](#item-equipável)). Custo ≈ 36–56 gerações.

1. No PixelLab, crie o item no corpo base (troque a descrição):
   ```
   character_equipment(character_id="5c623572-6924-4f41-8df4-4c3e10168332",
       action="make_item", slot="head", name="steel_helmet",
       description="dark steel knight helmet with a narrow visor",
       estimate=true)
   ```
   - `slot`: `head` (elmo), `top` (armadura/manto), `bottoms`, `shoes`,
     `hair`…
   - `name` **igual ao `item_id`**: o nome da sheet sai dele
     (`plb_steel_helmet`).
   - Confira o preço, repita sem `estimate=true` e espere com
     `wait_for_jobs`.
2. Vista o item em **todas** as animações do corpo (os IDs de grupo estão
   na tabela acima; `get_character` lista todos):
   ```
   character_equipment(character_id="5c623572-…", action="dress_animation",
       animation_group_id="<grupo>", item_ids=["<id do item>"], estimate=true)
   ```
   Uma chamada por animação: `walk`, `slash2`, `cast2`, `death` e `shoot`
   (o `shoot` só é obrigatório em item que o Paladino usa — sem ele a
   camada fica parada durante o tiro).
3. Confira no site/`action="show"` se o item ficou bom em cada direção.
4. Baixe o ZIP do outfit (traz o corpo e **todos** os itens):
   `https://api.pixellab.ai/mcp/characters/5c623572-6924-4f41-8df4-4c3e10168332/outfit`
   (sem login).
5. Monte as sheets:
   ```powershell
   python tools/build_pixellab.py --outfit outfit.zip plb
   ```
   Recria `plb_base` e **todas** as `plb_*` (incluindo as armas desenhadas
   em código) com o mesmo quadro e o pé alinhado. Se aparecer
   `aviso: item '...' sem as animações [...]`, falta um `dress_animation`.
   Logo depois, limpe de novo o cabelo (o build remonta o `plb_hair` sem
   essa correção):
   ```powershell
   python tools/fix_sheets_v6.py hair
   ```
   Confira com `git status assets/chars` que só mudaram as sheets
   esperadas (+ `plb_hair` idêntico ao commitado).
6. Em `data/appearance.json` → `items`:
   ```json
   "steel_helmet": {"pl": ["plb_steel_helmet"]}
   ```
7. Importe (abra o editor ou `--import`), rode o `check_paperdoll.gd` e o
   `check_appearance_v6.gd` (ver [Validações](#rodar-as-validações-headless))
   e teste: F5 → equipe o elmo → ande, ataque, use magia e morra.
8. Commit com os PNGs, os `.png.import` e os `.json` de `assets/chars/`.

### Receita (a2): arma ou escudo novo (`pixellab_held.py`)

O PixelLab não faz item "de mão" com `make_item` (só com `take_apart`, caro
demais). Por isso armas, arcos, cajados e escudos são **pixel art escrita
em texto** dentro de `tools/pixellab_held.py` e colados na mão do corpo
quadro a quadro. Custo: **0 gerações**.

Como o script trata a arte (v6) — entenda antes de desenhar:
- A grade é desenhada **sem contorno**. O script gira a arma (16 direções,
  passos de 22,5°) e **só depois** põe o contorno escuro de 1 px em volta.
  Se você desenhar contorno na grade, ele sai dobrado. (Não existe mais a
  letra `o`/`OUTLINE` na paleta.)
- **Toda letra da grade precisa estar em `pal`** (menos `.`), senão o
  script para com `KeyError`. `G` = **empunhadura**: o pixel que fica na
  mão (pode ser 1 ou 2×2; ele é pintado com a cor `G` da paleta).
- A arma é desenhada **apontando para cima**; no golpe ela segue o
  antebraço sozinha (ângulo suavizado entre quadros).

**Exemplo 1 — espada** (`steel_sword`, já criada em `data/items.json`).
Em `tools/pixellab_held.py`, dentro de `WEAPONS = {...}`, cole (a chave é
o `item_id`):

```python
"steel_sword": {
    "kind": "sword",
    "pal": {"a": "#d6dbe0", "m": "#a0a7b0", "b": "#646a74", "w": "#ffffff",
            "d": "#8c9299", "k": "#50545c", "G": "#3e2c22", "e": "#4e3626", "p": "#8c9299"},
    "art": [
        "..w..",
        "..wb.",
        "..ab.",
        "..ab.",
        "..ab.",
        "..ab.",
        "..ab.",
        "..ab.",
        "..ab.",
        "..ab.",
        "kdddk",
        "..G..",
        "..e..",
        ".ppp.",
    ],
},
```

- `a`/`b` = lado claro/escuro da lâmina, `w` = brilho da ponta, `kdddk` =
  guarda, `e` = cabo, `ppp` = pomo. Todas as linhas com a **mesma
  largura** (aqui 5) deixam a grade fácil de ler.
- `kind`: `sword`, `axe`, `staff`, `bow` ou `shield` — define a mão (arco
  e escudo na esquerda, o resto na direita) e o ângulo parado (tabela
  `KINDS`: espada aponta para baixo ao andar; machado e cajado, para cima).

Os exemplos 2 e 3 são itens novos: crie `yew_bow` e `bronze_shield` em
`data/items.json` antes (ver [Item equipável](#item-equipável)).

**Exemplo 2 — arco** (`yew_bow`). O arco é a **madeira só**, vista de lado
(leste), barriga para a direita e empunhadura (`GG`) no meio. **Não
desenhe a corda**: ela é traçada pelo script entre a primeira e a última
linha (pixel mais à esquerda), com a cor **`s`** da paleta (obrigatória
em arco), e estica até a mão no `shoot`.

```python
"yew_bow": {
    "kind": "bow",
    "pal": {"w": "#7a5636", "l": "#4c3420", "t": "#cbbd9c", "s": "#bdb4a2", "G": "#30221a"},
    "art": [
        "t.....",
        ".ww...",
        "..wl..",
        "...wl.",
        "...wl.",
        "....wl",
        "....GG",
        "....GG",
        "....wl",
        "...wl.",
        "...wl.",
        "..wl..",
        ".ww...",
        "t.....",
    ],
},
```

(`t` = pontas, `w`/`l` = braço do arco claro/escuro, 2 px de grossura.)

**Exemplo 3 — escudo** (`bronze_shield`). Três desenhos: `art` (de
frente, sul), `back` (de costas, norte) e `side` — **vista 3/4** do leste
(oeste é espelho): coluna 0 = borda de trás, última coluna = borda da
frente, e a face aparecendo no meio. O script encosta o `side` na frente
do peito em cada quadro.

```python
"bronze_shield": {
    "kind": "shield",
    "pal": {"r": "#6a4a26", "R": "#c8964e", "w": "#a8743a", "v": "#865a2c",
            "b": "#e0c080", "G": "#e0c080", "y": "#4a3424", "z": "#3a2a1c", "t": "#2a1e16"},
    "art": [
        ".RRRRR.",
        "RwvwvwR",
        "rwvwvwr",
        "rwvbvwr",
        "rwbGbwr",
        "rwvbvwr",
        "rwvwvwr",
        ".rwvwr.",
        "..rrr..",
    ],
    "back": [
        ".rrrrr.",
        "rzyzyzr",
        "rzyzyzr",
        "rzyzyzr",
        "rttGttr",
        "rzyzyzr",
        "rzyzyzr",
        ".rzyzr.",
        "..rrr..",
    ],
    "side": [
        ".RR.",
        "rwvR",
        "rwvR",
        "rwvR",
        "rwbb",
        "rGbb",
        "rwvR",
        "rwvR",
        "rwvR",
        ".rr.",
    ],
},
```

(É o desenho do `wooden_shield` com outra paleta — o jeito mais seguro de
começar é copiar uma entrada existente do mesmo `kind` e trocar as cores.)

Depois:

1. Monte de novo as sheets com o ZIP do outfit (passo 4 da receita
   anterior; não precisa baixar outro se o corpo não mudou):
   ```powershell
   python tools/build_pixellab.py --outfit outfit.zip plb
   python tools/fix_sheets_v6.py hair
   ```
   A segunda linha refaz a limpeza do cabelo, que o build desfaz. Cada
   arma vira **uma sheet com duas camadas**: a da frente (z 40) e a
   `_back` (z −1, atrás do corpo: olhando para o norte, e no leste para a
   mão esquerda). Nome da sheet: `plb_<item_id>`.
2. `data/appearance.json` → `items` → `"steel_sword": {"pl": ["plb_steel_sword"]}`.
3. Importe, rode o `check_paperdoll.gd` e teste: F5 → equipe → olhe nas 4
   direções parado, andando, no golpe (espada/machado/cajado) ou no tiro
   (arco: a corda deve esticar até a mão) e na morte.
4. Ficou torto? Ajuste só a grade/paleta e rode o passo 1 de novo — é
   determinístico. Constantes de ajuste fino no topo do script:
   `HYSTERESIS` (quanto o ângulo "segura" antes de mudar),
   `STRING_MAX_PULL` (quanto a corda estica), `BOW_NORTH_CANT` (inclinação
   do arco no tiro para o norte), `SHIELD_SIDE_OVERLAP` (quanto o escudo
   de lado entra atrás do peito).

A posição da mão vem de `tools/pixellab_hands.json` (ombro, cotovelo e
pulso de cada braço em cada quadro, medidos com `estimate_skeleton` no
corpo nu). Só precisa medir de novo se o **corpo base** ganhar ou trocar
animações.

> O mesmo build aplica também os retoques de itens vestidos
> (`fix_worn_items`: gorro de couro sem abas, manto sombrio sem capuz) e
> apaga o risco acima da cabeça no tiro para o norte do `plb_base`
> (`fix_bare_shoot_north`). Nada disso gasta geração.

### Receita (b): mob ou NPC novo (PixelLab)

Exemplo: mob `ghoul`. Custo ≈ 5–15 gerações (na v7 parte 3, **≈ 10–12
por mob** — ver os custos reais logo abaixo).

1. No PixelLab, crie o personagem (`create_character`) com o tamanho pelo
   **porte** — o quadro final fica maior que isso, mas a arte ocupa ~o
   tamanho pedido:

   | Porte | Tamanho | Exemplos atuais |
   |---|---|---|
   | pequeno / humano | 32 px | rato, aranha, morcego, slime, goblin, esqueleto, NPCs |
   | grande | ~40 px | orc, xamã orc, troll |
   | chefe / enorme | até 48 px (≤ 1,5 tile) | Troll das Cavernas, Guerreiro Esqueleto, Necromante |

   - **Quadrúpede** (lobo, rato): `body_type="quadruped"` + um template de
     animal.
   - Corpo nada humano (aranha, morcego, slime): siga as dicas do
     `create_character` (desenhar e rotacionar com `mode="pro"`/Pro Flash,
     usando um personagem pronto como referência de estilo).
2. Crie as animações com os [nomes certos](#nomes-das-animações), só sul,
   norte e leste:
   - mob: `walk`, um ataque — `slash` (corpo a corpo), `shoot` (arqueiro)
     ou `cast` (conjurador) — e `death` (só sul basta);
   - NPC: só `walk` (eles quase não andam).
3. Baixe o ZIP: `https://api.pixellab.ai/mcp/characters/<id>/download`.
4. Gere a sheet:
   ```powershell
   python tools/build_pixellab.py ghoul.zip pl_mob_ghoul
   ```
   (NPC: `pl_npc_<npc_id>`.) Cria `assets/chars/pl_mob_ghoul.png` e `.json`.
5. Em `data/appearance.json` → `mobs` (ou `npcs`):
   ```json
   "ghoul": {"native": true, "layers": ["pl_mob_ghoul"]}
   ```
   O cadáver (último quadro da `death`), a placa de nome no topo da arte e
   o pé no tile saem sozinhos do manifesto.
6. Importe e teste (F5 / `check_journey_v5.gd`). Registre em
   `assets/CREDITS.md`.

> ⚠️ **Regerou um mob que o `fix_sheets_v6.py` corrige** (lobo, esqueleto,
> Guerreiro Esqueleto, aranha, morcego)? Tire o id do `FIXES` do script —
> senão, ao rodá-lo, ele volta a gravar a versão **antiga** corrigida por
> cima da nova. Ver a [receita (b2)](#receita-b2-retocar-uma-sheet-ou-ícone-por-código-fix_sheets_v6py).

Ids compostos herdam do "parente": `skeleton_archer` sem entrada usa a de
`skeleton`. Sem entrada nenhuma, o mob cai no sprite estático ou no
retângulo colorido — nada quebra.

#### Custos reais da v7 parte 3 (12 mobs de bioma, 133 gerações)

| Agente | Mobs | Gerações | Por mob |
|---|---|---|---|
| N1 | Guerreiro e Xamã Presa-Rubra, Árvore Apodrecida, Bandoleiro, Javali Selvagem, Saqueador das Dunas | 63 | ≈ 10,5 |
| N2 | Múmia, Escorpião Gigante, Yeti, Espectro Gélido, Golem de Magma, Horror do Vazio | 70 | ≈ 11,7 |

O que funcionou (use como modelo para um mob novo):

- **Personagem**: `create_character` (v3) para humanoides de 32/48 px;
  **Pro Flash** (`create_character_pro_flash`) para corpos estranhos
  (escorpião, horror). Quadrúpede com template de animal (o Javali usou
  `bear`).
- **Animações** em **pixminimax** (mais barato): `walk` pelo template
  `walking`; ataque (`slash` ou `cast`) e `death` custom; só sul, norte e
  leste (oeste = espelho); `death` só no sul basta. Faça `estimate=true`
  antes de cada lote.
- **Retoque por código em vez de regerar**: quadros de magia cortados,
  manchas soltas e transparência foram consertados no
  `tools/build_mobs_v7_n2.py fix` (0 gerações) — rode-o **depois** do
  `build_pixellab.py`; a marca `"v7_n2_fix"` no manifesto evita retocar
  duas vezes. Se um walk lateral sair ruim, dá para trocar só a direção
  (o Golem de Magma usa o walk sul do v3 e o leste/norte de um grupo
  pixminimax: mova `animations/walkpm/<dir>` para `animations/walk/<dir>`
  na pasta do ZIP antes do build).
- **Ícone do material por código** (0 gerações): mapa de gradiente ou
  recolor de um ícone parecido da v5 (`build_mobs_v7_n2.py icons`,
  `tools/build_mobs_v7_n1_icons.py`).
- **Defeitos que sobraram** (aceitos por custo; ver o roadmap): xamã perde
  o cajado no cast lateral, rastro no golpe oeste do bandoleiro, cadáver
  achatado do saqueador, javali de costas anda pouco, escorpião escuro na
  areia, golem de costas parece de frente. Confira esses pontos (sobretudo
  a direção norte e o cadáver) antes de aceitar um mob novo.

Depois da arte: entrada em `data/mobs.json` com o `level` base ([Mob
novo](#mob-novo), [level base](#ajustar-o-level-base-de-um-mob)),
`appearance.json` (`native`), material em `items.json` com loot fixo, e
[colocar no bioma](#colocar-um-mob-num-bioma-biome_mobs--spawn_min).

### Receita (b2): retocar uma sheet ou ícone por código (`fix_sheets_v6.py`)

Antes de gastar gerações para consertar um detalhe (cor errada, tamanho,
um quadro fraco), tente por código. Na v6 o `tools/fix_sheets_v6.py`
corrigiu sem gerar nada: lobo grande demais (reduzido de quadro 76 → 60
px), esqueleto avermelhado (troca de paleta), capa saturada e walk sul
duro do Guerreiro Esqueleto, bote da aranha, perfil do morcego, pixels
brancos soltos no cabelo do player, arcos finos nos ícones e o ícone do
Escudo Arcano. Custo: **0 gerações**.

Como ele funciona:
- A **entrada é sempre a versão original no git**:
  `git show <SRC_REV>:assets/chars/<id>.png` (e o `.json`), com
  `SRC_REV = "3c14878"` (as sheets da v5). A saída sobrescreve
  `assets/chars/<id>.png/.json` (ou o ícone em `assets/sprites/`). Por
  isso rodar de novo dá **o mesmo resultado** — não acumula correção em
  cima de correção.
- Cada correção é uma função `fix_<id>()` registrada no dicionário
  `FIXES`. O manifesto corrigido ganha `"v6_fix": "<o que foi feito>"`.

Rodar (na raiz do projeto, precisa de Python + Pillow e do git):

```powershell
python tools/fix_sheets_v6.py              # todas
python tools/fix_sheets_v6.py wolf bat     # só algumas (ids sem o prefixo pl_mob_)
python tools/fix_sheets_v6.py hair         # cabelo do player (plb_hair)
python tools/fix_sheets_v6.py icons        # ícones de arco e Escudo Arcano
& $godot --headless --path . --import
```

Para **acrescentar** uma correção (ex.: clarear o `pl_mob_goblin`):

1. Escreva `def fix_goblin() -> None:` copiando uma parecida — a do
   `skeleton` é o modelo de troca de paleta: `img, man = load("pl_mob_goblin")`,
   `recolor(img, fn)` (`fn` recebe `(r, g, b)` e devolve a cor nova ou
   `None` para manter) e `save("pl_mob_goblin", img, man, "nota")`. Para
   mexer quadro a quadro use `map_frames(img, man, fn, ["slash"])`
   (`fn(quadro, anim, direção, coluna)` devolve o quadro novo).
2. Registre em `FIXES`: `"goblin": fix_goblin,`.
3. Se a sheet já mudou depois do `SRC_REV` (foi regerada), a entrada do
   git estaria velha: troque o `SRC_REV` para um commit que tenha a sheet
   atual **antes** de qualquer correção.
4. Rode `python tools/fix_sheets_v6.py goblin`, importe e confira no jogo
   (F5) e no `check_journey_v5.gd`. Commit com PNG e JSON.

⚠️ Cuidados:
- **Regerou no PixelLab** um mob/ícone que está no `FIXES`? Tire o id de
  lá (ou troque o `SRC_REV` e revise a correção). Senão a próxima
  execução sem argumentos grava a versão antiga por cima.
- **`hair` depois de todo `build_pixellab.py --outfit`**: o build remonta
  o `plb_hair` a partir do ZIP, sem a limpeza. Se o cabelo for regerado
  de verdade no PixelLab, troque o `SRC_REV` antes (senão volta o cabelo
  antigo) e refaça as faixas de cor do criador (receita (d)).

### Receita (b3): variante de mob por código (`build_variants_v7.py`)

Um mob "novo" recolorindo um existente (Lobo → Lobo da Neve), **0
gerações**. Mesma silhueta e animações da base; muda a cor, os stats, o
nome e o material. Exemplo: `swamp_spider` (aranha do pântano, base
`spider`).

1. Em `tools/build_variants_v7.py`, no dicionário `VARIANTS`, copie a
   entrada de uma variante da mesma base (ex.: `sand_spider`) e troque o
   id, o nome, as cores e o material:
   ```python
   "swamp_spider": {
       "base": "spider", "biome": "forest", "name": "Aranha do Pântano",
       "groups": [
           Group("corpo", [(0.24, "#2c3a1c"), (0.40, "#4f6a30"), (0.51, "#7d9a4e")],
                 hue=(0, 40), sat=(0.25, 0.6), lum=(0.24, 0.6)),
           # ... (copie os outros grupos da sand_spider e troque as cores)
       ],
       "mods": {"hp": 1.05}, "color": [0.35, 0.5, 0.25, 1.0],
       "mat": {"id": "swamp_spider_silk", "base": "spider_silk", "name": "Seda do Pântano",
               "description": "…", "ramp": [(0.06, "#1b2414"), (0.5, "#7d9a4e"), (0.8, "#d6e6b0")]},
   },
   ```
   - `groups`: quais cores da base trocar (faixas `hue`/`sat`/`lum` em
     HSV — copie as da variante parecida, que já acham a pelagem, o osso
     etc.) e a **rampa** nova (pares luminância → cor, do escuro ao
     claro). Contorno e sombras são mantidos sozinhos.
   - `biome`: define o `level` base (meio da faixa: floresta 10,
     planícies 22, deserto 37, neve 55, cataclismo 85 — `BIOME_LEVEL`).
   - `mods`: multiplicadores de `hp`, `dmg`, `xp`, `speed` (e `defense`
     somada) aplicados **depois** da escala pela fórmula. É aqui que se
     balanceia uma variante — não edite os números direto no
     `mobs.json`: a próxima execução sobrescreve.
   - `"rank": "elite"` se for elite (veja `ice_troll`).
   - `mat`: material novo (ícone recolorido a partir do ícone `base`).
2. Rode só a nova, com prévia, e importe:
   ```powershell
   python tools/build_variants_v7.py swamp_spider --preview=C:/temp/prev
   & $godot --headless --path . --import
   ```
   Grava `assets/chars/pl_mob_swamp_spider.png/.json`, o ícone
   `assets/sprites/items/swamp_spider_silk.png` e as chaves novas em
   `mobs.json`, `appearance.json` e `items.json` (`--no-data` = só as
   imagens). Abra a prévia (base × variante, ampliada) e ajuste a rampa
   até ficar bom.
3. Para a checagem testar a variante, acrescente `"swamp_spider":
   "spider"` no `VARIANTS` do `tools/check_mobs_v7_v.gd` (ela confere
   silhueta igual, cores diferentes, ataque, morte, cadáver e loot) e
   rode-a.
4. [Coloque no bioma](#colocar-um-mob-num-bioma-biome_mobs--spawn_min).

⚠️ A entrada é a sheet base **do git** em `SRC_REV = "0564d68"`. Se a base
for regerada/corrigida depois, troque o `SRC_REV` para um commit com a
sheet nova, senão a variante continua saindo da antiga.

### Receita (c): ícone novo (32×32)

Exemplo: ícone do item `steel_helmet` (ou da magia `chain_lightning`).
Custo ≈ 10 gerações por lote de até 64 candidatos — junte vários ícones
num lote só.

1. No PixelLab, use `create_1_direction_object` com vista `sidescroller`,
   tamanho **32 px**, uma descrição por item. Comece a descrição pela mesma
   base usada nos ícones atuais (estilo medieval sombrio, fundo
   transparente, contorno escuro) para manter paleta e estilo.
2. Escolha o melhor candidato e salve o PNG **32×32, fundo transparente**,
   sem redimensionar:
   - item: `assets/sprites/items/<item_id>.png`
   - magia: `assets/sprites/spells/<spell_id>.png`
   O `SpriteLookup` acha pelo id; não precisa editar JSON.
3. Itens da mesma família (ex.: cajado de carvalho × arcano) precisam ser
   distinguíveis à primeira vista (cor/forma).
4. Importe (editor ou `--import`) e registre em `assets/CREDITS.md`
   (seção "Ícones (rodada v5)").

> Desde a v6 o `tools/build_assets.py` **não mexe** nos ícones (só nos
> sprites DCSS de reserva e projéteis), e os scripts de ícones da v3 foram
> apagados. Mas o `fix_sheets_v6.py icons` regrava os 4 ícones de arco e o
> `arcane_shield` a partir da versão antiga do git: se trocar um desses
> ícones, tire-o do `fix_icons` (ou não rode `icons`).

### Receita (d): cor nova no criador de personagem

As cores da tela de seleção vêm de `data/character_options.json`; o jogo
recolore por shader (`assets/shaders/palette_swap.gdshader`), sem arte
nova. Custo: **0 gerações**. Exemplo: um cabelo **Ruivo-escuro**.

1. Em `data/character_options.json` → `options` → `hair`, copie uma opção
   e troque `id`, `name`, `swatch` e a rampa:
   ```json
   {"id": "ruivo_escuro", "name": "Ruivo-escuro", "swatch": "#7e3420",
    "ramps": {"plb_hair": ["#401810", "#5a2214", "#7e3420", "#9c4a30"]}}
   ```
   - `id`: snake_case, sem acento (vai para o save). `name`: o que aparece
     na tela. `swatch`: cor do quadradinho.
   - A rampa precisa ter **o mesmo número de cores** do `src` da regra da
     sheet (`rules.plb_hair.src` tem 4; `plb_base` 6; `plb_tunic` 6;
     `plb_pants` 4), **do escuro para o claro** — cada cor ocupa o papel da
     cor-chave original na mesma posição, então a sombra continua sombra.
     Tamanho errado = a cor é ignorada (aviso no console).
   - Pele: grupo `skin`, sheet `plb_base`. Roupa: grupo `outfit`, com
     rampa para `plb_tunic` **e** `plb_pants` (sem a de `plb_pants`, a
     calça fica com a cor original).
   - Opção com `"ramps": {}` = arte original (é o caso dos padrões).
2. Rode o jogo com um [save alternativo](#rodar-as-validações-headless) para
   cair na tela de seleção sem apagar o seu save:
   ```powershell
   & $godot --path . -- --save-path=C:/temp/teste_v6/
   ```
   (apague `C:/temp/teste_v6/` para ver a tela de novo). Escolha a cor e
   olhe a prévia girando; marque "Ver equipamento inicial" para ver com
   as peças.
3. Rode o `check_appearance_v6.gd` ([Validações](#rodar-as-validações-headless)):
   ele confere quantidades, rampas e se contorno, roupa de baixo e cinto
   continuam com a cor original.
4. Mudar o **padrão**: `defaults` no mesmo arquivo. Saves que tinham um id
   que você **apagou** caem no padrão sem erro.

⚠️ As `rules` (faixa HSV de cada sheet: `hue`, `hue_width`, `sat`, `val`,
e as cores-chave `src`) foram medidas nas PNGs **atuais** de `plb_base`,
`plb_hair`, `plb_tunic` e `plb_pants`. Se alguma for **regerada** (ou o
`build_pixellab.py --outfit` mudar as cores), refaça a análise: liste as
cores opacas da sheet, ache a faixa que pega só a pele/cabelo/tecido e
escolha 4–6 cores-chave do escuro ao claro; depois rode o
`check_appearance_v6.gd`, que **acusa vazamento** (shader pintando
contorno, roupa de baixo ou cinto). Mudou a conta do shader? Mude também
a emulação no check.

### Histórico: LPC (removido na v5)

Da v3 até o início da v5 os personagens eram montados com camadas do LPC (Liberated
Pixel Cup, CC-BY-SA/GPL) geradas por `tools/build_lpc.py` em
`assets/lpc/`. Na v5 toda a arte virou PixelLab e, por decisão do usuário,
o LPC foi **removido** do projeto (assets, script e campos `layers` dos
itens). Se precisar consultar, está no histórico do git (antes da rodada v5).

## Ajustar a escala de um mob ou personagem

Desde a v4 os personagens cabem em **~1 tile** (32 px); chefes e trolls
chegam a ~1,5 tile.

1. **Personagem PixelLab (`native`)**: é desenhado **1:1**, então o tamanho
   é o da arte. Para mudar, **gere de novo no tamanho certo** (32 px
   pequeno/humano, ~40 px grande, até 48 px chefe — ver
   [receita (b)](#receita-b-mob-ou-npc-novo-pixellab)). O campo `"scale"` da
   entrada no `appearance.json` ainda multiplica o tamanho, mas qualquer
   valor diferente de 1 **distorce os pixels** — evite.
   - **Não passe de ~1,5 tile** (48 px de arte): o corpo invade os tiles
     vizinhos, a placa de nome fica longe e o golpe parece "errar".
   - O pé vem do `foot` do manifesto; a placa de nome, do topo real da arte;
     o corpo no chão (loot), do último quadro da `death`. Tudo sozinho.
2. **Mob sem sheet PixelLab** (sprite estático em `assets/sprites/mobs/`):
   `data/mobs.json` → `visual.body_size`. Escala do sprite = maior lado
   ÷ 28, limitada entre 0,7 e 1,4. Ex.: `[22, 28]` → 28 ÷ 28 = 1,0.
   (O `body_size` também é a colisão, limitada a 26 px.) O divisor geral
   fica em `data/appearance.json` → `defaults.scale.static_div` (maior =
   menores). O `defaults.scale.lpc` que está ali é resto do LPC e não
   afeta mais nenhum personagem.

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
3. **No mapa**. Desde a v7 parte 2 a cidade está no mundo **gerado**
   (`world_overworld.tscn`), então o NPC entra **no gerador**, não na
   cena: em `tools/build_overworld.gd`, constante `TOWN_NODES`, copie o
   bloco de um NPC e ajuste:
   ```
   [node name="Fisher" parent="." instance=ExtResource("2_npc")]
   position = Vector2(336, -144)
   npc_id = "fisher"
   npc_name = "Pescador"
   dialogue_id = "fisher_greet"
   shop_id = "fisher_shop"
   ```
   - `npc_name` aparece acima dele; sem `shop_id` se não vende.
   - Posição num lugar livre **dentro dos muros**, **no centro de um
     tile** (`célula × 32 + 16` — ver [Centro do
     tile](#posicionar-no-centro-do-tile-npc-spawner-baú)). O NPC bloqueia
     o tile dele: deixe espaço para o player chegar ao lado. Acrescente a
     mesma posição na lista de NPCs de `_compute_walk_and_reach` (o
     gerador usa essa lista para não pôr nada no tile dele).
   - Rode o gerador ([Rodar o gerador](#rodar-o-gerador)). Numa dungeon
     (cena feita à mão), arraste `scenes/npcs/npc.tscn` para a raiz e
     preencha os mesmos campos no Inspector.
4. **Aparência**: sheet PixelLab + entrada `native` em `appearance.json`
   → `npcs` → `fisher` ([receita (b)](#receita-b-mob-ou-npc-novo-pixellab));
   sem ela, usa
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

### Pedidos simples de moradores

Para um único pedido de coleta ou abate, use `seamstress_thread` em
`data/quests.json` e `bastiao_lia_greet` em `data/dialogues.json` como modelo.
O campo `quest` na saudação aponta para a missão. O painel mostra `lines`
na oferta, acrescenta o botão de aceite, acompanha o progresso e mostra
`thanks` depois da entrega. Reserve esse formato para NPCs sem outras
ações após a entrega. Em `return_to`, informe o nome e o local do NPC
para o diário. Se o alvo estiver numa masmorra, indique seu ID em `marker_map`.

Em `data/world_layout.json`, use `npcs` e `at` para posições relativas a
um povoado ou `field_npcs` e `cell` para células absolutas do mundo.
Associe o ID à aparência, regenere o mapa e rode `tools/check_quests.gd`
com um diretório de save temporário.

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

## Ajustar a base do personagem e os kits (v9)

Desde a v9 **não há classes**: `data/classes.json` tem só a base
`adventurer` — `stats` (`max_hp`, `max_mana`, `max_stamina`,
`mana_regen_per_sec`, `stamina_regen_per_sec`), `stats_per_level`,
`melee_damage`, `attack_stamina_cost`, `loadout` (5 posições),
`primary_attack` (padrão do [ataque padrão](#ataque-padrão-novo-v8)),
`known_spells`, `starting_inventory` — e os **kits por skill**
(`skill_kits.<skill>`: `main` = `weapon`, `primary`, `spells`; `extra` =
`equipment` `{slot: item_id}` e `items`). A skill mais alta da criação dá
`main` + `extra`; a segunda só `extra`.

- "Classe nova" agora = [arquétipo novo](#arquétipo-novo) (só nome e
  perfil) + [ramo novo](#ramo-novo-na-árvore) (as habilidades).
- A aparência do player continua em `data/appearance.json` → `classes`
  (a entrada `knight` é o boneco de todos).
- Rode `check_skills_v9.gd` ao mexer aqui.

## Adicionar um sprite estático

Para ícones, projéteis e mobs/NPCs **sem** sheet PixelLab. O jogo procura
o PNG pelo **id**; não precisa editar JSON nem cena. (Para gerar um ícone
novo no PixelLab, veja a [receita (c)](#receita-c-ícone-novo-3232).)

1. PNG **32×32 px** com fundo transparente (pixel art).
2. Salve com o nome **exatamente igual ao id**:

   | Para… | Salve em |
   |---|---|
   | mob sem sheet PixelLab | `assets/sprites/mobs/<mob_id>.png` (olhando para a esquerda) |
   | ícone de item | `assets/sprites/items/<item_id>.png` |
   | retrato de classe | `assets/sprites/player/<class_id>.png` |
   | NPC sem sheet PixelLab | `assets/sprites/npcs/<npc_id>.png` |
   | projétil | `assets/sprites/fx/<spell_id ou fx>.png` (apontando para a direita) |
   | ícone de magia | `assets/sprites/spells/<spell_id>.png` |

3. Volte ao editor (importa sozinho e cria o `.png.import`, que **vai para o
   git**) ou rode o import headless.
4. **Licença**: só arte sua ou com licença livre aprovada (CC0, CC-BY,
   CC-BY-SA/GPL com créditos). Registre a origem em `assets/CREDITS.md`.
   Não use sprites do Tibia nem de outros jogos comerciais.

> Os sprites DCSS de reserva (`mobs/`, `player/`, `npcs/`) e os projéteis
> (`fx/`) são gerados por `tools/build_assets.py`. Desde a v6 ele **não**
> toca nos ícones (`items/`, `spells/`) nem no atlas do mapa; rodá-lo de
> novo só regrava esses sprites de reserva.

## Mundo grande (overworld, v7 parte 2)

O mundo (`scenes/world/world_overworld.tscn` + `overworld_tiles.tscn`,
600 × 450 células) **não é editado à mão**: ele é **gerado** por
`tools/build_overworld.gd` a partir de `data/world_layout.json`. Para
mudar o mundo, edite o JSON (ou o gerador) e rode o gerador de novo.

> ⚠️ O gerador **sobrescreve** `world_overworld.tscn`,
> `overworld_tiles.tscn` e as regiões do mapa `overworld` em
> `data/regions.json` (as da Cripta e da Caverna ficam). Pintura feita no
> editor nessas cenas se perde. Faça commit antes de rodar.

### Rodar o gerador

No PowerShell, na pasta do projeto (o `$godot` como em
[Validações](#rodar-as-validações-headless)):

```powershell
& $godot --headless --path . --script res://tools/build_overworld.gd
& $godot --headless --path . --import
```

- Leva **~8 s**. É **determinístico**: o mesmo `world_layout.json` gera
  exatamente o mesmo mapa (`seed` no topo do JSON). Mudar a entrada pode
  mudar sorteios seguintes (decoração, posição de spawners) — veja o
  `git diff --stat`.
- 1ª execução sem `assets/tiles/biome_tiles.png`: o script cria um
  **placeholder** (cores chapadas), pede `--import` e sai; rode de novo.
- Opções (depois de `--`):
  - `--tileset` — regrava a source 1 (biomas) do `world_tileset.tres`, com
    a colisão lida de `assets/tiles/biome_tiles.json`;
  - `--placeholder` — regrava o PNG placeholder e sai (cuidado: apaga a
    arte real; volte com `git checkout -- assets/tiles/biome_tiles.png`);
  - `--preview=<pasta>` — salva um PNG do mapa inteiro (1 px por célula)
    e recortes 1:1 de uma cidade e de um vilarejo, para conferir sem abrir
    o jogo. Ex.: `... build_overworld.gd -- --preview=C:/temp/preview`.
- Depois: `check_overworld_v7.gd`, `check_tile_collisions.gd` e
  `check_regions_v7.gd` ([Validações](#rodar-as-validações-headless)).

### O `world_layout.json`

Coordenadas em **células globais** (célula = 32 px; o centro do Bastião
é `0, 0`; x cresce para leste, y para o **sul** — norte é y negativo). O
mapa vai de x −110..489 e y −230..219 (`origin` + `size`).

| Campo | O que é |
|---|---|
| `seed`, `size`, `origin`, `world_name` | semente, tamanho em células, célula do canto superior esquerdo, nome do mapa (toast) |
| `biomes.<id>` | `name`, `level` do bioma e `bands` (`road`/`wild`/`deep`; na cratera `pass`/`rim`/`core`) com `level [min,max]` e `tier` de cada faixa |
| `band_distance` | `road`: até N células da estrada (14); `wild`: até N (34); além = `deep` |
| `settlements` | `id`, `name` (placa e mapa-múndi), `type` (`city`, `port`, `ruin`, `village`), `biome`, `cell` (centro). O Bastião tem `town_block: true` |
| `camps` | acampamentos tribais: `id`, `name`, `biome`, `cell`, `level`, `tier`, `mob_pool` |
| `dungeons` | entradas reservadas: `id`, `name`, `biome`, `cell`, `map_id` (`dg_<id>`) |
| `roads` | pares de ids de assentamentos ligados por estrada (cidade–cidade = calçada) |
| `rivers` | polilinhas `[[x, y], …]` |
| `lakes` | `cell`, `r` (raio), `kind` (`lake`, `frozen`, `oasis`) |
| `crater` | `center`, `radius`, `ring` (espessura das montanhas), `core_radius`, `passes` (`id`, `name`, `dir` = direção a partir do centro) |
| `biome_mobs` | listas de `{mob_id, weight}` por chave `<bioma>_<faixa>`, `<bioma>_tribe`, `snow_ruin`, `cataclysm_pass/rim/core` |

**Lugares por bioma hoje** (para achar no JSON):

| Bioma | Cidades | Vilarejos | Acampamentos | Entradas |
|---|---|---|---|---|
| `forest` | `bastiao` | `musgo`, `corvos`, `lenhafria` | `presa_rubra`, `toco_podre`, `uivos` | `raizes`, `mina` |
| `plains` | `altarrubra`, `porto_bruma` (port) | `trigal`, `vau_sereno`, `moinho`, `ponte`, `cruz`, `campo_ossos` | — | `catacumbas`, `forte`, `farol` |
| `desert` | `solmorto` | `poco`, `oasis`, `duna`, `escorpiao`, `pedra_sol` | `chacais`, `lua_seca`, `cranio` | `tumba`, `ninho` |
| `snow` | `fortefrio`, `valgelo` (ruin) | `pinhal`, `nevasca`, `lareira` | — | `cripta_gelo`, `wyrm` |
| `cataclysm` | — | — | — | `coracao`, `abismo` |

### Novo assentamento (cidade, vilarejo, porto)

1. Em `settlements`, acrescente (escolha uma `cell` **dentro do bioma**:
   neve no norte, deserto no sul, floresta no oeste, planícies no
   centro/leste — veja o `--preview` — e longe de outros lugares; uma
   cidade ocupa ~37 × 29 células, um vilarejo ~23 × 19):
   ```json
   { "id": "brejo_negro", "name": "Brejo Negro", "type": "village", "biome": "forest", "cell": [-60, 20] }
   ```
   O gerador força chão firme do bioma declarado em volta, desenha muralha
   e casas (`city`/`port`/`ruin`) ou cerca e casas (`village`), cria a
   `SafeZone_<id>` (menos na `ruin`), a região segura `ow_safe_<id>`, a
   placa `Placa_<id>` e o nome no mapa-múndi.
2. Ligue-o por estrada em `roads`: `["bastiao", "brejo_negro"]` (sem
   estrada ele pode ficar inalcançável e a checagem acusa).
3. **Atualize a contagem esperada** em `tools/check_overworld_v7.gd` →
   `EXPECTED` (`"forest": [1, 4]` = 1 cidade, 4 vilarejos) — ela confere o
   número pedido no contrato.
4. Rode o gerador, o `--import` e as checagens. Teste: F5, `M` e vá até
   lá.

`type: "port"` põe cais no mar — o lugar precisa estar perto da costa
(leste ou sul). NPCs nas cidades novas ficam para a parte 5 (hoje é só
a placa).

### Nova estrada, rio ou lago

- **Estrada**: acrescente um par em `roads` (`["moinho", "trigal"]`). O
  traçado é calculado (A* que não passa por mar nem montanha e evita
  água; onde cruza rio/lago vira ponte de madeira). A distância até a estrada decide a faixa de level, então uma
  estrada nova **baixa o level** dos arredores dela.
- **Rio**: uma polilinha nova em `rivers`. **Lago**: `{ "cell": [x, y],
  "r": 5, "kind": "lake" }` (`frozen` = gelo, `oasis` = água do deserto).
- Rode o gerador e as checagens (alcance a pé e spawners em tile livre).

### Mudar a dificuldade de um bioma

Em `biomes.<id>.bands`, mude `level` e `tier` de cada faixa; em
`band_distance`, a largura das faixas. Acampamentos têm `level`/`tier`
próprios em `camps`. A ruína (nv 58–68, tier 4) está no gerador
(`_write_regions`). Rode o gerador (as regiões são reescritas) e o
`check_regions_v7.gd`.

### Mudar os mobs de um bioma (`biome_mobs`)

O mob de cada spawner é **sorteado na geração** a partir de
`biome_mobs` e fica gravado na cena (`mob_id`), junto com a chave da
lista (`metadata/mob_pool`). Para trocar:

1. Edite a lista, ex. mais lobos nos ermos da floresta:
   ```json
   "forest_wild": [{ "mob_id": "wolf", "weight": 5 }, { "mob_id": "spider", "weight": 2 }]
   ```
   Só ids que existem em `data/mobs.json` e **não são chefe** (a checagem
   recusa chefe). O peso é relativo (5 de 7 ≈ 71%).
2. Rode o gerador — **sem isso nada muda no jogo** (o JSON só é lido na
   geração).
3. `check_overworld_v7.gd` confere que todo spawner tem um mob da lista
   do seu pool.

O **level** não vem daqui: vem da região onde o spawner está (faixa do
bioma). Mob novo de bioma: veja a receita logo abaixo.

### Colocar um mob num bioma (`biome_mobs` + `spawn_min`)

Exemplo: pôr a `swamp_spider` nas profundezas da Floresta.

1. **Escolha o pool** (a chave da lista): `<bioma>_road|wild|deep`
   (distância da estrada), `forest_tribe`/`desert_tribe` (acampamentos),
   `snow_ruin` (Valgelo), `cataclysm_pass|rim|core` (cratera). A faixa de
   level de cada um está em `biomes`/`camps` do layout (ou na tabela do
   README → [Mobs por bioma](../README.md#mobs-por-bioma-v7-parte-3)).
   Escolha um pool cuja faixa combine com o `level` base do mob.
2. **Ponha na lista** com um peso (elites com peso menor):
   ```json
   "forest_deep": [
     { "mob_id": "wolf", "weight": 2 },
     { "mob_id": "swamp_spider", "weight": 2 },
     ...
   ]
   ```
   ⚠️ **A ordem conta junto com o peso**: a seed do gerador é fixa, então
   o mesmo número sorteado cai em outro mob se a ordem mudar. Em pool
   pequeno (poucos spawners), quem vem primeiro pode decidir quem aparece.
   Depois de gerar, confira quantos saíram:
   ```powershell
   (Select-String -Path scenes/world/world_overworld.tscn -Pattern 'mob_id = "swamp_spider"').Count
   ```
   Se saiu pouco, suba o peso ou mova o mob para cima na lista e gere de
   novo.
3. **Pool com poucos spawners?** Use `spawn_min` (mínimo de spawners por
   pool) no `world_layout.json`:
   ```json
   "spawn_min": { "cataclysm_core": 10, "cataclysm_pass": 6, "forest_deep": 12 }
   ```
   O gerador completa o que falta **depois** de todos os outros, com um
   RNG próprio (seed + 7) — os spawners que já existiam não mudam de
   lugar. Se não houver espaço, aparece o aviso
   `spawn_min: <pool> ficou com N de M`.
4. **Gere o mundo de novo** ([Rodar o gerador](#rodar-o-gerador)) — sem
   isso nada muda no jogo.
5. Rode `check_overworld_v7.gd`, `check_tile_collisions.gd` e a
   [simulação de balanceamento](#rodar-a-simulação-de-balanceamento-sim_balance_v7gd)
   para ver se o mob cabe na faixa.
6. Teste jogando: modo de teste, **F12** (godmode) e teleporte com o
   **botão direito** no mapa-múndi (README → "Testar a v7 parte 3").

### Rodar a simulação de balanceamento (`sim_balance_v7.gd`)

Mostra, sem abrir o jogo, se cada mob de cada pool está forte ou fraco
demais para um player do mesmo level. Rode depois de mexer em
`mobs.json`, nos `mods` das variantes, em `biome_mobs` ou na fórmula do
`enemy.gd` (com `$godot` e `$qa` como em [Rodar as validações
headless](#rodar-as-validações-headless), `APPDATA` isolado):

```powershell
& $godot --headless --path . --script res://tools/sim_balance_v7.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"
```

Saída: uma linha de **skill estimado** por level e uma tabela
`| pool | nv | mob | rank | HP | dano/cd | cav: … | mago: … |`. Em cada
lado: HP do player, golpe que ele leva, golpes para morrer, tempo para
morrer (s), tempo para matar o mob (s) e a **margem** (morrer ÷ matar).

- **Margem > 1**: o player vence 1 × 1 sem curar. Mobs normais devem
  ficar acima de 1 para o cavaleiro; elites podem ficar entre 0,5 e 1
  (pedem poção).
- No fim, o cataclismo contra cavaleiros **nv 55 e 65**: lá a ideia é
  **perder** (proibitivo abaixo da faixa).
- Alertas (`FALHOU: …`, sai com código 1): cavaleiro com margem < 1 num
  normal (< 0,5 num elite) do mesmo level; coração da cratera vencível na
  média por um nv 55; borda com todos os mobs vencíveis por um nv 55.
  Fim sem problema: `sim_balance_v7: 0 alerta(s)`.
- Para ajustar: variante → `mods` no `build_variants_v7.py` e rode-o de
  novo; mob novo → `attack_damage`/`max_hp` no `mobs.json` (valem no
  `level` base). O mago sai mais frágil que o cavaleiro; no cataclismo
  isso é uma pendência conhecida.

### Novo bioma

Bioma **não** é só JSON: a posição de cada bioma está no código do
gerador. Passos:

1. `tools/build_overworld.gd`: acrescente o id em `BIOMES` e no `enum B`;
   em `_compute_terrain`, a regra de onde ele fica (hoje: `v < 125 + ruído`
   = neve, `v > 320` e `u < 430` = deserto, `u < 205` = floresta, resto =
   planícies, distância da cratera = cataclismo); em `_land_ground` os
   tiles do chão, em `_road_tile` os da estrada e em `_style` os de
   muralha/casa/rua.
2. `data/world_layout.json`: o bloco em `biomes` (nome, level, `bands`) e
   as listas `<bioma>_road/wild/deep` em `biome_mobs`.
3. Arte: tiles novos no atlas (ver [Trocar a arte dos
   biomas](#trocar-a-arte-dos-biomas-build_biome_tilespy)).
4. `scenes/ui/world_map.gd` → `BIOME_NAMES`; `tools/check_overworld_v7.gd`
   → `EXPECTED`; lendários do bioma, se houver (`"biome"` em `items.json`).
5. Rode o gerador e todas as checagens.

### Mudar a cidade inicial (Bastião do Carvalho)

O Bastião é a cidade da v6 copiada célula a célula. A fonte continua em
`tools/build_town_tiles.gd` → `scenes/world/town_tiles.tscn`:

1. Mude a cidade no `build_town_tiles.gd` (ou pinte `town_tiles.tscn` no
   editor) e rode `& $godot --headless --path . --script
   res://tools/build_town_tiles.gd`.
2. **Depois rode o `build_overworld.gd`** para copiar a cidade nova para
   o mundo.
3. Se rodou `build_town_tiles.gd -- --tileset`, o TileSet foi recriado
   **só com a source 0**: rode `build_overworld.gd -- --tileset` para pôr
   a source 1 (biomas) de volta.

Os **nós** da cidade (NPCs, ervas, escadas da Cripta/Caverna, spawn
points, `SafeZone` dos muros) e os 21 spawners das clareiras estão nas
constantes `TOWN_NODES` e `TOWN_SPAWNERS` do `build_overworld.gd` (texto
de `.tscn` e lista `[nome, posição px, mob_id]`). Para **mudar/acrescentar
um NPC** no Bastião, edite `TOWN_NODES` (copie um bloco `[node
name="..." parent="." instance=ExtResource("2_npc")]`) e, se a posição
mudar, a lista de NPCs que bloqueiam tile em `_compute_walk_and_reach`.
A placa com o nome fica em `TOWN_SIGN_CELL`.

### Abrir uma entrada de dungeon (parte 4)

Feito na v7 parte 4 para as 11 entradas: o `MapExit` `Dungeon_<id>` abre
sozinho quando o `target_map` existe em `WorldManager.MAPS`, e o gerador
do overworld cria o ponto de volta `FromDungeon_<id>` uma célula ao sul da
escada. Para uma dungeon **nova** gerada, siga a receita abaixo; para uma
feita à mão, [Novo mapa ou dungeon](#novo-mapa-ou-dungeon) + registrar em
`MAPS` + uma entrada em `dungeons` do layout.

### Dungeon nova por bioma (gerador `build_dungeons_v7.gd`, v7 parte 4)

As 11 dungeons dos biomas são **geradas**: não edite `world_dg_<id>.tscn`
nem `dg_<id>_tiles.tscn` à mão (o gerador sobrescreve). Para criar uma
nova, ex. `gruta` na Floresta:

1. **Dados** em `data/world_layout.json` → `dungeons`:
   ```json
   {"id": "gruta", "name": "Gruta dos Ecos", "biome": "forest",
    "cell": [-60, 30], "map_id": "dg_gruta",
    "level": [8, 11], "deep_level": [10, 13], "tier": 2,
    "boss": "raiz_mae", "boss_level": 14, "boss_tier": 3,
    "mobs": [{"mob_id": "bat", "weight": 3}, {"mob_id": "spider", "weight": 2}]}
   ```
   `cell` = célula da escada no overworld (em chão andável, longe de
   cidade); `level`/`deep_level` = faixas das salas comuns/fundas.
2. **Tema** em `tools/build_dungeons_v7.gd` → `THEMES` (copie um parecido,
   ex. `"raizes"`, e troque `seed`, `grid`, tiles de chão/parede, poças,
   decoração).
3. **Chefe**: use um que existe (como acima) ou crie um em
   `tools/build_bosses_v7.py` → `BOSSES` (base, level, nome, cor, escala,
   aura, lacaio, loot) e rode `python tools/build_bosses_v7.py <id>`
   (grava a sheet `pl_mob_<id>` e as chaves em `mobs.json`/`appearance.json`;
   0 gerações). Para arte nova de verdade, ver [Receita (b)](#receita-b-mob-ou-npc-novo-pixellab).
4. **Baú**: `data/chests.json` → `dg_gruta_reward` (copie um do mesmo
   tier; `items` para todos, `by_class` com `knight`/`mage`/`paladin`).
5. **Registrar**: `scripts/world/world_manager.gd` → `MAPS`
   (`"dg_gruta": "res://scenes/world/world_dg_gruta.tscn"`) e
   `tools/check_tile_collisions.gd` → `WORLDS`.
6. **Gerar** (PowerShell, `APPDATA` isolado):
   ```powershell
   & $godot --headless --path . --script res://tools/build_dungeons_v7.gd -- gruta
   & $godot --headless --path . --script res://tools/build_overworld.gd
   & $godot --headless --path . --import
   ```
   O 1º grava a dungeon e as regiões `dg_gruta*` em `regions.json`; o 2º
   abre a entrada no mundo (`Dungeon_gruta`) e cria o ponto de volta
   `FromDungeon_gruta`. Com `-- --preview=C:/temp/dg` o gerador salva um
   PNG de cada dungeon (1 px por célula) para conferir o formato.
7. **Checar**: `check_dungeons_v7.gd`, `check_tile_collisions.gd`,
   `check_overworld_v7.gd`. No jogo: teleporte até a célula, `E` na
   escada.

### NPC, loja e rota de viagem (v7 parte 5)

**NPC numa cidade/vilarejo do mundo** (o Bastião continua no
`TOWN_NODES` do gerador):

1. `data/world_layout.json` → `npcs` → lista do assentamento (chave = id
   do `settlements`):
   ```json
   {"id": "trigal_padeira", "name": "Padeira Rosa", "at": [3, -2],
    "dialogue": "trigal_padeira_greet", "shop": "trigal_padaria"}
   ```
   `at` = célula relativa ao centro do lugar (se não for andável, o
   gerador usa a livre mais perto dentro da zona segura e avisa no log).
2. **Aparência**: `data/appearance.json` → `npcs.trigal_padeira` — copie
   a entrada de um NPC do mesmo bioma (ela aponta para uma sheet
   `pl_npc_<papel>_<bioma>`). Para uma variante de cor nova, acrescente
   em `tools/build_npcs_v7.py` e rode `python tools/build_npcs_v7.py
   <variante>` (0 gerações).
3. **Diálogo**: `data/dialogues.json` → `trigal_padeira_greet` (com a
   escolha `{"label": "Mostre o que tem.", "action": "open_shop", "shop_id": "trigal_padaria"}` se
   tiver loja — ver [Condições e ações](#condições-e-ações-de-diálogo)).
4. **Loja**: `data/shops.json` → `trigal_padaria` (ver [NPC com
   loja](#npc-com-loja)).
5. Rode `build_overworld.gd` + `check_cities_v7.gd` +
   `check_tile_collisions.gd`.

**Rota de viagem** (bloco `travel` do `world_layout.json`):

- **Parada nova numa rede existente**: ponha o id do assentamento em
  `cart.stops` (ou `boat.stops`), o nome em `names` e um NPC com
  `"travel": "cart"` (ou `"boat"`) na lista `npcs` daquele lugar — o
  gerador põe as metas `travel_net`/`travel_stop` nele. O diálogo precisa
  da escolha `{"action": "travel_menu"}`.
- **Desembarque fora de cidade**: acrescente em `landings` (`id`, `name`,
  `biome`, `near` = célula aproximada na praia, `npc`) e o id em
  `boat.stops`; o gerador acha a célula andável na costa e põe o
  barqueiro e uma placa. `always_open` = destinos que não precisam ter
  sido visitados.
- **Preço**: `base + distância × per_cell` (arredondado a 5).
- Rode `build_overworld.gd`, `check_cities_v7.gd` e
  `check_overworld_v7.gd` (conta as placas dos desembarques).

### Regerar o overworld com as transições de bioma

As bordas entre biomas são duas camadas (`BlendEdges`, `BlendCorners`)
pintadas pelo `build_overworld.gd` com os tiles de `biome_blend.png`
(source 2 do TileSet). Se mudar a arte dos biomas (`build_biome_tiles.py`)
ou a máscara/prioridade das bordas (`tools/build_biome_blend.py`), refaça
**nesta ordem**:

```powershell
python tools/build_biome_blend.py                                   # 1) tiles de mistura (PNG + JSON)
& $godot --headless --path . --import                               # 2) o Godot importa o PNG novo
& $godot --headless --path . --script res://tools/build_overworld.gd  # 3) mundo + camadas de transição
& $godot --headless --path . --script res://tools/check_pending_v9.gd -- --save-path=$qa/
& $godot --headless --path . --script res://tools/check_overworld_v7.gd -- --save-path=$qa/
```

- Sem o passo 2 o gerador não acha a textura nova. Prioridade (quem
  "invade" quem): neve > gelo > deserto > terra rachada > mata fechada >
  floresta > planície — está no `build_biome_blend.py`.
- O gerador sobrescreve `world_overworld.tscn`, `overworld_tiles.tscn` e
  as regiões do mundo; chão, objetos, walkability e spawners não mudam
  com as transições (as camadas não têm colisão).
- A 1ª abertura do jogo depois de regerar refaz o cache em `user://cache/`
  (~0,85 s em vez de ~0,4 s). Normal.
- **Nunca** procure tiles do overworld nos nós da cena em runtime sem
  ignorar o grupo `tile_chunk` (pedaços do `TileStreamer`); leia das
  camadas mestras `Ground`/`Objects` (desligadas, mas com todos os dados).

### Trocar a arte dos biomas (`build_biome_tiles.py`)

`assets/tiles/biome_tiles.png` (8 × 9 tiles de 32 px, **source 1** do
TileSet) é montado por `tools/build_biome_tiles.py` a partir das fontes
PixelLab em `assets/tiles/src_biomes/` (com `.gdignore`): 15 tilesets
`ts_<nome>.png/.json` (`create_topdown_tileset` standard; usa só os tiles
"cheios") e 64 candidatos de objetos `objects/a_NN.png` (1 lote
`create_1_direction_object`). Mesmo método da v6 — ver [Trocar a arte dos
tiles](#trocar-a-arte-dos-tiles-pixellab-build_tiles_v6py).

```powershell
python tools/build_biome_tiles.py
& $godot --headless --path . --import
```

- O **layout é fixo** (`assets/tiles/biome_tiles.json`: nome →
  `[coluna, linha, colisão]`); o script confere que todo nome foi
  produzido. Trocar a arte **não** exige rodar o gerador do mundo (ele
  pinta por nome/coordenada).
- Terreno: gere um tileset standard (1 geração), salve como
  `src_biomes/ts_<nome>.png` + `.json` e aponte em `TERRAINS`
  (`"desert_sand": ("desert_cracked", "lower")` — o PixelLab às vezes troca
  `lower`/`upper`; confira olhando o PNG).
- Objeto: gere um lote (≈ 10 gerações, até 64 candidatos), salve em
  `src_biomes/objects/` e aponte o nome para o candidato em `OBJECTS`.
  Objetos têm fundo **transparente** e vão na camada `Objects` do mapa,
  por cima do chão.
- Tile novo (nome que não existe): o atlas 8 × 9 está **cheio** (72
  nomes do contrato). Aumente `rows` no `biome_tiles.json`, acrescente o
  nome na linha nova (`[coluna, linha, colisão]`, colisão
  `full`/`obj`/vazio), produza a imagem no script, rode
  `build_overworld.gd -- --tileset` (recria a source 1 com a colisão) e
  use o nome no gerador.
- Registre os ids PixelLab em `assets/CREDITS.md` → "Tiles de bioma (v7)".

## Novo mapa ou dungeon

Exemplo: uma dungeon `mine` (Mina). Todo mapa é uma cena
`scenes/world/world_<map_id>.tscn` com `game_map.gd` na raiz.

1. **Tiles** — duas opções:
   - **Gerar** (recomendado para dungeon): em `tools/build_dungeons.gd`,
     copie a entrada `crypt` de `DUNGEONS` com a chave `mine`: `scene`
     (`res://scenes/world/mine_tiles.tscn`), `root_name` (`MineTiles`),
     `size` (células), `seed`, `room_shape` (`rect` ou `ellipse`), `floor`
     e `wall` (`[[tiles], [pesos]]`, ver [Pesos dos tiles](#pesos-dos-tiles-de-uma-dungeon)),
     `torch_chance`, `corner_decor`,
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
     (não precisa de CollisionShape — ele cria). `Target Map` = `overworld`
     (era `town`, que ainda funciona como apelido),
     `Target Spawn` = `FromMine`, `Prompt` = `E para sair`,
     `Stairs Style` = `up`. O grupo `map_exit` é adicionado pelo script.
   - Spawners (seção [Spawner](#colocar-o-mob-no-mapa-spawner)), chefe e
     baú.
   - Salve como `scenes/world/world_mine.tscn`.
3. **Registre o mapa** (pequena mudança de código):
   - `scripts/world/world_manager.gd` → `MAPS`:
     `"mine": "res://scenes/world/world_mine.tscn",`
   - `tools/check_tile_collisions.gd` → `WORLDS`: acrescente o caminho.
4. **Entrada no mundo**: o overworld é gerado, então a entrada vai no
   **`data/world_layout.json`** → `dungeons` (`{ "id": "mine", "name":
   "Mina", "biome": "forest", "cell": [x, y], "map_id": "mine" }`) e o
   ponto de volta `FromMine` (`Marker2D`, grupo `spawn_point`) no gerador
   — passo a passo em [Abrir uma entrada de
   dungeon](#abrir-uma-entrada-de-dungeon-parte-4). (Entrada dentro do
   Bastião: acrescente o `Area2D` com `map_exit.gd` e o `Marker2D` em
   `TOWN_NODES`, como a `CryptEntrance`/`FromCrypt`.) Fora de `SafeZone`.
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
`crypt_tiles.tscn`, `cave_tiles.tscn` e (fonte do Bastião)
`town_tiles.tscn`.

> ⚠️ **Não pinte o `overworld_tiles.tscn`** (o mundo, v7 parte 2): ele é
> gerado e o próximo `build_overworld.gd` apaga a pintura. Mude o mundo
> pelo [gerador](#mundo-grande-overworld-v7-parte-2). Pintar o
> `town_tiles.tscn` funciona, mas só aparece no jogo depois de rodar o
> `build_overworld.gd` (ele copia a cidade).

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
     interior dos muros (`size` 1280×704, hoje em `TOWN_NODES` do
     `build_overworld.gd`). Se mudar a muralha, ajuste o `size` dela lá.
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

## Trocar a arte dos tiles (PixelLab, `build_tiles_v6.py`)

Desde a v6 o atlas `assets/tiles/world_tiles.png` (8×6 tiles de 32 px) é
**arte PixelLab** montada por `tools/build_tiles_v6.py` a partir das fontes
baixadas em `assets/tiles/src_v6/` (a pasta tem `.gdignore`: o Godot não
importa nada dali). O layout (nome do tile → coluna/linha) **não muda**,
então trocar a arte não exige repintar mapas nem refazer colisão.

| Fonte em `src_v6/` | O que é | Custo no PixelLab |
|---|---|---|
| `ts_<nome>.png` + `ts_<nome>.json` | tileset Wang `create_topdown_tileset`, modo **standard**, 32 px, sem transição — o script só usa os 2 tiles "cheios" (todo-`lower` e todo-`upper`) | **1 geração por tileset** (2 terrenos) |
| `objects/frame_NN.png` | 64 candidatos 32×32 de **um** `create_1_direction_object` (vista top-down) | ≈ 10 por lote |

Remontar o atlas (Python + Pillow; não precisa de rede):

```powershell
python tools/build_tiles_v6.py
& $godot --headless --path . --import
```

É determinístico (semente fixa): sem mudar nada, sai o mesmo PNG.

**Trocar a arte de um terreno** (ex.: grama mais variada):

1. No PixelLab, gere um tileset com `create_topdown_tileset` modo
   **standard** (1 geração; confira com `estimate=true`), 32 px, sem
   transição, com os dois terrenos em `lower_description` e
   `upper_description` (descreva o estilo: medieval sombrio, sem copiar
   outro jogo).
2. Baixe o PNG e o JSON de metadados do tileset (`get_topdown_tileset`
   mostra os links) e salve por cima dos antigos com o mesmo nome, ex.:
   `assets/tiles/src_v6/ts_grass_dirt.png` e `.json`. (Nome novo? Use
   `ts_<nome>` e aponte para ele em `TERRAINS`.)
3. Em `tools/build_tiles_v6.py`:
   - `TERRAINS`: `"grass": ("grass_dirt", "upper")` = o terreno `grass`
     vem do tile todo-`upper` desse tileset. **O PixelLab às vezes troca
     lower/upper** — olhe o PNG e corrija o lado aqui.
   - Em `build()`, `grade(..., sat=, val=, warm=)` ajusta saturação,
     brilho e um leve desvio de cor para casar com o resto; as variações
     `_1`/`_2` são detalhes pintados no meio do tile (`tufts`, `pebbles`,
     `cracks`, `moss`, `ripples`), sem mexer nas bordas — assim tudo
     continua emendando.
4. Rode o script, importe e olhe no jogo (F5). Rode o
   `check_tile_collisions.gd` (não deve mudar nada).
5. Registre o id do tileset novo em `assets/CREDITS.md` (seção "Tiles do
   mapa (rodada v6)") e faça commit das fontes junto com o atlas.

**Trocar um objeto** (árvore, baú, porta…): gere um lote
`create_1_direction_object` (vista top-down, 32 px, ≈ 10 gerações, até 64
candidatos — junte vários objetos num lote), salve os candidatos em
`src_v6/objects/frame_NN.png` e aponte o tile para o índice escolhido em
`OBJECTS` (ex.: `"chest": 37`). `SHADOW` diz quais objetos ganham sombra
no chão.

**Acrescentar um tile novo** (nome que ainda não existe): há 4 posições
livres na última linha do atlas (colunas 4–7 da linha 5). Precisa:
1. criar a imagem em `build()` e pôr o nome no `LAYOUT` do
   `build_tiles_v6.py`;
2. o mesmo nome e coordenada em `TILES` de `tools/build_town_tiles.gd`
   (com o tipo de colisão: `"full"`, `"obj"` ou nenhum) e, se for usado em
   dungeon, em `T` de `tools/build_dungeons.gd`;
3. recriar o TileSet: `& $godot --headless --path . --script res://tools/build_town_tiles.gd -- --tileset`.
   ⚠️ Esse comando **também regrava** `scenes/world/town_tiles.tscn`; se
   você editou a cidade à mão, desfaça só a cena depois:
   `git checkout -- scenes/world/town_tiles.tscn`.
4. (v7 parte 2) Esse TileSet novo sai **só com a source 0**: rode em
   seguida `& $godot --headless --path . --script res://tools/build_overworld.gd -- --tileset`
   para recolocar a source 1 (biomas) — sem ela o mundo fica sem chão
   fora do Bastião.

Ressalvas conhecidas (v6): tiles standard saem em vista **high top-down**
(os personagens são low top-down); não há transição entre terrenos (as
bordas são retas) nem autotile de parede; o `door_open` das casas mostra a
pedra da muralha. Ver o devlog.

## Pesos dos tiles de uma dungeon

As dungeons (`tools/build_dungeons.gd`, dicionário `DUNGEONS`) sorteiam o
chão e a parede de cada célula por **pesos**:

```gdscript
"floor": [["crypt_floor_0", "crypt_floor_1"], [3, 1]],
"wall": [["crypt_wall_0", "brick_gray_0", "brick_gray_1"], [6, 1.75, 0.25]],
```

- Cada tile sai com chance `peso ÷ soma dos pesos`. Ex.: a parede da
  Cripta é `crypt_wall_0` 75%, `brick_gray_0` ~22% e o nicho com caveira
  `brick_gray_1` ~3% (na v6 o QA baixou de 6/1/1 → 6/1,75/0,25: 166 → 38
  nichos).
- O sorteio gasta **um número aleatório por célula** seja qual for o
  peso. Então **mudar só os pesos mantém o mapa** (salas, corredores,
  tochas, colisão): só troca qual tile de parede/chão aparece em cada
  célula. Mudar `seed`, `rooms` ou `corridors` gera outro mapa.
- Caverna: `"floor": [["dirt_0", "dirt_1", "limestone"], [8, 3, 1]]` — o
  `limestone` no chão da caverna parece parede (ressalva da v6); para
  tirá-lo, baixe o peso dele para 0.

Depois de mudar, regenere a dungeon e confira:

```powershell
& $godot --headless --path . --script res://tools/build_dungeons.gd -- crypt
& $godot --headless --path . --script res://tools/check_tile_collisions.gd
```

⚠️ Isso **sobrescreve** `scenes/world/crypt_tiles.tscn` (perde edições
feitas à mão no editor). Faça commit antes; `git diff --stat` deve mostrar
só a cena da dungeon.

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
   Axes*). Botões já usados: A, B, X, Y, LB, RB, LT, RT, Back, Start,
   L3 (travar mira, v8), R3 (mapa) e Share/Misc1 (botão 15, minimapa,
   v8); **livres**: o botão Guide e as paletas traseiras (botões 16–19,
   nem todo controle tem). Com o jogo pausado (menus), LB/RB e `Q`/`E`
   já trocam de aba — ações que só valem com o jogo pausado podem
   repetir botões de jogo; nesse caso, ponha um prefixo e inclua-o na
   exceção do `_check_input_map` do `tools/check_controls_v8.gd` (hoje
   `ui_*` e `menu_tab_*`).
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

## Adicionar uma aba nova ao menu de personagem (v8)

O menu (`scenes/ui/character_menu.gd`) mostra uma aba para cada
**provedor** registrado. Uma aba nova (ex.: "Bestiário") precisa de 3
coisas:

1. **O id e o nome** em `character_menu.gd`: acrescente em `TAB_IDS` (a
   ordem da lista é a ordem das abas e do Q/E) e em `TAB_NAMES`:
   ```gdscript
   const TAB_IDS: Array[String] = ["inventory", "talents", "skills", "map", "quests", "bestiary"]
   const TAB_NAMES := { ..., "bestiary": "Bestiário" }
   ```
2. **O provedor**. Jeito mais simples (igual à aba Skills): um script que
   é o próprio conteúdo, criado pelo menu. Crie
   `scenes/ui/bestiary_tab.gd` (no Godot, com tabs):
   ```gdscript
   extends VBoxContainer
   ## Aba "bestiary" do menu de personagem.

   const TAB_ID := "bestiary"

   func _init() -> void:
       name = "BestiaryTab"
       size_flags_horizontal = Control.SIZE_EXPAND_FILL
       size_flags_vertical = Control.SIZE_EXPAND_FILL
       # monte os Labels/botões aqui

   # Obrigatório: o Control que vai dentro da aba.
   func get_tab_content() -> Control:
       return self

   # Opcional: chamado sempre que a aba aparece (atualize e ponha o foco
   # no primeiro botão para o controle navegar).
   func on_tab_shown() -> void:
       pass
   ```
   e registre no `_ready` do menu, junto das outras:
   ```gdscript
   register_tab("bestiary", (load("res://scenes/ui/bestiary_tab.gd") as GDScript).new())
   ```
   Se a aba já é um **painel que existe sozinho** (como o inventário), em
   vez disso o painel declara `const TAB_ID := "bestiary"`, faz
   `add_to_group("character_menu_tab")` no `_ready` e se registra com
   `CharacterMenu.instance().register_tab(TAB_ID, self)` (deferred) — o
   menu move o conteúdo dele para a aba. Veja `world_map.gd`
   (`_register_with_menu`, `attach_menu`).
3. **(Opcional) atalho**: crie a ação no Input Map (ver [ação de
   input](#adicionar-uma-ação-de-input-teclado--gamepad)) e acrescente em
   `SHORTCUTS` (`"toggle_bestiary": "bestiary"`). Sem atalho, a aba abre
   por clique ou Q/E / LB/RB.

Métodos opcionais do provedor (o menu só chama se existirem):
`attach_menu(menu)`, `can_show_tab() -> bool` (+
`tab_unavailable_reason() -> String`), `on_tab_shown()`,
`on_tab_hidden()`, `tab_cancel() -> bool` (Esc/B: true = a aba tratou)
e `tab_input(event) -> bool` (teclas próprias). Tabela completa em
`docs/architecture.md` → Menu de personagem (v8).

Cuidados:
- **Não pause** o jogo na aba: o menu já segura o `UIPause`.
- Não use `Q`, `E`, LB, RB, `Esc`/B nem os atalhos das outras abas dentro
  da aba — o menu os trata antes do `tab_input`.
- Para abrir a aba de outro lugar: `CharacterMenu.open_at("bestiary")`.
- Acrescente a aba no `tools/check_menu_v8.gd` (ex.: `open_at` devolve
  true e o conteúdo aparece) e na tabela do README.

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

# 1) Importar assets (PNGs novos, primeira vez após clonar, depois de trocar sprites/sheets)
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

# Pasta descartável para o save dos testes que jogam (5 a 10)
$qa = "$env:TEMP\tibialike_qa"
New-Item -ItemType Directory -Force $qa | Out-Null

# 5) Paper doll do player (v5): todo item tem "pl" e as sheets existem, slot
#    vazio usa a roupa padrão, trocar equipamento troca as camadas e todas
#    as camadas tocam o mesmo quadro. Rápido (segundos).
& $godot --headless --path . --script res://tools/check_paperdoll.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"

# 6) Jornada completa v5 (alguns minutos): as 3 classes jogam — andar,
#    atacar, magia, trocar equipamento, morrer, salvar/carregar, cidade →
#    cripta → caverna, placas de nome, cadáveres, saque, chefes e lacaios,
#    ícones nas telas. Recusa rodar no save padrão.
& $godot --headless --path . --script res://tools/check_journey_v5.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"

# 7) Criador de personagem (v6): opções de cor, padrão, shader só nas
#    camadas certas, contorno/roupa de baixo/cinto sem mudar de cor, tela
#    de seleção, salvar/carregar e save antigo (v1). Recusa o save padrão.
& $godot --headless --path . --script res://tools/check_appearance_v6.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"

# 8) Regiões e level (v7): regiões/faixas, escala dos mobs (tabela da
#    fórmula), loot por tier, bônus de level, aviso vermelho, F11, mobs
#    dos 3 mapas com o level da região. Recusa o save padrão.
& $godot --headless --path . --script res://tools/check_regions_v7.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"

# 9) Lendários (v7): esquema dos 15, ícone e camada, cada efeito num mob
#    de verdade (elemental, queimar, lentidão, roubo de vida, corrente,
#    passivos), único por save e save/load. Recusa o save padrão.
& $godot --headless --path . --script res://tools/check_legendaries_v7.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"

# 10) Integração v7 (QA): lendário caindo de chefe/mob real, corpo que
#     some devolve o lendário, save com lendário no corpo, save antigo,
#     aviso, magia de área com efeitos, venda na loja. Recusa o save padrão.
& $godot --headless --path . --script res://tools/check_v7_integration.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"

# 11) Mundo grande (v7 parte 2): layout do contrato, tamanho, atlas dos
#     biomas, tudo alcançável a pé a partir do spawn, regiões cobrindo o
#     mapa, spawners em tile livre e da lista certa, placas, entradas
#     "Em breve", Cripta/Caverna ida e volta, save v2 migrado.
& $godot --headless --path . --script res://tools/check_overworld_v7.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"

# 12) Desempenho (v7 parte 2): mapa sintético 600x450 com 400 spawners,
#     caminhada de ponta a ponta medindo o frame, dormência, índice de
#     regiões, minimapa, mapa-múndi e névoa.
#     OBRIGATÓRIO: --fixed-fps 60 ANTES do --script (sem ele a checagem
#     recusa e sai com código 1).
& $godot --headless --fixed-fps 60 --path . --script res://tools/check_perf_v7.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"

# 13) Mobs de bioma (v7 parte 3): cada mob novo/variante nasce por um
#     spawner, anima nas 4 direções, mostra o level na placa, ataca o
#     player (projétil nos conjuradores), morre, deixa cadáver 1:1 e loot
#     com o material. N1 = floresta/planícies/tribos, N2 = deserto/neve/
#     cataclismo, V = as 16 variantes por código.
& $godot --headless --path . --script res://tools/check_mobs_v7_n1.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"
& $godot --headless --path . --script res://tools/check_mobs_v7_n2.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"
& $godot --headless --path . --script res://tools/check_mobs_v7_v.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"

# 14) Simulação de balanceamento (v7 parte 3): imprime a tabela de cada
#     pool contra cavaleiro e mago do mesmo level; sai com 1 só se um
#     limite de sanidade falhar ("sim_balance_v7: 0 alerta(s)" = ok).
& $godot --headless --path . --script res://tools/sim_balance_v7.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"

# 15) HUD (v8): orbes, arco de vigor, linha de XP, level-up sem janela
#     (faixa + selo), selo abre os talentos, nada se sobrepõe e o
#     minimapa grande não cobre o HUD (1280x720 e 1920x1080).
& $godot --headless --path . --script res://tools/check_hud_v8.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"

# 16) Controles (v8): ataque padrão por classe, seletor, save/load,
#     Faísca/Flecha Simples/Golpe, travar mira (Tab e L3) e input map sem
#     teclas repetidas.
& $godot --headless --path . --script res://tools/check_controls_v8.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"

# 17) Menu de personagem (v8): atalhos, troca de aba, Esc/B, pausa, API,
#     inventário em lista com boneco, Skills, Missões, loja e saque.
& $godot --headless --path . --script res://tools/check_menu_v8.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"

# 18) Dungeons por bioma (v7 parte 4): as 11 dungeons — mapa, regiões,
#     população, chefe, baú, entrada e volta (FromDungeon_<id>).
& $godot --headless --path . --script res://tools/check_dungeons_v7.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"

# 19) Cidades (v7 parte 5): NPCs, lojas, carroça/barco (preço, só
#     visitados), confirmação de lendário, F8.
& $godot --headless --path . --script res://tools/check_cities_v7.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"

# 20) Skills (v9 S): fórmulas, pontos, criação, arquétipo, kit, sem trava
#     de classe, migração do save v3 -> v4.
& $godot --headless --path . --script res://tools/check_skills_v9.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"

# 21) Interface v9 (U): árvore livre, busca/filtro, aba Skills, selo.
& $godot --headless --path . --script res://tools/check_ui_v9.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"

# 22) Habilidades dos ramos físicos (T1) e mágicos (T2).
& $godot --headless --path . --script res://tools/check_abilities_v9_t1.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"
& $godot --headless --path . --script res://tools/check_abilities_v9_t2.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"

# 23) Integração v9 (QA): 5 builds jogando de verdade, portal, aliados,
#     save v3 -> v4. Falha com QUALQUER erro de script.
& $godot --headless --path . --script res://tools/check_v9_integration.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"

# 24) Simulação de balanceamento v9: 9 builds contra pools e chefes
#     ("0 alerta(s)" = ok).
& $godot --headless --path . --script res://tools/sim_balance_v9.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"

# 25) Pendências (noite da v9): tempos de carga com/sem streaming, cache,
#     placas, aviso, caminhos depois das transições, xamã, clique no HUD.
& $godot --headless --fixed-fps 60 --path . --script res://tools/check_pending_v9.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"
```

**Resultado na entrega da rodada noturna (2026-12-23)**, todos com 0
falhas: habilidades T1 181, T2 118, aparência 171, cidades 886, controles
81, dungeons 496, HUD 142, jornada 1474, lendários 445, menu 115, mobs N1
295 / N2 223 / V 498, overworld 227, paper doll ok, pendências 40, regiões
784, skills 258, colisões 0 em 14 mapas, interface v9 100, integração v7
52, integração v9 119, desempenho 55 (`--fixed-fps 60`), simulações v7 e
v9 sem alertas. Rode o 20–24 ao mexer em `stats.gd`, `perk_system.gd`,
`spell_caster.gd`, `data/perks/`, `data/spells/`, `scripts/abilities/`,
`scripts/allies/` ou `archetypes.json`/`classes.json`; o 18 ao mexer em
`build_dungeons_v7.gd`/`build_bosses_v7.py`/`dungeons` do layout; o 19 em
`npcs`/`travel`/lojas; o 25 em `tile_streamer.gd`, `world_manager.gd`,
`grid.gd`, `map_render.gd`, `nameplate_layer.gd` ou nas transições. Os
passos 19, 21, 23 e 25 também tiram screenshots sem `--headless` e com
`--shots=<pasta>`.

Os passos 15 e 17 também tiram **screenshots** se você rodar **sem**
`--headless` (abre uma janela) e passar `--shots=<pasta>` depois do `--`
— ex.: `& $godot --path . --script res://tools/check_menu_v8.gd --
--save-path=$qa/ --shots=$qa/shots/` (um print de cada aba em 1280×720;
o do HUD salva o normal, o level-up com pontos e o mapa grande, também em
1920×1080). Abra os PNGs para conferir o visual.

Os passos 5 a 17 imprimem `FALHOU: <o quê>` para cada problema e saem com
código 1 se algo falhar (0 = tudo certo). Na v8: controles 81 ok, menu 119
ok, HUD 0 falhas. Rode o 15 ao mexer no `hud.gd`/`hud.tscn`, minimapa ou
texturas do HUD; o 16 ao mexer em `player.gd`, `spell_caster.gd`,
`spells.json`/`classes.json` (ataques básicos) ou no Input Map; o 17 ao
mexer no menu, inventário, árvore, mapa-múndi, loja ou saque. Na entrega da v7 parte 3 todos
fecharam com **0 falhas**: jornada 1069 ok, aparência 171, regiões 784,
lendários 406, integração 52, mundo 197, desempenho 55, mobs N1 295, N2
223, variantes 498, simulação 0 alertas, paper doll ok e colisões 0. Rode
o 11 (e o 2) sempre que rodar o `build_overworld.gd` ou mexer em
`world_layout.json`, o 13 e o 14 ao mexer em mobs de bioma (`mobs.json`,
sheets `pl_mob_*`, `build_variants_v7.py`), o 12 ao mexer em `enemy_spawner.gd`,
`world_regions.gd`, `grid.gd`, minimapa ou mapa-múndi. Rode o 5 sempre
que mexer em `assets/chars/` ou na seção `items`/`classes` do
`appearance.json`, o 7 sempre que mexer em `data/character_options.json`,
no shader ou nas sheets `plb_base`/`plb_hair`/`plb_tunic`/`plb_pants`, o 8
ao mexer em `regions.json`, `loot_tiers.json`, `mobs.json` (level) ou no
`enemy.gd`, o 9 ao mexer em lendários/`item_effects.gd`, e o 6 + 10 antes
de dar uma rodada por terminada (com o 7).

> **Escrevendo uma checagem nova (`extends SceneTree`, `--script`)?** O
> arquivo compila **antes** dos autoloads existirem, então citar
> diretamente uma classe com `class_name` que usa autoloads (ex.:
> `ItemEffects`, `Stats`, `Enemy`) dá erro de parse. Carregue em runtime:
> `var IE: Script = load("res://scripts/combat/item_effects.gd")` e chame
> `IE.deal_hit(...)` — é o que as checagens da v7 fazem.

Para testar **jogando** (não headless) sem mexer no seu save, ver o README
→ "Testar sem mexer no seu save"; para ganhar ouro e pontos de talento na
hora, o README → "Modo de teste" (`data/debug.json`, F10; F11 sobe
`f11_levels` níveis).

Saída do passo 2 quando está tudo certo: uma linha por mapa
(`[res://scenes/world/world_overworld.tscn] N pontos checados (M spawners), 0
problema(s).`) e no fim `TOTAL: 0 problema(s) em 3 mapa(s).` Cada problema
aparece como `[<mapa>] PROBLEMA: <Nó> em (x, y) encosta no tile '<tile>'`
(ou "dentro de uma casa", "fora da área pintada", "spawner … dentro da zona
segura", "fora do centro do tile (sugestão: …)", "<A> e <B> no mesmo
tile") — mova o nó na cena `world_<mapa>.tscn` (ver [Centro do
tile](#posicionar-no-centro-do-tile-npc-spawner-baú)); no overworld,
corrija no gerador (`TOWN_NODES`/`TOWN_SPAWNERS` ou o layout) e gere de
novo.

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
  (fonte do Bastião), depois `... --script res://tools/build_overworld.gd`
  (o mundo inteiro, ~8 s — ver [Mundo grande](#mundo-grande-overworld-v7-parte-2))
  e `... --script res://tools/build_dungeons.gd` (dungeons; passe
  `-- crypt` ou `-- cave` para gerar só uma).
- Regenerar arte: personagens → [Aparência (PixelLab)](#aparência-dos-personagens-pixellab)
  (`python tools/build_pixellab.py …` e depois `python tools/fix_sheets_v6.py`);
  atlas do mapa → [Arte dos tiles](#trocar-a-arte-dos-tiles-pixellab-build_tiles_v6py)
  (`python tools/build_tiles_v6.py`); atlas dos biomas → [Arte dos
  biomas](#trocar-a-arte-dos-biomas-build_biome_tilespy)
  (`python tools/build_biome_tiles.py`); sprites DCSS de reserva e projéteis →
  `assets/CREDITS.md` (`python tools/build_assets.py "<pasta do pack>"`;
  desde a v6 não toca em ícones nem no atlas);
  partículas de VFX → `python tools/build_vfx_textures.py` + `--import`;
  ícones e camadas dos lendários → `python tools/build_legendaries.py`
  (+ `--import`; ver [Item lendário](#item-lendário-efeitos--arte-por-código));
  variantes de mob por bioma → `python tools/build_variants_v7.py` (ver
  [receita (b3)](#receita-b3-variante-de-mob-por-código-build_variants_v7py));
  retoques/ícones dos mobs do N2 → `python tools/build_mobs_v7_n2.py`;
  ícones dos materiais do N1 → `python tools/build_mobs_v7_n1_icons.py`;
  tema da UI → [Mudar o tema da UI](#mudar-o-tema-da-ui-cores-bordas-fonte).
