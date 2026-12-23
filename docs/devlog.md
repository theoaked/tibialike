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
| 2026-12-22 | rodada v6 (10g) | Acabamento da arte com 17 gerações: criador de personagem por troca de paleta (pele, cabelo, roupa; save v2), tiles do mapa PixelLab (mesmo layout), armas com ângulo suave e contorno, escudo 3/4, corda do arco, gorro/manto retocados, mobs e ícones corrigidos por código, números de dano acima da cabeça/placa, retratos = paper doll, modo de teste (F10) | `3c14878` … `0c1aae4` |
| 2026-12-22 | rodada v7 parte 1 (10h) | Fundação do mundo grande, 0 gerações: regiões com faixa de level/bioma/tier (`WorldRegions`), mob com level próprio e escala por fórmula, loot por tier com bônus de level, aviso de região perigosa, F11; 15 lendários únicos com efeitos (`ItemEffects`, `LegendaryRegistry`), arte por código | `ec3218f` … `4db19fa` |
| 2026-12-22 | rodada v7 parte 2 (10i) | Mundo grande, 28 gerações: overworld contínuo 600 × 450 gerado por script (`build_overworld.gd` + `world_layout.json`) com 5 biomas, cidade da v6 colada (Bastião do Carvalho), 4 cidades + porto + ruína, 17 vilarejos, 6 acampamentos, 11 entradas "Em breve", 54 regiões, 512 spawners; atlas de biomas PixelLab; spawners dormentes, índice de regiões, `MapRender`, mapa-múndi (M) com névoa (`MapFog`), minimapa na N; save v3 com migração; cursor visível em menus | `35dc04d` … `b1baed5` |
| 2026-12-22 | rodada v8 (10k) | Controles e interface, 0 gerações: HUD estilo Diablo (orbes, arco de vigor, linha de XP), level-up sem janela (faixa "Nível N" + selo de pontos), minimapa grande sem cobrir o HUD; ataque padrão como slot do `SpellCaster` (Golpe, Flecha Simples, Faísca do Vento, ou qualquer magia conhecida); travar mira (Tab / L3); menu de personagem com abas (Inventário em lista com boneco, Talentos, Skills, Mapa, Missões) | `f0a878e` … `edb1563` |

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

- ~~**Armas simples e finas**; o ângulo às vezes pula entre quadros (8
  direções fixas), e no 1º quadro do slash para o leste a espada aparece
  para trás.~~ **Resolvido na v6** (16 direções, suavização + histerese,
  armas redesenhadas com contorno depois de girar; sobra uma ressalva
  menor no 1º quadro do slash leste — ver v6).
- ~~**Escudo pouco visível de lado** (leste/oeste).~~ **Resolvido na v6**
  (vista 3/4).
- ~~**Corda do arco parada** durante o tiro.~~ **Resolvido na v6**.
- ~~**Gorro de couro parece cabelo**; o **Manto Sombrio** saiu com capuz;
  no tiro para o norte aparece um risco acima da cabeça.~~ **Resolvido na
  v6** (`fix_worn_items`, `fix_bare_shoot_north`).
- ~~**Mobs**: lobo grande (~50 px de arte); esqueleto avermelhado;
  Guerreiro Esqueleto com capa saturada e walk sul rígido; ataque da
  aranha sutil; morcego fino de perfil.~~ **Resolvido na v6** por código
  (`fix_sheets_v6.py`), com ressalvas menores (ver v6).
- **NPCs só com `walk`** (sem animação de fala/gesto). Continua.
- ~~**Arcos finos nos ícones** (difíceis de ler em 32×32).~~ **Resolvido
  na v6** (1 px mais grossos).
- ~~**Números de dano no meio dos chefes de 48 px**.~~ **Resolvido na v6**
  (`visual_top()` + folga da placa).
- **Mago masculino**: as 3 classes usam o mesmo corpo base (decisão do
  usuário); um corpo feminino seria outro corpo e outros 25 itens.
  Continua.
- ~~**Tiles ainda DCSS**.~~ **Resolvido na v6** (atlas PixelLab).
- **LPC sem uso** carregava ~3,8 MB à toa — **resolvido** no fim da
  rodada (removido em `f75072a`).
- **Comentários antigos**: o exemplo `pl_knight` do docstring do
  `tools/build_pixellab.py` já saiu; o `character_visual.gd` ainda cita
  `thrust` (no comentário do golpe e na tabela `FPS`) — sem efeito.

## Rodada v6 — 2026-12-22

### O que o usuário pediu

Seguir com as pendências da v5 (**acabamento da arte**) **economizando ao
máximo as gerações do PixelLab** (saldo no início: ~1073 de 2000, renova
em 2027-01-22). Regra do contrato (`docs/roadmap_v6.md`): tudo que der para
resolver por código (Python/PIL, GDScript, shader) ou com as ferramentas
grátis do PixelLab é feito assim; geração paga só quando o código não
resolve, sempre com `estimate=true` antes e dentro do teto de cada agente.

### Decisões do usuário

- **Tiles do mapa**: PixelLab **modo standard** (1 geração por tileset).
- **Criador de personagem**: **só por código** (troca de paleta), corpo
  único — sem gerar corpo nem roupas novas.

### Agentes e donos

| Agente | Responsabilidade | Dono de | Teto / gasto |
|---|---|---|---|
| **C — Criador de personagem** | cores de pele (6), cabelo (6) e roupa inicial (5) por shader de paleta; painel "Aparência" com prévia animada; aparência no save; teclado/gamepad | `character_visual.gd`, `lpc_appearance.gd`, `class_select.gd`, `game_state.gd`, `save_system.gd`, `assets/shaders/` | 0 / 0 |
| **M — Mobs, ícones e VFX** | lobo, esqueleto, Guerreiro Esqueleto, aranha e morcego corrigidos por código; números de dano acima da cabeça; ícones de arco e Escudo Arcano; apagar os scripts de ícones da v3 | `pl_mob_*`, `pl_npc_*`, ícones, `vfx.gd`, `tools/fix_sheets_v6.py` | 20 / 0 |
| **T — Tiles** | atlas `world_tiles.png` em arte PixelLab com o mesmo layout 8×6; `build_assets.py` sem atlas nem ícones | `assets/tiles/*`, `build_assets.py`, `tools/build_tiles_v6.py` | 40 / **17** |
| **W — Armas e itens do paper doll** | ângulo suave, armas legíveis, escudo de perfil, corda do arco, risco no tiro norte, gorro e manto | `pixellab_held.py`, `pixellab_hands.json`, `plb_*` (menos base/roupas), `check_paperdoll.gd` | 10 / 0 |

Depois: o coordenador acrescentou o **modo de teste** (`90905b7`), veio o
**QA** (`6d6686d`, `50946ee`, `115fd4f`, `ef55a58`) e a documentação
(este texto).

### Ordem de merge

Todos na `main` local, sem push:

1. `6eaa1b6` — C (criador de personagem, `ded2969`).
2. `44b091f` — M (`a102430` números de dano + scripts v3 apagados,
   `65fa985` correções de sheet e ícone).
3. `9beef91` — T (`20cc1ee`, tiles).
4. `d6bc43f` — W (`db15bb5` armas/escudos/gorro/manto e `1eb2e14`, o
   risco no `plb_base` — commit separado porque o `plb_base` é camada do
   C, que só recolore por shader sem tocar no PNG).
5. `90905b7` — modo de teste (coordenador).
6. `0c1aae4` — QA.

### Gerações gastas

| Quem | Gerações | O quê |
|---|---|---|
| T | 17 | 7 tilesets `create_topdown_tileset` standard (1 cada) + 1 lote de 64 objetos `create_1_direction_object` (10) |
| C, M, W, QA | 0 | só código |
| **Total** | **17** | saldo ~1056 de 2000 até a renovação (2027-01-22) |

### Decisões e porquês

- **Criador por troca de paleta, não por arte nova.** Cada cor por
  camada gerada no PixelLab custaria dezenas de gerações (roupa × todas
  as animações). Um shader (`palette_swap.gdshader`) troca só os pixels
  dentro de uma **faixa HSV** (assim contorno, roupa de baixo e cinto
  ficam intactos) e mapeia pela **luminância** entre cores-chave da arte
  original, então sombra continua sombra. As faixas foram medidas nas
  PNGs atuais; `tools/check_appearance_v6.gd` emula a conta na CPU e
  acusa vazamento. **Padrão = arte original sem shader** (nenhum custo
  para quem não muda nada). Itens equipados nunca mudam de cor.
- **Save versão 2** com `appearance`; save v1 continua carregando
  (aparência padrão). A aparência é aplicada **antes** da classe no load,
  para o boneco já remontar recolorido.
- **Correções de sheet por código e reprodutíveis**: `fix_sheets_v6.py`
  sempre lê a sheet **original** do git (`SRC_REV = 3c14878`) e grava por
  cima — rodar duas vezes dá o mesmo PNG. O custo disso: se um mob for
  regenerado no PixelLab, é preciso tirar o id do `FIXES` (senão volta a
  versão velha).
- **Lobo reduzido offline** (quadro 76 → 60, arte ~40 px), não
  regenerado: a regra "nada de redimensionar no jogo" vale para o jogo;
  redução offline revisada foi permitida pelo contrato e evitou gastar
  gerações.
- **Tiles: só os tiles "cheios" do tileset Wang.** O modo standard gera 16
  tiles de transição entre dois terrenos; usamos só os 2 cheios por
  tileset (repetem sem emenda) e fazemos as variações `_1`/`_2` por código
  no **meio** do tile, sem tocar nas bordas. **Mesmo layout 8×6 e mesmos
  nomes** de `TILES`: mapas e colisão continuam valendo sem repintar. As
  fontes baixadas ficam no repositório (`src_v6/`, com `.gdignore`) para
  remontar sem rede.
- **O PixelLab troca lower/upper às vezes**: `TERRAINS` no script diz
  explicitamente qual lado é qual terreno, conferido a olho. O par
  "tijolo marrom" saiu liso: a parede das casas virou a muralha recolorida.
- **Contorno depois de girar** (W): um contorno desenhado na grade se
  deforma ao girar em ângulos diagonais; girando a arte limpa e
  contornando depois, o contorno sai com 1 px em qualquer ângulo — o que
  combina com as 16 direções (passos de 22,5°) da v6.
- **Ângulo suavizado com histerese**: a medida do antebraço oscila
  alguns graus entre quadros; a média com os vizinhos mais a histerese
  (14°) acabou com o "pulo" da arma.
- **Corda do arco fora da grade**: desenhada como linha entre as pontas,
  vira um V até a mão que puxa no `shoot`. Por isso a grade do arco não
  tem a coluna da corda e a paleta precisa da cor `s`.
- **Retrato do card = paper doll** (QA): o sprite DCSS da classe não
  combinava mais com o jogo; o card mostra o próprio boneco (equipamento
  inicial e cores escolhidas). `SpriteLookup.for_class` ficou só como
  reserva.
- **Nicho com caveira raro** (QA): o peso de `brick_gray_1` na Cripta caiu
  de 1 para 0,25 (166 → 38 paredes). Como o sorteio gasta 1 número
  aleatório por célula, só os pesos mudaram e chão, tochas e colisão
  saíram idênticos.
- **Número de dano acima da placa** (QA): a placa de nome é HUD (desenhada
  por cima do mundo) e escondia o número que nascia logo acima da
  cabeça; inimigo ganhou folga maior (`NUMBER_PLATE_GAP`, chefe
  `NUMBER_BOSS_PLATE_GAP`).
- **Rótulos no mundo com cor própria** (QA): o `Label` do tema global é
  tinta escura (pensado para pergaminho) e o nome dos NPCs e do baú
  ficava ilegível em cima do mapa. Ganharam cor clara + contorno na cena.
- **Modo de teste em JSON** (coordenador): `data/debug.json` dá ouro e
  pontos de talento na partida nova e no F10, para o usuário testar loja e
  talentos sem farmar. Fica num arquivo de dados (fácil desligar) e não
  numa tecla escondida no código.

### QA

Checagem visual de cada classe (criador, retratos, paper doll), do mapa
novo e dos mobs corrigidos. Checagens (todas passaram na `main`), sempre com
save isolado: `--import` 2×, `--quit-after 600`,
`check_tile_collisions.gd`, `check_paperdoll.gd`, `check_journey_v5.gd`,
mais o `check_appearance_v6.gd` do agente C — jornada 1026 ok, aparência 171 ok, paper doll ok, colisões 0, todas com 0 falhas. Correções do QA: retratos dos cards
com o paper doll (`6d6686d`), cabelo sem os 53 pixels brancos soltos
(`50946ee`, nova correção `hair` no `fix_sheets_v6.py`), nicho com caveira
raro na Cripta (`115fd4f`) e número de dano acima da placa + nomes de NPC
e baú legíveis (`ef55a58`).

### Lições aprendidas

- **Código antes de geração rende muito**: a rodada inteira custou 17
  gerações (só tiles); o resto — criador de personagem, 5 mobs, 5 ícones,
  armas, escudos, gorro e manto — saiu de graça.
- **Correção reprodutível = ler do git, não do disco.** Um script que
  corrige "o arquivo atual" acumula correções a cada execução; lendo a
  versão original (`SRC_REV`) o resultado é sempre o mesmo.
- **Paleta medida tem prazo de validade**: as faixas HSV do criador valem
  para as PNGs de hoje. Regerou `plb_base`/`plb_hair`/`plb_tunic`/
  `plb_pants`? Refaça a análise e rode o `check_appearance_v6.gd`.
- **Ordem dos builds importa**: o `build_pixellab.py --outfit` remonta o
  `plb_hair` sem a limpeza do QA; depois dele sempre
  `python tools/fix_sheets_v6.py hair`.
- **Tema global x mundo**: cor de texto pensada para pergaminho não serve
  em cima do mapa. Rótulo no mundo precisa de cor própria.
- **Arte nova muda a leitura do resto**: com o mapa novo, coisas que
  estavam ok (nome do NPC, nichos com caveira,
  números de dano) passaram a incomodar — vale um QA visual depois de
  trocar qualquer camada grande de arte.

### Ressalvas conhecidas (v6)

- **Mapa**: grama uniforme; as flores ficaram grandes, com cara de
  "adesivo" colado na grama.
- **Vistas diferentes**: tiles standard saem em **high top-down**; os
  personagens são **low top-down**.
- **Sem transições de terreno** (bordas retas entre grama/terra/água) e
  **paredes sem autotile** (sem cantos/arremates).
- `door_open` das casas mostra a pedra da muralha (o tile é a muralha com
  o arco por cima).
- **Caverna**: o `limestone` no chão parece parede (peso em
  `tools/build_dungeons.gd`, `cave` → `floor`).
- **Cripta**: pouco contraste entre parede e chão.
- **Números de dano seguidos se encostam** (o deslocamento lateral é só
  ±7 px, `scripts/vfx/vfx.gd`).
- **Arco do Paladino aparece pouco** no retrato de frente.
- No **1º quadro do slash leste** a lâmina passa por cima do peito.
- Na **última frame do shoot leste** a corda fica reta ao lado das pernas.
- **Passo do chefe esqueleto** (walk sul) ainda modesto.
- **Bote da aranha** com pixels duplicados visíveis em zoom (o
  esticamento por código).
- **Morcego** ainda tem quadros de asa recolhida.
- Avisos **"sem animação shoot"** de algumas armaduras no build (a camada
  fica parada no tiro).
- **Mago masculino** (corpo único, decisão do usuário).
- **Cores do criador aparecem pouco no início**: a armadura inicial cobre
  a túnica e o gorro (do Mago) cobre o cabelo.
- **NPCs só com `walk`** (herdado da v5).

## Rodada v7 — parte 1 — 2026-12-22

### O que o usuário pediu

Plano grande da v7 (`docs/roadmap_v7.md`): mapa bem maior com 5 biomas
(floresta, deserto, planícies, neve e a cratera do **Cataclismo**), cada
um com cidades, vilarejos, tribos e dungeons; **mobs com level orientado
à área**; **itens lendários únicos** com habilidades próprias; **itens sem
level requerido** (quem sobrevive numa área alta pode sair com item muito
forte). Orçamento PixelLab do plano inteiro: até ~300 gerações. A **parte
1** é a fundação, testada nos 3 mapas atuais, com **0 gerações**.

### Agentes e donos

| Agente | Responsabilidade | Dono de | Gerações |
|---|---|---|---|
| **A — Regiões, level e loot** | regiões com faixa de level/bioma/tier, mob com level próprio e escala por fórmula, loot por tier com bônus de level, aviso de região perigosa, F11 | `data/regions.json`, `data/loot_tiers.json`, `data/mobs.json`, `enemy.gd`, `enemy_spawner.gd`, autoload `WorldRegions`, `data/debug.json` + F11 no `main.gd`, `tools/check_regions_v7.gd` | 0 |
| **L — Lendários** | 15 lendários (3 por bioma), esquema `effects`, `ItemEffects`, `LegendaryRegistry`, visual (cor do elemento, borda/brilho laranja), arte por código | `data/items.json`, `item_effects.gd`, `melee_fx.gd`, `projectile.gd`, `scripts/vfx/*`, `data/vfx.json`, UI de item, autoload `LegendaryRegistry`, ícones e `plb_legend_*`, `pixellab_held.py`, `tools/build_legendaries.py`, `tools/check_legendaries_v7.gd` | 0 |

Depois: **QA** (`4db19fa`) e esta documentação.

### Ordem de merge

Na `main` local, sem push:

1. `fa3ce0b` — A (`370dbca`).
2. `c32a298` — L (`92f777a`).
3. QA (`4db19fa`) — merge c077484.

### Gerações gastas

**0.** Ícones dos lendários = ícone do item base com mapa de gradiente +
contorno laranja; camadas do paper doll = sheet da arma base com troca
exata de paleta (armaduras/elmos: mapa de gradiente por luminância), tudo
em `tools/build_legendaries.py`.

### Decisões e porquês

- **Uma fórmula só para o level** (`enemy.gd`):
  `f(L) = 1 + 0,04(L−1) + 0,002(L−1)²`, HP/dano/XP × `f(level)/f(base)`,
  defesa × √, velocidade quase fixa (clamp 0,9–1,15). Linear nos níveis
  baixos (~5%/level, parecido com o crescimento do player: luta do mesmo
  level fica parelha) e quadrática nos altos (nv 60 mata nv 10 em poucos
  golpes, pedido do usuário). Velocidade quase fixa para um nv 10 bem
  equipado ainda conseguir **fugir**.
- **"O level do `mobs.json` é o level em que os stats valem."** Com isso
  ninguém precisa reescrever os números: os mobs de dungeon tiveram o
  level base subido para o meio da faixa nova (Goblin 4→6, Arqueiro 5→7,
  Esqueleto 5→6, Orc 7→9, Xamã 8→14, Troll das Cavernas 9→15, Guerreiro
  Esqueleto 5→13, Necromante 10→21) e lá eles ficam iguais ao que eram.
- **Regiões por retângulos em células + prioridade**, com região de fundo
  (`rects: []`) por mapa. Simples de editar à mão e serve sem mudança de
  código para o mapa grande da parte 2.
- **Loot por tier somado ao fixo**, não substituindo: os drops de quest e
  de mob continuam. Bônus por matar acima do level
  (`1 + min(0,05 × diferença, 1,5)`) premia exploração arriscada.
- **Aviso, não bloqueio**: região com min ≥ level + 4 mostra texto
  vermelho (60 s de intervalo por região). Passar correndo é permitido.
- **Lendário único por save** no `LegendaryRegistry` (save antigo =
  nenhum), marcado **ao cair no corpo** — assim não cai duas vezes
  enquanto o primeiro está lá.
- **Efeitos data-driven** (`effects` no `items.json`) e um ponto único de
  dano, `ItemEffects.deal_hit`, chamado por melee, projétil e (após o QA)
  magia de área. Passivos num **canal separado** do `Stats`
  (`set_equip_modifiers`), porque o `PerkSystem` substitui o canal dos
  perks inteiro. `damage_reduction_pct` com teto de 60% (nunca imortal);
  DoT ignora defesa (senão 3/s contra defesa 6 viraria 1/s).
- **`enemy.gd` intocado pelo L**: queimadura é um nó filho (`ItemBurn`)
  no alvo; lentidão usa o `apply_slow` que já existia. Contrato A ↔ L por
  `has_method`, então cada agente rodava sem o outro mesclado.
- **Itens sem level requerido**: conferido que nada no código exige level
  (só classe).

### QA

Checagem nova `tools/check_v7_integration.gd` (52 ok) com drops reais de
chefe/mobs da Cripta. Correções (`4db19fa`):

- **Magia de área sem efeitos de lendário**: o `SpellCaster` chamava
  `take_damage` direto; agora passa por `ItemEffects.deal_hit` e marca o
  crítico por alvo.
- **Lendário se perdia no corpo**: marcado ao cair, se o corpo sumisse
  sem ninguém pegar o item ele nunca mais caía. Agora corpo com lendário
  dura 300 s, o corpo que sai da árvore com o lendário dentro chama
  `LegendaryRegistry.release`, e o save ignora lendário em corpo. Vendido
  na loja continua "encontrado".
- Queimar/lentidão não se aplicam a alvo morto pelo próprio acerto;
  roubo de vida com HP cheio não cura nem solta efeito.
- `Equipment.clear()` agora emite `equipment_changed` (os passivos dos
  lendários ficavam ativos).
- Continuação de linha do F11 no `main.gd`.

Checagens finais (todas 0 falhas, save isolado): jornada 1041, aparência
171, regiões 279, lendários 406, integração 52, paper doll ok, colisões 0.

### Lições aprendidas

- **Contrato por `has_method` deixa agentes em paralelo de verdade**: A
  sorteava lendário antes de L existir e nada quebrava; ao mesclar L, o
  drop "ligou" sozinho.
- **Marcar algo único cedo exige caminho de volta**: `mark_found` ao cair
  no corpo evita duplicata, mas criou o caso "corpo sumiu = item perdido
  para sempre". Todo estado "reservado" precisa de um `release`.
- **Um ponto único de dano** (`deal_hit`) só vale se *todos* os caminhos
  usarem: a magia de área ficou de fora até o QA. Ao criar um hook, liste
  todas as chamadas de `take_damage` do player.
- **`--script` compila antes dos autoloads**: checagens que citam
  `class_name` que usa autoload quebram no parse; carregue com `load()`.
- **Sinal "por slot" também no `clear()`**: quem escuta mudança de
  equipamento (passivos) não percebe um reset que só emite `changed`.

### Pendências (v7 parte 1)

- **Loja vende lendário sem confirmação** (`scenes/ui/shop_panel.gd:198`,
  `_on_sell_pressed`): um clique e o item único se vai para sempre.
- **`region_at` percorre todas as regiões**: ok com 18, mas na parte 2
  (mapa grande, centenas de regiões, consultado a cada spawn e a cada
  0,25 s) vale indexar por mapa.
- Só lendários de **floresta** caem hoje (não há regiões dos outros
  biomas até a parte 2).
- Respawn ainda usa o level base, não o sorteado.

## Rodada v7 — parte 2 — 2026-12-22

### O que o usuário pediu

A parte 2 do plano da v7 (`docs/roadmap_v7.md`, contrato "Parte 2 —
Mundo grande"): **um mapa bem maior**, com os 5 biomas e seus
assentamentos — Floresta (1 cidade grande, 3 vilarejos, tribos),
Planícies (2 cidades, uma portuária, 6 vilarejos), Deserto (1 cidade, 5
vilarejos, tribos), Neve (2 cidades, uma em ruínas, 3 vilarejos) e a
cratera do Cataclismo (só dungeons e mobs, nv 70–100). Sem foco em
quests; mobs ainda os existentes (os de bioma vêm na parte 3), dungeons
novas só como entradas reservadas (parte 4), NPCs nas cidades novas na
parte 5. Teto de gerações PixelLab da parte: **60**.

### Agentes e donos

| Agente | Responsabilidade | Dono de | Gerações |
|---|---|---|---|
| **G — Gerador do overworld** | overworld contínuo 600 × 450 por script, cidade da v6 colada, assentamentos, estradas, rio/lagos, costa, cratera, regiões, spawners, placas, entradas "Em breve", migração do save | `tools/build_overworld.gd`, `world_overworld.tscn` + `overworld_tiles.tscn`, `data/world_layout.json`, `data/regions.json`, `world_manager.gd`, `save_system.gd` (migração), `world_town.tscn` (apagado), `check_tile_collisions.gd`, source 1 do `world_tileset.tres`, placeholder do atlas, `tools/check_overworld_v7.gd` | 0 |
| **B — Arte dos biomas** | atlas `biome_tiles.png` 8 × 9 no layout fixo, fontes PixelLab, montagem por código | `assets/tiles/biome_tiles.png`, `assets/tiles/src_biomes/`, `tools/build_biome_tiles.py`, `assets/CREDITS.md` (seção de biomas) | **28** |
| **P — Desempenho e mapa** | spawners dormentes, índice espacial das regiões, pré-render do mapa, minimapa em mapa grande, mapa-múndi com névoa, grade rápida | `enemy_spawner.gd`, `world_regions.gd`, `scenes/ui/minimap.*`, `scenes/ui/world_map.*`, `map_render.gd`, autoload `MapFog`, `grid.gd`, ação `world_map`, `tools/check_perf_v7.gd` | 0 |

Coordenador: contrato e layout do atlas (`35dc04d`), hook do `MapFog` no
`SaveSystem` (`49b10a0`), uid da checagem (`f05b713`) e o cursor do mouse
nos menus (`f55d035`). Depois: **QA** (`b1baed5`) e esta documentação.

### Ordem de merge

Na `main` local, sem push:

1. `6db9d96` — G (`d8aaff0`).
2. `19ad37e` — P (`73b9661`).
3. `b80707f` — B (`1080c08`).
4. `49b10a0` — hook do `MapFog` no save (coordenador); `f05b713` uid.
5. `f55d035` — cursor do mouse visível com o jogo pausado (coordenador,
   direto na `main`).
6. QA (`b1baed5`) + esta documentação — merge merge `0f23407`.

### Gerações gastas

**28** (teto 60; saldo PixelLab ~1028): 18 tilesets
`create_topdown_tileset` standard (15 usados + 3 descartados: estrada/grama
sem textura, neve com manchas, calçamento em fileiras de tijolo) e 1 lote
`create_1_direction_object` de 64 candidatos (10 gerações). Variações,
crista de duna, neve (textura do gelo recolorida), trilha na neve,
obsidiana, calçamento, cercas e sombras: por código. G, P, QA e docs: 0.

### Decisões e porquês

- **Mundo gerado por script, não pintado**: 270 mil células não se pintam
  à mão, e o gerador determinístico (seed no `world_layout.json`) permite
  mudar o mundo editando JSON e gerar de novo em ~8 s. Custo: a cena
  gerada não aceita edição manual.
- **Layout em dados, regras no código**: assentamentos, estradas, rios,
  lagos, cratera, faixas de level e `biome_mobs` ficam no JSON; onde cada
  bioma fica (ruído + limites) está no gerador. Assim a parte 3 troca
  mobs sem tocar em código.
- **Cidade da v6 colada sem deslocamento** (centro em 0,0): as posições
  salvas no mapa `town` valem iguais no `overworld`, então a migração do
  save (v3, `SaveSystem.migrate`) é só trocar o `map_id` e os ids de
  pickups; `town` ficou como apelido (`MAP_ALIASES`). A placa do Bastião
  foi para um poste na praça (QA: cobria o nome da Curandeira).
- **Level pela distância da estrada** (`road` ≤ 14, `wild` ≤ 34, `deep`
  além): explorar fora da estrada é mais perigoso, como pedido, sem
  precisar desenhar sub-regiões à mão.
- **Spawner sorteia o mob na geração** e guarda o pool em
  `metadata/mob_pool`: o jogo não lê o layout em runtime; a parte 3 só
  edita `biome_mobs` e gera de novo.
- **Atlas com nomes fixos antes da arte** (`biome_tiles.json`, feito pelo
  coordenador): G pintou por nome com um placeholder de cores chapadas
  enquanto B gerava a arte; ao mesclar B, nada precisou ser repintado.
- **Dormência só em mapa grande** (lado > 160 células): raio 40, folga 8,
  checagem 2×/s com fase aleatória; mob recolhido sem loot/XP. Dungeons
  continuam como antes. Respawn passou a usar o level real.
- **Índice de regiões por baldes de 16 células**, com a busca antiga
  mantida como `region_at_linear` para provar equivalência no teste.
- **Um pré-render para minimapa e mapa-múndi** (`MapRender`, cor média do
  tile, cache estático): o overworld é desenhado uma vez por sessão.
- **Mapa-múndi na tecla M, minimapa na N**: o contrato pôs o mapa-múndi
  na M (a tecla "mapa" de costume); o minimapa foi para a N. No controle,
  L3 continua no minimapa e R3 abre o mapa-múndi.
- **Névoa em quadradinhos de 4 × 4 células** (`MapFog`, raio 14), salva
  comprimida no save (`map_fog`); o minimapa grande usa a mesma névoa
  (QA: antes ele entregava o mapa inteiro).
- **Entradas de dungeon já no mapa, fechadas**: `MapExit` abre sozinho
  quando o mapa existir em `WorldManager.MAPS` — a parte 4 não precisa
  achar lugar para elas.
- **Cursor do mouse com o jogo pausado**: a crosshair roda com
  `process_mode = ALWAYS`, some e devolve o cursor do sistema em menus,
  diálogos, loja e mapa-múndi (antes não dava para ver onde clicar).

### QA

Correções (`b1baed5`):

- Placa do Bastião do Carvalho num poste na praça (`TOWN_SIGN_CELL`),
  em vez de flutuar sobre o corredor norte em cima do nome da Curandeira.
- Minimapa grande (N) mostrava o mapa inteiro sem névoa: agora usa o
  `MapFog` e esconde saídas/mobs em áreas não visitadas.
- `hud.gd`: tecla de reserva do minimapa de M para N.
- `check_perf_v7`: sem `--fixed-fps 60` avisa e sai com código 1 (o Godot
  não repassa a opção em `OS.get_cmdline_args`; detecta pelo delta).

Números medidos: carga a frio do overworld **~2,8 s** no 1º frame (o
`TileMapLayer` 600 × 450); volta de dungeon ~1,85 s sob o fade; ~120 FPS
andando.

Checagens finais (todas 0 falhas, save isolado): aparência 171, jornada
1041, lendários 406, overworld 197, paper doll ok, desempenho 55 (com
`--fixed-fps 60`), regiões 770, colisões 0, integração 52.

### Lições aprendidas

- **Scratchpad compartilhado entre agentes precisa de subpastas** (uma por
  agente/tarefa): os agentes em paralelo usavam a mesma pasta temporária
  para prévias, saves de teste e PNGs, e arquivos com o mesmo nome podiam
  ser sobrescritos ou apagados por outro agente.
- **Contrato de nomes antes da arte** destrava o paralelismo: o JSON do
  atlas fixo deixou G e B trabalharem ao mesmo tempo sem conflito.
- **Checagem de desempenho headless precisa de tempo fixo**: sem
  `--fixed-fps` os frames headless são curtíssimos e a caminhada não
  termina; e o Godot não mostra essa opção ao script — a checagem
  detecta pelo `delta`. Documentar o comando junto com a checagem.
- **Mapa gerado = conteúdo no gerador**: nós que antes viviam na cena
  (NPCs da cidade, spawners das clareiras) viraram constantes do gerador;
  quem for editar precisa saber disso (está no `adding_content.md`).
- **Atalho mudado em um lugar só**: o `project.godot` passou o
  `toggle_minimap` para N, mas a reserva em runtime do `hud.gd` (usada se
  a ação faltar) continuava em `M`, a tecla do mapa-múndi — o QA corrigiu.
  Ao mudar um atalho, procure todos os lugares que registram a ação.
- **Mapa grande pesa na carga, não no frame**: dormência e índice
  resolveram o frame; a travada de ~3 s na carga é do `TileMapLayer`
  inteiro e pede streaming.

### Pendências (v7 parte 2)

- **Travada de carga** (~2,8 s a frio, ~1,85 s ao voltar de dungeon):
  carregar o `TileMapLayer` por chunks/streaming ou manter o overworld em
  memória enquanto o player está numa dungeon.
- **Transições entre biomas em escadinha** (bordas por célula, sem tile
  de transição).
- **Chão da ruína (Valgelo) ruidoso** demais.
- **Aviso de região perigosa fica alguns segundos** depois de sair da
  região (`world_regions.gd:403`, `check_danger`).
- **Cais do Porto da Bruma** não conferido em tela.
- **Placas de mobs vizinhos se sobrepõem** (`scenes/ui/nameplate.gd`).
- **HUD cobre o canto do minimapa grande**.
- **Spawn em (0,0) vs `PlayerSpawn` em (−1,−1)**: a BFS de alcance do
  gerador parte de (−1,−1); conferir qual é o ponto real de partida.
- Herdadas: loja vende lendário sem confirmação
  (`shop_panel.gd`, `_on_sell_pressed`); NPCs só no Bastião.

## Rodada v7 — parte 3 — 2026-12-22

### O que o usuário pediu

A parte 3 do plano da v7 (`docs/roadmap_v7.md`, contrato "Parte 3 —
Mobs por bioma"): trocar os mobs emprestados da parte 2 por **mobs
próprios de cada bioma** — ~12 mobs novos marcantes gerados no PixelLab e
o resto por **variantes por código** (recolor), cada um com level base no
meio da faixa do bioma, loot fixo com material novo do bioma e ícone por
código. Teto de gerações da parte: **240** (N1 110 + N2 130; V 0).
Antes de começar, o usuário pediu um modo de teste melhor: **godmode
(F12)** e **teleporte** pelo mapa-múndi (`febf0d3`).

### Agentes e donos

| Agente | Responsabilidade | Entregou | Gerações |
|---|---|---|---|
| **V — Variantes por código** | 16 variantes recoloridas de mobs existentes | `tools/build_variants_v7.py` (reprodutível, lê as sheets base do git em `0564d68`; `--no-data`, `--preview=`, ids; `mods` por variante), sheets `pl_mob_<variante>`, 16 materiais com ícone, `tools/check_mobs_v7_v.gd` | 0 |
| **N1 — Floresta, planícies e tribos** | `tribal_warrior`, `tribal_shaman`, `blighted_treant`, `bandit`, `wild_boar`, `nomad_raider` | sheets PixelLab, 6 materiais com ícone por código, `tools/check_mobs_v7_n1.gd`, linha no CREDITS | **63** |
| **N2 — Deserto, neve e cataclismo** | `mummy`, `giant_scorpion`, `yeti`, `frost_wraith`, `magma_golem`, `void_horror` | sheets PixelLab, `tools/build_mobs_v7_n2.py` (ícones + retoques, marca `v7_n2_fix`), `tools/check_mobs_v7_n2.gd`, linha no CREDITS | **70** |

Os três só **acrescentaram** chaves em `mobs.json`/`appearance.json`/
`items.json`; o coordenador juntou por JSON. A integração no mundo
(`biome_mobs`, acampamentos, regerar o overworld) ficou para o QA.

### Ordem de merge

Na `main` local, sem push:

1. `0564d68` — contrato da parte 3 (coordenador).
2. `d1132e6` — V (`8cf7eb2`).
3. `bc577af` — N2 (`a5d1eb0`).
4. `339fca2` — N1 (`40f9c96`).
5. Integração/QA (`aee38b9`, `2e4b60b`, `d614a3b`) + esta documentação —
   merge merge `4656ba3`.

### Gerações gastas

**133** (teto 240; saldo PixelLab ~895): N1 63 (≈ 10,5 por mob) e N2 70
(≈ 11,7 por mob) — personagem `create_character` v3 ou Pro Flash (corpos
estranhos: escorpião, horror) + `animate_character` em pixminimax (walk
pelo template `walking`, ataque e morte custom). Variantes, ícones dos 28
materiais, retoques de sheet, VFX e QA: 0.

### Decisões e porquês

- **Variantes por recolor com rampa por luminância** (V): trocar o matiz
  mantendo o sombreamento e o contorno dá 16 mobs coerentes com a arte da
  v5 sem gastar nada; a silhueta não muda (o Chacal não ficou "mais
  magro" — aceitável). Entrada lida do git para o script ser
  reprodutível, como o `fix_sheets_v6.py`.
- **Stats das variantes pela fórmula + `mods`**: o level base é o meio da
  faixa do bioma e os números saem da mesma fórmula do `enemy.gd`;
  ajustes finos ficam em `mods` no script (não no JSON, que é regravado).
- **Mobs novos só onde a silhueta importa**: humanoides das tribos,
  árvore, javali, múmia, escorpião, yeti, espectro, golem e horror — o que
  um recolor não resolve.
- **pixminimax para animar** (mais barato que skeleton) — o problema da
  "arma grudada" só importa no paper doll do player, não em mob.
- **Retoque por código antes de regerar** (N2): quadros de magia
  cortados e manchas soltas consertados no `build_mobs_v7_n2.py`; a marca
  `v7_n2_fix` no manifesto evita retocar duas vezes.
- **Pools em dados, `spawn_min` no gerador** (QA): o coração e as
  passagens da cratera e a mata fechada recebiam poucos spawners pelo
  sorteio por chunk; `_reinforce_spawners()` completa um mínimo por pool
  **depois** de tudo, com RNG próprio (seed + 7), para não mexer nos 491
  spawners anteriores. Total: 505.
- **Ordem da lista conta**: com seed fixa, mudar a ordem muda qual mob
  sai em cada spawner; o Horror do Vazio foi para o topo da lista do
  coração (4 em vez de 1).
- **Balanceamento por simulação, não no olho** (QA): o
  `tools/sim_balance_v7.gd` usa as funções do jogo para montar a tabela
  pool × mob contra cavaleiro e mago do mesmo level e o cataclismo contra
  player abaixo da faixa, com alertas de sanidade.

### QA

Correções e integração (`aee38b9`, `2e4b60b`, `d614a3b`):

- `biome_mobs`: cada bioma/faixa/acampamento/ruína/cratera com os mobs
  próprios, elites com peso menor; overworld regerado (só mudaram os
  `mob_id`; posições iguais). `spawn_min` {`cataclysm_core` 10,
  `cataclysm_pass` 6, `forest_deep` 12} e Árvore Apodrecida com peso 3 na
  mata fechada.
- Balanceamento: Cão Infernal sem o +15% de dano (176 → 153), Lobo da
  Neve −12% (74 → 65), Troll de Cinzas −5% (227 → 216), Escorpião
  Gigante 52 → 46, Golem de Magma 240 → 220 — mobs normais não passam o
  DPS dos elites; elites do cataclismo deixam ~6 golpes ao cavaleiro do
  mesmo level.
- VFX do `ice_lance` do Espectro Gélido (`data/vfx.json`: rastro
  `ice_trail` + impacto novo `ice_shatter_small`); antes o `ice_lance`
  não tinha entrada em `projectiles`.
- `tools/build_mobs_v7_n1_icons.py`: o script dos ícones do N1 só existia
  no scratchpad do agente; agora está no repositório e reproduz os PNGs
  byte a byte.

Checagens finais (todas 0 falhas, save isolado): aparência 171, jornada
1069, lendários 406, mobs N1 295, N2 223, V 498, overworld 197, paper
doll ok, desempenho 55 (`--fixed-fps 60`), regiões 784, colisões 0,
integração 52, `sim_balance_v7` 0 alertas.

### Lições aprendidas

- **Script de arte tem que ir para o repositório**: os ícones do N1 foram
  feitos por um script que ficou no scratchpad; sem ele não daria para
  refazer. Todo PNG feito por código precisa do script em `tools/`.
- **Sorteio com seed fixa engana em pool pequeno**: peso 2 de 8 não
  garante nenhum mob num pool com 6 spawners. Contar os `mob_id` na cena
  depois de gerar (e usar `spawn_min`/ordem) evita mob "sumido".
- **Reforço com RNG próprio** preserva o resto do mapa: acrescentar
  spawners no fim, com outra seed, não reembaralha o que já existia.
- **Simular antes de jogar**: a tabela do sim achou variantes normais com
  mais DPS que os elites (Cão Infernal) em segundos, sem precisar subir
  um personagem até o nv 85.
- **pixminimax barateia, mas pede revisão por direção**: os defeitos que
  sobraram são quase todos na direção norte/oeste ou no cadáver — revise
  essas antes de aceitar.

### Pendências (v7 parte 3)

- **Skill sem teto** (`scripts/combat/stats.gd:322`, `compute_damage`):
  o bônus de dano por skill (`SKILL_DAMAGE_PER_LEVEL`) não tem limite;
  em level alto pode desequilibrar (o sim só estima o skill).
- **Mago frágil no cataclismo**: pela simulação, o mago do mesmo level
  perde para vários mobs da cratera sem curar (o cavaleiro passa).
- **Placas de nome sobrepostas** com mobs vizinhos
  (`scenes/ui/nameplate.gd:124`) — mais visível agora, com mobs grandes
  em grupo.
- **Pools pequenos sensíveis ao sorteio**: Escorpião Gigante (2
  spawners), Xamã Presa-Rubra (3), Horror do Vazio (4) dependem da seed,
  do peso e da ordem na lista.
- **Cor do projétil do xamã**: é o `fire_bolt` com cor vermelha; falta
  conferir/ajustar em tela.
- **Arte (ressalvas dos agentes)**: Xamã perde o cajado no cast lateral;
  rastro no golpe para oeste do Bandoleiro; cadáver achatado do
  Saqueador; Javali de costas anda pouco; Escorpião escuro demais na
  areia; Golem de costas parece de frente; Chacal é só recolor do lobo
  (não ficou mais magro); brasas das variantes do cataclismo são só cor
  (sem emissão/luz real).
- Herdadas da parte 2: travada de carga do overworld, transições em
  escadinha, aviso de região que persiste, HUD sobre o minimapa grande,
  loja vende lendário sem confirmação, NPCs só no Bastião.

## Rodada v8 — 2026-12-22

### O que o usuário pediu

Controles e interface (`docs/roadmap_v8.md`), antes da parte 4 da v7:
ataque padrão (clique / RT) remapeável como qualquer ataque, com padrão
por classe (Paladino = flecha simples; Mago = "impulso de ar + faísca",
magia fraca); level-up só com mensagem + indicador de pontos, sem janela;
barras de vida/vigor/mana/XP refeitas e discretas (Diablo); inventário em
**lista** com o equipamento em volta de um **boneco**; um menu que explique
os **skills**; **um menu de personagem só, com abas** (atalhos abrem na aba
certa); e **travar mira** num alvo.

### Agentes e donos

| Agente | Responsabilidade | Entregou | Gerações |
|---|---|---|---|
| **H — HUD** | `hud.gd`/`hud.tscn` (menos a barra de magias), aposentar o `perk_level_up` | `hud_orb.gd`, `hud_xp_line.gd`, texturas em `build_ui_textures.py` → `hud_v8()`, faixa "Nível N" + `TalentSeal`, `Minimap.big_rect` calculado pelo HUD, `tools/check_hud_v8.gd` (com `--shots=`) | 0 |
| **K — Combate e controles** | `player.gd`, `spell_caster.gd`, `spells.json`, `classes.json`, `spell_bar.gd`, `[input]` | `SpellCaster.primary` (+ `basic`, `gear_scale`, `primary_attack`), `attack_picker.gd`, Golpe/Flecha Simples/Faísca do Vento (VFX em `vfx.json`, ícones em `tools/build_icons_v8.py`), travar mira + `target_marker.gd`, minimapa do controle para o botão 15, `tools/check_controls_v8.gd` (81 ok) | 0 |
| **M — Menu de personagem** | `character_menu.*` novo, inventário, árvore, mapa-múndi, abas novas | `CharacterMenu` com contrato de provedor, inventário refeito (lista, ordenar/filtrar, boneco, soltar), `skills_tab.gd`, `quest_log_tab.gd`, zoom do mapa no analógico direito, `tools/check_menu_v8.gd` (119 ok) | 0 |

### Ordem de merge

Na `main` local, sem push:

1. `f0a878e` — contrato da v8 (coordenador).
2. `6fc179c` — H (`5c11b3f`).
3. `bc3c62a` — K (`2c33ba4`).
4. `aa358c6` — M (`2007879`, `85ecea0`; este ajustou `check_perf_v7` e
   `check_journey_v5` ao menu com abas).
5. `edb1563` — ajustes do coordenador: tirou o toast "Você subiu para o
   level N!" do `player.gd` (duplicava a faixa do HUD), **apagou** o
   `perk_level_up.*` (o H tinha deixado um stub inerte para não quebrar o
   player e as checagens antigas) e fez o `check_controls_v8` ignorar
   `menu_tab_*` na busca de teclas repetidas.
6. Esta documentação.

Logo depois, já como começo da v9 (`1e77505`, `b224863`): `PerkSystem` e
`SpellDB` também leem `data/perks/*.json` e `data/spells/*.json`, e o
`SpellCaster` ganhou `"type": "ability"` (magia com script próprio).

### Gerações gastas

**0** PixelLab. Orbes, selos e moeda por `build_ui_textures.py`; ícones dos
três ataques básicos e o projétil da Faísca por `build_icons_v8.py`; VFX
da Faísca em `vfx.json`.

### Decisões e porquês

- **Ataque padrão = um slot a mais do SpellCaster**, não um caso especial
  no player: o clique usa a mesma rotina de lançar (`_cast_spell`), então
  qualquer magia vira ataque padrão de graça. O Golpe é uma "magia" do
  tipo `melee` que o SpellCaster recusa e o player trata — o corpo a corpo
  antigo continua igual (dano, custo, 3 tiles).
- **Básicos com `basic: true`** aparecem no seletor sem talento; os
  outros são `PerkSystem.known_spells()`. Escolha inválida (reset da
  árvore) volta sozinha para o padrão da classe em `get_primary()`, sem
  precisar de migração.
- **`gear_scale`**: a Faísca custa 0 e sai a cada 0,45 s; com o poder
  mágico inteiro ela passaria o Magic Bolt em level alto.
- **Travar mira só no que está na tela** e soltar ao sair dela: evita
  atirar em algo que o jogador não vê. Ciclo "sem repetir os visitados" e
  soltar no fim dá um jeito de destravar com o mesmo botão.
- **Mira travada pela própria API de mira** (`get_aim_direction` /
  `get_aim_point`): SpellCaster, golpe e crosshair já perguntavam ao
  player, então nada mais precisou mudar.
- **L3 para travar, minimapa no Share (15)**: o roadmap descartou R3 (é o
  mapa); L3 é fácil de apertar no meio da luta, e o minimapa é usado
  menos. Controle sem Share ainda tem `N` no teclado.
- **Menu adota os painéis antigos** em vez de reescrevê-los: o contrato de
  provedor (`get_tab_content`, `attach_menu`, `on_tab_shown`…) move o
  Control para dentro da aba e mantém `open()/close()/is_open()` falando
  com o menu — loja, saque, checagens antigas e o HUD do H continuaram
  funcionando.
- **H dependia de M via `has_method`**: `open_talents()` usa o
  `CharacterMenu` se existir, senão a árvore antiga; os dois puderam
  trabalhar em paralelo.
- **Ações de aba repetem teclas de jogo** (`E`, LB/RB) de propósito: só
  valem com o menu aberto e o jogo pausado.
- **Zoom do mapa no analógico direito**: LB/RB passaram a trocar de aba.

### QA

Cada agente rodou as `check_*.gd` (perf com `--fixed-fps 60`) com save
isolado, mais a sua checagem nova: controles 81 ok, menu 119 ok, HUD 0
falhas (1280×720 e 1920×1080, com screenshots).

### Lições aprendidas

- **Dois avisos para o mesmo evento**: o player já mandava um toast no
  level-up e o HUD novo pôs a faixa; só apareceu juntando os dois. Ao
  trocar a forma de avisar algo, procure todos os ouvintes do signal
  (`player_leveled_up`) e todos os `toast_requested` do mesmo assunto.
- **Stub para aposentar arquivo de outro dono**: o H não podia mexer no
  `player.gd` (do K), então deixou o `perk_level_up` inerte; o coordenador
  apagou depois do merge. Funciona, mas precisa entrar na lista do
  coordenador.
- **Checagem de teclas repetidas precisa saber de contexto**: ações que só
  valem com o jogo pausado (`ui_*`, `menu_tab_*`) podem repetir teclas de
  jogo — o conflito no `project.godot` era esperado no contrato.
- **Evento simulado não move o cursor do SO**: `get_global_mouse_position()`
  ignora `InputEventMouse` falso nas checagens headless; guardar a posição
  do último evento (`mouse_world_position`) deixou o mesmo código testável.
- **`mouse_filter` de HUD decorativo**: para ter tooltip, orbes e linha de
  XP passaram a capturar o mouse — e o player trata "mouse sobre Control"
  como "não atacar". Ver pendências.

### Pendências (v8)

- **Clique sobre o orbe ou a linha de XP não ataca**: eles têm
  `mouse_filter = PASS` (tooltip) e o `player.gd` ignora o `attack` quando
  `gui_get_hovered_control()` não é null. Solução provável: ignorar
  Controls do HUD que não são botões, ou tooltip sem capturar clique.
- **Inventário mostra "outra classe"** em equipáveis que a classe não usa
  (também na loja). Vai sumir na v9, quando o personagem deixar de ter
  classe (`docs/roadmap_v9.md`).
- O slot dourado do ataque padrão só abre o seletor pelo **mouse**; no
  controle o caminho é o botão "Ataque: …" da aba Talentos.
- Herdadas: travada de carga do overworld, placas de nome sobrepostas,
  loja vende lendário sem confirmação, aviso de região que persiste,
  transições entre biomas, cor do projétil do xamã, skill sem teto, mago
  frágil no cataclismo.

## Rodada noturna — 2026-12-22 → 2026-12-23

O usuário pediu para o coordenador seguir sozinho até de manhã
(`docs/plano_noturno.md`): v8 final, v9, v7 partes 4 e 5, pendências e um
resumo. Merge na `main` local sem pedir ok, sem push; agentes por papel
em worktrees, save real nunca tocado, checagens antes de cada merge, teto
da noite de 60 gerações PixelLab (gastas **13**). Ordem real dos merges
depois da documentação da v8 (`142a7ef`): v7 parte 4 (`9e30d2a`) → v9 S
(`f8a240b`), U (`e295679`), T1 (`2854470`), T2 (`b11060d`) → v7 parte 5
(`2da6d28`) → pendências (`2fe700f`) → QA v9 (`0efe216`) → esta
documentação.

## Rodada v9 — 2026-12-22/23

### O que o usuário pediu

Personagem **sem classe** (`docs/roadmap_v9.md`): tirar as travas de
classe dos itens; na criação, distribuir pontos de skill e mostrar a
classe mais parecida (só informativo); 16 classes com skills e
habilidades coerentes; **árvore livre** com todas as habilidades; +1
ponto de árvore e +1 de skill por nível; skill não sobe mais pelo uso.
Backlog da árvore: transmutação (animais, inimigo, outras), portais,
invocações, invisibilidade, encantamento de arma (inclusive sangue) e
mais variedade (auras, armadilhas, provocação, contra-ataque, investida,
piscar, escudo de mana, maldições, cura em área, ressurreição, roubo de
mana, explosões em cadeia, chuva de flechas, disparo múltiplo, giro).

### Agentes e donos

| Agente | Responsabilidade | Entregou | Gerações |
|---|---|---|---|
| **Coordenador** (antes) | contrato técnico | `PerkSystem`/`SpellDB` leem `data/perks/*.json` e `data/spells/*.json` (`1e77505`); tipo `"ability"` no `SpellCaster` (`b224863`) | 0 |
| **S — sistema** | `stats.gd`, criação, itens, migração | 10 skills (`SKILL_IDS`, `SKILL_INFO`, teto 100, `skill_mult` 5%/pt, crescimento de atributos, regen), criação por pontos (`class_select`), 16 arquétipos (`data/archetypes.json`, cosseno), `classes.json` = `adventurer` + `skill_kits`, fim das travas e do skill-up por uso, árvore livre no `PerkSystem`, save v4 + `LEGACY_CLASS_SKILLS`, `check_skills_v9.gd` | 0 |
| **U — interface** | `perk_tree.gd`, `skills_tab.gd`, selo | árvore livre de 16 ramos (lista em 2 colunas, grafo, busca, filtro por skill), aba Skills com `+` e arquétipo, `skill_ui.gd`, selo com bolinha de skill, `check_ui_v9.gd` | 0 |
| **T1 — ramos físicos** | `data/perks/physical.json`, `data/spells/physical.json`, `scripts/abilities/*` | 8 ramos × 7 nós, 31 habilidades; `ability_util.gd`; invisibilidade, encantamentos (7 elementos, sangue), armadilhas, investida/salto/piscar, giro, disparo múltiplo/chuva, provocação, contra-ataque; metas `v9_invisible`/`v9_taunted`/`v9_backstab`; flag `keeps_stealth`; `check_abilities_v9_t1.gd` | 0 |
| **T2 — ramos mágicos** | `data/perks/arcane.json`, `data/spells/arcane.json`, `scripts/abilities/*`, `scripts/allies/` | 8 ramos × 8 nós, 28 magias; `arcane_util.gd`; invocações (`ally.gd`), transmutação (`CharacterVisual.morph`), portal + `portal_picker` + portal de volta, maldições, cura em área, dreno, corrente, escudo de mana, ressurreição (`arcane_hooks.gd`); `check_abilities_v9_t2.gd` | 0 |
| **QA v9** | balanceamento, integração | `tools/sim_balance_v9.gd`, `tools/check_v9_integration.gd`, rótulos pt-BR (`EFFECT_LABELS`/`PERCENT_KEYS`/`FLAG_LABELS`), `data/perks.json` = `{}`, mira em alvo liberado, `PerkTree.fit_font`, "Magic Bolt" → "Projétil Mágico" | 0 |

### Ordem de merge

1. `1e77505`, `b224863` — contrato técnico (coordenador, ainda na v8).
2. `f8a240b` — S (`3e50b4f`).
3. `e295679` — U (`909ee0d`).
4. `2854470` — T1 (`79d31db`).
5. `b11060d` — T2 (`447534c`); o utilitário do T2 foi renomeado para
   `arcane_util.gd` no merge (o T1 já tinha `ability_util.gd`).
6. `44ccc81`, `ac54cb4` — ajustes do coordenador: ramos longos em 2
   colunas; checagens ajustadas à API real (selo, arquétipo, godmode nas
   dungeons); uids.
7. `0efe216` — QA (`00c03a4`, `b9e96dd`, `ee23cca`, `eb8cb7f`).

### Gerações gastas

**0** PixelLab. Ícones por `tools/build_icons_v9_t1.py` e
`build_icons_v9_t2.py`; 64 VFX novos em `data/vfx.json`; transmutações e
invocações reaproveitam sprites com tint/escala.

### Decisões e porquês

- **Fórmula única por ponto** (`1 + 5%`): fácil de explicar na tela
  ("Cada ponto: +5%…") e de simular. Defesa e cura escalam **menos**
  (2% e 2,5%) — com 5% a armadura pesada ficava imune e uma build de cura
  curava mais que 3 mobs batendo (medido no `sim_balance_v9`).
- **Arquétipo por cosseno**: só a proporção importa, então o nome não
  muda ao subir de nível se você mantém o estilo; e 16 perfis num JSON
  são fáceis de mexer.
- **Kit pelas 2 skills mais altas** (não pelo arquétipo): o jogador vê
  na hora o que cada ponto dá; arquétipo continua só nome.
- **Árvore = 1 ramo por arquétipo, livre entre ramos**: o pedido era
  "todas as habilidades disponíveis"; dentro do ramo os `requires` dão a
  progressão.
- **Pastas `data/perks/` e `data/spells/`** com chaves somadas: T1 e T2
  trabalharam em paralelo sem conflito de merge.
- **`"type": "ability"` com script**: cada mecânica nova é um script
  pequeno + JSON, sem crescer o `SpellCaster`.
- **Migração devolvendo pontos** em vez de adivinhar a build: o jogador
  redistribui; inventário fica.
- **QA**: invocações sem fator de nível no dano, vida +2%/nível, teto
  geral 4 aliados (druida nv 50 tinha 4.600 de DPS contra 400 do mago);
  Dreno 50% → 30% e recarga maior; mana por ponto mágico 0,35 → 0,15/s
  (teto 12 → 8); Elemental 1 → 2 de vida por ponto.

### QA

`check_v9_integration.gd` (119 ok): 5 personagens (bárbaro, necromante,
druida, assassino, curandeiro) criados por pontos, F11, pontos pela aba
Skills, nós em 2 ramos, combate com IA no overworld e em dungeon, aliados
nunca ferem o player, Mimetismo, invisibilidade, provocação,
ressurreição, portal (inclusive de dentro da dungeon), mira em alvo
liberado e save v3 → v4 jogável; um Logger próprio falha com qualquer
erro de script/engine. `sim_balance_v9.gd`: 9 builds contra todos os
pools e chefes, 0 alertas. Margem média 1×1 / contra 3 depois do QA:
bárbaro 38,0/15,5, cavaleiro 33,6/16,8, assassino 12,7/2,3, monge
23,3/4,6, arqueiro 11,1/2,5, mago 9,9/1,7, necromante 46,3/18,1, druida
36,4/9,3, curandeiro 46,2/17,4.

### Lições aprendidas

- **Toda chave nova de efeito precisa de rótulo**: os agentes criaram dezenas de
  chaves e a árvore mostrava "summon limit"; o QA pôs os rótulos.
  Agora está nas receitas.
- **Objeto liberado compara igual a `null`**: `if alvo:` não pega um
  nó que foi liberado sem morrer; use `is_instance_valid`.
- **Dois agentes, mesmo nome de arquivo** (`ability_util.gd`): renomear no
  merge funcionou, mas vale reservar nomes no contrato.
- **Medir antes de balancear**: os números do QA vieram todos do
  `sim_balance_v9`, não de chute.

### Pendências (v9)

- **Assassino, arqueiro e mago puro dependem de poção contra chefes**
  (margem contra 3 mobs ~1,7–2,5).
- **Chefes morrem rápido** para builds fortes no level da faixa.
- **Loot de baú usa o arquétipo** (`PlayerClassDB.chest_class`): é o único
  efeito do arquétipo no jogo — decidir se fica.
- **Personagem migrado começa com pouca vida** até gastar os pontos de
  skill livres.
- **Magias antigas sem ramo** (Redemoinho, Pisão, Tiro Triplo, Bênção,
  Grande Cura, Nova de Gelo, Escudo Arcano, Flecha Sagrada, Grito de
  Guerra, Pele de Ferro, `arrow_rain`): continuam no `spells.json`, mas
  nenhum nó ensina.
- Não há reset de **skills** (só da árvore).

## Rodada v7 — parte 4 — 2026-12-22/23

### O que o usuário pediu

Abrir as 11 entradas "Em breve" com dungeons geradas, chefes por bioma e
loot forte; cataclismo com o melhor loot.

### Agentes e donos

| Agente | Responsabilidade | Entregou | Gerações |
|---|---|---|---|
| **D — dungeons** | gerador, chefes, baús, registro | `tools/build_dungeons_v7.gd` (`THEMES`, dados em `world_layout.json` → `dungeons`), `tools/build_bosses_v7.py` (`BOSSES`, `MODS`), Wyrm Branco PixelLab, baús `dg_<id>_reward`, `WorldManager.MAPS`, `FromDungeon_<id>` no overworld, `check_dungeons_v7.gd` (496 ok) | 13 |

### Ordem de merge

`9e30d2a` (`247d44b`); `10fd22c` — crédito do Wyrm em `assets/CREDITS.md`
e plano noturno.

### Gerações gastas

**13** (Wyrm Branco, sheet `pl_mob_wyrm_branco`). Os outros 10 chefes por
recolor/escala/aura (0).

### Decisões e porquês

- **Gerador novo por tema** em vez de dungeons à mão: 11 mapas
  reprodutíveis (seed por tema), com BFS garantindo que chefe e spawners
  são alcançáveis.
- **Chefes por recolor** a partir do mob do bioma: coerência visual e 0
  gerações; só o Wyrm (dragão, sem base parecida) foi gerado.
- **Sheet base lida do git (`SRC_REV`)**: rodar de novo dá o mesmo
  resultado mesmo que a sheet base mude depois.
- **Stats dos chefes pela fórmula de level** × `MODS` do rank: escala
  igual à dos mobs, sem tabela à mão.

| Dungeon | Bioma | Faixa | Chefe |
|---|---|---|---|
| Toca das Raízes | Floresta | 12–16 → 15–19 | Raiz-Mãe Apodrecida (nv 20) |
| Mina dos Anões Perdidos | Floresta | 14–18 → 17–21 | Capataz Pedra-Negra (nv 22) |
| Catacumbas de Altarrubra | Planícies | 24–28 → 27–32 | Bispo Ossudo de Altarrubra (nv 33) |
| Forte dos Bandidos | Planícies | 26–30 → 29–34 | Barão Corvo (nv 35) |
| Farol Afogado | Planícies | 33–37 → 36–40 | Capitão Afogado (nv 42) |
| Tumba do Rei Sem Nome | Deserto | 34–40 → 39–46 | O Rei Sem Nome (nv 48) |
| Ninho das Escorpiãs | Deserto | 40–45 → 44–50 | Rainha Escorpiã (nv 52) |
| Cripta Congelada | Neve | 68–72 → 71–76 | Arquilich Gélido (nv 78) |
| Caverna do Wyrm Branco | Neve | 69–74 → 73–78 | Wyrm Branco (nv 80) |
| Coração da Cratera | Cataclismo | 92–96 → 95–99 | Coração da Estrela Caída (nv 100) |
| Abismo de Cinzas | Cataclismo | 88–93 → 92–97 | Arauto das Cinzas (nv 100) |

### QA

`check_dungeons_v7.gd` 496 ok; `check_tile_collisions` 0 em 14 mapas;
`check_overworld_v7` com as entradas abertas.

### Lições aprendidas

- Checagem antiga que exigia "entrada reservada" precisou mudar junto —
  contrato bom lista as checagens que vão quebrar de propósito.

### Pendências (v7 parte 4)

- Chefes fáceis para builds fortes (ver v9). Loot do baú por arquétipo.

## Rodada v7 — parte 5 — 2026-12-22/23

### O que o usuário pediu

Vida nas cidades: NPCs (recolor de sheets existentes), lojas por cidade,
barco no porto e carroças entre cidades; e, das pendências, confirmação
ao vender lendário e tecla de teste com os 15 lendários.

### Agentes e donos

| Agente | Responsabilidade | Entregou | Gerações |
|---|---|---|---|
| **C — cidades** | NPCs, lojas, viagem | 65 NPCs (bloco `npcs` em `world_layout.json`, colocados pelo gerador), 18 sheets por recolor (`tools/build_npcs_v7.py`), 12 lojas, diálogos locais, `scripts/world/travel.gd` (ação `travel_menu`, bloco `travel` com `landings`/`names`, preço por distância, só visitados), confirmação de venda de lendário, F8, `check_cities_v7.gd` (886 ok) | 0 |

### Ordem de merge

`2da6d28` (`7305b07`, `dacc1ba`); `0c88d39` — plano noturno.

### Gerações gastas

**0**.

### Decisões e porquês

- **NPCs no layout, não nas cenas**: o overworld é gerado; editar a cena
  seria perdido na próxima geração.
- **Viagem só para lugares visitados** (névoa do mapa): mantém a
  exploração; a Enseada é `always_open` para o barco ter destino logo.
- **Preço por distância em linha reta**, arredondado a 5: simples e
  previsível.
- **Lojas por bioma/level**: mais longe do Bastião = itens mais fortes
  (Fortefrio vende Couraça de Obsidiana).

### QA

`check_cities_v7.gd` 886 ok; `check_overworld_v7` conta as placas dos
desembarques (227 ok).

### Pendências (v7 parte 5)

- NPCs novos não dão quests (só falas, lojas e viagem): as 7 quests
  continuam no Bastião.

## Pendências (noite) — 2026-12-23

### O que o usuário pediu

Travada de carga do overworld, placas de nome sobrepostas, aviso de
perigo que persiste, transições entre biomas, cor do projétil do xamã (e,
já resolvidos na parte 5, confirmação de lendário e F8).

### Agentes e donos

| Agente | Entregou | Gerações |
|---|---|---|
| **P — pendências** | `scripts/world/tile_streamer.gd` (camadas mestras desligadas, pedaços 32 × 32 no grupo `tile_chunk`), PackedScene do overworld em memória carregada em thread, cache em disco `user://cache` (Grid e MapRender), placas empilhadas por prioridade (`nameplate_layer.gd`), aviso some na zona segura, transições de bioma (`tools/build_biome_blend.py` → `biome_blend.png` source 2, camadas `BlendEdges`/`BlendCorners`), cor do xamã, clique passa pelos orbes, `check_pending_v9.gd` (40 ok) | 0 |

### Ordem de merge

`2fe700f` (`d38b9bb` carga, `d74edc8` placas, `abbf9c3` aviso/xamã/HUD,
`6126285` transições, `71a4821` checagem).

### Números

1º frame do boot 1,5 s → **0,4 s** (0,85 s a frio, refazendo o cache);
volta de dungeon 1,6 s → **0,3 s**.

### Decisões e porquês

- **Streaming com camadas mestras desligadas**: tudo que lê tiles (Grid,
  MapRender, minimapa, checagens) continua igual; só o desenho/colisão
  vira pedaços. Menos risco que trocar o formato do mapa.
- **Cache com assinatura**: se o mapa mudar, o cache se refaz sozinho —
  ninguém precisa lembrar de apagar.
- **Transições por código** (0 gerações), em camadas sem colisão: chão,
  walkability, regiões e spawners ficaram idênticos (cenas regeradas
  iguais).
- **Placas empilhadas** em vez de esconder: em grupo ainda dá para ver
  quem é quem; teto de 3 andares para não poluir.

### Lições aprendidas

- **Procurar tiles por nome na cena** passou a achar pedaços do streamer:
  ignore o grupo `tile_chunk` (está nas receitas).
- Tempos de carga variam por máquina: os tetos da checagem ficam ~2×
  acima do medido.

### Pendências (noite)

- Nenhuma nova além das da v9. Ressalvas de arte da parte 3 continuam.

## Ajustes de manhã — 2026-12-23

Pedidos do usuário depois de testar a versão da noite:

- **Sem ataque automático nas transformações**: lobo, urso, forma ígnea
  e Mimetismo não mordem, não atiram e não soltam aura sozinhos. O ataque
  e a aura que a forma tinha viram bônus nos golpes do próprio jogador
  (`Transmutation.auto_to_mods`): mordida → dano corpo a corpo, tiro →
  dano à distância e mágico, aura → dano mágico e corpo a corpo.
- **Seletor do ataque padrão com rolagem**: com muitas habilidades
  aprendidas a lista passava da tela; agora fica num `ScrollContainer`
  (até 60% da altura, o foco do teclado/gamepad arrasta a rolagem).
- **Barra de habilidades compacta**: slots de 40×40 só com ícone, tecla
  no canto e linha de recarga; nome, custo e tecla do controle no
  tooltip.

Segunda leva (mesma manhã):

- **Transformação liga/desliga**: a mesma habilidade desfaz a forma (via
  `toggle_off` do script, chamado pelo `SpellCaster` antes da recarga e do
  custo; só depois de 0,4 s para segurar o botão não desfazer na hora);
  outra forma substitui a atual (`end(true)`, sem o clarão/unmorph).
- **Dash e rolamento** (`evade.gd` + `Player.start_dash`): passos rápidos
  na grade pelo `GridMover`, na direção do movimento; rolamento liga
  `Stats.invulnerable` e gira o visual em volta do centro. 6 nós novos
  (guerreiro, arqueiro, assassino: rolamento; cavaleiro, bárbaro,
  ladrão: dash) e o Passo do Vento do monge passou para o rolamento novo.
  Ícones recoloridos por código (0 gerações).
- **Perseguição**: `Enemy.CHASE_MULT` 2,2 (engajado só desiste longe) e
  `EnemySpawner.LEASH_MULT` 2.
- **Aba Talentos**: blocos quadrados 84×80 com tecla/controle
  (`InputHints`, lido do Input Map); a barra do HUD também usa.
- `tools/check_v10.gd` (64 ok).

## Rodada v11 — parte W (regras, dados e UI de armas) — 2026-12-23

Pedido: classes de armas (faca, katana, espada, lança, varinha, machado de
1 mão; espada longa, cajado, machado de batalha, martelo de batalha e arco
de 2 mãos) e mão oposta (escudo, escudo pesado, foco mágico); faca mais
rápida e mais fraca por golpe que espada, que é mais rápida e mais fraca
que espada longa; katana rara; pesado = mais lento e deixa o personagem
mais lento. Contrato em `docs/roadmap_v11.md`.

### O que entrou

- `data/weapon_types.json` + `WeaponTypes` (`scripts/inventory/weapon_types.gd`,
  estático com cache): mãos, recarga, `dps_mult`, crítico do golpe
  (`crit_chance`/`crit_mult`), `reach`, `stun_chance`/`stun_time`,
  `cooldown_mult` (escudo pesado), `mods` (peso/bloqueio), skill padrão.
- `equip.weapon_type` em toda arma/mão oposta (25 reclassificados) e 25
  itens novos com os ids do roadmap.
- `Equipment`: regras de 2 mãos (devolve a outra mão; recusa sem espaço),
  dual wield (faca na oposta só com faca na principal; `get_attack(track,
  "off")`), `melee_profile()`, `type_mods()`, `granted_spells()` (focos →
  barra ao equipar, `sanitize_loadout` ao tirar), correção de save antigo
  (2 mãos + escudo → escudo na mochila).
- Player: recarga/dano por golpe/vigor pelo tipo, golpes alternados no dual
  wield, lança em linha, martelo atordoa (`AbilityUtil.stun`), crítico por
  arma (`Stats.compute_damage(..., crit_bonus, crit_mult)`).
- `PerkSystem.known_spells()` inclui as magias dos focos equipados.
- Peso: `ItemEffects.passive_mods` soma `Equipment.type_mods()` no canal de
  passivos de equipamento (substituído inteiro a cada troca/load).
- UI: "Mão oposta" no boneco, botão "Mão oposta" + R / R3 para a faca,
  resumo da linha com tipo e mãos, tooltip com tipo, mãos, velocidade,
  dano por golpe, crítico, alcance, atordoar, peso, bloqueio e habilidades.
- Lojas (ferreiros: armas e escudos; lojas de magia: varinhas e focos),
  baús das dungeons (1 item novo por classe antiga) e loot por tier.
- `LpcAppearance.native_slot_layers`: faca na mão oposta usa `pl_off` ou
  `plb_<id>_off` (arte do Agente A).
- `tools/check_weapons_v11.gd` (dados, ordem, simulação de DPS, regras em
  jogo, save, UI, loja, kit).

### Decisões e porquês

- **`attack` é a força comparável, o tipo dá o ritmo**: dano por golpe =
  (golpe base 16 + attack) × recarga ÷ 0,6 × `dps_mult`. Assim o DPS de armas do mesmo
  tier fica parecido sem precisar reescrever o `attack` dos itens antigos
  (e as habilidades que somam o `attack` da arma não ficam desbalanceadas
  por armas lentas com números enormes). O golpe base (16) também escala
  com a recarga — senão a faca, com 2,6 golpes/s, ganharia o golpe base
  2,6 vezes por segundo.
- **Vigor ∝ recarga**: 14 × recarga ÷ 0,6 por golpe — o mesmo vigor por
  segundo em toda arma (a faca não drena o vigor em 3 s).
- **2 mãos rendem 5–10% a mais por segundo** que a espada (sem
  escudo/foco). Dual wield de facas ≈ 1,1–1,2× espada (sem escudo).
- **Armadura pesa mais em golpes pequenos** (a defesa tira um valor fixo
  por golpe): com defesa 6 a faca cai ~9% abaixo da média da família e a
  espada longa ~10% acima — ainda dentro dos ±15% da simulação.
- **Simulação** (ataque 8, skill 10): sem defesa, DPS das lâminas 59–65
  (faca 59, katana 64, espada 62, espada longa 65) e das pesadas 62–68
  (machado 62, machado de batalha 68, martelo 65); dual wield 74 (1,2×
  espada).
- **Kit inicial**: `equip_direct` deixa a arma ganhar — Armas Pesadas +
  Defesa recebe o Machado de Batalha (agora de 2 mãos) e o escudo vai para
  a mochila.
- **Tirar a faca principal** com outra na oposta passa a da oposta para a
  principal (em vez de deixar um dual wield inválido).
- **Focos põem as magias na barra** ao equipar (slots livres) — sem isso o
  jogador não perceberia que ganhou a habilidade.

### Checagens antigas ajustadas (regra mudou de propósito)

- `check_journey_v5.gd`: o paladino não equipa mais escudo depois do arco
  (arco é de 2 mãos).
- `check_legendaries_v7.gd`: a mão oposta compara o lendário com o melhor
  comum do mesmo tipo (o Escudo Bastião, pesado, defende mais que a Égide);
  os passivos esperados somam o peso do tipo (Mordida-de-Gelo −7%, Queda
  Estelar −4%).

### Pendências

- Arte dos 25 itens novos (camada `pl`, ícone e `plb_<id>_off` das 3
  facas) é do Agente A: até o merge dele, `check_paperdoll` e o trecho de
  ícones do `check_journey_v5` acusam os itens novos.

## Rodada v12 — parte R (regras e UI) — 2026-12-23

Agente R da v12 (contrato em `docs/roadmap_v12.md`). Arte dos slots novos
é do Agente V, em paralelo.

### O que entrou

- **Magias de arco**: campo `requires_weapon` (lista de tipos de
  `data/weapon_types.json`) nas magias. Com `["bow"]`: Flecha Simples
  (`arrow_basic`), Disparo (`arrow_shot`), Flecha Sagrada (`holy_arrow`),
  Tiro Triplo (`triple_shot`), Chuva de Flechas básica (`arrow_rain`),
  Disparo Múltiplo (`archer_multishot`), Chuva de Flechas da árvore
  (`archer_arrow_rain`) e Flechas Congelantes (`archer_frost_arrows`).
  Regra toda no `SpellCaster` (`weapon_ok`, `is_spell_available`,
  `weapon_block_reason`, `chosen_primary`): sem arco na mão principal a
  magia some da barra (o id fica no `loadout`, então o slot é lembrado),
  do seletor de ataque padrão e de "fora da barra"; `cast` avisa e
  recusa; `_cast_spell` recusa por qualquer caminho. O ataque padrão de
  arco cai no Golpe sem apagar a escolha, que volta com o arco e vai no
  save (`serialize` grava `chosen_primary`).
- `Equipment` avisa `EventBus.loadout_changed` quando o **tipo** da arma da
  mão principal muda (e no load/clear) — barra, seletor e árvore redesenham.
- **5 slots novos** (`legs`, `boots`, `gloves`, `shoulders`, `belt`) no fim
  de `Equipment.SLOTS` (a ordem é a do save), com rótulos Calças, Botas,
  Luvas, Ombros e Cinto. Defesa, poder mágico, passivos, focos, ataque,
  LegendaryRegistry, F8 e o save já iteravam `SLOTS`; a skill é `defense`
  (regra antiga de "não é arma/mão oposta"). `class_select` e o boneco
  montam o equipamento a partir de `SLOTS`.
- **15 itens base** (ids do roadmap) com defesa modesta e bônus por tipo
  (botas = velocidade, luvas = crítico, cinto = vida/vigor, seda/manto =
  poder mágico), nas lojas (Loja Geral e vilarejos = tier 1; ferreiros e
  forjas = couro/ferro/placas; lojas de magia = seda e manto arcano), em
  13 baús de masmorra e no loot de região (tier 1, 2, 3–5, pesos baixos).
- **Boneco com 9 slots**: elmo no topo; esquerda ombros/arma/luvas/calças;
  direita armadura/mão oposta/cinto/botas. Slot de 56 px (era 68), rótulo
  14 px. Item sem ícone mostra o nome no slot.
- **Comparação e resumo com passivos**: `ItemDB.compare_passives` — a
  comparação mostra "▲ +6% Velocidade" e o resumo da linha da mochila
  "Chance de crítico +1%".
- `CharacterVisual`: `EQUIP_ORDER` com os 9 slots; item com `pl` próprio
  tira a roupa padrão do slot (`slot_defaults`) mesmo que ela esteja nas
  `layers` base da classe — funciona antes e depois do V mover
  `plb_pants`/`plb_boots` para `slot_defaults.legs/boots`.
- `tools/check_v12_slots.gd` (arco, slots, itens, save novo/antigo, UI).

### Decisões e porquês

- **Lembrar o slot = não tirar da barra**: a magia de arco continua no
  `loadout`; só a UI e o lançamento a tratam como ausente. Assim não há
  estado extra no save e trocar de arma várias vezes não embaralha a
  barra. Pôr outra magia por cima desse slot (árvore) substitui de vez.
- **Flechas Congelantes** também exigem arco (encanta as flechas; sem arco
  seria um buff inútil). Armadilha de Laço e Cambalhota, não.
- Bônus das roupas vão em `effects` passivos (não em `equip`): já entram
  no Stats, no tooltip (◆) e não somam duas vezes com o
  `move_speed_pct` de peso do `WeaponTypes.item_mods`.
- `SAVE_VERSION` não mudou: o formato é o mesmo (dicionário de slots); o
  save antigo só não tem as chaves novas.

### Checagens antigas ajustadas (regra mudou de propósito)

- `check_abilities_v9_t1.gd`: o helper `_cast` põe um arco no slot só
  durante o lançamento das magias com `requires_weapon` (Disparo Múltiplo,
  Chuva de Flechas, Flechas Congelantes).
- `check_controls_v8.gd`: a Flecha Simples no mago agora é recusada sem
  arco; a checagem confere isso e equipa um arco antes de escolher.

### Resultado das checagens

Todas rodadas com `APPDATA` e `--save-path` isolados.

- `check_v12_slots.gd` (nova): 535 ok, 0 falhas.
- Com 0 falhas / 0 alertas: abilities_v9_t1 (181), abilities_v9_t2 (121),
  appearance_v6 (171), cities_v7 (966), controls_v8 (82), dungeons_v7 (496),
  hud_v8 (142), legendaries_v7 (445), menu_v8 (115), mobs_v7_n1/n2/v
  (295/223/498), overworld_v7 (227), pending_v9 (40), perf_v7 (55, com
  `--fixed-fps 60`), regions_v7 (784), skills_v9 (258), tile_collisions
  (0 problemas em 14 mapas), ui_v9 (100), v10 (64), v7_integration (52),
  v9_integration (119), weapons_art_v11 (299), weapons_v11 (453),
  sim_balance_v7 e sim_balance_v9 (0 alertas).
- **Esperando a arte do V**: `check_paperdoll` (15 falhas: "<id> sem
  pl") e `check_journey_v5` (1498 ok, 15 falhas: "ícone do item <id>"),
  só os 15 itens base, como na v11.

### Pendências

- Arte dos 15 itens (camada `pl`, ícone) é do Agente V. Até o merge dele,
  `check_paperdoll` acusa "sem pl" só nesses 15 itens e o slot do boneco
  mostra o nome do item no lugar do ícone.
- Ordem z esperada para as camadas novas (manifestos em
  `assets/chars/*.json`): calças 10, botas 11, cinto 15, luvas 16,
  ombreiras 17; `slot_defaults` da classe: `legs` → `plb_pants`, `boots` →
  `plb_boots`.

## Rodada v12 — parte I (variedade de itens)

Agente I, fase 2, em cima das partes R e V. Pedido: "muitos itens de
todos os tipos… variações dos atuais só mudando cores".

### O que entrou

- **224 itens equipáveis novos** (`tools/build_items_v12.py`, uma linha
  por item): 78 armas (faca 9, espada 10, katana 4, lança 9, machado 6,
  espada longa 4, machado de batalha 5, martelo 7, varinha 6, cajado 8,
  arco 10), 29 de mão oposta (escudo 10, escudo pesado 5, foco 14), 21
  armaduras, 23 elmos, 15 calças, 15 botas, 15 luvas, 15 ombreiras, 13
  cintos. Floresta 44, planícies 47, deserto 43, neve 46, cataclismo 44.
  Comum 38, incomum 74, raro 82, épico 30. Tiers: 1 = 17, 2 = 47, 3 = 66,
  4 = 50, 5 = 44.
- Campo **`rarity`** em todos (`ItemDB.tier` agora lê `rarity`; o `tier`
  antigo das katanas continua valendo) e **`biome`** (tooltip: "Botas ·
  Raro · Neve").
- Atributos pelas tabelas do gerador (slot/subtipo × tier × raridade),
  com tetos abaixo do lendário mais fraco de cada tipo (corpo a corpo
  ≤ 17, arco ≤ 14, cajado/varinha ≤ 16, armadura ≤ 14, elmo ≤ 5, escudo
  ≤ 7). Bônus de build nos raros/épicos: crítico, velocidade, vida, mana,
  regeneração, dano/poder mágico, custo de magia, resistência; efeitos
  leves (elemental ≤ 12%, on_hit ≤ 20% de chance, roubo de vida ≤ 3%,
  corrente de 1 salto). Focos novos dão magias que já existem
  (`grants_spells`).
- **Arte**: 177 variações por cor (`build_item_variants.py`: ícone +
  `plb_<id>` + `_back`/`_off`), 47 ícones de forma nova de UM lote
  PixelLab (64 candidatos, 10 gerações; saldo 850,3 → 840,3) com a camada
  do boneco de uma base parecida recolorida (`icon_pixellab` no
  `item_variants.json`: o gerador de variações não sobrescreve o ícone).
- **Distribuição** automática: lojas do bioma (forja, geral, magia;
  vilarejo com os comuns de tier 1–2) só com comuns e incomuns (raro e
  épico só em baú/loot); baús das
  masmorras do bioma (todos os épicos + raros até 5 itens novos por baú);
  loot do tier com `"biome"`. `WorldRegions.roll_tier_loot(..., biome_id)`
  filtra pelo `loot_biome` da região (o `enemy.gd` passa); sem bioma a
  tabela é exatamente a antiga. Peso somado dos itens novos ≤ 3 por
  bioma e tier (os antigos somam ~10), para não inflar o loot.
- `tools/check_v12_items.gd` (nova).

### Decisões

- **Itens antigos sem `rarity`**: continuam no automático pelo valor (nada
  muda para eles nem para o save). O catálogo pode usar `ItemDB.tier()`.
- Cataclismo sem loja (não há cidade lá): só baús e loot.
- Elmos de forma nova (turbante, capuz, diadema, chapéu de aba) usam no
  boneco a camada do gorro/elmo/chapéu recolorida — o ícone é fiel, o
  boneco é aproximado.

### Checagens antigas ajustadas (regra mudou de propósito)

- `check_weapons_v11.gd`: a dedução "arma sem tipo = arco ou cajado" vale
  só para os itens antigos; os itens com `rarity` (não lendária) têm
  `weapon_type` explícito e são conferidos no `check_v12_items.gd`.

### Resultado das checagens

Todas com `APPDATA` e `--save-path` isolados, 0 falhas / 0 alertas:
check_v12_items (5103), abilities_v9_t1 (181), abilities_v9_t2 (121),
appearance_v6 (171), cities_v7 (1079), controls_v8 (82), dungeons_v7
(496), hud_v8 (142), journey_v5 (1737), legendaries_v7 (445), menu_v8
(115), mobs_v7_n1/n2/v (295/223/498), overworld_v7 (227), paperdoll (tudo
certo), pending_v9 (40), perf_v7 (55, `--fixed-fps 60`), regions_v7 (784),
skills_v9 (258), tile_collisions (0 problemas), ui_v9 (100), v10 (64),
v12_art (222), v12_slots (535), v7_integration (52), v9_integration (119),
weapons_art_v11 (299), weapons_v11 (453), sim_balance_v7 e v9 (0 alertas).

### Pendências

- Lojas grandes (Forja do Ferreiro do Bastião com 44 itens, Arsenal do
  Cais 37): a lista rola, mas um filtro por slot na loja ajudaria.
- Sem consumíveis/materiais novos nesta parte (opcional no pedido).

## Rodada v14 — parte T (árvores de talentos maiores) — 2026-12-23

Pedido: "expandir as árvores de habilidades, deixando elas maiores e cada
habilidade menos determinante: passivas mais fracas, ativas precisando de
mais pontos para o nível máximo, ativas mais espaçadas entre as passivas".

### O que entrou

- **Dados** (`data/perks/*.json`), gerados por `tools/build_perks_v14.py`
  (fonte dos nós antigos: `tools/src_v14/perks_v13.json`, snapshot da v13):
  - 16 ramos × **22 nós** (352; eram 120) numa grade col 0..4 × row 0..17;
  - **tronco** (cadeia de `requires`, rows 0..16): raiz, ativa, 2–3
    passivas, ativa, …, capstone; **folhas** (3 passivas opcionais nas
    bordas) e **Supremo** (2 passivas na row 17);
  - todas as ativas antigas, com os mesmos ids e magias: `max_rank` 5,
    `cost` 2 por rank, `rank_scaling` por tipo (dano: +10% poder, -3%
    recarga; cura: +6/-3; buff: +6% poder, +5% duração, -3% recarga;
    forma: +6/+6/-4; invocação: +5/+4/-3; movimento: +6/+8/-7; portal:
    -10% recarga);
  - passivas antigas com ~metade do valor por rank e 4–5 ranks; chaves
    inteiras (armadilha, invocação, salto, onda, giro, flecha) com 0,5 por
    rank (= +1 a cada 2 ranks, o jogo usa `int()`); passivas novas variadas
    (no monge, `punch_damage_pct`/`punch_speed_pct` do agente G);
  - `gates` por ramo: Básico (row 0, 0 pts), Núcleo (4, 6), Avançado
    (8, 12), Mestre (12, 20), Supremo (16, 30). Completar um ramo custa
    ~105–123 pontos.
- **Regras** (`PerkSystem`): `POINTS_PER_LEVEL` = 2 (`earned_points`, level
  up); `tree_points`, `get_gates`, `gate_for_row`, `layer_index`,
  `layer_name`, `gate_points_missing`, `gate_block_reason` (entra no
  `buy_block_reason` e no `is_unlocked`); rank das ativas: `spell_perk`,
  `spell_rank`, `rank_scaling`, `rank_mods_for`, `rank_mods`, `rank_power`,
  `ranked_spell` e `scale_spell` (estático, puro). Comprar rank 2+ de uma
  ativa não "reensina" a magia (só o toast do rank).
- **SpellCaster**: `_cast_spell` lança `ranked_spell(id)` — no player, a
  magia com o rank aplicado (cópia). `scale_spell` escala em qualquer nível
  do dicionário `damage`, `amount`, `dps`, `flat`, `hot`, `hp` (invocação),
  `mana_flat` e as frações `pct`, `heal_pct`, `weaken`, `weaken_pct`,
  `bonus_pct` (teto 1,0); valores positivos dos blocos `buff`,
  `self_buff`, `party_buff` e `mods` (com teto em redução de dano, esquiva,
  escudo de mana, crítico); durações (`duration`, `buff_duration`,
  `hot_duration`, `slow_duration`) e a `cooldown` do topo (mín. 50%).
  Visual (`vfx`, `color`, `tint`…) e regras fixas nunca escalam. Os scripts
  de `scripts/abilities/` não mudaram: recebem a magia já escalada.
- **Save** v5 (`SaveSystem._migrate_v5`): save ≤ 4 tem os ranks zerados,
  pontos = `earned_points(nível)`, magias de talento saem da barra
  (sanitize no load) e aparece o toast "As árvores de talentos foram
  refeitas: seus pontos foram devolvidos." (`last_load_notices`).
- **UI mínima** (`perk_tree.gd`): detalhe mostra a camada e os pontos do
  portão, recarga/poder no rank atual da ativa; textos "2 pontos por
  nível" no HUD, na aba Skills, no diálogo do Mestre Arcano e no menu.
  `describe_effects` mostra frações com 1 casa ("+1,5% dano mágico") e as
  chaves em degrau como "+1 … a cada 2 ranks".
- `tools/build_catalog.py`: a origem de cada magia de árvore mostra camada,
  pontos por rank, rank máximo e a escala por rank.
- `tools/check_v14_trees.gd` (novo).

### Decisões e porquês

- **Valor por ponto igual ao de antes**: o ponto vale metade (2 por
  nível), a passiva dá metade por rank e o rank 1 da ativa custa 2 —
  então um personagem de nível N tem o mesmo "orçamento" de antes; os
  ranks 2–5 das ativas competem com as passivas pelo mesmo ponto.
- **Poder do rank escala a base da magia**, não o bônus de equipamento
  (`base + gear`): assim os scripts não mudam e o rank não multiplica a
  arma. Medido: Seta de Fogo rank 1 → 5 = 45 → 60 de dano (×1,33; a base
  sozinha ×1,40); Círculo de Cura 43 → 52.
- Portões contam só pontos **do ramo** (estilo Diablo 4): misturar ramos
  continua livre, mas aprofundar exige investir.
- `min_level` dos nós antigos foi mantido (a linha do tempo das magias
  continua parecida); nós novos não têm `min_level` (os portões fazem o
  papel).
- **Balanceamento** (`sim_balance_v9`, mesma estratégia de compra nos dados
  da v13 e nos novos; margem média 1×1 / contra bando de 3): assassino
  13,3/2,4 → 14,2/2,6; monge 25,1/5,4 → 22,8/4,5; arqueiro 11,4/2,6 →
  12,1/2,8; mago 10,4/1,8 → 10,7/1,9; necromante 47,9/19,6 → 47,6/18,0;
  druida 39,9/11,2 → 40,1/10,8; curandeiro 47,6/18,8 → 49,1/19,8;
  bárbaro 40,3/15,2 → 30,2/9,5; cavaleiro 36,2/17,7 → 29,5/11,0. Retrato
  nível 15/30 (DPS): mago 100/206 → 96/185, assassino 102/167 → 84/194,
  monge 115/255 → 110/209, druida 199/362 → 137/317. Bárbaro e cavaleiro
  ficaram um pouco mais fracos (as árvores antigas deles eram densas em
  vida e o sim compra 3 ramos), mas seguem as builds mais seguras. Ajustes
  feitos para chegar aqui: escala por rank menor em cura (+6%) e invocação
  (+5%), menos densidade de `drain_power`/`summon_power`/`heal_power` nas
  passivas novas e um pouco mais de vida nos ramos de bárbaro, cavaleiro e
  guerreiro.
- `sim_balance_v9` mudou a compra: 2 pontos por nível, portões, rank das
  ativas aplicado nas magias (`_spell`), o 1º ramo da build é o principal
  (recebe mais ranks por volta) e cada ramo abre um nó novo antes de subir
  rank (com a compra antiga "em ordem até o máximo", um ramo de 22 nós
  prendia todos os pontos na raiz e na 1ª ativa).

### Checagens antigas ajustadas (regra mudou de propósito)

- `check_abilities_v9_t1/t2`: 6–8 nós por ramo → 20–26.
- `check_skills_v9`: nível 2 dá `POINTS_PER_LEVEL` (2) pontos; save v3
  migra para a versão atual (5) com `earned_points(8)` = 14 pontos.
- `check_hud_v8`: o selo mostra 2 pontos por nível (2 e depois 6).
- `check_v9_integration`: 2 pontos por nível; a compra da build alterna os
  ramos e abre nó novo antes de subir rank (em sequência, o 1º ramo de 22
  nós levava todos os pontos); fluxos especiais com 600 pontos (cada ramo
  custa ~115); save v3 de nível 30 devolve `earned_points(30)` = 58; as
  chaves `punch_*` (rótulo do agente G) não contam como "crus".
- `check_ui_v9`: com dados reais, o ramo precisa caber na **largura** (5
  colunas); a altura (18 linhas) rola. `perk_tree.gd` aceita colunas de
  100 px (`COL_W_MIN`).
- `sim_balance_v9`: ver acima.

### Resultado das checagens

36/36 depois do merge com W e G (todos os `tools/check_*.gd` e `tools/sim_*.gd`, `APPDATA` e
`--save-path` isolados, `check_perf_v7` com `--fixed-fps 60`), 0 falhas /
0 alertas; `check_v14_trees` com 96 ok.

### Pendências

- O menu de talentos ainda é o da v9 (só com o detalhe do portão e do
  rank): o agente U refaz no estilo Diablo 4 usando a API acima.
- A barra/tooltip da magia mostram a recarga crua do SpellDB (o lançamento
  usa a do rank); o U pode ler `PerkSystem.rank_mods(spell_id)`.
- Depois do merge com W e G: `scale_spell` grava `rank_power` na magia
  escalada; `ability_util.damage` multiplica o dano das ativas de monge
  com `punch_base` por ele, e `punch_pct` (Punhos do Trovão) entrou nas
  frações escaladas pelo poder. O sim faz o mesmo.

### Balanceamento (B)

Pedido: bárbaro, cavaleiro e monge tinham caído com as árvores novas
(objetivo era granularidade, não nerf) e o curandeiro estava no limite do
"trivializa" contra bando. Só dados, em `tools/build_perks_v14.py` (ids,
posições, `requires`, `gates` e formato iguais).

- **Por que caíram**: comparando por nível, a perda estava toda entre os
  níveis 9 e 45 (no fim do jogo já estavam acima da v13). Na v13 o bárbaro
  tinha Couro Grosso (+40 HP) e a Fúria Sangrenta (roubo de vida) já no
  nível 6; agora a Fúria fica na camada Mestre (20 pontos no ramo) e chega
  por volta do nível 30 — no nível 15 a cura/s dele era 0,3 (v13: 6,0).
  Correção: vida e **regeneração** nas passivas **novas** do começo do
  tronco (rows 2–7), que é o que sustenta a luta contra bando.
- **Bárbaro**: Selvageria +2,5% dano/+0,4 HP/s; Endurecido +14 HP/+0,7
  HP/s (era +8 HP/+4 stamina); Embalo +2% dano/+0,2 HP/s; Talho Largo 2,5%;
  Fúria Contida +10 HP/+0,4 HP/s; Berserker 0,6 HP/s; Imparável -2% dano
  recebido/+12 HP; Chefe Tribal +10 HP; Marcas Tribais +6 HP/+0,4 HP/s;
  Pião de Aço +0,2 HP/s; Couro Grosso (antigo) 12 HP/0,3 HP/s por rank.
- **Cavaleiro**: Treino de Escudo +4 HP; Placas Pesadas +1 def/+12 HP/+0,2
  HP/s; Inabalável +12 HP/+0,6 HP/s; Fortitude 12 HP; Postura de Guarda
  -1,5%/+4 HP; Vigilância 0,5 HP/s; Baluarte +10 HP/-1,2%; Último
  Bastião (antigo) 0,5 HP/s e -2,5% por rank (= metade da v13);
  Guardião +10 HP; Paragão +10 HP; Escudeiro +7 HP/+0,2 HP/s; Muralha Viva
  -1%/+0,3 HP/s.
- **Guerreiro** (2º ramo de bárbaro e cavaleiro): Exercícios 2%; Trabalho de
  Pés +0,3 HP/s; Couro Curtido +12 HP/+1 def; Veterano 8 HP; Vontade de
  Ferro -1,2%/+9 HP.
- **Monge**: Respiração +4 HP/+0,2 HP/s; Corpo de Pedra +10 HP/+1 def; Pele
  de Ferro -1,5%/+8 HP; Meditação 0,3 HP/s.
- **Curandeiro**: escala de rank das ativas de cura +6% → **+5%** de poder;
  Devoção 2,5% (era 3,5%), Toque Gentil e Pureza 1,5%, Graça 1%, Graça Eterna
  1,5%, Santo 2% (a sobra estava nos níveis altos: 127 de cura/s no nível
  90 contra 84 da v13); Lança de Luz e Fogo Sagrado 1,2% de dano mágico.
- Passivas seguem com 3–5 ranks e valores pequenos por rank; ativas com rank
  5. Assassino, arqueiro, mago, necromante e druida não mudaram.

Simulação (`sim_balance_v9`; margem média 1×1 / contra bando de 3; "v13" =
números da v13 citados acima):

| build | v13 | T | B | B vs v13 |
|---|---|---|---|---|
| bárbaro | 40,3 / 15,2 | 30,2 / 9,5 | 38,0 / 13,5 | -6% / -11% |
| cavaleiro | 36,2 / 17,7 | 29,5 / 11,0 | 35,1 / 16,0 | -3% / -10% |
| monge | 25,1 / 5,4 | 22,5 / 4,3 | 24,6 / 5,1 | -2% / -6% |
| curandeiro | 47,6 / 18,8 | 49,1 / 19,8 | 48,3 / 18,6 | +1% / -1% |
| assassino | 13,3 / 2,4 | 14,2 / 2,6 | 14,2 / 2,6 | = T |
| arqueiro | 11,4 / 2,6 | 12,1 / 2,8 | 12,1 / 2,8 | = T |
| mago | 10,4 / 1,8 | 10,7 / 1,9 | 10,7 / 1,9 | = T |
| necromante | 47,9 / 19,6 | 47,6 / 18,0 | 47,6 / 18,0 | = T |
| druida | 39,9 / 11,2 | 40,1 / 10,8 | 40,1 / 10,8 | = T |

Retrato nível 15/30 (HP; cura/s): bárbaro 309/510 → 334/555 HP, cura/s
0,3/6,6 → 2,9/10,7; cavaleiro 319/511 → 351/551; monge 261/427 → 273/444.

Bateria: 36/36 (todos os `tools/check_*.gd` e `tools/sim_*.gd`, `APPDATA` e
`--save-path` isolados, `check_perf_v7` com `--fixed-fps 60`), 0 falhas;
`sim_balance_v9` sem alertas.

## Rodada v14 — parte W (animação de dual wield) — 2026-12-23

Agente W da v14 (contrato em `docs/roadmap_v14.md`). Pedido: uma animação
de ataque própria para o dual wield.

### O que entrou

- **Golpes alternados com animação por mão** (`CharacterVisual`, seção
  "Dual wield"). O player já alternava a mão do dano (`_off_hand_next`,
  v11); agora chama `play_attack(dir, "main"|"off", recarga)`:
  - **mão principal**: o slash de sempre (braço direito, faca principal);
  - **mão oposta, de frente/de costas** (sul/norte): o slash **espelhado**
    (`flip_h` em todas as camadas), então quem golpeia é o braço esquerdo,
    com as facas **trocadas de mão** (a camada da mão principal mostra a
    arte da faca da oposta e vice-versa). É a faca da mão oposta que
    descreve o arco;
  - **mão oposta, de lado** (leste/oeste): espelhar não muda nada (a linha
    oeste já é o leste espelhado), então vira uma **estocada** rápida com
    a faca da oposta: quadros `[0, 3, 3, 4, 5, 7]` do slash, do peito
    direto ao braço estendido, sem passar por cima da cabeça.
- **Sincronia com o dano**: no dual wield o golpe acelera para caber na
  recarga (faca 0,38 × 0,8 = 0,30 s → ~26 quadros/s; entre 15 e 30). O arco
  do `MeleeFX` sai do lado da mão que golpeia: `play(dir, sweep)`, com
  −1 = lado direito (mão principal) e +1 = esquerdo (oposta). Sem `sweep`,
  ele alterna como antes (mobs, aliados e habilidades não mudam).
- A troca de arte é por textura (`_dual_alt_textures`): as sheets
  `plb_<id>` e `plb_<id>_off` têm o mesmo atlas, então cada camada de
  arma guarda a textura "da outra mão" e só troca durante o golpe da
  oposta. Se faltar `pl_off` ou o atlas não bater, o golpe continua
  espelhado, só sem a troca. Com a mesma faca nas duas mãos não há o que
  trocar.
- Arma única (faca sozinha, espada, espada longa, cajado), arco, magia,
  rolagem e morte seguem como antes: `_start_action`, o fim da ação e
  `play_death` limpam o espelho, a troca e a sequência.
- `tools/check_v14_dualwield.gd` (nova): alternância e sincronia com
  `last_attack_hand` e o `MeleeFX`, espelho/estocada nas 4 direções,
  troca das 4 camadas em toda dupla de facas com arte (12 facas),
  recarga, volta ao normal, arma única com o slash antigo, magia/arco/
  morte limpando o estado. Gera PNGs de evidência (`--out=<pasta>`).

### Decisões e porquês

- **Composição, 0 gerações do PixelLab**: uma animação nova de corpo
  exigiria a mesma animação em todas as roupas, elmos e cabelos (dezenas
  de sheets). Espelhar o slash mostra de verdade o outro braço golpeando,
  na escala do jogo e nas 4 direções.
- **Estocada de lado**: de lado o braço esquerdo fica atrás do corpo; uma
  estocada curta com a outra faca à frente lê como um segundo golpe
  diferente do corte por cima da cabeça.

### Resultado das checagens

Todas com `APPDATA` e `--save-path` isolados: **34/34 passam** (32 `check_*`
e 2 `sim_*`, `check_perf_v7` com `--fixed-fps 60`), 0 falhas / 0 alertas.
`check_v14_dualwield` (nova): 80 ok. Evidência visual conferida: golpe da
oposta espelhado em sul/norte e estocada em leste/oeste; espada e cajado
sozinhos com o slash antigo, sem mudança.

### Pendências

- O G cria o martelo de uma mão (`mace`): se um dia ele puder ir na mão
  oposta (`offhand: true`), precisa de `plb_<id>_off`; o código já serve.

## Rodada v14 — parte G (Soco, martelo de uma mão e paladino)

Agente G, fase 1 da v14 (contrato em `docs/roadmap_v14.md`, seções
"Soco (G)" e "Martelo de uma mão e paladino (G)"). Pedido do usuário:
um ataque primário "Soco" para todo personagem, base das habilidades de
monge; o paladino começa com martelo e escudo, não com arco.

### O que entrou

- **Soco** (`punch` em `data/spells.json`): ataque básico (`basic`,
  corpo a corpo, vigor, custo 0, skill `unarmed`). Como é básico, está no
  seletor de ataque padrão de **todo** personagem, com qualquer arma
  (inclusive arco) e em saves antigos, sem migração. Lógica em
  `scripts/combat/punch.gd` (sem class_name; `preload`):
  - dano dos **punhos**: (golpe base 16 + 3 + ⌊nível × 0,25⌋ + `attack`
    das luvas) × `hit_mult`, com `hit_mult` = 0,45 / 0,6 × `dps_mult` 1,0
    = 0,75 → 14 por soco no nível 1 sem luvas (o Golpe sem arma dá 19 a
    cada 0,6 s: mesmo DPS). A arma (e a faca da mão oposta) **nunca**
    entra; o termo de nível (+17 no 70) existe para o monge não ficar
    preso ao dano do nível 1 sem poder usar o ataque da arma;
  - `Stats.compute_damage(..., "melee", crit, "unarmed", bonus_pct =
    punch_damage_pct)` → escala com Punhos, `melee_damage_pct` e
    `unarmed_damage_pct` como qualquer golpe;
  - recarga 0,45 s (Golpe 0,6 s; espada 0,55 s) ÷ (1 + `punch_speed_pct`),
    piso 0,2 s; o vigor por soco escala com a recarga (mesmo vigor por
    segundo do Golpe);
  - no player (`_try_punch`): arco de 3 tiles à frente (nunca o alcance
    da lança), sem atordoar nem dual wield, animação do golpe de sempre.
  - ícone `assets/sprites/spells/punch.png` por composição
    (`tools/build_icons_v14.py`).
- **Kit `unarmed`** (`data/classes.json`): o ataque padrão é o Soco.
- **Base do monge** (`data/spells/physical.json`):
  - Rajada de Golpes: `punch_base`, 5 × 60% do Soco (antes 45% de 16 +
    arma);
  - Palma Refletora: `punch_base`, revide de 200% do Soco (antes 150% de
    18 + arma);
  - Punhos do Trovão: `punch_pct` 0,35 → cada acerto soma raio **fixo** =
    35% do dano do Soco (sem crítico) × (1 + `enchant_power_pct`),
    calculado ao lançar. Novo campo `flat` no bloco `elemental` do
    `ItemEffects` (somado em `deal_hit`; tooltip "+N de dano de raio por
    acerto"). A corrente continua em % do acerto;
  - `ability_util.damage`: magia com `punch_base` = `Punch.damage × mult`
    (o poder da skill já está dentro — não multiplica de novo).
- **Chaves de modificador** (passivos/buffs, somadas como as outras):
  `punch_damage_pct` (dano do Soco e das ativas de monge) e
  `punch_speed_pct` (recarga do Soco). Entraram em `Stats.MODIFIER_KEYS`
  e em `PerkSystem.EFFECT_LABELS` ("+5% dano do Soco e das ativas de
  monge", "+10% velocidade do Soco"). `compute_damage` ganhou o parâmetro
  opcional `bonus_pct` (padrão 0, nada muda para quem já chamava).
- **Luvas de soco**: `build_items_v12.py` ganhou `atk=` por item;
  Faixas de Mão do Nômade (+2) e Garras de Quitina (+3) agora têm ataque
  (entra no Soco e, como qualquer `attack` corpo a corpo, no Golpe).
- **Martelo de uma mão** (`mace`, "Martelo", em `data/weapon_types.json`):
  1 mão, família/skill `heavy`, recarga 0,75 s (machado 0,7; espada longa
  0,85), `dps_mult` 1,03 (= machado; o atordoar paga a diferença),
  `stun_chance` 0,08 / `stun_time` 0,5, sem peso. Fator do golpe ×1,29.
  - Inicial: **Martelo de Ferro** (`iron_mace`, ataque 4, 35 g; à mão em
    `data/items.json`): Forja do Ferreiro e Barraca do Vilarejo (70 g),
    loot tier 1 (peso 0,5). Camada desenhada em grade
    (`pixellab_held.V14_HELD`, cabeça 5×4, cabo curto) e posta na mão por
    `build_weapons_v11.py` (outfit baixado do PixelLab, 0 gerações);
    ícone = o do Martelo de Guerra com o cabo encurtado
    (`build_icons_v14.py`).
  - 7 variações por cor (`build_items_v12.py`, seção v14 no fim da tabela
    + `build_item_variants.py`): Maça do Bosque (floresta 2, incomum),
    Maça de Bronze (planícies 2, comum), Martelo do Templário (planícies
    3, raro, +5% sagrado), Martelo Solar (deserto 3, incomum), Maça Rúnica
    (neve 4, rara, lentidão 12%), Maça de Obsidiana (cataclismo 5,
    incomum), Martelo da Aurora (cataclismo 5, épico, +8% sagrado e
    regeneração). Lojas/baús/loot pelo plano automático do gerador.
- **Paladino** (`data/archetypes.json`): "Guerreiro sagrado de martelo e
  escudo, que luta na linha de frente com a luz", perfil Sagrada 4 /
  Pesadas 3 / Defesa 3, `chest_class` knight (as recompensas "paladin"
  dos baús são arcos). Campo novo **`kit`**:
  `{"weapon": "iron_mace", "primary": "melee_strike", "spells": [],
  "equipment": {"shield": "wooden_shield"}}`.
- `tools/check_v14_punch.gd` (nova, 156 ok).

### Decisões e porquês

- **Mecanismo do paladino = kit do arquétipo**: `PlayerClassDB.
  starting_kit` olha o arquétipo mais parecido (`closest_archetype`); se
  ele tem `kit`, esse kit substitui o `main` da skill mais alta e as peças
  de `kit.equipment` entram antes das de `extra`. Vale para o preset e
  para qualquer distribuição cujo arquétipo mostrado seja Paladino (ex.:
  Sagrada 5 / Defesa 5) — o jogador vê "Paladino" e recebe o kit de
  paladino. Só o paladino tem `kit`: os outros 15 arquétipos seguem
  exatamente o kit da skill (conferido um a um no check). Não criei kit
  `holy` com martelo porque o curandeiro e o mago (Sagrada alta) devem
  continuar com cajado.
- **Soco não usa `requires_weapon` nem dual wield**: é o ataque que
  sempre existe; com arma na mão o boneco faz a animação de golpe de
  sempre (a arma aparece no swing — aceitável pelo pedido).
- **Punhos do Trovão com raio fixo**: o encantamento era "% do acerto";
  para ele sair do Soco, o raio passou a ser um valor fixo calculado ao
  lançar. Assim também ajuda o Golpe e as magias enquanto durar, mas o
  tamanho vem do Soco (e de `punch_damage_pct`).
- **Save antigo (v3) do paladino**: a conversão continua Arquearia 4 /
  Sagrada 3 / Defesa 3 (o equipamento dele é arco), então o nome
  informativo desses saves agora é "Arqueiro".

### Checagens antigas ajustadas (regra mudou de propósito)

- `check_controls_v8.gd`: "paladino → Flecha Simples" virou arqueiro (e o
  paladino entrou esperando o Golpe); o teste de vigor da Flecha Simples
  usa um arqueiro.
- `check_skills_v9.gd`: distribuição típica do paladino = Sagrada 4 /
  Pesadas 4 / Defesa 2; classe antiga "paladin" (save v3, arco) → nome
  Arqueiro (na tabela e na migração); kit do monge = Soco.
- `check_journey_v5.gd`: o paladino já começa com o gorro de couro (kit
  Sagrada); a troca de elmo testada passou a ser o elmo de ferro.
- `sim_balance_v9.gd`: o monge usa o Soco como básico, `punch_base`
  (Rajada/Palma) sai do dano do Soco e o `punch_pct` dos Punhos do Trovão
  vira bônus de +35% no soco (mesmas fórmulas do jogo, via punch.gd).
- `iron_mace` tem `"rarity": "common"` (a dedução arco/cajado do
  `check_weapons_v11` vale só para itens antigos sem raridade).

### Resultado das checagens

Bateria inteira com `APPDATA` e `--save-path` isolados: **34/34**, 0
falhas / 0 alertas — check_v14_punch (158), abilities_v9_t1 (181),
abilities_v9_t2 (121), appearance_v6 (171), cities_v7 (1083), controls_v8
(87), dungeons_v7 (496), houses (0 falhas), hud_v8 (142), journey_v5
(1744), legendaries_v7 (445), menu_v8 (115), mobs_v7_n1/n2/v
(295/223/498), overworld_v7 (227), paperdoll (tudo certo), pending_v9
(40), perf_v7 (55, `--fixed-fps 60`), regions_v7 (784), skills_v9 (258),
tile_collisions (0 problemas), ui_v9 (100), v10 (64), v12_art (222),
v12_items (5260), v12_slots (535), v13_potions (32), v7_integration (52),
v9_integration (119), weapons_art_v11 (299), weapons_v11 (457),
sim_balance_v7 e v9 (0 alertas). Catálogo regenerado (359 itens).

### Pendências / para o T (árvores)

- Chaves para a árvore do monge: `punch_damage_pct` (fração: 0.05 =
  +5%) e `punch_speed_pct` (0.1 = recarga ÷ 1,1). Já têm texto no
  `describe_effects`; não mexi em `data/perks/*`.
- Ranks de ativa (T): a Rajada e a Palma passam por
  `ability_util.damage(... mult)`; se o T multiplicar o `mult` (ou o
  resultado) pelo `rank_power`, o Soco não precisa de nada. Punhos do
  Trovão: o raio fixo sai de `punch_pct` no `weapon_enchant.gd`.
- `attack_picker.describe` mostra a recarga base do Soco (0,45 s), sem o
  `punch_speed_pct`.

## Rodada v14 — parte U (menu de talentos no estilo Diablo 4) — 2026-12-23

Pedido: "vamos reformular o menu de arvore de habilidades, pode se inspirar
no diablo 4". O U refez `scenes/ui/perk_tree.gd` (aba Talentos) em cima da
API do T (portões, ranks das ativas). Toda a arte é desenhada por código
(nada da Blizzard).

### O que entrou

- **Quadro da árvore** (`_canvas`, Control com `clip_contents`): fundo de
  pedra escura (gradiente + pontinhos com semente fixa + moldura dourada
  fina) e o "mundo" do ramo (`_tree_area`) com **pan** e **zoom**:
  - faixas por **camada** (I · BÁSICO … V · SUPREMO), placa do nome à
    esquerda e, à direita, "Gaste N pts nesta árvore · x/N" com cadeado e
    barrinha de progresso; camada travada sombreada; tronco central como
    faixa clara difusa;
  - nós `TalentNode` (classe interna, `Button` com `_draw`): **ativa** =
    hexágono 56 px com o ícone da magia; **passiva** = círculo 42 px com o
    ícone do 1º efeito (`EFFECT_ICONS`: poção de vida = HP, escudo =
    defesa, adaga = crítico…; senão o da skill); **Supremo** (última
    camada) = círculo com anel e 4 pontas. Plaquinha "2/5" (filho `Rank`),
    nome embaixo numa linha (filho `Name`, fonte 16→12 e largura maior
    quando a célula vizinha está vazia). Estados (`node_state`): travado,
    liberado, disponível (verde + brilho), parcial (âmbar), máximo
    (dourado + brilho); foco/hover = contorno claro;
  - linhas de `requires` em "L" (sai de lado do requisito e desce na
    coluna do nó), douradas com brilho (`Glow`) quando o requisito foi
    comprado;
  - topo fixo do quadro: nome do ramo na cor da skill, "22 talentos · N
    pts gastos · escala com …" e "Próxima camada (X): faltam N pts".
- **Pan/zoom**: arrastar com qualquer botão do mouse fora dos nós,
  analógico direito, roda (no ponto do cursor), `+`/`-`, `LT`/`RT`; `L3`
  alterna visão geral (0,6×) e normal (o `R3` é o atalho do mapa no menu).
  O foco (`focus_entered`) chama `ensure_visible`: se o nó (com o nome e
  uma folga) sair da área, o quadro desliza até ele (`_pan_target` com
  lerp no `_process`). Busca/filtro levam o quadro ao 1º resultado.
- **Navegação por grade**: vizinhos de foco explícitos (`_wire_focus`): ↑/↓
  a linha mais próxima (e a coluna mais perto), ←/→ na mesma linha ou até
  2 linhas; ← da coluna da esquerda volta ao brasão do ramo, → sem vizinho
  vai pro Comprar, ↑ da 1ª linha vai pra busca, ↓ da última vai pra barra.
  Enter/A no brasão entra no 1º nó comprável.
- **Brasões** (2 colunas, 150×44): faixa e ícone da skill, nome com fonte
  ajustada, pontos gastos e 5 losangos = camadas liberadas.
- **Painel de detalhes**: ícone no mesmo estilo do nó, nome, "Ativa/Passiva
  · camada X", losangos do rank, custo, descrição, **rank atual e próximo**
  (ativa: poder/recarga/duração via `rank_mods_for`; rank 0 → "aprende a
  magia"; passiva: `describe_effects` com rank e rank+1), escala pela
  skill, requisitos coloridos, portão com "faltam N" e o motivo de
  bloqueio; botão Comprar com motivo curto ("Camada travada (faltam 1
  pt)", o completo no tooltip) e Colocar na barra.
- Rodapé igual (Ataque, 5 slots com teclas do `InputHints`, magias fora da
  barra); a dica de controles subiu para a linha de dica.
- `spell_bar.gd`: tooltip do slot mostra "Rank N: poder X%, recarga Y s"
  (`PerkSystem.rank_mods`) e a barra se refaz em `perk_purchased`. O
  bloco do slot na aba Talentos diz "(rank N)".

### Decisões e porquês

- **Pan em vez de rolar**: a árvore tem 18 linhas; no 1280×720 cabem ~4–5
  no zoom normal. Com pan + recentralizar no foco, o gamepad nunca perde
  o nó, e a visão geral (L3/roda) mostra o ramo quase todo.
- **Nome numa linha**: com 2 linhas o nome invadia o nó da linha de baixo
  (linha de 78 px). Encolher a fonte (até 12) e usar a célula vizinha
  vazia resolveu sem aumentar a árvore; o nome inteiro fica no detalhe.
- **Estado desenhado, não `modulate`**: o nó pinta a moldura/brilho pelo
  `state`; `modulate.a` fica só para apagar o que não bate com a busca.
- **LT/RT e L3** para zoom: o R3 já abre o mapa pelo CharacterMenu.

### Checagens ajustadas

- `check_ui_v9`: cores por `modulate` → `node_state()`/`TalentNode.state`;
  rank do nó no filho `Rank` ("1/2"); "grafo cabe sem rolar" → o quadro
  cabe na tela e **todo nó focado fica visível no quadro**; com dados
  reais, a largura do ramo (`_world_size.x`) cabe no quadro; `_offscreen`
  não desce em Controls com `clip_contents` (como já não descia em
  ScrollContainer).
- `check_v14_talents_ui.gd` (novo, ~77 ok): abrir, trocar árvore, tipos de
  nó, detalhes atual/próximo, compra e estados, linhas acesas, portão
  trava e libera (5/6 → 6/6), pan (API e arrasto do mouse), foco
  recentraliza (inclusive com animação), roda/+/L3, D-pad desce a árvore
  inteira com o nó sempre visível, ← → e ↓ para a barra, A/Y/B, busca leva
  o quadro ao resultado, colocar na barra (botão e `spell_needs_slot`),
  tooltip do slot com rank, cabe em 1280×720 e em 1920×1080 (com janela),
  nome de todo nó numa linha sem invadir outro nó. Com `--shots=<pasta>`
  e sem `--headless` salva 9 capturas.

### Resultado das checagens

**37/37**, 0 falhas / 0 alertas (todos os `tools/check_*.gd` e
`tools/sim_*.gd`, `APPDATA` e `--save-path` isolados, `check_perf_v7` com
`--fixed-fps 60`): check_v14_talents_ui (75 headless / 77 com janela),
ui_v9 (101), hud_v8 (145), menu_v8 (115), controls_v8 (87), v10 (64),
v12_slots (535), v14_trees (97), v9_integration (119), journey_v5 (1744),
demais como na parte G. Na 1ª rodada o talents_ui falhou 2× em headless (o
lerp do pan com delta minúsculo não chegava em 30 frames): o lerp agora
usa passo mínimo de 1/120 s e a checagem espera o quadro assentar.

### Pendências

- Sem animação de "pulso" nos nós disponíveis (dá para pôr no `_process`
  se quiser mais brilho).
- A visão geral (0,6×) deixa a fonte pixelada pequena; serve para se
  localizar, não para ler.

## Próximos passos

0. **Decisões do usuário** (ver `docs/resumo_manha.md`): chefes fáceis
   demais?; loot do baú pelo arquétipo (manter, trocar pela skill mais
   alta ou tirar); builds frágeis contra chefes (assassino/arqueiro/mago);
   ramo para as magias órfãs; reset de skills; quests nas cidades novas.

1. **Múltiplos saves** com slot picker na tela inicial (o save
   alternativo para testes já existe).
2. **Penalidade de morte** — perder parte do XP/ouro ou deixar um corpo do
   player para recuperar (estilo Tibia).
3. **Feedback** — ícones de buff/lentidão na HUD (útil agora com
   invisibilidade, encantamentos e formas), sons.
4. **Menu de opções** — tremor de tela, volume, escala da UI.
5. **Arte (pendências da v6)** — autotile de parede (as transições de
   bioma vieram nas pendências da v9), flores menores e grama com mais
   variação, `door_open` próprio para as casas, contraste da cripta e
   `limestone` fora do chão da caverna; números de dano que não se
   encostam; ajustes finos de aranha/morcego/chefe esqueleto; um segundo
   corpo base (feminino) para o criador de personagem; animações extras
   para NPCs.
6. **Validação de dados** — script que confere se todos os IDs citados nos
   JSON existem (spell de perk, item de baú, mob de spawner, sheet do
   `appearance.json`, ids de `vfx` das magias e de `projectiles`).
7. **Mais conteúdo** — quests nas cidades novas, quests repetíveis,
   itens novos por bioma (as lojas e baús das dungeons reaproveitam os
   itens da v2–v5), `tier`/`lore` nos itens especiais.

## Rodada v14 — lojas só com equipamento comum (coordenador)

Pedido do usuário: "vendedores só vendem items comuns".
- **Regra no jogo:** `ShopDB.get_shop` filtra o estoque na primeira leitura de cada loja, com `ShopDB.sells(id)`. Equipável só entra se `ItemDB.tier(id) == "common"`; poções e materiais continuam à venda. A regra vale mesmo se algum gerador recolocar itens raros no `shops.json`.
- **Dados:** saíram 240 entradas de equipamento não comum do `data/shops.json`.
  - As lojas que ficariam vazias ou quase vazias foram completadas com comuns do bioma e da base, a 2× o valor do item.
  - Isso vale principalmente para a Forja de Fortefrio, que ficava sem nada. Ela e a Forja de Solmorto foram de 0–2 para 10 equipáveis.
- **Onde achar o resto:** incomuns, raros e épicos agora só vêm de loot de região, de baús e de chefes.
- **Checagens:** `check_weapons_v11` e `check_v12_slots` passaram a exigir o contrário do que exigiam: o incomum **não** é vendido. A `check_weapons_v11` também confere o filtro em tempo de execução.
