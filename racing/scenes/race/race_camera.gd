class_name RaceCamera
extends Camera2D
## Camera jucatorului: smoothing de pozitie, look-ahead in directia vitezei
## (vezi drumul, nu doar masina) si screen shake pe modelul "trauma":
## evenimentele adauga trauma, shake-ul e trauma^2 si se stinge singur —
## impacturile mici abia se simt, cele mari zguduie serios.

const MAX_SHAKE_OFFSET: float = 26.0

var trauma: float = 0.0
var _look: Vector2 = Vector2.ZERO

func _ready() -> void:
	ignore_rotation = true # camera nu se roteste cu kartul (top-down clasic)
	position_smoothing_enabled = true
	position_smoothing_speed = 6.0
	zoom = Vector2(0.55, 0.55)
	make_current()
	reset_smoothing()

func _process(delta: float) -> void:
	var kart := get_parent() as Kart
	if kart != null:
		_look = _look.lerp(kart.velocity * 0.28, 3.0 * delta)
	trauma = maxf(trauma - 1.8 * delta, 0.0)
	var shake := trauma * trauma
	offset = _look + Vector2(
		randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * MAX_SHAKE_OFFSET * shake

func add_trauma(amount: float) -> void:
	trauma = minf(trauma + amount, 1.0)
