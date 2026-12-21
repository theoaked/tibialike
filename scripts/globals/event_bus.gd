extends Node
## Barramento global de eventos. Sistemas emitem/observam aqui em vez de
## referenciar uns aos outros diretamente. Adicione novos signals à medida
## que novas mecânicas surgirem.

signal player_damaged(amount: int, source: Node)
signal player_died()
signal enemy_killed(enemy: Node, xp_reward: int)
signal item_picked_up(item_id: String, amount: int)
signal flag_changed(key: String, value: Variant)

# Diálogo / loja. Player emite dialogue_requested ao apertar interact em
# frente a um NPC; DialoguePanel responde abrindo a UI. choice action
# `open_shop` emite shop_requested; ShopPanel abre. Os panels emitem
# *_closed quando fecham, pra quem precisa reagir (ex: GameState).
signal dialogue_requested(npc: Node)
signal dialogue_closed()
signal shop_requested(shop_id: String)
signal shop_closed()

# Quests. QuestLog emite quando o estado muda; HUD/UI escutam.
# - quest_started:    quest entrou em "active".
# - quest_progress:   contador avançou (kill/collect).
# - quest_completable: objetivo atingido, falta entregar pro NPC.
# - quest_completed:  player entregou e recebeu reward.
signal quest_started(quest_id: String)
signal quest_progress(quest_id: String, current: int, total: int)
signal quest_completable(quest_id: String)
signal quest_completed(quest_id: String)

# Magias / skill-up. SpellCaster emite spell_cast quando consegue lançar.
# Stats emite skill_changed quando uma trilha (melee/magic/ranged) sobe.
signal spell_cast(spell_id: String, caster: Node)
signal skill_changed(track: String, level: int)

# Save/load. Main emite após gravar/carregar com sucesso. HUD escuta pra
# mostrar toast ("Jogo salvo!").
signal game_saved()
signal game_loaded()

# Classe do player aplicada (nova partida ou load). SpellBar escuta para
# reconstruir os slots já que o loadout muda por classe.
signal class_applied(class_id: String)

# Inventário do player mudou (add/remove/uso/compra/venda). Player relaya o
# signal local `Inventory.changed` aqui — QuestLog escuta pra recalcular
# quests de coleta (`collect`) sem precisar referenciar o nó do player.
signal inventory_changed()

# Equipamento. `item_id` vazio = slot ficou vazio (desequipou).
signal equipment_changed(slot: String, item_id: String)

# Magias aprendidas (perk ativo comprado). SpellCaster emite
# `spell_learned` e `loadout_changed`; SpellBar reconstrói os slots no
# segundo. `loadout_changed` também dispara no load do save.
signal spell_learned(spell_id: String)
signal loadout_changed()

# Player subiu de nível (relay do `Stats.leveled_up`).
signal player_leveled_up(level: int)

# Perks (árvore de talentos). PerkSystem emite perk_purchased ao comprar
# um rank. perk_tree_requested abre a tela da árvore (tecla P / Start, ou o
# modal de level-up); `place_spell_id` não vazio = abrir em modo "escolher
# slot da barra" pra essa magia.
signal perk_purchased(perk_id: String, rank: int)
signal perk_tree_requested(place_spell_id: String)

# Corpos lootáveis. Corpse.interact() emite loot_requested; LootPanel abre.
# LootPanel emite loot_closed ao fechar.
signal loot_requested(corpse: Node)
signal loot_closed()

# Mensagem curta pro jogador (toast no topo da HUD). Qualquer sistema pode
# emitir — ex: "Sua classe não pode usar este item", "Nova magia!".
signal toast_requested(message: String)

# Mundo / mapas (WorldManager). `map_changed` dispara depois que o mapa novo
# entrou na árvore e o player já foi posicionado no spawn point.
signal map_changed(map_id: String)
# Baú de recompensa aberto (1x por save). `items` = [{item_id, count}].
signal chest_opened(chest_id: String, items: Array)
# Chefe de dungeon derrotado (mob com rank "boss").
signal boss_defeated(mob_id: String, map_id: String)
