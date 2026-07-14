class_name AIController
extends KartController
## "Creier" AI: urmareste centrul pistei cu un punct de tintire in fata
## (lookahead) si o abatere laterala proprie, ca fiecare AI sa aiba alta
## linie. Foloseste ACELASI sistem de drift/boost ca jucatorul si NU
## primeste viteza in plus — rubber-banding-ul e doar pe items (CLAUDE.md).

const LOOKAHEAD_NEAR: float = 230.0
const LOOKAHEAD_FAR: float = 520.0

var track: Track
var line_offset: float = 0.0
var wobble_phase: float = 0.0
var item_delay: float = 1.5

var _index: int = 0
var _steer: float = 0.0
var _throttle: float = 1.0
var _drift: bool = false
var _use_item: bool = false
var _stuck_time: float = 0.0
var _reverse_time: float = 0.0

func configure(race_track: Track, rng: RandomNumberGenerator) -> void:
	track = race_track
	line_offset = rng.randf_range(-0.22, 0.22)
	wobble_phase = rng.randf_range(0.0, TAU)

func update(delta: float) -> void:
	if track == null or kart == null:
		return
	_use_item = false
	_index = track.closest_index(_index, kart.global_position)

	# Anti-blocaj: daca stam pe loc (infipti intr-un perete), dam cu spatele.
	if _reverse_time > 0.0:
		_reverse_time -= delta
		_throttle = -1.0
		_drift = false
		return
	var speed := kart.velocity.length()
	if speed < 35.0:
		_stuck_time += delta
		if _stuck_time > 1.2:
			_reverse_time = 0.9
			_stuck_time = 0.0
	else:
		_stuck_time = 0.0

	# Abaterea laterala variaza lent -> linii diferite intre AI si intre tururi.
	var lateral := line_offset + 0.1 * sin(wobble_phase + float(_index) * 0.02)
	var near_target := track.lookahead_point(_index, LOOKAHEAD_NEAR, lateral)
	var far_target := track.lookahead_point(_index, LOOKAHEAD_FAR, lateral)

	var angle_near := angle_difference(kart.rotation, (near_target - kart.global_position).angle())
	var angle_far := angle_difference(kart.rotation, (far_target - kart.global_position).angle())
	_steer = clampf(angle_near * 2.2, -1.0, 1.0)

	# Incetineste doar cand virajul din fata e strans si viteza e mare.
	_throttle = 1.0
	if absf(angle_far) > 1.0 and speed > kart.max_speed * 0.55:
		_throttle = 0.15

	# Drift pe viraje sustinute — elibereaza inainte de backfire (joaca "safe",
	# de obicei banca nivelul 2; jucatorii buni il bat cu nivelul 3).
	if not _drift:
		if absf(angle_far) > 0.5 and speed > kart.drift_min_speed * 1.05:
			_drift = true
	else:
		var turn_done := absf(angle_far) < 0.18
		var near_backfire := kart.drift_charge > kart.drift_level_times[1] + 0.4
		if turn_done or near_backfire or speed < kart.drift_min_speed * 0.7:
			_drift = false

	# Foloseste item-ul dupa o scurta "gandire", ca sa para natural.
	if kart.held_item != null:
		item_delay -= delta
		if item_delay <= 0.0:
			_use_item = true
			item_delay = randf_range(1.0, 3.0)
	else:
		item_delay = randf_range(0.8, 2.2)

func get_steer() -> float:
	return _steer

func get_throttle() -> float:
	return _throttle

func is_drift_pressed() -> bool:
	return _drift

func wants_item() -> bool:
	return _use_item
