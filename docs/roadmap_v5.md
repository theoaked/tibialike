# Roadmap v5 — arte própria (PixelLab)

Contrato da rodada v5 (iniciada 2026-12-22). Mesmo modelo das rodadas
anteriores: cada agente é dono de arquivos; fora deles, só mudanças mínimas
e localizadas. Merge local na `main` pelo coordenador (sem push).

## Pedido do usuário

O usuário não gostou das artes (LPC "infantil", proporções). Quer estilo
**medieval sombrio e mais realista, mantendo o retrô** (referências: Elden
Ring, Dark Souls, Game of Thrones). Assinou o **PixelLab Tier 1** (2000
gerações/mês, 8 jobs simultâneos, renova 2027-01-22).

Decisões do usuário:
- Arte nova para **classes + NPCs**, **mobs e chefes** e **ícones de
  itens/magias**. Tiles do mapa ficam como estão (DCSS).
- **Itens equipados visíveis**: armadura, elmo, escudo e arma (paper doll
  PixelLab, experimental).
- **Um corpo base único** para todas as classes (plano futuro do usuário:
  criador de personagem — manter o corpo base reaproveitável).
- Tamanho: **32 px** (personagem ~1 tile), vista **low top-down**, escala
  1:1 no jogo (nunca reduzir/ampliar sprite: distorce os pixels).

## O que já existe (coordenador, commits `f02e5e9` e `c9bdeb5`)

- `tools/build_pixellab.py`:
  - `python tools/build_pixellab.py <zip> <sheet_id>` → personagem inteiro
    numa sheet (NPC, mob, chefe).
  - `python tools/build_pixellab.py --outfit <zip_outfit> plb` → corpo nu
    (`plb_base`) + uma sheet por item (`plb_<nome_do_item>`), mesmo quadro,
    alinhamento de pé automático (corrige o walk que o PixelLab gera 1-3 px
    deslocado). O nome da sheet do item vem do `name` dado no `make_item`.
  - Saída: `assets/chars/<sheet_id>.png` + `assets/chars/<sheet_id>.json`
    (um manifesto por sheet — dois agentes nunca editam o mesmo arquivo).
  - Animações reconhecidas pelo NOME no PixelLab (dígitos e `-<id>` no fim
    são ignorados): `walk`, `slash`, `cast` (→ spellcast), `shoot`, `death`
    (→ hurt; pode ser só sul). Oeste = espelho do leste (gere só S, N, L).
- `CharacterVisual` (`scripts/visual/character_visual.gd`): entrada com
  `"native": true` no `data/appearance.json` desenha as sheets 1:1; o pé
  vem do `foot` do manifesto. Paper doll native: `layers` da classe +
  para cada slot (`armor`, `helmet`, `shield`, `weapon`) o campo **`pl`**
  do item equipado, ou `slot_defaults[slot]` da classe se o slot estiver
  vazio / o item não tiver `pl`. Arco equipado + animação `shoot` na sheet
  → `play_shoot` usa shoot; senão spellcast. Ataque native = sempre slash.
- Cavaleiro provisório `pl_knight` (personagem inteiro, sem paper doll).

### Personagem base no PixelLab (paper doll)

| O quê | ID |
|---|---|
| Corpo base 32 px (nu, careca, roupa de baixo branca) | `5c623572-6924-4f41-8df4-4c3e10168332` |
| Animação `walk` (pixminimax, S/N/L) | grupo `d69236a4-6dd0-4588-a79c-3ba0b73cf775` |
| Animação `slash2` (skeleton-v3, move slash, S/N/L) | grupo `00381b23-9ea5-4801-84da-b8f72c63dc4e` |
| Animação `cast2` (skeleton-v3, move cast, S/N/L) | grupo `d62d3870-42bf-4d1b-a5d7-79aa164ea665` |
| Animação `death` (pixminimax, só S) | grupo `c8181920-0763-4d5e-a8b2-f2502715432f` |
| Item de teste `iron_helmet` (slot head, já vestido nas 4 animações) | `4cb1cac2-e454-4f5c-b55f-2d3a66a5b951` |

Lições do protótipo:
- Animação de ataque/magia no corpo nu: usar **skeleton-v3 com `move`**
  (slash, cast, shoot_bow…). O pixminimax "inventa" uma espada grudada no
  corpo — inaceitável para paper doll.
- Custo: `make_item` ≈ 6 gerações; `dress_animation` ≈ 6–10 por animação
  (≈ 36 por item com as 4 animações). Sempre `estimate=true` antes de algo
  caro.
- Download do outfit: `https://api.pixellab.ai/mcp/characters/<id>/outfit`
  (sem auth). Download de personagem inteiro: `.../characters/<id>/download`.
- `wait_for_jobs` libera os slots; limite de 8 jobs na conta inteira.

## Agentes e donos

| Agente | Dono de | Orçamento (gerações) | Jobs simultâneos |
|---|---|---|---|
| **E — Equipamento/Player** | sheets `plb_*`, seções `classes` e `items` do `data/appearance.json`, `scripts/visual/character_visual.gd`, `scripts/visual/lpc_appearance.gd`, `tools/build_pixellab.py` | até 1100 | até 4 |
| **N — NPCs, mobs e chefes** | sheets `pl_npc_*` e `pl_mob_*`, seções `npcs` e `mobs` do `data/appearance.json`, `scripts/combat/corpse.gd` (cadáver de mob native) | até 450 | até 3 |
| **I — Ícones** | `assets/sprites/items/*.png`, `assets/sprites/spells/*.png` (e os `.import`), ferramenta nova `tools/` de ícones se precisar | até 150 | 1 |

Depois: **QA** e **Documentação**.

### E — Equipamento/Player

1. Itens no corpo base `5c623572…` (todos os 25 equipáveis de
   `data/items.json`: 12 armas, 7 armaduras, 3 elmos, 2 escudos), cada um
   vestido (`dress_animation`) em walk, slash2, cast2 e death, e no `shoot`
   que você criar (skeleton-v3 move `shoot_bow`) — bows precisam dela.
2. Roupas iniciais da classe (`slot_defaults`) e camadas fixas (`layers`):
   o corpo está de roupa de baixo e careca — crie pelo menos calça/botas
   simples (sempre por baixo), cabelo (padrão do slot `helmet`) e túnica
   simples (padrão do slot `armor`). Cavaleiro, paladino e mago ficam com
   a mesma base; diferenciam-se pelo equipamento inicial (classes.json).
3. Armas e escudos ("held"): `make_item` não faz slot de mão; o caminho
   documentado é `take_apart` de um personagem desenhado segurando a arma
   (`search_help` explica). Se a qualidade for ruim, alternativa aceitável:
   arma desenhada com `pixelart_workbench` como camada própria. Arma
   precisa acompanhar a mão no slash.
4. No final, trocar `classes.knight/paladin/mage` para o paper doll native
   (`plb_base` + defaults) e dar `pl` a todos os itens; `pl_knight` pode
   ser apagado.
5. Ordem de desenho: armas atrás do corpo olhando para o norte ficam como o
   PixelLab exportar (aceitável); registre o que ficou estranho.

### N — NPCs, mobs e chefes

1. NPCs (`merchant`, `villager`, `blacksmith`, `healer`, `guard`,
   `mage_trainer`): personagem inteiro 32 px, só `walk` (rotação parada +
   passos; NPCs quase não andam — rotações bastam se sobrar pouco).
2. Mobs (`data/mobs.json`, 14): `rat`, `spider`, `wolf`, `skeleton`,
   `troll`, `bat`, `slime`, `goblin`, `goblin_archer`, `orc`, `orc_shaman`,
   `cave_troll`, `skeleton_warrior` (chefe), `necromancer` (chefe). Com
   `walk`, `slash` (ou `shoot` no arqueiro / `cast` nos conjuradores) e
   `death`. Tamanho pelo porte: pequenos 32 px, troll/orc ~40, chefes até
   48 px (≤ 1,5 tile). Quadrúpedes: `body_type="quadruped"` + template;
   corpos não humanos (aranha, morcego, slime) seguem as dicas do
   `create_character` (desenhar e rotacionar com mode="pro").
3. Entrada no appearance.json com `"native": true` (escala 1,0) e a sheet
   em `layers`. Cadáver: `LpcAppearance.corpse_texture` + `corpse.gd`
   precisam respeitar native (escala 1, pé do manifesto) — hoje usam a
   escala LPC 0,7.
4. Mob novo sem entrada continua caindo no fallback (sprite DCSS) — não
   quebrar.

### I — Ícones

1. 44 itens (`data/items.json`, inclusive materiais, poções, quest, moeda)
   e 17 magias (`data/spells.json`): ícone **32×32** no mesmo estilo
   sombrio, fundo transparente, legível pequeno. Substitui os PNGs nos
   mesmos caminhos (`assets/sprites/items/<item_id>.png`,
   `assets/sprites/spells/<spell_id>.png`) — o `SpriteLookup` já procura lá.
2. Itens de mesma família (ex. cajado de carvalho vs. arcano) devem ser
   distinguíveis à primeira vista (cor/forma), porque o jogador compara.

## Regras para todos

- Primeiro comando no worktree: `git merge --ff-only main`.
- **Nunca** tocar no save real (`%APPDATA%\Godot\app_userdata\TibiaLikeRPG\`).
  Ao rodar o Godot: `APPDATA=<pasta temporária>` **e**
  `-- --save-path=<pasta temporária>/`.
- Godot: `C:/Users/eduar/Downloads/Godot_v4.6.2-stable_win64.exe/Godot_v4.6.2-stable_win64_console.exe`;
  rodar `--headless --path . --import` (2x) antes de testar.
- Créditos: registrar em `assets/CREDITS.md` (seção PixelLab) o que foi
  gerado. Nada de assets de Tibia/CipSoft ou de outro jogo comercial;
  prompts descrevem o estilo, nunca pedem para copiar personagem existente.
- Antes de gastar: `estimate=true`. Respeitar orçamento e jobs simultâneos
  (a conta tem 8 slots, compartilhados pelos 3 agentes).
- Qualidade: inspecionar cada resultado (`pixelart_workbench inspect`);
  refazer o que estiver ruim (apagar antes com `delete_animation` /
  `delete_character`). Registrar IDs do PixelLab no relatório final.
- Commit no próprio branch, mensagens em pt-BR, com
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Status da entrega (2026-12-22)

Rodada concluída e mesclada na `main` (merges `eef4c72` I, `66da5e2` E,
`a0b6841` N — os dois últimos com conflito só no `assets/CREDITS.md`,
resolvido juntando as seções). Correção do coordenador: `c4c9530` (mob
native usa o `shoot` da própria sheet). QA: `f7352de` (merge `eba1668`).
Remoção do LPC por decisão do usuário: `f75072a` (+ `cc2211d`).
Documentação: README, `docs/architecture.md`, `docs/adding_content.md`,
`assets/CREDITS.md` e a seção "Rodada v5" do `docs/devlog.md`.

Gerações: protótipo ~66, E ~660, N ~180, I ~40 — total ~946 de 2000/mês
(todos dentro do orçamento).

| Pedido / item do contrato | Status | Onde |
|---|---|---|
| Arte nova, estilo medieval sombrio, 32 px, 1:1 | ✅ | `assets/chars/*.png` + `*.json` (`"native": true`), `tools/build_pixellab.py` |
| Um corpo base único para as 3 classes | ✅ | `plb_base` (PixelLab `5c623572…`); `classes.knight/paladin/mage` no `appearance.json` |
| E1. 25 equipáveis como camadas, em walk/slash/cast/death (+ shoot nos do Paladino) | ✅ | 7 armaduras + 3 elmos PixelLab (`plb_*`); campo `pl` em todos os itens |
| E2. Roupas iniciais e camadas fixas | ✅ | `layers` = `plb_base`, `plb_pants`, `plb_boots`; `slot_defaults` = `plb_tunic` (armadura), `plb_hair` (elmo) |
| E3. Armas e escudos acompanhando a mão | ✅ (alternativa do contrato) | desenhados em código: `tools/pixellab_held.py` + `tools/pixellab_hands.json`; camada da frente e `_back` |
| E4. Classes no paper doll native; `pl_knight` apagado | ✅ | `appearance.json`, `character_visual.gd`, `lpc_appearance.gd` (`native_slot_layers`) |
| E5. Registrar o que ficou estranho | ✅ | devlog → "Ressalvas conhecidas (v5)" |
| N1. 6 NPCs (walk) | ✅ | `pl_npc_*` |
| N2. 14 mobs/chefes (walk, ataque, death; tamanho pelo porte; quadrúpedes) | ✅ | `pl_mob_*` (32 / 40 / 48 px) |
| N3. Entrada native + cadáver 1:1 com pé do manifesto | ✅ | `appearance.json` → `mobs`/`npcs`; `corpse.gd` |
| N4. Mob sem entrada continua no fallback | ✅ | `SpriteLookup.for_mob_fallback`; conferido pela jornada v5 |
| I1. 44 ícones de item + 17 de magia, 32×32 | ✅ | `assets/sprites/items/`, `assets/sprites/spells/` |
| I2. Itens da mesma família distinguíveis | ✅ (ressalva: arcos finos) | idem |
| Créditos PixelLab | ✅ | `assets/CREDITS.md` |
| QA: placa de nome no topo real da arte | ✅ | `CharacterVisual.visual_top()`, `LpcAppearance.content_top()`, `nameplate.gd` |
| QA: rig sem sprites velhos; pé do corpo base | ✅ | `character_visual.gd` (`_clear_rig`, `_rebuild`) |
| QA: jornada headless | ✅ 1026 checagens ok | `tools/check_journey_v5.gd`; `tools/check_paperdoll.gd` |
| Remover o LPC (decisão do usuário no fim da rodada) | ✅ | `f75072a`: `assets/lpc/**`, `tools/build_lpc.py`, campos LPC dos itens, `mobs.zombie` |
| Tiles do mapa | ➖ fora do escopo (decisão do usuário) | continuam DCSS |

Pendências/ressalvas (detalhes no devlog): armas simples (ângulo que pula
entre quadros, 1º quadro do slash leste com a espada para trás), escudo
pouco visível de lado, corda do arco parada, gorro/manto/risco no tiro
norte, ajustes finos de alguns mobs, NPCs só com walk, arcos finos nos
ícones, números de dano no meio dos chefes de 48 px (`vfx.gd:45`), mago
masculino (corpo único), tiles DCSS.
