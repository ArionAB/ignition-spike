class_name Kart
extends CharacterBody2D
## Fizica arcade a kartului. Folosim CharacterBody2D cu fizica scrisa manual
## in _physics_process — spre deosebire de RigidBody2D (simulare "realista"
## greu de imblanzit), aici controlam direct viteza, deci feel-ul se tuneaza
## parametru cu parametru.
##
## Modelul: viteza se descompune in componenta "inainte" (impinsa de motor)
## si componenta laterala (derapajul). Grip-ul amortizeaza derapajul in
## fiecare frame; la drift il amortizam mult mai putin -> masina aluneca
## controlat, cu spatele in afara.
##
## Drift model CTR: cat timp tii drift-ul, se incarca un boost in 3 niveluri.
## Il "banchezi" cand dai drumul — cu cat mai tarziu, cu atat mai puternic.
## Prea tarziu = backfire: pierzi tot. Boost-urile se pot inlantui (chaining).

signal item_collected(kart: Kart, item: PowerupData)
signal item_used(kart: Kart, item: PowerupData)
signal spun_out(kart: Kart)
signal boost_started(kart: Kart, level: int)
signal wall_hit(kart: Kart, impact: float)

# --- Tuning: toti parametrii de feel sunt @export ca sa fie reglabili ---
# --- din editor in timp ce joci. Feel-ul se gaseste prin iterare.      ---
@export_group("Motor")
@export var max_speed: float = 700.0
@export var acceleration: float = 950.0
@export var brake_force: float = 1600.0
@export var reverse_speed: float = 260.0
## Rezistenta la inaintare, proportionala cu viteza (fara ea am accelera mereu).
@export var drag: float = 0.6

@export_group("Directie")
## Grade pe secunda la viteza plina.
@export var steer_speed_deg: float = 170.0
## Cat de repede se "transfera" viteza pe noua directie. Mare = raspuns ferm.
@export var grip: float = 9.0
## Grip-ul redus din timpul drift-ului. Mic = alunecare lunga.
@export var drift_grip: float = 2.2

@export_group("Drift & Boost (model CTR)")
@export var drift_min_speed: float = 280.0
@export var drift_steer_multiplier: float = 1.45
## Viraj "gratuit" in directia drift-ului, ca masina sa alunece si cu
## steering-ul liber o clipa.
@export var drift_bias: float = 0.55
## Secundele de drift la care se atinge fiecare nivel de boost.
@export var drift_level_times: Array[float] = [0.7, 1.5, 2.4]
## Peste acest timp de drift continuu: backfire — pierzi tot boost-ul.
@export var backfire_time: float = 3.3
@export var boost_durations: Array[float] = [0.55, 0.95, 1.5]
@export var boost_speed_bonus: float = 260.0
## Plafonul de boost acumulabil prin chaining (secunde).
@export var boost_max_bank: float = 3.0

@export_group("Vizual")
@export var kart_color: Color = Color(0.9, 0.2, 0.2)
@export var display_name: String = "Kart"

const DRIFT_COLORS: Array[Color] = [
	Color(0.6, 0.6, 0.6),   # nivel 0: fum gri
	Color(0.3, 0.7, 1.0),   # nivel 1: albastru
	Color(1.0, 0.6, 0.15),  # nivel 2: portocaliu
	Color(0.8, 0.3, 1.0),   # nivel 3: violet
]

# --- Stare de cursa (scrisa de Race) ---
var race_active: bool = false
var finished: bool = false
var race_position: int = 1
var position_frac: float = 0.0 # 0 = lider, 1 = ultimul (pentru rubber-banding)
var is_player: bool = false
var skid_parent: Node2D

# --- Stare interna ---
var controller: KartController
var held_item: PowerupData
var is_drifting: bool = false
var drift_dir: float = 0.0
var drift_charge: float = 0.0
var boost_time: float = 0.0
var boost_level: int = 0
var spin_time: float = 0.0
var slow_time: float = 0.0
var shield_time: float = 0.0

var _visual: Node2D
var _drift_particles: CPUParticles2D
var _boost_particles: CPUParticles2D
var _shield_ring: Node2D
var _skid_left: Line2D
var _skid_right: Line2D
var _prev_velocity: Vector2 = Vector2.ZERO
var _engine_audio: AudioStreamPlayer2D
var _last_drift_level: int = 0

func _ready() -> void:
	# FLOATING = fara gravitatie; modul potrivit pentru top-down.
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	_build_visual()
	_build_engine_audio()

func set_controller(new_controller: KartController) -> void:
	controller = new_controller
	add_child(new_controller)
	new_controller.setup(self)

func _physics_process(delta: float) -> void:
	_tick_timers(delta)

	if spin_time > 0.0:
		# In spin-out nu ai control: doar franezi pana se termina rotirea.
		velocity = velocity.move_toward(Vector2.ZERO, 500.0 * delta)
		move_and_slide()
		return

	# --- Citim comenzile de la "creier" (player sau AI) ---
	var steer := 0.0
	var throttle := 0.0
	var drift_pressed := false
	if controller != null and race_active and not finished:
		controller.update(delta)
		steer = clampf(controller.get_steer(), -1.0, 1.0)
		throttle = clampf(controller.get_throttle(), -1.0, 1.0)
		drift_pressed = controller.is_drift_pressed()
		if controller.wants_item():
			use_item()

	var forward := Vector2.from_angle(rotation)
	var fwd_speed := velocity.dot(forward)

	_update_drift(drift_pressed, steer, fwd_speed, delta)

	# --- Motor si frana, aplicate de-a lungul directiei kartului ---
	var accel := 0.0
	if throttle > 0.0 and fwd_speed < _current_max_speed():
		accel = acceleration * throttle
	elif throttle < 0.0:
		if fwd_speed > 40.0:
			accel = brake_force * throttle
		elif fwd_speed > -reverse_speed:
			accel = acceleration * 0.6 * throttle
	velocity += forward * accel * delta

	# Drag: incetinire proportionala cu viteza.
	velocity -= velocity * drag * delta

	# --- Directie: viraj amplu la viteza, aproape deloc pe loc ---
	var speed_frac := clampf(absf(fwd_speed) / (max_speed * 0.55), 0.0, 1.0)
	var effective_steer := steer
	if is_drifting:
		effective_steer = clampf(
			steer * drift_steer_multiplier + drift_dir * drift_bias, -1.6, 1.6)
	var reverse_sign := -1.0 if fwd_speed < -20.0 else 1.0
	rotation += effective_steer * deg_to_rad(steer_speed_deg) * speed_frac * reverse_sign * delta

	# --- Grip lateral: nucleul feel-ului arcade ---
	# Viteza ramane pe directia veche; grip-ul o "muta" treptat pe cea noua.
	forward = Vector2.from_angle(rotation)
	fwd_speed = velocity.dot(forward)
	var lateral := velocity - forward * fwd_speed
	var grip_now := drift_grip if is_drifting else grip
	# exp(-k*dt) = amortizare exponentiala independenta de framerate.
	lateral *= exp(-grip_now * delta)

	# Plafonul de viteza curent (taiat de lightning, ridicat de boost);
	# peste plafon (impuls de boost) viteza se stinge lin, nu brusc.
	var vmax := _current_max_speed()
	if fwd_speed > vmax:
		fwd_speed = move_toward(fwd_speed, vmax, 700.0 * delta)
	velocity = forward * fwd_speed + lateral

	_prev_velocity = velocity
	move_and_slide()
	_handle_collisions()
	_update_effects()

## Plafonul de viteza al momentului: taiat de lightning, ridicat de boost
## (proportional cu nivelul de boost bancat).
func _current_max_speed() -> float:
	var vmax := max_speed
	if slow_time > 0.0:
		vmax *= 0.55
	if boost_time > 0.0:
		vmax += boost_speed_bonus * (0.5 + 0.5 * float(boost_level) / 3.0)
	return vmax

# ------------------------------------------------------------------ drift

func _update_drift(drift_pressed: bool, steer: float, fwd_speed: float, delta: float) -> void:
	if not is_drifting:
		if drift_pressed and fwd_speed > drift_min_speed and absf(steer) > 0.25:
			is_drifting = true
			drift_dir = signf(steer)
			drift_charge = 0.0
			_punch_scale(Vector2(1.12, 0.85)) # "hop"-ul din CTR, pur vizual
			_start_skid()
			AudioManager.play_sfx(&"drift_start")
		return

	drift_charge += delta
	var too_slow := fwd_speed < drift_min_speed * 0.55
	if drift_charge >= backfire_time:
		_backfire()
	elif not drift_pressed or too_slow:
		_release_drift(not too_slow)

func drift_level() -> int:
	var level := 0
	for t in drift_level_times:
		if drift_charge >= t:
			level += 1
	return level

func _release_drift(give_boost: bool) -> void:
	is_drifting = false
	_end_skid()
	var level := drift_level()
	drift_charge = 0.0
	if give_boost and level > 0:
		apply_boost(boost_durations[level - 1], level)

func _backfire() -> void:
	## Ai tinut drift-ul prea mult: pierzi tot boost-ul si te "ineci" putin.
	is_drifting = false
	drift_charge = 0.0
	_end_skid()
	boost_time = 0.0
	boost_level = 0
	velocity *= 0.6
	_punch_scale(Vector2(0.85, 1.15))
	AudioManager.play_sfx(&"backfire")

## Chaining: boost-urile succesive se aduna (pana la boost_max_bank).
func apply_boost(duration: float, level: int) -> void:
	boost_time = minf(boost_time + duration, boost_max_bank)
	boost_level = maxi(boost_level, level)
	velocity += Vector2.from_angle(rotation) * 130.0 * float(level)
	_punch_scale(Vector2(1.25, 0.8))
	boost_started.emit(self, level)
	AudioManager.play_sfx(&"boost")

# ------------------------------------------------------------- efecte items

func spin_out() -> void:
	if shield_time > 0.0:
		_consume_shield()
		return
	if spin_time > 0.0:
		return
	spin_time = 1.0
	is_drifting = false
	drift_charge = 0.0
	_end_skid()
	velocity *= 0.3
	spun_out.emit(self)
	AudioManager.play_sfx(&"spin")
	var tw := create_tween()
	tw.tween_property(_visual, "rotation", TAU, 1.0).from(0.0)
	tw.tween_callback(func() -> void: _visual.rotation = 0.0)

func apply_slow(duration: float) -> void:
	if shield_time > 0.0:
		_consume_shield()
		return
	slow_time = maxf(slow_time, duration)
	_punch_scale(Vector2(0.75, 0.75))

func activate_shield(duration: float) -> void:
	shield_time = duration
	_shield_ring.visible = true
	AudioManager.play_sfx(&"shield")

func _consume_shield() -> void:
	shield_time = 0.0
	_shield_ring.visible = false
	AudioManager.play_sfx(&"shield_block")

# ------------------------------------------------------------------- items

func give_item(item: PowerupData) -> void:
	if held_item != null or item == null:
		return
	held_item = item
	item_collected.emit(self, item)

func use_item() -> void:
	if held_item == null:
		return
	var item := held_item
	held_item = null
	var inst := item.scene.instantiate()
	get_tree().current_scene.add_child(inst)
	if inst.has_method("activate"):
		inst.call("activate", self)
	item_used.emit(self, item)

# --------------------------------------------------------------- coliziuni

func _handle_collisions() -> void:
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var other := col.get_collider()
		var normal := col.get_normal()
		if other is Kart:
			# Bump usor intre karturi, cat sa se simta contactul.
			velocity += normal * 90.0
			(other as Kart).velocity -= normal * 90.0
		else:
			# Impact in perete: cu cat intram mai perpendicular, cu atat doare.
			var impact := maxf(0.0, -_prev_velocity.dot(normal))
			if impact > 260.0:
				velocity = _prev_velocity.bounce(normal) * 0.35
				_punch_scale(Vector2(0.8, 1.2))
				wall_hit.emit(self, impact)
				AudioManager.play_sfx(&"wall_hit")
				break

# ------------------------------------------------------------------ vizual

func _tick_timers(delta: float) -> void:
	spin_time = maxf(spin_time - delta, 0.0)
	slow_time = maxf(slow_time - delta, 0.0)
	shield_time = maxf(shield_time - delta, 0.0)
	if shield_time <= 0.0 and _shield_ring != null:
		_shield_ring.visible = false
	boost_time = maxf(boost_time - delta, 0.0)
	if boost_time <= 0.0:
		boost_level = 0

func _update_effects() -> void:
	if is_drifting:
		var level := drift_level()
		_drift_particles.color = DRIFT_COLORS[level]
		_drift_particles.emitting = true
		_append_skid_points()
		# Ding la fiecare nivel atins — feedback-ul audio e cel care face
		# posibil timing-ul CTR fara sa te uiti la bara din HUD.
		if level > _last_drift_level:
			AudioManager.play_sfx(&"drift_level", 1.0 + 0.2 * float(level - 1))
		_last_drift_level = level
	else:
		_drift_particles.emitting = false
		_last_drift_level = 0
	_boost_particles.emitting = boost_time > 0.0
	# Pitch de motor variabil: turatia "urca" cu viteza, plus un salt la boost.
	var speed_frac := clampf(velocity.length() / max_speed, 0.0, 1.2)
	_engine_audio.pitch_scale = lerpf(0.7, 1.9, speed_frac) \
		+ (0.25 if boost_time > 0.0 else 0.0)

## Squash & stretch: deformare scurta care "vinde" impactul (juice).
func _punch_scale(target: Vector2) -> void:
	if _visual == null:
		return
	_visual.scale = target
	var tw := create_tween()
	tw.tween_property(_visual, "scale", Vector2.ONE, 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _start_skid() -> void:
	if skid_parent == null:
		return
	_skid_left = _make_skid_line()
	_skid_right = _make_skid_line()

func _make_skid_line() -> Line2D:
	var line := Line2D.new()
	line.width = 5.0
	line.default_color = Color(0.05, 0.05, 0.05, 0.35)
	# Limita de "juice" pe mobil: stergem urmele cele mai vechi.
	while skid_parent.get_child_count() > 60:
		skid_parent.get_child(0).free()
	skid_parent.add_child(line)
	return line

func _append_skid_points() -> void:
	if _skid_left == null or _skid_left.get_point_count() > 250:
		return
	var back := -Vector2.from_angle(rotation) * 14.0
	var side := Vector2.from_angle(rotation + PI / 2.0) * 12.0
	_skid_left.add_point(global_position + back + side)
	_skid_right.add_point(global_position + back - side)

func _end_skid() -> void:
	for line in [_skid_left, _skid_right]:
		if line != null and is_instance_valid(line):
			var tw: Tween = line.create_tween()
			tw.tween_interval(3.0)
			tw.tween_property(line, "modulate:a", 0.0, 2.0)
			tw.tween_callback(line.queue_free)
	_skid_left = null
	_skid_right = null

func _build_visual() -> void:
	_visual = Node2D.new()
	add_child(_visual)
	# Roti (sub sasiu).
	for offset in [Vector2(-12, -12), Vector2(-12, 12), Vector2(10, -12), Vector2(10, 12)]:
		var wheel := Polygon2D.new()
		wheel.polygon = PackedVector2Array([
			Vector2(-5, -3), Vector2(5, -3), Vector2(5, 3), Vector2(-5, 3)])
		wheel.color = Color(0.12, 0.12, 0.12)
		wheel.position = offset
		_visual.add_child(wheel)
	# Sasiu cu "bot" in fata (rotatia 0 = spre +X, conventia Godot).
	var body := Polygon2D.new()
	body.polygon = PackedVector2Array([
		Vector2(-18, -10), Vector2(14, -10), Vector2(20, -4),
		Vector2(20, 4), Vector2(14, 10), Vector2(-18, 10)])
	body.color = kart_color
	_visual.add_child(body)
	var cockpit := Polygon2D.new()
	cockpit.polygon = PackedVector2Array([
		Vector2(-8, -5), Vector2(2, -5), Vector2(2, 5), Vector2(-8, 5)])
	cockpit.color = kart_color.darkened(0.45)
	_visual.add_child(cockpit)

	# Particule de drift (fum colorat dupa nivelul de boost incarcat).
	_drift_particles = CPUParticles2D.new()
	_drift_particles.position = Vector2(-20, 0)
	_drift_particles.emitting = false
	_drift_particles.amount = 18
	_drift_particles.lifetime = 0.45
	_drift_particles.direction = Vector2(-1, 0)
	_drift_particles.spread = 35.0
	_drift_particles.initial_velocity_min = 60.0
	_drift_particles.initial_velocity_max = 140.0
	_drift_particles.scale_amount_min = 2.0
	_drift_particles.scale_amount_max = 4.5
	add_child(_drift_particles)

	# Flacara de boost.
	_boost_particles = CPUParticles2D.new()
	_boost_particles.position = Vector2(-22, 0)
	_boost_particles.emitting = false
	_boost_particles.amount = 24
	_boost_particles.lifetime = 0.3
	_boost_particles.direction = Vector2(-1, 0)
	_boost_particles.spread = 12.0
	_boost_particles.initial_velocity_min = 220.0
	_boost_particles.initial_velocity_max = 380.0
	_boost_particles.scale_amount_min = 2.5
	_boost_particles.scale_amount_max = 5.0
	_boost_particles.color = Color(1.0, 0.55, 0.1)
	add_child(_boost_particles)

	# Inelul de scut (vizibil doar cand shield_time > 0).
	_shield_ring = Node2D.new()
	var ring := Line2D.new()
	ring.width = 4.0
	ring.default_color = Color(0.4, 0.9, 1.0, 0.8)
	ring.closed = true
	var pts := PackedVector2Array()
	for i in 24:
		pts.append(Vector2.from_angle(TAU * float(i) / 24.0) * 34.0)
	ring.points = pts
	_shield_ring.add_child(ring)
	_shield_ring.visible = false
	add_child(_shield_ring)

func _build_engine_audio() -> void:
	# AudioStreamPlayer2D = sunet pozitional: kartul propriu se aude mereu
	# (camera e pe el), adversarii doar cand sunt aproape.
	_engine_audio = AudioStreamPlayer2D.new()
	_engine_audio.stream = AudioManager.ENGINE_LOOP
	_engine_audio.bus = &"Engine"
	_engine_audio.volume_db = -16.0
	_engine_audio.max_distance = 1400.0
	add_child(_engine_audio)
	_engine_audio.play()
