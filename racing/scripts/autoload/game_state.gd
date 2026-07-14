extends Node
## Singleton (autoload) cu stare globala intre scene.
## In Godot, un "autoload" e un nod care traieste pe toata durata jocului,
## deasupra oricarei scene — echivalentul unui store global din web dev.

const RACE_SCENE: String = "res://scenes/race/Race.tscn"
const MENU_SCENE: String = "res://scenes/main_menu/MainMenu.tscn"

# Config cursa (setat din meniu, citit de Race).
var total_laps: int = 3
var ai_count: int = 5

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
