class_name BoostPad
extends Area2D
## Placa de boost de pe asfalt: trecerea peste ea da un boost mic instant.
## Plasata pe drepte ca recompensa pentru linia buna.

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(110, 80)
	shape.shape = rect
	add_child(shape)

	# Sageata orientata pe directia de mers (rotatia o seteaza Track-ul).
	var arrow := Polygon2D.new()
	arrow.polygon = PackedVector2Array([
		Vector2(-45, -30), Vector2(5, -30), Vector2(45, 0),
		Vector2(5, 30), Vector2(-45, 30), Vector2(-5, 0)])
	arrow.color = Color(1.0, 0.6, 0.1, 0.75)
	add_child(arrow)

	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if body is Kart:
		(body as Kart).apply_boost(0.8, 1)
		AudioManager.play_sfx(&"boost_pad")
