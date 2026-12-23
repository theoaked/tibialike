# TibiaLikeRPG

RPG single-player 2D top-down inspirado em Tibia, feito em **Godot 4.6** (GDScript).

Você escolhe uma vocação (Cavaleiro, Mago ou Paladino), caça mobs nas
clareiras da floresta em volta da cidade, saqueia os corpos, compra
equipamento nos NPCs, evolui pela **árvore de talentos** e desce em **duas
dungeons** com chefes (Cripta e Caverna). Todo o conteúdo (itens, mobs,
magias, talentos, quests, diálogos, lojas, classes, baús, aparência) fica em
arquivos JSON em `data/` — dá pra adicionar coisa nova sem mexer em código
(ver [`docs/adding_content.md`](docs/adding_content.md)).

Como no Tibia, tudo anda **tile a tile** numa grade de 32 px (player e
mobs), uma criatura por tile. Os menus têm **tema medieval** (pergaminho e
madeira), os itens mostram **descrição e comparação** com o que você tem
equipado, e as magias têm **efeitos visuais** próprios, números de dano
flutuantes e tremor de tela.

Desde a rodada v5 a **arte de personagens e ícones é própria**, gerada no
[PixelLab](https://pixellab.ai) num estilo **medieval sombrio** retrô
(32 px, 1:1, sem distorcer os pixels): o player é um **paper doll** (um
corpo base + uma camada por peça — cada arma, armadura, elmo e escudo
aparece no boneco), e os 6 NPCs, os 12 mobs e os 2 chefes têm sheets
próprias. Na rodada v6 os **tiles do mapa** também passaram a ser PixelLab,
e a tela de seleção ganhou um **criador de personagem** (cor de pele, de
cabelo e da roupa inicial). Créditos em [`assets/CREDITS.md`](assets/CREDITS.md).

Na rodada v7 (parte 1) o mundo ganhou **regiões com faixa de level**: cada
mob nasce com um level sorteado na faixa da área (e fica mais forte ou mais
fraco por uma fórmula única), cada área tem um **tier de loot** e entrar
numa área muito acima do seu level mostra um **aviso vermelho**. Vieram
também **15 itens lendários únicos** (um de cada por save), com dano
elemental, queimadura, lentidão, corrente, roubo de vida e passivos — ver
[Regiões e level dos mobs](#regiões-e-level-dos-mobs-v7) e [Itens
lendários](#itens-lendários-v7).

Na **parte 2 da v7** o mapa virou um **mundo grande e contínuo** (600 ×
450 tiles, ~2 min para atravessar a pé), gerado por script: **5 biomas**
(Floresta, Planícies, Deserto, Neve e a cratera do Cataclismo, nv 1 a
100), 4 cidades + 1 porto + 1 cidade em ruínas, 17 vilarejos, 6
acampamentos tribais, estradas, rio, lagos, costa e ~500 pontos de mobs.
A cidade de antes virou o **Bastião do Carvalho**, cidade da Floresta, no
mesmo lugar. Vieram também o **mapa-múndi** (tecla `M`) com névoa das
áreas não visitadas e arte nova de tiles para os biomas — ver [O
mapa](#o-mapa) e [Testar a v7 parte 2](#testar-a-v7-parte-2-mundo-grande).

Na **parte 3 da v7** cada bioma ganhou **mobs próprios**: **12 mobs
novos** com arte PixelLab (tribos Presa-Rubra, Árvore Apodrecida,
Bandoleiro, Javali, Saqueador das Dunas, Múmia, Escorpião Gigante, Yeti,
Espectro Gélido, Golem de Magma e Horror do Vazio) e **16 variantes**
recoloridas por código (Lobo da Neve, Chacal, Cão Infernal, Esqueleto
Gélido, Troll de Cinzas, Slime de Lava…), cada um com material de loot
próprio — ver [Mobs por bioma](#mobs-por-bioma-v7-parte-3) e [Testar a v7
parte 3](#testar-a-v7-parte-3-mobs-por-bioma).

Na **rodada v8** (controles e interface) o HUD virou **estilo Diablo**
(orbes de vida e mana nos cantos, XP numa linha fina), o level-up deixou
de abrir janela (só a faixa "Nível N" e um selo com os pontos), o **ataque
padrão** (clique / `RT`) passou a ser escolhível como qualquer magia, dá
para **travar a mira** num inimigo (`Tab` / `L3`) e inventário, talentos,
skills, mapa e missões viraram **um menu só, com abas** — ver
[HUD](#hud), [Menu de personagem](#menu-de-personagem-abas), [Ataque
padrão](#ataque-padrão) e [Travar mira](#travar-mira).

Funciona com **teclado + mouse** ou **controle (gamepad)**.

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
- **Partida nova**: se não houver save, aparece a tela de **seleção de classe**
  com o painel **Aparência** à esquerda (ver [Criador de
  personagem](#criador-de-personagem)). Escolha as cores e clique em
  "Escolher" num dos cards (no controle: d-pad + A).
- **Continuar**: se houver save, ele é carregado automaticamente — inclusive
  no mapa onde você salvou (mundo, Cripta ou Caverna). Save de antes da
  v7 parte 2 (mapa antigo "cidade") é **convertido sozinho** para o mundo
  novo, na mesma posição — ver [Save / Load](#save--load).
- Para **recomeçar do zero** (e ver a tela de classe de novo), apague o save
  (caminho na seção [Save / Load](#save--load)) — ou, sem apagar nada, use
  um [save alternativo](#testar-sem-mexer-no-seu-save).

**O que você vê ao apertar F5** (partida nova):
1. A tela de seleção: o painel **Aparência** (quadradinhos de cor e uma
   prévia animada do boneco) e os 3 cards (Cavaleiro, Mago, Paladino), cada
   um com o retrato do próprio boneco da classe.
2. Escolhida a classe, o personagem aparece na praça do **Bastião do
   Carvalho** (a cidade inicial, na Floresta). Na primeira entrada no
   mundo o jogo fica parado **~3 s** carregando o mapa grande (ver
   [Solução de problemas](#solução-de-problemas)). O boneco usa o mesmo
   corpo base nas 3 classes (de calça e botas), com o equipamento inicial —
   Cavaleiro com espada enferrujada, armadura de couro e escudo de
   madeira; Mago com cajado de carvalho e gorro de couro (sem armadura:
   túnica simples); Paladino com arco curto e armadura de couro (sem elmo:
   aparece o cabelo).
3. Os 6 NPCs da cidade (Vendedor, Aldeã, Ferreiro, Curandeira, Guarda,
   Mestre Arcano), cada um com arte própria.
4. Saindo pelos portões (nas clareiras em volta do Bastião e, mais
   longe, pelo mundo todo): ratos, aranhas, lobos, morcegos, slimes, goblins,
   orcs e trolls animados (andar, atacar, morrer) e, nas dungeons, os
   chefes maiores (~1,5 tile).
5. No inventário (`I`), na loja e na barra de magias, ícones 32×32 novos
   para todos os itens e magias. Equipar uma peça troca o visual na hora.

### Criador de personagem

Na tela de seleção (só em partida nova), o painel **Aparência** tem três
linhas de quadradinhos de cor:

| Linha | Opções | Muda |
|---|---|---|
| Pele | 6 (Pálida, Clara, Oliva, Bronzeada, Morena, Escura) | o corpo |
| Cabelo | 6 (Castanho, Preto, Loiro, Ruivo, Castanho-claro, Grisalho) | o cabelo (aparece quando não há elmo) |
| Roupa | 5 (Linho, Vermelha, Azul, Verde, Preta) | a túnica e a calça iniciais |

- A **prévia** ao lado anda e gira nas 4 direções; ela mostra a classe do
  card em foco (ou sob o mouse). Marque **"Ver equipamento inicial"** para
  ver o boneco com as peças iniciais da classe.
- **Teclado/controle**: setas, d-pad ou analógico movem o foco entre os
  quadradinhos e os cards; **Enter/Espaço/A** escolhe a cor ou a classe.
- A cor padrão de cada linha (Clara, Castanho, Linho) é a arte original.
- Itens equipados **não mudam de cor** — só o corpo, o cabelo e a
  túnica/calça. No início a armadura inicial cobre a túnica e o gorro do
  Mago cobre o cabelo, então as cores aparecem pouco até você trocar o
  equipamento.
- A aparência vai no save. Save antigo (de antes da v6) carrega com a
  aparência padrão.

### Testar sem mexer no seu save

O jogo carrega o save sozinho ao abrir, então a tela de seleção só aparece
sem save. Para testar uma partida nova **sem apagar o seu save**, rode o
jogo apontando para outra pasta de save. No PowerShell, na pasta do
projeto:

```powershell
$godot = "C:\Users\eduar\Downloads\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64.exe"
& $godot --path . -- --save-path=C:/temp/teste_v6/
```

- Tudo depois do `--` é argumento do jogo. A pasta é criada sozinha e o
  save de teste fica em `C:/temp/teste_v6/save_slot_1.json`. O terminal
  mostra `SaveSystem: usando save alternativo em …`.
- Para ver a tela de seleção de novo, apague essa pasta (ou use outra).
- Pelo editor (F5): abra o editor por um terminal com a variável
  `TIBIA_SAVE_PATH` definida — o jogo iniciado pelo editor herda a
  variável:
  ```powershell
  $env:TIBIA_SAVE_PATH = "C:/temp/teste_v6/"
  & $godot --path . -e
  ```
- Alternativa sem terminal: no editor, Projeto → Configurações do Projeto →
  ligue "Avançado" → Editor → Run → **Main Run Args** e escreva
  `-- --save-path=C:/temp/teste_v6/`. Vale para todo F5 até você apagar o
  campo (lembre de apagar para voltar a usar o save normal).
- Detalhes (prioridade argumento → variável → padrão) em
  [`docs/adding_content.md`](docs/adding_content.md#rodar-as-validações-headless).

### Modo de teste (ouro e talentos)

Para testar loja, equipamento e talentos sem farmar, existe um **modo de
teste** em `data/debug.json`:

```json
{
    "enabled": true,
    "start_gold": 100000,
    "start_perk_points": 50,
    "f10_gold": 10000,
    "f10_perk_points": 10,
    "f11_levels": 5
}
```

- Com `enabled: true`, toda **partida nova** começa com `start_gold` de
  ouro e `start_perk_points` pontos de talento.
- **F10** (durante o jogo) dá mais `f10_gold` de ouro e `f10_perk_points`
  pontos, a qualquer momento — inclusive num save que já existia. Aparece
  um aviso "Modo de teste: +… ouro, +… pontos de talento".
- **F11** (v7) sobe **`f11_levels` níveis** do player de uma vez (dá
  exatamente o XP que falta, então é igual a upar caçando: máximos sobem,
  barras enchem e cada nível dá 1 ponto de talento). Aviso: "Modo de
  teste: +5 níveis — agora você é nível N". Serve para testar áreas de
  level alto (Caverna nv 12–22) sem farmar.
- **F12** liga/desliga o **godmode**: o player não perde vida, mana nem
  vigor, e qualquer golpe dele mata o alvo na hora. Não vai para o save
  (desliga ao fechar o jogo).
- **Teleporte**: abra o mapa-múndi (**M**) e clique com o **botão direito**
  num ponto, ou aperte **T** (gamepad: **Y**) para ir ao centro da vista.
  O player vai para o chão livre mais próximo. Código em
  `scripts/globals/debug_mode.gd`.
- ⚠️ **Antes de distribuir o jogo, troque para `"enabled": false`** (ou
  apague o arquivo: sem ele o modo fica desligado). O ouro e os pontos
  dados vão para o save como se fossem ganhos jogando.

### Testar a v7 (regiões, aviso e lendários)

Use um [save alternativo](#testar-sem-mexer-no-seu-save) e o modo de teste
ligado. Roteiro rápido:

1. **Level dos mobs**: saia da cidade e passe o mouse nos mobs das
   clareiras — a placa mostra o **level real** (ex.: lobos do Bosque dos
   Lobos entre nv 2 e 4). O mesmo mob tem mais/menos vida e dano conforme
   o level.
2. **Aviso vermelho**: com um personagem nv 1, desça na Cripta e vá até a
   **Câmara do Guardião** (sala final, nv 12–14): aparece no topo
   "Região perigosa: Câmara do Guardião (Nv 12–14)". Nada bloqueia a
   passagem. A mesma região só avisa de novo depois de 60 s.
3. **F11**: aperte algumas vezes até passar do nv 10 e volte à sala: o
   aviso não aparece mais (ele só aparece se o level mínimo da região
   estiver **4 ou mais** acima do seu).
4. **Loot por tier**: mate mobs na Cripta/Caverna; o corpo traz, além do
   loot fixo do mob, ouro e às vezes poções/itens extras do tier da região.
   Matar mob acima do seu level rende mais.
5. **Lendários**: a chance é bem pequena de propósito (ex.: tier 3 = 0,2%
   por mob normal; chefe ×15) e nenhuma loja vende lendário. Para ver um
   no jogo sem farmar: em `data/loot_tiers.json`, troque
   **temporariamente** o `"legendary_chance"` do tier `"2"` para `1.0`,
   rode com save de teste e mate um mob da Cripta — o corpo traz um
   lendário de floresta. **Volte o valor depois** (`git checkout --
   data/loot_tiers.json`). As checagens `check_legendaries_v7.gd` e
   `check_v7_integration.gd` também forçam o drop. Com um lendário
   equipado: o arco do golpe, o projétil e o número de dano saem **na cor
   do elemento**; no inventário o nome e a borda do slot ficam
   **laranja**; o tooltip lista os efeitos (◆) e "Único"; no chão ele
   brilha. Como cada lendário é único por save, depois de cair os 3 da
   floresta não cai mais nenhum de floresta naquele save.

### Testar a v7 parte 2 (mundo grande)

Faça **uma cópia do seu `save_slot_1.json`** antes (o save é convertido
para a versão nova ao salvar) ou use um [save
alternativo](#testar-sem-mexer-no-seu-save). Modo de teste ligado ajuda.
Roteiro:

1. **Carregar**: o mundo novo demora **~3 s** na primeira vez (a tela fica
   parada) e ~2 s ao voltar de uma dungeon (escondido pelo escurecer da
   tela). É conhecido — ver [Solução de problemas](#solução-de-problemas).
2. **Save antigo**: com um save de antes desta parte, o jogo abre no
   Bastião do Carvalho na **mesma posição** em que você estava na cidade
   antiga. Nada se perde (itens, quests, baús, lendários).
3. **Bastião do Carvalho**: é a cidade de antes, igual (NPCs, quests,
   clareiras, Cripta a noroeste, Caverna a nordeste). A placa com o nome
   fica num poste na praça. Da estrada em anel em volta da muralha saem
   agora **4 trilhas** (norte, sul, leste e oeste) que viram as estradas
   para o resto do mundo.
4. **Mapa-múndi (`M`)**: mostra o mapa inteiro, com **névoa** onde você
   ainda não passou, o nome dos biomas, das cidades, vilarejos,
   acampamentos e entradas de dungeon **já visitados**, e você (marcador
   branco). Mova a vista com setas/WASD, zoom com `+`/`-` ou a roda do
   mouse, `Enter` ou `C` centraliza em você, arraste com o mouse. Fecha com
   `M` ou `Esc`. O jogo pausa enquanto ele está aberto. A névoa vai no
   save.
5. **Minimapa (`N`)**: a tecla mudou (era `M`). No modo grande ele também
   esconde o que está na névoa.
6. **Biomas**: siga uma estrada. Leste = **Planícies** (Altarrubra, Porto
   da Bruma na costa), sul = **Deserto** (Solmorto), norte = **Neve**
   (Fortefrio, Ruínas de Valgelo), extremo nordeste = **cratera do
   Cataclismo** (só entra pelas 2 passagens nas montanhas). Cada lugar tem
   uma **placa** com o nome. Lista completa em [O mapa](#o-mapa).
7. **Level por distância da estrada**: perto da estrada os mobs têm o
   level mínimo do bioma; longe dela ("ermos" e "profundezas") sobem.
   Acampamentos tribais são bem mais fortes. Passe o mouse nos mobs para
   ver o level na placa.
8. **Áreas altas com F11**: o Deserto começa no nv 25, a Neve no 40 e a
   cratera no 70. Para chegar lá vivo, aperte **F11** várias vezes (cada
   vez = `f11_levels`, padrão 5; para subir mais rápido troque
   temporariamente para 20 em `data/debug.json`). Com level baixo,
   entrar numa área alta mostra o **aviso vermelho**.
9. **Zonas seguras**: dentro dos muros das cidades e no centro dos
   vilarejos nenhum mob fica (a **cidade em ruínas** de Valgelo **não** é
   segura, e é nv 58–68).
10. **Entradas de dungeon "Em breve"**: 11 escadas com **grades** espalhadas
    pelos biomas. Apertar `E` mostra "Em breve: …" — elas abrem na parte 4.
    A Cripta e a Caverna funcionam como antes.
11. **Lendários de todos os biomas**: agora há regiões de Planícies,
    Deserto, Neve e Cataclismo, então os lendários desses biomas também
    podem cair (continua raro).
12. **Desempenho**: mobs só existem perto de você (~40 tiles). Longe, o
    ponto de mob "dorme"; ao voltar, os mobs reaparecem.

### Testar a v7 parte 3 (mobs por bioma)

Use um [save alternativo](#testar-sem-mexer-no-seu-save) e o [modo de
teste](#modo-de-teste-ouro-e-talentos) ligado (`"enabled": true` em
`data/debug.json`). O jeito mais rápido de ver todos os mobs novos é
**teleportar** e ligar o **godmode**:

1. **F12** liga o godmode (aviso "Godmode LIGADO: imortal e mata com 1
   golpe"). Os mobs continuam atacando, mas você não perde vida, mana nem
   vigor. Aperte de novo para desligar (para sentir a dificuldade de
   verdade). Não vai para o save.
2. **Teleporte**: abra o mapa-múndi (**M**), mova a vista até o lugar e
   clique com o **botão direito** nele (ou centralize a vista e aperte
   **T**; gamepad: **Y**). O mapa fecha e você aparece no chão livre mais
   próximo, com o aviso "Teleporte: célula (x, y)". Na névoa o mapa fica
   escuro, mas o teleporte funciona igual — use a tabela de [O
   mapa](#o-mapa) para se orientar.
3. **Roteiro** (passe o mouse nos mobs para ver nome e level na placa):
   - **Floresta funda** (longe das estradas, oeste): **Árvore Apodrecida**
     (grande, lenta). Nos **acampamentos tribais** da Floresta (Presa-Rubra,
     Toco Podre, Totem dos Uivos): **Guerreiro** e **Xamã Presa-Rubra** (o
     xamã atira bolas de fogo vermelhas de longe).
   - **Planícies** (leste do Bastião): Lobo Pardo, Goblin Pardo, **Javali
     Selvagem** perto das estradas; **Bandoleiro** nos ermos e nas
     profundezas.
   - **Deserto** (sul): Chacal e Aranha das Areias na estrada; Esqueleto
     das Areias, Orc do Deserto e **Múmia** mais longe; **Escorpião
     Gigante** só nas profundezas (raro: poucos pontos); **Saqueador das
     Dunas** nos acampamentos do Deserto.
   - **Neve** (norte): Lobo da Neve, Aranha Gélida e Slime de Gelo na
     estrada; Esqueleto Gélido e Troll do Gelo nos ermos; **Espectro
     Gélido** (lança de gelo à distância) e **Yeti** nas profundezas;
     Ruínas de Valgelo só com esqueletos e espectros.
   - **Cratera** (extremo nordeste; entre pela Passagem das Cinzas ou pela
     Garganta do Fim): Cão Infernal, Esqueleto de Cinzas, Morcego de Brasa
     e Slime de Lava; nas bordas também Troll de Cinzas e **Golem de
     Magma**; no **coração** (centro) o **Horror do Vazio** (magia sombria
     de longe).
4. **Loot**: mate um de cada (com o godmode é 1 golpe) e abra o corpo — vem
   o **material do bioma** (ex.: Pelo de Yeti, Núcleo de Magma) + ouro,
   além do loot por tier da região. O cadáver tem o tamanho do mob (1:1).
5. **Sem godmode**: com F11 suba até o meio da faixa do bioma (ex.: nv 55
   na Neve) e lute normalmente. Elites (Troll do Gelo, Yeti, Troll de
   Cinzas, Golem de Magma, Horror do Vazio) são bem mais duros e aparecem
   menos. Abaixo da faixa (ex.: nv 55 na cratera) a ideia é **não** dar
   para vencer.

## Controles

### Teclado e mouse

| Tecla | Ação |
|---|---|
| `W A S D` ou setas | Andar tile a tile (segurar = anda sem parar; duas teclas juntas = diagonal) |
| `Mouse esquerdo` (segurar) | **Ataque padrão** na direção da mira (v8: Golpe do Cavaleiro, Flecha Simples do Paladino, Faísca do Vento do Mago — trocável, ver [Ataque padrão](#ataque-padrão)) |
| `Mouse esquerdo` em cima de um corpo/NPC/baú próximo | Interage com ele (em vez de atacar) |
| `Mouse esquerdo` no 1º slot da barra (moldura dourada) | Escolher o ataque padrão |
| `1` `2` `3` `4` `5` | Lançar a magia do slot correspondente da barra inferior |
| `Tab` | **Travar mira** no inimigo mais perto da mira; de novo = próximo alvo; sem mais alvos = solta (v8) |
| `E` | Interagir com o que estiver mais perto, num dos 8 tiles em volta: NPC, corpo, baú ou escada |
| `I` | Abrir/fechar o [menu de personagem](#menu-de-personagem-abas) na aba **Inventário** (o jogo **pausa** enquanto o menu está aberto) |
| `P` | Menu na aba **Talentos** |
| `M` | Menu na aba **Mapa** (mapa-múndi — controles logo abaixo) |
| `Q` / `E` (com o menu aberto) | Aba anterior / próxima |
| `N` | Minimapa: pequeno → mapa grande → oculto → pequeno… (era `M` até a v7 parte 1) |
| `Esc` | Fechar o painel aberto (menu, loja, diálogo, loot, seletor de ataque) |
| `F5` | Quick save |
| `F9` | Quick load |
| `F10` | Só com o [modo de teste](#modo-de-teste-ouro-e-talentos) ligado: +ouro e +pontos de talento |
| `F11` | Só com o modo de teste ligado: sobe `f11_levels` níveis (padrão 5) |
| `F12` | Só com o modo de teste ligado: godmode (imortal, mata com 1 golpe) |
| Botão direito / `T` no mapa-múndi | Só com o modo de teste ligado: teleporte |

O cursor do sistema é trocado por uma **mira** (crosshair): projéteis,
golpes e magias de área "no ponto mirado" saem na direção dela. Com a mira
travada ela fica em cima do alvo, maior e alaranjada. Com o jogo pausado
(menu, loja, diálogo, saque, seletor de ataque) a mira some e o **cursor
normal do mouse volta**, para clicar nos botões.

**Dentro do menu, aba Inventário**:

| Tecla / mouse | Ação |
|---|---|
| Clique numa linha | Selecionar o item (mostra detalhes e comparação) |
| Duplo clique ou botão direito | Ação principal: usar poção, equipar, desequipar |
| `Enter` | Ação principal do item em foco |
| `Delete` (2 vezes) | Soltar o item no chão (a 1ª vez pede confirmação) |
| Botões "Ordenar" e filtros | Ordem (tipo → nome → raridade → valor) e filtro (Tudo, Equipáveis, Consumíveis, Materiais, Missão) |

**Dentro do menu, aba Mapa** (mapa-múndi):

| Tecla / mouse | Ação |
|---|---|
| Setas ou `W A S D` | Mover a vista |
| `+` / `-`, `PgUp` / `PgDn` ou roda do mouse | Zoom (a roda aproxima no ponto do cursor) |
| `Enter`, `Espaço` ou `C` | Centralizar em você |
| Arrastar com o botão esquerdo | Mover a vista |
| `M` ou `Esc` | Fechar o menu |

### Controle (gamepad)

Nomes no padrão Xbox (no PlayStation: A = ✕, B = ○, X = □, Y = △,
Back = Share/Create, Start = Options).

| Botão | Ação |
|---|---|
| Analógico esquerdo ou d-pad | Andar tile a tile (o analógico vira uma das 8 direções) |
| Analógico direito | Mirar (a crosshair segue). Solto, a mira continua na última direção por ~0,6 s e depois segue a direção do movimento |
| `RT` (gatilho direito, segurar) | **Ataque padrão** (o mesmo do clique esquerdo) |
| `X` / `Y` / `LT` / `LB` / `RB` | Magias dos slots 1 / 2 / 3 / 4 / 5 (`B` fica só para fechar/cancelar) |
| `L3` (apertar o analógico esquerdo) | **Travar mira** (v8): trava no inimigo mais perto do ponto à frente da mira; de novo = próximo; sem mais = solta |
| `A` | Interagir (NPC, corpo, baú, escada) |
| `Back` (Select/View) | Menu na aba **Inventário** |
| `Start` (Menu) | Menu na aba **Talentos** |
| `R3` (apertar o analógico direito) | Menu na aba **Mapa** |
| `LB` / `RB` (com o menu aberto) | Aba anterior / próxima |
| `Share` (botão 15 do Godot; Xbox Series: Share, PS5: microfone) | Minimapa (alterna os modos). **Mudou na v8**: era `L3`, que agora trava a mira |

Dentro dos painéis (menu, loja, diálogo, loot, seletor de ataque):
**d-pad/analógico** move o foco entre os botões (o botão em foco ganha uma
moldura dourada), **A** confirma e **B** fecha/cancela. Todos esses painéis
pausam o jogo. Na loja e no saque, depois de comprar/vender/pegar o foco
continua no mesmo item (ou passa pro vizinho, se o item acabou). Save/load
(F5/F9) só pelo teclado.

Botões próprios de cada aba do menu:

| Aba | Botões |
|---|---|
| Inventário | `A` = ação principal (usar, equipar, desequipar), `X` (2 vezes) = soltar, `Y` = trocar a ordenação |
| Talentos | `A` compra o talento em foco; botão **"Ataque: …"** abre o seletor do ataque padrão (é o caminho do controle — o slot dourado da barra só abre com o mouse); `B` no modo "escolher slot" só cancela o modo |
| Mapa | d-pad/analógico esquerdo movem a vista, **analógico direito para cima/baixo = zoom** (até a v7 era `LB`/`RB`, que agora trocam de aba), `A` ou `X` centraliza; `B` ou `R3` fecha |
| Skills / Missões | d-pad navega; só leitura |

Você pode alternar entre mouse e controle a qualquer momento: o jogo usa
como mira o último dispositivo que você mexeu.

## Movimento em grade (tiles)

O mapa é uma grade de **tiles de 32 px** (a mesma do TileMap). Player e
mobs ficam sempre **no centro de um tile** quando parados.

- **Andar**: cada toque anda 1 tile, com movimento suave entre os centros.
  Segurando a direção, os passos se encadeiam sem pausa.
- **Velocidade**: o player anda ~4,4 tiles/s (`speed` 140 px/s ÷ 32;
  talentos/buffs de velocidade somam). Cada mob tem a sua (`move_speed`).
- **Diagonal**: permitida (duas teclas, ou o analógico inclinado). Leva
  **×1,4** o tempo de um passo reto e **não corta quina**: só anda na
  diagonal se os dois tiles ao lado (horizontal e vertical) estiverem
  livres de parede. Se a diagonal estiver bloqueada, o player tenta o passo
  reto no eixo mais inclinado.
- **Uma criatura por tile**: ninguém atravessa ninguém. O tile de destino é
  reservado no começo do passo, então dois mobs nunca entram no mesmo tile.
  Bloqueado, o player só **vira** para a direção (sem andar).
- **Golpe corpo a corpo**: acerta o tile mirado (8 direções) **e os 2
  vizinhos dele** — um arco de 3 tiles na frente. Mirando à direita, acerta
  direita, direita-cima e direita-baixo.
- **Interagir** (`E`/`A`): alcança os **8 tiles em volta** (1,5 tile).
- **Mobs** perseguem pela grade desviando de paredes e de outras criaturas
  (pathfinding A*). Os de corpo a corpo atacam quando estão num dos 8 tiles
  vizinhos. Os de distância atiram com linha de visão e **recuam um tile**
  se você chegar a menos de 4 tiles.
- **Continuam livres** (não presos à grade): projéteis, a mira e o raio das
  magias de área (medido em px).
- **Escala**: os personagens cabem em ~1 tile; troll e chefes são maiores
  (até ~1,5 tile).

## Classes

Escolhidas na tela inicial. Os números vêm de `data/classes.json`.

| | Cavaleiro (`knight`) | Mago (`mage`) | Paladino (`paladin`) |
|---|---|---|---|
| HP / Mana / Stamina iniciais | 140 / 30 / 120 | 70 / 140 / 60 | 110 / 80 / 90 |
| Regeneração (mana / stamina por s) | 0,5 / 16 | 4 / 8 | 2 / 12 |
| Ganho por level (HP / Mana / Stamina) | +15 / +5 / +10 | +5 / +20 / +3 | +10 / +10 / +6 |
| Dano corpo a corpo base | 16 (custa 12 stamina) | 6 (custa 18 stamina) | 12 (custa 14 stamina) |
| Ataque padrão (v8, clique / `RT`) | Golpe | Faísca do Vento | Flecha Simples |
| Magias iniciais | Cura | Magic Bolt, Cura | Cura, Disparo |
| Ramos da árvore de talentos | Armas · Defesa · Vigor | Fogo · Gelo · Arcano | Arco · Luz · Fé |
| Equipamento inicial | Espada Enferrujada, Armadura de Couro, Escudo de Madeira | Cajado de Carvalho, Gorro de Couro | Arco Curto, Armadura de Couro |
| Itens iniciais | 3 Poção de Cura Pequena, 1 Poção de Vigor | 1 Poção de Cura Pequena, 3 Poção de Mana Pequena | 2 Poção de Cura Pequena, 1 Poção de Mana Pequena |

- **Cavaleiro**: tanque de corpo a corpo. Único que usa machados, a Lâmina
  da Cripta, o Montante e as armaduras de placas/obsidiana.
- **Mago**: frágil, muita mana. Cajados, mantos e chapéus dão **poder mágico**,
  que aumenta o dano e a cura das magias.
- **Paladino**: híbrido. Arcos dão ataque **à distância** (somam no Disparo,
  Tiro Triplo, Flecha Sagrada e Chuva de Flechas, não no golpe corpo a corpo).

XP para o próximo level = `level × 100`. Ao subir de level, HP/mana/stamina
máximos crescem, as barras **enchem** e você ganha **1 ponto de talento**.
Desde a v8 isso não abre janela: aparece a faixa **"Nível N"** no alto da
tela (some sozinha em ~3 s) e o **selo de pontos** fica pulsando acima do
orbe de vida até você gastar os pontos (ver [HUD](#hud)).

## Árvore de talentos (perks)

É **a única forma de ganhar magias novas** (não existem mais pergaminhos nem
"magia por level"). Cada classe tem sua árvore em `data/perks.json`, com 3
ramos (colunas) de 5 talentos cada.

**Como funciona**

1. Cada level acima do 1 dá **1 ponto** (no level 5 você teve 4 pontos no total).
2. Ao subir de level aparece a faixa **"Nível N"** e o **selo de pontos**
   no HUD (v8 — a antiga janela de level-up foi removida). O jogo não
   pausa; os pontos ficam guardados até você gastar.
3. A árvore é a aba **Talentos** do [menu de
   personagem](#menu-de-personagem-abas): **`P`** (teclado), **`Start`**
   (controle) ou clique no selo de pontos. A aba mostra "Talentos (N)"
   quando há pontos livres.
4. Tipos de talento:
   - **Ativo** (azul): ensina uma magia/técnica. Ela vai para o
     primeiro slot vazio da barra; se a barra (5 slots) estiver cheia, a
     árvore abre pedindo para você escolher qual slot substituir.
   - **Passivo** (verde): bônus permanente (+% de dano, crítico, defesa,
     HP/mana/stamina máximos, regeneração, velocidade, desconto no custo).
     Muitos têm vários **ranks** (ex.: 0/3) — cada rank soma o bônus de novo.
5. Para comprar, o talento precisa: ter os **requisitos** (talentos acima dele
   ligados por linhas), o **level mínimo** e pontos suficientes (alguns custam 2).
6. Cores na árvore: **dourado** = no máximo, **amarelo-claro** = comprado
   parcialmente, **verde** = dá pra comprar agora, **branco** = liberado mas
   sem pontos, **cinza** = bloqueado. O painel à direita mostra os detalhes.
7. No rodapé da árvore fica a **barra de magias**: clique num slot e depois em
   outro para trocar de lugar; magias conhecidas que estão fora da barra
   aparecem como "+ Nome" para colocar num slot. O botão **"Ataque: …"**
   (v8), no começo dessa barra, abre o seletor do [ataque
   padrão](#ataque-padrão).

**Reset**: o **Mestre Arcano** (na cidade) faz você esquecer todos os
talentos por `max(100, level × 40)` de ouro. Todos os pontos voltam e a barra
volta às magias iniciais da classe.

**Talentos ativos por classe** (os passivos estão em `data/perks.json` e na
própria árvore):

| Classe | Talento ativo (magia) | Level mínimo | Requer |
|---|---|---|---|
| Cavaleiro | Redemoinho | — | Treino com Armas |
| Cavaleiro | Pele de Ferro | 3 | Couraça |
| Cavaleiro | Grito de Guerra | 6 | Golpe Certeiro |
| Cavaleiro | Pisão | 7 | Pele de Ferro |
| Mago | Seta de Fogo | — | Afinidade com Fogo |
| Mago | Lança de Gelo | 3 | Mente Gélida |
| Mago | Nova de Gelo | 5 | Lança de Gelo |
| Mago | Grande Cura | 6 | Foco |
| Mago | Escudo Arcano | 7 | Nova de Gelo |
| Mago | Meteoro | 8 | Combustão |
| Paladino | Tiro Triplo | 3 | Pontaria |
| Paladino | Flecha Sagrada | 3 | Poder Sagrado |
| Paladino | Bênção | 5 | Flecha Sagrada |
| Paladino | Chuva de Flechas | 7 | Tiro Triplo |
| Paladino | Grande Cura | 8 | Bênção |

## Magias

Todas em `data/spells.json`. Dano/cura mostrados são os valores base.

| Magia | Tipo | Custo | Efeito | Recarga | Como ganhar |
|---|---|---|---|---|---|
| Golpe | corpo a corpo (ataque básico, v8) | stamina do golpe da classe | golpe nos 3 tiles à frente | 0,6 s | todas (ataque padrão do Cavaleiro) |
| Flecha Simples | projétil (ataque básico, v8) | 4 stamina | 10 de dano (+60% do ataque à distância do arco), alcance 340 px | 0,55 s | Paladino (ataque padrão) |
| Faísca do Vento | projétil curto e rápido (ataque básico, v8) | 0 mana | 8 de dano (+50% do poder mágico), alcance 200 px | 0,45 s | Mago (ataque padrão) |
| Magic Bolt | projétil | 15 mana | 18 de dano | 0,6 s | Mago (inicial) |
| Disparo | projétil | 12 stamina | 14 de dano | 0,5 s | Paladino (inicial) |
| Cura | cura própria | 18 mana | +30 HP | 1,2 s | todas (inicial) |
| Seta de Fogo | projétil | 25 mana | 32 de dano | 1,0 s | talento (Mago) |
| Lança de Gelo | projétil | 22 mana | 22 de dano + alvo 50% mais lento por 2,5 s | 1,2 s | talento (Mago) |
| Nova de Gelo | área em volta | 30 mana | 16 de dano num raio de 90 px + alvos 60% mais lentos por 3 s | 4 s | talento (Mago) |
| Meteoro | área **no ponto mirado** (até 260 px) | 45 mana | 55 de dano num raio de 70 px | 4 s | talento (Mago) |
| Escudo Arcano | buff | 35 mana | +10 de defesa por 8 s | 16 s | talento (Mago) |
| Redemoinho | área em volta | 35 stamina | 22 de dano num raio de 72 px | 2,5 s | talento (Cavaleiro) |
| Pisão | área em volta | 40 stamina | 30 de dano num raio de 96 px + alvos 50% mais lentos por 2 s | 5 s | talento (Cavaleiro) |
| Grito de Guerra | buff | 30 stamina | +25% de dano corpo a corpo por 8 s | 15 s | talento (Cavaleiro) |
| Pele de Ferro | buff | 25 stamina | +8 de defesa por 6 s | 14 s | talento (Cavaleiro) |
| Tiro Triplo | 3 projéteis em leque | 20 stamina | 12 de dano cada | 1,2 s | talento (Paladino) |
| Flecha Sagrada | projétil | 20 mana | 24 de dano, **×2** contra Esqueleto e Necromante | 0,9 s | talento (Paladino) |
| Chuva de Flechas | área no ponto mirado (até 300 px) | 35 stamina | 26 de dano num raio de 80 px | 5 s | talento (Paladino) |
| Bênção | buff | 30 mana | +20% de dano à distância e mágico por 10 s | 20 s | talento (Paladino) |
| Grande Cura | cura própria | 45 mana | +80 HP | 2,5 s | talento (Mago, Paladino) |

- **Bônus do equipamento**: magias da trilha `magic` somam o **poder mágico**
  no dano/cura; magias `ranged` somam o ataque **à distância** (arcos);
  magias `melee` (Redemoinho, Pisão) somam o ataque corpo a corpo.
- **Talentos passivos** de "+% dano" e "chance de crítico" também valem para
  as magias. Talentos de "custo" deixam magias e golpes mais baratos.
- Com o controle, magias "no ponto mirado" caem a ~150 px na direção da mira.
  Com a [mira travada](#travar-mira), caem no alvo.

### Ataque padrão

É o que sai ao **segurar o clique esquerdo** (ou `RT`). Desde a v8 ele é um
**slot à parte** da barra de magias: o **1º slot da barra**, com moldura
dourada e a legenda `[Clique · RT]`.

- **Padrão por classe** (campo `primary_attack` em `data/classes.json`):
  Cavaleiro = **Golpe** (o corpo a corpo de sempre: 3 tiles à frente,
  gasta stamina), Paladino = **Flecha Simples**, Mago = **Faísca do
  Vento** (um sopro de ar com uma faísca azul-clara: curto, rápido, fraco
  e de graça — para o mago não precisar gastar mana em todo inimigo).
- **Trocar**: clique no slot dourado (mouse) ou no botão **"Ataque: …"**
  da aba Talentos (mouse ou controle). Abre o **seletor de ataque** (pausa
  o jogo) com os **ataques básicos da sua classe** (o Golpe vale para
  todas) e **todas as magias que você conhece**. Escolha uma e pronto.
  Ex.: um mago pode deixar o Magic Bolt no clique.
- Se a magia escolhida também está na barra, as duas **dividem a
  recarga**. Se você perder a magia (reset da árvore), o ataque volta para
  o padrão da classe.
- Vai no save (campo `primary` da barra de magias). Save antigo = padrão
  da classe.
- Os básicos recebem só **parte** do bônus do equipamento (`gear_scale`:
  60% na Flecha, 50% na Faísca), para não ficarem melhores que as magias.
- Golpe, Flecha Simples e Faísca contam para as skills como qualquer
  ataque (corpo a corpo, distância e magia, respectivamente).

### Travar mira

Útil para quem ataca de longe. Aperte **`Tab`** (teclado) ou **`L3`**
(controle):

1. A mira trava no **inimigo vivo mais perto da mira** (do cursor do mouse
   ou, no controle, de um ponto à frente da direção do analógico), até
   **10 tiles** de você e **visível na tela**.
2. Aperte de novo para **trocar** para o próximo alvo (sem repetir os que
   já passaram nesta trava). Quando não sobra nenhum, a trava **solta**.
3. Com alvo travado, **ataque padrão, magias e golpe vão nele**, mesmo com
   o mouse apontando para outro lado. Magias "no ponto mirado" caem nele.
4. **Indicadores**: cantoneiras vermelho-douradas pulsando em volta do
   alvo e uma setinha sobre a cabeça; a placa do alvo fica sempre visível,
   com moldura laranja e setas ao lado do nome; a crosshair vai para cima
   dele.
5. **Solta sozinha** quando o alvo morre, passa de ~13 tiles de distância,
   **sai da tela**, ou quando você morre/troca de classe.

### Efeito visual de cada magia

Vem do campo `vfx` de cada magia em `data/spells.json`, que aponta para
efeitos de `data/vfx.json` (ver [Efeitos visuais](#efeitos-visuais)).
Fases: **conjuração** (no personagem), **rastro** e **impacto** (projétil),
**área**, **aura** (enquanto o buff dura) e **status** (no alvo).

| Magia | Efeito visual |
|---|---|
| Golpe | arco branco varrendo os 3 tiles (como o corpo a corpo de sempre) |
| Flecha Simples | igual ao Disparo |
| Faísca do Vento | redemoinho de ar e fumacinha na mão; rastro de faíscas azul-claras com brilho; estalo de faíscas e redemoinho no acerto |
| Magic Bolt | círculo arcano azul no chão + brilho; rastro de faíscas azuis; estouro arcano no acerto |
| Disparo | faíscas e fumaça do arco; rastro leve de flecha; faíscas e pedrinhas no acerto |
| Cura | círculo verde no chão; brilho e cruzinhas (+) verdes subindo no personagem |
| Seta de Fogo | círculo de fogo; rastro de fogo; **explosão** com fagulhas e fumaça |
| Lança de Gelo | círculo de gelo; rastro gelado; estilhaços no acerto; alvo fica **azulado com flocos caindo** enquanto está lento |
| Nova de Gelo | círculo de gelo; anel de gelo com cristais no chão, estilhaços e leve tremor; alvos ficam azulados (lentos) |
| Meteoro | círculo de fogo; **sombra no chão** avisa o ponto, o meteoro cai e **explode** (anel, fogo, fumaça, chão queimado, tremor forte) |
| Escudo Arcano | brilho arcano; **bolha** roxa em volta do personagem enquanto dura |
| Redemoinho | redemoinho de cortes girando em volta do personagem, fumaça e faíscas |
| Pisão | **rachaduras** no chão, poeira e pedras, tremor forte; alvos ficam **tontos** (estrelinhas girando) |
| Grito de Guerra | anéis vermelhos, faíscas e leve tremor; aura de brasas subindo enquanto dura |
| Pele de Ferro | anel e brilho prateado; personagem fica **metálico** com estrelas orbitando enquanto dura |
| Tiro Triplo | igual ao Disparo, nas 3 flechas |
| Flecha Sagrada | círculo dourado; rastro dourado; impacto sagrado |
| Chuva de Flechas | marcador no chão; **12 flechas caem** na área, cada uma levantando poeira |
| Bênção | círculo dourado; **auréola** sobre a cabeça enquanto dura |
| Grande Cura | círculo verde grande; **coluna de luz**, cruzinhas e estrelas verdes |

Os projéteis dos mobs também ganharam rastro e impacto (flecha do Goblin
Arqueiro, bola de fogo do Xamã Orc, raio sombrio do Necromante). Os
chefes têm efeito de **fúria** (aura vermelha pulsando), de **invocação**
(portal sombrio no chão onde o lacaio nasce) e de **morte** (explosão
grande com tremor).

## Combate

- **Corpo a corpo**: com o Golpe como [ataque padrão](#ataque-padrão)
  (padrão do Cavaleiro), segure o botão esquerdo (ou `RT`). Cada golpe (a cada
  0,6 s) gasta stamina e acerta os inimigos nos **3 tiles à frente** (o
  tile mirado e os 2 vizinhos dele — ver [Movimento em
  grade](#movimento-em-grade-tiles)). Um arco branco varrendo esses 3 tiles
  mostra o golpe, mesmo quando erra.
- **Dano do golpe** = (dano base da classe + ataque corpo a corpo do
  equipamento) × (1 + skill melee × 2% + bônus de talentos/buffs). Com
  **crítico** (talentos), o golpe causa ×1,5.
- **Defesa**: cada 2 pontos de defesa reduzem 1 de dano recebido; o dano
  mínimo é sempre 1. A defesa do player = equipamento + talentos + buffs.
  Depois da defesa entra a **resistência a dano** de alguns lendários
  (ex.: −6%), com **teto de 60%**.
- **Efeitos de lendário** (v7): golpe corpo a corpo, projéteis e magias de
  área do player passam pelos efeitos dos itens equipados — dano elemental
  extra, queimadura/veneno (dano por segundo que **ignora a defesa**),
  lentidão, corrente para inimigos próximos e roubo de vida (ver [Itens
  lendários](#itens-lendários-v7)).
- **Skill-up por uso**: cada 10 golpes que acertam, 10 magias da trilha
  `magic` ou 10 da trilha `ranged` sobem 1 nível naquela trilha (+2% de dano
  por nível). Aparece um aviso no topo ("Skill de magia subiu para 3").
- **Mobs à distância** (Goblin Arqueiro, Xamã Orc, Necromante) param longe,
  atiram só quando têm **linha de visão** (nada de parede/árvore no meio) e
  recuam um tile se você encostar (menos de 4 tiles). Os projéteis somem ao
  bater em paredes/árvores/água funda.
- **Mobs não entram na cidade**: se um mob perseguir você até dentro dos
  muros (ou se afastar demais do lugar onde nasceu), ele desiste, volta
  andando e recupera a vida.
- **Morte**: o player volta ao ponto inicial da cidade com HP cheio (sem
  perda de itens/XP por enquanto). Se morrer numa dungeon, volta para a cidade.

## Efeitos visuais

Tudo aqui é **só visual** (não muda dano, alcance nem tempo de nada).

- **Números de dano** flutuam sobre quem levou o golpe/cura:

  | Cor | Quando |
  |---|---|
  | branco | dano normal num inimigo |
  | **amarelo, maior, com "!"** (ex.: `27!`) | **crítico** — também dá um tremor curto na tela e uma faísca maior |
  | verde `+N` | cura (magia ou poção) |
  | vermelho | dano que **você** recebeu |

  Vários números seguidos no mesmo alvo sobem em degraus, alternando de
  lado, para não ficarem um em cima do outro.
- **Acerto**: faísca no alvo e um "tranco" de poucos pixels para trás (só
  o desenho se mexe; o personagem continua no tile).
- **Morte**: nuvem de fumaça no mob; chefe explode com tremor forte.
- **Magias**: cada uma tem o seu efeito (tabela em [Efeito visual de cada
  magia](#efeito-visual-de-cada-magia)). Buffs mostram uma **aura** no
  personagem enquanto duram; mobs lentos ficam **azulados** e mobs
  atingidos pelo Pisão ficam **tontos** (estrelinhas).
- **Tremor de tela**: em críticos, Pisão, Meteoro, Nova de Gelo, Grito de
  Guerra, fúria e morte de chefe. **Para desligar**: em *Project → Project
  Settings*, ligue **Advanced Settings**, digite `game/vfx/screen_shake` no
  filtro e **desmarque** a opção (ou, no `project.godot`, troque
  `vfx/screen_shake=true` por `false` na seção `[game]`). Ainda não há
  opção dentro do jogo.
- **Meteoro e Chuva de Flechas** aplicam o dano no instante do impacto
  visual (campo `impact_delay` em `data/spells.json`: 0,35 s e 0,3 s).

## Corpos e loot

Os mobs **não jogam mais itens no chão**: ao morrer eles tocam a animação de
morte e deixam um **corpo** com o loot já sorteado.

1. Chegue perto do corpo e aperte **`E`** (ou **`A`** no controle), ou
   **clique** nele.
2. Abre o painel de **loot** (o jogo pausa): **"Pegar"** em cada item ou
   **"Pegar tudo"**. O ouro vai direto para a carteira.
3. Se a mochila estiver cheia, o que não couber **fica no corpo** (aparece
   um aviso).
4. O corpo some **60 s** depois da morte, ou **10 s** depois de esvaziado.
   Corpo vazio fica mais apagado. Corpo com **item lendário** dura
   **300 s**; se ele sumir sem você pegar o lendário (tempo ou troca de
   mapa), o lendário volta ao sorteio — não se perde.
5. **Loot por região** (v7): além do loot fixo do mob (`mobs.json`), o
   corpo recebe o loot extra do **tier** da região (ouro, poções, às vezes
   um equipamento raro e, bem raramente, um lendário do bioma). Matar mob
   **acima do seu level** aumenta ouro, chance de item e chance de raro/
   lendário (até +150%).

## Equipamento e aparência

Abra o inventário (`I` / `Back`): a linha de cima mostra os 4 slots — **Arma,
Armadura, Elmo, Escudo** — e um resumo "Ataque · Distância · Defesa · Poder
mágico".

- **Equipar**: clique no item na mochila. O item que estava no slot volta para
  a mochila.
- **Desequipar**: clique no slot de equipamento (precisa de espaço na mochila).
- Passe o mouse (ou o foco do controle) sobre um item para ver a descrição
  e a **comparação** com o que está equipado (ver abaixo).
- Itens de outra classe podem ser comprados/vendidos, mas não equipados (na
  loja aparecem em cinza com "(outra classe)").
- **Nenhum item exige level** para equipar (só a classe). Quem sobrevive
  numa área alta pode sair com um item muito acima do próprio level.
- **O equipamento aparece no personagem**: o player é desenhado em camadas
  (paper doll PixelLab: corpo base + calça/botas + uma camada por peça) —
  trocar de arma, armadura, elmo ou escudo muda o visual na hora. Sem
  armadura ele usa uma túnica simples; sem elmo, aparece o cabelo. Espadas,
  machado e cajados golpeiam (a arma acompanha o braço no golpe); com arco
  equipado o tiro tem animação própria e a corda estica. As cores de pele,
  cabelo e túnica/calça vêm do [criador de personagem](#criador-de-personagem);
  as peças equipadas mantêm a cor delas.

| Item | Slot | Bônus | Classes | Onde conseguir |
|---|---|---|---|---|
| Espada Enferrujada | Arma | Ataque 3 | Cav., Pal. | Ferreiro (40 g); inicial do Cavaleiro |
| Espada de Ferro | Arma | Ataque 7 | Cav., Pal. | Ferreiro (300 g) |
| Machado de Batalha | Arma | Ataque 12 | Cav. | Ferreiro (800 g); Orc (2%) |
| Lâmina da Cripta | Arma | Ataque 10 | Cav. | Baú da Cripta |
| Montante de Obsidiana | Arma | Ataque 16 | Cav. | Tesouro da Caverna |
| Cajado de Carvalho | Arma | Ataque 1, Poder mágico 4 | Mago | Mestre Arcano (60 g); inicial do Mago |
| Cajado de Osso | Arma | Ataque 2, Poder mágico 7 | Mago | Baú da Cripta |
| Cajado Arcano | Arma | Ataque 2, Poder mágico 10 | Mago | Mestre Arcano (900 g); Necromante (25%) |
| Cajado do Necromante | Arma | Ataque 3, Poder mágico 15 | Mago | Tesouro da Caverna |
| Arco Curto | Arma | Ataque 4 (distância) | Pal. | Ferreiro (80 g); Goblin Arqueiro (5%); inicial do Paladino |
| Arco de Osso | Arma | Ataque 7 (distância), Poder mágico 1 | Pal. | Baú da Cripta |
| Arco Élfico | Arma | Ataque 9 (distância), Poder mágico 2 | Pal. | Ferreiro (900 g); Necromante (20%) |
| Arco Longo do Caçador | Arma | Ataque 13 (distância), Poder mágico 3 | Pal. | Tesouro da Caverna |
| Armadura de Couro | Armadura | Defesa 3 | todas | Vendedor/Ferreiro (80 g) |
| Cota de Malha | Armadura | Defesa 6 | Cav., Pal. | Ferreiro (400 g); Guerreiro Esqueleto (15%) |
| Armadura de Placas | Armadura | Defesa 10 | Cav. | Ferreiro (1200 g); Troll das Cavernas (3%) |
| Couraça de Obsidiana | Armadura | Defesa 14 | Cav. | Tesouro da Caverna |
| Manto de Mago | Armadura | Defesa 2, Poder mágico 4 | Mago | Mestre Arcano (400 g) |
| Manto Sombrio | Armadura | Defesa 5, Poder mágico 7 | Mago | Tesouro da Caverna |
| Cota do Patrulheiro | Armadura | Defesa 10, Poder mágico 2 | Pal. | Tesouro da Caverna |
| Gorro de Couro | Elmo | Defesa 1 | todas | Vendedor (30 g); Goblin (5%) |
| Elmo de Ferro | Elmo | Defesa 3 | Cav., Pal. | Ferreiro (250 g); Orc (5%); Baú da Cripta |
| Chapéu de Mago | Elmo | Defesa 1, Poder mágico 3 | Mago | Mestre Arcano (300 g); Baú da Cripta |
| Escudo de Madeira | Escudo | Defesa 2 | Cav., Pal. | Ferreiro (50 g) |
| Escudo de Ferro | Escudo | Defesa 5 | Cav., Pal. | Ferreiro (380 g); Esqueleto (4%); Guerreiro Esqueleto (25%) |

### Descrição e comparação de itens

No **inventário**, na **loja** e no **saque**, o item sob o mouse (ou sob o
foco do controle) aparece em dois lugares com o mesmo texto:

- **Tooltip** de pergaminho ao lado do cursor (mouse);
- **Painel de detalhes** à direita do painel — é o que vale no controle,
  onde não existe tooltip: ele acompanha o foco do d-pad.

O texto mostra, nesta ordem:

1. **Nome na cor da raridade**: Comum (marrom-escuro), Incomum (verde),
   Raro (azul), Épico (roxo), Missão (dourado), **Lendário (laranja**, v7 —
   também a borda do slot e o bioma de origem; o tooltip lista os efeitos
   com ◆ e termina com "Único"). A raridade vem do campo
   opcional `tier` do `items.json`; sem ele, sai do valor (`value` ≤ 50
   comum, ≤ 200 incomum, ≤ 500 raro, acima disso épico; itens de quest =
   Missão).
2. Tipo (Arma corpo a corpo, Cajado, Arma à distância, Armadura, Poção…)
   e raridade.
3. Stats (Ataque, Distância, Defesa, Poder mágico) e **classes** que podem
   usar — em vermelho com "(não é a sua)" se a sua classe não pode.
4. Efeito de uso (poções), preço de **venda** na loja e a descrição.
5. **Comparação com o item equipado no mesmo slot** ("Comparado com:
   Cajado de Carvalho"): **▲ +4 Poder mágico** em verde (melhora),
   **▼ -2 Defesa** em vermelho (piora), "= Ataque (igual)" em marrom-claro. Slot
   vazio compara com zero; se for o próprio item equipado, aparece
   "Equipado.".

## Inventário e poções

- O inventário é a aba **Inventário** do [menu de
  personagem](#menu-de-personagem-abas) (`I` / `Back`). **Aberto, pausa o
  jogo** (mobs, projéteis e recargas param), como a loja, o diálogo e o
  saque. Use com calma para trocar equipamento ou tomar poção no meio da
  luta.
- **Layout (v8)**, em três colunas:
  - **Mochila em lista**: uma linha por pilha — ícone, nome na cor da
    raridade, resumo (tipo e atributos, ou o efeito da poção) e
    quantidade. Botão de **ordenar** (tipo → nome → raridade → valor; `Y`
    no controle) e **filtros** (Tudo, Equipáveis, Consumíveis, Materiais,
    Missão).
  - **Boneco**: o seu personagem (com a aparência e o equipamento atuais)
    com os slots em volta — **elmo em cima, arma à esquerda, escudo à
    direita, armadura embaixo** — e o bônus total do equipamento.
  - **Detalhes**: descrição e comparação com o equipado, e os botões
    **Usar/Equipar/Desequipar** e **Soltar**.
- **Soltar**: botão "Soltar", `Delete` ou `X` no controle — **duas
  vezes** (a primeira pede confirmação; desarma sozinho em 3 s). O item
  vai para um tile livre ao lado do player e some ao trocar de mapa, como
  qualquer item no chão. Itens de missão não saem.
- 20 slots; itens empilháveis vão até 99 por slot. O ouro fica numa carteira
  separada (não ocupa slot).
- Itens no chão (as Ervas Curativas da floresta) são pegos ao passar por
  cima. Se a mochila estiver cheia, ficam no chão.
- Duplo clique numa poção (ou `A` no controle, `Enter` no teclado) para usar:

| Poção | Efeito | Onde comprar |
|---|---|---|
| Poção de Cura Pequena | +25 HP | Vendedor / Curandeira (20 g) |
| Poção de Mana Pequena | +20 mana | Vendedor / Curandeira / Mestre Arcano (20 g) |
| Poção de Cura | +60 HP | Curandeira (50 g) |
| Poção de Mana | +50 mana | Curandeira / Mestre Arcano (50 g) |
| Poção de Vigor | +60 stamina | Curandeira (35 g) |

- **Venda**: qualquer loja compra seus itens por **50% do valor** (`value`
  em `items.json`). Itens de quest e ouro não podem ser vendidos.
  ⚠️ **Lendários podem ser vendidos e a loja ainda não pede
  confirmação**: um clique em "Vender" e ele se vai — e, como é único,
  **não cai de novo** naquele save.

## O mapa

Desde a v7 parte 2 o jogo tem **um mundo contínuo** ("Reinos Partidos",
mapa `overworld`, 600 × 450 tiles) gerado por script a partir de
`data/world_layout.json`, mais a Cripta e a Caverna (mapas separados,
entrando por escada). Visão geral (norte em cima):

```
   NEVE (nv 40–70)  Pinhal · Nevasca · FORTEFRIO · Lareira · RUÍNAS DE VALGELO     CRATERA DO
   ----------------------------------------------------------------------------  CATACLISMO
   FLORESTA (1–20)            |  PLANÍCIES (10–35)                                (70–100)
   Vau dos Corvos · Musgo     |  Trigal · Vau Sereno · ALTARRUBRA · Moinho
   BASTIÃO DO CARVALHO (início)  Ponte Quebrada · Cruz das Viúvas · PORTO DA BRUMA  ~ mar
   Lenhafria                  |  Campo dos Ossos                                   ~ (leste)
   ----------------------------------------------------------------------------
   DESERTO (nv 25–50)  Poço Amargo · Pedra do Sol · Oásis · SOLMORTO · Duna · Escorpião
                                         ~ mar (sul) ~
```

| Bioma | Levels (estrada → longe) | Cidades | Vilarejos | Acampamentos tribais (hostis) | Entradas de dungeon (fechadas, parte 4) |
|---|---|---|---|---|---|
| **Floresta Sombria** (oeste, início) | 1–6 → 5–12 → 11–20 | Bastião do Carvalho | Aldeia do Musgo, Vau dos Corvos, Lenhafria | Acampamento Presa-Rubra (14–20), Clã do Toco Podre (14–20), Totem dos Uivos (13–19) | Toca das Raízes, Mina dos Anões Perdidos (+ Cripta e Caverna, abertas) |
| **Planícies de Cinza** (centro/leste, costa) | 10–16 → 15–25 → 24–35 | Altarrubra, Porto da Bruma (porto) | Trigal Cinzento, Vau Sereno, Moinho do Enforcado, Ponte Quebrada, Cruz das Viúvas, Campo dos Ossos | — | Catacumbas de Altarrubra, Forte dos Bandidos, Farol Afogado |
| **Deserto Rubro** (sul) | 25–31 → 30–40 → 39–50 | Solmorto | Poço Amargo, Oásis da Viúva, Duna Partida, Vila Escorpião, Pedra do Sol | Acampamento dos Chacais (44–50), Tendas da Lua Seca (43–50), Clã do Crânio Branco (45–50) | Tumba do Rei Sem Nome, Ninho das Escorpiãs |
| **Ermos Gelados** (norte) | 40–47 → 46–58 → 57–70 | Fortefrio, Ruínas de Valgelo (ruína, nv 58–68, **não** segura) | Pinhal Branco, Aldeia da Nevasca, Lareira Velha | — | Cripta Congelada, Caverna do Wyrm Branco |
| **Cratera da Estrela Caída** (extremo nordeste) | passagens 70–76 → bordas 74–88 → coração 86–100 | — | — | — | Coração da Cratera, Abismo de Cinzas |

- **Estradas** ligam cidades e vilarejos (calçada entre cidades, terra
  entre vilarejos, pontes sobre o rio). Perto da estrada (até 14 tiles) o
  level é o mais baixo do bioma; de 15 a 34 tiles ("ermos") sobe; além
  disso ("profundezas") é o mais alto. Sair da estrada é mais perigoso.
- **Cidades** têm muralha, portões, casas, poço e barracas; o **porto**
  tem cais no mar; **vilarejos** têm cerca e casas. Dentro deles é **zona
  segura**. Ainda **não há NPCs** fora do Bastião (parte 5) — só a placa
  com o nome.
- **Cratera do Cataclismo**: cercada de montanhas, só se entra pela
  **Passagem das Cinzas** (oeste) ou pela **Garganta do Fim** (sudoeste).
  Tier de loot 5, o melhor.
- **Mar** a leste e ao sul (água funda não se atravessa).
- **Entradas reservadas**: escadas com grades; `E` mostra "Em breve".
- No mapa-múndi (`M`, aba Mapa do menu) cada tipo tem um ícone de cor: cidade dourada,
  porto azul, ruína cinza, vilarejo claro, acampamento vermelho, dungeon
  roxa.

### Bastião do Carvalho (a cidade inicial)

É a cidade das versões anteriores, colada no mundo **sem mudar nada de
lugar**:

```
                    [Caverna] (bem ao nordeste, trilha a partir da clareira NE)
                        |
 [Cemitério/Cripta]  [Norte]   [Nordeste]
          \            |           /
 [Oeste] -- estrada em anel em volta da muralha -- [Leste]
          /     ( CIDADE murada — zona segura )      \
 [Sudoeste]          [Sul]                     [Sudeste]
```

- **Cidade (zona segura)**: no centro, cercada por muralha, com portões ao
  **norte, sul e leste**. Lá ficam os 6 NPCs, a praça com fonte, 4 casas e
  um lago. **Nenhum mob nasce dentro dos muros** e os que perseguem você até
  lá desistem e voltam.
- **Arredores**: uma estrada em anel contorna a muralha; dela saem trilhas
  para **clareiras** na floresta, onde ficam os mobs (ver [Mobs](#mobs)).
- **Entrada da Cripta**: escada no **cemitério a noroeste** (saia pelo
  portão norte, siga o anel para oeste e pegue a trilha do canto noroeste).
  Chegando na escada aparece "E para descer à Cripta".
- **Entrada da Caverna**: bem mais longe, a **nordeste além da floresta** —
  vá até a clareira nordeste (goblins) e continue pela trilha que sai dela.
  Prompt: "E para entrar na Caverna".
- Na troca de mapa a tela escurece rapidamente e o nome do lugar aparece no
  topo. O minimapa mostra as escadas em **ciano**.

## Dungeons e chefes

| | Cripta (fácil) | Caverna (difícil) |
|---|---|---|
| Entrada | Cemitério, noroeste da cidade | Nordeste, além da floresta |
| Mobs | Esqueleto, Morcego, Slime | Goblin, Goblin Arqueiro, Orc, Xamã Orc, Troll das Cavernas (elite) |
| Chefe | **Guerreiro Esqueleto** (Nv 12–14) | **Necromante** (Nv 20–22) |
| Recompensa | Baú da Cripta | Tesouro da Caverna |
| Faixa de level (v7) | 5–7 na entrada, 7–9 no fundo, 12–14 na sala do chefe | 12–13 na entrada, 13–16 nas galerias, 20–22 no santuário |
| Level sugerido | ~7–10 (chefe: ~12) | ~14–16 (chefe: ~20) |

- Cada dungeon tem salas ligadas por corredores; o chefe fica na **última
  sala**, com o baú ao lado e uma **escada de saída** direto para a cidade.
  A escada da entrada também leva de volta.
- **Chefes** têm placa dourada, nome maior e uma **barra de vida grande no
  topo da tela** enquanto você luta com eles. Eles:
  - **entram em fúria** com pouca vida (ficam mais rápidos e atacam mais
    rápido — Guerreiro abaixo de 50%, Necromante abaixo de 40%);
  - **invocam esqueletos** de tempos em tempos enquanto você está perto
    (Guerreiro: 1 por vez, até 2; Necromante: 2 por vez, até 4).
- **Respawn**:
  - mobs normais: 90 s + 9 s por level acima do 1 (máximo 180 s);
  - elites (Troll, Troll das Cavernas): 300 s;
  - chefes: só **ao sair e entrar de novo na dungeon** (o mapa é recriado) —
    ou depois de ~10 min se você ficar lá dentro.
- Morrer dentro de uma dungeon leva você de volta à cidade.

## Baús

- Ficam na sala do chefe de cada dungeon. Chegue perto e aperte `E` / `A`.
- Cada baú abre **uma única vez por save** (fica salvo). Os itens vão direto
  para a mochila; o que não couber cai no chão ao lado.
- O conteúdo depende da sua classe (`data/chests.json`):

| Baú | Para todos | Cavaleiro | Mago | Paladino |
|---|---|---|---|---|
| Baú da Cripta | 250 ouro, 3 Poção de Cura, 2 Poção de Mana | Lâmina da Cripta, Elmo de Ferro | Cajado de Osso, Chapéu de Mago | Arco de Osso, Elmo de Ferro |
| Tesouro da Caverna | 800 ouro, 5 Poção de Cura, 5 Poção de Mana, 2 Essência Sombria | Montante e Couraça de Obsidiana | Cajado do Necromante, Manto Sombrio | Arco Longo do Caçador, Cota do Patrulheiro |

## NPCs

Todos ficam dentro da cidade. Chegue perto e aperte `E` / `A` (ou clique).
O jogo pausa enquanto o diálogo ou a loja estão abertos.

Sobre a cabeça do NPC aparece **"!" amarelo** quando ele tem uma quest para
oferecer e **"?" dourado** quando você tem algo para entregar a ele.

| NPC | O que faz |
|---|---|
| **Vendedor** | Loja Geral: Poção de Cura Pequena (20 g), Poção de Mana Pequena (20 g), Gorro de Couro (30 g), Armadura de Couro (80 g) |
| **Aldeã** | Quest "O problema dos ratos" |
| **Ferreiro** | Forja: armas, armaduras, elmos e escudos (ver tabela de equipamento). Destino da carta da quest "Carta urgente" |
| **Curandeira** | Ervas e Poções (todas as poções). Quests "Remédio de ervas", "O amuleto roubado" e "A sombra na caverna" |
| **Guarda** | Quests "Carta urgente", "Caçada de lobos" e "O Guerreiro da Cripta" |
| **Mestre Arcano** | Torre Arcana: poções de mana e itens de mago (Cajado de Carvalho, Cajado Arcano, Manto, Chapéu). Explica a árvore de talentos e faz o **reset** dela por ouro |

## Quests

As quests ficam em `data/quests.json`. Várias podem estar ativas ao mesmo
tempo; o tracker (direita, abaixo do minimapa) mostra todas, cada uma na cor
do seu marcador no minimapa. Ao aceitar ou entregar, aparece um aviso no topo.
O **diário** completo (em andamento e concluídas, com descrição,
progresso, quem deu e a recompensa) fica na aba **Missões** do [menu de
personagem](#menu-de-personagem-abas) (v8).

Cadeia completa (a seta indica pré-requisito):

```
O problema dos ratos (Aldeã) ──► Carta urgente (Guarda) ──► Caçada de lobos (Guarda) ──┬──► O Guerreiro da Cripta (Guarda) ──┐
                                                                                        │                                    │
Remédio de ervas (Curandeira, livre desde o início) ──────────────────────────────────┴──► O amuleto roubado (Curandeira) ──┴──► A sombra na caverna (Curandeira)
```

| Quest | Quem dá | Requisito | Como completar | Recompensa |
|---|---|---|---|---|
| O problema dos ratos | Aldeã | — | Matar 3 Ratos (clareira sul) e voltar à Aldeã | 50 ouro, 100 XP |
| Remédio de ervas | Curandeira | — | Ter 5 Ervas Curativas na mochila e voltar. Há 4 ervas no chão (sul, sudoeste e oeste) e os Slimes deixam cair (50%) | 60 ouro, 150 XP, 2 Poção de Cura |
| Carta urgente | Guarda | O problema dos ratos | Ao aceitar você recebe a Carta Lacrada. Fale com o Ferreiro ("Trago uma carta do Guarda.") e volte ao Guarda | 80 ouro, 120 XP |
| Caçada de lobos | Guarda | Carta urgente | Matar 4 Lobos (clareira norte) e voltar ao Guarda | 150 ouro, 300 XP, 3 Poção de Vigor |
| O amuleto roubado | Curandeira | Remédio de ervas **e** Caçada de lobos | Matar o Troll (clareira leste) — o Amuleto Perdido só cai enquanto esta quest está ativa — pegar no corpo e voltar | 300 ouro, 600 XP, 3 Poção de Cura, 3 Poção de Mana |
| O Guerreiro da Cripta | Guarda | Caçada de lobos | Descer na Cripta (noroeste) e derrotar o Guerreiro Esqueleto | 400 ouro, 900 XP, 3 Poção de Cura |
| A sombra na caverna | Curandeira | O amuleto roubado **e** O Guerreiro da Cripta | Atravessar a Caverna (nordeste) e derrotar o Necromante | 1200 ouro, 3000 XP, 5 Poção de Cura, 5 Poção de Mana |

Dicas:
- Siga o **marcador** da quest no minimapa (ver [HUD](#hud)): ele aponta
  para o NPC, para a clareira dos mobs certos ou, se o alvo estiver em outra
  dungeon, para a escada que leva até lá.
- Quests de **coleta** contam o que está **na mochila agora**. Se você vender
  ou usar os itens, o progresso volta. Ao entregar, os itens são removidos.
- Se o NPC ainda não confia em você (requisito faltando), ele diz o que fazer
  antes.

## HUD

Desde a v8 o HUD é **estilo Diablo**: discreto, nos cantos de baixo, sem
painel de fundo cobrindo o mundo.

| Onde | O quê |
|---|---|
| Canto inferior esquerdo | **Orbe de vida** (vermelho; o líquido baixa conforme a vida). Em volta dele, um **arco dourado fino = vigor** (stamina). Em cima do orbe, o **selo com o seu nível** |
| Acima do orbe de vida | **Selo de pontos de talento** (só aparece com pontos livres; pulsa, mostra o número e "Talentos (P)"). Clique nele (ou `P`) para abrir a aba Talentos |
| Canto inferior direito | **Orbe de mana** (azul) e, acima dele, o **ouro** (moeda + número) |
| Base da tela (linha fina, de ponta a ponta) | **XP** até o próximo nível |
| Centro de baixo | Barra de magias: o **1º slot (moldura dourada) é o [ataque padrão](#ataque-padrão)** (`[Clique · RT]`, clique para trocar), depois os 5 slots com tecla e botão do controle, ícone, nome, custo e recarga. Slot vazio = "—" |
| Superior direito | **Minimapa** e, abaixo dele, o **tracker de quests** |
| Topo central | **Barra do chefe** (nome, nível e vida) quando você está lutando com um chefe; avisos curtos ("toasts") logo abaixo; **aviso vermelho** "Região perigosa: … (Nv X–Y)" ao entrar numa região muito acima do seu level (v7); faixa **"Nível N"** ao subir de nível (some sozinha, não pausa) |
| Sobre os inimigos | **Placa** com nome, nível e vida |
| Sobre os NPCs | "!" (quest disponível) ou "?" (entregar/falar) |

- Os orbes mostram só o número atual, pequeno. **Passe o mouse** sobre um
  orbe, o selo de nível ou a linha de XP para ver o texto completo ("Vida
  120 / 140", "Vigor …", "Nível 5 — 230 / 500 XP (46%)").
- As texturas dos orbes, do selo de nível, do selo de talentos e da moeda
  são geradas por script (`tools/build_ui_textures.py`, função
  `hud_v8()`); a linha de XP e o arco de vigor são desenhados em código.
  Nenhuma geração PixelLab.
- ⚠️ Pendência: com o mouse **em cima** de um orbe ou da linha de XP, o
  clique **não ataca** (o jogo acha que você clicou num botão da tela).
  Mire um pouco acima.

**Minimapa** (`N` / `Share` no controle alterna: pequeno → mapa grande →
oculto; até a v7 parte 1 era `M`, e no controle era `L3` até a v8). O mapa
grande ocupa o maior espaço livre no meio da tela **sem cobrir** orbes,
barra de magias, tracker, ouro, selo, toasts e barra de chefe (v8):

- ponto branco com seta = você; azul = NPCs; ciano = escadas/saídas;
  vermelho = mobs normais, prateado = elites, dourado = chefes;
- **marcador de quest**: um losango na cor da quest (a 1ª do tracker é a
  maior); se o alvo está fora da área visível, vira uma seta na borda.
- O fundo é a **cor média de cada tile** (v7 parte 2), então dá para ver
  estrada, água, muralha e bioma. No modo grande, o que você ainda não
  visitou fica coberto pela **névoa** (a mesma do mapa-múndi).

**Mapa-múndi** (`M` / `R3`, v7 parte 2; desde a v8 é a aba **Mapa** do
[menu](#menu-de-personagem-abas)): o mapa atual inteiro (no mundo,
os 600 × 450 tiles) com névoa nas áreas não visitadas, nomes dos biomas,
ícones e nomes dos lugares já visitados, escadas, marcadores de quest e a
sua posição. Pausa o jogo. Controles na [tabela de
controles](#teclado-e-mouse). A névoa é salva no save (campo `map_fog`).

**Placas dos inimigos**:

- Aparecem quando o mob está ferido, perto de você (~180 px), com o mouse
  em cima ou com a [mira travada](#travar-mira) nele (moldura laranja e
  setas ao lado do nome). Chefes mostram a placa sempre.
- O **nível** da placa é o level real do mob (v7: sorteado na faixa da
  região), não o level base do `mobs.json`.
- **Cor do nome** = dificuldade comparando o level do mob com o seu:

  | Diferença (mob − você) | Cor |
  |---|---|
  | −5 ou menos | cinza (fácil demais) |
  | −4 a −2 | verde |
  | −1 a +1 | amarelo (parelho) |
  | +2 a +3 | laranja |
  | +4 ou mais | vermelho (perigoso) |

- **Rank**: elite = estrela e moldura **prateadas**; chefe = estrela e
  moldura dupla **douradas** e nome maior.

## Menu de personagem (abas)

Desde a v8, inventário, talentos, skills, mapa-múndi e missões ficam numa
**janela só, com abas** (antes eram janelas separadas). Enquanto ela está
aberta o jogo **pausa**.

| Aba | Abre com | O que tem |
|---|---|---|
| **Inventário** | `I` / `Back` | Mochila em lista, boneco com o equipamento, detalhes e ações (ver [Inventário e poções](#inventário-e-poções)) |
| **Talentos** | `P` / `Start` / clique no selo de pontos | A árvore de talentos e a barra de magias (ver [Árvore de talentos](#árvore-de-talentos-perks)). Com pontos livres a aba mostra "Talentos (N)" |
| **Skills** | trocando de aba | As 3 skills de combate (corpo a corpo, magia, distância): nível, barra de progresso até o próximo (10 usos por nível), bônus de dano (+2% por nível, mais talentos/itens), um exemplo de dano e como cada uma sobe |
| **Mapa** | `M` / `R3` | O mapa-múndi (ver [O mapa](#o-mapa)) |
| **Missões** | trocando de aba | Diário de quests: em andamento (na cor do marcador) e concluídas, com descrição, progresso, quem deu e recompensa |

- **Trocar de aba**: clique na aba, `Q` / `E` (teclado) ou `LB` / `RB`
  (controle). O cabeçalho lembra: "◀ Q / LB" e "E / RB ▶".
- **Atalhos**: com o menu aberto, o atalho de **outra** aba troca para
  ela; o atalho da **mesma** aba fecha o menu (ex.: `I` abre e `I` fecha).
- **Fechar**: `Esc` / `B` ou o botão "Fechar". Na aba Talentos, no modo
  "escolher slot", o primeiro `Esc`/`B` só cancela o modo.
- O menu não abre por cima da loja, do diálogo ou do saque.
- Avisos que aparecem com o menu aberto (ex.: "Você não tem ouro") vão
  para o rodapé do menu, já que os do HUD ficam por trás.

## Mobs

Definidos em `data/mobs.json`; os spawners ficam nas cenas
`scenes/world/world_<mapa>.tscn`. Respawn em [Dungeons e chefes](#dungeons-e-chefes).

**Mundo grande (v7 partes 2 e 3)**: além dos 21 spawners das clareiras
do Bastião (coluna "Onde" abaixo), há **505 spawners** espalhados pelos
biomas. Desde a parte 3 cada bioma usa **mobs próprios** (tabela em [Mobs
por bioma](#mobs-por-bioma-v7-parte-3)); a Floresta mantém os mobs desta
tabela perto das estradas e nos ermos. O mob de cada spawner é escolhido
por bioma e distância da estrada a partir da lista `biome_mobs` de
`data/world_layout.json`, com o level da região. Para não pesar, um spawner só cria o mob quando
você está a até **40 tiles**; ao se afastar (48+ tiles) o mob fora de
combate some sem deixar loot e volta quando você retornar.

**v7**: HP, dano e XP da tabela valem **no level base** (coluna "Nv
base"). No jogo cada mob nasce com o level da região onde está (ver
[Regiões e level dos mobs](#regiões-e-level-dos-mobs-v7)) e esses números
sobem ou descem pela fórmula. Ex.: um Goblin (base 6) no Acampamento
Goblin (nv 4–6) nasce entre nv 4 e 6; um Esqueleto na sala do chefe da
Cripta (nv 12–14) é bem mais forte que o da entrada (nv 5–7).

| Mob | Nv base | Rank | HP | Dano | XP | Onde | Observação | Loot fixo |
|---|---|---|---|---|---|---|---|---|
| Rato | 1 | normal | 30 | 4 | 25 | clareira sul | — | Cauda de Rato, 5 ouro |
| Morcego | 2 | normal | 22 | 3 | 18 | sudoeste, cemitério; Cripta | rápido | Asa de Morcego (60%), 3 ouro |
| Slime | 2 | normal | 45 | 5 | 30 | sudoeste; Cripta | lento | Gel de Slime (70%), Erva Curativa (50%), 4 ouro |
| Aranha | 2 | normal | 40 | 5 | 35 | norte, oeste, sudeste | — | Seda de Aranha, 6 ouro |
| Lobo | 3 | normal | 80 | 9 | 70 | clareira norte | — | Pele de Lobo, 12 ouro |
| Goblin | 6 | normal | 60 | 7 | 50 | nordeste, sudeste; Caverna | — | Orelha de Goblin, 10 ouro, Gorro de Couro (5%) |
| Goblin Arqueiro | 7 | normal | 45 | 6 | 60 | nordeste; Caverna | **atira à distância** | Orelha de Goblin, 12 ouro, Arco Curto (5%) |
| Esqueleto | 6 | normal | 110 | 8 | 90 | cemitério (noroeste); Cripta | morto-vivo (Flecha Sagrada ×2) | Osso, 15 ouro, Escudo de Ferro (4%) |
| Orc | 9 | normal | 160 | 13 | 150 | clareira leste; Caverna | defesa 4 | Presa de Orc, 30 ouro, Elmo de Ferro (5%), Machado de Batalha (2%) |
| Troll | 8 | **elite** | 250 | 18 | 220 | clareira leste | — | Couro de Troll, 50 ouro, Amuleto Perdido (só durante a quest) |
| Xamã Orc | 14 | normal | 140 | 14 | 180 | Caverna | **atira bolas de fogo**, defesa 2 | Presa de Orc, 35 ouro, Poção de Mana (15%) |
| Troll das Cavernas | 15 | **elite** | 520 | 24 | 450 | Caverna | defesa 6 | 2 Couro de Troll, 80 ouro, Poção de Cura (30%), Armadura de Placas (3%) |
| Guerreiro Esqueleto | 13 | **chefe** | 480 | 12 | 700 | Cripta (sala final) | defesa 5, fúria < 50%, invoca esqueletos | 3 Osso, 90 ouro, Escudo de Ferro (25%), Cota de Malha (15%) |
| Necromante | 21 | **chefe** | 1400 | 20 | 2000 | Caverna (sala final) | **atira à distância**, defesa 5, fúria < 40%, invoca esqueletos | 3 Essência Sombria, 250 ouro, Cajado Arcano (25%), Arco Élfico (20%) |

O tempo de respawn automático usa o **level real** do mob (o sorteado;
corrigido na v7 parte 2).

### Mobs por bioma (v7 parte 3)

28 mobs novos: **12 com arte nova** do PixelLab ("novo") e **16
variantes** de mobs antigos recoloridas por código ("variante de …", 0
gerações). Valores no **level base**; no jogo cada um nasce com o level da
faixa onde está (coluna "Onde", com a faixa de level entre parênteses) e
os números sobem/descem pela fórmula. "Spawners" = quantos pontos do mapa
têm esse mob. Faixas: **estrada** (até 14 tiles da estrada), **ermos**
(15–34), **profundezas** (35+), **acampamentos** tribais, **ruína**
(Valgelo) e, na cratera, **passagens**, **bordas** e **coração**.

| Bioma | Mob (`id`) | Origem | Nv base | Rank | HP | Dano | XP | Onde (faixa de level) | Spawners | Loot fixo |
|---|---|---|---|---|---|---|---|---|---|---|
| Floresta | Árvore Apodrecida (`blighted_treant`) | novo, 48 px | 18 | normal | 420 | 29 | 330 | profundezas (11–20) | 4 | 2 Casca Apodrecida, 45 ouro, Erva Curativa (40%) |
| Floresta | Guerreiro Presa-Rubra (`tribal_warrior`) | novo | 15 | normal | 220 | 17 | 210 | acampamentos (13–20) | 12 | Presa Rubra, 34 ouro, Poção de Cura (10%) |
| Floresta | Xamã Presa-Rubra (`tribal_shaman`) | novo; **atira** bola de fogo | 16 | normal | 150 | 16 | 200 | acampamentos (13–20) | 3 | Osso Ritual, Presa Rubra (50%), 38 ouro, Poção de Mana (15%) |
| Planícies | Lobo Pardo (`plains_wolf`) | variante de Lobo | 22 | normal | 200 | 23 | 175 | estrada, ermos, profundezas (10–35) | 47 | Pele de Lobo Pardo, 21 ouro |
| Planícies | Goblin Pardo (`plains_goblin`) | variante de Goblin | 22 | normal | 131 | 15 | 109 | estrada, ermos (10–25) | 22 | Orelha de Goblin Pardo, 16 ouro |
| Planícies | Javali Selvagem (`wild_boar`) | novo, quadrúpede | 14 | normal | 190 | 15 | 175 | estrada, ermos, profundezas (10–35) | 30 | Presa de Javali, 22 ouro |
| Planícies | Bandoleiro (`bandit`) | novo | 20 | normal | 260 | 22 | 260 | ermos, profundezas (15–35) | 32 | Bolsa Roubada, 60 ouro, Poção de Cura Pequena (25%) |
| Deserto | Chacal (`jackal`) | variante de Lobo; rápido | 37 | normal | 314 | 37 | 275 | estrada, ermos (25–40) | 12 | Pele de Chacal, 30 ouro |
| Deserto | Aranha das Areias (`sand_spider`) | variante de Aranha | 37 | normal | 193 | 24 | 169 | estrada, ermos (25–40) | 21 | Seda das Areias, 15 ouro |
| Deserto | Esqueleto das Areias (`sand_skeleton`) | variante de Esqueleto | 37 | normal | 443 | 32 | 362 | estrada, ermos, profundezas (25–50) | 11 | Osso Ressecado, 35 ouro |
| Deserto | Orc do Deserto (`desert_orc`) | variante de Orc | 37 | normal | 556 | 45 | 521 | ermos, profundezas, acampamentos (30–50) | 15 | Presa de Orc do Deserto, 63 ouro |
| Deserto | Múmia (`mummy`) | novo | 35 | normal | 540 | 44 | 490 | ermos, profundezas (30–50) | 22 | Bandagens de Múmia, 60 ouro, Poção de Cura (10%) |
| Deserto | Escorpião Gigante (`giant_scorpion`) | novo, ~40 px | 38 | normal | 520 | 46 | 575 | profundezas (39–50) | 2 | Ferrão de Escorpião, 65 ouro, Poção de Vigor (10%) |
| Deserto | Saqueador das Dunas (`nomad_raider`) | novo | 42 | normal | 640 | 52 | 620 | acampamentos (43–50) | 11 | Seda das Dunas, 120 ouro, Poção de Cura (20%) |
| Neve | Lobo da Neve (`snow_wolf`) | variante de Lobo | 55 | normal | 727 | 65 | 636 | estrada, ermos, profundezas (40–70) | 21 | Pele de Lobo da Neve, 43 ouro |
| Neve | Aranha Gélida (`frost_spider`) | variante de Aranha | 55 | normal | 345 | 43 | 302 | estrada, ermos (40–58) | 16 | Seda Gélida, 22 ouro |
| Neve | Slime de Gelo (`ice_slime`) | variante de Slime; translúcido | 55 | normal | 447 | 43 | 298 | estrada, ermos (40–58) | 13 | Gel Congelado (70%), 15 ouro |
| Neve | Esqueleto Gélido (`frost_skeleton`) | variante de Esqueleto | 55 | normal | 791 | 60 | 647 | ermos, profundezas, ruína (46–70) | 36 | Osso Gélido, 49 ouro |
| Neve | Espectro Gélido (`frost_wraith`) | novo; **atira** lança de gelo | 60 | normal | 775 | 77 | 1000 | profundezas, ruína (57–70) | 32 | Essência Gélida, 110 ouro, Poção de Mana (20%) |
| Neve | Troll do Gelo (`ice_troll`) | variante de Troll | 55 | **elite** | 1794 | 117 | 1579 | ermos, profundezas (46–70) | 14 | Couro de Troll do Gelo, 154 ouro |
| Neve | Yeti (`yeti`) | novo, 48 px | 55 | **elite** | 2250 | 117 | 1980 | profundezas (57–70) | 9 | 2 Pelo de Yeti, 120 ouro, Poção de Cura (30%) |
| Cataclismo | Cão Infernal (`hellhound`) | variante de Lobo | 85 | normal | 1358 | 153 | 1188 | passagens, bordas, coração (70–100) | 13 | Couro Infernal, 66 ouro |
| Cataclismo | Esqueleto de Cinzas (`ash_skeleton`) | variante de Esqueleto | 85 | normal | 1626 | 130 | 1330 | passagens, bordas, coração (70–100) | 5 | Osso Carbonizado, 75 ouro |
| Cataclismo | Morcego de Brasa (`ember_bat`) | variante de Morcego | 85 | normal | 390 | 53 | 319 | passagens, bordas (70–88) | 5 | Asa de Brasa (60%), 17 ouro |
| Cataclismo | Slime de Lava (`lava_slime`) | variante de Slime | 85 | normal | 798 | 106 | 532 | passagens, bordas (70–88) | 5 | Gel de Lava (70%), 22 ouro |
| Cataclismo | Troll de Cinzas (`ash_troll`) | variante de Troll das Cavernas | 85 | **elite** | 4921 | 216 | 4258 | bordas, coração (74–100) | 8 | 2 Couro de Troll de Cinzas, 308 ouro |
| Cataclismo | Golem de Magma (`magma_golem`) | novo, 48 px | 85 | **elite** | 4990 | 220 | 4250 | bordas, coração (74–100) | 5 | Núcleo de Magma, 200 ouro, Poção de Cura (30%) |
| Cataclismo | Horror do Vazio (`void_horror`) | novo, 48 px; **atira** magia sombria | 92 | **elite** | 3390 | 212 | 4230 | coração (86–100) | 4 | Tentáculo do Vazio, 220 ouro, Poção de Mana (30%) |

- **Floresta perto da estrada e nos ermos**: os mobs antigos (Rato,
  Morcego, Slime, Aranha, Lobo, Goblin, Goblin Arqueiro); nas
  profundezas, Lobo, Goblins, Orc e Troll junto com a Árvore Apodrecida.
  Orc e Troll também aparecem nas Planícies (ermos/profundezas).
- **Elites** aparecem menos (peso menor na lista). A lista completa, com os
  pesos, é o `biome_mobs` de `data/world_layout.json`.
- Mobs com poucos spawners (Escorpião Gigante, Xamã, Horror do Vazio)
  dependem do sorteio do gerador — ver [Pendências](docs/roadmap_v7.md#status-da-parte-3-2026-12-22).

## Regiões e level dos mobs (v7)

O mundo é dividido em **regiões** (`data/regions.json`): retângulos de
tiles em cada mapa, cada um com nome, bioma, **faixa de level** e **tier
de loot** (1–5). As do mundo (`overworld`, 54 regiões) são **geradas**
pelo `tools/build_overworld.gd` — não edite à mão (ver
[`docs/adding_content.md`](docs/adding_content.md#mundo-grande-overworld-v7-parte-2)):

| Mapa | Regiões (faixa de level · tier) |
|---|---|
| Mundo — Bastião e arredores | Dentro das muralhas (**zona segura**) · Clareira dos Ratos 1–2 · Brejo do Sudoeste 2–3 · Matagal do Oeste 2–3 · Bosque dos Lobos 2–4 · Margem do Sudeste 3–5 · Acampamento Goblin 4–6 · Cemitério Esquecido 4–6 · Covil do Troll 6–8 (tier 2) · resto do bloco da cidade (Arredores) 1–3 — tier 1 salvo indicado |
| Mundo — biomas | por bioma, 3 faixas pela distância da estrada (tabela em [O mapa](#o-mapa)): Floresta tier 1–2, Planícies 2–3, Deserto 3, Neve 4, Cataclismo 5 |
| Mundo — lugares | 21 cidades/vilarejos **seguros** · Ruínas de Valgelo 58–68 (tier 4) · 6 acampamentos tribais (tier 2 na Floresta, 3 no Deserto) · 2 passagens da cratera 70–76 (tier 5) |
| Cripta | Cripta 5–7 · Profundezas 7–9 (tier 2) · Câmara do Guardião 12–14 (tier 3) |
| Caverna | Caverna 12–13 · Salão dos Orcs 13–15 · Galerias do Nordeste 14–15 · Toca do Troll das Cavernas 15–16 (tier 3) · Santuário do Necromante 20–22 (tier 4) |

- **Level do mob**: ao nascer, o spawner sorteia um level na faixa da
  região onde ele está. HP, dano e XP crescem ~5% por level nos níveis
  baixos e bem mais rápido nos altos (um mob nv 60 mata um nv 10 em poucos
  golpes); a velocidade quase não muda. Detalhes da fórmula em
  [`docs/architecture.md`](docs/architecture.md#regiões-e-level-dos-mobs-v7).
- **Aviso vermelho**: entrar numa região cujo level **mínimo** está **4
  ou mais** acima do seu mostra "Região perigosa: <nome> (Nv X–Y)" no
  topo. Não bloqueia — passar correndo por uma área alta é permitido (e
  pode render um item muito forte). A mesma região só avisa de novo após
  60 s.
- **Tier de loot**: cada tier soma ao corpo ouro e uma tabela própria de
  itens (tier 1 = poções e peças simples; tier 4–5 = armaduras/armas das
  dungeons; tier 5 = cataclismo). No loot do tier, mob
  **elite** dá ×2,5 de ouro, +1 sorteio de item e ×3 de chance de
  lendário; **chefe** ×6, +2 sorteios e ×15.

## Itens lendários (v7)

15 itens **únicos** (3 por bioma), com nome e borda **laranja**. Cada um
só existe **uma vez por save**: depois que caiu, não cai de novo (salvo se
o corpo sumir sem você pegar — aí ele volta ao sorteio). Nenhum exige
level. Cada um cai só em regiões do **seu bioma** (a Cripta e a Caverna
usam `loot_biome` floresta). Desde a v7 parte 2 o mundo tem regiões dos
5 biomas, então **todos os 15** podem cair.

| Lendário | Bioma | Slot | Classe | Bônus | Efeitos |
|---|---|---|---|---|---|
| Presa-de-Espinho | Floresta | Arma | Cav., Pal. | Ataque 18 | +20% dano de veneno; 35%: envenena (3/s por 4 s) |
| Arco do Ancião do Bosque | Floresta | Arma | Pal. | Ataque 15 (dist.), Poder mágico 4 | +15% dano de veneno; 30%: lentidão −30% por 2 s |
| Coroa do Druida Esquecido | Floresta | Elmo | Mago | Defesa 3, Poder mágico 5 | Regeneração +1 HP/s e +1 mana/s |
| Cajado do Chamador de Tempestades | Planícies | Arma | Mago | Ataque 3, Poder mágico 17 | +25% dano de raio; 35%: corrente salta para 2 inimigos (50% do dano) |
| Égide da Aurora | Planícies | Escudo | Cav., Pal. | Defesa 8 | Resistência a dano +6%, +0,5 HP/s (cor sagrada) |
| Cota do Corredor do Vento | Planícies | Armadura | Pal. | Defesa 12, Poder mágico 3 | Velocidade +12%, vigor +3/s |
| Cimitarra do Sol Escaldante | Deserto | Arma | Cav. | Ataque 20 | +25% dano de fogo; 40%: queima (5/s por 3 s) |
| Arco da Víbora das Dunas | Deserto | Arma | Pal. | Ataque 17 (dist.), Poder mágico 3 | +20% dano de veneno; 35%: envenena (4/s por 4 s); rouba 4% como vida |
| Manto do Rei das Areias | Deserto | Armadura | Mago | Defesa 7, Poder mágico 9 | +10% dano de fogo; +1,5 mana/s; dano mágico +8% |
| Machado Mordida-de-Gelo | Neve | Arma | Cav. | Ataque 22 | +25% dano de gelo; 50%: lentidão −45% por 2,5 s |
| Cajado do Coração Glacial | Neve | Arma | Mago | Ataque 3, Poder mágico 20 | +25% dano de gelo; 40%: lentidão −40% por 2 s |
| Elmo do Guardião do Inverno | Neve | Elmo | Cav., Pal. | Defesa 6 | Vida máxima +30, resistência a dano +6% |
| Espadão da Queda Estelar | Cataclismo | Arma | Cav. | Ataque 28 | +30% dano de fogo; 50%: queima (8/s por 3 s); rouba 6% como vida; crítico +6% |
| Cajado do Olho do Vazio | Cataclismo | Arma | Mago | Ataque 4, Poder mágico 25 | +30% dano de sombra; 30%: corrente para 3 inimigos (40%); rouba 5% como vida |
| Couraça do Coração da Cratera | Cataclismo | Armadura | todas | Defesa 18, Poder mágico 4 | Resistência a dano +12%, +2 HP/s, vida máxima +40 |

- **Elemental**: dano extra (% do golpe) e cor do elemento no golpe, no
  projétil, na faísca e no número de dano.
- **Queimadura/veneno**: dano por segundo que **ignora a defesa** do alvo.
- **Passivos** (regeneração, velocidade, resistência, vida máxima…) valem
  enquanto o item está equipado. A resistência a dano somada tem teto de
  60%.
- Os efeitos valem no golpe corpo a corpo, nos projéteis (magias e
  flechas) e nas **magias de área** do player.
- A arte (ícone e camada no boneco) foi feita **por código** a partir das
  armas/armaduras existentes, sem gastar gerações.

## Save / Load

- `F5` salva, `F9` carrega. Ao abrir o jogo, se houver save, ele é carregado
  automaticamente.
- Arquivo: `user://save_slot_1.json` — no Windows,
  `%APPDATA%\Godot\app_userdata\TibiaLikeRPG\save_slot_1.json`. É JSON
  legível.
- O save guarda: classe, **aparência** (pele/cabelo/roupa), **mapa atual** e posição (sempre o centro do tile), HP/mana/stamina, XP/level,
  skills, inventário + ouro, equipamento, barra de magias (e, desde a v8,
  o **ataque padrão** escolhido), **talentos e
  pontos livres**, estado de todas as quests, flags, **baús abertos**,
  **chefes derrotados**, (v7) os **lendários já encontrados** e (v7 parte
  2) a **névoa do mapa-múndi** (áreas visitadas, campo `map_fog`). Save
  antigo sem esses campos = nenhum lendário encontrado / nada visitado.
  Lendário que ainda está num corpo (não pego) não conta como encontrado
  no save.
- **Save da cidade antiga (v7 parte 2)**: o mapa `town` foi aposentado e
  a cidade foi colada no mundo nas **mesmas coordenadas**. Ao carregar um
  save antigo (versão 1 ou 2), o jogo troca o mapa para o mundo
  (`overworld`) e mantém a posição; as ervas já colhidas continuam
  colhidas. Ao salvar de novo, o arquivo vira **versão 3**, com o mapa
  `overworld` — que uma versão do jogo anterior à parte 2 não conhece.
  Guarde uma cópia se for voltar de versão.
- **Não** guarda: mobs vivos e corpos (renascem/somem), cooldowns e buffs, e
  itens que estavam no chão (as ervas voltam ao reabrir o jogo).
- Saves antigos (de antes dos talentos) carregam normalmente: você recebe
  os pontos de talento retroativos (level − 1) e começa na cidade; magias
  que vinham de pergaminho saem da barra. Save de antes da v6 (versão 1,
  sem aparência) carrega com as cores padrão.
- Para testar sem tocar neste arquivo: [save
  alternativo](#testar-sem-mexer-no-seu-save).
- Para recomeçar do zero, apague o `save_slot_1.json`.

## Interface (tema medieval)

- **Painéis** (menu de personagem, loja, diálogo, saque, seletor de
  ataque, seleção de classe): fundo de **pergaminho** com moldura de **madeira**,
  botões de madeira, texto cor de tinta, títulos em letra gótica.
- **HUD** (minimapa, tracker, barra de magias): madeira escura
  semitransparente e texto claro, para ler por cima do mapa. Vida e mana
  são **orbes** de vidro com aro de ferro (v8); os tooltips usam o
  pergaminho do tema.
- **Foco do controle**: moldura **dourada** no botão em foco.
- **Fontes**: Jersey 10 (texto, pixel) e Jacquard 24 (títulos), ambas
  SIL OFL 1.1. As setas ▲/▼ da comparação vêm da fonte do sistema.
- **Loja**: cada linha é ícone | nome (cortado com "…" se for longo) +
  preço | botão. Só existe **scroll vertical** (a barra horizontal sumiu).
- Tudo é gerado por script (texturas e tema) — para mudar cores, bordas ou
  fonte, ver [`docs/adding_content.md`](docs/adding_content.md#mudar-o-tema-da-ui-cores-bordas-fonte).

## Visual e créditos

- **Personagens animados** (player, 6 NPCs, 14 mobs e chefes): **arte
  própria gerada no PixelLab** (rodada v5), sheets em `assets/chars/`
  montadas por `tools/build_pixellab.py`. Andam, atacam, conjuram, atiram e
  morrem nas 4 direções. Armas, arcos e escudos do player são pixel art
  desenhada no próprio projeto (`tools/pixellab_held.py`).
- **Ícones de itens e magias** (44 + 17, 32×32): arte própria do PixelLab.
- **Tiles do mapa** (v6): arte própria do PixelLab (7 tilesets + 1 lote
  de objetos), montada no atlas por `tools/build_tiles_v6.py`.
- **Tiles dos biomas** (v7 parte 2): arte própria do PixelLab (15
  tilesets + 1 lote de objetos, 28 gerações contando 3 tilesets
  descartados), montada no atlas `assets/tiles/biome_tiles.png` por
  `tools/build_biome_tiles.py`. O mapa do mundo mistura os dois atlas (a
  cidade e a floresta usam o da v6).
- **Mobs de bioma** (v7 parte 3): 12 mobs novos com arte própria do
  PixelLab (133 gerações; sheets por `tools/build_pixellab.py`, retoques
  por `tools/build_mobs_v7_n2.py`) e 16 variantes recoloridas por código a
  partir das sheets dos mobs da v5/v6 (`tools/build_variants_v7.py`, 0
  gerações). Os ícones dos 28 materiais novos também saíram por código
  (`build_variants_v7.py`, `build_mobs_v7_n2.py`,
  `tools/build_mobs_v7_n1_icons.py`).
- **Criador de personagem** (v6): as cores são trocadas por um shader de
  paleta (`assets/shaders/palette_swap.gdshader`) — nenhuma arte nova.
- **Projéteis e sprites de reserva**: pack **Dungeon Crawl Stone Soup
  (CC0, domínio público)** + alguns desenhos procedurais. Mob novo sem
  sheet usa um sprite estático animado por código (balanço ao andar,
  investida, flash, tombar na morte).
- O antigo LPC (CC-BY-SA) foi **removido** na v5: não há mais assets
  CC-BY-SA no projeto.
- **Efeitos visuais** (`assets/vfx/`) e **texturas da UI**
  (`assets/ui/textures/`): desenhados por script (`tools/build_vfx_textures.py`,
  `tools/build_ui_textures.py`), CC0. **Fontes da UI**: SIL OFL 1.1 (licença
  ao lado de cada fonte em `assets/ui/fonts/`).
- Lista completa de origem de cada arquivo, licenças e como regenerar:
  [`assets/CREDITS.md`](assets/CREDITS.md).
- **Nenhum asset do Tibia** (ou de outro jogo comercial) é usado, nem nada
  com cláusula "não comercial".
- Se faltar o PNG de algo (ex.: mob novo), o jogo usa um retângulo colorido
  no lugar — nada quebra.

## Checagens automáticas

Scripts headless em `tools/` que jogam/inspecionam o jogo sem abrir janela
e saem com código 0 (ok) ou 1 (falhou). Comandos completos, com o
`APPDATA` isolado para **não tocar no seu save**, em
[`docs/adding_content.md`](docs/adding_content.md#rodar-as-validações-headless).
Resultado na entrega da v7 parte 3 e, nas checagens da v8, na entrega dos
agentes da v8 (todas com **0 falhas**):

| Checagem | O que confere | Resultado |
|---|---|---|
| `check_tile_collisions.gd` | NPCs, spawners, baús, escadas e spawn points no centro de tile livre, fora das zonas seguras (mundo, Cripta, Caverna) | 0 problemas |
| `check_paperdoll.gd` | camadas do paper doll de todo item (inclusive lendários) | ok |
| `check_journey_v5.gd` | as 3 classes jogam cidade → Cripta → Caverna, save/load, chefes | 1069 ok |
| `check_appearance_v6.gd` | criador de personagem e save antigo v1 | 171 ok |
| `check_regions_v7.gd` | regiões, level/escala dos mobs, loot por tier, aviso, F11 | 784 ok |
| `check_legendaries_v7.gd` | os 15 lendários: esquema, arte, efeitos, único por save | 406 ok |
| `check_v7_integration.gd` | regiões × lendários no jogo real (drop, corpo, save, magia de área, loja) | 52 ok |
| `check_overworld_v7.gd` | mundo grande: layout, tamanho, atlas, tudo alcançável a pé, regiões cobrindo o mapa, spawners, placas, "Em breve", Cripta/Caverna, migração do save | 197 ok |
| `check_perf_v7.gd` | desempenho num mapa sintético 600 × 450 (tempo de frame andando de ponta a ponta, dormência, índice de regiões, minimapa, mapa-múndi, névoa). **Precisa de `--fixed-fps 60`** | 55 ok |
| `check_mobs_v7_n1.gd` | (v7 parte 3) os 6 mobs novos de floresta, planícies e tribos: dados, nasce pelo spawner, anima nas 4 direções, placa com level, ataca (projétil do xamã), morre, cadáver 1:1, loot com o material | 295 ok |
| `check_mobs_v7_n2.gd` | (v7 parte 3) idem para os 6 de deserto, neve e cataclismo (projéteis do Espectro e do Horror) | 223 ok |
| `check_mobs_v7_v.gd` | (v7 parte 3) as 16 variantes: dados, sheet com a mesma silhueta da base e outras cores, anda, ataca, morre, cadáver, loot | 498 ok |
| `sim_balance_v7.gd` | (v7 parte 3) **simulação** de balanceamento: tabela de cada pool de `biome_mobs` contra cavaleiro e mago do mesmo level e o cataclismo contra player abaixo da faixa; alerta se uma luta do mesmo level for impossível ou se o coração da cratera ficar vencível por um nv 55 | 0 alertas |
| `check_hud_v8.gd` | (v8) orbes de vida/mana, arco de vigor e linha de XP seguem o Stats; level-up = faixa "Nível N" + selo com os pontos, sem janela e sem pausar; selo abre a aba Talentos; nada do HUD se sobrepõe e o minimapa grande não cobre nada (1280×720 e 1920×1080). Sem `--headless` e com `--shots=<pasta>` salva screenshots | ok |
| `check_controls_v8.gd` | (v8) ataque padrão por classe, slot dourado, seletor, save/load e save antigo; Faísca do Vento, Flecha Simples e Golpe; travar mira por `Tab` e `L3` (troca, solta ao morrer/longe/fora da tela, ataques vão no alvo, marcador e placa); input map sem teclas repetidas (ignora `ui_*` e `menu_tab_*`, que só valem com o jogo pausado) | 81 ok |
| `check_menu_v8.gd` | (v8) atalhos abrem o menu na aba certa e fecham; Q/E e LB/RB; Esc/B; pausa; API `CharacterMenu.open_at`; compat dos painéis antigos; inventário (lista, ordenar, filtrar, equipar, usar, soltar, boneco); Skills com valores reais; Missões; loja e saque. Com `--shots=<pasta>` (sem `--headless`) salva um print de cada aba | 119 ok |

O `check_perf_v7.gd` só roda com a opção `--fixed-fps 60` **antes** do
`--script` (sem ela ele recusa e sai com código 1):

```powershell
& $godot --headless --fixed-fps 60 --path . --script res://tools/check_perf_v7.gd -- --save-path=$qa/
```

O `sim_balance_v7.gd` não é uma checagem de regressão comum: ele imprime
uma tabela (golpes para morrer, tempo para matar e **margem** de cada
mob) para você ler ao mexer em stats/levels; só sai com código 1 se algum
limite de sanidade falhar. Como ler a tabela: [`docs/adding_content.md`](docs/adding_content.md#rodar-a-simulação-de-balanceamento-sim_balance_v7gd).

## Estrutura do projeto

```
scenes/          Cenas .tscn (+ scripts de cena: player.gd, main.gd, UI)
  player/        Player (Stats, Inventory, Equipment, SpellCaster, Visual como filhos)
  enemies/       enemy.tscn genérico (vira qualquer mob via mob_id)
  npcs/          npc.tscn genérico
  combat/        projectile.tscn, corpse.tscn
  world/         mapas world_overworld/crypt/cave (o overworld é gerado), TileMaps
                 (*_tiles.tscn; town_tiles = fonte da cidade), spawner, baú, item no chão
  ui/            HUD (orbes hud_orb, linha de XP hud_xp_line), menu de personagem
                 com abas (character_menu, skills_tab, quest_log_tab), minimapa,
                 mapa-múndi (world_map), MapRender, placas, barra de magias, seletor
                 do ataque padrão (attack_picker), inventário, diálogo, loja, loot,
                 árvore de talentos, seleção de classe; helpers UIPause, UIFocus, ItemInfo/ItemDetails/
                 ItemButton/ItemLabel
scripts/
  globals/       Autoloads (GameState, EventBus, *DB, QuestLog, SaveSystem, PerkSystem,
                 LegendaryRegistry, WorldRegions, MapFog) + SpriteLookup
  combat/        Stats, SpellCaster, Projectile, AreaFX, MeleeFX, Corpse, ItemEffects,
                 TargetMarker (marcador da mira travada)
  inventory/     Inventory, Equipment, ItemPickup
  enemies/       Enemy (IA)
  npcs/          NPC
  world/         WorldManager e Grid (autoloads), GridMover, GameMap, MapExit, SafeZone,
                 EnemySpawner, BossBehavior, Chest
  visual/        CharacterVisual (paper doll das sheets PixelLab + fallback) e LpcAppearance
  vfx/           VFX (autoload): efeitos, auras, números de dano, tremor
data/            JSON de conteúdo (items, mobs, spells, perks, quests, dialogues,
                 shops, classes, chests, appearance, vfx, character_options,
                 regions, loot_tiers, world_layout) + debug.json (modo de teste)
assets/          chars/ (sheets PixelLab dos personagens), sprites/ (ícones,
                 projéteis, fallbacks), tiles/ (atlas world_tiles + biome_tiles e
                 fontes PixelLab em src_v6/ e src_biomes/),
                 shaders/ (troca de paleta), ui/ (tema, texturas, fontes),
                 vfx/ (texturas de partícula) e CREDITS.md
tools/           Scripts de geração/validação (sheets PixelLab, correções de sheet,
                 atlas de tiles, TileMaps, dungeons, gerador do mundo
                 build_overworld.gd, colisões/alinhamento, tema da UI, texturas de
                 VFX, paper doll, aparência, jornada, mundo e desempenho headless)
docs/            Documentação
```

Documentação:
- [`docs/architecture.md`](docs/architecture.md) — como o código está organizado e por quê.
- [`docs/adding_content.md`](docs/adding_content.md) — receitas passo a passo
  (itens, mobs, magias, talentos, aparência, mapas/dungeons, baús, quests,
  input, validações).
- [`docs/devlog.md`](docs/devlog.md) — histórico do desenvolvimento e decisões.
- [`docs/roadmap_v8.md`](docs/roadmap_v8.md) — plano e status da v8
  (controles e interface).
- [`docs/roadmap_v7.md`](docs/roadmap_v7.md) — plano da v7 (mundo grande,
  biomas, level por área, lendários) e status das partes 1 a 3
  (rodadas anteriores: [`roadmap_v6.md`](docs/roadmap_v6.md),
  [`roadmap_v5.md`](docs/roadmap_v5.md),
  [`roadmap_v4.md`](docs/roadmap_v4.md),
  [`roadmap_v3.md`](docs/roadmap_v3.md), [`roadmap_v2.md`](docs/roadmap_v2.md)).
- [`assets/CREDITS.md`](assets/CREDITS.md) — origem e licença de cada asset.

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
    - ✅ 10c — Rodada v2: equipamento, magias novas, mobs à distância,
      4 NPCs, cadeia de 5 quests, arte CC0 e TileMap da cidade
    - ✅ 10d — Rodada v3: dungeons (Cripta e Caverna) com chefes e baús,
      arredores da cidade, árvore de talentos, corpos lootáveis, animação
      LPC com paper doll, minimapa/placas/barra de chefe, gamepad
    - ✅ 10e — Rodada v4: movimento em grade de tiles (player e mobs, A*),
      personagens ~1 tile, inventário pausa, foco/scroll da loja no
      controle, tema medieval, descrição e comparação de itens, efeitos
      visuais nas magias, números de dano e tremor de tela
    - ✅ 10f — Rodada v5: arte própria do PixelLab (paper doll do player
      com os 25 equipáveis visíveis, 6 NPCs, 14 mobs/chefes, 61 ícones),
      LPC removido
    - ✅ 10g — Rodada v6: criador de personagem (pele, cabelo, roupa por
      troca de paleta), tiles do mapa PixelLab, armas com ângulo suave,
      escudo de perfil e corda do arco, mobs e ícones corrigidos por código,
      números de dano acima da cabeça, modo de teste (F10)
    - ✅ 10h — Rodada v7, parte 1 (fundação): regiões com faixa de level,
      mob com level próprio e escala por fórmula, loot por tier, aviso de
      região perigosa, F11, 15 lendários únicos com efeitos elementais
    - ✅ 10i — Rodada v7, parte 2 (mundo grande): overworld contínuo
      600 × 450 gerado por script, 5 biomas com cidades, vilarejos,
      acampamentos, estradas e cratera, tiles de bioma PixelLab, spawners
      dormentes, mapa-múndi com névoa, save v3
    - ✅ 10j — Rodada v7, parte 3 (mobs por bioma): 12 mobs novos
      PixelLab e 16 variantes por código, cada bioma com mobs e material
      de loot próprios, `spawn_min` no gerador, simulação de
      balanceamento, modo de teste com godmode (F12) e teleporte
    - ✅ 10k — Rodada v8 (controles e interface): HUD estilo Diablo,
      level-up sem janela, ataque padrão escolhível (Golpe, Flecha
      Simples, Faísca do Vento), travar mira, menu de personagem com abas
      (Inventário em lista com boneco, Talentos, Skills, Mapa, Missões)
    - ⏳ 10l — Rodada v9: personagem sem classe, árvore livre (ver
      `docs/roadmap_v9.md`)
    - ⏳ 10m — Rodada v7, partes 4–5: dungeons por bioma, vida nas
      cidades (ver `docs/roadmap_v7.md`)

## Solução de problemas

- **"Cannot open project"**: confirme que está abrindo o `project.godot`, não a pasta inteira.
- **Tela preta ao rodar**: verifique em *Project → Project Settings →
  Application → Run → Main Scene* se aponta para `res://scenes/main.tscn`.
- **Erro de autoload**: confirme em *Project Settings → Globals → Autoload*
  que `GameState`, `EventBus`, `ItemDB`, `MobDB`, `DialogueDB`, `ShopDB`,
  `QuestDB`, `QuestLog`, `SpellDB`, `PlayerClassDB`, `SaveSystem`,
  `PerkSystem`, `WorldManager`, `Grid`, `VFX`, `LegendaryRegistry`,
  `WorldRegions` e `MapFog` estão registrados.
- **O jogo trava ~3 s ao abrir / ao entrar no mundo** (v7 parte 2): é a
  carga do mapa grande (600 × 450 tiles) no primeiro quadro. Voltar de uma
  dungeon leva ~2 s, escondido pelo escurecer da tela. Conhecido — a
  solução (carregar o mapa em pedaços ou manter o mundo na memória) fica
  para uma próxima parte. Depois de carregado, o jogo roda liso (~120 FPS
  andando no teste).
- **`M` abriu um mapa grande em vez de trocar o minimapa**: desde a v7
  parte 2, `M` é o mapa-múndi e o minimapa é `N`.
- **`L3` não troca mais o minimapa** (v8): `L3` agora trava a mira; o
  minimapa no controle foi para o botão `Share` (botão 15 do Godot). Se o
  seu controle não tem esse botão, use `N` no teclado.
- **Subi de nível e não abriu a janela de talentos** (v8): é de propósito.
  Aparece a faixa "Nível N" e o selo de pontos acima do orbe de vida;
  clique nele ou aperte `P`.
- **Cliquei em cima do orbe / da linha de XP e o personagem não atacou**
  (v8): pendência conhecida — o HUD "segura" o clique ali. Mire fora deles.
- **`E` trocou de aba em vez de interagir**: com o menu aberto, `Q`/`E`
  trocam de aba (o jogo está pausado). Feche o menu (`Esc`) para
  interagir.
- **Item aparece como "outra classe" no inventário** (v8): equipável que a
  sua classe não usa. Vai sumir na v9, quando o personagem deixar de ter
  classe.
- **Meu ataque do clique virou outra coisa**: alguém trocou o [ataque
  padrão](#ataque-padrão). Clique no 1º slot (dourado) da barra e escolha
  de novo. Se o ataque era uma magia de talento e você resetou a árvore,
  ele volta sozinho para o padrão da classe.
- **Escada com grades / "Em breve"**: entrada de dungeon reservada para a
  parte 4. Ainda não tem mapa.
- **Mapa-múndi todo escuro**: é a névoa — só aparece o que você já
  visitou. Save antigo começa sem nada visitado.
- **Rodei `build_overworld.gd` e o mapa mudou / sumiu algo que editei à
  mão**: o gerador sobrescreve `world_overworld.tscn`,
  `overworld_tiles.tscn` e as regiões do mundo em `data/regions.json`.
  Edite `data/world_layout.json` (ou o próprio gerador), não as cenas —
  ver [`docs/adding_content.md`](docs/adding_content.md#mundo-grande-overworld-v7-parte-2).
- **Erros do tema na primeira importação** (`medieval_theme.tres` sem
  textura/fonte) logo depois de clonar: o tema foi lido antes de as
  texturas serem importadas. Rode o import (ou abra o editor) **de novo** —
  na segunda vez some.
- **Menus com cara do tema padrão (cinza)**: confira em *Project Settings →
  GUI → Theme → Custom* se aponta para `res://assets/ui/medieval_theme.tres`.
- **Personagem "preso" sem andar**: o tile da frente está ocupado (parede,
  NPC, baú ou outra criatura) — ele só vira. Diagonal entre duas paredes
  também não passa (não corta quina).
- **Sprites aparecem como retângulos coloridos / personagem sem animação**:
  o Godot ainda não importou os PNGs. Abra o projeto no editor e espere a
  importação terminar (ou rode o import headless — ver `docs/adding_content.md`).
- **Controle não responde**: conecte-o antes de abrir o jogo; no Windows,
  controles Xbox/XInput funcionam direto. Mexa no controle uma vez para a
  mira passar a seguir o analógico.
- **Erros estranhos depois de um `git pull`**: feche o Godot, apague a pasta
  `.godot/` (é só cache) e abra de novo.
- **Save antigo com comportamento estranho**: apague o `save_slot_1.json` e
  comece uma partida nova (ou teste com um [save
  alternativo](#testar-sem-mexer-no-seu-save)).
- **Escolhi uma cor e ela quase não aparece**: a armadura inicial cobre a
  túnica e o elmo/gorro cobre o cabelo; tire a peça no inventário para ver.
  Peças equipadas nunca mudam de cor.
- **Começou com 100000 de ouro / F10 dá ouro / F11 sobe level / F12
  deixa imortal / botão direito no mapa-múndi teleporta**: é o modo de
  teste (`data/debug.json`, `"enabled": true`). Troque para `false`.
- **Morro muito rápido na Neve/Cratera mesmo no level da faixa** (v7
  parte 3): elites (Yeti, Trolls, Golem, Horror do Vazio) são feitos para
  exigir poção/cura; o **mago** é o mais frágil no Cataclismo (pendência
  conhecida). Para só olhar os mobs, use o godmode (F12).
- **Mob com o mesmo nome muito mais forte que o normal**: é o level da
  região (v7). Veja o nível na placa; a sala do chefe e as partes fundas
  das dungeons têm faixa bem mais alta.
- **Nunca cai lendário**: é raro de propósito (0,03% a 1,2% por mob,
  conforme o tier) e cada um só cai uma vez por save, e só no bioma dele.
  Para testar, ver [Testar a
  v7](#testar-a-v7-regiões-aviso-e-lendários).
- **Save sumiu depois de rodar testes**: os testes/validações headless usam
  a mesma pasta `user://` do jogo. Rode-os sempre com `APPDATA` isolado
  (ver [`docs/adding_content.md`](docs/adding_content.md#rodar-as-validações-headless))
  e faça cópia do `save_slot_1.json` se ele for importante.
