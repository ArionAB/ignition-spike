extends Node2D
## Scut: blocheaza urmatoarea lovitura (sau expira dupa cateva secunde).
## Item defensiv — cade des la lider (vezi ponderile din shield.tres).

func activate(kart: Kart) -> void:
	kart.activate_shield(5.0)
	queue_free()
