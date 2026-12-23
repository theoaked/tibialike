# Bom dia! Resumo da noite (2026-12-23)

Tudo o que estava no plano noturno entrou e está na `main` local (sem
push). Todas as checagens automáticas passaram com **0 falhas**. Abaixo:
o que mudou, como testar em 10 passos e o que ficou para você decidir.

## O que entrou

1. **Personagem sem classe (v9)**. Na criação você distribui **10 pontos
   em 10 skills** (Lâminas, Armas Pesadas, Arquearia, Punhos, Defesa,
   Furtividade, Magia Elemental, Sombria, Sagrada e Natural; no máximo 5
   numa). Cada ponto dá +5% de dano/efeito no que a skill afeta e mais
   vida/mana/vigor. A cada nível: +1 ponto de skill e +1 de talento. O
   jogo mostra a **classe mais parecida** (16 arquétipos: arqueiro,
   ladrão, assassino, mago, mago de batalha, necromante, bruxo,
   feiticeiro, guerreiro, cavaleiro, paladino, bárbaro, monge, druida,
   xamã, curandeiro) — é só um nome. **Qualquer item serve para qualquer
   personagem.** A skill não sobe mais pelo uso.
2. **Árvore livre**: 16 ramos, 120 nós, ~60 habilidades novas, todos
   disponíveis para todo mundo — invisibilidade, encantamentos de arma
   (até de sangue), armadilhas, investida, salto, piscar, giro, chuva de
   flechas, provocação, contra-ataque, **invocações** (esqueleto, lobo,
   urso, corvos, totem…), **transmutação** (lobo, urso, corvo, sombra,
   gárgula, elemental de fogo e até **virar o inimigo**), **portal** para
   cidades visitadas, maldições, cura em área, escudo de mana e
   **ressurreição**. A aba Talentos tem busca e filtro por skill; a aba
   **Skills** é onde você gasta os pontos de skill.
3. **Save antigo**: é convertido sozinho (a classe vira pontos de skill e
   os pontos de talento voltam). Faça uma cópia do `save_slot_1.json`
   antes de abrir com o seu personagem de verdade.
4. **11 dungeons por bioma** (as escadas que diziam "Em breve"), cada uma
   com chefe, baú e mobs do bioma. O **Wyrm Branco** (Neve) tem arte nova;
   os outros chefes são mobs recoloridos e ampliados.
5. **Vida nas cidades**: **65 NPCs** nas cidades e vilarejos, **12 lojas**
   novas, **carroça** entre as 5 cidades grandes e **barco** no Porto da
   Bruma. Vender um lendário agora pede confirmação.
6. **Pendências resolvidas**: o mundo carrega em ~0,4 s (era ~3 s), a
   volta de dungeon em ~0,3 s; placas de nome não se sobrepõem; o aviso
   vermelho some ao entrar na cidade; as bordas entre biomas não são mais
   "escadinha"; a bola de fogo do xamã ficou laranja; clicar em cima dos
   orbes ataca.

## Como testar em 10 passos

Antes: confira que `data/debug.json` está com `"enabled": true` (modo de
teste) e, para não mexer no seu save, use um save de teste — no editor,
*Projeto → Configurações do Projeto* → ligue "Avançado" → *Editor → Run →
Main Run Args* = `-- --save-path=C:/temp/teste_noite/` (apague o campo
depois). Detalhes no README, seção "Testar sem mexer no seu save".

1. **Abra o Godot** (`Godot_v4.6.2-stable_win64.exe`), importe/abra o
   projeto e espere a importação dos PNGs terminar (barra no topo).
2. **F5** (no editor) roda o jogo. Com o save de teste vazio aparece a tela
   **"Crie seu personagem"**.
3. **Crie o personagem**: clique `+` nas skills (ou escolha uma
   **Sugestão**, ex.: Druida) e veja a "classe" mudar à direita. Marque
   "Ver equipamento inicial". Com os 10 pontos gastos, **"Começar
   aventura"**.
4. **F11** (5 níveis por vez — aperte 2–3 vezes) e **F10** (+ouro e +10
   pontos de talento). O selo acima do orbe de vida pisca: número =
   talentos, bolinha azul = pontos de skill.
5. **Aba Skills**: clique no selo (ou `P` e depois `Q`/`E` até "Skills") e
   gaste os pontos com `+`.
6. **Árvore livre** (aba Talentos, `P`): procure "Sumir" (Ladrão), "Chamar
   Lobo" (Druida), "Mimetismo" (Feiticeiro) e "Portal" (Curandeiro) e
   compre. Saia da cidade e teste nos mobs (com `Tab` você trava a mira
   num mob — o Mimetismo vira ele). **F12** (godmode) ajuda a ver tudo sem
   morrer.
7. **F8**: os 15 lendários na mochila (`I`). Tente vender um numa loja —
   tem que pedir confirmação.
8. **Teleporte**: `M` abre o mapa-múndi; **botão direito** num ponto leva
   você até lá (o aviso mostra a célula). Ex.: Altarrubra fica em
   (220, −5); a Caverna do Wyrm Branco em (180, −200).
9. **Dungeon**: teleporte para perto de uma entrada (tabela "Dungeons e
   chefes" do README; a Toca das Raízes fica em (−90, −40), a oeste do
   Bastião), suba até o nível da faixa com F11, `E` na escada, ache o
   **chefe** na última sala e abra o **baú**.
10. **Viagem**: no Bastião, fale com o **Cocheiro Tomé** (perto do portão
    leste) → "Quero viajar de carroça." Só aparecem cidades já visitadas
    (as que você visitou por teleporte contam). No **Porto da Bruma**, o
    **Barqueiro Tobias** leva à Enseada do Sol Poente e ao Cabo Gelado.

Se algo der erro, a aba *Saída* (embaixo, no editor) mostra a mensagem em
vermelho — copie e me mande.

## O que ficou para você decidir

1. **Os chefes estão fáceis demais?** Pela simulação, builds fortes no
   level da faixa matam os chefes das dungeons novas depressa. Posso
   subir a vida/dano deles (`tools/build_bosses_v7.py`, `MODS`) — mas
   veja o item 3 antes, porque as builds frágeis sofrem.
2. **Loot do baú pelo arquétipo**: o baú do chefe escolhe a variante
   (cavaleiro, mago ou paladino) pelo seu arquétipo — é o **único
   efeito real** da "classe informativa". Opções: (a) manter; (b) escolher
   pela skill mais alta (mais coerente com "sem classe"); (c) dar a mesma
   coisa para todos.
3. **Builds frágeis contra chefes**: assassino, arqueiro e mago "puros"
   dependem de poção contra chefes. Dá para reforçar (mais vida por ponto
   nessas skills, ou uma cura/defesa nos ramos delas) ou deixar assim
   (incentiva misturar Defesa/Sagrada).
4. **Save migrado com pouca vida**: até você gastar os pontos de skill
   devolvidos, o personagem antigo fica fraco. Posso distribuir os pontos
   livres automaticamente na migração, se preferir.
5. **Magias antigas sem ramo**: Redemoinho, Pisão, Tiro Triplo, Bênção,
   Grande Cura, Nova de Gelo, Escudo Arcano, Flecha Sagrada, Grito de
   Guerra e Pele de Ferro não estão em nenhum ramo da árvore nova. Volto
   com elas (num ramo ou espalhadas) ou apago?
6. Menores: não há reset de **skills** (só da árvore); os NPCs novos não
   dão quests (as 7 quests continuam no Bastião).

## Gerações PixelLab

**13** na noite (todas do Wyrm Branco), bem abaixo do teto de 60. Saldo
aproximado: **~882**. Todo o resto (chefes, NPCs, ícones, efeitos,
transições de bioma) foi feito por código.

## Onde ler mais

- `README.md` — "Testar a v9", "Testar a v7 parte 4", "Testar a v7 parte
  5", "Testar as pendências", controles completos e a tabela de
  checagens.
- `docs/devlog.md` — "Rodada v9", "Rodada v7 — parte 4/5", "Pendências
  (noite)": o que cada agente fez e por quê.
- `docs/adding_content.md` — receitas novas: habilidade com script, ramo,
  arquétipo, dungeon, NPC/loja/viagem, regerar o mundo com as transições.
