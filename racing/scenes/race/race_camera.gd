class_name RaceCamera
extends Camera2D
## Camera jucatorului, cu doua moduri (toggle in Setari):
##
## - FIXA (implicit): top-down clasic, nordul ramane sus (Micro Machines).
##   Harta e usor de citit, dar virajele se simt "de la distanta".
## - ROTATIVA (stil chase / Ignition): camera se roteste cu kartul, botul
##   arata mereu in sus pe ecran, lumea se invarte in jurul tau. Visceral,
##   dar mai greu de citit si poate da rau de miscare unor jucatori — de
##   aia e optiune, nu implicit.
##
## In ambele moduri: look-ahead in directia vitezei (vezi drumul, nu doar
## masina) si screen shake pe modelul "trauma" (shake = trauma^2, se stinge
## singur — impacturile mici abia se simt, cele mari zguduie).
##
## Detaliu de geometrie: cu rotatia camerei = rotatia kartului + 90 de grade,
## directia de mers a kartului (+X in lume) apare "in sus" pe ecran.

const MAX_SHAKE_OFFSET: float = 26.0

var trauma: float = 0.0
var _look: Vector2 = Vector2.ZERO
var _rotating: bool = false

func _ready() -> void:
	position_smoothing_enabled = true
	position_smoothing_speed = 6.0
	rotation_smoothing_speed = 5.0
	zoom = Vector2(0.55, 0.55)
	_apply_mode()
	make_current()
	reset_smoothing()

func _process(delta: float) -> void:
	if GameState.camera_rotates != _rotating:
		_apply_mode() # setarea s-a schimbat din meniul de pauza, in mers
	var kart := get_parent() as Kart
	trauma = maxf(trauma - 1.8 * delta, 0.0)
	var shake := trauma * trauma
	var shake_vec := Vector2(
		randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * MAX_SHAKE_OFFSET * shake
	if kart == null:
		offset = shake_vec
		return
	if _rotating:
		# Look-ahead in spatiul LOCAL al kartului (+X = inainte): mutam
		# nodul camerei, nu offset-ul, ca sa nu depindem de cum interactio-
		# neaza offset-ul cu rotatia. Componenta laterala face drift-ul
		# vizibil: masina "aluneca" spre marginea ecranului.
		var local_vel := kart.velocity.rotated(-kart.rotation)
		_look = _look.lerp(local_vel * 0.28, 3.0 * delta)
		position = _look
		offset = shake_vec
	else:
		_look = _look.lerp(kart.velocity * 0.28, 3.0 * delta)
		position = Vector2.ZERO
		offset = _look + shake_vec

func add_trauma(amount: float) -> void:
	trauma = minf(trauma + amount, 1.0)

func _apply_mode() -> void:
	_rotating = GameState.camera_rotates
	ignore_rotation = not _rotating
	rotation = PI / 2.0 if _rotating else 0.0
	rotation_smoothing_enabled = _rotating
	_look = Vector2.ZERO
	position = Vector2.ZERO
	offset = Vector2.ZERO