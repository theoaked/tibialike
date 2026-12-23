# Roadmap v11 — classes de armas

Rodada iniciada em 2026-12-23. Mesmo modelo das anteriores: agentes por
papel em worktrees, merge local pelo coordenador (sem push; merge liberado
sem pedir ok), save real nunca tocado.

## Pedido do usuário

- **Mão principal**: arco (2 mãos), facas (também na mão oposta → dual
  wield), lanças, varinhas, espadas, katanas, machados (1 mão, aceitam item
  na mão oposta); cajados, espadas longas, machados de batalha, martelos de
  batalha (2 mãos).
- **Mão oposta**: escudos, escudos pesados e focos mágicos (livros de
  magia, orbes, pedras, artefatos), que **dão habilidades de magia**.
- **Regras**: faca mais rápida que espada, que é mais rápida que espada
  longa etc. (vale para todas); faca dá menos dano que espada, que dá menos
  que espada longa etc.; katana é rara, lógica de espada com menos dano e
  mais crítico e velocidade; arma ou escudo grande/pesado é mais lento e
  deixa o personagem mais lento.

## Decisões do coordenador

Tipos (`equip.weapon_type` no `items.json`; tabela em
`data/weapon_types.json`, dono: agente W):

| Tipo | Mãos | Recarga do golpe (s) | Dano por golpe (faixa de `attack`) | Crítico | Velocidade de andar |
|---|---|---|---|---|---|
| `dagger` faca | 1 (vai na oposta) | 0,38 | baixo | +8% | — |
| `katana` (rara) | 1 | 0,45 | abaixo da espada | +20%, crítico ×2,25 | — |
| `sword` espada | 1 | 0,55 | médio | +5% | — |
| `wand` varinha | 1 | 0,50 | muito baixo (poder mágico) | — | — |
| `spear` lança | 1 | 0,65 | médio, **alcance 2 tiles em linha** | — | — |
| `axe` machado | 1 | 0,70 | médio-alto | — | — |
| `longsword` espada longa | 2 | 0,85 | alto | +5% | −4% |
| `staff` cajado | 2 | 0,80 | baixo (poder mágico alto) | — | — |
| `greataxe` machado de batalha | 2 | 1,00 | muito alto | — | −7% |
| `warhammer` martelo de batalha | 2 | 1,10 | muito alto, chance de atordoar | — | −9% |
| `bow` arco | 2 | (magias de flecha) | — | — | — |
| `shield` escudo | oposta | — | defesa | — | — |
| `heavy_shield` escudo pesado | oposta | golpes +10% de recarga | defesa alta, bloqueio | — | −6% |
| `focus` foco mágico | oposta | — | poder mágico + **habilidades** (`grants_spells`) | — | — |

O dano por segundo fica parecido entre os tipos da mesma família. A arma
pesada dá golpes maiores e mais lentos. Os números finais são do agente W,
validados por simulação.

- O slot `shield` continua com esse id (compatível com o save), mas na UI
  vira **"Mão oposta"**.
- **2 mãos**:
  - Equipar uma arma de 2 mãos devolve o item da mão oposta ao inventário.
  - Equipar algo na mão oposta com uma arma de 2 mãos devolve a arma.
  - Sem espaço no inventário, recusa e avisa.
- **Dual wield**: faca na mão oposta só junto com faca na mão principal.
  - Os golpes alternam as mãos.
  - Recarga ×0,8, e o golpe da mão oposta usa o `attack` dela.
- **Focos**:
  - `grants_spells` entram em `PerkSystem.known_spells()` enquanto o foco
    estiver equipado. Podem ir à barra e ser o ataque padrão.
  - Ao tirar o foco, saem da barra (`sanitize_loadout`).
- **Peso**: o `move_speed_pct` do tipo (e do item, se tiver) entra como
  modificador do Stats enquanto equipado.
- Sem trava de nível nem de classe, como na v9.
- Itens existentes são reclassificados:
  - espadas → `sword`;
  - Lâmina da Cripta e Cimitarra → `sword`;
  - Machado de Batalha e Mordida-de-Gelo → `greataxe`;
  - Montante de Obsidiana e Queda Estelar → `longsword`;
  - cajados → `staff`;
  - arcos → `bow`;
  - escudos → `shield`.
- **Itens novos**: cerca de 3 por tipo novo (inicial, médio, alto) e 2
  katanas raras. Entram em lojas, baús e loot de região conforme o tier.

## Agente W — regras, dados e UI

Dono de:
- `data/weapon_types.json` (novo);
- `items.json` (campos de equip e itens novos);
- `shops.json`, `chests.json`, `loot_tiers.json`;
- `scripts/inventory/equipment.gd`;
- `scenes/player/player.gd` (só o golpe: recarga, alcance, dual wield, atordoar);
- `scripts/combat/stats.gd` (crítico por arma);
- `scripts/globals/perk_system.gd` (`known_spells` dos focos);
- `scenes/ui/inventory_panel.gd` e `item_*.gd`:
  - rótulo "Mão oposta";
  - botão "Equipar na mão oposta" para a faca;
  - tooltip com tipo, mãos, velocidade e peso;
- `tools/check_weapons_v11.gd`;
- simulação de DPS.

## Agente A — arte (0 a 40 gerações)

Dono de:
- `tools/pixellab_held.py` (novos `kind`: `dagger`, `spear`, `wand`, `hammer`, `orb`/`tome`; escudo pesado; **faca na mão esquerda** para o dual wield, com camada `plb_<id>_off`);
- `tools/build_*` de ícones;
- `assets/chars/plb_*`;
- `assets/sprites/items/*`;
- `data/appearance.json` (entradas dos itens novos);
- `assets/CREDITS.md`.

As camadas de mão são desenhadas por código (0 gerações). Os ícones podem
sair de um lote do PixelLab (`create_1_direction_object`, cerca de 10
gerações por 64 candidatos), com teto de 40 gerações.

## Contrato

Os ids dos itens novos estão na seção "Itens" abaixo (fixos). O A pode
desenhar a partir do tipo e do tier; até a arte entrar, item sem camada ou
ícone usa o fallback que já existe. Faca na mão oposta: o W pede a camada
`plb_<id>_off` (o A a gera para as 3 facas).

## Itens

Ids definidos pelo coordenador. Nomes e números finais são do W; a arte, do A.

| Id | Nome | Tipo | Tier |
|---|---|---|---|
| `rusty_dagger` | Faca Enferrujada | dagger | 1 |
| `iron_dagger` | Adaga de Ferro | dagger | 2 |
| `shadow_fang` | Presa Sombria | dagger | 3 |
| `ashigaru_katana` | Katana do Andarilho | katana | 2 (rara) |
| `moonlit_katana` | Katana do Luar | katana | 3 (rara) |
| `hunting_spear` | Lança de Caça | spear | 1 |
| `iron_spear` | Lança de Ferro | spear | 2 |
| `dragoon_spear` | Lança do Dragão | spear | 3 |
| `hatchet` | Machadinha | axe | 1 |
| `bearded_axe` | Machado Barbado | axe | 2 |
| `runic_axe` | Machado Rúnico | axe | 3 |
| `apprentice_wand` | Varinha de Aprendiz | wand | 1 |
| `ember_wand` | Varinha de Brasa | wand | 2 |
| `void_wand` | Varinha do Vazio | wand | 3 |
| `knight_longsword` | Espada Longa do Cavaleiro | longsword | 2 |
| `war_maul` | Marreta de Guerra | warhammer | 1 |
| `iron_warhammer` | Martelo de Guerra | warhammer | 2 |
| `thunder_hammer` | Martelo do Trovão | warhammer | 3 |
| `tower_shield` | Escudo Torre | heavy_shield | 2 |
| `bastion_shield` | Escudo Bastião | heavy_shield | 3 |
| `apprentice_tome` | Grimório de Aprendiz | focus (tome) | 1 |
| `frost_orb` | Orbe de Gelo | focus (orb) | 2 |
| `ember_stone` | Pedra de Brasa | focus (stone) | 2 |
| `necro_tome` | Tomo Necrótico | focus (tome) | 3 |
| `sun_relic` | Relíquia Solar | focus (artifact) | 3 |

Reclassificados (sem item novo): `rusty_sword`/`iron_sword`/`crypt_blade`/
`legend_thornfang`/`legend_sunscorch` → sword; `obsidian_greatsword`/
`legend_starfall` → longsword; `battle_axe`/`legend_frostbite` → greataxe;
cajados → staff; arcos → bow; escudos → shield.

## Status

- **Agente W — feito** (branch do agente, sem push). Números finais em
  `data/weapon_types.json` e na seção "Tipos de arma e mão oposta (v11)" do
  README; regras e decisões no `docs/devlog.md` (Rodada v11 — parte W);
  como adicionar arma/tipo em `docs/adding_content.md` (Tipo de arma novo).
  - Dano por golpe = (golpe base 16 + `attack`) × recarga ÷ 0,6 × `dps_mult`; vigor
    do golpe ∝ recarga. `attack` dos itens antigos não mudou.
  - Faca na mão oposta fica no slot `shield`; a camada pedida ao A é
    `plb_<id>_off` (ou `pl_off` no appearance.json) para `rusty_dagger`,
    `iron_dagger` e `shadow_fang` — `LpcAppearance.native_slot_layers` já
    escolhe essa camada quando o item do slot `shield` é uma faca.
  - `tools/check_weapons_v11.gd` cobre dados, ordem, simulação de DPS (0
    alertas), regras, save, UI, loja e kit.
  - Até a arte do A entrar, `check_paperdoll` (sem `pl`) e o trecho de
    ícones do `check_journey_v5` acusam os 25 itens novos.
- **Agente A** — arte (em paralelo).
