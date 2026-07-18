extends Area2D
## Pata de ulei lasata in spatele kartului: cine calca pe ea se invarte.
## Item defensiv pentru cei din fata. Se armeaza cu intarziere ca sa nu te
## lovesti singur cu ea.

var shooter: Kart
var _armed: bool = false

func activate(kart: Kart) -> void:
	shooter = kart
	global_position = kart.global_position - Vector2.from_angle(kart.rotation) * 70.0
	get_tree().create_timer(0.4, false).timeout.connect(func() -> void: _armed = true)
	get_tree().create_timer(18.0, false).timeout.connect(queue_free)

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 26.0
	shape.shape = circle
	add_child(shape)

	# Pata: un poligon neregulat, intunecat si usor transparent.
	var blob := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 10:
		var r := 24.0 + 6.0 * sin(float(i) * 2.1)
		pts.append(Vector2.from_angle(TAU * float(i) / 10.0) * r)
	blob.polygon = pts
	blob.color = Color(0.08, 0.07, 0.12, 0.85)
	add_child(blob)

	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if not _armed or not body is Kart:
		return
	(body as Kart).spin_out()
	queue_free()
