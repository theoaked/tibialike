# Roadmap v14: dual wield, soco, paladino e talentos estilo Diablo 4

Rodada iniciada em 2026-12-23. O modelo é o mesmo das anteriores:
- agentes por papel, cada um em sua worktree, partindo de `git merge --ff-only main`;
- merge local `--no-ff` feito pelo coordenador, sem push;
- o save real nunca é tocado: rode o Godot com `APPDATA=<pasta temporária>`
  e `-- --save-path=<pasta temporária>/`.

## Pedido do usuário

1. Uma animação de ataque para dual wield (pode usar o PixelLab).
2. O paladino começa com martelo e escudo, não com arco.
3. Um ataque primário **"Soco"** disponível para todo personagem criado; é a
   base das habilidades de monge.
4. Reformular o menu da árvore de habilidades, inspirado no Diablo 4.
5. Árvores maiores, com cada habilidade menos determinante:
   - passivas mais fracas;
   - ativas precisam de mais pontos para chegar ao máximo;
   - ativas mais espaçadas entre as passivas.

O resto da arte (casas, chão, muros, relevo) foi trocado fora desta rodada,
no commit `9a89bdd`. Não mexa nisso.

## Fases

- **Fase 1, em paralelo**:
  - **W**, animação de dual wield;
  - **G**, Soco, martelo de uma mão e paladino;
  - **T**, regras e dados das árvores maiores.
- **Fase 2**: **U**, o menu da árvore no estilo Diablo 4, já com os dados do T.
- **Integração**: o coordenador mescla, roda a bateria toda
  (`tools/check_*.gd` e `tools/sim_*.gd`) e regenera o catálogo
  (`python tools/build_catalog.py`).

## Contratos entre os agentes

### Soco (G)

- Id `punch`, nome "Soco", em `data/spells.json`:
  - `basic: true`, corpo a corpo, recurso vigor e custo 0;
  - skill `unarmed`;
  - mais rápido que o Golpe, com dano dos punhos: base + luvas, **sem a arma**.
- Todo personagem conhece o Soco, inclusive os de saves antigos. Ele aparece
  sempre no seletor de ataque padrão e não depende de arma.
- O kit `unarmed` começa com o Soco como ataque padrão.
- "Base do monge": as ativas de monge (`monk_*` de dano) usam o dano do Soco
  como base.
- O G cria as chaves de modificador `punch_damage_pct` (dano do Soco e das
  ativas de monge) e `punch_speed_pct` (recarga do Soco). Elas entram em
  `PerkSystem.describe_effects`.
- O T usa essas chaves nas passivas da árvore do monge.

### Martelo de uma mão e paladino (G)

- Tipo de arma novo `mace`, "Martelo", em `data/weapon_types.json`:
  - uma mão, família `heavy`, skill `heavy`;
  - entre o machado e a espada longa em velocidade, com uma chance pequena de
    atordoar.
- Itens novos de martelo de uma mão: um inicial de tier 1 e algumas variações
  por cor (`tools/build_item_variants.py`), com arte na mão
  (`tools/pixellab_held.py`).
- O arquétipo paladino passa a ser de martelo, escudo e luz. Ao escolher o
  preset Paladino na criação, o personagem começa com martelo de uma mão,
  escudo e ataque padrão Golpe, sem arco.

### Árvores maiores (T)

O formato dos dados continua em `data/perks/*.json`, com campos novos:

- **Nó**:
  - `col` 0..4 e `row` 0..N (N até cerca de 18);
  - `type` `passive` ou `active`;
  - `requires`, `min_level`, `max_rank` e `cost`, como hoje.
- **Ativa**: `max_rank` 5. O rank 1 dá a magia; cada rank extra soma poder
  pelo campo `rank_scaling` do nó, por exemplo
  `{"power_pct": 0.12, "cooldown_pct": -0.04}` por rank acima de 1.
  - O T aplica isso no `SpellCaster`, no dano, na cura, no escudo e na
    duração, onde fizer sentido.
  - `PerkSystem.rank_power(spell_id) -> float` devolve o multiplicador
    (1.0 sem bônus) para a UI mostrar.
- **Passivas** mais fracas, com cerca de metade do valor por rank de hoje e
  mais ranks (3 a 5). Entre duas ativas há pelo menos 2 ou 3 passivas.
- **Árvore**, campo novo `gates`, no estilo dos "portões" do Diablo 4, por
  exemplo `[{"row": 0, "points": 0}, {"row": 4, "points": 6}, ...]`:
  - para comprar um nó com `row >= gate.row`, é preciso ter gasto ao menos
    `gate.points` pontos naquela árvore;
  - `PerkSystem.tree_points(tree_id)` e `gate_block_reason` entram no
    `buy_block_reason`.
- **Pontos**: passam a ser 2 por nível (`earned_points`).
- **Save**: a versão sobe. Ao carregar um save antigo, os pontos de talento
  são devolvidos, as árvores zeram, a barra é saneada e aparece um aviso.
  O Soco continua conhecido.

### Menu estilo Diablo 4 (U, fase 2)

Ele só lê o que o T expõe: `get_tree_def`, `get_nodes`, `gates`,
`tree_points`, `rank_power`, `buy_block_reason`, `describe_effects` etc.
Os detalhes ficam no briefing do U.
