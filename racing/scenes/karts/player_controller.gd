class_name PlayerController
extends KartController
## Combina tastatura (pentru dezvoltare pe desktop) cu starea touch scrisa
## de TouchControls in GameState.

func get_steer() -> float:
	var steer := Input.get_axis("steer_left", "steer_right")
	if absf(GameState.touch_steer) > 0.0:
		steer = GameState.touch_steer
	return clampf(steer, -1.0, 1.0)

func get_throttle() -> float:
	# Auto-accelerate: kartul merge singur, jucatorul franeaza doar explicit.
	if Input.is_action_pressed("brake"):
		return -1.0
	return 1.0

func is_drift_pressed() -> bool:
	return Input.is_action_pressed("drift") or GameState.touch_drift

func wants_item() -> bool:
	var keyboard := Input.is_action_just_pressed("use_item")
	var touch := GameState.take_touch_item()
	return keyboard or touch
