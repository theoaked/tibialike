# TibiaLikeRPG

RPG single-player 2D top-down inspirado em Tibia, feito em **Godot 4.6**.

## Pré-requisitos

1. Baixe o **Godot 4.6 Standard** — https://godotengine.org/download/windows/
2. Extraia o `.zip`. Não precisa instalar — é um executável só (`Godot_v4.6-stable_win64.exe`).

> Use a versão **Standard**, não a `.NET`/`Mono` (não usaremos C#).

## Como abrir o projeto

1. Abra o `Godot_v4.3-stable_win64.exe`.
2. No Project Manager, clique em **Import**.
3. Selecione o arquivo `project.godot` desta pasta.
4. Clique em **Import & Edit**.

## Como rodar o jogo

- Dentro do editor, pressione **F5** (ou clique no botão ▶ no canto superior direito).
- Na primeira vez ele perguntará qual é a cena principal — já está configurado em `project.godot` para `scenes/main.tscn`, então deve rodar direto.

### Controles atuais (MVP etapa 1-5)

| Tecla | Ação |
|---|---|
| `W A S D` ou setas | Mover |
| `Mouse esquerdo` (segurar) | Atacar inimigos próximos (consome stamina) |
| `E` | Interagir (placeholder) |
| `I` | Abrir/fechar inventário |

### HUD

Canto superior esquerdo mostra HP, Mana, Stamina, Level e XP. Mana e stamina
regeneram com o tempo (configurável em `Player → Stats` no inspector).

### Combate

- Há 2 ratos no mapa. Eles te perseguem dentro do aggro range e batem em
  melee com cooldown. Cada hit deles tira 4 HP.
- Você bate ao segurar o mouse esquerdo: cada swing custa 15 stamina, faz 12
  de dano, e atinge inimigos dentro de uma área circular ao seu redor.
- Matar um rato dá 25 XP. Subindo de level, o XP necessário sobe (`level * 100`).
- Se você morrer, o player respawna no ponto inicial com HP cheio.

### Inventário e loot

- Você começa com 2 poções de cura e 1 de mana.
- Mate ratos: dropam 1 cauda + 3 moedas (loot fixo, definido em `data/mobs.json`).
- Andar em cima dos drops adiciona ao inventário automaticamente. Moedas vão pra carteira separada (canto do HUD).
- Pressione `I` pra abrir o inventário. Click em poção pra usar (cura HP/mana).
- Se o inventário estiver cheio, o pickup permanece no chão.

## Estrutura do projeto

```
scenes/      Cenas .tscn (player, mapas, UI, inimigos, npcs)
scripts/
  globals/   Autoloads (singletons): GameState, EventBus, SaveSystem
  combat/    (futuro) regras de dano, hitboxes
  inventory/ (futuro) inventário, items, equipamento
  quests/    (futuro) sistema de quests
  dialogue/  (futuro) sistema de diálogo
data/        JSON de conteúdo (items, mobs, quests, classes, diálogos)
assets/      Sprites, tiles, audio, fontes
docs/        Documentação de manutenção
```

Veja [`docs/architecture.md`](docs/architecture.md) para a visão geral da arquitetura
e [`docs/adding_content.md`](docs/adding_content.md) (futuro) para como adicionar conteúdo novo.

## Roadmap

1. ✅ Setup do projeto Godot, estrutura, README
2. ✅ Player movendo num mapa simples
3. ✅ HUD (HP/Mana/Stamina/XP)
4. ✅ Combate melee + mobs
5. ✅ Inventário + items + loot
6. ⬜ NPC vendedor + diálogo + moeda
7. ⬜ Sistema de quests + 1 quest
8. ⬜ Magias, ranged, skill-up
9. ⬜ Save/load JSON completo
10. ⬜ Mais conteúdo (classes, mobs, quests, dungeon)

## Solução de problemas

- **"Cannot open project"**: confirme que está abrindo o `project.godot`, não a pasta inteira.
- **Tela preta ao rodar**: verifique se em *Project → Project Settings → Application → Run → Main Scene* está apontando para `res://scenes/main.tscn`.
- **Erro de autoload**: confirme em *Project Settings → Autoload* que `GameState`, `EventBus` e `SaveSystem` estão registrados.
