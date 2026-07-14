extends Node2D
## Fulger: incetineste toate karturile din fata. Item de "razbunare" pentru
## ultimele locuri — practic nu cade decat in spatele plutonului.

func activate(kart: Kart) -> void:
	for node in kart.get_tree().get_nodes_in_group("karts"):
		var other := node as Kart
		if other != null and other != kart and other.race_position < kart.race_position:
			other.apply_slow(2.6)
	AudioManager.play_sfx(&"lightning")
	queue_free()
