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

## Próximos passos

1. **Dungeon (10d)** — nova cena com os tiles de dungeon/cripta que já estão
   no atlas (`dungeon_floor_*`, `crypt_*`, `dungeon_wall_*`, porta, baú,
   tocha), transição cidade ↔ dungeon, spawner do Necromante como chefe.
2. **Múltiplos saves** — slot picker na tela inicial.
3. **UI de magias** — reorganizar a barra / esquecer magia.
4. **Persistência do mundo** — itens no chão (ervas) e baús no save.
5. **Feedback** — ícone/tinta de lentidão, painel de skills, sons.
6. **Tema de UI** — fontes e painéis no estilo do jogo.
7. **Validação de dados** — script que confere se todos os IDs citados nos
   JSON existem (hoje só a sintaxe é validada; ver `docs/adding_content.md`).
