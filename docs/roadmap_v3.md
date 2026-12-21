# Roadmap v3 — mundo vivo, dungeons, perks e animação

Contrato compartilhado entre os agentes da rodada v3 (iniciada 2026-12-21).
Cada agente é **dono** de um conjunto de arquivos e expõe interfaces fixas
para os outros. Se precisar tocar em arquivo de outro dono, mantenha a
mudança mínima e localizada (o coordenador resolve o merge).

## Decisões do usuário

1. **Animação por spritesheets** usando **LPC (Liberated Pixel Cup)** —
   licença CC-BY-SA 3.0 / GPL 3.0 (OGA-BY também aceita) **aprovada pelo
   usuário**. Créditos detalhados obrigatórios em `assets/CREDITS.md`
   (autor por camada, como o gerador LPC lista). Continua proibido NC e
   assets de jogos comerciais.
2. **Equipamento muda a aparência** do personagem (paper doll em camadas LPC).
3. **Perk tree substitui tudo**: pergaminhos de magia e `spells_by_level`
   deixam de existir. Toda magia nova vem da árvore.
4. **2 dungeons**: Cripta (fácil) e Caverna (difícil, chefe final Necromante).

## Agentes e donos de arquivos

| Agente | Dono de |
|---|---|
| **A — Arte/Animação** | `assets/**`, `scripts/visual/**`, `scripts/globals/sprite_lookup.gd`, nós visuais de `player.tscn`/`enemy.tscn`/`npc.tscn`, `tools/` de arte, `assets/CREDITS.md`, `data/appearance.json` |
| **B — Mundo/Dungeons** | `scenes/world/**`, `scripts/world/**`, `scenes/main.tscn`, `scenes/main.gd`, `scripts/globals/save_system.gd` (parte de mapa), mobs NOVOS de dungeon em `data/mobs.json`, quests/diálogos NOVOS de dungeon em `data/quests.json`/`data/dialogues.json`, `data/chests.json` |
| **C — Sistemas** | Perks (`data/perks.json`, `scripts/globals/perk_*`, `scenes/ui/perk_*`), corpos lootáveis (`scenes/combat/corpse.tscn`, `scripts/combat/corpse.gd`, `scenes/ui/loot_panel.*`), gamepad (`project.godot` [input], mira), lógica de `player.gd`/`enemy.gd`/`spell_caster.gd`/`stats.gd`, `data/classes.json`, `data/items.json`, `data/spells.json`, `data/shops.json` |
| **D — HUD/Indicadores** | Minimapa + marcador de quest (`scenes/ui/minimap.*`), placas de nome/vida/nível/rank dos inimigos (`scripts/visual/nameplate.gd` ou `scenes/ui/nameplate.*` — instanciado em runtime pelo enemy, sem editar enemy.tscn), campos `level`/`rank` dos mobs EXISTENTES em `data/mobs.json`, `hud.gd` |

Depois: **QA** (integração + correções) e **Documentação**.

## Interfaces fixas

### Visual de personagem (A implementa; B/C/D só chamam)
Componente `CharacterVisual` (`scripts/visual/character_visual.gd`), nó
filho chamado **`Visual`** em player/enemy/npc. API:
- `set_motion(velocity: Vector2)` — idle/walk + direção (4 direções).
- `play_attack(dir: Vector2)` / `play_cast(dir: Vector2)` / `play_shoot(dir: Vector2)`
- `play_hurt()`
- `play_death()` → emite `signal death_finished`
- `set_class(class_id)` (player) / `set_equipment(equipped: Dictionary)` (slot → item_id; player)
- `face(dir: Vector2)`
Fallback obrigatório: sem spritesheet, usa o sprite estático atual (SpriteLookup) e anima proceduralmente (bob/tilt). Nunca quebrar.
`SpriteLookup.for_corpse(mob_id) -> Texture2D` (último quadro da morte ou sprite escurecido).
Aparência de equipamento: `data/appearance.json` (item_id → camadas LPC), dono A.

### Inimigos
- `data/mobs.json` ganha `"level": int` e `"rank": "normal" | "elite" | "boss"` (D preenche os existentes; B nos novos).
- Ao morrer, o Enemy (C) **não dropa mais pickups**: toca `Visual.play_death()`, depois instancia um `Corpse` na posição com o loot rolado. Corpo some após ~60 s (ou 10 s depois de esvaziado). Player abre com `interact` (E / botão do gamepad) ou clique → `LootPanel`.
- Spawners **apenas fora dos muros da cidade e nas dungeons** (B). Respawn bem mais lento: normal 90–180 s, elite 300 s, chefe não respawna até o jogador sair e voltar à dungeon (ou ~10 min).

### Mapas (B)
- `WorldManager` (autoload, `scripts/world/world_manager.gd`): troca o mapa atual dentro de `main.tscn` mantendo Player/HUD. `change_map(map_id, spawn_point_name)`.
- Mapas: `town`, `crypt`, `cave` (`scenes/world/world_<map_id>.tscn`).
- Transições: nó `MapExit` (Area2D) no grupo `"map_exit"` com `target_map` e `target_spawn`; spawn points no grupo `"spawn_point"`.
- Signal `EventBus.map_changed(map_id)`. Save inclui `map_id`.
- Cada mapa raiz expõe `map_id` e um `TileMapLayer` de chão em grupo `"minimap_ground"` (usado pelo minimapa).

### Marcador de quest (D)
Calculado sem campo novo de JSON: para cada quest ativa →
`completable` → NPC `giver_npc_id` (grupo `npc`); `talk` → NPC alvo;
`kill`/`collect` → spawner mais próximo com `mob_id` alvo / item no chão;
alvo em outro mapa → `MapExit` que leva até ele. B pode adicionar
`"marker_map": "<map_id>"` nas quests de dungeon para facilitar.

### Perks (C)
- `data/perks.json`: árvore por classe, nós `active` (concedem magia) e `passive` (bônus de stat), com `requires`, `max_rank`, `cost`.
- 1 ponto por level. Ao subir de nível abre modal (pausa) perguntando onde gastar; pode adiar ("Depois") e abrir a árvore com tecla `P` / botão do gamepad.
- Pergaminhos `scroll_*` e `spells_by_level` removidos; Mestre Arcano passa a oferecer **reset da árvore** por ouro.
- Save inclui pontos e perks.

### Gamepad (C)
Mapear todas as ações (mover = analógico esq./d-pad, mira = analógico dir., ataque = RT, magias 1–5 = A/B/X/Y/LB ou combinação, interagir, inventário, perks, save/load fora do pad). Mira: analógico direito; sem input, última direção de movimento. A crosshair segue a mira. UI navegável com foco (d-pad + A/B).
