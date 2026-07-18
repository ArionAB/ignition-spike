class_name TouchControls
extends Control
## Controale touch: jumatatea stanga/dreapta a ecranului vireaza (auto-
## accelerate, deci fara pedala), plus butoane mari pentru DRIFT si ITEM.
## Citim evenimentele touch brute pentru multitouch corect — butoanele
## standard din Godot merg doar cu un deget.
## Starea se scrie in GameState, de unde o citeste PlayerController.

const BUTTON_RADIUS: float = 78.0

var _touches: Dictionary = {} # index deget -> zona ("left"/"right"/"drift"/"item")

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _exit_tree() -> void:
	GameState.reset_touch()

func _unhandled_input(event: InputEvent) -> void:
	# _unhandled_input = primim doar ce n-a "consumat" UI-ul (butoanele
	# de meniu raman functionale deasupra noastra).
	if not visible:
		return # in pauza controalele sunt ascunse si inactive
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			var zone := _zone_at(touch.position)
			_touches[touch.index] = zone
			if zone == "item":
				GameState.touch_item_buffered = true
		else:
			_touches.erase(touch.index)
		_refresh()
		queue_redraw()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if _touches.get(drag.index, "") in ["left", "right"]:
			var zone := _zone_at(drag.position)
			if zone in ["left", "right"]:
				_touches[drag.index] = zone
				_refresh()

func _zone_at(pos: Vector2) -> String:
	if pos.distance_to(_drift_center()) < BUTTON_RADIUS + 14.0:
		return "drift"
	if pos.distance_to(_item_center()) < BUTTON_RADIUS + 6.0:
		return "item"
	return "left" if pos.x < size.x * 0.5 else "right"

func _refresh() -> void:
	var steer := 0.0
	var drift := false
	for zone in _touches.values():
		match zone:
			"left":
				steer -= 1.0
			"right":
				steer += 1.0
			"drift":
				drift = true
	GameState.touch_steer = clampf(steer, -1.0, 1.0)
	GameState.touch_drift = drift

func _drift_center() -> Vector2:
	return Vector2(size.x - 130.0, size.y - 130.0)

func _item_center() -> Vector2:
	return Vector2(130.0, size.y - 130.0)

func _draw() -> void:
	var font := ThemeDB.fallback_font
	var drift_active: bool = _touches.values().has("drift")
	draw_circle(_drift_center(), BUTTON_RADIUS,
		Color(1, 1, 1, 0.28 if drift_active else 0.14))
	draw_string(font, _drift_center() + Vector2(-34, 8), "DRIFT",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 0.8))
	draw_circle(_item_center(), BUTTON_RADIUS * 0.85, Color(1, 1, 1, 0.14))
	draw_string(font, _item_center() + Vector2(-26, 8), "ITEM",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 0.8))
