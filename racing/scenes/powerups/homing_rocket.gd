extends Area2D
## Racheta teleghidata: tinteste kartul aflat pe pozitia imediat mai buna
## decat a tragatorului. Cade doar in spatele plutonului (vezi .tres) —
## arma clasica de catch-up.

var speed: float = 980.0
var turn_rate: float = 3.2
var lifetime: float = 6.0
var shooter: Kart
var target: Kart

func activate(kart: Kart) -> void:
	shooter = kart
	global_position = kart.global_position + Vector2.from_angle(kart.rotation) * 55.0
	rotation = kart.rotation
	# Kartul imediat din fata = pozitia cea mai mare dintre cele mai mici.
	for node in kart.get_tree().get_nodes_in_group("karts"):
		var other := node as Kart
		if other == null or other == kart:
			continue
		if other.race_position < kart.race_position:
			if target == null or other.race_position > target.race_position:
				target = other
	AudioManager.play_sfx(&"rocket")

func _ready() -> void:
	collision_layer = 0
	collision_mask = 3
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 12.0
	shape.shape = circle
	add_child(shape)

	var body := Polygon2D.new()
	body.polygon = PackedVector2Array([
		Vector2(14, 0), Vector2(-10, -7), Vector2(-10, 7)])
	body.color = Color(0.75, 0.3, 0.95)
	add_child(body)

	var trail := CPUParticles2D.new()
	trail.amount = 16
	trail.lifetime = 0.35
	trail.direction = Vector2(-1, 0)
	trail.spread = 15.0
	trail.initial_velocity_min = 80.0
	trail.initial_velocity_max = 160.0
	trail.scale_amount_min = 1.5
	trail.scale_amount_max = 3.0
	trail.color = Color(0.85, 0.5, 1.0)
	add_child(trail)

	body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return
	if is_instance_valid(target):
		var desired := (target.global_position - global_position).angle()
		rotation = rotate_toward(rotation, desired, turn_rate * delta)
	global_position += Vector2.from_angle(rotation) * speed * delta

func _on_body_entered(body: Node2D) -> void:
	if body == shooter:
		return
	if body is Kart:
		(body as Kart).spin_out()
	queue_free()
