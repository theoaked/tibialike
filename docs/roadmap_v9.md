# Roadmap v9 — personagem sem classe (skills distribuídas e árvore livre)

Planejada em 2026-12-22; começou depois da v8 (controles e interface).
**Concluída em 2026-12-23** — ver [Status](#status-2026-12-23).
Merge local pelo coordenador sem pedir ok (o usuário liberou), sem push.
0 gerações PixelLab (efeitos por código / `vfx_workbench`).

## Pedido do usuário

- Remover as **travas de classe** dos equipamentos.
- Na criação, em vez de escolher uma classe pronta, **distribuir pontos de
  skill**. No fim, o jogo mostra a **classe que mais se parece** com a
  distribuição — só informativo, sem efeito no jogo.
- Classes (no mínimo): arqueiro, ladrão, assassino, mago, mago de batalha,
  necromante, bruxo, feiticeiro, guerreiro, cavaleiro, paladino, bárbaro,
  monge, druida, xamã, curandeiro (pode haver mais).
- Para cada classe, skills e habilidades de árvore coerentes.
- **Árvore livre**: todas as habilidades de todas as classes disponíveis; o
  jogador molda o estilo pelos pontos.
- A cada nível: **1 ponto de árvore + 1 ponto de skill**.
- Skill **não sobe mais pelo uso** — só pelos pontos de nível.
- Tipos de skill definidos pelo coordenador, coerentes com o tema.

## Decisões do coordenador

### Skills (10)

| id | Nome | Afeta |
|---|---|---|
| `blades` | Lâminas | dano de espadas, adagas e cimitarras; crítico leve |
| `heavy` | Armas Pesadas | dano de machados, maças e montantes; vigor |
| `archery` | Arquearia | dano e alcance de arcos; precisão |
| `unarmed` | Punhos | dano desarmado/manoplas e cajados de monge; esquiva |
| `defense` | Defesa | vida máxima, defesa de escudo e armadura, bloqueio |
| `stealth` | Furtividade | crítico, dano pelas costas/veneno, velocidade |
| `elemental` | Magia Elemental | fogo, gelo e raio; mana |
| `shadow` | Magia Sombria | necromancia, maldições, dreno; mana |
| `holy` | Magia Sagrada | cura, luz, proteção; mana |
| `nature` | Magia Natural | natureza, espíritos, invocações, veneno; mana |

- Criação: **10 pontos** para distribuir (máx. 5 numa skill na criação); cada
  nível dá +1 ponto de skill e +1 ponto de árvore. Cada ponto numa skill
  aumenta o dano/efeito do que ela afeta (fórmula única, documentada) e dá
  crescimento de atributos (vida/mana/vigor) por nível conforme as skills
  mais altas. Teto por skill (ex.: 100) para resolver a pendência "skill sem
  teto" da v7.
- O arquétipo (classe informativa) é calculado comparando a distribuição com
  um perfil por classe (similaridade de cosseno); recalculado a cada nível e
  mostrado na criação, na aba Skills e na placa/tela de personagem.
- **Equipamento sem trava de classe**; o dano/efeito de cada item escala com
  a skill correspondente (espada → Lâminas, cajado → magia do elemento etc.).
  Kit inicial escolhido pelas 2 skills mais altas da criação.

### Árvore livre

- Um ramo por classe (16 ramos, ~6 nós cada: ~2–3 habilidades ativas/magias
  + passivas), todos disponíveis. Dentro do ramo, nós em sequência (precisa
  do anterior); entre ramos, livre. Habilidades ativas entram na barra
  (loadout). Poder escala com a skill do tipo.
- Dados divididos em arquivos por grupo para os agentes não conflitarem:
  `data/perks/*.json` e `data/spells/*.json` (carregados junto com os
  `data/perks.json`/`data/spells.json` atuais).

### Migração

Save antigo (com classe): converte a classe numa distribuição equivalente
(knight → Lâminas/Defesa/Armas Pesadas; mage → Elemental/Sagrada; paladin →
Arquearia/Sagrada/Defesa), devolve os pontos de árvore gastos e mantém
inventário/equipamento.

## Agentes (após a v8)

- **S — sistema**: skills/pontos/fórmulas/arquétipo, criação de personagem
  (substitui a seleção de classe, mantendo o criador de aparência da v6),
  fim das travas, escala de itens por skill, kit inicial, migração de save,
  fim do skill-up por uso.
- **T1 — ramos físicos**: guerreiro, cavaleiro, paladino, bárbaro, monge,
  arqueiro, ladrão, assassino (habilidades, passivas, VFX por código).
- **T2 — ramos mágicos**: mago, mago de batalha, feiticeiro, necromante,
  bruxo, druida, xamã, curandeiro.
- **U — interface**: árvore livre com 16 ramos (navegação, filtro por
  ramo/skill, busca), aba Skills com distribuição de pontos e arquétipo,
  integração com o menu de abas da v8.

Depois: QA (balanceamento com `tools/sim_balance_v7.gd` adaptado) + docs.

## Backlog do usuário para a árvore (pedido em 2026-12-22)

Entra na v9 (ramos T1/T2), distribuído pelos ramos onde fizer sentido —
"combina com" é só afinidade: qualquer build pode pegar.

- **Transmutação temporária** (forma alternativa por X s, herda ativas e/ou
  passivas; visual por recolor/tint/escala do sprite, 0 gerações):
  - **animais** — lobo (velocidade, mordida), urso (vida/resistência),
    corvo/morcego (esquiva, voo curto); afinidade druida/xamã;
  - **inimigos atuais** — vira o mob alvo (ou o último morto) e herda o
    ataque/passiva dele (ex.: projétil de gelo do Espectro, pele de pedra
    do Golem); afinidade bruxo/feiticeiro;
  - **outras** — sombra (intangível curto), elemental de fogo (aura de
    queimadura), gárgula de pedra (imóvel e quase imune).
- **Portais**: portal de viagem para cidades/vilarejos já **visitados**
  (usa a névoa do `MapFog`/lista de lugares do `world_layout.json`), com
  custo de mana e recarga; nível maior = mais destinos/menos recarga ou
  portal de grupo para voltar ao ponto de partida. Afinidade magias.
- **Invocações** (desbloqueio + melhorias: mais força, mais habilidades e
  **mais invocações simultâneas**): mortos-vivos (esqueleto, espectro;
  necromante), animais (lobo, urso, corvos; druida/xamã), outras
  (elemental, totem, golem de pedra, armas espectrais). Invocado = aliado
  com IA própria (segue o player, ataca alvos dele), sprite de mob
  existente com recolor/tint.
- **Invisibilidade**: mobs perdem o aggro e não veem o player por X s;
  atacar quebra (com bônus de dano no primeiro golpe); melhorias aumentam
  duração/velocidade. Afinidade furtividade.
- **Encantamento de arma**: fogo, gelo, raio, veneno, **sangue** (roubo de
  vida/sangramento), sagrado, sombra — buff temporário que usa o sistema de
  efeitos dos lendários (`item_effects.gd`). Afinidade mago de batalha.
- **Mais variedade** para builds: auras de grupo/pessoais, armadilhas,
  totens, gritos/provocações, contra-ataque/parry, investida/salto,
  teleporte curto (piscar), escudos de mana, maldições (fraqueza,
  lentidão), cura em área/ao longo do tempo, ressurreição própria (uma vez
  por X min), roubo de mana, explosões em cadeia, chuva de flechas,
  disparo múltiplo, ataque giratório, etc. Meta: ~6–8 nós por ramo
  (16 ramos ≈ 100–130 nós), com bastante sinergia entre ramos.

## Contrato técnico (coordenador, antes dos agentes)

- Já feito na `main`: `PerkSystem` e `SpellDB` também carregam
  `data/perks/*.json` e `data/spells/*.json` (mesmo formato dos arquivos
  principais; chaves somadas). `SpellCaster` tem o tipo `"ability"`:
  `{"type": "ability", "script": "res://scripts/abilities/<x>.gd", ...}` e o
  script expõe `static func cast(caster, spell, stats, dir, target)`.
  `Stats.get_mod(key)` aceita qualquer chave (passivos/buffs novos não
  precisam mexer no `stats.gd`); buffs temporários: `add_timed_modifier`.
- **Ramos** = uma árvore por classe em `data/perks/<grupo>.json`, id = id da
  classe (`warrior`, `knight`, `paladin`, `barbarian`, `monk`, `archer`,
  `thief`, `assassin` no `physical.json` do T1; `mage`, `battlemage`,
  `sorcerer`, `necromancer`, `warlock`, `druid`, `shaman`, `healer` no
  `arcane.json` do T2). Cada nó pode ter `"skill": "<id da skill>"` (escala
  pela skill do S). Magias novas em `data/spells/physical.json` /
  `arcane.json`, também com `"skill"`.
- **S** expõe em `Stats`: `get_skill(id) -> int`, `skill_mult(id) -> float`
  (multiplicador de dano/efeito da skill) e o sinal `skills_changed`. Até o
  S mesclar, T1/T2 usam `stats.has_method("skill_mult")` e caem em 1.0.
- **S** faz o `PerkSystem` tratar **todas** as árvores como disponíveis
  (ponto vale em qualquer ramo; dentro do ramo vale `requires`), e cuida da
  migração. **U** desenha a árvore livre lendo `PerkSystem` (todas as
  árvores) e a aba Skills/distribuição usando a API do S.
- Mecânicas novas (scripts em `scripts/abilities/`): **T1** — invisibilidade,
  encantamento de arma, armadilhas, investida/salto/piscar, giro, disparo
  múltiplo/chuva de flechas, gritos/provocação, contra-ataque.
  **T2** — invocações (aliados com IA; limite simultâneo por passivo),
  transmutação (animais/inimigo alvo/outras; tint/escala no
  `CharacterVisual` sem gerar arte), portais (destinos = lugares visitados
  via `MapFog`/`world_layout.json`), auras/totens, maldições, cura em
  área/tempo, escudo de mana, ressurreição própria, explosões em cadeia.
- VFX novos podem ir no `data/vfx.json` (só acrescentar chaves; o
  coordenador junta) ou ser desenhados pelo próprio script.

## Status (2026-12-23)

Rodada concluída na noite de 2026-12-22 → 23. Merges na `main` local,
sem push: contrato `1e77505`/`b224863`; S `f8a240b` (`3e50b4f`); U
`e295679` (`909ee0d`); T1 `2854470` (`79d31db`); T2 `b11060d` (`447534c`);
ajustes `44ccc81`, `ac54cb4`; QA `0efe216` (`00c03a4`, `b9e96dd`,
`ee23cca`, `eb8cb7f`). Documentação: README (criação, skills, árvore
livre, testar a v9), `docs/architecture.md` (seções "Personagem sem
classe" e "Árvore livre e habilidades"), `docs/adding_content.md`
(habilidade `ability`, ramo, arquétipo, fórmulas), devlog ("Rodada v9") e
`docs/resumo_manha.md`.

Gerações PixelLab: **0** (como planejado).

Checagens finais (0 falhas, save isolado): skills 258, interface v9 100,
habilidades T1 181, T2 118, integração v9 119, `sim_balance_v9` 0 alertas
— e as antigas adaptadas (jornada 1474, controles 81, HUD 142, menu 115,
regiões 784, overworld 227…).

| Item do pedido / contrato | Status | Onde |
|---|---|---|
| Sem travas de classe nos itens | ✅ | `items.json` (`equip.skill`), inventário, loja, tooltip "Escala com" |
| 10 skills por pontos, teto 100, fórmula única | ✅ `skill_mult` 1 + 5%/pt; Defesa 2%/pt; cura 2,5%/pt | `scripts/combat/stats.gd` |
| Criação: 10 pontos (máx. 5), sugestões, kit pelas 2 skills mais altas | ✅ | `scenes/ui/class_select.*`, `classes.json` → `skill_kits` |
| Classe mais parecida (informativa) | ✅ 16 arquétipos, cosseno; ⚠️ o baú usa `chest_class` | `data/archetypes.json`, `PlayerClassDB` |
| +1 ponto de árvore e +1 de skill por nível | ✅ | `Stats`, `PerkSystem`, selo do HUD |
| Skill não sobe pelo uso | ✅ `register_skill_use` no-op | `stats.gd` |
| Árvore livre de 16 ramos | ✅ 120 nós (8×7 físicos + 8×8 mágicos), busca e filtro | `data/perks/*.json`, `scenes/ui/perk_tree.gd` |
| Aba Skills com distribuição e arquétipo | ✅ | `scenes/ui/skills_tab.gd`, `skill_ui.gd` |
| Migração do save (classe → skills, pontos devolvidos) | ✅ save v4; ⚠️ pouca vida até gastar | `save_system.gd` (`LEGACY_CLASS_SKILLS`) |
| Backlog: transmutação (animais, inimigo, outras) | ✅ lobo, urso, corvo, sombra, gárgula, elemental de fogo, Mimetismo | `transmutation.gd`, `CharacterVisual.morph` |
| Backlog: portais (visitados, volta) | ✅ | `portal.gd`, `portal_picker.gd`, `portal_gate.gd` |
| Backlog: invocações (limite simultâneo) | ✅ teto geral 4 | `summon.gd`, `scripts/allies/ally.gd` |
| Backlog: invisibilidade | ✅ | `invisibility.gd` |
| Backlog: encantamento de arma (inclusive sangue) | ✅ 7 elementos | `weapon_enchant.gd`, `item_effects.gd` |
| Backlog: variedade (auras, armadilhas, provocação, contra-ataque, investida, piscar, escudo de mana, maldições, cura em área, ressurreição, roubo de mana, cadeia, chuva, múltiplo, giro) | ✅ | `scripts/abilities/*` |
| Rótulos pt-BR dos efeitos | ✅ (QA) | `PerkSystem.EFFECT_LABELS`/`PERCENT_KEYS`/`FLAG_LABELS` |
| QA de balanceamento | ✅ 9 builds, 0 alertas | `tools/sim_balance_v9.gd` |

Pendências:

- Assassino, arqueiro e mago puro dependem de poção contra chefes.
- Chefes (inclusive os das dungeons da v7 parte 4) morrem rápido para
  builds fortes.
- Loot de baú pelo arquétipo (`PlayerClassDB.chest_class`) é o único efeito
  do arquétipo — decidir se fica.
- Personagem migrado começa com pouca vida até gastar os pontos.
- Magias antigas sem ramo no `spells.json`; sem reset de skills.
