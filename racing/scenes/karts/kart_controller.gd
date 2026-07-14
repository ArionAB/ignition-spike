class_name KartController
extends Node
## Interfata dintre "creier" si masina. Kart.gd citeste comenzile de aici
## fara sa stie daca vin de la touch, tastatura sau AI — aceeasi masina,
## creiere diferite (separarea fizicii de input din CLAUDE.md).

var kart: Kart

func setup(owner_kart: Kart) -> void:
	kart = owner_kart

## Apelat de kart la fiecare tick de fizica, inainte de citirea comenzilor.
func update(_delta: float) -> void:
	pass

## -1 = stanga ... +1 = dreapta
func get_steer() -> float:
	return 0.0

## -1 = frana/marsarier ... +1 = acceleratie
func get_throttle() -> float:
	return 1.0 # auto-accelerate: standardul pe mobile (TouchDrive/Asphalt)

func is_drift_pressed() -> bool:
	return false

## true o singura data per apasare (edge-triggered).
func wants_item() -> bool:
	return false
