# Créditos de arte

O visual do jogo vem de:

- **Personagens animados**: camadas **LPC (Liberated Pixel Cup)** —
  CC-BY-SA 3.0 / GPL 3.0 / OGA-BY 3.0 (licença aprovada pelo usuário na
  rodada v3). **Atribuição obrigatória**: ver a seção "LPC" abaixo e a lista
  completa por arquivo em [`lpc/CREDITS_LPC.md`](lpc/CREDITS_LPC.md).
- **Player (paper doll das 3 classes)**: arte própria gerada com **PixelLab**
  (pixellab.ai) na conta do dono do projeto, em 2026-12-22 — corpo base,
  roupas, cabelo, armaduras e elmos (`chars/plb_*.png`, personagem
  `5c623572-6924-4f41-8df4-4c3e10168332`), montados por
  `tools/build_pixellab.py`. Uso sujeito aos termos de serviço do PixelLab
  (https://pixellab.ai/termsofservice). Armas, arcos e escudos dessas sheets
  são pixel art desenhada à mão no próprio projeto (`tools/pixellab_held.py`,
  CC0), posicionada pela mão medida com o `estimate_skeleton` do PixelLab.
- **Mapa, ícones de item, magias, projéteis e mobs sem LPC**: **um pack CC0**
  (Dungeon Crawl Stone Soup) + alguns desenhos **procedurais**.
- **Interface (tema medieval)**: fontes **SIL OFL 1.1** (Jersey 10 e
  Jacquard 24) + texturas **procedurais** (CC0). Ver a seção "Interface".

Nenhum asset de Tibia/CipSoft ou de outro jogo comercial é usado, e nada
com cláusula NC (não comercial) ou ND.

## Pack usado

| Pack | Autor(es) | Licença | URL |
|---|---|---|---|
| Dungeon Crawl Stone Soup — "Dungeon Crawl 32x32 tiles" (arquivo `Dungeon Crawl Stone Soup Full_0.zip`) | Artistas do Dungeon Crawl Stone Soup / RLTiles (lista no README do pack: Eino Keskitalo, David Lawrence Ramsey, Enne Walker, Denzi, Johanna Ploog, David Ploog, Porkchop, Adam Borowski, e outros) | **CC0 1.0** — atribuição não obrigatória, creditamos por cortesia | https://opengameart.org/content/dungeon-crawl-32x32-tiles (também em https://github.com/crawl/tiles) |

A licença foi conferida na página do OpenGameArt (campo "License(s): CC0") e
no `LICENSE.txt` dentro do zip (texto CC0 1.0 Universal).

Só os PNGs efetivamente usados foram copiados/compostos para `assets/` — o
pack inteiro NÃO está no repositório.

## Gerados proceduralmente

Desenhados por `tools/build_assets.py` (Pillow); liberados como CC0 junto
com o projeto:

- Ícones: `rat_tail`, `spider_silk`, `bat_wing`, `slime_gel`, `goblin_ear`,
  `orc_tusk`, `healing_herb`, `sealed_letter`
- Tiles: `wood_0` e `wood_1` (piso de madeira) dentro de `tiles/world_tiles.png`

Vários outros arquivos são **derivados** do pack (recolor, rotação,
composição de camadas da "paper doll" do DCSS) — marcados na tabela abaixo.

## Como regenerar

1. Baixe e extraia o zip do pack (link acima) numa pasta fora do repo.
2. `pip install pillow`
3. Na raiz do repo: `python tools/build_assets.py "<pasta>/Dungeon Crawl Stone Soup Full"`
   (sobrescreve os PNGs em `assets/sprites/**` e `assets/tiles/world_tiles.png`;
   é determinístico).
4. `godot --headless --path . --import`
5. Só se quiser recriar os mapas do zero:
   `godot --headless --path . --script res://tools/build_town_tiles.gd`
   (**sobrescreve** `scenes/world/town_tiles.tscn`; o `tiles/world_tileset.tres`
   só é regravado com `-- --tileset` ou se não existir) e
   `godot --headless --path . --script res://tools/build_dungeons.gd`
   (**sobrescreve** `crypt_tiles.tscn` e `cave_tiles.tscn`). Ambos perdem
   edições feitas à mão no editor.
6. Conferir, em todos os mapas, se NPC/spawner/baú/escada/spawn point ficou
   colado em parede/água/árvore (ou spawner dentro da cidade):
   `godot --headless --path . --script res://tools/check_tile_collisions.gd`

## Convenção de caminhos (lookup em `scripts/globals/sprite_lookup.gd`)

| Entidade | Caminho | Função |
|---|---|---|
| Mob | `assets/sprites/mobs/<mob_id>.png` | `SpriteLookup.for_mob` |
| Item (ícone) | `assets/sprites/items/<item_id>.png` | `SpriteLookup.for_item` |
| Classe | `assets/sprites/player/<class_id>.png` | `SpriteLookup.for_class` |
| NPC | `assets/sprites/npcs/<npc_id>.png` | `SpriteLookup.for_npc` |
| Projétil | `assets/sprites/fx/<spell_id>.png` (aponta pra direita, +X) | `SpriteLookup.for_fx` |
| Ícone de magia | `assets/sprites/spells/<spell_id>.png` | `SpriteLookup.for_spell` |

Sprite ausente = placeholder colorido antigo (o jogo não quebra). Para
adicionar arte nova basta salvar um PNG 32x32 com o nome do id e rodar o
import (ou abrir o editor). Sprites de criatura do DCSS olham para a
esquerda; o `CharacterVisual` espelha quando o mob anda para a direita.

## LPC — personagens animados (paper doll)

| Fonte | Autores | Licenças | URL |
|---|---|---|---|
| Universal LPC Spritesheet Character Generator (camadas em `spritesheets/`, créditos por arquivo em `sheet_definitions/*.json` e `CREDITS.csv`) | Vários artistas LPC — lista **por arquivo** em `lpc/CREDITS_LPC.md` (todos: AntumDeluge, Benjamin K. Smith (BenCreating), bluecarrot16, Carlo Enrico Victoria (Nemisys), dalonedrau, Daniel Eddeland (daneeklu), DarkwallLKE, Dr. Jamgo, Durrani, Eliza Wyatt (ElizaWy), Evert, gr3yh47, JaidynReiman, Joe White, Johannes Sjölund (wulax), laetissima, Lanea Zimmerman (Sharm), Luke Mehl, Manuel Riecke (MrBeast), Matthew Krohn (makrohn), Michael Whitlock (bigbeargames), MuffinElZangano, Napsio (Vitruvian Studio), Nila122, Pierre Vigier (pvigier), Sander Frenken (castelonia), Stephen Challener (Redshrike), Thane Brimhall (pennomi), TheraHedwig, Tuomo Untinen (reemax), William.Thomsponj, Zi Ye) | CC-BY-SA 3.0, GPL 3.0, OGA-BY 3.0 (por camada; algumas também CC-BY 3.0/4.0 ou CC0) | https://github.com/LiberatedPixelCup/Universal-LPC-Spritesheet-Character-Generator |

- Arquivos: `lpc/parts/<parte>.png` (+ `_bg.png` = pedaço desenhado atrás do
  corpo) e o manifesto `lpc/parts.json`. São **derivados**: subcamadas
  combinadas em atlas e recoloridas por paleta (pele, tecido, cabelo, metal).
  Obras derivadas de CC-BY-SA seguem CC-BY-SA 3.0.
- `tools/build_lpc.py` aborta se uma camada não tiver crédito ou tiver
  licença fora da lista aprovada (NC/ND sempre recusadas).
- Regenerar: clone esparso do gerador (`git clone --depth 1 --filter=blob:none
  --sparse <url>`), `python tools/build_lpc.py <clone> --plan` lista os PNGs
  necessários (`git sparse-checkout set --no-cone --stdin`), depois
  `python tools/build_lpc.py <clone>`.
- Quais partes cada classe/item/NPC/mob usa: `data/appearance.json`.

## Efeitos visuais (rodada v4)

Texturas de partícula em `vfx/` (`soft`, `glow`, `ring`, `spark`, `star`,
`plus`, `shard`, `smoke`, `rock`): **geradas por código** em
`tools/build_vfx_textures.py` (Pillow, semente fixa) — liberadas como
**CC0** junto com o projeto. São brancas/cinza com alfa; a cor vem do
efeito (`data/vfx.json`). O meteoro e a chuva de flechas reaproveitam
`sprites/fx/fire_bolt.png` e `sprites/fx/arrow_shot.png` (DCSS, CC0, abaixo).
Regenerar: `python tools/build_vfx_textures.py` e depois o import do Godot.

## Ícones da rodada v3 (dungeons)

Gerados por `tools/build_item_icons_v3.py` a partir de
https://github.com/crawl/tiles (`releases/Nov-2015`, mesmos artistas/licença
CC0 do pack acima; nenhum dos arquivos usados está em
`TILES_UNDER_UNKNOWN_LICENSE.md`).

| Arquivo | Origem |
|---|---|
| `sprites/items/crypt_blade.png` | DCSS item/weapon/falchion2.png |
| `sprites/items/obsidian_greatsword.png` | DCSS item/weapon/greatsword3.png |
| `sprites/items/bone_staff.png` | DCSS item/weapon/staff_mummy.png (recolor osso) |
| `sprites/items/necro_staff.png` | DCSS item/weapon/artefact/spwpn_staff_of_dispater.png (recolor roxo) |
| `sprites/items/bone_bow.png` | DCSS item/weapon/ranged/shortbow3.png (recolor osso) |
| `sprites/items/hunter_longbow.png` | DCSS item/weapon/ranged/longbow3.png |
| `sprites/items/obsidian_plate.png` | DCSS item/armour/shadow_dragon_scale_mail.png |
| `sprites/items/shadow_robe.png` | DCSS item/armour/robe_art2.png (escurecido) |
| `sprites/items/ranger_mail.png` | DCSS item/armour/scale_mail2.png (recolor verde) |

## Ícones das magias de perks (rodada v3)

Gerados por `tools/build_spell_icons_v3.py` a partir do mesmo zip
"Dungeon Crawl Stone Soup Full" (CC0) usado por `tools/build_assets.py`.
Tiro Triplo usa o FX de projétil de `arrow_shot` (campo `fx` do spells.json);
as demais magias novas são área/buff e não têm sprite de projétil.

| Arquivo | Origem |
|---|---|
| `sprites/spells/ground_slam.png` | DCSS gui/spells/earth/shatter_new.png |
| `sprites/spells/battle_cry.png` | DCSS gui/spells/enchantment/berserker_rage_new.png |
| `sprites/spells/iron_skin.png` | DCSS gui/spells/earth/stoneskin_new.png (recolor aço) |
| `sprites/spells/frost_nova.png` | DCSS gui/spells/ice/ozocubus_refrigeration_new.png |
| `sprites/spells/meteor.png` | DCSS gui/spells/fire/fire_storm_new.png |
| `sprites/spells/arcane_shield.png` | DCSS gui/spells/ice/condensation_shield_new.png (recolor roxo) |
| `sprites/spells/triple_shot.png` | DCSS gui/spells/poison/poison_arrow_new.png (recolor dourado) |
| `sprites/spells/arrow_rain.png` | DCSS gui/spells/earth/sandblast_new.png (recolor dourado) |
| `sprites/spells/blessing.png` | DCSS gui/spells/summoning/mass_abjuration.png (recolor dourado) |

## Interface — tema medieval (rodada v4)

### Fontes (`assets/ui/fonts/`)

| Arquivo | Fonte | Autor(es) | Licença | URL |
|---|---|---|---|---|
| `Jersey10-Regular.ttf` | Jersey 10 (texto da UI: pixel, grade de 10 px — usada em 20 px) | Sarah Cadigan-Fried / The Soft Type Project Authors | **SIL OFL 1.1** (`Jersey10-OFL.txt`) | https://fonts.google.com/specimen/Jersey+10 (fonte: https://github.com/google/fonts/tree/main/ofl/jersey10) |
| `Jacquard24-Regular.ttf` | Jacquard 24 (títulos, gótica pixelada) | Sarah Cadigan-Fried / The Soft Type Project Authors | **SIL OFL 1.1** (`Jacquard24-OFL.txt`) | https://fonts.google.com/specimen/Jacquard+24 (fonte: https://github.com/google/fonts/tree/main/ofl/jacquard24) |

A OFL permite usar, embutir e redistribuir a fonte (inclusive em jogo
comercial), desde que o texto da licença vá junto (os `*-OFL.txt` ao lado
das fontes) e a fonte não seja vendida sozinha. Os arquivos não foram
modificados. Setas ▲/▼ da comparação de itens não existem na Jersey 10 —
o Godot desenha com a fonte do sistema (fallback).

### Texturas (`assets/ui/textures/`) — geradas por script, CC0

Todas desenhadas por `tools/build_ui_textures.py` (Pillow, determinístico):
pergaminho com moldura de madeira, madeira escura do HUD, área rebaixada,
botões de madeira (normal/hover/pressed/disabled), moldura dourada de foco,
tooltip, barra de rolagem, barras de progresso e a moldura do minimapa.
Liberadas como CC0 junto com o projeto.

### Temas (`assets/ui/*.tres`)

`medieval_theme.tres` (global, `project.godot` → `gui/theme/custom`) e
`medieval_hud_theme.tres` (aplicado no `HUD/Root`) são gerados por
`tools/build_ui_theme.gd`. Para regenerar:

1. `python tools/build_ui_textures.py`
2. `godot --headless --path . --import`
3. `godot --headless --path . --script res://tools/build_ui_theme.gd`

## Origem de cada arquivo (pack DCSS)

Caminhos relativos a `assets/`. "DCSS x" = arquivo `x` dentro do pack.

| Arquivo | Origem |
|---|---|
| `sprites/mobs/rat.png` | DCSS monster/animals/rat.png |
| `sprites/mobs/spider.png` | DCSS monster/animals/spider.png |
| `sprites/mobs/wolf.png` | DCSS monster/animals/wolf.png |
| `sprites/mobs/skeleton.png` | DCSS monster/undead/skeletons/skeleton_humanoid_small_new.png |
| `sprites/mobs/troll.png` | DCSS monster/troll.png |
| `sprites/mobs/bat.png` | DCSS monster/animals/bat.png |
| `sprites/mobs/goblin.png` | DCSS monster/goblin_new.png |
| `sprites/mobs/orc.png` | DCSS monster/orc_warrior_new.png |
| `sprites/mobs/necromancer.png` | DCSS monster/necromancer_new.png |
| `sprites/mobs/slime.png` | DCSS monster/amorphous/azure_jelly_new.png (recolor) |
| `sprites/mobs/goblin_archer.png` | DCSS paper doll: base/lorc_male_3, legs/pants_short_darkbrown, body/leather_armor, head/hood_green, hand_right/bow |
| `sprites/player/knight.png` | DCSS paper doll: base/human_male, boots/middle_gray, legs/leg_armor_0, body/plate, gloves/gauntlet_blue, head/helm_plume, hand_left/shield_knight_blue, hand_right/long_sword |
| `sprites/player/mage.png` | DCSS paper doll: base/human_male, boots/short_purple, body/robe_blue, beard/short_white, head/wizard_blue, hand_right/great_staff |
| `sprites/player/paladin.png` | DCSS paper doll: cloak/white, base/human_male, boots/middle_brown, legs/pants_brown, body/chainmail, hair/short_yellow, head/iron_1, hand_right/bow_2 |
| `sprites/npcs/merchant.png` | DCSS paper doll: base/human_male, boots/short_brown, legs/pants_brown, body/coat_red, beard/short_black, head/turban_brown |
| `sprites/npcs/villager.png` | DCSS paper doll: base/human_female, boots/short_brown_2, body/dress_green, hair/pigtails_brown |
| `sprites/npcs/blacksmith.png` | DCSS paper doll: base/human_male, boots/middle_brown_2, legs/pants_black, body/leather_heavy, hair/short_black, beard/long_black, hand_right/hammer_new |
| `sprites/npcs/healer.png` | DCSS paper doll: base/human_female, boots/short_brown, body/robe_white_red, hair/fem_red, head/healer |
| `sprites/npcs/guard.png` | DCSS paper doll: base/human_male, boots/middle_gray, legs/metal_gray, body/half_plate, head/iron_2, hand_left/shield_round_2, hand_right/halberd_new |
| `sprites/npcs/mage_trainer.png` | DCSS paper doll: cloak/magenta, base/human_male, body/robe_purple, beard/long_white, head/wizard_purple, hand_right/quarterstaff |
| `sprites/items/gold_coin.png` | DCSS item/gold/gold_pile_3.png |
| `sprites/items/bone.png` | DCSS item/food/bone.png |
| `sprites/items/wolf_pelt.png` | DCSS item/armor/torso/animal_skin_1_new.png |
| `sprites/items/small_health_potion.png` | DCSS item/potion/pink.png |
| `sprites/items/health_potion.png` | DCSS item/potion/ruby_new.png |
| `sprites/items/small_mana_potion.png` | DCSS item/potion/sky_blue.png |
| `sprites/items/mana_potion.png` | DCSS item/potion/brilliant_blue_new.png |
| `sprites/items/stamina_potion.png` | DCSS item/potion/emerald.png |
| `sprites/items/iron_sword.png` | DCSS item/weapon/long_sword_1_new.png |
| `sprites/items/battle_axe.png` | DCSS item/weapon/battle_axe_1.png |
| `sprites/items/oak_staff.png` | DCSS item/weapon/quarterstaff_new.png |
| `sprites/items/arcane_staff.png` | DCSS item/staff/staff_5.png |
| `sprites/items/short_bow.png` | DCSS item/weapon/ranged/bow_1.png |
| `sprites/items/elven_bow.png` | DCSS item/weapon/ranged/longbow.png |
| `sprites/items/leather_armor.png` | DCSS item/armor/torso/leather_armor_1.png |
| `sprites/items/chain_mail.png` | DCSS item/armor/torso/chain_mail_1.png |
| `sprites/items/plate_armor.png` | DCSS item/armor/torso/plate_mail_1.png |
| `sprites/items/mage_robe.png` | DCSS item/armor/torso/robe_2_new.png |
| `sprites/items/leather_cap.png` | DCSS item/armor/headgear/cap_1.png |
| `sprites/items/iron_helmet.png` | DCSS item/armor/headgear/helmet_1.png |
| `sprites/items/wizard_hat.png` | DCSS item/armor/headgear/wizard_hat_1.png |
| `sprites/items/wooden_shield.png` | DCSS item/armor/shields/buckler_1_new.png |
| `sprites/items/iron_shield.png` | DCSS item/armor/shields/shield_1.png |
| `sprites/items/lost_amulet.png` | DCSS item/amulet/face_1_gold.png |
| `sprites/items/rusty_sword.png` | DCSS item/weapon/long_sword_1_new.png (recolor ferrugem) |
| `sprites/items/troll_hide.png` | DCSS item/armor/torso/animal_skin_2_new.png (recolor) |
| `sprites/items/dark_essence.png` | DCSS item/misc/misc_orb.png (recolor) |
| `sprites/items/rat_tail.png` | procedural (tools/build_assets.py) |
| `sprites/items/spider_silk.png` | procedural (tools/build_assets.py) |
| `sprites/items/bat_wing.png` | procedural (tools/build_assets.py) |
| `sprites/items/slime_gel.png` | procedural (tools/build_assets.py) |
| `sprites/items/goblin_ear.png` | procedural (tools/build_assets.py) |
| `sprites/items/orc_tusk.png` | procedural (tools/build_assets.py) |
| `sprites/items/healing_herb.png` | procedural (tools/build_assets.py) |
| `sprites/items/sealed_letter.png` | procedural (tools/build_assets.py) |
| `sprites/fx/magic_bolt.png` | DCSS effect/magic_bolt_1.png |
| `sprites/fx/arrow_shot.png` | DCSS effect/arrow_2.png |
| `sprites/fx/fire_bolt.png` | DCSS effect/magic_bolt_4.png |
| `sprites/fx/ice_lance.png` | DCSS effect/icicle_0.png (rotacionado) |
| `sprites/fx/holy_arrow.png` | DCSS effect/arrow_2.png (recolor + brilho) |
| `sprites/fx/enemy_arrow.png` | DCSS effect/stone_arrow_2.png |
| `sprites/fx/dark_bolt.png` | DCSS effect/magic_bolt_8.png (recolor) |
| `sprites/spells/magic_bolt.png` | DCSS gui/spells/conjuration/magic_dart.png |
| `sprites/spells/arrow_shot.png` | DCSS gui/spells/earth/stone_arrow_new.png |
| `sprites/spells/heal_self.png` | DCSS gui/spells/poison/cure_poison_new.png |
| `sprites/spells/fire_bolt.png` | DCSS gui/spells/fire/bolt_of_fire_new.png |
| `sprites/spells/ice_lance.png` | DCSS gui/spells/ice/throw_icicle_new.png |
| `sprites/spells/whirlwind.png` | DCSS gui/spells/air/tornado.png |
| `sprites/spells/great_heal.png` | DCSS gui/spells/necromancy/regeneration_new.png |
| `sprites/spells/holy_arrow.png` | DCSS gui/spells/earth/stone_arrow_new.png (recolor) |
| `tiles/world_tiles.png` | Atlas 8 colunas x 6 linhas de 32x32. DCSS dungeon/floor/grass/*, dungeon/floor/{rect_gray (clareado), limestone, grey_dirt, tomb}, dungeon/water/{shallow_water, deep_water, deep_water_2}, dungeon/wall/{stone_brick, brick_brown, stone_gray, brick_gray, stone_dark, catacombs}, dungeon/doors/*, dungeon/trees/tree_*_yellow (recolor verde), dungeon/trees/mangrove_1, monster/fungi_plants/bush_2/3, dungeon/{sparkling_fountain, large_box, chest}, dungeon/statues/{statue_ancient_hero, granite_stump_new}, dungeon/wall/torches/torch_0; `wood_0`/`wood_1` procedurais |
| `tiles/world_tileset.tres` | Gerado por tools/build_town_tiles.gd a partir do atlas |
