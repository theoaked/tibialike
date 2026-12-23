extends CanvasLayer
## APOSENTADO na v8 (Agente H). Antes era a janela modal de level-up que
## pausava o jogo e listava os talentos. Agora o level-up é só uma mensagem
## ("Nível N") + o selo de pontos não gastos no HUD (`scenes/ui/hud.gd`,
## nó Root/TalentSeal); clicar no selo ou apertar P abre os talentos.
##
## O nó continua existindo só por compatibilidade: o `player.gd` ainda
## instancia `PerkLevelUpPanel` (UI_SCENES) e checagens antigas chamam
## `_pending = false` / `close()` para "fechar o modal" antes de jogar.
## Não faz nada, nunca abre e nunca pausa. Pode ser apagado quando a
## entrada em `player.gd` (UI_SCENES) e essas chamadas saírem.

var _pending: bool = false

func _ready() -> void:
	hide()

func is_open() -> bool:
	return false

func open() -> void:
	pass

func close() -> void:
	_pending = false
