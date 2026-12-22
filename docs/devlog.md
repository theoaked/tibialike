# Devlog

Registro do processo de desenvolvimento: o que foi feito em cada etapa, como
o trabalho foi organizado e **por que** certas decisões foram tomadas. Serve
para quem for dar manutenção entender o histórico sem precisar ler o `git log`
inteiro.

## Linha do tempo

| Quando | Etapa | O que entrou | Commit |
|---|---|---|---|
| 2026-05-05 | 1–5 | Projeto Godot 4.6, estrutura de pastas, README. Player 4 direções, HUD (HP/Mana/Stamina/XP), combate melee com stamina, inimigo com IA de perseguição, inventário de 20 slots + carteira de ouro, itens e loot via JSON (`ItemDB`, `MobDB`), `EventBus` | `eb6e5c5` |
| 2026-05-06 | 6–9 | NPC + diálogo em JSON + loja (comprar/vender); `QuestLog` com 1 quest de matar ratos; magias (Magic Bolt, Disparo, Cura), projéteis, skill-up por uso; spawners com respawn; mira (crosshair) e arco do golpe; save/load JSON completo (F5/F9, auto-load) | `ba54e03` |
| 2026-05-10 | 10a | Classes (Cavaleiro, Mago, Paladino) em `data/classes.json` + tela de seleção de classe; loadout de magias e inventário inicial por classe; classe no save | `7351867` |
| 2026-05-10 | 10b | Mobs data-driven: stats e visual de cada mob vêm do `mobs.json` (uma única `enemy.tscn` vira qualquer mob via `mob_id` do spawner); aranha, lobo, esqueleto e troll | `7351867` |
| 2026-12-21 | rodada v2 (10c) | Equipamento, magias novas, pergaminhos, mobs à distância, 4 NPCs novos, cadeia de 5 quests, arte CC0 e TileMap da cidade | `332cf6c` … `80da903` |
| 2026-12-21 | rodada v3 (10d) | Dungeons Cripta e Caverna com chefes e baús, arredores da cidade, troca de mapas, respawn por rank; árvore de talentos (substitui pergaminhos); corpos lootáveis; animação LPC com paper doll; placas de inimigos, minimapa, marcador de quest e barra de chefe; gamepad completo | `e14033c` … `052acf8` |
| 2026-12-21 | rodada v4 (10e) | Movimento em grade de tiles (player e mobs, A*, 1 criatura por tile), personagens ~1 tile; inventário pausa (`UIPause`), foco da loja no controle, loja sem scroll horizontal; tema medieval global; descrição e comparação de itens; VFX data-driven nas magias, números de dano, tremor de tela | `1b14268` … `bf6bc6b` |
| 2026-12-22 | rodada v5 (10f) | Arte própria do PixelLab: paper doll do player (corpo base único + 25 equipáveis como camadas, armas/escudos desenhados em código), 6 NPCs, 14 mobs/chefes, 61 ícones 32×32; placa de nome no topo real da arte; jornada headless v5 (1026 checagens); LPC removido | `f02e5e9` … `f75072a` |

As etapas 1–9 seguiram o roadmap original do README: cada uma adicionou um
sistema mínimo jogável, sempre com conteúdo em JSON e comunicação por
signals, para que as etapas seguintes só acrescentassem dados.

## Rodada v2 — 2026-12-21

### Objetivo

Sair de um "MVP com ratos" para um jogo com progressão de verdade: equipamento,
mais magias e formas de aprendê-las, mobs variados (incluindo à distância),
NPCs com função, uma cadeia de quests com pré-requisitos, e visual com sprites
reais em vez de retângulos coloridos.

### Como o trabalho foi dividido

A rodada foi feita por **agentes em paralelo** (instâncias do Claude Code),
cada um com uma responsabilidade:

| Agente | Responsabilidade | Principais commits |
|---|---|---|
| **Mecânicas** | Código + dados: `Equipment`, magias `area`/slow/`bonus_vs`, pergaminhos, `stats_per_level`, mobs ranged com projétil hostil, quests `collect`/`talk`/`requires`, tracker multi-quest, 5 slots, toasts; conteúdo em `data/*.json`; NPCs e spawners novos no mapa | `3155df7`, `67f2845`, `0284036` |
| **Arte** | Sprites CC0, `SpriteLookup`, scripts em `scripts/visual/`, ícones na UI, atlas de tiles, TileSet, TileMap da cidade e ferramentas (`tools/`) | `c1a5281`, `cc1af90`, `81d8ee8` |
| **QA** | Rodar o jogo/validações headless, corrigir bugs e inconsistências após o merge | (em andamento) |
| **Documentação** | README, `docs/*`, este devlog | commits `docs: ...` |

Uma sessão coordenadora preparou o terreno (`332cf6c`: `.godot/` fora do git
e o contrato `docs/roadmap_v2.md`), disparou os agentes e fez os merges.

### O contrato de IDs (`docs/roadmap_v2.md`)

Para dois agentes trabalharem ao mesmo tempo sem esperar um pelo outro, o
`roadmap_v2.md` fixou **antes** de começar:

- a lista de IDs de mobs, NPCs, itens e magias;
- a **convenção de caminho dos sprites** (`assets/sprites/<tipo>/<id>.png`).

Assim o agente de mecânicas criava `"goblin_archer"` no `mobs.json` e o
agente de arte salvava `assets/sprites/mobs/goblin_archer.png`, sem nenhum
dos dois editar o arquivo do outro. Durante a rodada, o agente de arte
acrescentou duas extensões ao contrato: ícones de magia em
`assets/sprites/spells/<spell_id>.png` e, no merge, o campo `ranged.fx` dos
mobs (nome do sprite do projétil inimigo).

### Worktrees git e merge

Cada agente trabalhou num **git worktree** próprio (uma cópia da pasta do
projeto ligada ao mesmo repositório, numa branch separada, em
`.claude/worktrees/` — ignorada pelo git em `e6e018d`). Isso evita que um
agente sobrescreva arquivos do outro enquanto ambos estão editando.

Ao final, as branches foram mescladas na `main`:

1. `ab7aa50` — merge das mecânicas (só conflitou o cache
   `.godot/global_script_class_cache.cfg`, que já estava saindo do git).
2. `80da903` — merge da arte, com conflitos resolvidos mantendo os dois lados.

### Decisões e porquês

- **Arte CC0, não assets do Tibia.** Sprites do Tibia são propriedade da
  CipSoft; usar seria violação de direitos autorais, mesmo num projeto
  pessoal que pode ser publicado. Foi usado o pack **Dungeon Crawl Stone
  Soup** (CC0, domínio público, 32×32, estilo top-down parecido) + alguns
  ícones desenhados por script. Tudo registrado em `assets/CREDITS.md`, e o
  `tools/build_assets.py` regenera os PNGs a partir do zip do pack.
- **Sprites por convenção de caminho, com fallback.** Nenhum JSON tem campo
  `sprite`: o `SpriteLookup` monta o caminho a partir do id e devolve `null`
  se o arquivo não existe; aí o jogo continua usando o retângulo colorido.
  Vantagens: os agentes trabalharam em paralelo sem conflito; conteúdo novo
  sem arte nunca quebra; trocar arte é só trocar o PNG.
- **Scripts visuais separados** (`scripts/visual/`) em vez de mexer em
  `enemy.gd`/`npc.gd`: a lógica de gameplay ficou intocada pelo agente de arte,
  reduzindo conflitos de merge.
- **Dungeon adiada (10d).** A rodada já era grande; o mapa da dungeon
  depende do TileMap (que estava sendo criado nesta rodada) e de uma
  transição entre cenas que ainda não existe. Os tiles de dungeon foram
  incluídos no atlas para a próxima rodada já começar com eles. O
  Necromante (chefe) existe no `mobs.json` mas ainda não tem spawner.
- **Poções pequenas de 10 → 20 de ouro.** A loja paga 50% do `value` na
  venda; com `value` 30, a poção vendia por 15 e custava 10 — dava para
  lucrar comprando e revendendo infinitamente. Agora custa 20 (> 15). Regra
  geral para novos itens: `price > value × sell_price_ratio`.
- **`.godot/` fora do git.** É cache do editor (imports, shaders, cache de
  `class_name`), regenerado automaticamente e diferente em cada máquina.
  Versionar causava conflitos de merge sem valor (o único conflito do
  primeiro merge foi exatamente esse arquivo). Os `*.png.import` e `*.uid`
  continuam versionados, porque o Godot precisa deles para manter as
  referências entre arquivos.
- **Loadout = magias conhecidas.** Em vez de uma lista separada de "magias
  aprendidas", aprender uma magia ocupa o primeiro slot vazio da barra.
  Simples e cabe no save, ao custo de limitar a 5 magias por personagem.
- **Max HP/mana/stamina não vão no save.** São recalculados de classe +
  level, então rebalancear `stats_per_level` vale para saves antigos.
- **Bônus de equipamento lidos do JSON na hora**, não copiados para o save:
  mesmo motivo — rebalancear um item reflete em quem já tem ele equipado.
- **Quests `collect` contam o inventário atual** (não "itens pegos desde que
  aceitou"): é mais simples, funciona com itens comprados/já possuídos e não
  precisa de estado extra no save. Efeito colateral aceito: vender os itens
  faz o progresso cair.

### Problemas encontrados no merge

- **Conflitos de cena e script**: `scenes/player/player.tscn` (mecânicas
  adicionou o nó `Equipment`; arte adicionou o script de sprite),
  `scenes/world/world_town.tscn` (mecânicas adicionou NPCs/spawners/ervas;
  arte trocou o chão verde pelo `TownTiles`), `scripts/combat/projectile.gd`
  (mecânicas: projétil hostil, slow, `bonus_vs`; arte: sprite de FX e sumir
  ao bater em `TileMapLayer`), inventário e loja (mecânicas: equipar e
  tooltips; arte: ícones). Resolvidos mantendo os dois lados.
- **Sprite do projétil inimigo**: o projétil hostil não passa pelo
  `spell_cast`, então não descobria qual sprite usar. Solução no merge:
  campo `ranged.fx` no `mobs.json` (`enemy_arrow`, `dark_bolt`).
- **Spawners caindo em tiles sólidos**: o gerador do TileMap
  (`build_town_tiles.gd`) só reservava espaço livre em volta das posições
  **antigas** de spawners/NPCs (`KEEP_CLEAR_PX`); os spawners criados em
  paralelo pelo agente de mecânicas acabaram em cima de muralha, parede de
  casa ou árvore (mob nasce preso). O `tools/check_tile_collisions.gd`
  detecta isso. Ao escrever este devlog, ele ainda acusava 4 casos na
  `main` (`WolfSpawn2`, `SlimeSpawn1`, `SlimeSpawn2`, `GoblinSpawn`) —
  repassado ao QA.

### Ressalvas conhecidas

- **Ervas no chão não persistem no save**: os `ItemPickup` colocados no
  mapa voltam toda vez que o jogo é aberto (dá para pegar de novo).
- **Sem UI para reorganizar magias**: a magia aprendida vai para o primeiro
  slot vazio; não dá para trocar de lugar nem esquecer.
- **Lança de Gelo sem indicador visual**: o mob fica lento, mas nada mostra isso.
- **Skill-ups invisíveis**: os skills sobem e são salvos, mas não há UI
  (e o `EventBus.skill_changed` não é emitido).
- **Tema de UI não feito**: painéis usam o tema padrão do Godot.
- **Necromante sem spawner**: existe nos dados, mas só aparecerá com a dungeon.

> Resolvido na rodada v3: dungeon e Necromante (chefe da Caverna), troca de
> magias de slot (rodapé da árvore de talentos), skill-ups com aviso
> (`skill_changed` agora é emitido), baús no save.

## Rodada v3 — 2026-12-21

### O que o usuário pediu

Depois de jogar a v2, o usuário pediu um "mundo vivo" mais parecido com
Tibia:

- personagens **animados** (andar, atacar, morrer) e o **equipamento
  aparecendo** no boneco;
- **dungeons** com chefes;
- mobs **fora da cidade** e renascendo devagar, como num MMO;
- **corpos** para saquear em vez de itens espalhados no chão;
- uma forma mais interessante de evoluir do que pergaminhos;
- saber **onde ir** (minimapa, marcador de quest) e **quão perigoso** é
  cada mob (nível, rank);
- jogar com **controle**.

### Perguntas feitas antes de começar (e respostas)

Algumas escolhas mudavam o escopo inteiro, então foram perguntadas ao
usuário antes de dividir o trabalho:

| Pergunta | Resposta do usuário | Consequência |
|---|---|---|
| Animação: spritesheets de verdade ou só animar por código os sprites estáticos do DCSS? | **Spritesheets** | Precisávamos de um pack com animações em 4 direções e camadas de roupa/arma. |
| O pack que serve é o **LPC (Liberated Pixel Cup)**, licença **CC-BY-SA 3.0 / GPL 3.0** (exige atribuição e que derivados mantenham a licença). Aprova? | **Aprovado**, com créditos obrigatórios | `tools/build_lpc.py` gera os créditos por arquivo e recusa camada sem crédito ou com NC/ND. O DCSS (CC0) continua para mapa/ícones. |
| A árvore de talentos convive com pergaminhos e magias por level, ou substitui? | **Substitui tudo** | `scroll_*`, `use_effect.learn_spell` e `spells_by_level` foram removidos; toda magia nova vem de talento ativo; o Mestre Arcano virou o NPC do reset. |
| Quantas dungeons? | **2**: Cripta (fácil) e Caverna (difícil, chefe Necromante) | Escopo do agente de mundo. |

As decisões foram gravadas no topo de `docs/roadmap_v3.md` (seção
"Decisões do usuário") para todos os agentes lerem a mesma coisa.

### Como o trabalho foi dividido

Uma sessão coordenadora escreveu o contrato (`e14033c`,
`docs/roadmap_v3.md`), disparou **4 agentes em paralelo**, cada um num git
worktree próprio, e depois fez os merges. Em seguida vieram **QA** e
**Documentação** (este texto).

| Agente | Responsabilidade | Dono de (arquivos) | Principais commits |
|---|---|---|---|
| **A — Arte/Animação** | `CharacterVisual` (LPC + fallback procedural), camadas LPC, aparência dos itens/NPCs/mobs, corpos (`SpriteLookup.for_corpse`), ícones v3 | `assets/**`, `scripts/visual/**`, `sprite_lookup.gd`, nós visuais de player/enemy/npc, `tools/` de arte, `assets/CREDITS.md`, `data/appearance.json` | `316a3f6`, `38b6540`, `8214ce1` |
| **B — Mundo/Dungeons** | `WorldManager`, mapas town/crypt/cave, `MapExit`, `SafeZone`/leash, respawn por rank, `BossBehavior`, baús, quests `crypt_warrior` e `necromancer_bane`, save com mapa/baús/chefes | `scenes/world/**`, `scripts/world/**`, `main.tscn`/`main.gd`, parte de mapa do `save_system.gd`, mobs/quests/diálogos **novos** de dungeon, `data/chests.json` | `a9860bc`, `eda7830`, `b0436bc`, `2b9d54e`, `cf4b923` |
| **C — Sistemas** | `PerkSystem` + `perks.json` + modal de level-up + árvore (P/Start), reset no Mestre Arcano, buffs/modificadores no `Stats`, corpos lootáveis + `LootPanel`, interface `interactable`, gamepad completo | `perks.json`, `perk_system.gd`, `scenes/ui/perk_*`, `corpse.*`, `loot_panel.*`, `[input]` do `project.godot`, lógica de `player.gd`/`enemy.gd`/`spell_caster.gd`/`stats.gd`, `classes/items/spells/shops.json` | `b2d7e8c`, `5967d20`, `bcd2457`, `1b34499`, `c0beba1` |
| **D — HUD/Indicadores** | Placas de inimigos (nome, nível, vida, rank, cor por dificuldade), "!"/"?" nos NPCs, minimapa + marcador de quest, barra de chefe, painel de fundo da HUD, `level`/`rank` dos mobs existentes | `scenes/ui/minimap.*`, `nameplate*`, `quest_target.gd`, `hud.gd`, campos `level`/`rank` dos mobs **existentes** | `aa2e41b`, `2c37133`, `d340378` |

### Como o contrato evitou dependências

Os quatro trabalhavam ao mesmo tempo, então ninguém podia esperar o código
do outro. O `roadmap_v3.md` fixou **interfaces** antes de começar:

- **`CharacterVisual`**: nó filho chamado `Visual` com métodos fixos
  (`set_motion`, `play_attack/cast/shoot/hurt/death`, `death_finished`…).
  O agente C chamava `_visual_call("play_death")` no `enemy.gd` sem o
  Visual existir ainda na branch dele; se o nó/método não existe, a chamada
  é ignorada e o mob morre sem animação. Regra: **fallback obrigatório**,
  nada quebra sem arte.
- **Grupos como contrato**: `enemy` (placas e minimapa acham os mobs
  sozinhos — o agente D não editou `enemy.tscn`), `npc`, `map_exit`,
  `spawn_point`, `minimap_ground` (cada mapa do B marca o chão; o minimapa
  do D lê), `interactable`.
- **Dados com dono**: `level`/`rank` dos mobs existentes eram do D, mobs
  novos de dungeon do B; `appearance.json` do A, `items.json` do C. Cada
  um só acrescentava chaves próprias.
- **Sem campo novo obrigatório**: o marcador de quest foi especificado para
  funcionar só com o que já existia (NPC, spawner, saída); o `marker_map`
  das quests de dungeon é um atalho **opcional** que o B adicionou.
- **Instanciar em runtime em vez de editar cenas compartilhadas**: o
  Player cria `LootPanel`/`PerkTree`/`PerkLevelUp` ao lado dele, as placas
  nascem dentro do HUD, o `BossBehavior` é pendurado pelo spawner. Menos
  gente mexendo em `main.tscn`/`enemy.tscn` = menos conflito.

### Ordem de merge e conflitos

A ordem foi escolhida do menos para o mais invasivo, para cada merge achar
a base mais estável possível: **D → B → A → C**.

1. **`89b4e63` — HUD (D)**: entrou limpo (só arquivos novos de UI, `hud.gd`
   e campos `level`/`rank`).
2. **`6cba27b` — Mundo (B)**: conflito em `data/mobs.json` — o D tinha posto
   `level`/`rank` nos mobs existentes e o B tinha reescrito o Necromante
   (chefe da Caverna) e acrescentado mobs novos. **Resolução**: manter os
   campos do D em todos e, no Necromante, a **versão do B** (stats de chefe:
   1400 HP, nível 10, bloco `boss`), porque era o B quem balanceava a
   dungeon.
3. **`6efbc8e` — Arte (A)**: o A já tinha trazido a `main` (B + D) para a
   branch dele (`e2a9999`) e conferido tudo lá; o merge na `main` foi direto.
4. **`052acf8` — Sistemas (C)**: o C também atualizou a branch com a `main`
   (`602242f`, conflitos em `mobs.json` e `project.godot`) e adaptou baú e
   MapExit à interface `interactable` (`1b34499`). No merge final:
   - conflito em `scenes/player/player.gd` (A e C tinham posto ganchos de
     animação de jeitos diferentes) → ficou o `_visual_call` do C;
   - **animação duplicada**: o `enemy.gd` chamava o Visual duas vezes e o
     `CharacterVisual` também reagia a `EventBus.spell_cast` mirando **pelo
     mouse** — com gamepad, o boneco conjurava virado para o lado errado. O
     coordenador removeu a escuta no Visual: **só o `SpellCaster` anima a
     magia**, com a direção da mira (`_play_visual`).

### Decisões e porquês

- **LPC com paper doll** em vez de um sprite por combinação: cada peça
  (armadura, elmo, arma) é uma camada; o boneco final é a pilha delas, num
  único relógio de animação. Equipamento novo = uma linha no
  `appearance.json`, não um spritesheet novo.
- **Recolor offline** (`build_lpc.py`): o gerador LPC recolore por paleta
  no navegador; fazemos o mesmo ao gerar os PNGs, então o jogo só carrega
  imagens prontas (sem shader).
- **Fallback procedural**: mobs sem LPC (rato, morcego, slime, aranha,
  lobo) continuam com o sprite DCSS, animado por código. Nada depende de a
  arte estar completa.
- **Talentos recalculados do zero** (`Stats.set_modifiers` substitui, não
  soma): load, reset e compra sempre chegam no mesmo número; não há "bônus
  fantasma" acumulado. Pela mesma razão, o save guarda só os ranks.
- **Save antigo ganha pontos retroativos** (`level − 1`) e perde da barra as
  magias de pergaminho (`sanitize_loadout`) — ninguém fica preso com save
  da v2.
- **Corpos guardam o loot já sorteado** (rolado antes de `enemy_killed`,
  para o item de quest ainda cair no abate que completa a quest).
- **Interação centralizada no player** (`interactable`): antes NPC, baú e
  escada tratavam a tecla cada um; dois alvos próximos reagiam juntos.
- **Respawn por rank + leash + zona segura**: deixa a cidade tranquila e a
  caça com cara de MMO; chefe "renasce ao reentrar" sai de graça porque o
  WorldManager recria o mapa inteiro a cada troca.
- **Troca de mapa dentro de `main.tscn`** (só o nó `World` muda): Player,
  HUD e painéis continuam vivos, sem precisar salvar/restaurar estado entre
  cenas.
- **Placas em espaço de tela** (CanvasLayer do HUD) em vez de filhas do
  mob: texto nítido com o zoom 2× e nenhuma edição em `enemy.tscn`.
- **Gamepad no padrão de foco do Godot** (`ui_accept`/`ui_cancel`, d-pad
  move o foco): todos os painéis ficaram navegáveis sem código de cursor
  próprio. Mira: analógico direito > mouse > última direção.

### Lições aprendidas

- **Worktrees nascem de um commit antigo.** Os worktrees dos agentes foram
  criados a partir do `origin/main`, que estava atrás da `main` local (o
  contrato `e14033c` e os merges recentes não estavam lá). Resultado: um
  agente pode começar sem o `roadmap_v3.md` ou sem o código dos outros. Correção adotada: **primeiro
  comando de todo agente = `git merge --ff-only main`** e conferir o topo
  do `git log`.
- **O Godot reescreve arquivos de texto.** O `README.md` estava aberto na
  aba Script do editor e, com *Convert Indent on Save*, os espaços viravam
  tabs (a QA achou a causa; o `--import` não faz isso). O `--import`
  marca `*.png.import` como modificados (CRLF/LF). Sempre olhar o `git diff` antes de commitar e
  descartar o que não foi mudança intencional.
- **Interfaces por duck typing aguentam o paralelo**: as chamadas
  "se existir, chama" (`has_method`, `get_node_or_null("Visual")`)
  permitiram integrar quatro branches com poucos conflitos (`mobs.json`,
  `project.godot` e `player.gd`).
- **Mesmo arquivo de dados com dois donos dá conflito** (`mobs.json`).
  Dividir por chave (mobs existentes × novos) reduziu, mas não eliminou —
  na próxima rodada vale separar em arquivos ou definir a ordem de merge
  pensando nisso.

### Ressalvas conhecidas (v3)

- **Morte sem penalidade**: volta à cidade com HP cheio, sem perder nada.
- **Ervas no chão não persistem** no save (voltam ao reabrir o jogo).
- **Sem indicador de buff/lentidão** na HUD (só o toast ao lançar).
- **Mobs sem LPC** (rato, morcego, slime, aranha, lobo) usam o sprite DCSS
  animado por código — não têm animação de verdade.
- **`bosses_defeated` só conta vitórias**: não bloqueia o respawn do chefe
  (de propósito: ele volta ao reentrar).
- **Gamepad**: na QA, a magia 3 saiu do `B` (que acumulava "cancelar")
  e foi para o `LT`.
- **`SAVE_VERSION` continua 1**: os campos novos (`perks`, `world`) são
  opcionais e saves antigos carregam, então a versão não foi incrementada.
- QA pós-merge em andamento enquanto este devlog era escrito.

> Resolvido na rodada v4: tema de UI e fontes próprias; indicador visual
> de buff e de lentidão (auras/status no personagem — ainda não na HUD).

## Rodada v4 — 2026-12-21

### O que o usuário pediu

Depois de jogar a v3, oito pedidos:

1. Diminuir NPCs, mobs e personagens (estavam maiores que um tile).
2. Inventário aberto **pausa** o jogo.
3. Bug: na loja, com controle, depois de vender **um** item o cursor
   (foco) sumia.
4. Loja com barra de scroll **horizontal** sobrando.
5. Fundo dos menus com temática **medieval**.
6. Descrições dos itens que permitam **comparar** (ex.: um cajado vs.
   outro).
7. Mapa em tiles e movimento **sempre dentro dos tiles**, inclusive mobs
   (como no Tibia).
8. Mais **efeitos visuais** nas magias e habilidades.

### Decisões do coordenador

Gravadas em `docs/roadmap_v4.md` (`1b14268`) antes de disparar os
agentes:

- **Grade estilo Tibia** de `TILE = 32` px, alinhada ao TileMap que já
  existia (centro = `célula × 32 + 16`), em vez de uma grade nova. Segurar
  a direção anda tile a tile com interpolação suave; **diagonal
  permitida** (×1,4 no tempo, sem cortar quina); **uma criatura por tile**,
  reservando o tile no início do passo. Velocidade em tiles/s derivada do
  `speed`/`move_speed` atual — nada de rebalancear os JSON.
- **Mobs com `AStarGrid2D`** por mapa (sólidos do TileMap + ocupação
  dinâmica), recalculado com moderação; melee = alvo num dos 8 vizinhos;
  ranged mantém distância. Leash e SafeZone continuam.
- **Projéteis, mira e raio das magias de área continuam livres** (em px).
  Prender tudo na grade mudaria o balanceamento e a sensação de mirar com
  o mouse/analógico, sem pedido do usuário para isso.
- **Escala** ~1 tile (LPC ~0,7; chefes/troll até ~1,5 tile).
- **Tema** = um `Theme` global no `project.godot`, pergaminho/madeira em
  9-slice, fonte pixel livre (OFL/CC0), assets gerados por script.
- **Descrição de item**: tooltip rico **e** painel de detalhes que segue
  o foco (o tooltip não existe no controle), com comparação ▲/▼ contra o
  item equipado no mesmo slot.
- **Interfaces fixadas no contrato** para os três trabalharem ao mesmo
  tempo: `Grid.world_to_cell/cell_to_world/is_walkable/is_occupied/
  reserve/release`, `current_cell` + `stepped(cell)` em Player/Enemy;
  `VFX.spawn/damage_number/screen_shake` ("sem efeito → não faz nada");
  `ItemDB.describe/compare_with_equipped`. Os números de dano seriam
  ligados **sem editar `stats.gd`**.

### Agentes e donos

| Agente | Responsabilidade | Dono de (arquivos) | Commits |
|---|---|---|---|
| **G — Grade/Movimento/Escala** | autoload `Grid`, `GridMover`, player e mobs na grade, A*, linha de visão, leash e lacaios por tile, escala ~1 tile, pontos do mapa no centro do tile, checador de alinhamento | `player.gd` (movimento), `enemy.gd`, `enemy_spawner.gd`, `boss_behavior.gd`, `scripts/world/grid*.gd`, escala em `character_visual.gd`/`appearance.json`, `corpse.gd`, `npc.gd`, posições nas cenas de mapa, `tools/check_tile_collisions.gd` | `dd1436b`, `7ec5f25`, `5f45479`, `b652ffe`, `1c9fe9f`, `4d9ba69` |
| **U — UI** | tema medieval (texturas, fontes, `.tres` gerados), `UIPause`, foco/scroll da loja, `ItemDB.describe`/comparação, tooltip rico e painel de detalhes, descrições dos itens | `scenes/ui/**` (HUD/minimapa/placas só recebem o tema), `assets/ui/**`, `[gui]` do `project.godot`, texto do `item_db.gd`, `description` do `items.json` | `85aba29`, `85574bd`, `142a612`, `e66621d` |
| **V — Efeitos visuais** | autoload `VFX`, `data/vfx.json`, texturas de partícula, efeitos em todas as magias/projéteis/golpe/chefes, números de dano, tremor | `scripts/vfx/**`, `assets/vfx/**`, partes visuais de `spell_caster.gd`/`projectile.gd`/`melee_fx.gd`, campo `vfx` do `spells.json` | `d86645c`, `7b64295`, `eaa000c`, `97e0483`, `661412b` |

Depois: **QA** (commits `9371544`, `c34690f`, `868ebea`) e
**Documentação** (este texto e os commits `docs: ...`).

### Ordem de merge

Do menos para o mais dependente: **U → G → V**.

1. **`7dec4da` — UI (U)**: entrou limpo. Mexia quase só em
   `scenes/ui/**` e `assets/ui/**`.
2. **`bc1500d` — Grade (G)**: entrou limpo. Tocava `player.gd`,
   `enemy.gd` e os mapas, que o U não tinha mexido.
3. **`bf6bc6b` — VFX (V)**: o V era quem mais dependia dos outros (a
   escala muda o tamanho certo de cada efeito; o golpe passou a ser em 3
   tiles). Então **o próprio V trouxe a `main` (G + U) para a branch dele**
   (`97e0483`) e resolveu ali os pontos em comum — os dois lados tinham
   mexido em `project.godot` (autoloads `Grid` e `VFX` na mesma seção) e em
   `scripts/world/boss_behavior.gd` (G: lacaios por tile; V: efeitos de
   fúria/invocação). Depois **recalibrou** os efeitos para a grade e a
   escala 0,7 (`661412b`: arco do golpe cobrindo exatamente os 3 tiles,
   números empilhados, fonte própria dos números, créditos). O merge na
   `main` não teve conflito no coordenador.

### Decisões e porquês

- **"Tile lógico" = destino durante o passo.** A IA, o golpe, o save e a
  ocupação usam um tile só. Usar o destino (já reservado) evita o player
  "fugir" de um golpe no meio do passo e o mob atacar um tile vazio.
- **Sem `move_and_slide`.** Na grade a posição é interpolada pelo
  `GridMover`; a física continuaria empurrando o corpo para fora do
  centro. A colisão ficou só para projéteis e áreas.
- **Walkability calculada dos próprios tiles** (camada com colisão,
  falta de chão, `StaticBody2D` de NPC/baú/parede invisível), cacheada por
  mapa. Ninguém precisa manter um "mapa de passagem" separado: pintar uma
  parede no editor já bloqueia a passagem.
- **A* com ocupação temporária.** As células ocupadas por outras
  criaturas viram sólidas só durante a busca (e voltam depois). Assim os
  mobs contornam uns aos outros sem um A* por mob.
- **A* com moderação** (alvo mudou de tile, a cada 4 passos, ou passo
  bloqueado) e **espera de 0,35 s** quando não há caminho (`4d9ba69`):
  sem isso, um mob cercado refazia o A* todo frame.
- **Leash com tempo proporcional à distância** (`4d9ba69`): andando pela
  grade, mob lento e longe de casa teleportava à toa com o limite fixo de
  4 s.
- **Golpe em arco de 3 tiles** (mirado + 2 vizinhos) em vez de "os 8 em
  volta": mantém a ideia de mirar e combina com o arco desenhado.
- **Escala por dado, não por código**: `appearance.json → defaults.scale`
  (`lpc` 0,7 e `static_div` 28). Dá para ajustar tudo sem tocar em
  script.
- **`UIPause` em vez de `paused = true/false` em cada painel**: com o
  inventário pausando, fechar um painel por cima do outro despausaria o
  jogo por engano. Um contador de "quem segura a pausa" resolve.
- **Bug do foco da loja**: vender emite dois `changed` (sai o item, entra
  o ouro); a lista era reconstruída duas vezes e o botão que ia receber o
  foco já estava destruído. Solução: reconstrução **adiada e agrupada** +
  `UIFocus.remember/restore` (devolve o foco ao mesmo item ou ao vizinho).
- **Tema gerado por script** (`build_ui_textures.py` +
  `build_ui_theme.gd`): licença limpa (CC0 nosso), reprodutível, e mudar
  uma cor é mudar uma constante. Custo: editar o `.tres` à mão é perdido
  na próxima geração.
- **Dois temas** (global + HUD): o pergaminho claro não é legível por
  cima do mapa; o HUD usa madeira escura com texto claro.
- **Raridade derivada do `value`** quando não há `tier`: nenhum item
  precisou ser editado para ganhar cor.
- **VFX 100% data-driven e "só visual"**: `data/vfx.json` com partes
  combináveis, id desconhecido não faz nada. O V não editou `stats.gd`:
  os números escutam todo `Stats` que entra na árvore
  (`SceneTree.node_added`).
- **Crítico de projétil marcado no lançamento** (`mark_hit_crit`): o dano
  do projétil é sorteado quando ele sai, não quando acerta; sem isso o
  número mostraria o crítico errado.
- **Tetos de efeitos** (140 efeitos, 40 números, 64 partículas por bloco):
  melhor perder uma faísca do que travar numa luta grande.

### Lições aprendidas

- **O `user://` é compartilhado entre worktrees — e um save real pode ter
  sido perdido.** O Godot escolhe a pasta de dados pelo **nome do
  projeto** (`%APPDATA%\Godot\app_userdata\TibiaLikeRPG\`), não pela pasta
  onde o projeto está. Então o jogo do usuário, o editor e **todos** os
  worktrees dos agentes leem e escrevem o **mesmo** `save_slot_1.json`.
  Durante a v4, um teste headless de um agente **moveu o
  `save_slot_1.json`** dessa pasta. Isso pode ter apagado o save de verdade do usuário — **não conseguimos
  confirmar** se havia um save lá naquele momento nem se ele foi
  restaurado depois. Foi um erro do processo (o teste deveria ter usado
  uma pasta própria desde o início), não do usuário. Se o seu save sumiu
  ou voltou para um ponto antigo nesta data, a causa provável é esta; um
  backup em outro lugar (OneDrive, cópia manual) é o único jeito de
  recuperar. **Daqui em diante**: todo teste roda com a variável
  `APPDATA` apontando para uma pasta descartável (receita em
  `docs/adding_content.md` → Validações), cada agente com a sua; e o QA
  adicionou um **caminho de save alternativo** (`--save-path=` ou
  `TIBIA_SAVE_PATH`): as suítes se recusam a rodar se estiverem no save
  padrão.
- **A primeira `--import` depois de clonar mostra erros do tema.** O
  `medieval_theme.tres` aponta para PNGs/fontes que ainda não foram
  importados quando ele é lido. Rodar a importação de novo resolve; não é
  bug do tema. Ficou documentado no README e nas validações.
- **Quem depende de todo mundo traz a `main` para si.** O V trouxe G + U
  para a branch dele, resolveu os conflitos e recalibrou ali. O
  coordenador só fez merges sem conflito — repetir na próxima rodada.
- **Contrato com "não faz nada se faltar"** de novo funcionou: o V ligou
  os efeitos em arquivos de outros donos (`spell_caster.gd`,
  `projectile.gd`, `boss_behavior.gd`) com chamadas de uma linha
  (`VFX.spawn(...)`) que não fazem nada se o efeito não existir — pouco
  conflito e nenhum risco de quebrar a lógica.
- **Mudar a unidade de movimento mexe em tudo que mede distância**:
  alcance de interação (56 → 48 px, para pegar os 8 vizinhos e não 2
  tiles adiante), arco do golpe, posição do corpo, invocação de lacaios,
  leash e pontos do mapa. Vale listar esses "consumidores" no contrato
  da próxima vez.

### Ressalvas conhecidas (v4)

- **Tremor de tela sem opção no jogo**: só desliga pela configuração de
  projeto `game/vfx/screen_shake` (ver README → Efeitos visuais).
- **Inventário pausado permite tomar poção e trocar equipamento "no tempo
  parado"**, no meio da luta. Foi o pedido (pausar); se ficar fácil
  demais, dá para bloquear o uso de poção com o jogo pausado.
- **Projéteis e áreas não usam a grade**: o raio das magias de área é em
  px; um mob na borda do tile pode ficar dentro ou fora conforme a
  posição exata do centro.
- **`MeleeArea` do player ficou sem uso** (o golpe é por tile) — sobra
  inofensiva na cena.
- **Setas ▲/▼** não existem na fonte Jersey 10; aparecem com a fonte de
  fallback do sistema (traço um pouco diferente).
- **Nenhum item usa `tier`** ainda: toda raridade vem do `value`.
- **Teto de 140 efeitos**: em lutas muito grandes, efeitos novos podem
  não aparecer (proposital).
- **QA pós-merge**: nenhum bug real de integração. Entregou o save
  alternativo, o dano atrasado do Meteoro/Chuva de Flechas
  (`impact_delay`), removeu o `MeleeArea`, declarou
  `game/vfx/screen_shake` no projeto e criou a `journey_v4` (102
  checagens). Todas as suítes passaram (grade 58, integração 109,
  jornada v3 152, sistemas 109, mundo 49, UI 63, VFX 60, HUD 25,
  jornada v4 102). Pequenas pendências: a barra de magias não se
  atualiza se o código chamar `SpellCaster.set_loadout` direto (pelo
  jogo funciona); nome de NPC parcialmente atrás da barra de magias;
  lacaio logo acima do chefe fica meio escondido pelo sprite dele.

## Rodada v5 — 2026-12-22

### O que o usuário pediu

O usuário não gostou da arte LPC ("infantil", proporções estranhas). Quer
um estilo **medieval sombrio e mais realista, mantendo o retrô**
(referências: Elden Ring, Dark Souls, Game of Thrones). Para isso assinou o
**PixelLab Tier 1** (2000 gerações/mês, 8 jobs simultâneos, renova em
2027-01-22).

### Decisões do usuário

- Arte nova para **classes + NPCs**, **mobs e chefes** e **ícones de
  itens/magias**. Os **tiles do mapa ficam** como estão (DCSS).
- **Itens equipados visíveis** no boneco: armadura, elmo, escudo e arma
  (paper doll PixelLab, aceito como experimental).
- **Um corpo base único** para todas as classes — plano futuro: criador de
  personagem, então o corpo base precisa ser reaproveitável.
- **32 px** (personagem ~1 tile), vista **low top-down**, escala **1:1**
  no jogo (nunca reduzir/ampliar: distorce os pixels).
- No fim da rodada: **remover o LPC** do projeto (não era mais usado por
  nenhum personagem e carregava ~3,8 MB à toa). Feito pelo coordenador em
  `f75072a`.

### Protótipo do coordenador

Antes de disparar os agentes, o coordenador provou o caminho:

- `f02e5e9`: cavaleiro inteiro numa sheet (`pl_knight`), montada por
  `tools/build_pixellab.py`; entrada `"native": true` desenha 1:1 e alinha
  o pé pelo `foot`.
- `c9bdeb5`: **paper doll** — corpo nu + itens como camadas
  (`character_equipment`: `make_item` + `dress_animation`), modo
  `--outfit` do build, um manifesto `.json` por sheet (dois agentes nunca
  editam o mesmo arquivo), campo `pl` nos itens e `slot_defaults` na
  classe. Teste com um elmo.
- `369ab29`: contrato `docs/roadmap_v5.md`.

### Agentes e donos

| Agente | Responsabilidade | Dono de | Commits |
|---|---|---|---|
| **E — Equipamento/Player** | animação `shoot` do corpo base; calça, botas, cabelo e túnica; 7 armaduras e 3 elmos PixelLab vestidos em todas as animações; 12 armas e 2 escudos desenhados em código e postos na mão; classes trocadas para o paper doll native; `pl_knight` apagado; `check_paperdoll.gd` | sheets `plb_*`, `classes`/`items` do `appearance.json`, `character_visual.gd`, `lpc_appearance.gd`, `build_pixellab.py`, `pixellab_held.py`, `pixellab_hands.json` | `a099567` |
| **N — NPCs, mobs e chefes** | 6 NPCs (só `walk`); 14 mobs/chefes com `walk`, ataque (`slash`, `shoot` no Goblin Arqueiro, `cast` no Xamã Orc e no Necromante) e `death`; tamanho pelo porte (32 / 40 / 48 px); cadáver native | sheets `pl_npc_*`/`pl_mob_*`, `npcs`/`mobs` do `appearance.json`, `corpse.gd` | `219144d` |
| **I — Ícones** | 44 ícones de item + 17 de magia, 32×32, mesmo estilo | `assets/sprites/items/*.png`, `assets/sprites/spells/*.png` | `f591313` |

Depois: **QA** (`f7352de`, mais a correção do coordenador `c4c9530`) e
**Documentação** (este texto).

### Ordem de merge

**I → E → N → QA**, todos na `main` local, sem push:

1. `eef4c72` — ícones (I): entrou limpo (só PNGs).
2. `66da5e2` — paper doll (E): conflito só no `assets/CREDITS.md` (as duas
   seções novas de créditos), resolvido juntando as duas.
3. `a0b6841` — NPCs/mobs (N): de novo só o `CREDITS.md`. O
   `appearance.json` não conflitou porque cada agente era dono de seções
   diferentes, e as sheets têm um `.json` cada.
4. `c4c9530` — o coordenador tirou o atalho do Goblin Arqueiro (o
   manifesto dele apontava `spellcast` para os quadros do `shoot`): mob
   native passou a usar o `shoot` da própria sheet.
5. `eba1668` — QA (`f7352de`).
6. `f75072a` — remoção do LPC (coordenador, decisão do usuário) e
   `cc2211d` (uid do `check_journey_v5`).

### Gerações gastas

| Quem | Gerações (aprox.) | O quê |
|---|---|---|
| Protótipo (coordenador) | ~66 | cavaleiro inteiro, corpo base, 4 animações, elmo de teste |
| E | ~660 | `shoot` do corpo, roupas iniciais, 10 itens vestidos em 4–5 animações, medições de mão |
| N | ~180 | 20 personagens (6 NPCs + 14 mobs/chefes) e animações |
| I | ~40 | 4 lotes de 64 candidatos (teste, A, B, C) |
| **Total** | **~946** de 2000/mês | sobra ~1050 até a renovação (2027-01-22) |

### Decisões e porquês

- **Armas e escudos desenhados em código**, não pelo PixelLab. O
  `make_item` não faz slot "de mão"; o único caminho é `take_apart` de um
  personagem desenhado segurando a arma (~36 gerações antes de vestir as
  animações) — ×14 armas/escudos estouraria o orçamento. A arma é pixel
  art em texto (`tools/pixellab_held.py`), girada em 8 direções e colada
  na mão medida com `estimate_skeleton` (`tools/pixellab_hands.json`), com
  uma camada na frente e outra atrás do corpo. Custo zero e fácil de
  acrescentar; o preço é a arte mais simples (ver ressalvas).
- **Skeleton-v3 para ataque no corpo nu.** O pixminimax inventava uma
  espada grudada no corpo, que aparecia por baixo de qualquer arma. Com
  skeleton-v3 + `move` (`slash`, `cast`, `shoot_bow`) o corpo sai de mãos
  vazias.
- **Um `.json` por sheet** em `assets/chars/` (em vez de um
  `sheets.json`): três agentes geravam sheets ao mesmo tempo; o
  `LpcAppearance` lê a pasta inteira e usa o nome do arquivo como id.
- **Tamanho pelo porte, desenhado no tamanho final**: como a escala é
  1:1, troll/orc foram gerados a ~40 px e os chefes a 48 px, em vez de
  ampliar sprites de 32.
- **Ataque native é sempre `slash`** (o cajado também). O PixelLab não tem
  `thrust`; uma animação a mais em todos os itens custaria ~10 gerações
  por item.
- **Placa de nome no topo real da arte** (QA): o quadro das sheets é bem
  maior que o bicho (lobo: 76 px de quadro, ~38 de arte), então a placa
  flutuava. `CharacterVisual.visual_top()` mede o pixel opaco mais alto.
- **O rig não acumula sprites** (QA): `queue_free` só apaga no fim do
  frame; trocar 4 itens de uma vez (load do save) deixava ~37 `Sprite2D`
  no rig. Agora remove na hora. O pé vem do corpo base, não da camada de
  menor z (a de trás da arma, z −1).
- **LPC removido**: depois da v5 nenhum personagem usava as camadas LPC;
  elas pesavam ~3,8 MB carregados à toa e eram o único asset CC-BY-SA. O
  usuário aprovou apagar (`assets/lpc/**`, `tools/build_lpc.py`, campos
  `layers`/`layers_male`/`attack_anim` dos itens, entrada `mobs.zombie`).
  Continua no histórico do git.

### QA

`tools/check_journey_v5.gd`: as 3 classes, cada uma escolhendo a classe,
andando, atacando, usando magia, trocando equipamento (as camadas mudam),
morrendo, salvando e carregando (aparência restaurada) e indo cidade →
cripta → caverna — placas de nome sobre a cabeça, cadáveres com textura e
saqueados, chefe invocando lacaios e barra de chefe. Uma vez: ícones nas
telas (HUD, inventário, loja, talentos, saque), mobs herdados por id
(`skeleton_archer` → `skeleton`) e custo do Visual. Resultado: **1026
checagens ok**, nenhuma falha. `tools/check_paperdoll.gd` cobre camadas,
defaults e sincronia das animações.

### Lições aprendidas

- **`estimate=true` antes de tudo que gera.** O preço de `dress_animation`
  varia (6–10) e multiplica por item × animação; sem estimar, a conta do E
  teria passado do orçamento.
- **Prototipar o pipeline antes de dividir o trabalho** valeu: o
  coordenador gastou ~66 gerações e descobriu o problema do pixminimax e o
  limite do slot de mão antes dos agentes.
- **Arquivos por agente também nos assets**: um manifesto por sheet
  eliminou conflitos; só o `CREDITS.md` (compartilhado) conflitou.
- **Quadro ≠ personagem.** Tudo que usava o tamanho do quadro para achar a
  cabeça ou o pé (placa, cadáver) precisou medir a arte de verdade.
- **8 jobs por conta, não por agente**: dividir os slots no contrato (E 4,
  N 3, I 1) evitou filas.

### Ressalvas conhecidas (v5)

- **Armas simples e finas**; o ângulo às vezes pula entre quadros (8
  direções fixas), e no 1º quadro do slash para o leste a espada aparece
  para trás.
- **Escudo pouco visível de lado** (leste/oeste).
- **Corda do arco parada** durante o tiro.
- **Gorro de couro parece cabelo**; o **Manto Sombrio** saiu com capuz; no
  tiro para o norte aparece um risco acima da cabeça.
- **Mobs**: lobo grande (~50 px de arte); esqueleto avermelhado;
  Guerreiro Esqueleto com capa saturada e walk sul rígido; ataque da
  aranha sutil; morcego fino de perfil.
- **NPCs só com `walk`** (sem animação de fala/gesto).
- **Arcos finos nos ícones** (difíceis de ler em 32×32).
- **Números de dano no meio dos chefes de 48 px**: nascem a uma altura
  fixa (`NUMBER_HEIGHT`, `scripts/vfx/vfx.gd:45`), pensada para ~1 tile.
- **Mago masculino**: as 3 classes usam o mesmo corpo base (decisão do
  usuário); um corpo feminino seria outro corpo e outros 25 itens.
- **Tiles ainda DCSS** (decisão do usuário: ficam para outra rodada).
- **LPC sem uso** carregava ~3,8 MB à toa — **resolvido** no fim da
  rodada (removido em `f75072a`).
- **Comentários antigos**: o docstring do `tools/build_pixellab.py` ainda
  dá `pl_knight` como exemplo, e o do `character_visual.gd` ainda cita
  `thrust` — só texto, sem efeito.

## Próximos passos

1. **Múltiplos saves** com slot picker na tela inicial (o save
   alternativo para testes já existe).
2. **Penalidade de morte** — perder parte do XP/ouro ou deixar um corpo do
   player para recuperar (estilo Tibia).
3. **Feedback** — ícones de buff/lentidão na HUD, painel de skills, sons.
4. **Menu de opções** — tremor de tela, volume, escala da UI.
5. **Arte (pendências da v5)** — tiles próprios no lugar do DCSS; armas
   com mais detalhe (ou `take_apart` para as principais); números de dano
   acima da cabeça dos chefes; um segundo corpo base (feminino) para o
   criador de personagem; animações extras para NPCs.
6. **Validação de dados** — script que confere se todos os IDs citados nos
   JSON existem (spell de perk, item de baú, mob de spawner, sheet do
   `appearance.json`, ids de `vfx` das magias e de `projectiles`).
7. **Mais conteúdo** — terceira dungeon, mais talentos (exige aumentar a
   tela da árvore: as 5 linhas de cada ramo já estão ocupadas), quests
   repetíveis, `tier`/`lore` nos itens especiais.
