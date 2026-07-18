class_name ItemBox
extends Area2D
## Cutie de items de pe traseu. Area2D = zona care detecteaza intrarea altor
## corpuri, fara sa le blocheze fizic. La atingere da kartului un power-up
## extras ponderat dupa pozitia lui in cursa, apoi "dispare" cateva secunde.

const RESPAWN_SECONDS: float = 3.0

var _active: bool = true
var _visual: Polygon2D

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2 # detecteaza doar karturi
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 30.0
	shape.shape = circle
	add_child(shape)

	_visual = Polygon2D.new()
	_visual.polygon = PackedVector2Array([
		Vector2(0, -26), Vector2(26, 0), Vector2(0, 26), Vector2(-26, 0)])
	_visual.color = Color(0.25, 0.85, 0.95, 0.9)
	add_child(_visual)
	var inner := Polygon2D.new()
	inner.polygon = PackedVector2Array([
		Vector2(0, -13), Vector2(13, 0), Vector2(0, 13), Vector2(-13, 0)])
	inner.color = Color(0.9, 0.98, 1.0, 0.9)
	_visual.add_child(inner)

	body_entered.connect(_on_body_entered)
	# Rotire continua = semnal vizual "sunt interactiv".
	var tw := create_tween().set_loops()
	tw.tween_property(_visual, "rotation", TAU, 2.0).from(0.0)

func _on_body_entered(body: Node2D) -> void:
	if not _active or not body is Kart:
		return
	var kart := body as Kart
	if kart.held_item != null:
		return
	var item: PowerupData = PowerupRegistry.roll(kart.position_frac)
	if item == null:
		return
	kart.give_item(item)
	AudioManager.play_sfx(&"pickup")
	_active = false
	_visual.visible = false
	get_tree().create_timer(RESPAWN_SECONDS, false).timeout.connect(func() -> void:
		_active = true
		_visual.visible = true)
