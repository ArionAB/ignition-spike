extends Track
## Traseul 1: dreapta lunga de start, viraj larg, hairpin, chicane in S si
## un sector rapid de intoarcere — alternanta de drepte si viraje (CLAUDE.md),
## cu ocazii de drift la hairpin si chicane.

func _points() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0, 0),          # start/finish, directia de mers: +X
		Vector2(1600, 40),      # dreapta lunga cu un kink usor
		Vector2(2500, -180),
		Vector2(3200, -700),    # viraj larg in sus
		Vector2(3350, -1400),
		Vector2(2800, -1950),   # hairpin
		Vector2(2000, -1750),
		Vector2(1500, -2150),   # chicane in S
		Vector2(700, -2350),
		Vector2(-100, -2050),
		Vector2(-900, -2250),
		Vector2(-1500, -1750),  # colt stanga-sus
		Vector2(-1650, -1000),
		Vector2(-1200, -450),   # coborare rapida spre start
		Vector2(-500, -150),
	])

func _item_box_fractions() -> Array[float]:
	return [0.12, 0.36, 0.6, 0.84]

func _boost_pad_fractions() -> Array[float]:
	return [0.05, 0.47, 0.72]
