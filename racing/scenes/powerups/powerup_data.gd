class_name PowerupData
extends Resource
## Definitia unui power-up: date + scena de efect (CLAUDE.md: resurse + scene).
## Un Resource in Godot e un obiect de date serializabil (.tres) — echivalentul
## unui fisier de config tipizat. Un power-up nou = un .tres si o scena noua,
## zero modificari in codul existent.

@export var id: StringName = &""
@export var display_name: String = ""
@export var color: Color = Color.WHITE
## Scena instantiata la folosire; scriptul radacinii trebuie sa aiba
## `func activate(kart: Kart) -> void`.
@export var scene: PackedScene
## Ponderi de extragere dupa pozitia in cursa (rubber-banding pe items):
@export var weight_front: float = 1.0 # lider
@export var weight_mid: float = 1.0   # mijlocul plutonului
@export var weight_back: float = 1.0  # ultimul loc

func weight_for(position_frac: float) -> float:
	if position_frac < 0.5:
		return lerpf(weight_front, weight_mid, position_frac * 2.0)
	return lerpf(weight_mid, weight_back, (position_frac - 0.5) * 2.0)
