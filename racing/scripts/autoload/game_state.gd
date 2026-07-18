extends Node
## Singleton (autoload) cu stare globala intre scene.
## In Godot, un "autoload" e un nod care traieste pe toata durata jocului,
## deasupra oricarei scene — echivalentul unui store global din web dev.

const RACE_SCENE: String = "res://scenes/race/Race.tscn"
const MENU_SCENE: String = "res://scenes/main_menu/MainMenu.tscn"
## user:// = folderul de date al jocului per utilizator (pe Android/iOS e
## sandbox-ul aplicatiei) — singurul loc unde putem scrie la runtime.
const SETTINGS_PATH: String = "user://settings.cfg"

# Config cursa (setat din meniu, citit de Race).
var total_laps: int = 3
var ai_count: int = 5

# Setari utilizator (persistate in SETTINGS_PATH).
var steer_sensitivity: float = 1.0 # scaleaza raspunsul la virare (0.6..1.4)
var sfx_volume: float = 1.0
var engine_volume: float = 1.0
var camera_rotates: bool = false # camera se roteste cu kartul (stil chase)

func _ready() -> void:
	load_settings()

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return # prima rulare: raman valorile implicite
	steer_sensitivity = float(cfg.get_value("input", "steer_sensitivity", 1.0))
	sfx_volume = float(cfg.get_value("audio", "sfx_volume", 1.0))
	engine_volume = float(cfg.get_value("audio", "engine_volume", 1.0))
	camera_rotates = bool(cfg.get_value("camera", "rotates", false))

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("input", "steer_sensitivity", steer_sensitivity)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "engine_volume", engine_volume)
	cfg.set_value("camera", "rotates", camera_rotates)
	cfg.save(SETTINGS_PATH)

# Starea controalelor touch — scrisa de TouchControls, citita de PlayerController.
# E aici (nu in HUD) ca sa nu legam kart-ul de UI prin referinte directe.
var touch_steer: float = 0.0
var touch_drift: bool = false
var touch_item_buffered: bool = false

# Rezultatele ultimei curse, pentru ecranul de final.
var last_results: Array[Dictionary] = []

func start_race() -> void:
	reset_touch()
	get_tree().change_scene_to_file(RACE_SCENE)

func go_to_menu() -> void:
	reset_touch()
	get_tree().change_scene_to_file(MENU_SCENE)

func reset_touch() -> void:
	touch_steer = 0.0
	touch_drift = false
	touch_item_buffered = false

## Consuma apasarea de item. E "buffered" (retinuta pana e citita) ca sa nu
## se piarda un tap scurt intre doua tick-uri de fizica.
func take_touch_item() -> bool:
	var pressed := touch_item_buffered
	touch_item_buffered = false
	return pressed
