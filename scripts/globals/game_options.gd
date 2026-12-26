extends Node
## Preferências compartilhadas entre os espaços. As vantagens de teste
## ficam fora deste arquivo para o godmode sempre iniciar desligado.

signal changed
const XP_RATES := [0.25, 0.5, 0.75, 1.0, 1.5, 2.0, 3.0, 5.0, 10.0]
const DEFAULT_XP := 0.5
const DEFAULT_VOLUMES := {"master": 80, "effects": 85, "interface": 65, "ambience": 60}
var volumes := DEFAULT_VOLUMES.duplicate()
var xp_multiplier := DEFAULT_XP
var show_crosshair := true
var path := "user://options.cfg"

func _ready() -> void:
	if not SaveSystem.is_default_path():
		path = SaveSystem.save_path.get_basename() + "_options.cfg"
	load_preferences()

func load_preferences() -> void:
	var config := ConfigFile.new()
	if FileAccess.file_exists(path) and config.load(path) != OK:
		config.clear()
	var rate = config.get_value("game", "xp_multiplier", DEFAULT_XP)
	xp_multiplier = float(rate) if rate in XP_RATES else DEFAULT_XP
	show_crosshair = config.get_value("game", "show_crosshair", true) != false
	for key in DEFAULT_VOLUMES:
		var value = config.get_value("audio", key, DEFAULT_VOLUMES[key])
		volumes[key] = clampi(value, 0, 100) if value is int else DEFAULT_VOLUMES[key]
	changed.emit()

func save_preferences() -> bool:
	changed.emit()
	var config := ConfigFile.new()
	config.set_value("game", "xp_multiplier", xp_multiplier)
	config.set_value("game", "show_crosshair", show_crosshair)
	for key in volumes:
		config.set_value("audio", key, volumes[key])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path).get_base_dir())
	return config.save(path) == OK

func rate_label() -> String:
	return String.num(xp_multiplier, 2).replace(".", ",") + "×"
