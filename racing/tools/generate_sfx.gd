extends SceneTree
## Genereaza SFX-urile placeholder (sinteza retro-arcade) in res://assets/audio/.
## Ruleaza cu:
##   godot --headless --path . --script res://tools/generate_sfx.gd
## Suprascrie fisierele existente — modifica parametrii si re-ruleaza liber.
## Sunt WAV-uri mono 22050Hz/16-bit: mici, suficiente pentru sunete "chunky".

const RATE: int = 22050

var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.seed = 20260718 # seed fix -> aceleasi fisiere la fiecare rulare
	DirAccess.make_dir_recursive_absolute("res://assets/audio")
	_save("engine_loop", _engine_loop())
	_save("boost", _boost())
	_save("boost_pad", _boost_pad())
	_save("pickup", _pickup())
	_save("drift_start", _drift_start())
	_save("drift_level", _drift_level())
	_save("backfire", _backfire())
	_save("spin", _spin())
	_save("wall_hit", _wall_hit())
	_save("rocket", _rocket())
	_save("shield", _shield())
	_save("shield_block", _shield_block())
	_save("lightning", _lightning())
	_save("count_beep", _count_beep())
	_save("go_beep", _go_beep())
	print("SFX generate in res://assets/audio/")
	quit()

# ------------------------------------------------------------------ sunete

## Bucla de motor: saw 110Hz + octava, cu tremolo. Toate frecventele au un
## numar intreg de cicluri in 0.5s -> bucla se inchide fara "click".
func _engine_loop() -> PackedFloat32Array:
	var n := int(RATE * 0.5)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(RATE)
		var saw := 2.0 * fposmod(t * 110.0, 1.0) - 1.0
		var saw2 := 2.0 * fposmod(t * 220.0, 1.0) - 1.0
		var tremolo := 0.85 + 0.15 * sin(TAU * 8.0 * t)
		out[i] = (saw * 0.5 + saw2 * 0.22) * tremolo * 0.5
	return out

## Whoosh ascendent: sweep de frecventa + fasait de aer.
func _boost() -> PackedFloat32Array:
	return _sweep_whoosh(0.45, 180.0, 850.0, 0.3)

func _boost_pad() -> PackedFloat32Array:
	return _sweep_whoosh(0.18, 400.0, 1300.0, 0.15)

## Doua tonuri vesele, clasicul "blip" de colectare.
func _pickup() -> PackedFloat32Array:
	var out := _tone(0.08, 660.0, 12.0)
	out.append_array(_tone(0.1, 990.0, 10.0))
	return out

## Scrasnet scurt de cauciuc: zgomot filtrat cu atac rapid.
func _drift_start() -> PackedFloat32Array:
	var n := int(RATE * 0.12)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / float(n)
		lp = lp * 0.7 + (rng.randf() * 2.0 - 1.0) * 0.3 # lowpass simplu
		out[i] = lp * (1.0 - t) * 0.8
	return out

## Ding de nivel de drift — pitch-ul creste la redare cu nivelul.
func _drift_level() -> PackedFloat32Array:
	var n := int(RATE * 0.09)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(RATE)
		var square := signf(sin(TAU * 700.0 * t))
		out[i] = square * exp(-t * 18.0) * 0.35
	return out

## Backfire: bufnitura joasa + sputter de zgomot intrerupt.
func _backfire() -> PackedFloat32Array:
	var n := int(RATE * 0.32)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var freq := lerpf(95.0, 55.0, minf(t / 0.1, 1.0))
		phase += freq / float(RATE)
		var thump := sin(TAU * phase) * exp(-t * 14.0)
		var gate := 1.0 if sin(TAU * 28.0 * t) > 0.2 else 0.0
		var sputter := (rng.randf() * 2.0 - 1.0) * gate * exp(-t * 6.0) * 0.4
		out[i] = thump * 0.7 + sputter
	return out

## Uiuiu descendent cu vibrato — "ma invart".
func _spin() -> PackedFloat32Array:
	var n := int(RATE * 0.45)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var freq := lerpf(520.0, 140.0, t / 0.45) + 25.0 * sin(TAU * 11.0 * t)
		phase += freq / float(RATE)
		out[i] = sin(TAU * phase) * (1.0 - t / 0.45) * 0.45
	return out

## Bufnitura seaca de impact.
func _wall_hit() -> PackedFloat32Array:
	var n := int(RATE * 0.13)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var freq := lerpf(80.0, 45.0, minf(t / 0.13, 1.0))
		phase += freq / float(RATE)
		var thud := sin(TAU * phase) * exp(-t * 22.0)
		var click := (rng.randf() * 2.0 - 1.0) * exp(-t * 90.0) * 0.5
		out[i] = thud * 0.8 + click
	return out

## Fasait de propulsie care creste si scade.
func _rocket() -> PackedFloat32Array:
	var n := int(RATE * 0.5)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / float(n)
		lp = lp * 0.82 + (rng.randf() * 2.0 - 1.0) * 0.18
		var env := sin(PI * minf(t * 1.4, 1.0)) # atac, sustain, coada
		out[i] = lp * env * 1.1
	return out

## Sclipire ascendenta de activare scut.
func _shield() -> PackedFloat32Array:
	var n := int(RATE * 0.25)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var freq := lerpf(500.0, 1000.0, t / 0.25)
		phase += freq / float(RATE)
		var shimmer := sin(TAU * 1500.0 * t) * 0.2
		out[i] = (sin(TAU * phase) * 0.4 + shimmer) * (1.0 - t / 0.25 * 0.6)
	return out

## Ping metalic: doua sinusuri nearmonice, decay rapid.
func _shield_block() -> PackedFloat32Array:
	var n := int(RATE * 0.18)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(RATE)
		out[i] = (sin(TAU * 900.0 * t) + sin(TAU * 1352.0 * t) * 0.7) \
			* exp(-t * 20.0) * 0.4
	return out

## Trosnet electric: zgomot cu crackle, filtrat highpass.
func _lightning() -> PackedFloat32Array:
	var n := int(RATE * 0.38)
	var out := PackedFloat32Array()
	out.resize(n)
	var prev := 0.0
	for i in n:
		var t := float(i) / float(n)
		var crackle := (rng.randf() * 2.0 - 1.0) * pow(rng.randf(), 2.0) * 2.0
		var hp := crackle - prev # highpass simplu: diferenta
		prev = crackle
		out[i] = hp * (1.0 - t) * 0.8
	return out

func _count_beep() -> PackedFloat32Array:
	return _tone(0.1, 440.0, 10.0)

func _go_beep() -> PackedFloat32Array:
	return _tone(0.3, 880.0, 6.0)

# ---------------------------------------------------------------- utilitare

func _tone(dur: float, freq: float, decay: float) -> PackedFloat32Array:
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(RATE)
		var attack := minf(t / 0.005, 1.0) # atac scurt anti-click
		out[i] = signf(sin(TAU * freq * t)) * exp(-t * decay) * attack * 0.35
	return out

func _sweep_whoosh(dur: float, f0: float, f1: float, noise_amt: float) -> PackedFloat32Array:
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var frac := t / dur
		# Faza acumulata (nu sin(f*t)) ca sweep-ul sa nu aiba click-uri.
		phase += lerpf(f0, f1, frac) / float(RATE)
		lp = lp * 0.75 + (rng.randf() * 2.0 - 1.0) * 0.25
		var env := sin(PI * frac) # creste si scade lin
		out[i] = (sin(TAU * phase) * 0.5 + lp * noise_amt) * env
	return out

## Scrie un WAV mono 16-bit PCM (header RIFF standard).
func _save(name: String, samples: PackedFloat32Array) -> void:
	var path := "res://assets/audio/%s.wav" % name
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("Nu pot scrie " + path)
		return
	var data_size := samples.size() * 2
	f.store_buffer("RIFF".to_ascii_buffer())
	f.store_32(36 + data_size)
	f.store_buffer("WAVE".to_ascii_buffer())
	f.store_buffer("fmt ".to_ascii_buffer())
	f.store_32(16)          # marimea sub-chunk-ului fmt
	f.store_16(1)           # PCM
	f.store_16(1)           # mono
	f.store_32(RATE)
	f.store_32(RATE * 2)    # byte rate
	f.store_16(2)           # block align
	f.store_16(16)          # biti/sample
	f.store_buffer("data".to_ascii_buffer())
	f.store_32(data_size)
	for s in samples:
		var v := int(clampf(s, -1.0, 1.0) * 32767.0)
		if v < 0:
			v += 65536
		f.store_16(v)
	print("  %s (%d samples)" % [path, samples.size()])
