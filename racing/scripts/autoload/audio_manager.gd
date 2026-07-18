extends Node
## Singleton pentru sunete. Redarea trece printr-un pool de AudioStreamPlayer:
## un singur player si-ar taia sunetul curent cand incepe urmatorul, cu un
## pool pot suna simultan (pickup + boost + impact). Round-robin: daca toate
## canta, il "furam" pe cel mai vechi — la un party game nimeni nu observa.
##
## SFX-urile sunt placeholder-e sintetizate; regenereaza-le cu
## tools/generate_sfx.gd sau inlocuieste .wav-urile cu assets reale —
## codul de joc nu se schimba.

const SFX: Dictionary = {
	&"boost": preload("res://assets/audio/boost.wav"),
	&"boost_pad": preload("res://assets/audio/boost_pad.wav"),
	&"pickup": preload("res://assets/audio/pickup.wav"),
	&"drift_start": preload("res://assets/audio/drift_start.wav"),
	&"drift_level": preload("res://assets/audio/drift_level.wav"),
	&"backfire": preload("res://assets/audio/backfire.wav"),
	&"spin": preload("res://assets/audio/spin.wav"),
	&"wall_hit": preload("res://assets/audio/wall_hit.wav"),
	&"rocket": preload("res://assets/audio/rocket.wav"),
	&"shield": preload("res://assets/audio/shield.wav"),
	&"shield_block": preload("res://assets/audio/shield_block.wav"),
	&"lightning": preload("res://assets/audio/lightning.wav"),
	&"count_beep": preload("res://assets/audio/count_beep.wav"),
	&"go_beep": preload("res://assets/audio/go_beep.wav"),
}

## Bucla de motor — folosita de fiecare kart (AudioStreamPlayer2D propriu,
## cu pitch legat de viteza).
const ENGINE_LOOP: AudioStream = preload("res://assets/audio/engine_loop.wav")

const POOL_SIZE: int = 10

var _pool: Array[AudioStreamPlayer] = []
var _next: int = 0

func _ready() -> void:
	# Bus-uri separate pentru efecte si motor: un "bus" e un canal de mixaj
	# (ca in studiourile audio) — volumul lui controleaza tot ce canta pe el.
	_create_bus(&"SFX")
	_create_bus(&"Engine")
	apply_volumes()
	# WAV-ul de motor trebuie sa fie loop; setam programatic ca sa nu
	# depindem de optiunile de import.
	var engine_wav := ENGINE_LOOP as AudioStreamWAV
	if engine_wav != null:
		engine_wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		@warning_ignore("integer_division")
		engine_wav.loop_end = engine_wav.data.size() / 2 # frames (16-bit mono)
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.bus = &"SFX"
		add_child(player)
		_pool.append(player)

func _create_bus(bus_name: StringName) -> void:
	var idx := AudioServer.bus_count
	AudioServer.add_bus(idx)
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, &"Master")

## Aplica volumele din setari pe bus-uri. Chemata si de panoul de setari.
func apply_volumes() -> void:
	AudioServer.set_bus_volume_db(
		AudioServer.get_bus_index(&"SFX"), linear_to_db(GameState.sfx_volume))
	AudioServer.set_bus_volume_db(
		AudioServer.get_bus_index(&"Engine"), linear_to_db(GameState.engine_volume))

func play_sfx(sfx_name: StringName, pitch: float = 1.0) -> void:
	var stream: AudioStream = SFX.get(sfx_name)
	if stream == null:
		return
	# Preferam un player liber; altfel round-robin peste cel mai vechi.
	var player := _pool[_next]
	for i in POOL_SIZE:
		var candidate := _pool[(_next + i) % POOL_SIZE]
		if not candidate.playing:
			player = candidate
			break
	_next = (_pool.find(player) + 1) % POOL_SIZE
	player.stream = stream
	# Variatie mica de pitch: acelasi sunet repetat nu suna "de robot".
	player.pitch_scale = pitch * randf_range(0.96, 1.04)
	player.volume_db = -6.0
	player.play()
