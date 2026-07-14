extends Node2D
## Turbo instant: boost mare imediat. Toate efectele au `activate(kart)` —
## restul jocului nu stie (si nu trebuie sa stie) ce face fiecare.

func activate(kart: Kart) -> void:
	kart.apply_boost(1.4, 3)
	queue_free()
