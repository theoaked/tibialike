"""Gera as técnicas, os ícones e os ramos opcionais. Execute build_perks_v14.py."""
from pathlib import Path
import json

ROOT = Path(__file__).resolve().parents[1]
SCHOOLS = dict(zip(
    "warrior knight paladin barbarian monk archer thief assassin mage battlemage sorcerer necromancer warlock druid shaman healer".split(),
    "blades defense holy heavy unarmed archery stealth stealth elemental elemental elemental shadow shadow nature nature holy".split()))
TECH = {}
ART = {}
BRANCHES = {tree: [] for tree in SCHOOLS}


def add(tree, sid, name, art, desc, cost, cd, script, track, **opts):
    skill = SCHOOLS[tree]
    data = dict(name=name, description=desc, type="ability", skill=skill, skill_track=track,
                resource="mana" if track == "magic" or skill == "holy" else "stamina",
                cost=cost, cooldown=cd, **opts)
    if script:
        data["script"] = "res://scripts/abilities/" + script + ".gd"
    else:
        data["type"] = "projectile"
    BRANCHES[tree].append(sid)
    TECH[sid] = data
    ART[sid] = art


def hit(tree, sid, name, art, desc, cost, cd, damage, **opts):
    add(tree, sid, name, art, desc, cost, cd, "strike", "melee", damage=damage, **opts)


def pact(tree, sid, name, mob, hp, damage, cd, cost, duration, tint, desc, **opts):
    summon = dict(kind=sid, name=name, mob=mob, hp=hp, damage=damage, duration=duration,
                  speed=135, scale=.9, tint=tint + [1], **opts)
    school = SCHOOLS[tree]
    cast = {"shadow":"dark", "elemental":"arcane", "archery":"nature"}.get(school, school)
    add(tree, sid, name, "ally", desc, cost, cd, "summon", "magic",
        summon=summon, color=tint, vfx={"cast":cast+"_cast"})


def field(tree, sid, name, art, desc, cost, cd, damage, color, cast, pulses, radius, **opts):
    add(tree, sid, name, art, desc, cost, cd, "sigil", "magic", damage=damage,
        color=color, vfx={"cast":cast+"_cast"}, pulses=pulses, radius=radius,
        gear_scale=.28, range=204, **opts)


def missiles(tree, sid, name, art, desc, cost, cd, damage, count, color, cast, **opts):
    add(tree, sid, name, art, desc, cost, cd, "", "magic", damage=damage, count=count,
        color=color, speed=345, range=320, gear_scale=.52, spread_deg=18*(count-1),
        fx={"fire":"fire_bolt", "ice":"ice_lance", "arcane":"magic_bolt", "holy":"magic_bolt"}[cast],
        vfx={"cast":cast+"_cast", "trail":cast+"_trail",
             "impact":{"ice":"ice_shatter","fire":"fire_explosion"}.get(cast,cast+"_impact")}, **opts)


GOLD = [1, .84, .37]
FROST = [.49, .86, 1]
VOID = [.75, .44, 1]
FIRE = [1, .44, .15]
JADE = [.44, 1, .62]

hit("warrior","split_edge","Fio Serrado","rend","Corte frontal que abre uma ferida de 4 de dano por segundo por 5 s.",
    18, 5, 18, bleed=dict(dps=4,duration=5))
hit("warrior","steel_orbit","Órbita de Aço","orbit","Dois giros consecutivos. Cada golpe recupera 8% do dano causado.",
    35, 12, 15, mode="spin", ticks=2, interval=.38, gear_scale=.6, heal_pct=.08)
hit("knight","shield_quake","Abalo de Ferro","shield","Estremece o solo ao redor. Soma 80% da defesa ao dano e reduz a velocidade pela metade por 3 s.",
    24, 8, 19, mode="spin", ticks=1, defense_scale=.8, slow=dict(factor=.5,duration=3))
hit("knight","iron_verdict","Veredito","spear","Golpe frontal. Soma 120% da defesa ao dano e atordoa por 1,8 s.",
    32, 11, 24, defense_scale=1.2, stun=1.8, vfx_hit="daze")
hit("paladin","dawn_edge","Fio da Aurora","sunblade","A lâmina sagrada cura 35% do dano do golpe frontal e atordoa por 0,7 s.",
    19, 7, 23, heal_pct=.35, stun=.7, vfx_hit="holy_impact")
field("paladin","sanctum","Solo Sacro","sun","Consagra o chão sob seus pés. Quatro pulsos ferem inimigos e curam aliados próximos.",
      38, 14, 10, GOLD, "holy", 4, 86, heal=6, centered=True)
hit("barbarian","axe_storm","Chuva de Aço","axes","Dois golpes frontais em rápida sucessão. Causam o dobro de dano abaixo de 35% de vida.",
    26, 8, 22, mode="flurry", hits=2, hit_mult=.86, interval=.27, execute=dict(threshold=.35,mult=2))
hit("barbarian","rupture_ground","Terra Rasgada","quake","Arremessa o machado no ponto mirado e faz sangrar os inimigos por 4 s.",
    34, 10, 28, mode="aim_area", range=175, radius=54, vfx_area="ground_slam", bleed=dict(dps=6,duration=4))
hit("monk","still_palm","Palma Serena","palm","Golpe de punho que atordoa o arco frontal por 2 s. Recupera 30% do dano.",
    16, 6, 0, punch_base=True, stun=2, heal_pct=.3, vfx_swing="fist_hit")
hit("monk","lotus_kick","Lótus de Aço","lotus","Três giros ao redor do monge. Cada acerto usa o dano do Soco e retarda os inimigos.",
    33, 12, 0, punch_base=True, mode="spin", ticks=3, interval=.34, slow=dict(factor=.65,duration=2))
add("archer","winter_fan","Leque Polar","arrows","Dispara três flechas em leque estreito. Reduz a velocidade dos alvos em 65% por 3 s.",
    21, 6, "volley","ranged",requires_weapon=["bow"], damage=14, count=3, spread_deg=18, speed=430,
    range=365, fx="arrow_shot", color=FROST, slow=dict(factor=.35,duration=3),
    vfx=dict(cast="bow_cast",trail="ice_trail",impact="ice_shatter"))
pact("archer","snow_hunter","Lobo da Neve","snow_wolf",85,12,19,30,40,FROST,
     "Chama um lobo veloz para perseguir presas por 40 s. Escala com Arquearia.", attack_cooldown=.86)
hit("thief","venom_fan","Dardos Tóxicos","venom","Arremessa dardos em uma pequena área. Aplica veneno por 5 s e reduz a velocidade em 40%.",
    23, 8, 14, mode="aim_area",range=172,radius=49,poison=dict(dps=5,duration=5),
    slow=dict(factor=.6,duration=3),vfx_area="ambush_strike")
hit("thief","pilfer_blade","Fio da Fortuna","coin","Um corte frontal que rouba ouro e cura 20% do dano. Só é possível roubar cada inimigo uma vez.",
    26, 9, 25, steal_gold=dict(min=4,per_level=1),heal_pct=.2)
hit("assassin","gloom_fangs","Presas Noturnas","fang","Dois golpes envenenados. Bônus de 60% em emboscadas ou contra vítimas lentas.",
    26, 8, 17, mode="flurry",hits=2,interval=.18,hit_mult=.85,backstab_mult=1.6,poison=dict(dps=3,duration=4))
hit("assassin","blood_moon","Lua de Sangue","moon","Um giro abre feridas. O impacto triplica o dano contra alvos com até 25% de vida.",
    32, 13, 26, mode="spin",ticks=1,bleed=dict(dps=4,duration=4),execute=dict(threshold=.25,mult=3))

missiles("mage","prism_shards","Estilhaços","crystals","Leque de cinco lascas de gelo. Reduz a velocidade em 50% por 2 s.",
         28,5,15,5,FROST,"ice",slow=dict(factor=.5,duration=2))
field("mage","ember_seal","Selo de Brasas","flame","Grava uma runa na mira. Cinco pulsos de fogo castigam inimigos que permanecerem no círculo.",
      39,12,14,FIRE,"fire",5,78)
field("battlemage","runic_forge","Forja Rúnica","forge","Cria um anel sob seus pés. Três pulsos somam 40% da defesa ao dano de cada impacto.",
      28,9,10,VOID,"arcane",3,74,centered=True,defense_scale=.4)
pact("battlemage","forge_guard","Sentinela","magma_golem",154,16,24,42,42,[.8,.72,1],
     "Anima um guardião de magma por 42 s. Tem 6 de defesa e golpes pesados.", defense=6,attack_cooldown=1.55)
missiles("sorcerer","cinder_split","Três Sóis","suns","Arremessa três projéteis de fogo divergentes. Mire de perto para concentrar o dano.",
         25,5,21,3,FIRE,"fire")
field("sorcerer","astral_well","Poço Astral","eye","Quatro ondas na mira reduzem a velocidade em 70%. Ótimo para manter alvos na área.",
      36,13,13,VOID,"arcane",4,92,slow=.3)
field("necromancer","ossuary","Ossário","bones","Faz espinhos brotarem na mira por quatro pulsos. Drena 15% do dano causado.",
      28,10,11,[.65,1,.79],"dark",4,72,drain=.15)
pact("necromancer","bone_guard","Guarda Óssea","skeleton_warrior",95,10,22,45,42,[.79,.94,1],
     "Ergue dois guerreiros com 3 de defesa por 42 s. Ocupam duas vagas.",count=2,defense=3,attack_cooldown=1.4)
pact("necromancer","grave_archon","Arconte","necromancer",110,18,26,48,55,VOID,
     "Chama um arconte que dispara magia sombria à distância por 55 s.",ranged=dict(range=255,fx="dark_bolt",color=VOID),attack_cooldown=1.6)
pact("warlock","pact_hound","Cão do Pacto","hellhound",76,12,17,29,32,[1,.62,.76],
     "Traz um caçador infernal de ataques rápidos por 32 s.",attack_cooldown=.87)
field("warlock","red_tithe","Dízimo Rubro","blood","Cinco pulsos sob seus pés roubam 25% do dano. O sacrifício é mais eficaz cercado por inimigos.",
      42,16,12,[1,.22,.4],"dark",5,85,drain=.25,centered=True)
field("shaman","root_circle","Raízes","roots","Raízes na área mirada atingem três vezes e reduzem a velocidade em 80%.",
      24,9,10,JADE,"nature",3,88,slow=.2)
pact("shaman","life_tree","Árvore Vital","blighted_treant",104,1,22,43,18,JADE,
     "Planta na mira uma árvore que cura o grupo próximo a cada 2 s por 18 s.",
     static=True,at_aim=True,pulse=dict(kind="heal",every=2,radius=115,amount=6))
missiles("healer","star_light","Luz Guia","star","Três estrelas sagradas ferem inimigos e reduzem a velocidade em 40% por 2 s.",
         21,6,17,3,GOLD,"holy",slow=dict(factor=.6,duration=2))
field("healer","oasis","Oásis","plus","Marca uma área na mira. Cinco ondas restauram a vida de todos os aliados dentro do círculo.",
      38,15,0,JADE,"heal",5,90,heal=13)

# Cada técnica tem uma especialização que também serve a outras builds.
# A segunda opção diminui somente a recarga da ativa à qual está ligada.
SYNERGY = {
    "split_edge": ("Farpas", dict(bleed_pct=.075)),
    "steel_orbit": ("Segundo Fôlego", dict(kill_heal=2, max_stamina=3)),
    "shield_quake": ("Contrapeso", dict(defense=1, counter_pct=.04)),
    "iron_verdict": ("Couraça", dict(max_hp=9, defense=1)),
    "dawn_edge": ("Liturgia", dict(heal_power=.045, melee_damage_pct=.01)),
    "sanctum": ("Coro", dict(aura_power_pct=.055, mana_regen=.15)),
    "axe_storm": ("Impulso", dict(stamina_regen=.5, crit_chance=.007)),
    "rupture_ground": ("Laceração", dict(bleed_chance=.025, bleed_pct=.04)),
    "still_palm": ("Mente Vazia", dict(punch_speed_pct=.045)),
    "lotus_kick": ("Pés de Vento", dict(punch_damage_pct=.035, dodge_chance=.007)),
    "winter_fan": ("Aljava Dupla", dict(multishot_extra=.5, ranged_damage_pct=.01)),
    "snow_hunter": ("Matilha", dict(summon_power=.055, ranged_damage_pct=.01)),
    "venom_fan": ("Tocaia", dict(trap_power_pct=.05, backstab_pct=.045)),
    "pilfer_blade": ("Fuga Ágil", dict(stealth_speed_pct=.055, dodge_chance=.01)),
    "gloom_fangs": ("Ponto Cego", dict(backstab_pct=.08)),
    "blood_moon": ("Açougueiro", dict(bleed_pct=.06, kill_heal=2)),
    "prism_shards": ("Refração", dict(crit_chance=.012, max_mana=4)),
    "ember_seal": ("Brasa Viva", dict(kill_mana=2, magic_damage_pct=.012)),
    "runic_forge": ("Metal Vivo", dict(defense=1, enchant_power_pct=.045)),
    "forge_guard": ("Liga Arcana", dict(summon_defense=1, mana_shield_pct=.015)),
    "cinder_split": ("Centelhas", dict(chain_jumps=.5, magic_damage_pct=.01)),
    "astral_well": ("Distorção", dict(cost_reduction_pct=.025, max_mana=4)),
    "ossuary": ("Tutela Fúnebre", dict(drain_power=.06, max_hp=6)),
    "bone_guard": ("Falange", dict(summon_limit=.5, summon_defense=1)),
    "grave_archon": ("Coroa Fúnebre", dict(summon_power=.05, death_explosion=.02)),
    "pact_hound": ("Vínculo Impuro", dict(summon_power=.055, curse_power=.04)),
    "red_tithe": ("Pacto Carmim", dict(drain_power=.08, hp_regen=.2)),
    "root_circle": ("Seiva", dict(heal_power=.03, mana_regen=.25)),
    "life_tree": ("Solo Fértil", dict(summon_duration_pct=.085, summon_defense=1)),
    "star_light": ("Voto Solar", dict(magic_damage_pct=.018, kill_mana=2)),
    "oasis": ("Água Bendita", dict(heal_power=.06, mana_regen=.15)),
    "spider_form": ("Fios de Seda", dict(trap_power_pct=.045, dodge_chance=.008)),
    "boar_form": ("Couro Grosso", dict(defense=1, max_hp=6)),
    "jackal_form": ("Rastro", dict(move_speed_pct=.018, crit_chance=.007)),
    "frost_slime_form": ("Degelo", dict(mana_shield_pct=.018, mana_regen=.2)),
    "scorpion_form": ("Ferrão", dict(bleed_chance=.025, crit_chance=.007)),
    "treant_form": ("Cerne Vivo", dict(max_hp=7, hp_regen=.3)),
    "hellhound_form": ("Caça Ardente", dict(kill_heal=2, melee_damage_pct=.014)),
    "wraith_form": ("Além do Véu", dict(drain_power=.05, magic_damage_pct=.016)),
    "elder_root_form": ("Anéis do Tempo", dict(summon_power=.05, form_duration_pct=.06)),
    "wyrm_form": ("Sangue Antigo", dict(form_duration_pct=.075, damage_reduction_pct=.012)),
}
# Uma assinatura anterior de cada árvore também recebe um caminho de recarga.
SIGNATURE = dict(zip(SCHOOLS, (
    "warrior_riposte knight_shield_wall paladin_divine_shield barbarian_leap monk_counter_palm "
    "archer_arrow_rain thief_vanish assassin_shadow_step fire_form spectral_blades "
    "gargoyle_form raise_skeleton shadow_form summon_bear spirit_crows guardian_aura").split()))


def quicken(pid, hub):
    cid = pid + "_tempo"
    hub["cooldown_perk"] = cid
    return cid, dict(name="Cadência", type="passive", skill=hub["skill"], max_rank=3, cost=1,
                     description=f"Reduz apenas a recarga de {hub['name']} em 15% por rank, até 45%.",
                     effects={"technique_cooldown_pct": .15})


def specialize(tree_id, tree, forms, passive_description):
    nodes = tree["nodes"]
    skill = tree["skill"]
    items = list(nodes.items())
    root = items[0]
    crown = items[-3:]
    tiers = [[] for _ in range(5)]
    hubs, early = [], []
    for pid, node in items[1:-3]:
        if node["type"] == "active":
            hubs.append((pid, node, []))
        elif hubs:
            hubs[-1][2].append((pid, node))
        else:
            early.append((pid, node))
    tiers[0].append((*root, early))
    # As duas passivas finais do Espectro passam para o novo Arconte.
    late = []
    if tree_id == "necromancer":
        late = hubs[-1][2][-2:]
        del hubs[-1][2][-2:]
    for i, (pid, hub, leaves) in enumerate(hubs):
        level = [0,1,1,2,3][i] if len(hubs)==5 else i
        if hub["spell"] == SIGNATURE[tree_id]:
            leaves.append(quicken(pid, hub))
        tiers[level].append((pid, hub, leaves))

    if tree_id == "druid":
        new = list(forms)
        layers = [0,0,1,1,2,2,3,3,4,4]
        assert new[-1] == "wyrm_form"
    else:
        new = BRANCHES[tree_id]
        layers = [0,2,3] if len(new)==3 else [0,3]
    for sid, layer in zip(new, layers, strict=True):
        sp = (forms if sid in forms else TECH)[sid]
        pid = "path_" + sid
        scaling = dict(power_pct=.09, cooldown_pct=-.03)
        if "summon" in sp or "form" in sp:
            scaling = dict(power_pct=.06, duration_pct=.05, cooldown_pct=-.04)
        hub = dict(name=sp["name"], type="active", description=sp["description"], spell=sid,
                   skill=skill, max_rank=5, cost=2, rank_scaling=scaling,
                   min_level=22 if sid=="wyrm_form" else [2,4,8,12,18][layer])
        title, effects = SYNERGY[sid]
        cap = 4 if .5 in effects.values() else 3
        bonus = dict(name=title, type="passive", skill=skill, effects=effects, max_rank=cap, cost=1,
                     description=passive_description("O bônus permanece ao usar outras técnicas.", effects, cap))
        leaves = [(pid+"_gift",bonus),quicken(pid,hub)]
        if sid == "grave_archon":
            leaves.extend(late)
        tiers[layer].append((pid, hub, leaves))
    tiers[4].insert(0, (*crown[0], crown[1:]))

    # As camadas usam pontos investidos. Uma ativa pode ser aprendida sem
    # comprar as outras. Seus satélites, por sua vez, exigem aquela ativa.
    gates = []
    row = 0
    out = {}
    for level, groups in enumerate(tiers):
        gates.append(dict(tree["gates"][level],row=row))
        for pid, hub, leaves in groups:
            hub.pop("requires",None)
            if level==0 and pid==hubs[0][0]:
                hub["requires"] = [root[0]]
            hub.update(row=row,col=2)
            out[pid] = hub
            assert len(leaves)<=5
            cells = [(0,0),(4,0),(1,1),(3,1),(2,1)]
            if len(leaves)==3:
                cells = [(0,0),(4,0),(2,1)]
            for (lid, leaf), (col, dy) in zip(leaves,cells):
                leaf.update(row=row+dy,col=col,requires=[pid])
                out[lid] = leaf
            row += 1 + (len(leaves)>2)
    assert nodes.keys() <= out.keys()
    tree.update(gates=gates,nodes=out)
    tree.pop("_doc",None)


def expand(trees, description_fn, check_only):
    forms = json.loads((ROOT/"data/spells/druid_forms.json").read_text(encoding="utf8"))
    assert set(SYNERGY) == set(TECH) | set(forms)
    for tree_id, tree in trees.items():
        specialize(tree_id,tree,forms,description_fn)
    if not check_only:
        path = ROOT/"data/spells/specializations.json"
        path.write_text(json.dumps(TECH,ensure_ascii=False,indent="\t")+"\n",encoding="utf8")

