# Roadmap v8 — controles e interface

Rodada iniciada em 2026-12-22, antes da parte 4 da v7 (dungeons). Mesmo
modelo das anteriores: cada agente é dono de arquivos; merge local pelo
coordenador (sem push), com o ok do usuário antes de juntar. 0 gerações
PixelLab (efeitos por código ou `vfx_workbench`, que é grátis).

## Pedido do usuário

1. O ataque padrão (clique do mouse / RT) deve poder ser remapeado como
   qualquer ataque.
2. Ataque padrão do Paladino (arqueiro) = flecha simples.
3. Ataque padrão do Mago = impulso de ar + faísca (magia fraca).
4. Ao subir de nível: só uma mensagem + um indicador de que há pontos para
   gastar (sem janela modal).
5. Barras de vida/vigor/mana/XP refeitas, mais discretas (inspiração:
   Diablo).
6. Inventário refeito: itens em **lista**; equipamento ao redor de um
   **boneco** (elmo em cima, armadura no meio, arma de um lado, escudo do
   outro).
7. Menu que explique e mostre os **skills** (melee/magia/distância): nível,
   progresso, o que fazem.
8. **Um menu de personagem só, com abas** (inventário, talentos, skills,
   mapa, …). Qualquer atalho abre o menu na aba dele; dentro dele, trocar de
   aba.
9. **Travar mira** num alvo (útil para quem ataca de longe).

## Agente K — combate e controles

Dono de: `scenes/player/player.gd`, `scripts/combat/spell_caster.gd`,
`data/spells.json`, `data/classes.json`, `scenes/ui/spell_bar.gd` (+ trecho
dela no `hud.tscn`), seção `[input]` do `project.godot`, VFX novos do
ataque do mago (`data/vfx.json`, `scripts/vfx/*` só se preciso), nova
checagem `tools/check_controls_v8.gd`.

- K1. O ataque padrão vira um **slot de ataque** como os da barra de magias:
  o jogador escolhe que ataque/magia ele dispara (mesma UI de troca de slot
  que a barra já usa), salvo no save. Padrão por classe: Cavaleiro = golpe
  corpo a corpo; Paladino = flecha simples (`arrow_shot` ou uma versão sem
  custo/baixo custo); Mago = **novo** "Faísca do Vento" (impulso de ar +
  faísca: projétil curto e rápido, dano baixo, custo de mana mínimo ou zero,
  VFX próprio por código). Save antigo = padrão da classe.
- K2. **Travar mira**: tecla (sugestão: `Tab` / `R3` não — R3 é o
  mapa-múndi; escolha sem conflito, ex. `Tab` + `LB`… confira o input map)
  trava no inimigo mais próximo da mira; apertar de novo troca para o
  próximo; sair do alcance/morrer solta. Com mira travada, ataques e magias
  vão no alvo (mouse e gamepad). Indicador visual no alvo (anel/seta) e na
  placa. Funciona com a crosshair e com o modo gamepad.
- K3. Tudo funcionando com teclado+mouse e gamepad.

## Agente H — HUD

Dono de: `scenes/ui/hud.gd`, `scenes/ui/hud.tscn` (exceto o trecho da barra
de magias), `scenes/ui/perk_level_up.*` (aposentar), texturas/estilos novos
das barras, nova checagem `tools/check_hud_v8.gd`.

- H1. Barras discretas estilo Diablo: vida e mana como **orbes** ou barras
  compactas nos cantos inferiores, vigor e XP finos (XP numa linha ao longo
  da base), números só ao passar o mouse/ou pequenos. Sem cobrir o mundo;
  sem painel de fundo pesado. Tema medieval sombrio da v4.
- H2. Level-up: só toast/mensagem ("Nível N!") + **indicador persistente**
  (ícone/selo com o número de pontos não gastos) até gastar; clicar/atalho
  abre o menu na aba Talentos. Remover a janela modal de level-up.
- H3. O minimapa grande e o resto do HUD não se sobrepõem (pendência da v7).

## Agente M — menu de personagem com abas

Dono de: novo `scenes/ui/character_menu.*` (contêiner de abas),
`scenes/ui/inventory_panel.*`, `scenes/ui/item_*.gd`, `scenes/ui/perk_tree.*`,
`scenes/ui/world_map.*`, nova aba de skills (`scenes/ui/skills_tab.*`),
quest log se existir, `scenes/ui/ui_pause.gd` (se preciso), nova checagem
`tools/check_menu_v8.gd`.

- M1. Menu único com abas: **Inventário**, **Talentos**, **Skills**,
  **Mapa** (e Quests, se houver lista). Atalhos existentes (inventário,
  talentos, M) abrem o menu já na aba certa; trocar aba por clique, Q/E ou
  LB/RB; Esc/B fecha. Pausa via `UIPause` como hoje.
- M2. Inventário: lista de itens (ícone, nome com cor de raridade,
  quantidade, tipo/atributos resumidos), ordenar/filtrar simples; painel do
  **boneco** com os slots ao redor (elmo em cima, armadura no meio, arma à
  esquerda, escudo à direita, outros slots se existirem) — pode usar o
  `CharacterVisual` do player como boneco. Detalhes/comparação, usar,
  equipar, soltar e vender continuam funcionando (loja e saque usam os
  mesmos componentes — não quebrar).
- M3. Aba Skills: nível de cada skill (melee, magia, distância), barra de
  progresso para o próximo nível, quanto cada nível dá (+2% de dano hoje),
  como evolui (usos), em pt-BR claro.
- M4. Teclado, mouse e gamepad em todas as abas.

## Contrato entre agentes

- H abre o menu pela API do M: `CharacterMenu.open_tab("talents")` (ou
  equivalente, nomes de aba: `inventory`, `talents`, `skills`, `map`).
  Enquanto M não existir, H usa `has_method`/checagem e cai no comportamento
  antigo.
- K mantém as ações de input existentes; ações novas: `target_lock` (e
  `target_next` se precisar). M usa ações próprias para trocar aba
  (`menu_tab_prev`/`menu_tab_next`) — conflito no `project.godot` é
  esperado; o coordenador junta.

## Validação (todos)

Save real nunca tocado (`APPDATA` e `-- --save-path=` na subpasta própria do
scratchpad). `--import` 2× (class_name novo precisa de `--import` antes de
`--script`), `--quit-after 600`, todas as checagens `tools/check_*.gd`
(perf com `--fixed-fps 60`) + a nova do agente. Screenshots reais (janela)
na subpasta própria, conferidos com Read.

## Status da entrega

Concluída em 2026-12-22, **0 gerações** PixelLab. Merges na `main` local
(sem push): H `6fc179c`, K `bc3c62a`, M `aa358c6`; ajustes do coordenador
`edb1563`; docs nesta entrega.

| Pedido | Status | Onde |
|---|---|---|
| 1. Ataque padrão remapeável | ✅ slot `primary` do `SpellCaster` (`get_primary`/`set_primary`/`primary_options`/`cast_primary`), salvo no save; seletor `AttackPicker` pelo 1º slot da barra (mouse) ou botão "Ataque: …" da aba Talentos | `spell_caster.gd`, `attack_picker.gd`, `spell_bar.gd` |
| 2. Paladino = flecha simples | ✅ `arrow_basic` (Flecha Simples, 4 stamina, `gear_scale` 0,6) | `spells.json`, `classes.json` (`primary_attack`) |
| 3. Mago = impulso de ar + faísca | ✅ `wind_spark` (Faísca do Vento, 0 mana, curto e rápido, VFX próprio); Cavaleiro = `melee_strike` (Golpe) | `spells.json`, `vfx.json`, `build_icons_v8.py` |
| 4. Level-up sem janela | ✅ faixa "Nível N" + selo de pontos (clique / P abre Talentos); `perk_level_up.*` apagado; toast duplicado removido | `hud.gd`, `edb1563` |
| 5. Barras estilo Diablo | ✅ orbes de vida/mana, arco de vigor, linha de XP, números no tooltip | `hud_orb.gd`, `hud_xp_line.gd`, `build_ui_textures.py` → `hud_v8()` |
| 6. Inventário em lista + boneco | ✅ lista com ordenar/filtrar, boneco com slots em volta, detalhes, usar/equipar/soltar (X/Delete 2×) | `inventory_panel.gd` |
| 7. Menu de skills | ✅ aba Skills (nível, progresso, bônus, como sobe) | `skills_tab.gd` |
| 8. Menu único com abas | ✅ `CharacterMenu` (Inventário, Talentos, Skills, Mapa, Missões); I/Back, P/Start, M/R3; Q/E e LB/RB; Esc/B | `character_menu.gd` |
| 9. Travar mira | ✅ `target_lock` (Tab / L3), troca de alvo, solta ao morrer/longe/fora da tela, marcador + placa + crosshair | `player.gd`, `target_marker.gd` |
| H3. Minimapa grande sem sobrepor | ✅ `Minimap.big_rect` calculado pelo HUD | `hud.gd`, `minimap.gd` |

Mudanças de controle a saber: o **minimapa no controle saiu do L3** (agora
botão 15, Share/Misc1; `N` no teclado continua); o **zoom do mapa-múndi no
controle** foi para o analógico direito (LB/RB trocam de aba).

Checagens novas: `check_hud_v8.gd` (0 falhas, `--shots=` opcional),
`check_controls_v8.gd` (81 ok), `check_menu_v8.gd` (119 ok); as antigas
continuam 0 falhas (`check_perf_v7` e `check_journey_v5` ajustados ao
menu).

Pendências:

- Clique com o mouse **em cima de um orbe ou da linha de XP** não ataca
  (eles capturam o mouse para o tooltip).
- O inventário (e a loja) mostram **"outra classe"** em equipáveis de outra
  classe — some na v9 (personagem sem classe).
- No controle, o seletor de ataque só abre pela aba Talentos.

Documentação: README (controles, HUD, menu, ataque padrão, travar mira,
checagens), `docs/architecture.md`, `docs/adding_content.md` (campos
`basic`/`gear_scale`/`primary_attack`, aba nova no menu) e
`docs/devlog.md` (Rodada v8).
