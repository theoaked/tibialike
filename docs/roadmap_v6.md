# Roadmap v6 — acabamento da arte (código primeiro, PixelLab só no essencial)

Contrato da rodada v6 (iniciada 2026-12-22). Mesmo modelo das rodadas
anteriores: cada agente é dono de arquivos; fora deles, só mudanças mínimas
e localizadas. Merge local na `main` pelo coordenador (sem push).

## Pedido do usuário

Seguir com as pendências da v5, **economizando ao máximo as gerações do
PixelLab** (saldo no início: ~1073 de 2000, renova 2027-01-22). Regra: tudo
que der para resolver por código (Python/PIL, GDScript, shader) ou com as
ferramentas **gratuitas** do PixelLab (`pixelart_workbench`, `search_help`,
`estimate=true`) é feito assim. Geração paga só quando o código não resolve
bem, sempre com `estimate=true` antes e dentro do teto do agente.

Decisões do usuário:
- Tiles do mapa: PixelLab **modo standard** (1 geração por tileset).
- Criador de personagem: **só por código** (troca de paleta), corpo único.

## Regras gerais

- Escala 1:1 sempre; nada de redimensionar sprite no jogo. Redução feita
  **offline** (nearest + limpeza) é permitida se o resultado for revisado.
- Nunca usar arte de Tibia/CipSoft nem de outros jogos comerciais.
- Testes nunca tocam no save real: `APPDATA=<scratch>` e
  `-- --save-path=<scratch>/`.
- Cada agente registra no fim do relatório as **gerações gastas** (antes/depois
  com `get_balance`) e atualiza `assets/CREDITS.md` se trocar a origem de um
  asset (conflito nesse arquivo é esperado; o coordenador junta).
- Worktrees partem de commit antigo: rodar `git merge --ff-only main` antes de
  começar.
- Rodar as checagens antes de entregar: `--import` 2x, `--quit-after 600`,
  `tools/check_tile_collisions.gd`, `tools/check_paperdoll.gd`,
  `tools/check_journey_v5.gd` (todas com save isolado).

## Agente W — armas, escudos e itens do paper doll (teto: 10 gerações)

Dono de: `tools/pixellab_held.py`, `tools/pixellab_hands.json`,
`assets/chars/plb_*` (exceto `plb_base`, `plb_pants`, `plb_boots`, `plb_hair`,
`plb_tunic`), `tools/check_paperdoll.gd`.

- W1. Ângulo da arma suave entre quadros (sem saltos); 1º quadro do `slash`
  leste/oeste com a lâmina para frente.
- W2. Armas menos finas/simples: lâmina com contorno, brilho e guarda; maça,
  machado, cajado e arco legíveis em 32 px.
- W3. Escudo visível de perfil (borda/aro desenhado no lado).
- W4. Corda do arco esticando no `shoot`; tirar o risco acima da cabeça no
  tiro norte.
- W5. Gorro de couro (`plb_leather_cap`) sem parecer cabelo e manto sombrio
  sem capuz — por recolorir/editar pixels (código ou `pixelart_workbench`).

## Agente M — mobs, ícones e VFX (teto: 20 gerações)

Dono de: `assets/chars/pl_mob_*`, `assets/chars/pl_npc_*`,
`assets/sprites/items/`, `assets/sprites/spells/`, `scripts/vfx/vfx.gd`, `scripts/vfx/damage_number.gd`
(ou onde estiverem os números de dano), `tools/build_item_icons_v3.py`,
`tools/build_spell_icons_v3.py`, novo `tools/fix_sheets_v6.py`.

- M1. Lobo no porte certo (~40 px): reduzir offline e limpar, ou regenerar
  só se a redução ficar ruim.
- M2. Esqueleto sem tom avermelhado (troca de paleta para osso/cinza).
- M3. Chefe esqueleto: capa menos saturada (paleta) e walk sul menos duro
  (corrigir por código; regenerar só a direção sul se não der).
- M4. Ataque da aranha mais visível (deslocar/esticar quadros do ataque por
  código) e morcego mais legível de perfil.
- M5. Números de dano acima da cabeça real (usar `visual_top()` em vez de
  offset fixo) — vale para chefes de 48 px.
- M6. Ícones: arcos mais grossos; `arcane_shield` diferente do `iron_shield`
  (cor/brilho arcano). Por código/workbench.
- M7. Apagar `tools/build_item_icons_v3.py` e `tools/build_spell_icons_v3.py`
  (sobrescreveriam os ícones novos) e tirar referências nos docs.

## Agente T — tiles do mapa (teto: 40 gerações)

Dono de: `assets/tiles/*`, `tools/build_assets.py`, novo
`tools/build_tiles_v6.py`, `scenes/world/*_tiles.tscn` (só se precisar).

- T1. Trocar o atlas `world_tiles.png` (DCSS) por arte PixelLab no mesmo
  estilo sombrio dos personagens, **mantendo layout 8×6 e os nomes/coords de
  `TILES` em `tools/build_town_tiles.gd`** — os mapas e a colisão continuam
  valendo sem repintar.
- T2. Terrenos (grama, terra, calçamento, madeira, água, pisos de cripta e
  caverna, muros) via `create_topdown_tileset` **standard** (1 geração cada),
  pegando os tiles "cheios"; variações `_0/_1` por código (girar/espelhar/
  ruído leve) em vez de gerar.
- T3. Objetos (árvores, arbusto, fonte, estátua, caixote, porta, toco, tocha,
  baú, árvore morta): ver custo com `search_help`/`estimate`; usar o mais barato
  que fique bom; o que for simples pode ser desenhado por código/workbench.
- T4. `build_assets.py`: parar de gerar o atlas DCSS (e ícones, se ainda
  gerar), para não sobrescrever a arte nova. Créditos DCSS saem do CREDITS se
  nada mais usar.

## Agente C — criador de personagem (0 gerações)

Dono de: `scripts/visual/character_visual.gd`, `scripts/visual/lpc_appearance.gd`,
`scenes/ui/class_select.gd/.tscn`, `scripts/globals/game_state.gd`,
`scripts/globals/save_system.gd`, novo shader em `assets/shaders/` ou
`scripts/visual/`.

- C1. Na tela de seleção de classe: escolher **cor de pele** (4–6 tons),
  **cor de cabelo** (5–6) e **cor da roupa inicial** (túnica/calça, 4–5),
  com prévia animada do boneco.
- C2. Implementação por troca de paleta (shader com tabela de cores) nas
  camadas `plb_base`, `plb_hair`, `plb_tunic`, `plb_pants`; os itens
  equipados não mudam de cor.
- C3. Aparência salva no save (`GameState`/`SaveSystem`, com versão e
  compatibilidade com saves antigos = aparência padrão).
- C4. Teclado e gamepad funcionam na tela nova (padrão do tema da v4).

## Depois dos agentes

Merge (W, M, T, C) → QA (jornada + checagem visual de cada classe, mapa,
mobs) → docs (README, `docs/architecture.md`, `docs/adding_content.md`,
`docs/devlog.md` seção v6, CREDITS) → status da entrega aqui.
