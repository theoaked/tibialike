# TibiaLikeRPG

RPG single-player 2D top-down inspirado em Tibia, feito em **Godot 4.6** (GDScript).

Você escolhe uma classe (Cavaleiro, Mago ou Paladino), caça mobs ao redor da
cidade, junta loot, compra equipamento e magias nos NPCs e faz uma cadeia de
quests. Todo o conteúdo (itens, mobs, magias, quests, diálogos, lojas,
classes) fica em arquivos JSON em `data/` — dá pra adicionar coisa nova sem
mexer em código (ver [`docs/adding_content.md`](docs/adding_content.md)).

## Pré-requisitos

1. Baixe o **Godot 4.6 Standard** — https://godotengine.org/download/windows/
2. Extraia o `.zip`. Não precisa instalar — é um executável só
   (ex.: `Godot_v4.6.2-stable_win64.exe`). O `..._console.exe` que vem junto
   é o mesmo programa, mas mostra mensagens num terminal (útil para as
   validações headless, ver `docs/adding_content.md`).

> Use a versão **Standard**, não a `.NET`/`Mono` (não usamos C#).

## Como abrir o projeto

1. Abra o `Godot_v4.6.2-stable_win64.exe`.
2. No Project Manager, clique em **Import**.
3. Selecione o arquivo `project.godot` desta pasta.
4. Clique em **Import & Edit**.
5. Na primeira abertura o Godot importa todos os PNGs (barra de progresso
   no topo). Isso cria a pasta `.godot/`, que é cache local e **não vai pro
   git** (está no `.gitignore`).

## Como rodar o jogo

- Dentro do editor, pressione **F5** (ou o botão ▶ no canto superior direito).
- A cena principal já está configurada em `project.godot` (`scenes/main.tscn`).
- **Partida nova**: se não houver save, aparece a tela de **seleção de classe**.
  Clique em "Escolher" num dos cards.
- **Continuar**: se houver save, ele é carregado automaticamente.
- Para **recomeçar do zero** (e ver a tela de classe de novo), apague o save
  (caminho na seção [Save / Load](#save--load)).

## Controles

| Tecla | Ação |
|---|---|
| `W A S D` ou setas | Mover |
| `Mouse esquerdo` (segurar) | Ataque corpo a corpo na direção do mouse (gasta stamina) |
| `1` `2` `3` `4` `5` | Lançar a magia do slot correspondente da barra inferior |
| `E` | Falar com o NPC mais próximo (até ~56 px). Também fecha a loja |
| `I` | Abrir/fechar inventário + equipamento |
| `Esc` | Fechar a loja |
| `F5` | Quick save |
| `F9` | Quick load |

O cursor do sistema é trocado por uma **mira** (crosshair): projéteis e
golpes saem na direção dela.

## Classes

Escolhidas na tela inicial. Os números vêm de `data/classes.json`.

| | Cavaleiro (`knight`) | Mago (`mage`) | Paladino (`paladin`) |
|---|---|---|---|
| HP / Mana / Stamina iniciais | 140 / 30 / 120 | 70 / 140 / 60 | 110 / 80 / 90 |
| Regeneração (mana / stamina por s) | 0,5 / 16 | 4 / 8 | 2 / 12 |
| Ganho por level (HP / Mana / Stamina) | +15 / +5 / +10 | +5 / +20 / +3 | +10 / +10 / +6 |
| Dano corpo a corpo base | 16 (custa 12 stamina) | 6 (custa 18 stamina) | 12 (custa 14 stamina) |
| Magias iniciais | Cura | Magic Bolt, Cura | Cura, Disparo |
| Magias por level | Redemoinho (lv 3) | Seta de Fogo (lv 3), Lança de Gelo (lv 5), Grande Cura (lv 8) | Flecha Sagrada (lv 4), Grande Cura (lv 8) |
| Equipamento inicial | Espada Enferrujada, Armadura de Couro, Escudo de Madeira | Cajado de Carvalho, Gorro de Couro | Arco Curto, Armadura de Couro |
| Itens iniciais | 3 Poção de Cura Pequena, 1 Poção de Vigor | 1 Poção de Cura Pequena, 3 Poção de Mana Pequena | 2 Poção de Cura Pequena, 1 Poção de Mana Pequena |

- **Cavaleiro**: tanque de corpo a corpo. Único que usa Machado de Batalha e
  Armadura de Placas.
- **Mago**: frágil, muita mana. Cajados, mantos e chapéus dão **poder mágico**,
  que aumenta o dano e a cura das magias.
- **Paladino**: híbrido. Arcos dão ataque **à distância** (somam no Disparo e
  na Flecha Sagrada, não no golpe corpo a corpo).

XP para o próximo level = `level × 100`. Ao subir de level, HP/mana/stamina
máximos crescem e as barras **enchem**.

## HUD

- **Canto superior esquerdo**: HP, Mana, Stamina, Level/XP e Ouro.
- **Canto superior direito**: tracker de quests — lista **todas** as quests
  em andamento com o progresso de cada uma.
- **Topo central**: avisos curtos ("toasts") — nova quest, nova magia, level
  up, "Sua classe não pode usar…", "Jogo salvo!" etc.
- **Parte inferior**: barra de magias com 5 slots (tecla, ícone, nome, custo
  e barrinha de cooldown). Slot vazio aparece como "—".

## Combate

- **Corpo a corpo**: segure o botão esquerdo. Cada golpe (a cada 0,6 s) gasta
  stamina e acerta todos os inimigos num raio de ~38 px em volta do player.
  Um arco branco mostra o golpe, mesmo quando erra.
- **Dano do golpe** = (dano base da classe + ataque corpo a corpo do
  equipamento) × (1 + skill melee × 2%).
- **Defesa**: cada 2 pontos de defesa reduzem 1 de dano recebido; o dano
  mínimo é sempre 1. A defesa do player é a soma do equipamento; alguns mobs
  (Orc, Necromante) também têm defesa.
- **Skill-up por uso**: cada 10 golpes que acertam, 10 magias da trilha
  `magic` ou 10 da trilha `ranged` sobem 1 nível naquela trilha (+2% de dano
  por nível). Ainda não há UI que mostre os skills (são salvos no save).
- **Mobs à distância** (Goblin Arqueiro, Necromante) param longe e atiram
  projéteis. Os projéteis somem ao bater em paredes/árvores/água funda.
- **Morte**: o player volta ao ponto inicial com HP cheio (sem perda de
  itens/XP por enquanto).

## Magias

Todas em `data/spells.json`. Dano/cura mostrados são os valores base.

| Magia | Tipo | Custo | Efeito | Cooldown | Quem aprende |
|---|---|---|---|---|---|
| Magic Bolt (`magic_bolt`) | projétil | 15 mana | 18 de dano | 0,6 s | Mago (inicial) |
| Disparo (`arrow_shot`) | projétil | 12 stamina | 14 de dano | 0,5 s | Paladino (inicial) |
| Cura (`heal_self`) | cura própria | 18 mana | +30 HP | 1,2 s | todas (inicial) |
| Seta de Fogo (`fire_bolt`) | projétil | 25 mana | 32 de dano | 1,0 s | Mago |
| Lança de Gelo (`ice_lance`) | projétil | 22 mana | 22 de dano + deixa o alvo 50% mais lento por 2,5 s | 1,2 s | Mago |
| Redemoinho (`whirlwind`) | área | 35 stamina | 22 de dano em todos num raio de 72 px | 2,5 s | Cavaleiro |
| Flecha Sagrada (`holy_arrow`) | projétil | 20 mana | 24 de dano, **×2** contra Esqueleto e Necromante | 0,9 s | Paladino |
| Grande Cura (`great_heal`) | cura própria | 45 mana | +80 HP | 2,5 s | Mago, Paladino |

**Bônus do equipamento**: magias da trilha `magic` (Magic Bolt, Seta de Fogo,
Lança de Gelo, Cura, Grande Cura) somam o **poder mágico** do equipamento no
dano/cura. Magias `ranged` (Disparo, Flecha Sagrada) somam o ataque **à
distância** (arcos); Redemoinho (`melee`) soma o ataque corpo a corpo.

### Como aprender magias

1. **Subindo de level** — a magia da tabela da sua classe entra sozinha
   na barra.
2. **Pergaminhos** — compre no **Mestre Arcano** (ou consiga como loot),
   abra o inventário (`I`) e clique no pergaminho. A magia vai para o
   **primeiro slot vazio** da barra (teclas 1–5) e o pergaminho é consumido.
   Se sua classe não puder aprender, se você já conhecer a magia ou se a
   barra estiver cheia, aparece um aviso e o pergaminho **não** é gasto.

> Ainda não existe UI para reorganizar/trocar magias de slot.

## Equipamento

Abra o inventário (`I`): a linha de cima mostra os 4 slots — **Arma, Armadura,
Elmo, Escudo** — e um resumo "Ataque · Distância · Defesa · Poder mágico".

- **Equipar**: clique no item na mochila. O item que estava no slot volta para
  a mochila.
- **Desequipar**: clique no slot de equipamento (precisa de espaço na mochila).
- Passe o mouse sobre um item para ver descrição e bônus.
- Itens de outra classe podem ser comprados/vendidos, mas não equipados (na
  loja aparecem em cinza com "(outra classe)").

| Item | Slot | Bônus | Classes | Onde conseguir |
|---|---|---|---|---|
| Espada Enferrujada | Arma | Ataque 3 | Cav., Pal. | Ferreiro (40 g); inicial do Cavaleiro |
| Espada de Ferro | Arma | Ataque 7 | Cav., Pal. | Ferreiro (300 g) |
| Machado de Batalha | Arma | Ataque 12 | Cav. | Ferreiro (800 g); Orc (2%) |
| Cajado de Carvalho | Arma | Ataque 1, Poder mágico 4 | Mago | Mestre Arcano (60 g); inicial do Mago |
| Cajado Arcano | Arma | Ataque 2, Poder mágico 10 | Mago | Mestre Arcano (900 g); Necromante (10%) |
| Arco Curto | Arma | Ataque 4 (distância) | Pal. | Ferreiro (80 g); Goblin Arqueiro (5%); inicial do Paladino |
| Arco Élfico | Arma | Ataque 9 (distância), Poder mágico 2 | Pal. | Ferreiro (900 g) |
| Armadura de Couro | Armadura | Defesa 3 | todas | Vendedor/Ferreiro (80 g) |
| Cota de Malha | Armadura | Defesa 6 | Cav., Pal. | Ferreiro (400 g) |
| Armadura de Placas | Armadura | Defesa 10 | Cav. | Ferreiro (1200 g) |
| Manto de Mago | Armadura | Defesa 2, Poder mágico 4 | Mago | Mestre Arcano (400 g) |
| Gorro de Couro | Elmo | Defesa 1 | todas | Vendedor (30 g); Goblin (5%) |
| Elmo de Ferro | Elmo | Defesa 3 | Cav., Pal. | Ferreiro (250 g); Orc (5%) |
| Chapéu de Mago | Elmo | Defesa 1, Poder mágico 3 | Mago | Mestre Arcano (300 g) |
| Escudo de Madeira | Escudo | Defesa 2 | Cav., Pal. | Ferreiro (50 g) |
| Escudo de Ferro | Escudo | Defesa 5 | Cav., Pal. | Ferreiro (380 g); Esqueleto (4%) |

## Inventário, poções e loot

- 20 slots; itens empilháveis vão até 99 por slot. O ouro fica numa carteira
  separada (não ocupa slot).
- Ande por cima de um item no chão para pegá-lo. Se a mochila estiver cheia,
  ele fica no chão.
- Clique numa poção para usar:

| Poção | Efeito | Onde comprar |
|---|---|---|
| Poção de Cura Pequena | +25 HP | Vendedor / Curandeira (20 g) |
| Poção de Mana Pequena | +20 mana | Vendedor / Curandeira (20 g) |
| Poção de Cura | +60 HP | Curandeira (50 g) |
| Poção de Mana | +50 mana | Curandeira (50 g) |
| Poção de Vigor | +60 stamina | Curandeira (35 g) |

- **Venda**: qualquer loja compra seus itens por **50% do valor** (`value`
  em `items.json`). Itens de quest e ouro não podem ser vendidos.

## NPCs

Todos ficam dentro da cidade. Chegue perto e aperte `E`. O jogo pausa
enquanto o diálogo ou a loja estão abertos.

| NPC | O que faz |
|---|---|
| **Vendedor** | Loja Geral: Poção de Cura Pequena (20 g), Poção de Mana Pequena (20 g), Gorro de Couro (30 g), Armadura de Couro (80 g) |
| **Aldeã** | Quest "O problema dos ratos" |
| **Ferreiro** | Forja do Ferreiro: armas, armaduras, elmos e escudos (ver tabela de equipamento). Destino da carta da quest "Carta urgente" |
| **Curandeira** | Ervas e Poções (todas as poções). Quests "Remédio de ervas" e "O amuleto roubado" |
| **Guarda** | Quests "Carta urgente" e "Caçada de lobos" |
| **Mestre Arcano** | Torre Arcana: pergaminhos (Seta de Fogo 300 g, Lança de Gelo 400 g, Redemoinho 350 g, Flecha Sagrada 350 g, Grande Cura 500 g) e itens de mago (Cajado de Carvalho, Cajado Arcano, Manto, Chapéu). Explica como os pergaminhos funcionam |

## Quests

As quests ficam em `data/quests.json`. Várias podem estar ativas ao mesmo
tempo; o tracker (canto superior direito) mostra todas. Ao aceitar ou entregar,
aparece um aviso no topo.

Ordem/cadeia (a seta indica pré-requisito):

```
O problema dos ratos (Aldeã) ──► Carta urgente (Guarda) ──► Caçada de lobos (Guarda) ──┐
                                                                                         ├─► O amuleto roubado (Curandeira)
Remédio de ervas (Curandeira, livre desde o início) ─────────────────────────────────────┘
```

| Quest | Quem dá | Requisito | Como completar | Recompensa |
|---|---|---|---|---|
| O problema dos ratos | Aldeã | — | Matar 3 Ratos e voltar à Aldeã | 50 ouro, 100 XP |
| Remédio de ervas | Curandeira | — | Ter 5 Ervas Curativas na mochila e voltar. Há 3 ervas no chão da cidade e os Slimes deixam cair (50%) | 60 ouro, 150 XP, 2 Poção de Cura |
| Carta urgente | Guarda | O problema dos ratos | Ao aceitar você recebe a Carta Lacrada. Fale com o Ferreiro ("Trago uma carta do Guarda.") e volte ao Guarda | 80 ouro, 120 XP |
| Caçada de lobos | Guarda | Carta urgente | Matar 4 Lobos e voltar ao Guarda | 150 ouro, 300 XP, 3 Poção de Vigor |
| O amuleto roubado | Curandeira | Remédio de ervas **e** Caçada de lobos | Matar o Troll (leste da cidade) — o Amuleto Perdido só cai enquanto esta quest está ativa — e voltar | 300 ouro, 600 XP, 3 Poção de Cura, 3 Poção de Mana |

Dicas:
- Quests de **coleta** contam o que está **na mochila agora**. Se você vender
  ou usar os itens, o progresso volta. Ao entregar, os itens são removidos.
- Se o NPC ainda não confia em você (requisito faltando), ele diz o que fazer
  antes.

## Mobs

Definidos em `data/mobs.json`; os spawners ficam em
`scenes/world/world_town.tscn` e recriam o mob alguns segundos depois que ele
morre.

| Mob | HP | Dano | XP | Observação | Loot |
|---|---|---|---|---|---|
| Rato | 30 | 4 | 25 | 2 spawners perto do centro | Cauda de Rato, 5 ouro |
| Morcego | 22 | 3 | 18 | rápido; oeste | Asa de Morcego (60%), 3 ouro |
| Slime | 45 | 5 | 30 | lento | Gel de Slime (70%), Erva Curativa (50%), 4 ouro |
| Aranha | 40 | 5 | 35 | 2 spawners | Seda de Aranha, 6 ouro |
| Goblin | 60 | 7 | 50 | sudeste | Orelha de Goblin, 10 ouro, Gorro de Couro (5%) |
| Goblin Arqueiro | 45 | 6 | 60 | **atira à distância**; noroeste | Orelha de Goblin, 12 ouro, Arco Curto (5%) |
| Lobo | 80 | 9 | 70 | 2 spawners ao norte | Pele de Lobo, 12 ouro |
| Esqueleto | 110 | 8 | 90 | sudoeste; morto-vivo (Flecha Sagrada ×2) | Osso, 15 ouro, Escudo de Ferro (4%) |
| Orc | 160 | 13 | 150 | defesa 4; leste | Presa de Orc, 30 ouro, Elmo de Ferro (5%), Machado de Batalha (2%) |
| Troll | 250 | 18 | 220 | leste; renasce a cada 90 s | Couro de Troll, 50 ouro, Amuleto Perdido (só durante a quest) |
| Necromante | 400 | 16 | 600 | chefe, **atira à distância**, defesa 3 — **ainda não aparece no mapa** (fica para a dungeon) | 2 Essência Sombria, 120 ouro, Cajado Arcano (10%), Pergaminho Grande Cura (25%) |

## Save / Load

- `F5` salva, `F9` carrega. Ao abrir o jogo, se houver save, ele é carregado
  automaticamente.
- Arquivo: `user://save_slot_1.json` — no Windows,
  `%APPDATA%\Godot\app_userdata\TibiaLikeRPG\save_slot_1.json`. É JSON
  legível.
- O save guarda: classe, posição, HP/mana/stamina, XP/level, skills,
  inventário + ouro, **equipamento**, **magias da barra**, estado de todas as
  quests e flags.
- **Não** guarda: mobs vivos (renascem), cooldowns, e itens que estavam no
  chão (as ervas do chão voltam ao reabrir o jogo).
- Para recomeçar do zero, apague o `save_slot_1.json`.

## Visual e créditos

- Sprites de mobs, classes, NPCs, ícones de itens/magias e tiles da cidade vêm
  do pack **Dungeon Crawl Stone Soup (CC0, domínio público)** + alguns
  desenhos procedurais. **Nenhum asset do Tibia** é usado.
- Lista completa de origem de cada arquivo e como regenerar:
  [`assets/CREDITS.md`](assets/CREDITS.md).
- Se faltar o PNG de algo (ex.: mob novo), o jogo usa um retângulo colorido
  no lugar — nada quebra.
- O mapa da cidade é um **TileMap** (`scenes/world/town_tiles.tscn`):
  muralha, praça com fonte, 4 casas, lago, estradas e floresta.

## Estrutura do projeto

```
scenes/          Cenas .tscn (+ scripts de cena: player.gd, main.gd, UI)
  player/        Player (Stats, Inventory, Equipment, SpellCaster como filhos)
  enemies/       enemy.tscn genérico (vira qualquer mob via mob_id)
  npcs/          npc.tscn genérico
  combat/        projectile.tscn
  world/         world_town.tscn (mapa), town_tiles.tscn (TileMap), spawner, item no chão
  ui/            HUD, barra de magias, inventário, diálogo, loja, seleção de classe
scripts/
  globals/       Autoloads (GameState, EventBus, *DB, QuestLog, SaveSystem) + SpriteLookup
  combat/        Stats, SpellCaster, Projectile, AreaFX, MeleeFX
  inventory/     Inventory, Equipment, ItemPickup
  enemies/       Enemy (IA)
  npcs/          NPC
  world/         EnemySpawner
  visual/        Scripts só de arte (sprite de mob/NPC/player)
data/            JSON de conteúdo (items, mobs, spells, quests, dialogues, shops, classes)
assets/          sprites/, tiles/ e CREDITS.md
tools/           Scripts de geração/validação (assets, TileMap, colisões)
docs/            Documentação
```

Documentação:
- [`docs/architecture.md`](docs/architecture.md) — como o código está organizado e por quê.
- [`docs/adding_content.md`](docs/adding_content.md) — receitas passo a passo
  (itens, mobs, magias, quests, NPCs, sprites, mapa, validações).
- [`docs/devlog.md`](docs/devlog.md) — histórico do desenvolvimento e decisões.
- [`docs/roadmap_v2.md`](docs/roadmap_v2.md) — contrato de IDs da rodada v2.

## Roadmap

1. ✅ Setup do projeto Godot, estrutura, README
2. ✅ Player movendo num mapa simples
3. ✅ HUD (HP/Mana/Stamina/XP)
4. ✅ Combate melee + mobs
5. ✅ Inventário + itens + loot
6. ✅ NPC vendedor + diálogo + loja
7. ✅ Sistema de quests + 1 quest
8. ✅ Magias, ranged, skill-up + respawn de mobs
9. ✅ Save/load JSON completo
10. Mais conteúdo
    - ✅ 10a — Classes (Cavaleiro, Mago, Paladino) + tela de seleção
    - ✅ 10b — Mobs data-driven (aranha, lobo, esqueleto, troll)
    - ✅ 10c — Rodada v2: equipamento, magias novas, pergaminhos, mobs à
      distância, 4 NPCs, cadeia de 5 quests, arte CC0 e TileMap da cidade
    - ⬜ 10d — Dungeon (tiles de dungeon já prontos no atlas)

## Solução de problemas

- **"Cannot open project"**: confirme que está abrindo o `project.godot`, não a pasta inteira.
- **Tela preta ao rodar**: verifique em *Project → Project Settings →
  Application → Run → Main Scene* se aponta para `res://scenes/main.tscn`.
- **Erro de autoload**: confirme em *Project Settings → Autoload* que
  `GameState`, `EventBus`, `ItemDB`, `MobDB`, `DialogueDB`, `ShopDB`,
  `QuestDB`, `QuestLog`, `SpellDB`, `PlayerClassDB` e `SaveSystem` estão
  registrados.
- **Sprites aparecem como retângulos coloridos**: o Godot ainda não importou
  os PNGs. Abra o projeto no editor e espere a importação terminar (ou rode o
  import headless — ver `docs/adding_content.md`).
- **Erros estranhos depois de um `git pull`**: feche o Godot, apague a pasta
  `.godot/` (é só cache) e abra de novo.
- **Save antigo com comportamento estranho**: apague o `save_slot_1.json` e
  comece uma partida nova.
