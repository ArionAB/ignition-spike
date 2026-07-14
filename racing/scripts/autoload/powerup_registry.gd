extends Node
## Incarca toate definitiile de power-ups (.tres) din folderul de date si face
## extragerea ponderata dupa pozitia in cursa (rubber-banding pe items:
## cei din spate primesc items ofensive puternice, liderul doar defensive slabe).
## Un power-up nou = un .tres nou in folder — zero modificari aici.

const DATA_DIR: String = "res://scenes/powerups/data/"

var _items: Array[PowerupData] = []

func _ready() -> void:
	var dir := DirAccess.open(DATA_DIR)
	if dir == null:
		push_error("PowerupRegistry: nu gasesc folderul %s" % DATA_DIR)
		return
	for file_name in dir.get_files():
		# In build-urile exportate resursele apar ca ".tres.remap" — taiem sufixul.
		var clean := file_name.trim_suffix(".remap")
		if clean.ends_with(".tres"):
			var res := load(DATA_DIR + clean)
			if res is PowerupData:
				_items.append(res)
	if _items.is_empty():
		push_warning("PowerupRegistry: niciun PowerupData gasit in %s" % DATA_DIR)

## position_frac: 0.0 = lider, 1.0 = ultimul loc.
func roll(position_frac: float) -> PowerupData:
	if _items.is_empty():
		return null
	var weights: Array[float] = []
	var total := 0.0
	for item in _items:
		var w := item.weight_for(position_frac)
		weights.append(w)
		total += w
	var pick := randf() * total
	for i in _items.size():
		pick -= weights[i]
		if pick <= 0.0:
			return _items[i]
	return _items.back()
