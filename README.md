# TibiaLikeRPG

RPG single-player 2D top-down inspirado em Tibia, feito em **Godot 4.6** (GDScript).

**Estado atual (manhã de 2026-12-23, depois da rodada noturna)**: o
personagem **não tem mais classe**. Na criação você distribui **10 pontos
em 10 skills** (Lâminas, Armas Pesadas, Arquearia, Punhos, Defesa,
Furtividade e as magias Elemental, Sombria, Sagrada e Natural); o jogo
mostra a **classe que mais se parece** com a distribuição (16 arquétipos,
só informativo). A **árvore de talentos é livre**: 16 ramos (guerreiro,
cavaleiro, paladino, bárbaro, monge, arqueiro, ladrão, assassino, mago,
mago de batalha, feiticeiro, necromante, bruxo, druida, xamã, curandeiro),
352 nós (v14: árvores maiores, ativas até rank 5) e ~60 habilidades novas — invisibilidade, armadilhas, investida,
encantamentos de arma, invocações, transmutação (lobo, urso, corvo, até
virar o inimigo), portais, maldições, ressurreição… Qualquer item serve
para qualquer personagem. O mundo tem **100 NPCs** e **37 missões**.
Os biomas ganharam **11 dungeons** com chefes e baús, **12 lojas**
novas e **viagem rápida** de carroça e barco. Ver [Testar a
v9](#testar-a-v9-personagem-sem-classe-e-árvore-livre), [Testar a v7 parte
4](#testar-a-v7-parte-4-dungeons-por-bioma) e [Testar a v7 parte
5](#testar-a-v7-parte-5-cidades-lojas-e-viagem). Resumo amigável da noite:
[`docs/resumo_manha.md`](docs/resumo_manha.md).

Você cria o personagem por pontos de skill, caça mobs pelo mundo, saqueia
os corpos, compra equipamento nos NPCs, evolui pela **árvore livre** e
desce em **13 dungeons** com chefes (Cripta, Caverna e as 11 dos biomas).
Todo o conteúdo (itens, mobs, magias, talentos, quests, diálogos, lojas,
arquétipos, baús, aparência, layout do mundo) fica em arquivos JSON em
`data/` — dá pra adicionar coisa nova sem mexer em código (ver
[`docs/adding_content.md`](docs/adding_content.md)).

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

Na **rodada v9** (noite de 2026-12-22) veio o **personagem sem classe**
([Skills e arquétipo](#skills-e-arquétipo-v9), [Árvore
livre](#árvore-de-talentos-livre-v9)); nas **partes 4 e 5 da v7**, as
[dungeons por bioma](#dungeons-e-chefes) e a [vida nas
cidades](#npcs-lojas-e-viagem); e nas **pendências** a carga do mundo
ficou rápida (streaming de tiles e cache), as placas de nome não se
sobrepõem mais, o aviso de perigo some ao entrar na cidade, as fronteiras
entre biomas deixaram de ser "escadinha" e o clique em cima dos orbes
ataca.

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
- A tela inicial de **Reinos Partidos** fica em `scenes/ui/start_menu.tscn`.
- Selecione **Novo jogo** para abrir **Crie seu personagem**, com
  aparência à esquerda, distribuição de skills no meio
  e o resultado (arquétipo, vida/mana/vigor e kit inicial) à direita — ver
  [Criação de personagem](#criação-de-personagem-v9).
- Em **Carregar**, escolha uma partida para voltar ao mapa onde você
  salvou (mundo ou qualquer dungeon). Save antigo **com
  classe** (antes da v9) é **convertido sozinho**: a classe vira pontos de
  skill equivalentes e os pontos de talento voltam para você gastar — ver
  [Save / Load](#save--load).
- **Novo jogo** mantém os arquivos existentes. Escolha um espaço vazio
  ao salvar para manter as partidas separadas.

**O que você vê ao apertar F5** (partida nova):
1. Selecione **Novo jogo**. Distribua os **10 pontos** (máx. 5 por skill) com
   `−`/`+`, ou escolha uma **Sugestão** (um dos 16 arquétipos) para
   preencher sozinho. O botão **"Começar aventura"** só libera com os 10
   pontos gastos (antes ele mostra "Faltam N pontos").
2. O personagem aparece na praça do **Bastião do Carvalho** (a cidade
   inicial, na Floresta). Desde as pendências da v9 a carga do mundo leva
   **menos de 1 s** (antes ~3 s). O boneco vem com o **kit inicial** das 2
   skills mais altas (ex.: Lâminas → espada enferrujada e armadura de
   couro; Arquearia → arco curto e o Disparo; magia → cajado de carvalho,
   gorro de couro e a Faísca do Vento no clique).
3. Os NPCs da cidade (Vendedor, Aldeã, Ferreiro, Curandeira, Guarda,
   Mestre Arcano e, desde a v7 parte 5, o **Cocheiro Tomé**, da carroça).
4. Saindo pelos portões (nas clareiras em volta do Bastião e, mais
   longe, pelo mundo todo): ratos, aranhas, lobos, morcegos, slimes, goblins,
   orcs e trolls animados (andar, atacar, morrer) e, nas dungeons, os
   chefes maiores (~1,5 tile).
5. No inventário (`I`), na loja e na barra de magias, ícones 32×32 novos
   para todos os itens e magias. Equipar uma peça troca o visual na hora.

### Criação de personagem (v9)

A tela (só em partida nova) tem três colunas:

1. **Aparência** (criador da v6, abaixo).
2. **Skills**: as 10 skills com `−`/`+`. São **10 pontos**, no máximo **5
   numa skill**. Passe o mouse no nome para ver o que ela faz. A lista
   **Sugestão** preenche com o perfil de um arquétipo (bom para começar) e
   **Limpar** zera.
3. **Seu estilo**: o **arquétipo** mais parecido (nome, descrição e "Parecido
   com: …" — os 2 seguintes), a vida/mana/vigor do nível 1 e o kit inicial.
   **"Começar aventura"** confirma.

- O arquétipo é **só um nome** (calculado por similaridade de cosseno
  entre os seus pontos e o perfil de cada classe em
  `data/archetypes.json`). Muda conforme você distribui pontos depois,
  na aba **Skills**. Detalhes em [Skills e arquétipo](#skills-e-arquétipo-v9).
- **Kit inicial** (`data/classes.json` → `skill_kits`): a skill mais alta
  dá a arma, o ataque padrão e as magias; a segunda dá peças de
  armadura/escudo/elmo e itens. Todo personagem também começa com a
  **Cura** na barra e 2 Poções de Cura Pequenas.
- **Kit do arquétipo** (v14, `kit` em `data/archetypes.json`): quando o
  arquétipo mostrado é o **Paladino**, ele começa com **Martelo de Ferro**
  (martelo de uma mão) + **Escudo de Madeira** e o **Golpe** como ataque
  padrão, em vez do cajado da skill Sagrada. Os outros arquétipos seguem só
  o kit da skill.
- **Teclado/controle**: setas/d-pad movem o foco entre os botões; Enter/A
  aperta.

**Aparência**: o painel tem três linhas de quadradinhos de cor:

| Linha | Opções | Muda |
|---|---|---|
| Pele | 6 (Pálida, Clara, Oliva, Bronzeada, Morena, Escura) | o corpo |
| Cabelo | 6 (Castanho, Preto, Loiro, Ruivo, Castanho-claro, Grisalho) | o cabelo (aparece quando não há elmo) |
| Roupa | 5 (Linho, Vermelha, Azul, Verde, Preta) | a túnica e a calça iniciais |

- A **prévia** anda e gira nas 4 direções. Marque **"Ver equipamento
  inicial"** para ver o boneco com o kit que sai das suas skills.
- **Teclado/controle**: setas, d-pad ou analógico movem o foco entre os
  quadradinhos; **Enter/Espaço/A** escolhe a cor.
- A cor padrão de cada linha (Clara, Castanho, Linho) é a arte original.
- Itens equipados **não mudam de cor** — só o corpo, o cabelo e a
  túnica/calça. No início a armadura inicial cobre a túnica e o gorro do
  Mago cobre o cabelo, então as cores aparecem pouco até você trocar o
  equipamento.
- A aparência vai no save. Save antigo (de antes da v6) carrega com a
  aparência padrão.

### Testar sem mexer no seu save

Para isolar os três espaços de teste das suas partidas normais, rode o
jogo apontando para outra pasta de save. No PowerShell, na pasta do projeto:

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

### Sons e volume

Abra **Áudio** na tela inicial ou **Esc → Opções → Áudio** durante o jogo.
Use os botões **−** e **+** para ajustar o volume geral, os efeitos,
os menus e o ambiente em passos de 5%. No controle, navegue com o direcional
e confirme com **A**. Em 0%, a categoria fica muda. As preferências são
compartilhadas entre partidas e salvas automaticamente.

Os passos acompanham o contato do pé com o piso e mudam em madeira, gelo,
areia e outras superfícies. Em forma de corvo você ouve as asas. Em forma
de sombra o movimento é silencioso. Inimigos próximos emitem sons próprios
ao perceber você, ao atacar e ao morrer. A ambientação acompanha o bioma, o povoado
ou a masmorra, com transição gradual ao mudar de região. Nos menus, o som
de fundo fica mais baixo. O jogo usa apenas efeitos e ambientes, sem música.

### Modo de teste (ouro e talentos)

Em **Esc → Opções**, você pode ocultar a mira e ajustar o multiplicador
de XP de **0,25× a 10×**. Sem a mira, o cursor normal continua disponível.
O padrão de **0,5×** reduz pela metade o XP de combate e missões. Selecione
**1×** para voltar ao ritmo anterior. Essas preferências são compartilhadas
entre partidas e ficam em `user://options.cfg`.

Quando o modo de teste está ativo, o mesmo menu permite ligar o **Godmode**
e abrir **Recursos de teste** para adicionar ouro, pontos de skill, pontos
de talento, níveis ou itens lendários. Os níveis concedidos manualmente
independem do multiplicador. Os recursos entram no próximo salvamento.

Configuração do modo de teste em `data/debug.json`

```json
{
	"enabled": true,
	"f10_gold": 10000,
	"f10_perk_points": 10,
	"f11_levels": 5
}
```

- Mesmo com `enabled: true`, toda **partida nova** começa sem ouro ou
  pontos de teste. Os 10 pontos da criação continuam disponíveis para
  distribuir. Partidas salvas mantêm os recursos que já tinham.
- **F10** (durante o jogo) dá mais `f10_gold` de ouro e `f10_perk_points`
  pontos, a qualquer momento — inclusive num save que já existia. Aparece
  um aviso "Modo de teste: +… ouro, +… pontos de talento".
- **F11** (v7) sobe **`f11_levels` níveis** do player de uma vez (dá
  exatamente o XP que falta, então é igual a upar caçando: máximos sobem,
  barras enchem e cada nível dá 2 pontos de talento). Aviso: "Modo de
  teste: +5 níveis — agora você é nível N". Serve para testar áreas de
  level alto (Caverna nv 12–22) sem farmar. Desde a v9 cada nível também
  dá **1 ponto de skill**.
- **F8** (v7 parte 5) põe na mochila os **15 lendários** de uma vez (só os
  que você ainda não tem; precisa de 15 espaços livres; apertar de novo não
  duplica) e marca todos como encontrados.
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
5. **Lendários**. Só chefes podem derrubá-los. Na Cripta, o chefe tem
   3% de chance antes do bônus de nível. Três baús de exploração em áreas
   avançadas também concedem um lendário disponível do bioma. Para testar
   o equipamento, use **Esc → Opções → Recursos de teste**. Para validar
   o sorteio de chefes, rode `check_v7_integration.gd`. Com um lendário
   equipado, o arco do golpe, o projétil e o número de dano saem **na cor
   do elemento**; no inventário o nome e a borda do slot ficam
   **laranja**; o tooltip lista os efeitos (◆) e "Único"; no chão ele
   brilha. Como cada lendário é único por save, depois de cair os 3 da
   floresta não cai mais nenhum de floresta naquele save.

### Testar a v7 parte 2 (mundo grande)

Faça **uma cópia do seu `save_slot_1.json`** antes (o save é convertido
para a versão nova ao salvar) ou use um [save
alternativo](#testar-sem-mexer-no-seu-save). Modo de teste ligado ajuda.
Roteiro:

1. **Carregar**: desde as pendências da v9 o mundo abre em **~0,4 s**
   (~0,85 s na 1ª vez depois de regerar o mapa) e a volta de uma dungeon
   leva ~0,3 s (antes ~3 s e ~2 s).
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
10. **Entradas de dungeon**: as 11 escadas espalhadas pelos biomas
	(que na parte 2 mostravam "Em breve") **abriram na parte 4** — ver
	[Testar a v7 parte 4](#testar-a-v7-parte-4-dungeons-por-bioma). A
	Cripta e a Caverna funcionam como antes.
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

### Testar a v9 (personagem sem classe e árvore livre)

Use um [save alternativo](#testar-sem-mexer-no-seu-save) **vazio** (para
cair na tela de criação) e o [modo de teste](#modo-de-teste-ouro-e-talentos)
ligado. Roteiro:

1. **Criação**: aperte F5 no editor. Na coluna do meio, clique `+` em
   duas ou três skills e veja o **arquétipo** mudar à direita ("Seu
   estilo"). Teste a lista **Sugestão** (ex.: Druida, Assassino) e o
   **Limpar**. Marque "Ver equipamento inicial" para ver o kit no boneco.
   Com os 10 pontos gastos, clique **"Começar aventura"**.
2. **Kit**: abra o inventário (`I`) — a arma e as peças vêm das 2 skills
   mais altas. Nenhum item mostra mais "outra classe": qualquer um equipa,
   e o tooltip diz **"Escala com: <skill>"**.
3. **Subir de nível**: aperte **F11** (5 níveis). O **selo** acima do
   orbe de vida mostra o número de **pontos de talento** e uma **bolinha
   azul** quando há **pontos de skill**. Clique nele (ou `P`).
4. **Aba Skills** (troque de aba com `Q`/`E`): as 10 skills com nível/teto
   (100), o que cada uma afeta, o multiplicador atual e o botão **`+`** para
   gastar um ponto. No topo, os pontos livres e o arquétipo atual (com o
   "por quê" e os parecidos).
5. **Árvore livre** (aba Talentos, `P`): à esquerda os **16 ramos** em 2
   colunas (ícone/cor da skill e pontos gastos); no meio o quadro da
   árvore (arraste para mover, roda para zoom — ver [Árvore de talentos
   livre](#árvore-de-talentos-livre-v9)). Use a **busca** (ex.:
   digite "portal") e o **filtro por skill**. Dentro do ramo, o nó de
   baixo precisa do de cima; entre ramos é livre. Com o F10 (+10 pontos)
   compre, por exemplo:
   - **Ladrão → Ágil → Furto → Sumir**: fica invisível, os mobs param de
	 perseguir; o 1º golpe ao sair causa +60%.
   - **Druida → Chamar Lobo / Forma de Lobo**: um lobo aliado segue e ataca
	 o seu alvo; a forma muda o boneco (tint/escala).
   - **Feiticeiro → Mimetismo**: com a mira travada (`Tab`) num mob, vira
	 ele e herda o ataque.
   - **Curandeiro → Portal**: abre a lista de cidades/vilarejos já
	 visitados; escolha um e vá. Com **Portal de Volta**, fica um portal
	 para retornar ao ponto de partida por 60 s.
   - **Curandeiro → Ressurreição**: ao morrer, volta com parte da vida
	 (1× a cada 5 min).
   - **Arqueiro → Disparo Múltiplo / Chuva de Flechas**, **Bárbaro →
	 Turbilhão / Salto Esmagador**, **Cavaleiro → Provocação**, **Necromante
	 → Erguer Esqueleto**, **Bruxo → Maldição da Fraqueza**, **Mago de
	 Batalha → Escudo de Mana**…
   A habilidade comprada vai para o 1º slot vazio da barra (ou pede um
   slot). Os passivos mostram o efeito em português ("+2 s de
   invisibilidade", "+1 invocação simultânea").
6. **Testar contra mobs**: saia da cidade (ou teleporte com o mapa) e use
   as habilidades. **F12** (godmode) ajuda a ver tudo sem morrer; desligue
   para sentir a força real.
7. **Reset**: o botão de resetar na aba Talentos (confirmação dupla) ou o
   Mestre Arcano devolvem os pontos de talento por ouro.
8. **Save antigo** (com classe): faça uma **cópia** do seu
   `save_slot_1.json`, aponte o [save alternativo](#testar-sem-mexer-no-seu-save)
   para a cópia e abra. O Cavaleiro vira Lâminas 3/Defesa 5/Pesadas 2, o
   Mago Elemental 5/Sagrada 4/Defesa 1, o Paladino Arquearia 4/Sagrada
   3/Defesa 3 (a conversão do save antigo não mudou na v14); você ganha **1 ponto de skill livre por nível** e todos os
   pontos de talento voltam. Inventário e equipamento ficam. ⚠️ O
   personagem começa **com pouca vida** até você gastar os pontos (ver
   [Solução de problemas](#solução-de-problemas)).

### Testar a v7 parte 4 (dungeons por bioma)

Modo de teste ligado, save alternativo. As 11 entradas (escadas) ficam
no mundo; o ícone **roxo** no mapa-múndi marca as já visitadas. Para
chegar rápido, **teleporte** (botão direito no mapa-múndi; o aviso mostra a
célula) para perto da entrada da tabela de [Dungeons e
chefes](#dungeons-e-chefes) e use **F11** até perto da faixa (ou **F12**).

1. Na escada, `E` → "E para entrar em <dungeon>". A tela escurece e o nome
   aparece no topo.
2. Dentro: salas e corredores com os **mobs do bioma**; a faixa de level
   sobe nas partes fundas. Passe o mouse nos mobs para ver o level.
3. **Chefe** na última sala: barra de vida grande no topo, fúria com
   pouca vida e lacaios. Ex.: na **Caverna do Wyrm Branco** (Neve), o
   **Wyrm Branco** é a única arte nova da noite (PixelLab).
4. **Baú** ao lado do chefe (`E`): abre uma vez por save; o conteúdo
   depende do tier (o do **Cataclismo** é o melhor) e do seu **arquétipo**
   (ver [Baús](#baús)).
5. **Escada de saída** na sala do chefe (ou a da entrada) volta para a
   frente da entrada no mundo.
6. Morrer dentro manda de volta para a cidade, como na Cripta.

### Testar a v7 parte 5 (cidades, lojas e viagem)

1. **NPCs**: vá até Altarrubra (teleporte para a célula ~220, −5) ou
   qualquer vilarejo. Há ferreiros, boticários, taverneiros, guardas,
   mercadores e cocheiros com falas locais (`E` para falar).
2. **Lojas**: cada cidade grande tem 2 lojas (forja + poções/magia) e cada
   vilarejo uma barraca por bioma; quanto mais longe do Bastião, itens
   mais fortes.
3. **Vender lendário**: aperte **F8** (15 lendários na mochila), abra uma
   loja e tente vender um: aparece a caixa **"Vender X?"** — `Esc`/`B`
   cancela.
4. **Carroça**: fale com o **Cocheiro Tomé** (Bastião, perto do portão
   leste) → "Quero viajar de carroça." → lista de cidades com o preço (por
   distância). Só aparecem cidades **já visitadas** (a névoa do mapa
   conta). Escolha, a tela escurece e você chega ao cocheiro de lá.
5. **Barco**: no **Porto da Bruma**, o **Barqueiro Tobias** leva à
   **Enseada do Sol Poente** (Deserto, sempre aberta) e ao **Cabo Gelado**
   (Neve, depois de visitado).

### Testar as pendências (noite da v9)

1. **Carga**: F5 — o mundo aparece quase na hora; entre e saia de uma
   dungeon (troca ~0,3 s). A 1ª carga depois de regerar o mapa é um pouco
   mais lenta (monta o cache em `user://cache`).
2. **Placas**: num grupo de mobs (acampamento tribal), as placas se
   empilham sem se cobrir (no máx. 3 andares); a do alvo travado (`Tab`)
   fica sempre visível.
3. **Aviso de perigo**: com nv baixo, entre numa área alta e volte para a
   cidade — o aviso vermelho some na hora.
4. **Fronteiras de bioma**: ande da Floresta para a Neve ou o Deserto — a
   borda é ondulada/pontilhada, sem "escadinha".
5. **Xamã Presa-Rubra**: a bola de fogo é laranja (igual ao rastro).
6. **Clique no HUD**: clicar em cima de um orbe ou da linha de XP ataca;
   o resumo (nível, XP, vida, vigor, mana) está no tooltip do **selo de
   nível**.

## Controles

### Teclado e mouse

| Tecla | Ação |
|---|---|
| `W A S D` ou setas | Andar tile a tile (segurar = anda sem parar; duas teclas juntas = diagonal) |
| `Mouse esquerdo` (segurar) | **Ataque padrão** na direção da mira (Golpe, Soco, Flecha Simples ou Faísca do Vento conforme o kit — trocável, ver [Ataque padrão](#ataque-padrão)). Desde a v9 funciona também com o mouse em cima dos orbes/linha de XP |
| `Mouse esquerdo` em cima de um corpo/NPC/baú próximo | Interage com ele (em vez de atacar) |
| `Mouse esquerdo` no 1º slot da barra (moldura dourada) | Escolher o ataque padrão |
| `1` `2` `3` `4` `5` | Lançar a magia/habilidade do slot correspondente da barra inferior |
| `Q` / `R` | **Poção rápida** 1 / 2 (v13). Padrão: melhor poção de vida / de mana da mochila; para escolher, selecione a poção no inventário e aperte "Atalho 1" ou "Atalho 2". Recarga de 1 s compartilhada; também dá para clicar no slot da barra |
| `Tab` | **Travar mira** no inimigo mais perto da mira; de novo = próximo alvo; sem mais alvos = solta (v8). Habilidades "no ponto mirado" (Mimetismo, maldições, armadilhas…) miram o alvo travado |
| `E` | Interagir com o que estiver mais perto, num dos 8 tiles em volta: NPC (inclusive cocheiro/barqueiro → viagem), corpo, baú ou escada (entrar/sair de dungeon) |
| `I` | Abrir/fechar o [menu de personagem](#menu-de-personagem-abas) na aba **Inventário** (o jogo **pausa** enquanto o menu está aberto) |
| `P` | Menu na aba **Talentos** (árvore livre) |
| `M` | Menu na aba **Mapa** (mapa-múndi — controles logo abaixo) |
| `Q` / `E` (com o menu aberto) | Aba anterior / próxima (Inventário, Talentos, **Skills**, Mapa, Missões) |
| `N` | Minimapa: pequeno → mapa grande → oculto → pequeno… (era `M` até a v7 parte 1) |
| `Esc` | Fechar o painel aberto (menu, loja, diálogo, loot, seletor de ataque, seletor de portal, caixa de confirmação) |
| `Esc` | Abre a pausa durante o jogo ou volta no menu |
| `F5` | Salva no espaço ativo ou abre a escolha de espaço no primeiro save |
| `F9` | Carrega o espaço ativo ou abre a lista de partidas |
| `F8` | Só com o [modo de teste](#modo-de-teste-ouro-e-talentos) ligado: os 15 lendários na mochila (v7 parte 5) |
| `F10` | Só com o modo de teste ligado: +ouro e +pontos de talento |
| `F11` | Só com o modo de teste ligado: sobe `f11_levels` níveis (padrão 5); cada nível = +2 pontos de talento e +1 de skill |
| `F12` | Só com o modo de teste ligado: godmode (imortal, mana/vigor infinitos, mata com 1 golpe) |
| Botão direito / `T` no mapa-múndi | Só com o modo de teste ligado: teleporte (vai para o chão livre mais perto; aviso "Teleporte: célula (x, y)") |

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
| Analógico esquerdo | Andar tile a tile (vira uma das 8 direções). **Desde a v13 o d-pad não anda**: ele é das poções |
| Analógico direito | Mirar (a crosshair segue). Solto, a mira continua na última direção por ~0,6 s e depois segue a direção do movimento |
| `RT` (gatilho direito, segurar) | **Ataque padrão** (o mesmo do clique esquerdo) |
| `X` / `Y` / `LT` / `LB` / `RB` | Magias dos slots 1 / 2 / 3 / 4 / 5 (`B` fica só para fechar/cancelar) |
| D-pad `←` / `→` | **Poção rápida** 1 / 2 (v13; nos selos da barra aparecem como `D<` / `D>`) |
| `L3` (apertar o analógico esquerdo) | **Travar mira** (v8): trava no inimigo mais perto do ponto à frente da mira; de novo = próximo; sem mais = solta |
| `A` | Interagir (NPC, corpo, baú, escada) |
| `Back` (Select/View) | Menu na aba **Inventário** |
| `Start` (Menu) | Menu na aba **Talentos** |
| `R3` (apertar o analógico direito) | Menu na aba **Mapa** |
| `LB` / `RB` (com o menu aberto) | Aba anterior / próxima |
| `Share` (botão 15 do Godot; Xbox Series: Share, PS5: microfone) | Minimapa (alterna os modos). **Mudou na v8**: era `L3`, que agora trava a mira |

Dentro dos painéis (menu, loja, diálogo, loot, seletor de ataque):
**d-pad/analógico esquerdo** move o foco entre os botões (o botão em foco ganha uma
moldura dourada), **A** confirma e **B** fecha/cancela. Todos esses painéis
pausam o jogo. Na loja e no saque, depois de comprar/vender/pegar o foco
continua no mesmo item (ou passa pro vizinho, se o item acabou). O botão
**Partidas** abre a pausa. Os atalhos rápidos F5/F9 são do teclado.

No inventário, na loja e no saque, mova o **analógico direito para cima ou
para baixo** para rolar a descrição e a comparação do item no painel à direita.
A seleção permanece na lista. Ao trocar de item, a descrição volta ao início.

Botões próprios de cada aba do menu:

| Aba | Botões |
|---|---|
| Inventário | `A` = ação principal (usar, equipar, desequipar), `X` (2 vezes) = soltar, `Y` = trocar a ordenação |
| Talentos | d-pad navega entre ramos e nós (← da coluna da esquerda volta ao ramo, ↓ do fim da árvore desce para a barra); `A` compra o talento em foco; **analógico direito** move o quadro da árvore, `LT`/`RT` zoom, `L3` visão geral; `Y` troca o filtro de skill; botão **"Ataque: …"** abre o seletor do ataque padrão (é o caminho do controle — o slot dourado da barra só abre com o mouse); `B` no modo "escolher slot" só cancela o modo |
| Mapa | d-pad/analógico esquerdo movem a vista, **analógico direito para cima/baixo = zoom** (até a v7 era `LB`/`RB`, que agora trocam de aba), `A` ou `X` centraliza; `B` ou `R3` fecha |
| Skills | d-pad navega; `A` no botão `+` gasta um ponto de skill (v9) |
| Missões | D-pad navega. A destaca a missão no mapa e no minimapa. |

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

## Skills e arquétipo (v9)

Desde a v9 **não existe classe**. Todo personagem parte da mesma base
(`adventurer` em `data/classes.json`: 60 de vida, 30 de mana, 50 de vigor
no nível 1; +3/+3/+2 por nível) e o que muda são as **10 skills**
(`Stats.SKILL_IDS` em `scripts/combat/stats.gd`):

| Skill (`id`) | Afeta | Cresce por ponto (vida / mana / vigor) |
|---|---|---|
| Lâminas (`blades`) | espadas, adagas, cimitarras; +0,2% de crítico/ponto | 6 / 1 / 6 |
| Armas Pesadas (`heavy`) | machados, maças, montantes | 7 / 0 / 8 |
| Arquearia (`archery`) | arcos e flechas | 3 / 2 / 5 |
| Punhos (`unarmed`) | desarmado e manoplas | 6 / 2 / 6 |
| Defesa (`defense`) | defesa do equipamento (+2%/ponto) e vida | 9 / 0 / 5 |
| Furtividade (`stealth`) | +0,5% de crítico e +0,3% de velocidade/ponto | 3 / 1 / 6 |
| Magia Elemental (`elemental`) | fogo, gelo, raio | 2 / 10 / 1 |
| Magia Sombria (`shadow`) | necromancia, maldições, dreno | 2 / 10 / 1 |
| Magia Sagrada (`holy`) | cura, luz, proteção | 2 / 8 / 1 |
| Magia Natural (`nature`) | natureza, espíritos, invocações, veneno | 3 / 8 / 1 |

**Fórmulas** (uma só para tudo, em `stats.gd`):

- **Dano/efeito**: `skill_mult = 1 + 5% × pontos` (5 pontos = ×1,25; 20 =
  ×2; teto **100** = ×6). Vale para a arma (cada arma tem `equip.skill`:
  espada → Lâminas, machado → Pesadas, arco → Arquearia, cajado → a magia
  dele) e para cada magia/habilidade (campo `skill`).
- **Defesa**: a defesa do equipamento × `1 + 2% × pontos` (`defense_mult`).
- **Curas**: × `1 + 2,5% × pontos` (`heal_mult`, metade do dano).
- **Regeneração**: +0,15 de mana/s por ponto mágico (teto +8) e +0,8 de
  vigor/s por ponto físico (teto +24).
- Crítico das skills tem teto de 25%; velocidade, 15%.

**Pontos**: **10 na criação** (máx. 5 numa skill) e **+1 por nível**
(junto com +2 de talento). A skill **não sobe mais pelo uso** (o
"skill-up" da v1–v8 acabou). Gaste na aba **Skills** do menu (botão `+`).
Não há reset de skill.

**Arquétipo**: a "classe" que aparece na criação e na aba Skills é a mais
parecida com a sua distribuição (similaridade de cosseno contra o perfil
de `data/archetypes.json`). É **só um nome** — com uma exceção conhecida:
o conteúdo dos baús escolhe a variante (cavaleiro/mago/paladino) pelo
arquétipo (ver [Baús](#baús)). Os 16:

| Arquétipo | Perfil (skills de peso) |
|---|---|
| Arqueiro | Arquearia 5, Furtividade 2, Natural 2, Defesa 1 |
| Ladrão | Furtividade 5, Lâminas 2, Arquearia 2, Punhos 1 |
| Assassino | Lâminas 4, Furtividade 4, Sombria 2 |
| Mago | Elemental 5, Sagrada 4, Defesa 1 |
| Mago de Batalha | Elemental 4, Lâminas 3, Defesa 3 |
| Necromante | Sombria 5, Natural 3, Defesa 2 |
| Bruxo | Sombria 5, Elemental 3, Furtividade 2 |
| Feiticeiro | Elemental 5, Sombria 3, Natural 2 |
| Guerreiro | Lâminas 4, Pesadas 3, Defesa 3 |
| Cavaleiro | Defesa 5, Lâminas 3, Pesadas 2 |
| Paladino | Sagrada 4, Pesadas 3, Defesa 3 (v14: martelo, escudo e luz) |
| Bárbaro | Pesadas 5, Punhos 2, Defesa 2, Natural 1 |
| Monge | Punhos 5, Sagrada 2, Furtividade 2, Defesa 1 |
| Druida | Natural 5, Elemental 3, Sagrada 2 |
| Xamã | Natural 4, Sombria 2, Elemental 2, Pesadas 2 |
| Curandeiro | Sagrada 5, Natural 3, Defesa 2 |

XP para o próximo level = `level × 100`. Os valores de XP de inimigos e
missões nas tabelas são os valores base. Com o padrão de 0,5×, dois inimigos
de 25 XP rendem 25 XP no total. O jogo guarda as frações de XP no save.
Ao subir de level, vida/mana/vigor
máximos crescem, as barras **enchem** e você ganha **2 pontos de talento e
1 de skill**. Desde a v8 isso não abre janela: aparece a faixa **"Nível
N"** no alto da tela (some sozinha em ~3 s) e o **selo de pontos** fica
pulsando acima do orbe de vida (número = talentos; bolinha azul = skills)
até você gastar os pontos (ver [HUD](#hud)).

## Árvore de talentos livre (v9)

É **a forma de ganhar magias e habilidades novas**. Desde a v9 a árvore é
**livre**: os **16 ramos** (um por arquétipo) estão disponíveis para
qualquer personagem, e um ponto vale em qualquer ramo. Dados em
`data/perks/physical.json` (8 ramos físicos) e `data/perks/arcane.json`
(8 ramos mágicos) — **22 nós por ramo, 352 no total** desde a v14; as
habilidades ficam em `data/spells/physical.json` e
`data/spells/arcane.json`. O antigo `data/perks.json` (árvores
knight/mage/paladin) está vazio (`{}`).

**Árvores maiores (v14).** Cada talento pesa menos e a árvore tem mais
escolhas:

- **2 pontos por nível** (antes 1).
- **Passivas mais fracas**: cerca de metade do valor por rank de antes, com
  3 a 5 ranks (ex.: Maestria em Armas +2% de dano corpo a corpo por rank,
  até 5). Bônus "inteiros" (armadilha, invocação, salto da corrente…) dão
  **+1 a cada 2 ranks**.
- **Ativas até rank 5**: o rank 1 (2 pontos) ensina a habilidade; cada rank
  a mais (2 pontos cada) aumenta o **poder** (dano, cura, escudo, buffs),
  às vezes a **duração**, e reduz a **recarga** — o quanto aparece no texto
  do nó (ex.: "+10% de poder, -3% de recarga").
- **Mais espaçadas**: entre duas ativas no caminho há 2 ou 3 passivas.
- **Camadas** (como no Diablo 4): **Básico** (linhas 0–3), **Núcleo**
  (4–7, pede 6 pontos gastos no ramo), **Avançado** (8–11, 12 pontos),
  **Mestre** (12–15, 20 pontos) e **Supremo** (16–17, 30 pontos). Os
  pontos contam por ramo: gastar no Mago não abre camadas do Guerreiro.
- Completar um ramo inteiro custa ~110–125 pontos (nível ~60 num ramo só):
  no meio do jogo você escolhe o que aprofundar.
- Os dados são gerados por `tools/build_perks_v14.py` (edite lá e rode
  `python tools/build_perks_v14.py`).
- Save antigo: ao carregar, **todos os pontos voltam** (2 por nível), as
  magias de talento saem da barra e aparece o aviso "As árvores de
  talentos foram refeitas: seus pontos foram devolvidos.".

**Como funciona**

1. Cada level acima do 1 dá **2 pontos**. Os pontos ficam guardados.
2. A árvore é a aba **Talentos** do [menu de
   personagem](#menu-de-personagem-abas): **`P`**, **`Start`** ou clique no
   selo de pontos. A aba mostra "Talentos (N)" com pontos livres.
3. **À esquerda**, os 16 ramos ("brasões") em 2 colunas, cada um com o
   ícone/cor da skill, os pontos gastos e **5 losangos** = camadas já
   liberadas naquele ramo. **Busca** por nome e **filtro por skill** no
   topo, junto com os **pontos livres** e o **Resetar**.
   **No meio, o quadro da árvore** (v14, no espírito do Diablo 4): um
   painel de pedra escura com o ramo inteiro, de cima (Básico) para baixo
   (Supremo):
   - cada **camada** é uma faixa com o nome (I · BÁSICO, II · NÚCLEO…) e,
	 à direita, "Gaste N pts nesta árvore · x/N" com cadeado e barrinha de
	 progresso; a camada travada fica sombreada. No topo do quadro: nome
	 do ramo, pontos gastos, skill e "Próxima camada: faltam N pts";
   - **ativas** = hexágonos grandes com o ícone da magia; **passivas** =
	 círculos menores com o ícone do efeito (poção de vida = HP, escudo =
	 defesa…); **Supremo** = círculo com anel e pontas. O rank ("2/5")
	 fica numa plaquinha embaixo do nó e o nome logo abaixo;
   - **linhas** ligam cada nó ao requisito e acendem em dourado quando o
	 requisito foi comprado.
   - **Mover o quadro**: arraste com o mouse (fora dos nós) ou use o
	 **analógico direito**. **Zoom**: roda do mouse, `+`/`-` ou `LT`/`RT`;
	 **`L3`** alterna visão geral e zoom normal. Andar pelos nós com as
	 setas/d-pad leva o quadro junto (o nó em foco nunca fica escondido).
   **À direita**, o painel de detalhes do nó em foco: ícone, tipo e
   camada, losangos do rank, custo, **efeito no rank atual e no próximo**
   (ativas: poder, recarga e duração do rank; passivas: o bônus somado),
   "Escala com: …", requisitos (verde = ok, vermelho = falta), o portão
   da camada e o motivo de bloqueio, mais **Comprar** e **Colocar na
   barra**.
4. **Dentro do ramo** o nó precisa do anterior (`requires`), do level
   mínimo e dos pontos gastos no ramo para a camada dele (v14); **entre
   ramos** é livre (dá para misturar Ladrão + Necromante).
5. Tipos de nó:
   - **Ativo** (hexágono): ensina uma habilidade. Ela vai para o 1º slot
	 vazio da barra; com a barra (5 slots) cheia, a árvore pede o slot.
	 Ranks 2–5 deixam a habilidade mais forte (o tooltip do slot na barra
	 mostra o rank, o poder e a recarga reais).
   - **Passivo** (círculo): bônus permanente, com vários ranks. O
	 texto do efeito sai em português (ex.: "+2 s de invisibilidade",
	 "+1 invocação simultânea", "ressurreição própria (1× a cada 5 min)").
6. Cores do nó: **dourado com brilho** = no máximo, **âmbar** = parcial,
   **verde com brilho** = dá pra comprar, **pedra clara** = liberado sem
   pontos, **cinza** = bloqueado (requisito, nível ou camada). Nomes
   longos encolhem a fonte; o nome inteiro está no painel de detalhes.
7. No rodapé, a **barra de magias** (trocar slots, "+ Nome" para pôr na
   barra) e o botão **"Ataque: …"** do [ataque padrão](#ataque-padrão).

**Reset**: o botão de resetar na própria aba (confirmação dupla) ou o
**Mestre Arcano** fazem você esquecer todos os talentos por
`max(100, level × 40)` de ouro. Todos os pontos voltam.

**Ramos e habilidades ativas** (os passivos estão na própria árvore):

| Ramo | Skill principal | Habilidades ativas |
|---|---|---|
| Guerreiro | Lâminas | Investida, Lâmina Flamejante, Contra-ataque, Golpe Executor |
| Cavaleiro | Defesa | Provocação, Golpe de Escudo, Muralha de Escudo |
| Paladino | Sagrada | Arma Consagrada, Martelo da Justiça, Aura de Devoção, Escudo Divino |
| Bárbaro | Pesadas | Grito Bárbaro, Turbilhão, Salto Esmagador, Fúria Sangrenta |
| Monge | Punhos | Rajada de Golpes, Passo do Vento, Punhos do Trovão, Palma Refletora |
| Arqueiro | Arquearia | Disparo Múltiplo, Armadilha de Laço, Chuva de Flechas, Flechas Congelantes |
| Ladrão | Furtividade | Furto, Sumir (invisibilidade), Lâmina Envenenada, Estrepes |
| Assassino | Furtividade/Lâminas | Golpe pelas Costas, Passo Sombrio, Hemorragia, Lâmina Sombria |
| Mago | Elemental | Seta de Fogo, Lança de Gelo, Meteoro, Forma Ígnea |
| Mago de Batalha | Elemental | Golpe Arcano, Escudo de Mana, Lâmina Encantada, Armas Espectrais |
| Feiticeiro | Elemental | Corrente de Raios, Mimetismo (vira o inimigo), Explosão em Cadeia, Forma de Gárgula |
| Necromante | Sombria | Erguer Esqueleto, Dreno de Vida, Invocar Espectro |
| Bruxo | Sombria | Maldição da Fraqueza, Roubo de Mana, Maldição da Lentidão, Forma de Sombra |
| Druida | Natural | Chamar Lobo, Forma de Lobo, Forma de Urso, Chamar Urso |
| Xamã | Natural | Totem da Tempestade, Chamado do Trovão, Forma de Corvo, Revoada de Corvos |
| Curandeiro | Sagrada | Círculo de Cura, Renovar, Portal (+ Portal de Volta e Ressurreição nos passivos) |

Mecânicas novas (scripts em `scripts/abilities/`):

- **Invisibilidade** (Sumir): os mobs perdem o aggro por alguns segundos;
  atacar ou usar outra habilidade revela, e o 1º golpe sai mais forte.
- **Encantamento de arma** (fogo, gelo, raio, veneno, **sangue** = roubo
  de vida/sangramento, sagrado, sombra): buff temporário que usa os mesmos
  efeitos dos lendários.
- **Armadilhas** (laço, estrepes), **investida/salto/piscar/passo
  sombrio** na grade, **giro**, **disparo múltiplo** e **chuva de
  flechas**, **provocação** (o mob persegue você mesmo fora do aggro),
  **contra-ataque/aparar**, gritos e auras.
- **Invocações** (`scripts/allies/ally.gd`): esqueleto, espectro, lobo,
  urso, corvos, totem, armas espectrais. Seguem você, atacam o seu alvo
  (ou o travado), nunca ferem você, somem ao trocar de mapa. Limite geral
  de **4** aliados ao mesmo tempo (passivos aumentam o limite do ramo até
  esse teto).
- **Transmutação**: animais (lobo, urso, corvo), outras (sombra
  intangível, gárgula de pedra, elemental de fogo) e **Mimetismo** (vira o
  mob alvo e herda o ataque). O visual é o mesmo sprite com tint/escala ou
  o sprite do mob — 0 arte nova.
- **Portal**: lista as cidades/vilarejos/porto **já visitados** (névoa do
  mapa-múndi) e leva até lá, até de dentro de uma dungeon. Sem destino ou
  cancelando, a mana volta. Com **Portal de Volta**, fica um portal de
  retorno por 60 s.
- **Maldições** (fraqueza, lentidão), **dreno** de vida/mana, **corrente**
  de raios, **cura em área/ao longo do tempo**, **escudo de mana**,
  **ressurreição própria** (1× a cada 5 min).

## Magias

As magias base ficam em `data/spells.json`; as **~60 habilidades da
árvore livre** (v9) ficam em `data/spells/physical.json` e
`data/spells/arcane.json` e são descritas na própria árvore (texto com os
números e a skill que escala) — ver [Árvore livre](#árvore-de-talentos-livre-v9).
Dano/cura mostrados são os valores base, antes do `skill_mult` da skill
(campo `skill` de cada magia).

| Magia | Tipo | Custo | Efeito | Recarga | Como ganhar |
|---|---|---|---|---|---|
| Golpe | corpo a corpo (ataque básico, v8) | 14 stamina | golpe nos 3 tiles à frente (escala com a skill da arma) | 0,6 s | todos (padrão dos kits físicos) |
| Soco | corpo a corpo (ataque básico, v14) | vigor proporcional à recarga | soco nos 3 tiles à frente com os **punhos**: (golpe base 16 + 3 + nível ÷ 4 + ataque das luvas) × 0,75, **sem a arma**; escala com Punhos, `punch_damage_pct` e `punch_speed_pct` | 0,45 s | todos, com qualquer arma (padrão do kit de Punhos); base das habilidades de monge |
| Flecha Simples | projétil (ataque básico, v8) | 4 stamina | 10 de dano (+60% do ataque à distância do arco), alcance 340 px | 0,55 s | kit de Arquearia (ataque padrão) |
| Faísca do Vento | projétil curto e rápido (ataque básico, v8) | 0 mana | 8 de dano (+50% do poder mágico), alcance 200 px | 0,45 s | kits de magia (ataque padrão) |
| Projétil Mágico (era "Magic Bolt") | projétil | 15 mana | 18 de dano (escala com a sua magia mais alta) | 0,6 s | todos conhecem; na barra com os kits Elemental/Sombria/Natural |
| Disparo | projétil | 12 stamina | 14 de dano | 0,5 s | todos conhecem; na barra com o kit de Arquearia |
| Cura | cura própria | 18 mana | +30 HP | 1,2 s | todos (inicial, já na barra) |
| Seta de Fogo | projétil | 25 mana | 32 de dano | 1,0 s | ramo Mago |
| Lança de Gelo | projétil | 22 mana | 22 de dano + alvo 50% mais lento por 2,5 s | 1,2 s | ramo Mago |
| Nova de Gelo | área em volta | 30 mana | 16 de dano num raio de 90 px + alvos 60% mais lentos por 3 s | 4 s | sem ramo desde a v9 (ver nota) |
| Meteoro | área **no ponto mirado** (até 260 px) | 45 mana | 55 de dano num raio de 70 px | 4 s | ramo Mago |
| Escudo Arcano | buff | 35 mana | +10 de defesa por 8 s | 16 s | sem ramo desde a v9 (ver nota) |
| Redemoinho | área em volta | 35 stamina | 22 de dano num raio de 72 px | 2,5 s | sem ramo desde a v9 (ver nota) |
| Pisão | área em volta | 40 stamina | 30 de dano num raio de 96 px + alvos 50% mais lentos por 2 s | 5 s | sem ramo desde a v9 (ver nota) |
| Grito de Guerra | buff | 30 stamina | +25% de dano corpo a corpo por 8 s | 15 s | sem ramo desde a v9 (ver nota) |
| Pele de Ferro | buff | 25 stamina | +8 de defesa por 6 s | 14 s | sem ramo desde a v9 (ver nota) |
| Tiro Triplo | 3 projéteis em leque | 20 stamina | 12 de dano cada | 1,2 s | sem ramo desde a v9 (ver nota) |
| Flecha Sagrada | projétil | 20 mana | 24 de dano, **×2** contra Esqueleto e Necromante | 0,9 s | sem ramo desde a v9 (ver nota) |
| Chuva de Flechas | área no ponto mirado (até 300 px) | 35 stamina | 26 de dano num raio de 80 px | 5 s | sem ramo desde a v9 (ver nota) |
| Bênção | buff | 30 mana | +20% de dano à distância e mágico por 10 s | 20 s | sem ramo desde a v9 (ver nota) |
| Grande Cura | cura própria | 45 mana | +80 HP | 2,5 s | sem ramo desde a v9 (ver nota) |

- **Bônus do equipamento**: magias da trilha `magic` somam o **poder mágico**
  no dano/cura; magias `ranged` somam o ataque **à distância** (arcos);
  magias `melee` (Redemoinho, Pisão) somam o ataque corpo a corpo.
- **Talentos passivos** de "+% dano" e "chance de crítico" também valem para
  as magias. Talentos de "custo" deixam magias e golpes mais baratos.
- Com o controle, magias "no ponto mirado" caem a ~150 px na direção da mira.
  Com a [mira travada](#travar-mira), caem no alvo.
- **Nota (v9)**: as magias marcadas "sem ramo" continuam no
  `spells.json`, mas **nenhum nó da árvore livre ensina** mais (as árvores
  knight/mage/paladin saíram). Save migrado perde-as da barra. Ficaram
  como reserva para um ramo futuro.

### Ajustes v10 (combate e menu)

- **Transformações** (lobo, urso, forma ígnea, gárgula, sombra, corvo,
  Mimetismo): apertar a mesma habilidade de novo **desfaz** a forma (sem
  custo, mesmo em recarga); outra transformação **substitui** a atual. As
  formas não atacam sozinhas: o ataque/aura delas virou bônus de dano.
- **Dash e rolamento** na direção em que você está **andando** (parado:
  para onde está virado). Rolamento = **sem receber dano** durante a
  animação. Rolamento: Guerreiro (Rolamento de Combate), Arqueiro
  (Cambalhota), Assassino (Rolamento Furtivo), Monge (Passo do Vento).
  Dash: Cavaleiro (Arremetida), Bárbaro (Arrancada Brutal), Ladrão
  (Disparada). Script `scripts/abilities/evade.gd`, movimento em
  `Player.start_dash`.
- **Inimigos perseguem mais longe**: depois de engajar seguem até
  aggro × 2,2 (`Enemy.CHASE_MULT`) e o leash do spawner vale × 2
  (`EnemySpawner.LEASH_MULT`).
- **Aba Talentos**: ataque padrão, barra e "fora da barra" em blocos
  quadrados com a **tecla e o botão do controle** de cada slot (lidos do
  Input Map por `InputHints`).
- Checagem: `tools/check_v10.gd`.

### Ataque padrão

É o que sai ao **segurar o clique esquerdo** (ou `RT`). Desde a v8 ele é um
**slot à parte** da barra de magias: o **1º slot da barra**, com moldura
dourada e a legenda `[Clique · RT]`.

- **Soco** (v14): todo personagem tem o Soco no seletor, com ou sem arma
  (inclusive com arco). Bate com os punhos — golpe base + nível ÷ 4 + ataque das luvas,
  nunca a arma —, é mais rápido que o Golpe (0,45 s) e escala com Punhos.
  É o ataque padrão do kit de Punhos e a base das habilidades de monge
  (Rajada de Golpes, Palma Refletora e o raio dos Punhos do Trovão saem do
  dano do Soco). Talentos com `punch_damage_pct` aumentam o dano do Soco e
  dessas habilidades; `punch_speed_pct` encurta a recarga do Soco.

- **Padrão pelo kit** (v9: `skill_kits` → `primary` em
  `data/classes.json`, pela skill mais alta da criação): Lâminas, Pesadas,
  Defesa e Furtividade = **Golpe** (o corpo a corpo de sempre: 3
  tiles à frente, gasta stamina), Punhos = **Soco** (v14), Arquearia =
  **Flecha Simples**, magias =
  **Faísca do Vento** (um sopro de ar com uma faísca azul-clara: curto,
  rápido, fraco e de graça — para não gastar mana em todo inimigo).
- **Trocar**: clique no slot dourado (mouse) ou no botão **"Ataque: …"**
  da aba Talentos (mouse ou controle). Abre o **seletor de ataque** (pausa
  o jogo) com os **ataques básicos** e **todas as magias/habilidades que
  você conhece**. Escolha uma e pronto. Ex.: deixar o Projétil Mágico no
  clique.
- Se a magia escolhida também está na barra, as duas **dividem a
  recarga**. Se você perder a magia (reset da árvore), o ataque volta para
  o padrão.
- **Flechas precisam de arco** (v12): sem arco na mão, a Flecha Simples
  some do seletor e o ataque padrão vira o **Golpe**; ao equipar um arco de
  novo, a Flecha Simples volta sozinha (a escolha fica lembrada, inclusive
  no save). Veja [Magias de arco](#magias-de-arco-v12).
- Vai no save (campo `primary` da barra de magias). Save antigo = padrão.
- Os básicos recebem só **parte** do bônus do equipamento (`gear_scale`:
  60% na Flecha, 50% na Faísca), para não ficarem melhores que as magias.
- Desde a v9 nada sobe a skill pelo uso; o Golpe escala com a skill da
  arma equipada (sem arma = Punhos), a Flecha com Arquearia e a Faísca
  com a magia mais alta.

### Magias de arco (v12)

As magias que disparam flechas têm `"requires_weapon": ["bow"]` no
spells.json e **só ficam disponíveis com um arco na mão principal**:
Flecha Simples, Disparo, Flecha Sagrada, Tiro Triplo, Chuva de Flechas
(básica), Disparo Múltiplo, Chuva de Flechas (habilidade) e Flechas
Congelantes.

- Sem arco elas **somem da barra**: o slot aparece vazio, mas a magia
  continua guardada nele (o tooltip diz qual) e **volta para o mesmo
  slot** quando você equipa qualquer arco. Apertar a tecla do slot só
  avisa "Precisa de um arco equipado.".
- Também somem do **seletor de ataque padrão** e da linha "fora da barra"
  da aba Talentos. Elas continuam aprendidas (nada se perde).
- Vale para save/load: a barra e o ataque padrão salvos voltam como
  estavam ao reequipar o arco.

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
| Projétil Mágico | círculo arcano azul no chão + brilho; rastro de faíscas azuis; estouro arcano no acerto |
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
  (padrão dos kits físicos), segure o botão esquerdo (ou `RT`). Cada golpe (a cada
  0,6 s) gasta stamina e acerta os inimigos nos **3 tiles à frente** (o
  tile mirado e os 2 vizinhos dele — ver [Movimento em
  grade](#movimento-em-grade-tiles)). Um arco branco varrendo esses 3 tiles
  mostra o golpe, mesmo quando erra.
- **Dano do golpe** (v9) = (dano base 16 + ataque corpo a corpo do
  equipamento) × `skill_mult` da skill da arma (1 + 5% por ponto; sem
  arma = Punhos) × (1 + bônus de talentos/buffs). Com **crítico**
  (Lâminas, Furtividade, talentos), o golpe causa ×1,5.
- **Defesa**: cada 2 pontos de defesa reduzem 1 de dano recebido; o dano
  mínimo é sempre 1. A defesa do player = equipamento × `defense_mult` (1 +
  2% por ponto de Defesa) + talentos + buffs.
  Depois da defesa entra a **resistência a dano** de alguns lendários
  (ex.: −6%), com **teto de 60%**.
- **Efeitos de lendário** (v7): golpe corpo a corpo, projéteis e magias de
  área do player passam pelos efeitos dos itens equipados — dano elemental
  extra, queimadura/veneno (dano por segundo que **ignora a defesa**),
  lentidão, corrente para inimigos próximos e roubo de vida (ver [Itens
  lendários](#itens-lendários-v7)).
- **Skill-up por uso acabou (v9)**: as skills só sobem com os pontos de
  nível (ver [Skills e arquétipo](#skills-e-arquétipo-v9)).
- **Aliados** (v9): as invocações têm vida própria; mobs escolhem entre
  você e o aliado mais perto. Projéteis de mob acertam aliados; os seus
  nunca acertam.
- **Mobs à distância** (Goblin Arqueiro, Xamã Orc, Necromante) param longe,
  atiram só quando têm **linha de visão** (nada de parede/árvore no meio) e
  recuam um tile se você encostar (menos de 4 tiles). Os projéteis somem ao
  bater em paredes/árvores/água funda.
- **Mobs não entram na cidade**: se um mob perseguir você até dentro dos
  muros (ou se afastar demais do lugar onde nasceu), ele desiste, volta
  andando e recupera a vida.
- **Morte**: o player volta ao ponto inicial da cidade com HP cheio (sem
  perda de itens/XP por enquanto). Se morrer numa dungeon, volta para a
  cidade. Com o passivo **Ressurreição** (Curandeiro), a 1ª morte em 5 min
  revive você no lugar com parte da vida.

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
   um equipamento raro). Matar um mob **acima do seu nível** aumenta
   o ouro e a chance de equipamentos raros. Só os chefes têm um sorteio
   adicional de lendário do bioma.

## Equipamento e aparência

Abra o inventário (`I` ou `Back`) para ver os **11 espaços de equipamento**.
O elmo fica no topo. À esquerda ficam ombros, arma, luvas e calças.
À direita ficam armadura, [mão oposta](#tipos-de-arma-e-mão-oposta-v11),
cinto e botas. Abaixo do personagem ficam os dois anéis. Use as setas ou
o direcional para navegar e `A` ou `Enter` para desequipar o item em foco.

**Anéis** dão bônus passivos e aparecem no inventário. Há 16 modelos
em baús e no saque de inimigos. Alguns também são vendidos nas lojas.
Na cidade inicial, procure o Aro do Caminhante na Loja Geral e o Anel
de Seiva com a Curandeira.

- Selecione um anel na mochila para comparar seus bônus com os dois
  equipados. `A` ou `Enter` ocupa o espaço livre. Com os dois ocupados,
  troca o Anel 1. Use `R3` ou `R` para escolher o outro espaço. Com o
  mouse, clique no botão do anel desejado.
- Dois anéis iguais somam os efeitos passivos. O Anel da Nascente
  concede **Renovar** e o Sinete da Geada concede **Nova de Gelo**.
  Cada magia ocupa um único atalho mesmo com duas cópias do anel.
  Se a barra estiver cheia, escolha o atalho em **Talentos**.

- **Equipar**: clique no item na mochila. O item que estava no slot volta para
  a mochila.
- **Desequipar**: clique no slot de equipamento (precisa de espaço na mochila).
- Passe o mouse (ou o foco do controle) sobre um item para ver a descrição
  e a **comparação** com o que está equipado (ver abaixo).
- **Sem trava de classe** (v9): qualquer item equipa em qualquer
  personagem. O dano/efeito escala com a skill do item (tooltip "Escala
  com: <skill>"; coluna abaixo): a arma pela skill dela, armaduras, elmos
  e escudos pela Defesa.
- **Nenhum item exige level** para equipar. Quem sobrevive numa área alta
  pode sair com um item muito acima do próprio level.
- **O equipamento aparece no personagem**: o player é desenhado em camadas
  (paper doll PixelLab: corpo base + calça/botas + uma camada por peça) —
  trocar de arma, armadura, elmo ou escudo muda o visual na hora. Sem
  armadura ele usa uma túnica simples; sem elmo, aparece o cabelo. Espadas,
  machado e cajados golpeiam (a arma acompanha o braço no golpe); com arco
  equipado o tiro tem animação própria e a corda estica. As cores de pele,
  cabelo e túnica/calça vêm do [criador de personagem](#criação-de-personagem-v9);
  as peças equipadas mantêm a cor delas.

| Item | Slot | Bônus | Escala com (v9) | Onde conseguir |
|---|---|---|---|---|
| Espada Enferrujada | Arma | Ataque 3 | Lâminas | Ferreiro (40 g); kit de Lâminas, Defesa ou Furtividade |
| Espada de Ferro | Arma | Ataque 7 | Lâminas | Ferreiro (300 g) |
| Machado de Batalha (2 mãos) | Arma | Ataque 12 | Armas Pesadas | Ferreiro (800 g); Orc (2%); kit de Armas Pesadas |
| Lâmina da Cripta | Arma | Ataque 10 | Lâminas | Baú da Cripta |
| Montante de Obsidiana | Arma | Ataque 16 | Armas Pesadas | Tesouro da Caverna |
| Cajado de Carvalho | Arma | Ataque 1, Poder mágico 4 | Magia Natural | Mestre Arcano (60 g); kit de magia |
| Cajado de Osso | Arma | Ataque 2, Poder mágico 7 | Magia Sombria | Baú da Cripta |
| Cajado Arcano | Arma | Ataque 2, Poder mágico 10 | Magia Elemental | Mestre Arcano (900 g); Necromante (25%) |
| Cajado do Necromante | Arma | Ataque 3, Poder mágico 15 | Magia Sombria | Tesouro da Caverna |
| Arco Curto | Arma | Ataque 4 (distância) | Arquearia | Ferreiro (80 g); Goblin Arqueiro (5%); kit de Arquearia |
| Arco de Osso | Arma | Ataque 7 (distância), Poder mágico 1 | Arquearia | Baú da Cripta |
| Arco Élfico | Arma | Ataque 9 (distância), Poder mágico 2 | Arquearia | Ferreiro (900 g); Necromante (20%) |
| Arco Longo do Caçador | Arma | Ataque 13 (distância), Poder mágico 3 | Arquearia | Tesouro da Caverna |
| Armadura de Couro | Armadura | Defesa 3 | Defesa | Vendedor/Ferreiro (80 g) |
| Cota de Malha | Armadura | Defesa 6 | Defesa | Ferreiro (400 g); Guerreiro Esqueleto (15%) |
| Armadura de Placas | Armadura | Defesa 10 | Defesa | Ferreiro (1200 g); Troll das Cavernas (3%) |
| Couraça de Obsidiana | Armadura | Defesa 14 | Defesa | Tesouro da Caverna |
| Manto de Mago | Armadura | Defesa 2, Poder mágico 4 | Defesa | Mestre Arcano (400 g) |
| Manto Sombrio | Armadura | Defesa 5, Poder mágico 7 | Defesa | Tesouro da Caverna |
| Cota do Patrulheiro | Armadura | Defesa 10, Poder mágico 2 | Defesa | Tesouro da Caverna |
| Gorro de Couro | Elmo | Defesa 1 | Defesa | Vendedor (30 g); Goblin (5%) |
| Elmo de Ferro | Elmo | Defesa 3 | Defesa | Ferreiro (250 g); Orc (5%); Baú da Cripta |
| Chapéu de Mago | Elmo | Defesa 1, Poder mágico 3 | Defesa | Mestre Arcano (300 g); Baú da Cripta |
| Escudo de Madeira | Mão oposta | Defesa 2 | Defesa | Ferreiro (50 g) |
| Escudo de Ferro | Mão oposta | Defesa 5 | Defesa | Ferreiro (380 g); Esqueleto (4%); Guerreiro Esqueleto (25%) |

### Calças, botas, luvas, ombros e cinto (v12)

Cinco slots novos, todos escalando com a skill **Defesa** (como armadura e
elmo). Cada um traz um pouco de defesa e, conforme o tipo, um bônus:
**botas** = velocidade de andar, **luvas** = chance de crítico, **cinto**
= vida e/ou vigor máximos, peças de **tecido mágico** (seda, manto arcano)
= poder mágico. O bônus aparece no tooltip (◆ azul), no resumo da linha da
mochila e na comparação com o item equipado ("▲ +6% Velocidade").

| Item | Slot | Bônus | Onde conseguir |
|---|---|---|---|
| Calças de Pano | Calças | Defesa 1 | Loja Geral / Barraca do Vilarejo (30 g); loot tier 1 |
| Calças de Couro | Calças | Defesa 3 | Ferreiros (240 g); loot tier 2–3; Farol |
| Grevas de Placas | Calças | Defesa 5 | Forjas de Solmorto/Fortefrio e Ferreiro (900 g); loot tier 3–5; Tumba |
| Botas de Couro | Botas | Defesa 1, Velocidade +2% | Loja Geral (40 g); loot tier 1; Baú da Cripta |
| Botas de Ferro | Botas | Defesa 3, Velocidade +2% | Ferreiros (280 g); loot tier 2–3; Mina |
| Botas Ligeiras | Botas | Defesa 2, Velocidade +8% | Forjas de Solmorto/Fortefrio (960 g); loot tier 3–5; Ninho, Wyrm |
| Luvas de Couro | Luvas | Defesa 1, Crítico +1% | Loja Geral (40 g); loot tier 1; Toca das Raízes |
| Manoplas de Ferro | Luvas | Defesa 3, Crítico +2% | Ferreiros (280 g); loot tier 2–3; Farol |
| Luvas de Seda Arcana | Luvas | Defesa 1, Poder mágico 4, Crítico +3% | Torre Arcana e lojas de magia (960 g); loot tier 3–5; Abismo |
| Ombreiras de Couro | Ombros | Defesa 1 | Loja Geral (40 g); loot tier 1 |
| Ombreiras de Ferro | Ombros | Defesa 3 | Ferreiros (300 g); loot tier 2–3; Catacumbas |
| Manto Arcano dos Ombros | Ombros | Defesa 2, Poder mágico 5 | Torre Arcana e lojas de magia (1000 g); loot tier 3–5; Cripta de Gelo |
| Cinto de Corda | Cinto | Vigor máximo +5 | Loja Geral (30 g); loot tier 1 |
| Cinto de Couro | Cinto | Defesa 1, Vida +10, Vigor +10 | Ferreiros (260 g); loot tier 2–3; Forte dos Bandidos |
| Cinturão do Senhor da Guerra | Cinto | Defesa 3, Vida +30, Vigor +15 | Ferreiro/Forjas (1100 g); loot tier 3–5; Caverna, Coração |

- O save guarda os 11 espaços de equipamento. Partidas anteriores carregam
  com os espaços novos vazios.
- Sem nada nas calças/botas o boneco continua com a calça e as botas
  iniciais. Enquanto um item não tiver arte própria, o slot mostra o nome
  dele em vez do ícone (nada quebra).

Desde a v7 parte 5 as **lojas das cidades e vilarejos novos** também vendem
quase todas essas peças (ver [NPCs, lojas e viagem](#npcs-lojas-e-viagem)),
e os chefes e baús das 11 dungeons novas dão as melhores (Montante e
Couraça de Obsidiana, Cajado do Necromante, Arco Longo…).

### Variedade de itens por bioma (v12)

**224 itens novos** em todos os slots, de todos os tipos de arma e dos 5
biomas, com **raridade** (Comum, Incomum, Raro, Épico; Lendário continua
só os 15 da v7). O nome do item vem na cor da raridade e o tooltip diz o
bioma ("Botas · Raro · Neve").

| Bioma | Itens | Tiers | Materiais |
|---|---|---|---|
| Floresta | 44 | 1–3 | couro de cervo, musgo, carvalho, espinheiro, âmbar, pele de lobo |
| Planícies | 47 | 2–3 | milícia de Altarrubra, bronze, trigal, corvo, tormenta |
| Deserto | 43 | 3–4 | dunas, sol, quitina de escorpião, escaravelho, nômade |
| Neve | 46 | 4 | glacial, geada, pele de iéti, runas |
| Cataclismo | 44 | 5 | obsidiana, magma, metal estelar, vazio, cinzas |

- Por slot: 78 armas (todos os 11 tipos), 29 de mão oposta (10 escudos, 5
  escudos pesados, 14 focos com magias), 21 armaduras, 23 elmos, 15
  calças, 15 botas, 15 luvas, 15 ombreiras, 13 cintos.
- Por raridade: 38 comuns, 74 incomuns, 82 raros, 30 épicos.
- **Escolhas de build**: os raros e épicos trazem bônus diferentes —
  crítico, velocidade, vida, mana, regeneração, poder/dano mágico,
  redução de custo, resistência — e alguns um efeito leve de elemento
  (fogo, gelo, raio, veneno, sagrado, sombra), queimadura, lentidão,
  roubo de vida ou corrente. Todos ficam abaixo dos lendários do mesmo
  tipo.
- **Onde achar**. Fora da cidade inicial, alguns vendedores oferecem
  equipamentos incomuns e raros do bioma. Épicos aparecem na exploração
  de áreas avançadas e nos baús de masmorras (ex.: Cajado da Raiz-Mãe na Toca das Raízes,
  Espada Longa do Barão Corvo no Forte, Coroa do Faraó Esquecido na
  Tumba, Cota de Escamas do Wyrm Branco no Wyrm); e os mobs de cada região
  derrubam os itens do bioma e do tier dela.
- Arte: quase tudo por cor a partir dos itens existentes; 47 ícones de
  formas novas (elmos de chifres, turbantes, capuzes, elmos de crista,
  diademas, cimitarras, tridentes, escudos pipa, broquéis, totens,
  ampulhetas, cristais, fragmentos de estrela, casacos de pele, chapéus)
  saíram de um único lote do PixelLab (10 gerações).

### Tipos de arma e mão oposta (v11)

Toda arma e todo item de mão oposta têm um **tipo** (`equip.weapon_type`
no `data/items.json`; a tabela dos tipos fica em `data/weapon_types.json`).
O tipo decide quantas mãos a arma ocupa, a **velocidade do golpe**, o
**dano por golpe**, o crítico e o peso. O tooltip mostra tudo isso
("Tipo: Espada · 1 mão", "Velocidade do golpe", "Dano por golpe",
crítico, alcance, peso, habilidades do foco).

| Tipo | Mãos | Recarga do golpe | Golpes/s | Fator do golpe¹ | Crítico do golpe | Peso (andar) | Especial |
|---|---|---|---|---|---|---|---|
| Faca | 1 (também na oposta) | 0,38 s | 2,6 | ×0,60 | +8% | — | dual wield |
| Katana (rara) | 1 | 0,45 s | 2,2 | ×0,64 | +20%, dano ×2,25 | — | — |
| Espada | 1 | 0,55 s | 1,8 | ×0,92 | +5% | — | — |
| Varinha | 1 | 0,50 s | 2,0 | ×0,83 | — | — | poder mágico |
| Lança | 1 | 0,65 s | 1,5 | ×1,08 | — | — | acerta 2 tiles em linha |
| Machado | 1 | 0,70 s | 1,4 | ×1,20 | — | — | — |
| Martelo (v14) | 1 | 0,75 s | 1,33 | ×1,29 | — | — | 8% de chance de atordoar (0,5 s); deixa a mão oposta livre para o escudo |
| Espada longa | 2 | 0,85 s | 1,2 | ×1,50 | +5% | −4% | — |
| Cajado | 2 | 0,80 s | 1,25 | ×1,33 | — | — | poder mágico alto |
| Machado de batalha | 2 | 1,00 s | 1,0 | ×1,88 | — | −7% | — |
| Martelo de batalha | 2 | 1,10 s | 0,9 | ×1,98 | — | −9% | 25% de chance de atordoar (0,8 s) |
| Arco | 2 | — | — | — | — | — | não golpeia (o golpe vira soco) |
| Escudo | mão oposta | — | — | — | — | — | defesa |
| Escudo pesado | mão oposta | golpes +10% de recarga | — | — | — | −6% | defesa alta, bloqueia 5% do dano |
| Foco mágico | mão oposta | — | — | — | — | — | poder mágico + **habilidades** |

¹ **Dano por golpe** = (golpe base 16 + `attack` da arma) × recarga ÷ 0,6 ×
fator de DPS do tipo (antes da skill e do crítico). Como a recarga também
é a do golpe, o **dano por segundo fica parecido** dentro da família: a
faca dá golpes pequenos e rápidos, a espada longa golpes grandes e lentos.
O `attack` do item é a "força" comparável entre tipos (uma Adaga de Ferro e
uma Espada de Ferro têm ataque 7; a adaga bate ~14 por golpe, a espada
~21). As armas de 2 mãos rendem um pouco mais por segundo (5–10%) para
compensar a mão oposta vazia. O **vigor** de cada golpe também escala com
a recarga — o gasto por segundo é o mesmo em toda arma. Sem arma o soco
continua como antes (0,6 s, 16 + 3).

**Regras de mão**:

- **2 mãos** (espada longa, cajado, machado de batalha, martelo, arco):
  equipar uma devolve o item da mão oposta para a mochila; equipar algo na
  mão oposta com uma arma de 2 mãos devolve a arma. Sem espaço na mochila
  para o que sai, o jogo recusa e avisa ("Inventário cheio: sem espaço
  para guardar…").
- **Dual wield**: a faca vai na mão oposta **só** com outra faca na mão
  principal. Os golpes **alternam** as mãos, a recarga fica **×0,8** e o
  golpe da mão oposta usa o ataque da faca dela. Trocar a mão principal
  por outra coisa devolve a faca da oposta; tirar a faca principal passa
  a da oposta para a principal.
  - Para pôr a faca na mão oposta: selecione a faca na mochila e use o
	botão **"Mão oposta"** (ao lado de Equipar), a tecla **R** ou o **R3**
	do controle. Equipar normal (clique duplo, A, Enter) põe na mão
	principal.
- **Focos mágicos** (grimório, orbe, pedra, relíquia) dão **habilidades**
  enquanto equipados: elas entram nas magias conhecidas, vão para os slots
  livres da barra ao equipar, podem ser o ataque padrão e **saem da barra**
  ao tirar o foco.
- **Peso**: arma ou escudo pesado deixa o personagem mais lento enquanto
  equipado (−4% a −9%); o valor é recalculado do zero a cada troca e no
  load (não acumula).
- O slot continua chamado `shield` no save (compatível); na tela ele
  aparece como **"Mão oposta"**. A faca da mão oposta fica nesse slot.
  Save antigo com Machado de Batalha + escudo (permitido até a v10) carrega
  com o escudo na mochila.

**Armas e focos novos** (v11) — nas lojas, nos baús das dungeons e no loot
das regiões pelo tier (Katana do Luar só no loot e em baús):

| Item | Tipo | Força | Onde conseguir |
|---|---|---|---|
| Faca Enferrujada | Faca | Ataque 3 | Ferreiro (30 g), Barraca do Vilarejo; loot tier 1 |
| Adaga de Ferro | Faca | Ataque 7 | Ferreiro (280 g), Forja Rubra, Arsenal do Cais; loot tier 2 |
| Presa Sombria | Faca | Ataque 11 | Bigorna do Sol, Forja do Gelo Eterno (840 g); loot tier 3/5 |
| Katana do Andarilho (rara) | Katana | Ataque 8 | Arsenal do Cais (960 g); loot tier 2–3; Arca do Capitão |
| Katana do Luar (épica) | Katana | Ataque 12 | loot tier 4–5; Tesouro do Wyrm, Tesouro do Abismo |
| Lança de Caça / de Ferro / do Dragão | Lança | Ataque 4 / 8 / 12 | ferreiros (60 / 340 / 960 g); loot tier 1 / 2 / 4 |
| Machadinha / Machado Barbado / Machado Rúnico | Machado | Ataque 4 / 8 / 12 | ferreiros (60 / 340 / 960 g); loot tier 1 / 2 / 4 |
| Varinha de Aprendiz / de Brasa / do Vazio | Varinha | Poder mágico 2 / 5 / 8 | lojas de magia (60 / 360 / 1000 g); loot tier 1 / 2 / 4 |
| Espada Longa do Cavaleiro | Espada longa | Ataque 10 | Ferreiro (720 g); loot tier 3 |
| Marreta / Martelo de Guerra / Martelo do Trovão | Martelo de batalha | Ataque 4 / 10 / 15 | ferreiros (90 / 760 / 1800 g); loot tier 1 / 3 / 5 |
| Martelo de Ferro (v14) | Martelo | Ataque 4 | Forja do Ferreiro, Barraca do Vilarejo (70 g); loot tier 1; kit do Paladino |
| Maça do Bosque / Maça de Bronze / Martelo do Templário / Martelo Solar / Maça Rúnica / Maça de Obsidiana / Martelo da Aurora (v14) | Martelo | Ataque 7 / 7 / 11 / 10 / 13 / 14 / 16 (Templário e Aurora: dano sagrado; Rúnica: lentidão) | forjas dos biomas (comuns/incomuns); raros/épico em loot e baú (épico no Coração da Estrela) |
| Escudo Torre / Escudo Bastião | Escudo pesado | Defesa 8 / 11 | ferreiros (520 / 1400 g); loot tier 3 / 4–5 |
| Grimório de Aprendiz | Foco | Poder mágico 2 · Seta de Fogo | Torre Arcana (80 g); loot tier 1 |
| Orbe de Gelo | Foco | Poder mágico 4 · Lança de Gelo, Nova de Gelo | lojas de magia (440 g); loot tier 2 |
| Pedra de Brasa | Foco | Poder mágico 4 · Seta de Fogo, Meteoro | lojas de magia (440 g); loot tier 2 |
| Tomo Necrótico | Foco | Poder mágico 6 · Dreno de Vida, Erguer Esqueleto, Maldição da Fraqueza | Alquimia das Dunas, Runas de Fortefrio (1300 g); loot tier 4–5 |
| Relíquia Solar | Foco | Poder mágico 5, Defesa 2 · Grande Cura, Bênção, Círculo de Cura | Alquimia das Dunas, Runas de Fortefrio (1300 g); loot tier 4–5 |

Itens antigos reclassificados: espadas, Lâmina da Cripta, Presa-de-Espinho
e Cimitarra → espada; Montante de Obsidiana e Espadão da Queda Estelar →
espada longa; Machado de Batalha e Mordida-de-Gelo → machado de batalha
(agora de 2 mãos); cajados → cajado; arcos → arco (2 mãos); escudos →
escudo.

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
2. Tipo (v11: o tipo da arma ou da mão oposta — Faca, Espada, Machado de
   batalha, Escudo pesado, Foco mágico…; senão Armadura, Poção…) e
   raridade. Armas e itens de mão oposta mostram também mãos, velocidade e
   dano por golpe, crítico, alcance, peso e as habilidades do foco.
3. Stats (Ataque, Distância, Defesa, Poder mágico) e (v9) **"Escala com:
   <skill>"** — não há mais classes.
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
- A mochila começa com 20 espaços. Escolha **+10 espaços** ao lado de
  **Ordenar** e confirme a compra. As quatro expansões custam 500, 1.500,
  3.500 e 7.500 de ouro e levam a capacidade a **60 espaços** por personagem.
  Itens empilháveis vão até 99 por espaço. O ouro fica na carteira.
- Itens no chão (as Ervas Curativas da floresta) são pegos ao passar por
  cima. Se a mochila estiver cheia, ficam no chão. Após entregar **Remédio
  de ervas**, a Erva Curativa deixa de aparecer no chão e nos corpos.
  Sobras são removidas na entrega ou ao carregar um save antigo.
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
  **Lendários** (v7 parte 5): a loja pede **confirmação** ("Vender X?";
  `Esc`/`B` cancela). Lembre que, como é único, ele **não cai de novo**
  naquele save.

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

| Bioma | Levels (estrada → longe) | Cidades | Vilarejos | Acampamentos tribais (hostis) | Entradas de dungeon (abertas desde a parte 4) |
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
  segura**. Desde a v7 parte 5 todas as cidades e vilarejos (menos as
  Ruínas de Valgelo) têm **NPCs, lojas** e, nas grandes, cocheiro.
- **Cratera do Cataclismo**: cercada de montanhas, só se entra pela
  **Passagem das Cinzas** (oeste) ou pela **Garganta do Fim** (sudoeste).
  Tier de loot 5, o melhor.
- **Mar** a leste e ao sul (água funda não se atravessa).
- **Dungeons**: escadas de entrada nos biomas (`E` para entrar) — ver
  [Dungeons e chefes](#dungeons-e-chefes). A placa ao lado traz o nome.
- **Desembarques** (v7 parte 5): **Enseada do Sol Poente** (costa sul,
  Deserto) e **Cabo Gelado** (costa nordeste, Neve), com barqueiro e
  placa — destinos do barco do Porto da Bruma.
- **Fronteiras entre biomas** (pendências da v9): a borda entre dois
  terrenos é ondulada e pontilhada (camadas de transição por cima do
  chão), em vez de degraus retos.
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

São **13 dungeons**: as duas antigas do Bastião (Cripta e Caverna) e,
desde a **v7 parte 4**, **11 dungeons por bioma** — uma em cada entrada
que antes dizia "Em breve".

| | Cripta (fácil) | Caverna (difícil) |
|---|---|---|
| Entrada | Cemitério, noroeste da cidade | Nordeste, além da floresta |
| Mobs | Esqueleto, Morcego, Slime | Goblin, Goblin Arqueiro, Orc, Xamã Orc, Troll das Cavernas (elite) |
| Chefe | **Guerreiro Esqueleto** (Nv 12–14) | **Necromante** (Nv 20–22) |
| Recompensa | Baú da Cripta | Tesouro da Caverna |
| Faixa de level (v7) | 5–7 na entrada, 7–9 no fundo, 12–14 na sala do chefe | 12–13 na entrada, 13–16 nas galerias, 20–22 no santuário |
| Level sugerido | ~7–10 (chefe: ~12) | ~14–16 (chefe: ~20) |

**Dungeons por bioma** (v7 parte 4). "Célula" = posição da entrada no
mundo (o teleporte do modo de teste mostra a célula onde você caiu; o
Bastião é 0, 0, leste = x positivo, norte = y negativo). Faixa = level dos
mobs na entrada → nas partes fundas.

| Dungeon | Bioma | Célula | Faixa | Chefe | Ouro do baú |
|---|---|---|---|---|---|
| Toca das Raízes | Floresta | (−90, −40) | 12–16 → 15–19 | **Raiz-Mãe Apodrecida** (nv 20) | 400 |
| Mina dos Anões Perdidos | Floresta | (75, 40) | 14–18 → 17–21 | **Capataz Pedra-Negra** (nv 22) | 600 |
| Catacumbas de Altarrubra | Planícies | (190, 32) | 24–28 → 27–32 | **Bispo Ossudo de Altarrubra** (nv 33, atira) | 900 |
| Forte dos Bandidos | Planícies | (360, 90) | 26–30 → 29–34 | **Barão Corvo, Senhor dos Bandidos** (nv 35) | 1300 |
| Farol Afogado | Planícies | (432, 0) | 33–37 → 36–40 | **Capitão Afogado** (nv 42) | 1500 |
| Tumba do Rei Sem Nome | Deserto | (140, 175) | 34–40 → 39–46 | **O Rei Sem Nome** (nv 48) | 2200 |
| Ninho das Escorpiãs | Deserto | (−20, 148) | 40–45 → 44–50 | **Rainha Escorpiã** (nv 52) | 2000 |
| Cripta Congelada | Neve | (40, −205) | 68–72 → 71–76 | **Arquilich Gélido** (nv 78, atira gelo) | 3200 |
| Caverna do Wyrm Branco | Neve | (180, −200) | 69–74 → 73–78 | **Wyrm Branco** (nv 80, arte PixelLab) | 3600 |
| Coração da Cratera | Cataclismo | (390, −150) | 92–96 → 95–99 | **Coração da Estrela Caída** (nv 100) | 8000 |
| Abismo de Cinzas | Cataclismo | (362, −180) | 88–93 → 92–97 | **Arauto das Cinzas** (nv 100, atira) | 7500 |

- Os mapas são **gerados** por `tools/build_dungeons_v7.gd` (grade de
  salas, corredores com laços, poças e decoração por tema) a partir do
  bloco `dungeons` de `data/world_layout.json` (faixas, tiers, chefe e
  população com pesos). Mobs = os do bioma (ex.: Múmias e Esqueletos das
  Areias na Tumba; Golems de Magma e Slimes de Lava no Coração).
- **Chefes**: 10 são mobs do bioma **recoloridos e ampliados** com um
  contorno de "aura" (`tools/build_bosses_v7.py`, 0 gerações) — Raiz-Mãe
  vem da Árvore Apodrecida, o Rei Sem Nome da Múmia, a Rainha da
  Escorpiã etc.; o **Wyrm Branco** tem arte própria (13 gerações
  PixelLab). Todos com fúria e lacaios, como os chefes antigos.
- Ao sair (escada de saída na sala do chefe ou a da entrada) você volta
  para a frente da entrada no mundo.
- Cada dungeon tem salas ligadas por corredores; o chefe fica na **última
  sala**, com o baú ao lado e uma **escada de saída**. A escada da entrada
  também leva de volta.
- **Chefes** têm placa dourada, nome maior e uma **barra de vida grande no
  topo da tela** enquanto você luta com eles. Eles:
  - **entram em fúria** com pouca vida (ficam mais rápidos e atacam mais
	rápido — ex.: Guerreiro abaixo de 50%, Necromante e chefes novos
	abaixo de 40%);
  - **invocam lacaios** de tempos em tempos enquanto você está perto
	(esqueletos nas antigas; nas novas, um mob do bioma — aranhas na Toca
	das Raízes, goblins na Mina…).
- ⚠️ **Pendência**: pela simulação do QA, os chefes novos **morrem
  rápido** para builds fortes no level da faixa (ver
  [`docs/resumo_manha.md`](docs/resumo_manha.md)).
- **Respawn**:
  - mobs normais: 90 s + 9 s por level acima do 1 (máximo 180 s);
  - elites (Troll, Troll das Cavernas…): 300 s;
  - chefes: só **ao sair e entrar de novo na dungeon** (o mapa é recriado) —
	ou depois de ~10 min se você ficar lá dentro.
- Morrer dentro de uma dungeon leva você de volta à cidade.

## Baús

Chegue perto e aperte `E` / `A`. Cada baú abre **uma única vez por save**.

- Há **25 baús de exploração** nos cinco biomas. Os das áreas iniciais
  trazem suprimentos e equipamentos simples. Em áreas de nível alto há
  épicos. Três tesouros em regiões de nível mínimo 55 ou superior também
  entregam um lendário do bioma se ainda houver algum disponível. Se a
  mochila estiver cheia, o baú permanece fechado até caber todo o conteúdo.
- Os **baús de masmorra** ficam na sala do chefe. Os itens que não cabem
  na mochila caem no chão ao lado.
- O conteúdo dos baús de masmorra tem uma parte **para todos** (ouro, poções, materiais) e uma
  parte que depende do **arquétipo** (`data/chests.json` → `by_class`,
  com as variantes `knight`/`mage`/`paladin`). Desde a v9 o jogo escolhe a
  variante pelo `chest_class` do seu arquétipo em `data/archetypes.json`
  (ex.: Guerreiro, Bárbaro, Monge, Assassino → knight; Mago, Druida,
  Necromante, Curandeiro → mage; Arqueiro, Ladrão, Paladino → paladin).
  ⚠️ É o **único efeito real do arquétipo** no jogo — decisão pendente (ver
  o resumo da manhã).
- Baús das dungeons novas: `dg_<id>_reward`, com mais ouro e itens quanto
  maior o tier (Cataclismo: 8000 ouro, 10 poções de cada, Essência Sombria,
  Núcleo de Magma e o melhor equipamento).

| Baú | Para todos | Variante knight | mage | paladin |
|---|---|---|---|---|
| Baú da Cripta | 250 ouro, 3 Poção de Cura, 2 Poção de Mana | Lâmina da Cripta, Elmo de Ferro | Cajado de Osso, Chapéu de Mago | Arco de Osso, Elmo de Ferro |
| Tesouro da Caverna | 800 ouro, 5 Poção de Cura, 5 Poção de Mana, 2 Essência Sombria | Montante e Couraça de Obsidiana | Cajado do Necromante, Manto Sombrio | Arco Longo do Caçador, Cota do Patrulheiro |

## NPCs, lojas e viagem

Chegue perto e aperte `E` / `A` (ou clique). O jogo pausa enquanto o
diálogo ou a loja estão abertos. Sobre a cabeça do NPC aparece **"!"
amarelo** quando ele tem uma quest para oferecer e **"?" dourado** quando
você tem algo para entregar a ele.

**Bastião do Carvalho** (os NPCs das quests):

| NPC | O que faz |
|---|---|
| **Vendedor** | Loja Geral: Poção de Cura Pequena (20 g), Poção de Mana Pequena (20 g), Gorro de Couro (30 g), Armadura de Couro (80 g) |
| **Aldeã** | Quest "O problema dos ratos" |
| **Ferreiro** | Forja: armas, armaduras, elmos e escudos (ver tabela de equipamento). Destino da carta da quest "Carta urgente" |
| **Curandeira** | Ervas e Poções (todas as poções). Quests "Remédio de ervas", "O amuleto roubado" e "A sombra na caverna" |
| **Guarda** | Quests "Carta urgente", "Caçada de lobos" e "O Guerreiro da Cripta" |
| **Mestre Arcano** | Torre Arcana: poções de mana e itens de magia (Cajado de Carvalho, Cajado Arcano, Manto, Chapéu). Explica a árvore de talentos e faz o **reset** dela por ouro |
| **Cocheiro Tomé** (v7 parte 5) | Carroça para as outras cidades grandes |

**Há 100 NPCs no mundo.** Além dos moradores das cidades, vilarejos e
desembarques, você encontra 12 viajantes perto de estradas, acampamentos
e masmorras. Alguns só conversam sobre a região. O gerador usa os blocos
`npcs`, `field_npcs` e `travel` de `data/world_layout.json` e as aparências
em `data/appearance.json`.

| Lugar | Lojas (`data/shops.json`) | Viagem |
|---|---|---|
| Altarrubra | Forja Rubra (armas/armaduras de ferro, arcos), Botica do Altar (poções, cajados, mantos) | Cocheiro Bento |
| Porto da Bruma | Arsenal do Cais, Ervas da Maré | Cocheira Ilsa; **Barqueiro Tobias** (barco) |
| Solmorto | Bigorna do Sol (até Montante de Obsidiana e Arco Longo), Alquimia das Dunas (até Cajado do Necromante e Manto Sombrio) | Cameleiro Rashid |
| Fortefrio | Forja do Gelo Eterno (Couraça de Obsidiana, Cota do Patrulheiro…), Runas de Fortefrio | Trenzeira Inga |
| Vilarejos da Floresta / Planícies / Deserto / Neve | uma barraca por bioma (Barraca do Vilarejo, Barraca das Planícies, Tenda do Deserto, Armazém da Neve): poções e peças do nível da região | — |
| Enseada do Sol Poente, Cabo Gelado | — | Barqueira Mara, Barqueiro Sven |

Além deles há taverneiros, guardas, moradores e mercadores só de conversa.
As Ruínas de Valgelo não têm NPCs.

**Viagem rápida** (`scripts/world/travel.gd`; dados no bloco `travel` de
`world_layout.json`):

- **Carroça** entre as 5 cidades grandes (Bastião, Altarrubra, Porto da
  Bruma, Solmorto, Fortefrio): fale com o cocheiro → "Quero viajar de
  carroça." → lista com os destinos e o preço.
- **Barco** do Porto da Bruma para a Enseada do Sol Poente (sempre aberta)
  e o Cabo Gelado.
- Preço = base + distância × valor por célula, arredondado a 5 (carroça:
  10 + 0,3/célula; barco: 30 + 0,25/célula).
- Só aparecem destinos **já visitados** (névoa do mapa-múndi), menos os
  "sempre abertos". A tela escurece e você chega ao lado do cocheiro/
  barqueiro de lá.

## Quests

As **37 missões** ficam em `data/quests.json`. Você pode aceitar várias de
uma vez. O painel abaixo do minimapa e os mapas mostram até três objetivos
por vez. Abra a aba **Missões** do [menu de personagem](#menu-de-personagem-abas)
e pressione **A**, **Enter** ou clique em uma missão para colocá-la em
primeiro lugar. O destaque dourado fica salvo com a partida.

### Pedidos independentes

Há 11 coletas, 8 caçadas e 11 missões de chefes. Cada pedido pode ser feito
uma vez, sem pré-requisitos. Os abates contam a partir do aceite. A coleta
aproveita materiais que você já tenha na mochila e só consome a quantidade
pedida. O diário indica a quem entregar e onde encontrar essa pessoa.

| Onde procurar | Quem procurar | Objetivo |
|---|---|---|
| Bastião do Carvalho, a nordeste da praça | Costureira Lia | Reunir 4 Sedas de Aranha |
| Trigal Cinzento | Camponesa Rosa | Derrotar 5 Goblins Pardos |
| Porto da Bruma | Escrivã Alda | Recuperar 4 Bolsas Roubadas dos Bandoleiros |
| Solmorto | Tecelã Nara | Reunir 4 Bandagens de Múmia |
| Fortefrio | Boticária Saga | Reunir 3 porções de Gel Congelado |
| A oeste do Coração da Cratera | Astrônoma Íris | Derrotar o Coração da Estrela Caída |

### Sete missões da história de Bastião

Cada seta indica um pré-requisito.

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
| Acima do orbe de vida | **Selo de pontos** (só aparece com pontos livres; pulsa). O número = pontos de **talento**; a **bolinha azul** = há pontos de **skill** (v9). Clique nele (ou `P`): abre a aba Talentos, ou a aba **Skills** se só houver pontos de skill |
| Canto inferior direito | **Orbe de mana** (azul) e, acima dele, o **ouro** (moeda + número) |
| Base da tela (linha fina, de ponta a ponta) | **XP** até o próximo nível |
| Centro de baixo | **Barra de ação** (v13, estilo MMO): moldura contínua com slots quadrados encostados. O 1º slot (moldura dourada, separado) é o [ataque padrão](#ataque-padrão) (clique para trocar); depois os 5 slots. Cada slot: tecla no canto de cima à direita, botão do controle num selo colorido embaixo à esquerda (lidos do Input Map), recarga em varredura escura com os segundos no meio, ícone azulado sem mana/vigor e brilho ao lançar. Nome, custo e teclas no tooltip |
| Superior direito | **Minimapa** e, abaixo dele, o **tracker de quests** |
| Topo central | **Barra do chefe** (nome, nível e vida) quando você está lutando com um chefe; avisos curtos ("toasts") logo abaixo; **aviso vermelho** "Região perigosa: … (Nv X–Y)" ao entrar numa região muito acima do seu level (v7); faixa **"Nível N"** ao subir de nível (some sozinha, não pausa) |
| Sobre os inimigos | **Placa** com nome, nível e vida (v9: placas que se cobririam se **empilham** para cima, no máx. 3 andares) |
| Sobre os NPCs | "!" (quest disponível) ou "?" (entregar/falar) |

- Os orbes mostram só o número atual, pequeno. **Passe o mouse** sobre o
  **selo de nível** para ver o resumo completo (nível, XP, vida, vigor e
  mana). Desde as pendências da v9 os orbes e a linha de XP **deixam o
  clique passar** (`mouse_filter` IGNORE), então clicar em cima deles
  ataca normalmente.
- As texturas dos orbes, do selo de nível, do selo de talentos e da moeda
  são geradas por script (`tools/build_ui_textures.py`, função
  `hud_v8()`); a linha de XP e o arco de vigor são desenhados em código.
  Nenhuma geração PixelLab.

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
- **Grupos** (v9): placas que colidem sobem em andares, por prioridade
  (alvo travado > mouse em cima > chefe > mais perto); as que passariam
  de 3 andares somem. O alvo travado fica sempre visível e no lugar.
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
| **Talentos** | `P` / `Start` / clique no selo de pontos | A árvore livre de 16 ramos e a barra de magias (ver [Árvore livre](#árvore-de-talentos-livre-v9)). Com pontos livres a aba mostra "Talentos (N)" |
| **Skills** | trocando de aba / clique no selo (só pontos de skill) | (v9) As **10 skills**: pontos/teto (100), o que cada uma afeta, multiplicador atual (dano; na Defesa o da armadura, na Sagrada o das curas) e o botão **`+`** para gastar ponto. No topo: pontos livres e o **arquétipo** atual (nome, descrição, por quê e parecidos) |
| **Mapa** | `M` / `R3` | O mapa-múndi (ver [O mapa](#o-mapa)) |
| **Missões** | trocando de aba | Diário de quests: em andamento (na cor do marcador) e concluídas, com descrição, progresso, quem deu e recompensa |

- **Trocar de aba**: clique na aba, `Q` / `E` (teclado) ou `LB` / `RB`
  (controle). O cabeçalho lembra: "◀ Q / LB" e "E / RB ▶".
- **Atalhos**: com o menu aberto, o atalho de **outra** aba troca para
  ela; o atalho da **mesma** aba fecha o menu (ex.: `I` abre e `I` fecha).
- **Voltar e fechar**. Na árvore de talentos, `B` volta à classe atual na
  lista. Na lista, `A` entra na árvore e `B` fecha o menu. Ao escolher ou
  trocar um slot, `Esc` ou `B` primeiro cancela a edição. Para fechar o
  menu diretamente, use `Esc` ou o botão "Fechar".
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
  **elite** dá ×2,5 de ouro e +1 sorteio de item. O **chefe** dá ×6
  de ouro, +2 sorteios de item e pode derrubar um lendário.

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

- Durante a partida, pressione **Esc** ou clique em **Partidas** no menu
  do personagem. A pausa permite continuar, salvar, carregar ou voltar ao início.
- Há três espaços independentes. O seletor mostra arquétipo, nível, mapa e data.
  Salvar por cima de outro arquivo pelo menu pede confirmação.
- O primeiro **F5** de uma partida nova abre o seletor. Depois disso,
  **F5** sobrescreve o espaço ativo e **F9** recarrega esse espaço diretamente.
  Salve antes de sair ou de carregar outro personagem.
- Os arquivos JSON ficam em `user://save_slot_1.json`, `user://save_slot_2.json`
  e `user://save_slot_3.json`. No Windows, a pasta padrão é
  `%APPDATA%\Godot\app_userdata\TibiaLikeRPG\`. O save anterior ocupa o espaço 1.
- O save guarda: arquétipo (só o nome; é recalculado pelas skills),
  **pontos de cada skill e pontos de skill livres** (v9), **aparência** (pele/cabelo/roupa), **mapa atual** e posição (sempre o centro do tile), HP/mana/stamina, XP/level,
  inventário + ouro, equipamento, barra de magias (e, desde a v8,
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
- **Save com classe (v9, versão 4)**: ao carregar um save de antes da v9
  (versão 3 ou menor), a classe vira uma distribuição de skills
  equivalente (`SaveSystem.LEGACY_CLASS_SKILLS`: Cavaleiro = Lâminas 3,
  Defesa 5, Pesadas 2; Mago = Elemental 5, Sagrada 4, Defesa 1; Paladino =
  Arquearia 4, Sagrada 3, Defesa 3), você recebe **1 ponto de skill livre
  por nível já ganho**, todos os **pontos de talento voltam** (ranks
  zerados; magias de talento saem da barra) e o skill-up por uso antigo é
  descartado. Inventário, equipamento, posição e mundo ficam. Ao salvar, o
  arquivo vira **versão 4** — que versões anteriores não leem. **Faça uma
  cópia** antes.
- **Cache** (pendências da v9): `user://cache/` guarda a walkability do
  Grid e a imagem do mapa-múndi de cada mapa (com assinatura: se o mapa
  mudar, é refeito sozinho). Pode apagar à vontade — não é save.
- **Não** guarda: mobs vivos e corpos (renascem/somem), cooldowns e buffs, e
  itens que estavam no chão (as ervas voltam ao reabrir o jogo).
- Saves antigos (de antes dos talentos) carregam normalmente: você recebe
  os pontos de talento retroativos (level − 1) e começa na cidade; magias
  que vinham de pergaminho saem da barra. Save de antes da v6 (versão 1,
  sem aparência) carrega com as cores padrão.
- Para testar sem tocar neste arquivo: [save
  alternativo](#testar-sem-mexer-no-seu-save).
- Para recomeçar do zero, escolha **Novo jogo** na tela inicial.

## Interface (tema medieval)

- **Painéis** (menu de personagem, loja, diálogo, saque, seletor de
  ataque, criação de personagem, seletor de portal, caixas de
  confirmação): fundo de **pergaminho** com moldura de **madeira**,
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
- **Árvore** (v9): nomes longos de ramos, nós e slots **encolhem a fonte**
  (`PerkTree.fit_font`) em vez de cortar ("Mago de Batalha", "Maldição da
  Fraqueza").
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
- **Chefes das dungeons por bioma** (v7 parte 4): 10 por recolor,
  ampliação e contorno de aura a partir de mobs existentes
  (`tools/build_bosses_v7.py`, 0 gerações) e o **Wyrm Branco** com arte
  própria do PixelLab (**13 gerações**, sheet `pl_mob_wyrm_branco`).
- **NPCs das cidades** (v7 parte 5): 18 sheets por recolor das sheets dos
  NPCs existentes, por bioma (`tools/build_npcs_v7.py`, 0 gerações).
- **Habilidades da v9**: ícones por código (`tools/build_icons_v9_t1.py`,
  `tools/build_icons_v9_t2.py`) e 64 efeitos novos em `data/vfx.json`
  (0 gerações). Transmutações e invocações reaproveitam sprites com
  tint/escala.
- **Transições de bioma** (pendências da v9): 210 tiles de mistura por
  código (`tools/build_biome_blend.py` → `assets/tiles/biome_blend.png`,
  source 2 do TileSet; 0 gerações).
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
e saem com código 0 (ok) ou 1 (falhou). Passo a passo completo, com o
`APPDATA` isolado para **não tocar no seu save**, em
[`docs/adding_content.md`](docs/adding_content.md#rodar-as-validações-headless).
Resumo para rodar no PowerShell, na pasta do projeto:

```powershell
$godot = "C:\Users\eduar\Downloads\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe"
$env:APPDATA = "$env:TEMP\tibialike_test_appdata"   # NUNCA pule esta linha
New-Item -ItemType Directory -Force $env:APPDATA | Out-Null
$qa = "$env:TEMP\tibialike_qa"; New-Item -ItemType Directory -Force $qa | Out-Null
# uma checagem (troque o nome do arquivo):
& $godot --headless --path . --script res://tools/check_skills_v9.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"
```

Resultado na entrega da rodada noturna (2026-12-23; todas com **0
falhas**, save isolado):

| Checagem (`tools/…`) | O que confere | Resultado |
|---|---|---|
| `check_tile_collisions.gd` (sem `--save-path`) | NPCs, spawners, baús, escadas e spawn points no centro de tile livre, fora das zonas seguras — mundo, Cripta, Caverna e as 11 dungeons novas | 0 problemas em 14 mapas |
| `check_paperdoll.gd` | camadas do paper doll de todo item (inclusive lendários) | ok |
| `check_journey_v5.gd` | personagens jogam cidade → Cripta → Caverna, save/load, chefes | 1474 ok |
| `check_appearance_v6.gd` | criador de personagem e save antigo v1 | 171 ok |
| `check_regions_v7.gd` | regiões, level/escala dos mobs, loot por tier, aviso, F11 | 784 ok |
| `check_legendaries_v7.gd` | os 15 lendários: esquema, arte, efeitos, único por save | 445 ok |
| `check_v7_integration.gd` | regiões × lendários no jogo real (drop, corpo, save, magia de área, loja) | 52 ok |
| `check_overworld_v7.gd` | mundo grande: layout, atlas, tudo alcançável a pé, regiões, spawners, placas (inclusive desembarques), entradas abertas, migração | 227 ok |
| `check_perf_v7.gd` | desempenho num mapa sintético 600 × 450. **Precisa de `--fixed-fps 60`** antes do `--script` | 55 ok |
| `check_mobs_v7_n1.gd` / `_n2.gd` / `_v.gd` | (v7 parte 3) mobs novos e variantes: nasce, anima, placa, ataca, morre, cadáver, loot | 295 / 223 / 498 ok |
| `sim_balance_v7.gd` | simulação dos pools de `biome_mobs` (só alerta) | 0 alertas |
| `check_hud_v8.gd` | (v8) orbes, vigor, XP, faixa de nível, selo, nada se sobrepõe (com `--shots=` sem `--headless`: prints) | 142 ok |
| `check_controls_v8.gd` | (v8) ataque padrão, seletor, travar mira, input map sem teclas repetidas | 81 ok |
| `check_menu_v8.gd` | (v8) menu com abas, inventário, Skills, Missões, loja e saque (com `--shots=`: prints) | 115 ok |
| `check_dungeons_v7.gd` | (v7 parte 4) as 11 dungeons: mapa, regiões, população, chefe, baú, entrada e volta (`FromDungeon_<id>`) | 496 ok |
| `check_cities_v7.gd` | (v7 parte 5) NPCs nas cidades/vilarejos, lojas, carroça e barco (preço, só visitados), confirmação de lendário, F8 (com `--shots=`: prints) | 886 ok |
| `check_skills_v9.gd` | (v9 S) skills, fórmulas, pontos, criação, arquétipo, kit, sem trava de classe, migração v3 → v4 | 258 ok |
| `check_ui_v9.gd` | (v9 U) árvore livre (16 ramos, busca, filtro, compra), aba Skills, selo (com `--shots=`: prints) | 100 ok |
| `check_abilities_v9_t1.gd` | (v9 T1) os 8 ramos físicos: cada habilidade lança e faz efeito | 181 ok |
| `check_abilities_v9_t2.gd` | (v9 T2) os 8 ramos mágicos: invocações, transmutação, portal, maldições, curas, ressurreição | 118 ok |
| `check_v9_integration.gd` | (QA v9) 5 personagens criados por pontos jogando com IA de verdade no mundo e em dungeon, portal, mira em alvo liberado, save v3 → v4; falha com qualquer erro de script | 119 ok |
| `sim_balance_v9.gd` | (QA v9) 9 builds (perfil + árvore + rotação) contra todos os pools e chefes; alerta se uma build for inútil ou trivial | 0 alertas |
| `check_weapons_v11.gd` | (v11 W) tipos de arma, itens novos e reclassificados, ordem dano/velocidade, simulação de DPS por família (0 alertas), 2 mãos, dual wield, lança, martelo, crítico, focos, peso, save, UI da mão oposta, loja, kit | 453 ok |
| `check_v12_slots.gd` | Magias de arco, equipamento, somatórios, passivos, comparação, compatibilidade com saves antigos, 11 espaços de equipamento e 15 itens base | 534 ok |
| `check_rings.gd` | Ícones e obtenção dos anéis, atalhos do controle, bônus, lançamento das magias concedidas e persistência | 95 ok |
| `check_pending_v9.gd` | (pendências) tempo de carga com/sem streaming, pedaços de tiles, cache do Grid, placas sem sobreposição, aviso some na cidade, caminhos após as transições, cor do xamã, clique no HUD | 40 ok |

O `check_perf_v7.gd` só roda com `--fixed-fps 60` **antes** do `--script`
(sem ela ele recusa e sai com código 1); no `check_pending_v9.gd` ela é
opcional:

```powershell
& $godot --headless --fixed-fps 60 --path . --script res://tools/check_perf_v7.gd -- --save-path=$qa/
```

Os `sim_balance_v7.gd` e `sim_balance_v9.gd` não são checagens de
regressão comuns: imprimem uma tabela (golpes para morrer, tempo para
matar e **margem** de cada luta) para você ler ao mexer em stats/levels;
só saem com código 1 se algum limite de sanidade falhar. Como ler:
[`docs/adding_content.md`](docs/adding_content.md#rodar-a-simulação-de-balanceamento-sim_balance_v7gd).

## Estrutura do projeto

```
scenes/          Cenas .tscn (+ scripts de cena: player.gd, main.gd, UI)
  player/        Player (Stats, Inventory, Equipment, SpellCaster, Visual como filhos)
  enemies/       enemy.tscn genérico (vira qualquer mob via mob_id)
  npcs/          npc.tscn genérico
  combat/        projectile.tscn, corpse.tscn
  world/         mapas world_overworld/crypt/cave e world_dg_<id> (11 dungeons por bioma;
				 overworld e dungeons novas são gerados), TileMaps (*_tiles.tscn;
				 town_tiles = fonte da cidade), spawner, baú, item no chão
  ui/            HUD (orbes hud_orb, linha de XP hud_xp_line), menu de personagem
				 com abas (character_menu, skills_tab, quest_log_tab), minimapa,
				 mapa-múndi (world_map), MapRender, placas, barra de magias, seletor
				 do ataque padrão (attack_picker), inventário, diálogo, loja, loot,
				 árvore livre (perk_tree), criação de personagem (class_select),
				 SkillUI (skill_ui: nomes/cores/ícones das skills), seletor de portal
				 (portal_picker); helpers UIPause, UIFocus, ItemInfo/ItemDetails/
				 ItemButton/ItemLabel
scripts/
  globals/       Autoloads (GameState, EventBus, *DB, QuestLog, SaveSystem, PerkSystem,
				 LegendaryRegistry, WorldRegions, MapFog) + SpriteLookup
  combat/        Stats (skills v9), SpellCaster, Projectile, AreaFX, MeleeFX, Corpse,
				 ItemEffects, TargetMarker (marcador da mira travada)
  abilities/     (v9) scripts das habilidades "ability" da árvore livre: ability_util e
				 arcane_util (utilitários), invisibility, weapon_enchant, traps, movement,
				 strike, volley, shout, counter, summon, transmutation, portal,
				 portal_gate, curse, heal_area, chain, drain, arcane_strike, arcane_hooks
  allies/        (v9) Ally: invocações com IA (segue o dono, ataca o alvo dele)
  inventory/     Inventory, Equipment, ItemPickup
  enemies/       Enemy (IA)
  npcs/          NPC
  world/         WorldManager e Grid (autoloads), GridMover, GameMap, MapExit, SafeZone,
				 EnemySpawner, BossBehavior, Chest, Travel (carroça/barco),
				 TileStreamer (pedaços de tiles perto do player)
  visual/        CharacterVisual (paper doll das sheets PixelLab + fallback) e LpcAppearance
  vfx/           VFX (autoload): efeitos, auras, números de dano, tremor
data/            JSON de conteúdo (items, mobs, spells, perks, quests, dialogues,
				 shops, classes, archetypes, chests, appearance, vfx,
				 character_options, regions, loot_tiers, world_layout) + debug.json
				 (modo de teste)
  perks/         (v9) ramos da árvore livre: physical.json (8) e arcane.json (8)
  spells/        (v9) habilidades dos ramos: physical.json e arcane.json
assets/          chars/ (sheets PixelLab dos personagens), sprites/ (ícones,
				 projéteis, fallbacks), tiles/ (atlas world_tiles + biome_tiles +
				 biome_blend e fontes PixelLab em src_v6/ e src_biomes/),
				 shaders/ (troca de paleta), ui/ (tema, texturas, fontes),
				 vfx/ (texturas de partícula) e CREDITS.md
tools/           Scripts de geração/validação (sheets PixelLab, correções de sheet,
				 atlas de tiles, TileMaps, dungeons (build_dungeons_v7.gd), chefes
				 (build_bosses_v7.py), NPCs (build_npcs_v7.py), transições de bioma
				 (build_biome_blend.py), gerador do mundo build_overworld.gd,
				 colisões/alinhamento, tema da UI, texturas de VFX, ícones, checagens
				 check_*.gd e simulações sim_balance_*.gd)
docs/            Documentação
```

Documentação:
- [`docs/architecture.md`](docs/architecture.md) — como o código está organizado e por quê.
- [`docs/adding_content.md`](docs/adding_content.md) — receitas passo a passo
  (itens, mobs, magias, habilidades "ability", ramos, arquétipos,
  aparência, mapas/dungeons, NPCs/lojas/viagem, baús, quests, input,
  validações).
- [`docs/devlog.md`](docs/devlog.md) — histórico do desenvolvimento e decisões.
- [`docs/resumo_manha.md`](docs/resumo_manha.md) — resumo da rodada
  noturna (o que entrou, como testar em 10 passos, decisões pendentes).
- [`docs/roadmap_v9.md`](docs/roadmap_v9.md) — plano e status da v9
  (personagem sem classe, árvore livre).
- [`docs/roadmap_v8.md`](docs/roadmap_v8.md) — plano e status da v8
  (controles e interface).
- [`docs/roadmap_v7.md`](docs/roadmap_v7.md) — plano da v7 (mundo grande,
  biomas, level por área, lendários) e status das partes 1 a 5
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
	- ✅ 10l — Rodada v9: personagem sem classe (10 skills por pontos,
	  criação, 16 arquétipos informativos, sem trava de item), árvore livre
	  de 16 ramos com ~60 habilidades (invisibilidade, encantamentos,
	  armadilhas, invocações, transmutação, portais, maldições,
	  ressurreição), save v4 com migração, QA de balanceamento (ver
	  `docs/roadmap_v9.md`)
	- ✅ 10m — Rodada v7, partes 4–5: 11 dungeons por bioma com chefes e
	  baús; 65 NPCs, 12 lojas, carroça e barco, confirmação de venda de
	  lendário, F8 (ver `docs/roadmap_v7.md`)
	- ✅ 10n — Pendências da noite: carga do mundo por streaming e cache,
	  placas empilhadas, aviso que some na cidade, transições de bioma,
	  cor do xamã, clique sobre o HUD
	- ⏳ Próximo: decisões do [resumo da manhã](docs/resumo_manha.md)
	  (dificuldade dos chefes, loot do baú por arquétipo, builds frágeis
	  contra chefes)

## Solução de problemas

- **"Cannot open project"**: confirme que está abrindo o `project.godot`, não a pasta inteira.
- **Tela preta ao rodar**: verifique em *Project → Project Settings →
  Application → Run → Main Scene* se aponta para `res://scenes/main.tscn`.
- **Erro de autoload**: confirme em *Project Settings → Globals → Autoload*
  que `GameState`, `EventBus`, `ItemDB`, `MobDB`, `DialogueDB`, `ShopDB`,
  `QuestDB`, `QuestLog`, `SpellDB`, `PlayerClassDB`, `SaveSystem`,
  `PerkSystem`, `WorldManager`, `Grid`, `VFX`, `LegendaryRegistry`,
  `WorldRegions` e `MapFog` estão registrados.
- **O jogo demora um pouco mais para abrir na 1ª vez depois de um `git
  pull`/regerar o mapa**: é o cache em `user://cache/` sendo refeito
  (~0,85 s em vez de ~0,4 s). Desde as pendências da v9 o mundo é
  desenhado em **pedaços de 32 × 32 tiles** perto do player
  (`TileStreamer`) e fica na memória durante as dungeons. Se algo do mapa
  parecer desatualizado, apague `user://cache/` (só cache).
- **Tile some/aparece na borda da tela ao andar muito rápido (teleporte)**:
  os pedaços longe do player entram aos poucos (orçamento por quadro); o
  anel mais próximo carrega na hora. Espere um instante.
- **`M` abriu um mapa grande em vez de trocar o minimapa**: desde a v7
  parte 2, `M` é o mapa-múndi e o minimapa é `N`.
- **`L3` não troca mais o minimapa** (v8): `L3` agora trava a mira; o
  minimapa no controle foi para o botão `Share` (botão 15 do Godot). Se o
  seu controle não tem esse botão, use `N` no teclado.
- **Subi de nível e não abriu a janela de talentos** (v8): é de propósito.
  Aparece a faixa "Nível N" e o selo de pontos acima do orbe de vida;
  clique nele ou aperte `P`.
- **`E` trocou de aba em vez de interagir**: com o menu aberto, `Q`/`E`
  trocam de aba (o jogo está pausado). Feche o menu (`Esc`) para
  interagir.
- **Não acho a tela de escolher classe**: desde a v9 não há classe — a
  tela é "Crie seu personagem", com pontos de skill. A "classe" que
  aparece é o **arquétipo**, só um nome (ver [Skills e
  arquétipo](#skills-e-arquétipo-v9)).
- **Carreguei um save antigo e estou com pouca vida/mana** (v9): a
  migração devolve **pontos de skill livres** (1 por nível) e os pontos de
  talento, mas eles só contam depois de gastos. Abra a aba **Skills**
  (clique no selo de pontos) e distribua; depois a aba Talentos.
- **Sumiu Redemoinho / Pisão / Tiro Triplo / Bênção… da barra** (v9): as
  árvores antigas das 3 classes saíram e essas magias não estão em nenhum
  ramo novo. Procure na árvore livre (busca) um equivalente — ex.:
  Turbilhão (Bárbaro), Disparo Múltiplo e Chuva de Flechas (Arqueiro),
  Círculo de Cura (Curandeiro).
- **Portal não mostra nenhum destino**: só aparecem cidades/vilarejos que
  você **já visitou** (a névoa do mapa-múndi conta). A mana volta se você
  cancelar.
- **Cocheiro só oferece uma cidade (ou nenhuma)**: a carroça também só vai
  a cidades já visitadas. Ande (ou teleporte, no modo de teste) até elas
  uma vez.
- **Minha invocação sumiu**: aliados somem ao trocar de mapa (entrar/sair
  de dungeon, viajar), quando o tempo acaba ou quando morrem.
- **Meu ataque do clique virou outra coisa**: alguém trocou o [ataque
  padrão](#ataque-padrão). Clique no 1º slot (dourado) da barra e escolha
  de novo. Se o ataque era uma magia de talento e você resetou a árvore,
  ele volta sozinho para o padrão do kit.
- **Escada com grades / "Em breve"**: era antes da v7 parte 4 — hoje as
  11 entradas abrem. Se ainda aparecer, o overworld está desatualizado:
  rode `tools/build_overworld.gd` (ver [`docs/adding_content.md`](docs/adding_content.md)).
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
- **Save antigo com comportamento estranho**: preserve o arquivo e
  comece uma partida em outro espaço (ou teste com um [save
  alternativo](#testar-sem-mexer-no-seu-save)).
- **Escolhi uma cor e ela quase não aparece**: a armadura inicial cobre a
  túnica e o elmo/gorro cobre o cabelo; tire a peça no inventário para ver.
  Peças equipadas nunca mudam de cor.
- **F8 dá lendários / F10 dá ouro / F11
  sobe level / F12 deixa imortal / botão direito no mapa-múndi
  teleporta**: é o modo de teste (`data/debug.json`, `"enabled": true`).
  Troque para `false`.
- **Morro muito rápido na Neve/Cratera mesmo no level da faixa**: elites
  (Yeti, Trolls, Golem, Horror do Vazio) são feitos para exigir poção/cura.
  Pela simulação da v9, builds de **assassino, arqueiro e mago puro**
  dependem de poção contra chefes (pendência). Ponha alguns pontos em
  Defesa ou Sagrada (cura). Para só olhar os mobs, use o godmode (F12).
- **O chefe morreu rápido demais**: pendência conhecida da v9 — builds
  fortes no level da faixa matam os chefes novos depressa. Decisão no
  [resumo da manhã](docs/resumo_manha.md).
- **Mob com o mesmo nome muito mais forte que o normal**: é o level da
  região (v7). Veja o nível na placa; a sala do chefe e as partes fundas
  das dungeons têm faixa bem mais alta.
- **Nunca cai lendário**. Procure chefes de masmorra e os baús especiais
  de áreas avançadas. Cada lendário só pode ser obtido uma vez por save.
  Para testar, ver [Testar a
  v7](#testar-a-v7-regiões-aviso-e-lendários).
- **Save sumiu depois de rodar testes**: os testes/validações headless usam
  a mesma pasta `user://` do jogo. Rode-os sempre com `APPDATA` isolado
  (ver [`docs/adding_content.md`](docs/adding_content.md#rodar-as-validações-headless))
  e faça cópia do `save_slot_1.json` se ele for importante.
