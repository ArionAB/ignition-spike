extends Area2D
## Racheta simpla: zboara drept inainte si invarte primul kart lovit.
## Dispare la impact cu peretii sau dupa un timp.

var speed: float = 1150.0
var lifetime: float = 2.6
var shooter: Kart

func activate(kart: Kart) -> void:
	shooter = kart
	global_position = kart.global_position + Vector2.from_angle(kart.rotation) * 55.0
	rotation = kart.rotation
	AudioManager.play_sfx(&"rocket")

func _ready() -> void:
	collision_layer = 0
	collision_mask = 3 # pereti + karturi
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 12.0
	shape.shape = circle
	add_child(shape)

	var body := Polygon2D.new()
	body.polygon = PackedVector2Array([
		Vector2(14, 0), Vector2(-10, -7), Vector2(-10, 7)])
	body.color = Color(0.95, 0.3, 0.2)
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
	trail.color = Color(1.0, 0.7, 0.3)
	add_child(trail)

	body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return
	global_position += Vector2.from_angle(rotation) * speed * delta

func _on_body_entered(body: Node2D) -> void:
	if body == shooter:
		return
	if body is Kart:
		(body as Kart).spin_out()
	queue_free()
