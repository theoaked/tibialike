# Plano noturno (2026-12-22 → manhã de 2026-12-23)

O usuário pediu para o coordenador seguir sozinho até de manhã e entregar
uma versão com tudo o que estava pedido e no backlog. Merge na `main` sem
pedir ok (liberado), sem push. Mesmas regras de sempre: agentes por papel
em worktrees, save real nunca tocado, checagens antes de cada merge,
PixelLab só se indispensável (teto da noite: 60 gerações).

Fila (fazer em ordem; marcar aqui ao concluir cada item):

1. [x] **v8 — controles e interface** (`docs/roadmap_v8.md`): esperar K e M,
   mesclar, remover o toast duplicado de level-up e o `perk_level_up`
   restante, QA + docs da v8. (mesclada até edb1563; docs v8 em andamento)
2. [x] (mesclada até 44ccc81; falta QA de jogo + docs) **v9 — personagem sem classe** (`docs/roadmap_v9.md`, inclusive o
   backlog de habilidades: transmutação, portais, invocações,
   invisibilidade, encantamentos, mais variedade): coordenador faz antes o
   carregamento de `data/perks/*.json` e `data/spells/*.json`; agentes S,
   T1, T2, U; depois QA (balanceamento) + docs.
3. [x] (mesclada 9e30d2a; falta docs) **v7 parte 4 — dungeons por bioma**: abrir as 11 entradas "Em breve"
   com dungeons geradas (gerador de dungeons atual), chefes por bioma e
   loot forte; cataclismo com o melhor loot.
4. [x] (mesclada; falta docs) **v7 parte 5 — vida nas cidades**: NPCs (recolor de sheets
   existentes), lojas por cidade, barco no porto e carroças entre cidades.
5. [x] (mesclada 2fe700f; QA v9 0efe216; checagens finais todas ok) **Pendências**: travada de carga do overworld (chunks/cache),
   placas de nome sobrepostas, confirmação ao vender lendário, tecla de
   teste que dá os 15 lendários, aviso de perigo que persiste, transições
   entre biomas, cor do projétil do xamã.
6. [ ] **Resumo da manhã**: `docs/resumo_manha.md` com o que entrou, como
   testar (F5 no editor; F10/F11/F12, teleporte), o que ficou pendente e as
   gerações gastas.

Retomada: um cron desta sessão manda "continue o plano noturno" de tempos
em tempos. Ao receber, ler este arquivo, ver o estado (`git log`, agentes
rodando) e seguir do próximo item aberto; se houver agentes rodando, só
esperar.
