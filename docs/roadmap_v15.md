# Roadmap v15 — mundo, progressão, talentos, áudio e equipamentos

**Resumo de continuidade em 26/12/2026.** Esta rodada reúne as mudanças
posteriores à [v14](roadmap_v14.md), da revisão do mapa até a arte de
costas dos equipamentos. A referência inicial é `bc8fa11`, último ajuste
de lojas da v14. O número do roadmap é independente da versão do save.

Para retomar, abra o projeto em **Godot 4.6**. Os dados estão em `data/`,
o [catálogo](catalogo.html) permite consultar os itens e habilidades e a
[arquitetura](architecture.md) detalha o funcionamento dos sistemas.
As seções antigas do README, do devlog e dos roadmaps descrevem a época
em que foram escritas. Para as regras alteradas nesta rodada, use este resumo.

## Pedido do usuário

1. Dar profundidade ao mapa e corrigir a montagem das casas, portas e muros.
2. Permitir nova partida, salvamento e carregamento pelo menu. Separar
   recursos de teste da progressão normal e melhorar a navegação por controle.
3. Recompensar a exploração com NPCs, missões, lojas regionais e tesouros.
4. Criar efeitos sonoros de combate, interface, criaturas e ambientes.
   Manter o jogo sem música por enquanto.
5. Ampliar as possibilidades de builds com habilidades, transformações,
   passivas de recarga, equipamentos regionais e dois anéis.
6. Fazer os itens equipados corresponderem aos ícones, acompanharem a mão
   e terem vistas próprias de perfil e de costas.

## Estado ao fim da rodada

| Sistema | Estado conferido nos dados e scripts |
| --- | --- |
| Mundo | 600 × 450 células de 32 px, 120 casas acessíveis e 13 dungeons |
| NPCs e missões | 100 NPCs no mapa principal, 37 missões no total, 30 delas novas |
| Comércio e exploração | 16 lojas, 25 baús de exploração e 13 de dungeon |
| Inventário | 20 a 60 espaços, 2 atalhos de consumíveis e 2 espaços de anel |
| Itens | 488 registros, incluindo 16 anéis e 15 lendários |
| Talentos | 16 árvores livres, 491 nós, sendo 109 ativos e 382 passivos |
| Catálogo | 488 itens e 509 habilidades, somando 127 magias e técnicas a 382 passivas |
| Persistência | Save v5, 3 espaços de partida e preferências compartilhadas |

O catálogo inclui ataques básicos e magias concedidas por equipamento.
Por isso, o total de habilidades é maior que o número de nós das árvores.

## Fases concluídas

### A. Mapa, cidades e profundidade

- O mundo continua 2D, com movimento por células. A projeção oblíqua,
  o acabamento do chão e o desenho por fileiras dão a sensação de volume.
- As casas têm interiores visíveis, paredes conectadas, entradas transitáveis
  e oito plantas com acabamentos de floresta, deserto, neve e planície.
  Há 17 casas com anexo. Os portões das cidades deram lugar a trechos de
  estrada entre as muralhas.
- A posição dos personagens em relação a paredes, árvores, barracas e
  objetos grandes determina o que aparece à frente. A porta tem um recorte
  próprio para cobrir o personagem durante a passagem. Conferir também os
  NPCs e a ordem de desenho depois de trocar de mapa.
- A origem dos dados é `data/world_layout.json`. Os geradores são
  `tools/build_overworld.gd`, `tools/build_town_tiles.gd` e
  `tools/build_houses.py`. O desenho em jogo passa por
  `scripts/world/overworld_relief.gd`, `scripts/world/world_manager.gd`
  e `scenes/main.gd`. Ao mover uma porta, revisar arte, colisão e caminho
  da praça até o interior nos dois sentidos.

### B. Início, saves, opções e controle

- A tela inicial oferece **Novo jogo** e **Carregar**. O menu em jogo
  permite salvar, carregar e voltar ao início. Há confirmação de
  sobrescrita e tratamento de arquivo inválido. F5 e F9 continuam disponíveis.
- Uma partida normal começa com os 10 pontos distribuídos na criação,
  sem ouro ou pontos extras de teste. O personagem continua sem classe fixa.
  O arquétipo orienta a criação e as árvores podem ser combinadas livremente.
- O ganho de XP de combate e missões começa em **0,5×**. O menu oferece
  taxas de 0,25× a 10×. A fração de XP é salva. Cada nível concede 1 ponto
  de skill e 2 de talento.
- Em **Opções**, o jogador pode ocultar a mira, mudar volumes e ativar
  godmode. O godmode inicia desligado. **Recursos de teste** permite
  conceder ouro, pontos de skill, talentos e níveis separadamente.
  Também há um botão para adicionar lendários para testes.
  Mira, volumes e taxa de XP ficam em `user://options.cfg`.
- O analógico direito rola descrições longas nos painéis de itens.
  Em Talentos, **B** dentro da árvore volta à lista de arquétipos.
  Outro **B** permite sair do menu.
- Arquivos principais em `scenes/ui/start_menu.tscn`, `scenes/ui/save_menu.gd`,
  `scenes/ui/item_details.gd`, `scenes/ui/perk_tree.gd`,
  `scripts/globals/save_system.gd` e `scripts/globals/game_options.gd`.

### C. Inventário, lojas e loot

- A mochila pode ser ampliada pelo inventário em quatro compras de 10
  espaços, por 500, 1.500, 3.500 e 7.500 de ouro. A capacidade e o conteúdo
  dos espaços extras sobrevivem ao carregamento.
- **A regra de lojas mudou desde a v14.** As quatro lojas iniciais vendem
  equipamentos comuns. As demais também podem vender incomuns e raros.
  Consulte `ShopDB.sells` e `data/shops.json` juntos.
- Os baús do mapa têm recompensas por região, incluindo épicos. Abrem uma
  vez por save e permanecem fechados se a mochila não comportar o conteúdo.
  A regra de espaço dos baús de exploração é diferente da dos de dungeon.
- Os **15 lendários** são agrupados por bioma. O sorteio por inimigo exige
  rank `boss`. No mapa, o baú precisa ter `legendary: true` e estar fora
  de área segura, numa região cujo nível mínimo seja pelo menos **55**.
  O limite se refere à região. Os três baús marcados são `ow_valgelo`,
  `ow_meteoro` e `ow_nucleo`. O `LegendaryRegistry` exclui os já obtidos.
- Para mexer nessas regras, conferir `scripts/inventory/inventory.gd`,
  `scripts/globals/world_regions.gd`, `scripts/globals/legendary_registry.gd`,
  `scripts/world/chest.gd`, `scripts/world/world_manager.gd`,
  `data/chests.json` e `data/loot_tiers.json`.

### D. NPCs e missões

- Foram adicionados 15 NPCs nos assentamentos e 12 pelo mapa. Alguns
  oferecem somente diálogo. As 30 missões novas incluem caçadas, coletas
  e confrontos com 11 chefes. O conjunto completo tem 23 missões de
  abate, 13 de coleta e 1 de conversa.
- O diário permite destacar uma missão. O marcador acompanha o objetivo,
  a entrada da dungeon ou o NPC de entrega. O destaque e o progresso são
  salvos. Vender itens de coleta antes da entrega atualiza o progresso.
- Após concluir **Remédio de ervas** (`herbal_remedy`), a Erva Curativa
  (`healing_herb`) deixa de aparecer. A limpeza cobre inventário, corpos,
  coletas no chão e saves anteriores. Nas coletas comuns, preservar o
  excedente após a entrega.
- Editar `data/quests.json`, `data/dialogues.json` e `data/world_layout.json`
  em conjunto. Conferir `QuestDB`, `QuestLog` e `scenes/ui/quest_target.gd`.

### E. Áudio e animações

- `GameAudio` controla efeitos, interface e ambiente, com volume geral e
  ajustes por canal. Há sons de menus, golpes, magias e ambientes por bioma
  e dungeon. `scripts/enemies/enemy_voice.gd` separa famílias de inimigos
  e limita a repetição dos sons de alerta, ataque e morte.
- `scripts/audio/player_footsteps.gd` consulta o terreno na posição visível.
  Na forma humana, os contatos são nos quadros 1 e 5. As transformações
  usam perfis próprios. O corvo usa batidas de asa e não recebe a camada
  de passos do terreno. Também foi corrigida a falha de pixel no bico.
- Os geradores são `tools/build_audio.py`, `tools/build_footsteps.py` e
  `tools/build_enemy_sounds.py`. A preferência atual é manter apenas efeitos
  e ambientação, sem trilha musical.
- O perfil oeste tem arte própria. Se recompilar a base do personagem,
  reaplicar `tools/build_west_profile.gd`. `scripts/visual/held_pose.gd` acompanha
  o pulso, coloca a mão sobre a empunhadura e ordena as camadas laterais.
  O arco fica horizontal com a corda para cima em repouso. A origem visual
  da flecha acompanha o arco sem deslocar a linha de colisão. A curvatura
  das cimitarras foi corrigida nas costas e nos dois perfis.

### F. Árvores, especializações e transformações

- A base da v14 continua com portões por pontos gastos e ativas com ranks.
  A expansão acrescentou **41 ativas e 98 passivas**. Há caminhos opcionais
  por técnica, golpes, magias e invocações como Sentinela, Arconte e Árvore
  Vital. As passivas próximas à ativa permitem especializar a build.
- A redução local afeta a habilidade indicada. Por exemplo, os três ranks
  de Cadência de Estilhaços reduzem a recarga de `prism_shards` em 45%.
  Um anel com redução de 7% multiplica o tempo restante por 0,93.
- O druida ganhou Aranha, Javali, Chacal, Slime Glacial, Escorpião, Ent,
  Cão Infernal, Espectro Gélido, Raiz Ancestral e **Wyrm**. A forma de Wyrm
  fica na linha 19, exige nível 22 e usa o modelo `wyrm_branco`.
- Os dados estão em `data/perks/physical.json`, `data/perks/arcane.json`,
  `data/spells/specializations.json` e `data/spells/druid_forms.json`.
  `tools/build_perks_v14.py` ainda é o gerador principal e chama
  `tools/build_specializations.py`. Conferir também `PerkSystem`,
  `SpellCaster` e `tools/ability_tree_rules.gd`.

### G. Itens, anéis, modelos e catálogo

- O banco passou de 359 para 488 itens. As novas variações regionais
  mudam atributos, efeitos e aparência. Os geradores incluem
  `tools/build_regional_gear.py` e `tools/build_ring_icons.py`.
- Os espaços `ring` e `ring2` aceitam dois anéis e são compatíveis com
  saves anteriores. No controle, **R3** permite substituir o segundo.
  Os anéis aparecem no inventário e ficam ocultos no personagem.
  Dois concedem magias enquanto equipados, `ring_oasis` dá `renew` e
  `ring_ice` dá `frost_nova`. Ao desequipar, preservar a magia se outra
  fonte ainda a conceder.
- Foram refeitos modelos simples, como totens, e criados desenhos para
  formatos distintos de ícones, incluindo o Elmo do Centurião Rubro.
  Variantes de cor podem usar a mesma silhueta. Há 420 itens com camadas
  visuais em `data/appearance.json` e 129 silhuetas frontais.
- A última revisão desenhou costas para **211 peças**. São 33 itens de
  cabeça, 36 de corpo, 29 escudos, 23 ombreiras, 21 cintos, 23 calças,
  23 botas e 23 luvas. Elmos têm nuca e crista, roupas têm costuras,
  placas e dobras e escudos mostram madeira, rebites e alças internas.
  Frente, perfis e quadros de dano foram preservados nessa revisão.
- O [catálogo](catalogo.html) contém os novos itens, técnicas, formas e
  passivas. Regenerar com `python tools/build_catalog.py` ao mudar conteúdo.
  Editar `tools/catalog_template.html` para mudar a apresentação.

## Contratos para a próxima sessão

1. **Arte.** Priorizar pixel art própria e os geradores locais. Se o PixelLab
   for necessário, conferir o saldo e manter pelo menos **100 créditos**.
   A revisão das costas não consumiu créditos.
2. **Equipamento.** Depois de gerar variantes, executar
   `python tools/build_equipped_models.py`. Ele chama `build_unique_models.py`
   e a etapa final `build_rear_gear.py`. Reaplicar a etapa final se algum
   gerador anterior reescrever os modelos. Os detalhes de encaixe ficam em
   [Arquitetura](architecture.md#personagens-pixellab-v5).
3. **Atlas.** Os quadros de 64 px seguem norte, oeste, sul e leste.
   A face interna do escudo fica em `assets/chars/plb_<id>_back.png`.
   A última linha é `hurt`, inclusive nos atlas menores que omitem `shoot`.
   Preservar os encaixes de cabeça, cintura e mão nas ações.
4. **Saves.** Testar com `APPDATA` temporário e `-- --save-path=<pasta>/`.
   Usar pasta nova por teste. Não tocar nos saves reais. A numeração do
   save continua em 5.
5. **Linux e Steam Deck.** O preset local `Linux` em `export_presets.cfg`
   usa x86_64 e PCK embutido. O destino configurado é
   `TibiaLikeRPG_v4.x86_64`. Reexportar para incluir mudanças posteriores.
   O preset e os executáveis locais não confirmam teste em um Deck físico.

## Checagens e retomada

Na última revisão de arte, a comparação com os arquivos anteriores
confirmou que só mudaram as vistas norte. Foram verificados 6.699 quadros
de costas, sem cópias diretas ou espelhadas da frente. Duas gerações
consecutivas produziram os mesmos PNGs. O Godot passou nas 5.146
verificações de `check_equipped_designs.gd` e também em `check_player_motion`,
`check_weapons_art_v11`, `check_v12_art` e `check_v14_dualwield`.
Na preparação deste resumo, o catálogo regenerado em pasta temporária
foi idêntico ao HTML do projeto.

### Como conferir alterações

Na raiz do projeto, estes comandos verificam os dados sem regenerar os
arquivos de conteúdo.

```powershell
python -B tools/build_perks_v14.py --check
python -B tools/build_unique_models.py --check
```

Para ver os conjuntos no Godot, executar com janela e com o executável
do Godot 4.6 disponível como `godot`. O exemplo cria uma pasta exclusiva
e restaura a variável de ambiente ao terminar.

```powershell
$original = $env:APPDATA
$temp = New-Item -ItemType Directory -Path (Join-Path $env:TEMP ([guid]::NewGuid().ToString()))
try {
    $env:APPDATA = $temp.FullName
    godot --path . --script res://tools/check_equipped_designs.gd -- "--save-path=$($temp.FullName)/" "--shots=$($temp.FullName)/"
    Write-Output (Join-Path $temp.FullName 'equipamentos.png')
} finally {
    $env:APPDATA = $original
}
```

Escolher os testes conforme a área alterada. A tabela indica cobertura
disponível em `tools/`. Cada nome corresponde a um arquivo `.gd`.

| Área | Testes |
| --- | --- |
| Casas, acessos e mapa | `check_houses`, `check_town_models`, `check_overworld_v7` |
| Menus e progressão | `check_save_menu`, `check_options`, `check_progression` |
| Missões e regiões | `check_quests`, `check_regions_v7` |
| Áudio | `check_audio`, `check_footsteps`, `check_enemy_sounds` |
| Talentos e builds | `check_v14_trees`, `check_v14_talents_ui`, `check_specializations`, `check_druid_forms`, `check_rings` |
| Modelos e movimento | `check_equipped_designs`, `check_player_motion`, `check_v14_dualwield` |

### Pontos para validação manual

- Ao revisar a arte, equipar conjuntos mistos e conferir portas, árvores,
  escudos e capas durante caminhada, ataque, conjuração e disparo.
- Ao avaliar o balanceamento, começar com XP em 0,5× e sem recursos de
  teste. Conferir o ritmo de progressão, as compras de mochila e a frequência
  de troca dos equipamentos ao mudar de bioma.
- Em uma próxima exportação para Steam Deck, conferir no aparelho a leitura
  dos painéis, o foco do controle, a rolagem de descrições e os três saves.
