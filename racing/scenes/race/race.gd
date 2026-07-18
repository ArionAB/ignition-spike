class_name Race
extends Node2D
## Orchestreaza o cursa: instantiaza pista si karturile, ruleaza countdown-ul
## (cu rocket start), urmareste progresul/tururile/pozitiile si arata
## rezultatele. Comunicarea cu restul jocului se face prin signals si prin
## metodele publice ale karturilor — fara referinte hard-coded intre scene.

const TRACK_SCENE: PackedScene = preload("res://scenes/tracks/Track01.tscn")
const KART_SCENE: PackedScene = preload("res://scenes/karts/Kart.tscn")
const HUD_SCENE: PackedScene = preload("res://scenes/ui/HUD.tscn")

const KART_COLORS: Array[Color] = [
	Color(0.9, 0.2, 0.2),   # jucatorul
	Color(0.25, 0.5, 0.95),
	Color(0.2, 0.8, 0.35),
	Color(0.95, 0.8, 0.2),
	Color(0.7, 0.35, 0.9),
	Color(0.95, 0.5, 0.75),
]
const KART_NAMES: Array[String] = ["Tu", "Robo", "Zippy", "Vex", "Luna", "Momo"]

enum State { COUNTDOWN, RUNNING, FINISHED }

var state: State = State.COUNTDOWN
var track: Track
var hud: RaceHUD
var player: Kart
var karts: Array[Kart] = []
var camera: RaceCamera

# Progres per kart (paralel cu `karts`): index pe curba, fractia din tur,
# progres total continuu (tururi + fractie), finished.
var _progress: Array[Dictionary] = []
var _finish_order: Array[Kart] = []
var _countdown_left: float = 3.6
var _last_beep: int = -1
var _drift_hold: Dictionary = {} # Kart -> secunde de drift tinut la start
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	add_to_group("race")
	_rng.randomize()
	track = TRACK_SCENE.instantiate() as Track
	add_child(track)
	hud = HUD_SCENE.instantiate() as RaceHUD
	_spawn_karts()
	add_child(hud)
	hud.restart_requested.connect(GameState.start_race)
	hud.menu_requested.connect(GameState.go_to_menu)
	hud.show_countdown("READY?")

func _spawn_karts() -> void:
	var count := GameState.ai_count + 1
	var spawns := track.spawn_transforms(count)
	for i in count:
		var kart := KART_SCENE.instantiate() as Kart
		kart.kart_color = KART_COLORS[i % KART_COLORS.size()]
		kart.display_name = KART_NAMES[i % KART_NAMES.size()]
		kart.skid_parent = track.skid_parent
		kart.add_to_group("karts")
		add_child(kart)
		kart.global_position = spawns[i].origin
		kart.rotation = spawns[i].get_rotation()
		if i == 0:
			_setup_player(kart)
		else:
			var ai := AIController.new()
			kart.set_controller(ai)
			ai.configure(track, _rng)
			# Variatie mica de performanta intre AI — corecta si vizibila,
			# NU viteza marita pe ascuns (jucatorii detecteaza si urasc asta).
			kart.max_speed *= _rng.randf_range(0.9, 0.99)
		kart.race_position = i + 1
		kart.position_frac = 0.0 if count == 1 else float(i) / float(count - 1)
		karts.append(kart)
		var idx := track.closest_index_global(kart.global_position)
		var frac := track.frac_at(idx)
		_progress.append({
			"index": idx,
			"frac": frac,
			# Grila e in spatele liniei => progresul continuu porneste usor
			# sub 0 si trece prin 0 exact la linia de start.
			"total": frac - 1.0 if frac > 0.5 else frac,
			"finished": false,
		})

func _setup_player(kart: Kart) -> void:
	player = kart
	kart.is_player = true
	kart.set_controller(PlayerController.new())
	camera = RaceCamera.new()
	kart.add_child(camera)
	# Juice: camera reactioneaza la evenimentele jucatorului.
	kart.wall_hit.connect(func(_k: Kart, impact: float) -> void:
		camera.add_trauma(clampf(impact / 1200.0, 0.15, 0.5)))
	kart.spun_out.connect(func(_k: Kart) -> void: camera.add_trauma(0.6))
	kart.boost_started.connect(func(_k: Kart, level: int) -> void:
		camera.add_trauma(0.1 * float(level)))

func _physics_process(delta: float) -> void:
	if state == State.COUNTDOWN:
		_tick_countdown(delta)
	else:
		_tick_race()

# -------------------------------------------------------------- countdown

func _tick_countdown(delta: float) -> void:
	_countdown_left -= delta
	# Masuram cat tine fiecare "creier" drift-ul apasat, pentru rocket start:
	# apasat in ultima secunda = boost; tinut de prea devreme = nimic.
	for kart in karts:
		if kart.controller != null and kart.controller.is_drift_pressed():
			_drift_hold[kart] = float(_drift_hold.get(kart, 0.0)) + delta
		else:
			_drift_hold[kart] = 0.0
	if _countdown_left > 3.0:
		return
	if _countdown_left > 0.0:
		var number := ceili(_countdown_left)
		hud.show_countdown(str(number))
		if number != _last_beep:
			_last_beep = number
			AudioManager.play_sfx(&"count_beep")
		return
	_go()

func _go() -> void:
	state = State.RUNNING
	hud.show_countdown("GO!")
	AudioManager.play_sfx(&"go_beep")
	# create_timer(x, false): timerul ingheata cand jocul e pe pauza.
	get_tree().create_timer(0.7, false).timeout.connect(
		func() -> void: hud.show_countdown(""))
	for kart in karts:
		kart.race_active = true
		var hold := float(_drift_hold.get(kart, 0.0))
		if kart == player:
			if hold > 0.05 and hold <= 1.05:
				kart.apply_boost(1.0, 2)
				hud.flash_message("ROCKET START!")
			elif hold > 1.05:
				hud.flash_message("Prea devreme...")
		elif _rng.randf() < 0.45:
			# AI-ul "nimereste" rocket start-ul cam la fel de des ca un om.
			kart.apply_boost(0.8, 1)

# ------------------------------------------------------------------ cursa

func _tick_race() -> void:
	var count := karts.size()
	for i in count:
		var kart := karts[i]
		var st := _progress[i]
		st.index = track.closest_index(int(st.index), kart.global_position)
		var frac := track.frac_at(int(st.index))
		# Progres continuu: delta de fractie, corectata la trecerea de start
		# (0.98 -> 0.02 inseamna +0.04, nu -0.96). Merge si cu mersul inapoi.
		var d := frac - float(st.frac)
		if d < -0.5:
			d += 1.0
		elif d > 0.5:
			d -= 1.0
		st.frac = frac
		if kart.race_active and not bool(st.finished):
			st.total = float(st.total) + d
			if float(st.total) >= float(GameState.total_laps):
				_finish_kart(kart, st)
	_update_positions()
	_update_hud()

func _finish_kart(kart: Kart, st: Dictionary) -> void:
	st.finished = true
	kart.finished = true
	_finish_order.append(kart)
	if kart == player:
		state = State.FINISHED
		hud.flash_message("FINISH!")
		get_tree().create_timer(1.5, false).timeout.connect(_show_results)

func _update_positions() -> void:
	var count := karts.size()
	var order := range(count)
	order.sort_custom(func(a: int, b: int) -> bool:
		# Cine a terminat isi pastreaza locul din ordinea de sosire;
		# restul se compara pe progresul continuu.
		var fa := _finish_order.find(karts[a])
		var fb := _finish_order.find(karts[b])
		if fa != -1 and fb != -1:
			return fa < fb
		if fa != fb:
			return fa != -1
		return float(_progress[a].total) > float(_progress[b].total))
	for rank in count:
		var kart := karts[order[rank]]
		kart.race_position = rank + 1
		kart.position_frac = 0.0 if count == 1 else float(rank) / float(count - 1)

func _update_hud() -> void:
	var lap := clampi(int(floor(float(_progress[0].total))) + 1, 1, GameState.total_laps)
	hud.set_lap(lap, GameState.total_laps)
	hud.set_race_position(player.race_position, karts.size())
	hud.set_item(player.held_item)
	var charge := player.drift_charge / player.backfire_time if player.is_drifting else 0.0
	hud.set_charge(charge, player.drift_level(), player.is_drifting)

func _show_results() -> void:
	var order := karts.duplicate()
	order.sort_custom(func(a: Kart, b: Kart) -> bool:
		return a.race_position < b.race_position)
	var entries: Array[Dictionary] = []
	for kart in order:
		entries.append({
			"name": kart.display_name,
			"color": kart.kart_color,
			"is_player": kart.is_player,
			"finished": kart.finished,
		})
	GameState.last_results = entries
	hud.show_results(entries)

## Folosit de racheta teleghidata: kartul aflat imediat in fata celui dat.
func get_kart_ahead_of(kart: Kart) -> Kart:
	var best: Kart = null
	for other in karts:
		if other == kart:
			continue
		if other.race_position < kart.race_position:
			if best == null or other.race_position > best.race_position:
				best = other
	return best
