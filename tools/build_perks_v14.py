"""Gera as árvores e técnicas. Depois da base v14, build_specializations
redistribui os nós por ativa e adiciona as especializações opcionais.

Uso:  python tools/build_perks_v14.py            (escreve os dois JSON)
      python tools/build_perks_v14.py --check    (só valida e imprime o resumo)

Ideia (pedido do usuário na v14): árvores maiores, cada nó menos determinante.
 - passivas com ~metade do valor por rank da v9/v13 e 3–5 ranks;
 - ativas com max_rank 5: o rank 1 dá a magia (custa 2 pontos, como o ponto
   antigo valia o dobro), cada rank acima de 1 soma `rank_scaling`;
 - entre duas ativas na progressão (cadeia de `requires`) há 2 ou 3 passivas;
 - "camadas" estilo Diablo 4 separadas por portões (`gates`): para comprar um
   nó com row >= gate.row é preciso ter gasto gate.points pontos NESTA árvore.

Os ids dos nós antigos são preservados (saves, checagens e o catálogo dependem
deles). As passivas antigas têm os efeitos recalculados aqui (metade por
rank); nós novos têm ids novos.

Layout por árvore (col 0..4, row 0..17):
 - tronco (uma cadeia de `requires`, um nó por linha, rows 0..16): raiz,
   ativa, 2–3 passivas, ativa, ..., capstone (row 16);
   ativas na col 2, passivas do tronco alternando col 1 / col 3 por trecho;
 - folhas: passivas opcionais nas cols 0/4, ao lado de um nó do tronco (que é
   o requisito delas) — não ficam no caminho entre ativas;
 - Supremo: 2 passivas na row 17 (cols 1 e 3) que exigem o capstone.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = {"physical": ROOT / "data/perks/physical.json", "arcane": ROOT / "data/perks/arcane.json"}
## Snapshot das árvores da v13 (gerado na 1ª execução; versionado).
SRC_V13 = ROOT / "tools/src_v14/perks_v13.json"

# --- Regras gerais ----------------------------------------------------------------

## Camadas (portões). `row` = primeira linha da camada; `points` = pontos gastos
## na árvore para comprar nós dessa linha em diante.
GATES = [
	{"row": 0, "points": 0, "name": "Básico"},
	{"row": 4, "points": 6, "name": "Núcleo"},
	{"row": 8, "points": 12, "name": "Avançado"},
	{"row": 12, "points": 20, "name": "Mestre"},
	{"row": 16, "points": 30, "name": "Supremo"},
]
ACTIVE_MAX_RANK = 5
ACTIVE_COST = 2
## Escala por rank acima de 1, por tipo de habilidade (ver PerkSystem.scale_spell).
SCALING = {
	"dmg": {"power_pct": 0.10, "cooldown_pct": -0.03},
	"heal": {"power_pct": 0.05, "cooldown_pct": -0.03},
	"buff": {"power_pct": 0.06, "duration_pct": 0.05, "cooldown_pct": -0.03},
	"form": {"power_pct": 0.06, "duration_pct": 0.06, "cooldown_pct": -0.04},
	"summon": {"power_pct": 0.05, "duration_pct": 0.04, "cooldown_pct": -0.03},
	"move": {"power_pct": 0.06, "duration_pct": 0.08, "cooldown_pct": -0.07},
	"util": {"cooldown_pct": -0.10},
}
## Tipo de cada ativa (padrão "dmg").
ACTIVE_KIND = {
	"warrior_roll": "move", "archer_roll": "move", "assassin_roll": "move", "knight_dash": "move",
	"barbarian_dash": "move", "thief_dash": "move", "monk_wind_step": "move", "assassin_shadow_step": "move",
	"warrior_flame_blade": "buff", "warrior_riposte": "dmg", "knight_taunt": "buff", "knight_shield_wall": "buff",
	"paladin_consecrate": "buff", "paladin_devotion_aura": "buff", "paladin_divine_shield": "buff",
	"barbarian_war_cry": "buff", "barbarian_blood_rage": "buff", "monk_thunder_fists": "buff",
	"archer_frost_arrows": "buff", "thief_vanish": "buff", "thief_poison_blade": "buff",
	"assassin_shadow_blade": "buff", "bm_mana_shield": "buff", "bm_spellblade": "buff",
	"wa_weakness": "buff", "he_guardian_aura": "buff",
	"m_fire_form": "form", "so_mimic": "form", "so_gargoyle_form": "form", "wa_shadow_form": "form",
	"dr_wolf_form": "form", "dr_bear_form": "form", "sh_raven_form": "form",
	"ne_raise_skeleton": "summon", "ne_summon_spectre": "summon", "bm_spectral_blades": "summon",
	"dr_summon_wolf": "summon", "dr_summon_bear": "summon", "sh_storm_totem": "summon", "sh_spirit_crows": "summon",
	"he_healing_circle": "heal", "he_renew": "heal", "he_town_portal": "util",
}
## Chaves "em degraus" (o jogo usa int(): 0,5 por rank = +1 a cada 2 ranks).
STEP_KEYS = {"trap_max", "multishot_extra", "rain_waves", "whirl_ticks", "summon_limit", "chain_jumps"}
## Chaves liga/desliga (não escalam com rank).
FLAG_KEYS = {"self_resurrect", "portal_return", "untargetable"}

# Rótulos (iguais a PerkSystem.EFFECT_LABELS) para gerar as descrições.
LABELS = {
	"melee_damage_pct": "dano corpo a corpo", "ranged_damage_pct": "dano à distância",
	"magic_damage_pct": "dano mágico", "crit_chance": "chance de crítico",
	"cost_reduction_pct": "custo de magias/golpes", "move_speed_pct": "velocidade", "defense": "defesa",
	"max_hp": "HP máximo", "max_mana": "mana máxima", "max_stamina": "stamina máxima", "hp_regen": "HP/s",
	"mana_regen": "mana/s", "stamina_regen": "stamina/s", "damage_reduction_pct": "dano recebido",
	"stealth_duration": "s de invisibilidade", "stealth_speed_pct": "velocidade invisível",
	"stealth_bonus_pct": "dano do 1º golpe ao sair da invisibilidade",
	"enchant_power_pct": "força dos encantamentos de arma", "enchant_duration": "s de encantamento de arma",
	"trap_max": "armadilha simultânea", "trap_power_pct": "dano/efeito das armadilhas",
	"multishot_extra": "flecha no Disparo Múltiplo", "rain_waves": "onda na Chuva de Flechas",
	"taunt_duration": "s de provocação", "taunt_weaken_pct": "enfraquecimento da provocação",
	"aura_power_pct": "força das auras e gritos", "whirl_ticks": "giro no Turbilhão",
	"bleed_pct": "dano de sangramento", "bleed_chance": "chance de sangrar", "backstab_pct": "dano pelas costas",
	"blink_range": "tile de alcance do piscar", "counter_pct": "dano do contra-ataque",
	"summon_power": "força das invocações", "summon_limit": "invocação simultânea",
	"summon_duration_pct": "duração das invocações", "summon_defense": "defesa das invocações",
	"curse_power": "força das maldições", "drain_power": "força dos drenos",
	"chain_jumps": "salto das correntes/raios", "form_duration_pct": "duração das transmutações",
	"heal_power": "força das curas", "kill_mana": "mana por inimigo morto", "kill_heal": "HP por inimigo morto",
	"death_explosion": "chance de inimigo morto explodir", "dodge_chance": "chance de esquiva",
	"mana_shield_pct": "dano absorvido pela mana", "resurrect_cd_pct": "recarga da ressurreição",
	"resurrect_hp_pct": "vida ao ressuscitar",
	# v14 (agente G): Soco.
	"punch_damage_pct": "dano do Soco e das técnicas de monge", "punch_speed_pct": "velocidade do Soco",
}
PERCENT_KEYS = {"crit_chance", "summon_power", "curse_power", "drain_power", "heal_power", "death_explosion",
	"dodge_chance", "bleed_chance", "backstab_pct"}
NEGATIVE_KEYS = {"cost_reduction_pct", "damage_reduction_pct", "resurrect_cd_pct"}
FLAG_TEXT = {"self_resurrect": "ressurreição própria (1× a cada 5 min)",
	"portal_return": "portal de volta ao ponto de partida"}


def fmt_effect(key: str, v: float) -> str:
	if key in FLAG_TEXT:
		return FLAG_TEXT[key]
	label = LABELS.get(key, key.replace("_", " "))
	if key.endswith("_pct") or key in PERCENT_KEYS:
		pct = v * 100.0
		sign = "-" if key in NEGATIVE_KEYS else "+"
		txt = ("%d" % round(pct)) if abs(pct - round(pct)) < 0.05 else ("%.1f" % pct).replace(".", ",")
		return "%s%s%% %s" % (sign, txt, label)
	if key in STEP_KEYS and abs(v - round(v)) > 1e-6:
		return "+1 %s a cada %d ranks" % (label, round(1.0 / v))
	if abs(v - round(v)) < 1e-6:
		return "+%d %s" % (round(v), label)
	return ("+%.2f" % v).rstrip("0").replace(".", ",") + " " + label


def passive_description(flavor: str, effects: dict, max_rank: int) -> str:
	parts = [fmt_effect(k, v) for k, v in effects.items()]
	if all(k in FLAG_KEYS for k in effects):
		body = "Concede: %s." % ", ".join(parts)
	else:
		body = "Por rank: %s." % ", ".join(parts)
	return (flavor.strip() + " " + body).strip() if flavor else body


# --- Conteúdo ---------------------------------------------------------------------
# Cada passiva nova: (id, nome, efeitos por rank, max_rank, sabor).
# Passiva antiga: ("=id", efeitos novos por rank, max_rank, sabor).

def N(pid, name, effects, mr=5, flavor="", cost=1):
	return {"id": pid, "name": name, "effects": effects, "max_rank": mr, "flavor": flavor, "cost": cost, "new": True}


def O(pid, effects, mr, flavor="", cost=1):
	return {"id": pid, "effects": effects, "max_rank": mr, "flavor": flavor, "cost": cost, "new": False}


def A(pid):
	return {"id": pid, "active": True}


# Cada árvore: tronco (raiz, ativas e passivas na ordem da progressão),
# folhas [(índice do nó do tronco que é requisito, passiva)] e supremo (2 passivas).
TREES = {}

TREES["warrior"] = {
	"file": "physical",
	"trunk": [
		O("warrior_weapon_mastery", {"melee_damage_pct": 0.02}, 5, "Treino constante com lâminas."),
		A("warrior_charge"),
		N("warrior_drill", "Exercícios de Esgrima", {"melee_damage_pct": 0.02, "max_stamina": 4}, 4, "Golpes mais firmes e fôlego para a luta."),
		N("warrior_footwork", "Trabalho de Pés", {"move_speed_pct": 0.01, "stamina_regen": 0.4, "hp_regen": 0.3}, 4, "Pés leves no campo de batalha."),
		A("warrior_roll"),
		N("warrior_tough_hide", "Couro Curtido", {"max_hp": 12, "defense": 1}, 4, "Calos de cem batalhas."),
		N("warrior_keen_edge", "Brecha na Guarda", {"crit_chance": 0.008}, 5, "Você reconhece brechas na guarda inimiga em pleno movimento."),
		A("warrior_flame_blade"),
		O("warrior_arcane_temper", {"enchant_power_pct": 0.08, "enchant_duration": 2}, 4, "Encantamentos de arma mais fortes e longos."),
		N("warrior_steady_hand", "Mão Firme", {"melee_damage_pct": 0.02}, 5, "Cada golpe no lugar certo."),
		A("warrior_riposte"),
		O("warrior_veteran", {"max_hp": 8, "defense": 0.5, "counter_pct": 0.08}, 5, "Experiência: vida, defesa e contra-ataques mais fortes."),
		N("warrior_battle_rhythm", "Ritmo de Batalha", {"cost_reduction_pct": 0.012, "stamina_regen": 0.3}, 4, "Gasta menos fôlego em cada golpe."),
		A("warrior_execution"),
		N("warrior_killer_instinct", "Instinto Assassino", {"crit_chance": 0.008, "melee_damage_pct": 0.01}, 5, "Sente o momento de acabar a luta."),
		N("warrior_iron_will", "Vontade de Ferro", {"damage_reduction_pct": 0.012, "max_hp": 9}, 4, "Não cai fácil."),
		N("warrior_warlord", "Senhor da Guerra", {"melee_damage_pct": 0.02, "defense": 0.5}, 5, "O ápice do guerreiro."),
	],
	"leaves": [
		(2, N("warrior_sharpening", "Pedra de Amolar", {"melee_damage_pct": 0.01}, 3, "Fio renovado entre as lutas.")),
		(8, N("warrior_flame_mastery", "Domínio da Chama", {"enchant_power_pct": 0.06}, 3, "A chama da lâmina arde mais.")),
		(12, N("warrior_second_wind", "Segundo Fôlego", {"hp_regen": 0.2, "stamina_regen": 0.3}, 3, "Recupera o fôlego no meio da luta.")),
	],
	"supremo": [
		N("warrior_blademaster", "Mestre das Lâminas", {"melee_damage_pct": 0.015, "crit_chance": 0.006}, 5, "Lâmina e mente são uma coisa só."),
		N("warrior_juggernaut", "Rolo Compressor", {"max_hp": 8, "damage_reduction_pct": 0.008}, 5, "Avança sem recuar."),
	],
}

TREES["knight"] = {
	"file": "physical",
	"trunk": [
		O("knight_shield_training", {"defense": 1, "max_hp": 4}, 5, "Treino com escudo."),
		A("knight_taunt"),
		N("knight_heavy_plate", "Placas Pesadas", {"defense": 1, "max_hp": 12, "hp_regen": 0.2}, 4, "Armadura que aguenta pancada."),
		N("knight_stalwart", "Inabalável", {"max_hp": 12, "hp_regen": 0.6}, 4, "Firme no lugar."),
		A("knight_dash"),
		O("knight_fortitude", {"max_hp": 12}, 5, "Mais HP máximo."),
		N("knight_guard_stance", "Postura de Guarda", {"damage_reduction_pct": 0.015, "max_hp": 4}, 4, "Escudo sempre erguido."),
		N("knight_bash_practice", "Prática de Escudada", {"melee_damage_pct": 0.012, "defense": 0.5}, 4, "O escudo também é arma."),
		A("knight_shield_bash"),
		O("knight_imposing", {"taunt_duration": 1, "taunt_weaken_pct": 0.04}, 4, "Provocação mais longa e que enfraquece mais."),
		N("knight_vigilance", "Vigilância", {"defense": 0.5, "hp_regen": 0.5}, 4, "Nunca baixa a guarda."),
		N("knight_bulwark", "Baluarte", {"max_hp": 10, "damage_reduction_pct": 0.012}, 5, "Uma muralha de aço."),
		A("knight_shield_wall"),
		O("knight_last_stand", {"hp_regen": 0.5, "damage_reduction_pct": 0.025}, 4, "Resiste até o fim."),
		N("knight_oathkeeper", "Guardião do Juramento", {"max_hp": 10, "defense": 0.5}, 4, "Promessa de proteger."),
		N("knight_honed_blade", "Força do Escudo", {"melee_damage_pct": 0.02}, 4, "Golpes mais fortes na linha de frente."),
		N("knight_paragon", "Paragão da Cavalaria", {"defense": 1, "max_hp": 10}, 5, "O escudo do reino."),
	],
	"leaves": [
		(2, N("knight_squire", "Escudeiro", {"max_hp": 7, "hp_regen": 0.2}, 3, "Lições do tempo de escudeiro.")),
		(9, N("knight_challenge", "Desafio", {"taunt_weaken_pct": 0.03}, 3, "Quem é provocado bate mais fraco.")),
		(14, N("knight_rampart", "Muralha Viva", {"damage_reduction_pct": 0.01, "hp_regen": 0.3}, 3, "Fica de pé quando os outros caem.")),
	],
	"supremo": [
		N("knight_aegis", "Égide", {"defense": 1, "damage_reduction_pct": 0.006}, 5, "Proteção quase perfeita."),
		N("knight_crusade", "Cruzada", {"melee_damage_pct": 0.015, "max_hp": 5}, 5, "Ataque e defesa em equilíbrio."),
	],
}

TREES["paladin"] = {
	"file": "physical",
	"trunk": [
		O("paladin_faith", {"max_mana": 5, "hp_regen": 0.1}, 5, "Fé que sustenta."),
		A("paladin_consecrate"),
		N("paladin_prayer", "Oração Matinal", {"max_mana": 5, "mana_regen": 0.15}, 4, "Começa o dia em oração."),
		N("paladin_holy_strength", "Força Sagrada", {"melee_damage_pct": 0.012, "magic_damage_pct": 0.01}, 4, "A luz guia o martelo."),
		N("paladin_vow", "Voto de Proteção", {"defense": 0.5, "max_hp": 4}, 4, "Jurou proteger os fracos."),
		A("paladin_hammer"),
		O("paladin_guardian", {"defense": 1, "max_hp": 5}, 4, "Mais defesa e HP."),
		N("paladin_righteous", "Justo", {"melee_damage_pct": 0.012, "crit_chance": 0.006}, 4, "Golpes da justiça."),
		N("paladin_radiance", "Radiância", {"aura_power_pct": 0.06}, 4, "As auras brilham mais forte."),
		A("paladin_devotion_aura"),
		O("paladin_zeal", {"aura_power_pct": 0.08}, 4, "Auras e gritos mais fortes."),
		N("paladin_blessed_armor", "Armadura Abençoada", {"defense": 0.5, "damage_reduction_pct": 0.008}, 4, "Aço bento."),
		N("paladin_mercy", "Misericórdia", {"heal_power": 0.02, "hp_regen": 0.1}, 4, "Cura quem precisa."),
		A("paladin_divine_shield"),
		N("paladin_sanctity", "Santidade", {"max_mana": 5, "mana_regen": 0.2}, 4, "Uma reserva de fé."),
		N("paladin_avenger", "Vingador", {"melee_damage_pct": 0.015, "magic_damage_pct": 0.01}, 4, "Castiga os ímpios."),
		N("paladin_templar", "Templário", {"defense": 1, "max_hp": 6, "aura_power_pct": 0.03}, 5, "O braço armado da luz."),
	],
	"leaves": [
		(2, N("paladin_hymn", "Hino", {"mana_regen": 0.15}, 3, "Cantos que renovam a mana.")),
		(7, N("paladin_lay_on_hands", "Imposição das Mãos", {"heal_power": 0.03}, 3, "Toque que cura.")),
		(11, N("paladin_holy_ward", "Proteção Sagrada", {"damage_reduction_pct": 0.008}, 3, "A luz desvia golpes.")),
	],
	"supremo": [
		N("paladin_lightbringer", "Portador da Luz", {"magic_damage_pct": 0.015, "aura_power_pct": 0.04}, 5, "A própria luz caminha."),
		N("paladin_bastion", "Bastião da Fé", {"defense": 1, "hp_regen": 0.2}, 5, "Inquebrável na fé."),
	],
}

TREES["barbarian"] = {
	"file": "physical",
	"trunk": [
		O("barbarian_brute", {"melee_damage_pct": 0.025, "max_stamina": 5}, 5, "Força bruta."),
		A("barbarian_war_cry"),
		N("barbarian_savage", "Selvageria", {"melee_damage_pct": 0.025, "hp_regen": 0.4}, 4, "Ataca como fera."),
		N("barbarian_hardened", "Endurecido", {"max_hp": 14, "hp_regen": 0.7}, 4, "Vida dura no norte gelado."),
		A("barbarian_dash"),
		O("barbarian_thick_skin", {"max_hp": 12, "hp_regen": 0.3}, 4, "Couro grosso: HP e regeneração."),
		N("barbarian_momentum", "Embalo", {"move_speed_pct": 0.01, "melee_damage_pct": 0.02, "hp_regen": 0.2}, 4, "Passos rápidos, golpes pesados e recuperação constante."),
		A("barbarian_whirl"),
		N("barbarian_cleave", "Talho Largo", {"melee_damage_pct": 0.025, "crit_chance": 0.005}, 4, "Golpes que pegam vários."),
		N("barbarian_rage", "Fúria Contida", {"stamina_regen": 0.3, "max_hp": 10, "hp_regen": 0.4}, 4, "Nunca cansa de lutar."),
		A("barbarian_leap"),
		O("barbarian_bloodlust", {"whirl_ticks": 0.5, "bleed_pct": 0.12}, 4, "Turbilhão mais longo e sangramentos mais fortes."),
		N("barbarian_berserker", "Berserker", {"melee_damage_pct": 0.015, "hp_regen": 0.6}, 4, "A fúria fortalece os golpes e renova o corpo."),
		A("barbarian_blood_rage"),
		N("barbarian_unstoppable", "Imparável", {"damage_reduction_pct": 0.02, "max_hp": 12}, 4, "Nada o derruba."),
		N("barbarian_warpaint", "Pintura de Guerra", {"aura_power_pct": 0.06, "crit_chance": 0.005}, 4, "Gritos que assustam."),
		N("barbarian_chieftain", "Chefe Tribal", {"melee_damage_pct": 0.02, "max_hp": 10}, 5, "Lidera pelo exemplo."),
	],
	"leaves": [
		(2, N("barbarian_tribal_marks", "Marcas Tribais", {"max_hp": 6, "hp_regen": 0.4}, 3, "Sinais de força.")),
		(7, N("barbarian_whirl_master", "Pião de Aço", {"melee_damage_pct": 0.01, "stamina_regen": 0.3, "hp_regen": 0.2}, 3, "Gira sem perder o fôlego.")),
		(11, N("barbarian_gore", "Carnificina", {"bleed_pct": 0.1}, 3, "Feridas que não fecham.")),
	],
	"supremo": [
		N("barbarian_titan", "Titã", {"max_hp": 12, "melee_damage_pct": 0.01}, 5, "Tamanho e força lendários."),
		N("barbarian_wrath", "Ira Ancestral", {"melee_damage_pct": 0.015, "crit_chance": 0.006}, 5, "A ira dos antepassados."),
	],
}

TREES["monk"] = {
	"file": "physical",
	"trunk": [
		O("monk_iron_fist", {"melee_damage_pct": 0.02, "stamina_regen": 0.5}, 5, "Punhos de ferro."),
		A("monk_flurry"),
		N("monk_knuckles", "Nós dos Dedos", {"punch_damage_pct": 0.03}, 5, "Socos mais pesados."),
		N("monk_quick_hands", "Mãos Rápidas", {"punch_speed_pct": 0.03}, 4, "Socos mais rápidos."),
		N("monk_breathing", "Respiração", {"max_stamina": 5, "stamina_regen": 0.3, "max_hp": 4, "hp_regen": 0.2}, 4, "O ar certo na hora certa."),
		A("monk_wind_step"),
		O("monk_focus", {"crit_chance": 0.015}, 5, "Concentração: mais crítico."),
		N("monk_stone_body", "Corpo de Pedra", {"max_hp": 10, "defense": 1}, 4, "Treino de resistência."),
		N("monk_tiger_strike", "Golpe do Tigre", {"punch_damage_pct": 0.03, "crit_chance": 0.005}, 4, "Garras de tigre."),
		A("monk_thunder_fists"),
		O("monk_inner_peace", {"hp_regen": 0.3, "max_stamina": 5, "move_speed_pct": 0.025}, 4, "Paz interior: regeneração, stamina e velocidade."),
		N("monk_crane_stance", "Postura da Garça", {"dodge_chance": 0.012}, 4, "Esquiva graciosa."),
		N("monk_flowing_water", "Água que Flui", {"punch_speed_pct": 0.03, "move_speed_pct": 0.01}, 4, "Movimento sem pausa."),
		A("monk_counter_palm"),
		N("monk_iron_skin", "Pele de Ferro", {"damage_reduction_pct": 0.015, "max_hp": 8}, 4, "O corpo como armadura."),
		N("monk_dragon_fist", "Punho do Dragão", {"punch_damage_pct": 0.03, "counter_pct": 0.08}, 4, "O golpe que devolve o ataque."),
		N("monk_grandmaster", "Grão-Mestre", {"punch_damage_pct": 0.03, "crit_chance": 0.006}, 5, "Mestre de todas as formas."),
	],
	"leaves": [
		(3, N("monk_meditation", "Meditação", {"hp_regen": 0.3, "stamina_regen": 0.3}, 3, "Mente calma, corpo forte.")),
		(8, N("monk_pressure_points", "Pontos de Pressão", {"crit_chance": 0.008}, 3, "Sabe onde dói.")),
		(12, N("monk_wind_walker", "Passos de Trovão", {"move_speed_pct": 0.012, "dodge_chance": 0.006}, 3, "Pés ágeis acompanham o ritmo dos punhos.")),
	],
	"supremo": [
		N("monk_enlightenment", "Iluminação", {"punch_damage_pct": 0.025, "punch_speed_pct": 0.02}, 5, "O soco perfeito."),
		N("monk_diamond_soul", "Alma de Diamante", {"max_hp": 8, "dodge_chance": 0.006}, 5, "Inquebrável por dentro."),
	],
}

TREES["archer"] = {
	"file": "physical",
	"trunk": [
		O("archer_marksman", {"ranged_damage_pct": 0.025}, 5, "Pontaria apurada."),
		A("archer_multishot"),
		N("archer_steady_aim", "Mira Firme", {"ranged_damage_pct": 0.015}, 4, "Respira e solta."),
		N("archer_quiver", "Aljava Ajustada", {"max_stamina": 5, "cost_reduction_pct": 0.01}, 4, "Flechas sempre à mão."),
		A("archer_roll"),
		N("archer_light_step", "Passo Leve", {"move_speed_pct": 0.012}, 4, "Sempre a uma distância segura."),
		N("archer_eagle_eye", "Olho de Águia", {"crit_chance": 0.008}, 5, "Vê o ponto fraco de longe."),
		A("archer_snare_trap"),
		O("archer_trapper", {"trap_max": 0.5, "trap_power_pct": 0.12}, 4, "Mais armadilhas simultâneas e mais fortes."),
		N("archer_hunter_lore", "Saber do Caçador", {"ranged_damage_pct": 0.012, "max_hp": 4}, 4, "Conhece cada presa."),
		A("archer_arrow_rain"),
		O("archer_volley_mastery", {"multishot_extra": 0.5, "rain_waves": 0.5}, 4, "Mais flechas no leque e mais ondas na chuva."),
		N("archer_wind_reading", "Ler o Vento", {"ranged_damage_pct": 0.012, "crit_chance": 0.005}, 4, "O vento a favor."),
		A("archer_frost_arrows"),
		N("archer_fletcher", "Têmpera Glacial", {"enchant_power_pct": 0.06, "enchant_duration": 2}, 4, "O frio reforça os encantamentos de arma e prolonga sua duração."),
		N("archer_ranger", "Patrulheiro", {"stamina_regen": 0.4, "move_speed_pct": 0.01}, 4, "Anda o dia todo."),
		N("archer_deadeye", "Olho Mortal", {"ranged_damage_pct": 0.025, "crit_chance": 0.005}, 5, "Nunca erra."),
	],
	"leaves": [
		(2, N("archer_draw_strength", "Força no Arco", {"ranged_damage_pct": 0.01}, 3, "Puxa a corda até a orelha.")),
		(8, N("archer_snare_expert", "Laço Experiente", {"trap_power_pct": 0.1}, 3, "Armadilhas que seguram mais.")),
		(12, N("archer_camouflage", "Passo da Chuva", {"dodge_chance": 0.01}, 3, "Você se esquiva com a leveza da chuva.")),
	],
	"supremo": [
		N("archer_sniper", "Franco-Atirador", {"ranged_damage_pct": 0.02, "crit_chance": 0.006}, 5, "Um tiro, uma queda."),
		N("archer_wild_hunt", "Caçada Selvagem", {"move_speed_pct": 0.01, "ranged_damage_pct": 0.012, "max_hp": 4}, 5, "Persegue sem parar."),
	],
}

TREES["thief"] = {
	"file": "physical",
	"trunk": [
		O("thief_nimble", {"move_speed_pct": 0.015, "crit_chance": 0.008}, 5, "Ágil e esperto."),
		A("thief_pickpocket"),
		N("thief_light_fingers", "Dedos Leves", {"crit_chance": 0.008}, 4, "Rápido no bolso e na faca."),
		N("thief_alley_cat", "Gato de Beco", {"move_speed_pct": 0.01, "max_stamina": 4}, 4, "Conhece todos os atalhos."),
		A("thief_dash"),
		N("thief_lockpick", "Ataque Veloz", {"melee_damage_pct": 0.012, "cost_reduction_pct": 0.008}, 4, "Movimentos precisos poupam energia e reforçam golpes de perto."),
		N("thief_shadows", "Penumbra", {"stealth_speed_pct": 0.04, "dodge_chance": 0.006}, 4, "Some nas sombras."),
		A("thief_vanish"),
		O("thief_shadow_walker", {"stealth_duration": 1, "stealth_speed_pct": 0.04}, 4, "Invisibilidade mais longa e rápida."),
		N("thief_dirty_tricks", "Truques Sujos", {"melee_damage_pct": 0.012, "crit_chance": 0.005}, 4, "Luta sem honra."),
		A("thief_poison_blade"),
		N("thief_venom_lore", "Saber dos Venenos", {"enchant_power_pct": 0.06, "enchant_duration": 2}, 4, "Venenos mais fortes e longos."),
		N("thief_escape_artist", "Mestre da Fuga", {"dodge_chance": 0.01, "move_speed_pct": 0.008}, 4, "Escapa de tudo."),
		A("thief_caltrops"),
		O("thief_ambush", {"stealth_bonus_pct": 0.15}, 5, "Primeiro golpe ao sair da invisibilidade mais forte."),
		N("thief_cutpurse", "Corta-Bolsas", {"melee_damage_pct": 0.015, "stamina_regen": 0.3}, 4, "Rápido e lucrativo."),
		N("thief_master_thief", "Mestre Ladrão", {"crit_chance": 0.008, "stealth_bonus_pct": 0.08, "move_speed_pct": 0.008}, 5, "O melhor da guilda."),
	],
	"leaves": [
		(3, N("thief_street_smarts", "Esperteza de Rua", {"max_hp": 5, "stamina_regen": 0.3}, 3, "Sobrevive na cidade.")),
		(8, N("thief_ghost_step", "Passo Fantasma", {"stealth_duration": 0.5, "stealth_speed_pct": 0.03}, 3, "Ninguém ouve seus passos.")),
		(13, N("thief_caltrop_maker", "Ferreiro de Estrepes", {"trap_power_pct": 0.1}, 3, "Estrepes mais afiados.")),
	],
	"supremo": [
		N("thief_phantom", "Fantasma", {"dodge_chance": 0.008, "stealth_duration": 0.5}, 5, "Lenda das ruas."),
		N("thief_kingpin", "Chefão", {"melee_damage_pct": 0.015, "crit_chance": 0.006}, 5, "Manda no submundo."),
	],
}

TREES["assassin"] = {
	"file": "physical",
	"trunk": [
		O("assassin_precision", {"crit_chance": 0.015}, 5, "Precisão: mais crítico."),
		A("assassin_backstab"),
		N("assassin_poised", "Pronto para Matar", {"melee_damage_pct": 0.015}, 4, "Sempre no ponto."),
		N("assassin_silent", "Silêncio", {"move_speed_pct": 0.01, "stealth_speed_pct": 0.04}, 4, "Sem um ruído."),
		A("assassin_roll"),
		O("assassin_serrated", {"bleed_chance": 0.05}, 5, "Lâmina serrilhada: chance de sangrar."),
		N("assassin_anatomy", "Flanco Exposto", {"backstab_pct": 0.1}, 4, "Você sabe onde golpear ao passar para as costas do alvo."),
		A("assassin_hemorrhage"),
		N("assassin_deep_cuts", "Cortes Fundos", {"bleed_pct": 0.1, "melee_damage_pct": 0.008}, 4, "Feridas que sangram mais."),
		N("assassin_cold_blood", "Sangue-Frio", {"crit_chance": 0.008, "max_stamina": 4}, 4, "Nem o coração acelera."),
		A("assassin_shadow_step"),
		O("assassin_deathmark", {"backstab_pct": 0.12, "blink_range": 0.5}, 4, "Mais dano pelas costas e piscar mais longo."),
		N("assassin_vital_strike", "Golpe Vital", {"melee_damage_pct": 0.015, "crit_chance": 0.005}, 4, "Direto no coração."),
		A("assassin_shadow_blade"),
		N("assassin_umbral", "Umbral", {"enchant_power_pct": 0.06, "dodge_chance": 0.006}, 4, "A sombra protege e fere."),
		N("assassin_lethality", "Letalidade", {"melee_damage_pct": 0.015, "bleed_pct": 0.08}, 4, "Cada corte é fatal."),
		N("assassin_grandmaster", "Mão da Morte", {"crit_chance": 0.01, "backstab_pct": 0.1}, 5, "A morte em pessoa."),
	],
	"leaves": [
		(2, N("assassin_studied", "Estudo do Alvo", {"crit_chance": 0.006}, 3, "Observa antes de agir.")),
		(7, N("assassin_rupture", "Ruptura", {"bleed_chance": 0.03}, 3, "Mais sangramentos.")),
		(12, N("assassin_vanishing_act", "Desaparecer", {"blink_range": 0.5, "dodge_chance": 0.006}, 3, "Some antes do golpe.")),
	],
	"supremo": [
		N("assassin_nightblade", "Lâmina da Noite", {"melee_damage_pct": 0.015, "backstab_pct": 0.08}, 5, "Ataca no escuro."),
		N("assassin_executioner", "Carrasco", {"crit_chance": 0.008, "bleed_pct": 0.08}, 5, "Termina o serviço."),
	],
}

TREES["mage"] = {
	"file": "arcane",
	"trunk": [
		O("m_fire_affinity", {"magic_damage_pct": 0.02}, 5, "Afinidade com os elementos."),
		A("m_fire_bolt"),
		N("m_spark_study", "Estudo das Faíscas", {"max_mana": 5, "mana_regen": 0.15}, 4, "Primeiras lições de magia."),
		N("m_kindling", "Brasa", {"magic_damage_pct": 0.015}, 4, "A chama pega fácil."),
		N("m_frost_ward", "Manto de Brasas", {"defense": 0.5, "max_hp": 4}, 4, "Uma camada de brasas protege o corpo."),
		A("m_ice_lance"),
		O("m_frost_mind", {"max_mana": 7, "mana_regen": 0.25}, 4, "Mais mana máxima e regeneração de mana."),
		N("m_conduit", "Condutor", {"magic_damage_pct": 0.012, "cost_reduction_pct": 0.008}, 4, "A magia flui melhor."),
		N("m_heat_wave", "Frio Cortante", {"magic_damage_pct": 0.015}, 4, "O frio aguça o poder dos feitiços."),
		A("m_meteor"),
		O("m_elemental_focus", {"crit_chance": 0.015, "cost_reduction_pct": 0.02}, 4, "Chance de crítico e magias mais baratas."),
		N("m_mana_well", "Poço de Mana", {"max_mana": 6, "mana_regen": 0.2}, 4, "Reserva profunda."),
		N("m_combustion", "Combustão", {"magic_damage_pct": 0.012, "crit_chance": 0.005}, 4, "Explosões mais violentas."),
		A("m_fire_form"),
		N("m_elemental_armor", "Armadura Elemental", {"damage_reduction_pct": 0.01, "max_hp": 4}, 4, "Os elementos protegem."),
		N("m_spell_echo", "Eco Arcano", {"cost_reduction_pct": 0.01, "mana_regen": 0.15}, 4, "Magia que se repete barata."),
		O("m_archmage", {"magic_damage_pct": 0.025}, 5, "Domínio dos elementos: muito mais dano mágico."),
	],
	"leaves": [
		(2, N("m_apprentice", "Aprendiz", {"max_mana": 6}, 3, "Livros e mais livros.")),
		(7, N("m_cold_snap", "Golpe de Frio", {"magic_damage_pct": 0.01}, 3, "O frio corta.")),
		(12, N("m_pyromania", "Piromania", {"crit_chance": 0.008}, 3, "Ama ver tudo queimar.")),
	],
	"supremo": [
		N("m_elementalist", "Elementalista Supremo", {"magic_damage_pct": 0.015, "crit_chance": 0.006}, 5, "Senhor dos quatro elementos."),
		N("m_astral_mind", "Mente Astral", {"max_mana": 8, "cost_reduction_pct": 0.008}, 5, "Mana sem fim."),
	],
}

TREES["battlemage"] = {
	"file": "arcane",
	"trunk": [
		O("bm_arcane_edge", {"melee_damage_pct": 0.02, "magic_damage_pct": 0.015}, 5, "Lâmina e magia juntas."),
		A("bm_arcane_strike"),
		N("bm_runic_grip", "Empunhadura Rúnica", {"melee_damage_pct": 0.015}, 4, "Runas no cabo da arma."),
		N("bm_arcane_skin", "Pele Arcana", {"defense": 0.5, "max_mana": 4}, 4, "A mana endurece a pele."),
		N("bm_focus", "Fluxo Arcano", {"mana_regen": 0.2}, 4, "A mana se renova em meio ao combate."),
		A("bm_mana_shield"),
		O("bm_battle_focus", {"max_mana": 7, "defense": 0.5}, 4, "Mais mana máxima e defesa."),
		N("bm_charged_blade", "Lâmina Carregada", {"magic_damage_pct": 0.012, "melee_damage_pct": 0.01}, 4, "A arma zumbe de energia."),
		N("bm_shield_mastery", "Escudo Arcano", {"damage_reduction_pct": 0.01}, 4, "Barreira mais firme."),
		A("bm_spellblade"),
		O("bm_mana_siphon", {"kill_mana": 2}, 4, "Mana por inimigo morto."),
		N("bm_war_wizard", "Vigor da Lâmina", {"max_hp": 6, "melee_damage_pct": 0.01}, 4, "Mais vigor para resistir e atacar de perto."),
		N("bm_arc_reflex", "Reflexo Arcano", {"crit_chance": 0.008}, 4, "Reage num piscar."),
		A("bm_spectral_blades"),
		N("bm_blade_dance", "Dança das Lâminas", {"summon_power": 0.05, "melee_damage_pct": 0.008}, 4, "As lâminas espectrais cortam mais."),
		N("bm_resolve", "Determinação", {"hp_regen": 0.2, "mana_regen": 0.15}, 4, "Não desiste."),
		O("bm_warmage", {"melee_damage_pct": 0.02, "hp_regen": 0.15, "summon_power": 0.03}, 5, "Mestre da lâmina arcana."),
	],
	"leaves": [
		(2, N("bm_drill", "Esgrima Mística", {"melee_damage_pct": 0.01}, 3, "Treino de espada e feitiço.")),
		(7, N("bm_overcharge", "Sobrecarga", {"magic_damage_pct": 0.01}, 3, "Mais energia nos golpes.")),
		(12, N("bm_spectral_guard", "Guarda Espectral", {"summon_defense": 1, "summon_duration_pct": 0.08}, 3, "Lâminas espectrais mais duráveis.")),
	],
	"supremo": [
		N("bm_arcane_knight", "Cavaleiro Arcano", {"melee_damage_pct": 0.012, "magic_damage_pct": 0.012}, 5, "Equilíbrio perfeito."),
		N("bm_living_ward", "Proteção Viva", {"max_hp": 6, "max_mana": 5, "defense": 0.5}, 5, "Corpo e mana blindados."),
	],
}

TREES["sorcerer"] = {
	"file": "arcane",
	"trunk": [
		O("so_volatile", {"magic_damage_pct": 0.02}, 5, "Magia instável e forte."),
		A("so_chain_lightning"),
		O("so_chain_reaction", {"death_explosion": 0.08}, 5, "Inimigos mortos podem explodir."),
		N("so_static", "Estática", {"magic_damage_pct": 0.012, "crit_chance": 0.005}, 4, "O ar estala."),
		N("so_wild_mana", "Mana Selvagem", {"max_mana": 6, "mana_regen": 0.15}, 4, "Mana que transborda."),
		A("so_mimic"),
		N("so_shapeshifter", "Mutável", {"form_duration_pct": 0.06, "max_hp": 4}, 4, "O corpo aceita outras formas."),
		N("so_entropy", "Entropia", {"magic_damage_pct": 0.015}, 4, "Tudo tende ao caos."),
		O("so_arc_conduit", {"chain_jumps": 0.5, "form_duration_pct": 0.06}, 4, "Mais saltos nas correntes e transmutações mais longas."),
		A("so_cataclysm"),
		N("so_overload", "Sobrecarga", {"magic_damage_pct": 0.012, "cost_reduction_pct": 0.008}, 4, "Força total, menos custo."),
		N("so_fervor", "Fervor", {"crit_chance": 0.008}, 4, "Caos com sorte."),
		N("so_stoneflesh", "Couraça de Estilhaços", {"defense": 0.5, "damage_reduction_pct": 0.008}, 4, "Fragmentos de pedra formam uma camada protetora."),
		A("so_gargoyle_form"),
		N("so_unstable_core", "Coração de Gárgula", {"death_explosion": 0.05, "magic_damage_pct": 0.008}, 4, "A magia instável pode fazer inimigos explodirem ao morrer."),
		N("so_mana_storm", "Tempestade de Mana", {"mana_regen": 0.2, "max_mana": 5}, 4, "Mana em redemoinho."),
		O("so_chaos_lord", {"crit_chance": 0.01, "magic_damage_pct": 0.015}, 5, "Senhor do caos."),
	],
	"leaves": [
		(3, N("so_spark", "Centelha", {"magic_damage_pct": 0.01}, 3, "Começa pequeno.")),
		(7, N("so_twist", "Torção", {"form_duration_pct": 0.05}, 3, "Formas que duram.")),
		(11, N("so_ruin", "Ruína", {"crit_chance": 0.006, "death_explosion": 0.03}, 3, "Destruição que se espalha.")),
	],
	"supremo": [
		N("so_maelstrom", "Redemoinho do Caos", {"magic_damage_pct": 0.015, "chain_jumps": 0.5}, 4, "Raios que não param."),
		N("so_primordial", "Primordial", {"max_mana": 6, "crit_chance": 0.006}, 5, "Força de antes do mundo."),
	],
}

TREES["necromancer"] = {
	"file": "arcane",
	"trunk": [
		O("ne_grave_lore", {"summon_power": 0.04}, 5, "Saber dos túmulos."),
		N("ne_bone_dust", "Pó de Osso", {"max_mana": 5, "magic_damage_pct": 0.01}, 4, "Ingrediente de todo ritual."),
		A("ne_raise_skeleton"),
		N("ne_dark_pact", "Pacto Sombrio", {"summon_power": 0.03}, 4, "Os mortos obedecem mais."),
		N("ne_ossuary", "Ossuário", {"summon_defense": 1}, 3, "Ossos mais duros."),
		N("ne_grave_chill", "Frio da Cova", {"magic_damage_pct": 0.015}, 4, "O frio da morte."),
		A("ne_life_drain"),
		O("ne_bone_legion", {"summon_limit": 0.5}, 4, "A energia vital sustenta mais invocações ao mesmo tempo."),
		N("ne_blood_price", "Preço de Sangue", {"magic_damage_pct": 0.01, "max_mana": 4}, 4, "O sangue alheio alimenta o ritual."),
		N("ne_morbid", "Mórbido", {"summon_duration_pct": 0.1}, 4, "Os mortos ficam mais tempo."),
		A("ne_summon_spectre"),
		O("ne_soul_harvest", {"kill_heal": 2.5, "kill_mana": 1.5}, 4, "HP e mana por inimigo morto."),
		N("ne_wraith_bond", "Laço Espectral", {"summon_power": 0.03, "mana_regen": 0.15}, 4, "Espíritos ligados a você."),
		O("ne_undying_army", {"summon_duration_pct": 0.12, "summon_defense": 1}, 4, "Invocações mais duráveis."),
		N("ne_deathly_aura", "Aura Mortal", {"magic_damage_pct": 0.012, "damage_reduction_pct": 0.006}, 4, "A morte ronda."),
		N("ne_lich_lore", "Saber do Lich", {"max_mana": 6, "mana_regen": 0.2}, 4, "Segredos proibidos."),
		O("ne_death_mastery", {"magic_damage_pct": 0.015, "drain_power": 0.02}, 5, "Domínio da morte."),
	],
	"leaves": [
		(1, N("ne_gravedigger", "Coveiro", {"max_mana": 6}, 3, "Acostumado ao cemitério.")),
		(7, N("ne_marrow", "Essência Vital", {"summon_power": 0.02}, 3, "A energia vital fortalece suas invocações.")),
		(12, N("ne_soul_siphon", "Sifão de Almas", {"kill_mana": 1}, 3, "Cada alma vale mana.")),
	],
	"supremo": [
		N("ne_lord_of_bones", "Senhor dos Ossos", {"summon_power": 0.03, "summon_limit": 0.5}, 4, "Um exército inteiro."),
		N("ne_eternal", "Eterno", {"max_hp": 5, "drain_power": 0.01, "magic_damage_pct": 0.01}, 5, "Nem a morte o leva."),
	],
}

TREES["warlock"] = {
	"file": "arcane",
	"trunk": [
		O("wa_hex_lore", {"curse_power": 0.06}, 5, "Saber das maldições."),
		A("wa_weakness"),
		N("wa_dark_whispers", "Sussurros Sombrios", {"magic_damage_pct": 0.012}, 4, "Vozes que ensinam."),
		N("wa_pact_mark", "Marca do Pacto", {"max_mana": 5, "mana_regen": 0.15}, 4, "O demônio empresta mana."),
		A("wa_mana_theft"),
		O("wa_blood_pact", {"magic_damage_pct": 0.04, "max_hp": -4}, 4, "Mais dano mágico ao custo de HP."),
		N("wa_siphon", "Sifão", {"drain_power": 0.02}, 4, "Drena mais."),
		N("wa_malice", "Malícia", {"curse_power": 0.05, "crit_chance": 0.005}, 4, "Maldade pura."),
		A("wa_slowing_hex"),
		O("wa_dark_soul", {"mana_regen": 0.3, "kill_mana": 1}, 4, "Regeneração de mana e mana por inimigo morto."),
		N("wa_soul_armor", "Armadura de Almas", {"defense": 0.5, "max_hp": 5}, 4, "Almas que protegem."),
		N("wa_hexblade", "Peso da Maldição", {"magic_damage_pct": 0.012, "curse_power": 0.04}, 4, "Suas maldições pesam mais sobre os inimigos."),
		A("wa_shadow_form"),
		N("wa_void_gaze", "Olhar do Vazio", {"crit_chance": 0.008}, 4, "O vazio encara de volta."),
		N("wa_shadow_shroud", "Manto de Sombras", {"form_duration_pct": 0.06, "dodge_chance": 0.006}, 4, "Sombras mais longas."),
		N("wa_forbidden_rite", "Rito Proibido", {"max_mana": 5, "mana_regen": 0.15}, 4, "Um ritual que ninguém devia saber."),
		O("wa_demon_pact", {"curse_power": 0.08, "drain_power": 0.02, "magic_damage_pct": 0.02}, 5, "O pacto final."),
	],
	"leaves": [
		(2, N("wa_cursed_tongue", "Língua Maldita", {"curse_power": 0.04}, 3, "Palavras que ferem.")),
		(6, N("wa_life_tap", "Toque Vital", {"drain_power": 0.015, "hp_regen": 0.1}, 3, "Aprimora os drenos e a regeneração de vida.")),
		(11, N("wa_abyss", "Abismo", {"magic_damage_pct": 0.01}, 3, "Poder do fundo.")),
	],
	"supremo": [
		N("wa_archfiend", "Arquidemônio", {"magic_damage_pct": 0.015, "curse_power": 0.05}, 5, "Pacto com o pior."),
		N("wa_soul_eater", "Devorador de Almas", {"kill_heal": 2, "kill_mana": 1, "drain_power": 0.01}, 5, "Cada morte alimenta."),
	],
}

TREES["druid"] = {
	"file": "arcane",
	"trunk": [
		O("dr_wild_bond", {"summon_power": 0.04}, 5, "Laço com os animais."),
		A("dr_summon_wolf"),
		N("dr_herbalism", "Herbalismo", {"hp_regen": 0.2}, 4, "Ervas que curam."),
		N("dr_bark_skin", "Pele de Casca", {"defense": 0.5, "max_hp": 4}, 4, "Pele dura como árvore."),
		N("dr_pack_call", "Chamado da Matilha", {"summon_power": 0.04}, 4, "A matilha responde."),
		A("dr_wolf_form"),
		O("dr_regrowth", {"hp_regen": 0.3}, 4, "Regeneração de HP."),
		N("dr_feral", "Feroz", {"melee_damage_pct": 0.012, "form_duration_pct": 0.05}, 4, "O instinto toma conta."),
		N("dr_thorns", "Uivo Místico", {"magic_damage_pct": 0.012}, 4, "O poder selvagem do lobo fortalece seus feitiços."),
		A("dr_bear_form"),
		O("dr_pack_leader", {"summon_limit": 0.5, "form_duration_pct": 0.06}, 4, "Mais invocações e transmutações mais longas."),
		N("dr_oak_heart", "Coração de Carvalho", {"max_hp": 8}, 4, "Raízes profundas."),
		N("dr_wild_growth", "Crescimento Selvagem", {"summon_defense": 1, "summon_duration_pct": 0.08}, 3, "Animais mais resistentes."),
		A("dr_summon_bear"),
		N("dr_moonlight", "Luar", {"mana_regen": 0.2, "max_mana": 5}, 4, "A lua renova a mana."),
		N("dr_alpha", "Alfa", {"summon_power": 0.05, "melee_damage_pct": 0.008}, 4, "O líder da matilha."),
		O("dr_heart_of_wild", {"max_hp": 8, "defense": 1, "summon_defense": 1}, 5, "Coração da selva."),
	],
	"leaves": [
		(2, N("dr_forager", "Coletor", {"max_mana": 5}, 3, "Sempre acha o que precisa.")),
		(7, N("dr_claws", "Garras", {"melee_damage_pct": 0.01}, 3, "Garras afiadas.")),
		(11, N("dr_ancient_grove", "Bosque Antigo", {"hp_regen": 0.2, "damage_reduction_pct": 0.006}, 3, "Proteção das árvores velhas.")),
	],
	"supremo": [
		N("dr_archdruid", "Arquidruida", {"summon_power": 0.05, "form_duration_pct": 0.05}, 5, "A voz da floresta."),
		N("dr_worldtree", "Árvore do Mundo", {"max_hp": 8, "hp_regen": 0.2}, 5, "Vida que não acaba."),
	],
}

TREES["shaman"] = {
	"file": "arcane",
	"trunk": [
		O("sh_spirit_lore", {"magic_damage_pct": 0.02}, 5, "Saber dos espíritos."),
		A("sh_storm_totem"),
		N("sh_drums", "Tambores", {"max_mana": 5, "mana_regen": 0.15}, 4, "O ritmo chama os espíritos."),
		N("sh_charged_air", "Ar Carregado", {"magic_damage_pct": 0.012}, 4, "Cheiro de tempestade."),
		N("sh_totem_carver", "Entalhador de Totens", {"summon_power": 0.04}, 4, "Totens mais fortes."),
		A("sh_lightning_call"),
		O("sh_ancestors", {"max_mana": 7, "mana_regen": 0.25}, 4, "Mais mana máxima e regeneração de mana."),
		N("sh_thunderhead", "Nuvem de Trovão", {"magic_damage_pct": 0.012, "crit_chance": 0.005}, 4, "Raios mais violentos."),
		N("sh_feathered", "Passo Relâmpago", {"move_speed_pct": 0.01, "dodge_chance": 0.006}, 4, "Movimentos rápidos como um raio."),
		A("sh_raven_form"),
		O("sh_totemic_bond", {"summon_limit": 0.5, "chain_jumps": 0.5}, 4, "Mais invocações e mais saltos nos raios."),
		N("sh_spirit_guard", "Guarda Espiritual", {"defense": 0.5, "max_hp": 5}, 4, "Antepassados protegem."),
		N("sh_conductor", "Asas da Tempestade", {"magic_damage_pct": 0.012, "cost_reduction_pct": 0.008}, 4, "As asas do corvo canalizam a força da tempestade."),
		A("sh_spirit_crows"),
		N("sh_murder", "Bando de Corvos", {"summon_power": 0.05}, 4, "Corvos mais ferozes."),
		N("sh_rain_dance", "Dança da Chuva", {"mana_regen": 0.2, "hp_regen": 0.15}, 4, "A chuva renova."),
		O("sh_storm_caller", {"magic_damage_pct": 0.018, "summon_power": 0.03}, 5, "Senhor da tempestade."),
	],
	"leaves": [
		(2, N("sh_trance", "Transe", {"max_mana": 5}, 3, "Mente entre dois mundos.")),
		(7, N("sh_static_field", "Campo Estático", {"magic_damage_pct": 0.01}, 3, "Tudo ao redor faísca.")),
		(11, N("sh_ancestral_ward", "Proteção Ancestral", {"damage_reduction_pct": 0.008}, 3, "Os antigos guardam você.")),
	],
	"supremo": [
		N("sh_thunderlord", "Senhor do Trovão", {"magic_damage_pct": 0.015, "chain_jumps": 0.5}, 4, "O céu obedece."),
		N("sh_spirit_walker", "Andarilho Espiritual", {"summon_power": 0.04, "max_mana": 5}, 5, "Caminha com os espíritos."),
	],
}

TREES["healer"] = {
	"file": "arcane",
	"trunk": [
		O("he_devotion", {"heal_power": 0.025}, 5, "Devoção: curas mais fortes."),
		A("he_healing_circle"),
		N("he_gentle_touch", "Toque Gentil", {"heal_power": 0.015, "max_mana": 4}, 4, "Mãos que acalmam."),
		N("he_prayer", "Prece", {"mana_regen": 0.2}, 4, "Rezar renova."),
		N("he_sanctuary", "Santuário", {"defense": 0.5, "max_mana": 4}, 4, "Um lugar seguro."),
		A("he_renew"),
		N("he_blessing", "Bênção", {"hp_regen": 0.15, "max_mana": 4}, 4, "Abençoado pela luz."),
		N("he_pilgrim", "Peregrino", {"move_speed_pct": 0.01, "max_mana": 5}, 4, "Conhece os caminhos."),
		N("he_light_lance", "Lança de Luz", {"magic_damage_pct": 0.012}, 4, "A luz também fere."),
		A("he_town_portal"),
		O("he_return_gate", {"portal_return": 1}, 1, "O portal leva e traz de volta.", cost=2),
		N("he_holy_fire", "Energia do Portal", {"magic_damage_pct": 0.012}, 4, "A energia que abre caminhos também fortalece seus feitiços."),
		N("he_aegis", "Proteção Divina", {"damage_reduction_pct": 0.01}, 4, "A luz amortece golpes."),
		A("he_guardian_aura"),
		O("he_resurrection", {"self_resurrect": 1}, 1, "Volta da morte uma vez a cada 5 minutos.", cost=4),
		N("he_grace", "Graça", {"heal_power": 0.01, "mana_regen": 0.15}, 4, "A graça renova."),
		O("he_martyr", {"resurrect_cd_pct": 0.1, "resurrect_hp_pct": 0.04, "heal_power": 0.015}, 5, "O sacrifício que salva."),
	],
	"leaves": [
		(2, N("he_acolyte", "Acólito", {"max_mana": 5}, 3, "Os primeiros passos no templo.")),
		(7, N("he_purity", "Pureza", {"heal_power": 0.015}, 3, "Coração limpo.")),
		(12, N("he_vigil", "Vigília", {"max_hp": 5}, 3, "Nunca dorme em serviço.")),
	],
	"supremo": [
		N("he_saint", "Santo", {"heal_power": 0.02, "max_hp": 5}, 5, "Milagres em cada gesto."),
		N("he_beacon", "Farol da Luz", {"magic_damage_pct": 0.012, "mana_regen": 0.15}, 5, "Ilumina e protege."),
	],
}


# --- Montagem ---------------------------------------------------------------------

def load_old() -> dict:
	"""Árvores da v13 (fonte de nomes, descrições, magias e min_level dos nós
	antigos). Lidas de SRC_V13; na primeira execução o arquivo é criado a partir
	dos JSON atuais (ainda no formato antigo, sem `gates`)."""
	if not SRC_V13.exists():
		snap = {}
		for f, path in OUT.items():
			data = json.loads(path.read_text(encoding="utf-8"))
			for tid, tree in data.items():
				if "gates" in tree:
					raise SystemExit("%s já está no formato v14; restaure %s" % (path, SRC_V13))
				snap[tid] = dict({"file": f}, **tree)
		SRC_V13.parent.mkdir(parents=True, exist_ok=True)
		text = json.dumps(snap, ensure_ascii=False, indent="\t").replace("\n", "\r\n") + "\r\n"
		SRC_V13.write_bytes(text.encode("utf-8"))
	snap = json.loads(SRC_V13.read_text(encoding="utf-8"))
	old = {}
	for tid, tree in snap.items():
		tree = dict(tree)
		f = tree.pop("file")
		old[tid] = (f, tree)
	return old


def active_scaling(pid: str) -> dict:
	return dict(SCALING[ACTIVE_KIND.get(pid, "dmg")])


def scaling_text(sc: dict) -> str:
	parts = []
	if sc.get("power_pct"):
		parts.append("+%d%% de poder" % round(sc["power_pct"] * 100))
	if sc.get("duration_pct"):
		parts.append("+%d%% de duração" % round(sc["duration_pct"] * 100))
	if sc.get("cooldown_pct"):
		parts.append("%d%% de recarga" % round(sc["cooldown_pct"] * 100))
	return "Cada rank acima do 1º: %s." % ", ".join(parts)


def build_tree(tid: str, spec: dict, old_tree: dict) -> dict:
	old_nodes = old_tree["nodes"]
	trunk = spec["trunk"]
	skill = old_tree.get("skill", "")
	nodes: dict = {}
	pos: dict = {}
	# Tronco: um nó por linha; ativas na col 2, passivas alternando col 1/3 por trecho.
	seg = 0
	prev = None
	for i, item in enumerate(trunk):
		pid = item["id"]
		if item.get("active"):
			col = 2
			seg += 1
		elif i == 0 or i == len(trunk) - 1:
			col = 2
		else:
			col = 1 if seg % 2 == 1 else 3
		pos[pid] = (col, i)
		nodes[pid] = make_node(item, old_nodes, skill, [prev] if prev else [], col, i)
		prev = pid
	# Folhas: mesma linha do nó do tronco que exigem, na borda (col 0 ou 4).
	for idx, item in spec["leaves"]:
		req = trunk[idx]["id"]
		rc, rr = pos[req]
		col = 0 if rc <= 1 else 4
		if rc == 2 and rr % 2 == 0:
			col = 0
		nodes[item["id"]] = make_node(item, old_nodes, skill, [req], col, rr)
		pos[item["id"]] = (col, rr)
	# Supremo: row 17, cols 1 e 3, exigem o capstone.
	cap = trunk[-1]["id"]
	for j, item in enumerate(spec["supremo"]):
		col = 1 if j == 0 else 3
		nodes[item["id"]] = make_node(item, old_nodes, skill, [cap], col, len(trunk))
	# Ordena por (row, col) — o sim e a UI percorrem nessa ordem.
	ordered = dict(sorted(nodes.items(), key=lambda kv: (kv[1]["row"], kv[1]["col"])))
	out = {"branches": old_tree["branches"], "skill": skill}
	if "_doc" in old_tree:
		out["_doc"] = "v14: árvore gerada por tools/build_perks_v14.py (camadas com portões, ativas até rank 5)."
	out["gates"] = [dict(g) for g in GATES]
	out["nodes"] = ordered
	return out


def make_node(item: dict, old_nodes: dict, skill: str, requires: list, col: int, row: int) -> dict:
	pid = item["id"]
	old = old_nodes.get(pid, {})
	if item.get("active"):
		if not old:
			raise SystemExit("ativa %s não existe nos dados antigos" % pid)
		sc = active_scaling(pid)
		desc = old["description"].strip()
		n = {
			"name": old["name"],
			"description": desc + (" " if desc.endswith(".") else ". ") + scaling_text(sc),
			"type": "active",
			"spell": old["spell"],
			"skill": old.get("skill", skill),
			"max_rank": ACTIVE_MAX_RANK,
			"cost": ACTIVE_COST,
			"rank_scaling": sc,
		}
		if int(old.get("min_level", 0)) > 0:
			n["min_level"] = int(old["min_level"])
	else:
		if not item["new"] and not old:
			raise SystemExit("passiva antiga %s não existe" % pid)
		if item["new"] and old:
			raise SystemExit("id novo %s já existe" % pid)
		n = {
			"name": item.get("name") or old["name"],
			"description": passive_description(item["flavor"], item["effects"], item["max_rank"]),
			"type": "passive",
			"skill": old.get("skill", skill),
			"effects": item["effects"],
			"max_rank": item["max_rank"],
			"cost": item["cost"],
		}
		if not item["new"] and int(old.get("min_level", 0)) > 0:
			n["min_level"] = int(old["min_level"])
	if requires:
		n["requires"] = requires
	n["col"] = col
	n["row"] = row
	return n


def validate(trees: dict, old: dict) -> list:
	errs = []
	for tid, t in trees.items():
		if len(TREES[tid]["trunk"]) != 17:
			errs.append("%s: tronco com %d nós (esperado 17: rows 0..16)" % (tid, len(TREES[tid]["trunk"])))
		nodes = t["nodes"]
		old_ids = set(old[tid][1]["nodes"].keys())
		missing = old_ids - set(nodes.keys())
		if missing:
			errs.append("%s: nós antigos faltando %s" % (tid, sorted(missing)))
		if not 20 <= len(nodes) <= 26:
			errs.append("%s: %d nós" % (tid, len(nodes)))
		cells = set()
		for pid, n in nodes.items():
			c = (n["col"], n["row"])
			if c in cells:
				errs.append("%s: célula repetida %s" % (tid, c))
			cells.add(c)
			if not (0 <= n["col"] <= 4 and 0 <= n["row"] <= 18):
				errs.append("%s: %s fora da grade" % (tid, pid))
			for r in n.get("requires", []):
				if r not in nodes:
					errs.append("%s: %s requer %s fora" % (tid, pid, r))
				elif nodes[r]["row"] > n["row"]:
					errs.append("%s: %s requer nó abaixo" % (tid, pid))
			if n["type"] == "passive":
				if not 1 <= n["max_rank"] <= 5:
					errs.append("%s: %s max_rank %d" % (tid, pid, n["max_rank"]))
				if set(n["effects"]) - FLAG_KEYS and n["max_rank"] < 3:
					errs.append("%s: passiva %s com menos de 3 ranks" % (tid, pid))
				for k in n["effects"]:
					if k not in LABELS and k not in FLAG_KEYS:
						errs.append("%s: %s efeito desconhecido %s" % (tid, pid, k))
		# Espaçamento: entre uma ativa e a ativa anterior na cadeia, 2–3 passivas.
		for pid, n in nodes.items():
			if n["type"] != "active":
				continue
			count = 0
			cur = n.get("requires", [None])[0]
			while cur is not None and nodes[cur]["type"] != "active":
				count += 1
				cur = (nodes[cur].get("requires") or [None])[0]
			if cur is not None and not 2 <= count <= 3:
				errs.append("%s: %s tem %d passivas desde a ativa anterior" % (tid, pid, count))
	return errs


def main() -> None:
	check_only = "--check" in sys.argv
	old = load_old()
	if set(old) != set(TREES):
		raise SystemExit("árvores diferentes: %s" % (set(old) ^ set(TREES)))
	out_files: dict = {"physical": {}, "arcane": {}}
	built = {}
	for tid, (f, tree) in old.items():
		t = build_tree(tid, TREES[tid], tree)
		built[tid] = t
		out_files[f][tid] = t
	errs = validate(built, old)
	from build_specializations import expand
	expand(built, passive_description, check_only)
	for tid, t in built.items():
		n = t["nodes"]
		act = sum(1 for x in n.values() if x["type"] == "active")
		full = sum(x["max_rank"] * x["cost"] for x in n.values())
		print("%-12s %2d nós (%d ativas), %3d pontos para completar" % (tid, len(n), act, full))
	if errs:
		for e in errs:
			print("ERRO:", e)
		raise SystemExit(1)
	if check_only:
		return
	for f, data in out_files.items():
		text = json.dumps(data, ensure_ascii=False, indent="\t").replace("\n", "\r\n") + "\r\n"
		OUT[f].write_bytes(text.encode("utf-8"))
		print("escrito", OUT[f].relative_to(ROOT))


if __name__ == "__main__":
	main()
