# Roadmap v12: mais slots, muitos itens e catálogo

Rodada iniciada em 2026-12-23. O modelo é o mesmo das anteriores:
- agentes por papel, cada um em sua worktree;
- merge local feito pelo coordenador, sem push;
- o save real nunca é tocado.

## Pedido do usuário

1. As habilidades de flecha só aparecem se o personagem tiver um arco
   equipado.
2. Mais slots de equipamento: **calças, botas, luvas (braço), ombros e
   cinto**. Pode usar créditos do PixelLab, com moderação.
3. **Muitos itens de todos os tipos**, porque variedade é importante para o
   jogo. Alguns podem vir do PixelLab, mas o principal são variações dos
   atuais, só trocando cores, para economizar gerações.
4. No fim, uma tabela com todos os itens do jogo (atributos, raridade, onde
   encontrar etc.) e outra aba com todas as habilidades, num **HTML
   navegável**.

## Fases

- **Fase 1, em paralelo**:
  - agente **R**, regras e UI;
  - agente **V**, arte dos itens base dos slots novos.
- **Fase 2**: agente **I**, variedade de itens, em cima da fase 1.
- **Fase 3**: o coordenador gera o catálogo HTML a partir dos dados
  (`tools/build_catalog.py` → `docs/catalogo.html`).

## Decisões do coordenador

### Slots novos

Ficam em `Equipment.SLOTS`, com o rótulo da UI entre parênteses:

- `legs` (Calças)
- `boots` (Botas)
- `gloves` (Luvas)
- `shoulders` (Ombros)
- `belt` (Cinto)

Regras:
- Atributos: principalmente `defense`; alguns trazem bônus (`move_speed_pct`
  nas botas, `crit_chance` nas luvas, `max_hp` ou `max_stamina` no cinto,
  `magic_power` nos itens de tecido mágico).
- A skill que escala esses itens é `defense`, como na armadura.
- Save antigo carrega com os slots novos vazios.
- No boneco, as roupas iniciais (`plb_pants`, `plb_boots`) continuam como
  `defaults` quando o slot estiver vazio.

### Arco

As magias com `"requires_weapon": ["bow"]` só aparecem com arco equipado. Isso vale para:
- todas as de flecha (`arrow_*`, `archer_*` que disparam flechas);
- o ataque básico Flecha Simples.

Na barra, no seletor de ataque padrão e em "fora da barra", elas somem sem
arco. A barra **lembra o slot**: ao reequipar um arco, a magia volta para o
mesmo lugar. Sem arco, o ataque padrão que exige arco cai no Golpe.

O agente R confere a lista exata de magias.

### Itens base dos slots novos

Ids fixos. O R cria os atributos no `items.json` e o V faz a arte.

| Id | Nome | Slot | Tier |
|---|---|---|---|
| `cloth_pants` | Calças de Pano | legs | 1 |
| `leather_pants` | Calças de Couro | legs | 2 |
| `plate_greaves` | Grevas de Placas | legs | 3 |
| `leather_boots` | Botas de Couro | boots | 1 |
| `iron_boots` | Botas de Ferro | boots | 2 |
| `swift_boots` | Botas Ligeiras | boots | 3 |
| `leather_gloves` | Luvas de Couro | gloves | 1 |
| `iron_gauntlets` | Manoplas de Ferro | gloves | 2 |
| `silk_gloves` | Luvas de Seda Arcana | gloves | 3 |
| `leather_pauldrons` | Ombreiras de Couro | shoulders | 1 |
| `iron_pauldrons` | Ombreiras de Ferro | shoulders | 2 |
| `arcane_mantle` | Manto Arcano dos Ombros | shoulders | 3 |
| `rope_belt` | Cinto de Corda | belt | 1 |
| `leather_belt` | Cinto de Couro | belt | 2 |
| `warlord_belt` | Cinturão do Senhor da Guerra | belt | 3 |

## Agente R: regras e UI

Dono de:
- `scripts/inventory/equipment.gd`;
- `scripts/combat/spell_caster.gd`;
- `scripts/globals/perk_system.gd`;
- `scripts/globals/save_system.gd`;
- `scripts/globals/item_db.gd`;
- `scenes/ui/inventory_panel.gd` e `item_*.gd`: o boneco com 9 slots, que
  continua legível em 1280×720 e 1920×1080;
- `scenes/ui/attack_picker.gd`, `scenes/ui/spell_bar.gd` e
  `scenes/ui/perk_tree.gd`, só no filtro do arco;
- `data/spells/*.json` e `data/spells.json`, só o campo `requires_weapon`;
- `data/items.json`, só os 15 itens base acima;
- `data/shops.json`, `data/chests.json` e `data/loot_tiers.json`, com os 15
  itens base;
- `tools/check_v12_slots.gd`;
- docs da parte R.

## Agente V: arte dos slots novos

Teto de **60 gerações**. O que fizer:
- **Calças e botas**: recolorir e retocar por código as camadas `plb_pants`
  e `plb_boots` que já existem. Cerca de 0 gerações.
- **Luvas, ombreiras e cintos**: podem ser desenhados por código sobre o
  corpo base (as mãos e ombros medidos estão em `tools/pixellab_hands.json`)
  ou gerados no PixelLab (equipamento no personagem base
  `5c623572-6924-4f41-8df4-4c3e10168332`).
  - Primeiro confira o custo com `search_help`, que é grátis.
  - Prefira 1 peça base por slot e faça as variações de tier por cor.
- **Ícones** dos 15 itens: um lote do PixelLab (cerca de 10 gerações) ou por
  código.

Dono de:
- `tools/` (scripts de arte novos);
- `assets/chars/plb_*` novos;
- `assets/sprites/items/*` novos;
- `data/appearance.json`, com os itens e a ordem (z) das camadas novas: cinto
  sobre a armadura, ombreiras sobre a armadura, luvas sobre as mangas;
- `assets/CREDITS.md`.

O V deve deixar um **gerador de variações por cor**
(`tools/build_item_variants.py`, com paleta ou rampa por variação) que sirva
para ícone e camada de qualquer item. A fase 2 usa esse gerador.

## Agente I: variedade (fase 2)

Meta: **muitos itens novos**, em todos os slots e tipos de arma.
- Como fazer:
  - principalmente por cor, com o gerador do V;
  - nomes e atributos coerentes com o tier e o bioma, por exemplo
    "Botas de Couro de Cervo", "Grevas Glaciais", "Adaga de Obsidiana";
  - alguns itens com bônus diferentes, para ter escolhas de build.
- Distribuição: entram em lojas, baús e loot de região por tier e bioma.
- Pode gastar até 20 gerações em itens que precisem de forma nova.

## Status

- **Agente R (regras e UI)** — feito na branch dele (ver `docs/devlog.md`,
  "Rodada v12 — parte R"): `requires_weapon` em 8 magias de flecha,
  5 slots novos, os 15 itens base com lojas/baús/loot, boneco com 9 slots,
  comparação com passivos e `tools/check_v12_slots.gd`. Para o boneco
  desenhar os itens novos o V precisa: `pl` de cada item no
  `appearance.json`, `slot_defaults` `legs: ["plb_pants"]` e
  `boots: ["plb_boots"]` (pode tirar os dois das `layers` da classe) e z
  das sheets novas: calças 10, botas 11, cinto 15, luvas 16, ombreiras 17.

- **Agente I (variedade)** — feito na branch dele (ver `docs/devlog.md`,
  "Rodada v12 — parte I"): 224 itens novos com `rarity` e `biome` em todos
  os slots e tipos de arma, 5 biomas, tiers 1–5 (`tools/build_items_v12.py`);
  177 por cor + 47 ícones de forma nova (1 lote PixelLab, 10 gerações);
  lojas/baús/loot por bioma (`roll_tier_loot` filtra por bioma);
  `tools/check_v12_items.gd`. Para o catálogo (fase 3): raridade =
  `ItemDB.tier(id)`, bioma = campo `biome`, origem = lojas, baús e
  `loot_tiers.json` (entradas com `biome`).

(resto preenchido na integração)

### Fase 3 — catálogo (coordenador)

`python tools/build_catalog.py` gera `docs/catalogo.html` (template em
`tools/catalog_template.html`): abas Itens e Habilidades, busca, filtros
(categoria, origem, bioma, raridade; origem e skill nas habilidades),
colunas ordenáveis e detalhes por linha. 351 itens e 85 habilidades na
integração; publicado como página privada no claude.ai. Rodar de novo
sempre que os dados mudarem.
