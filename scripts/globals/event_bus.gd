extends Node
## Barramento global de eventos. Sistemas emitem/observam aqui em vez de
## referenciar uns aos outros diretamente. Adicione novos signals à medida
## que novas mecânicas surgirem.

signal player_damaged(amount: int, source: Node)
signal player_died()
signal enemy_killed(enemy: Node, xp_reward: int)
signal item_picked_up(item_id: String, amount: int)
signal flag_changed(key: String, value: Variant)
signal dialogue_requested(npc_id: String)
