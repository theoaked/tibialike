# TibiaLikeRPG

RPG single-player 2D top-down inspirado em Tibia, feito em **Godot 4.6**.

## Pré-requisitos

1. Baixe o **Godot 4.6 Standard** — https://godotengine.org/download/windows/
2. Extraia o `.zip`. Não precisa instalar — é um executável só (`Godot_v4.6-stable_win64.exe`).

> Use a versão **Standard**, não a `.NET`/`Mono` (não usaremos C#).

## Como abrir o projeto

1. Abra o `Godot_v4.6-stable_win64.exe`.
2. No Project Manager, clique em **Import**.
3. Selecione o arquivo `project.godot` desta pasta.
4. Clique em **Import & Edit**.

## Como rodar o jogo

- Dentro do editor, pressione **F5** (ou clique no botão ▶ no canto superior direito).
- Na primeira vez ele perguntará qual é a cena principal — já está configurado em `project.godot` para `scenes/main.tscn`, então deve rodar direto.

### Controles atuais (MVP etapa 1-9)

| Tecla | Ação |
|---|---|
| `W A S D` ou setas | Mover |
| `Mouse esquerdo` (segurar) | Atacar inimigos próximos (consome stamina) |
| `1` | Magic Bolt (mana, projétil em direção ao mouse) |
| `2` | Disparo (stamina, projétil em direção ao mouse) |
| `3` | Cura (mana, restaura HP no próprio player) |
| `E` | Falar com o NPC mais próximo |
| `I` | Abrir/fechar inventário |
| `F5` | Quick save |
| `F9` | Quick load |
| `Esc` | Fechar loja aberta |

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
- Mate ratos: dropam 1 cauda + 5 moedas (loot fixo, definido em `data/mobs.json`).
- Andar em cima dos drops adiciona ao inventário automaticamente. Moedas vão pra carteira separada (canto do HUD).
- Pressione `I` pra abrir o inventário. Click em poção pra usar (cura HP/mana).
- Se o inventário estiver cheio, o pickup permanece no chão.

### NPCs, diálogo e loja

- Há 2 NPCs na cidade: o **Vendedor** (à esquerda) e a **Aldeã** (à direita).
- Chegue perto e aperte `E` para falar. O jogo pausa enquanto a caixa de diálogo está aberta.
- Clique nas opções pra responder. A opção "Quero ver suas mercadorias" do Vendedor abre a loja.
- Na loja: lado esquerdo é comprar (10 ouro por poção), lado direito é vender (50% do `value` do item por unidade). Botão "Fechar" ou `Esc` saem.
- Diálogos ficam em `data/dialogues.json` e o estoque da loja em `data/shops.json` — adicionar conteúdo é só editar JSON.

### Quests

- Fale com a **Aldeã** e aceite "O problema dos ratos": mate 3 ratos pra ela.
- O canto superior direito mostra a quest ativa e o progresso (`Ratos: x/3`).
- Volte e fale de novo após completar pra receber **50 ouro + 100 XP**.
- Quests vivem em `data/quests.json`. As ramificações de diálogo dependem do status da quest via `condition: "quest_status:<id>:<not_started|active|completable|completed>"`.

### Mira e feedback visual

- O cursor do sistema some e é substituído por uma **crosshair** que mostra exatamente pra onde os projéteis vão.
- Cada **swing melee** desenha um arco branco em volta do player na direção do mouse — feedback do golpe mesmo quando não acerta ninguém.

### Magias e ranged

- Player começa com 3 spells equipadas: Magic Bolt (1), Disparo (2), Cura (3).
- Projéteis voam na direção do **mouse** com alcance limitado e somem ao bater no inimigo ou na parede.
- Recursos: Magic Bolt e Cura gastam **mana**; Disparo gasta **stamina**. Ambos regeneram com o tempo.
- Cooldown por slot mostrado na barra inferior central.
- **Skill-up por uso**: cada acerto melee, cada projétil mágico e cada disparo somam pra trilha respectiva. A cada 10 usos, +1 nível na trilha → +2% dano daquela trilha. Mostrado no console (sem UI dedicada por enquanto).
- Spells vivem em `data/spells.json` — adicionar é só editar JSON e (opcional) ajustar `loadout` do `SpellCaster` no inspetor do Player.

### Respawn de mobs

- Os ratos agora saem de **spawners** (4 no mapa). Quando você mata um, o spawner espera **20s** e instancia outro na mesma posição.
- A quest da Aldeã conta kills, então o respawn não atrapalha — pelo contrário, dá pra continuar farmando após cumprir.

### Save / Load

- `F5` salva. `F9` carrega manualmente. Se houver um save no disco ao abrir o jogo, ele é **carregado automaticamente**.
- Arquivo: `user://save_slot_1.json` — no Windows, `%APPDATA%\Godot\app_userdata\TibiaLikeRPG\save_slot_1.json`. É JSON legível, dá pra inspecionar e até editar à mão.
- O save inclui: posição do player, HP/Mana/Stamina/XP/level, skills (melee/magic/ranged), inventário (slots + ouro), status e progresso de quests, e flags do GameState.
- Notificação aparece no topo do HUD ao salvar/carregar.
- Pra começar do zero, delete o arquivo `save_slot_1.json` antes de rodar.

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
6. ✅ NPC vendedor + diálogo + loja
7. ✅ Sistema de quests + 1 quest
8. ✅ Magias, ranged, skill-up + respawn de mobs
9. ✅ Save/load JSON completo
10. ⬜ Mais conteúdo (classes, mobs, quests, dungeon)

## Solução de problemas

- **"Cannot open project"**: confirme que está abrindo o `project.godot`, não a pasta inteira.
- **Tela preta ao rodar**: verifique se em *Project → Project Settings → Application → Run → Main Scene* está apontando para `res://scenes/main.tscn`.
- **Erro de autoload**: confirme em *Project Settings → Autoload* que `GameState`, `EventBus`, `ItemDB`, `MobDB`, `DialogueDB`, `ShopDB`, `QuestDB`, `QuestLog`, `SpellDB` e `SaveSystem` estão registrados.
