class_name Track
extends Node2D
## Pista generata procedural dintr-o lista de puncte de control: asfalt,
## pereti de coliziune, item boxes, boost pads si grila de start.
## Un traseu nou = o subclasa care suprascrie _points() — atat.
##
## Concept: Curve2D interpoleaza Bezier printre punctele de control, apoi o
## "coacem" (bake) intr-un sir de puncte dese si aproximativ echidistante.
## Tot jocul (AI, progres, pozitii) lucreaza pe acest sir de puncte.

@export var track_width: float = 340.0

var curve: Curve2D
var length: float = 0.0
var baked: PackedVector2Array
var skid_parent: Node2D # aici deseneaza karturile urmele de cauciuc

# --- API pentru subclase (traseele concrete) ---

func _points() -> PackedVector2Array:
	push_error("Track: suprascrie _points() in subclasa")
	return PackedVector2Array()

## Fractii din lungimea traseului (0..1) unde apar randuri de item boxes.
func _item_box_fractions() -> Array[float]:
	return []

func _boost_pad_fractions() -> Array[float]:
	return []

func _ready() -> void:
	_build_curve()
	_build_visuals()
	_build_walls()
	_build_pickups()

# ------------------------------------------------------------------ build

func _build_curve() -> void:
	# Manerele in/out ale fiecarui punct sunt calculate Catmull-Rom
	# (tangenta = vecinul urmator minus cel anterior) -> traseu neted.
	curve = Curve2D.new()
	curve.bake_interval = 20.0
	var pts := _points()
	var n := pts.size()
	for i in n + 1: # repetam primul punct la final ca sa inchidem bucla
		var p := pts[i % n]
		var prev := pts[(i - 1 + n) % n]
		var next := pts[(i + 1) % n]
		var tangent := (next - prev) * 0.22
		curve.add_point(p, -tangent, tangent)
	baked = curve.get_baked_points()
	length = curve.get_baked_length()
	# Scoatem punctul duplicat de la capat ca aritmetica modulo sa fie curata.
	if baked.size() > 1 and baked[0].distance_to(baked[baked.size() - 1]) < 1.0:
		baked.remove_at(baked.size() - 1)

func _build_visuals() -> void:
	# Iarba: un dreptunghi mare sub tot.
	var bounds := Rect2(baked[0], Vector2.ZERO)
	for p in baked:
		bounds = bounds.expand(p)
	bounds = bounds.grow(1200.0)
	var grass := Polygon2D.new()
	grass.polygon = PackedVector2Array([
		bounds.position,
		bounds.position + Vector2(bounds.size.x, 0),
		bounds.end,
		bounds.position + Vector2(0, bounds.size.y)])
	grass.color = Color(0.3, 0.55, 0.27)
	add_child(grass)

	# Asfaltul: un Line2D gros de-a lungul centrului — cel mai ieftin mod
	# de a desena o "panglica" cu latime constanta.
	var road := Line2D.new()
	road.points = baked
	road.closed = true
	road.width = track_width
	road.default_color = Color(0.23, 0.23, 0.27)
	road.joint_mode = Line2D.LINE_JOINT_ROUND
	add_child(road)

	# Marginile (vizual de bariera).
	for side in [-1.0, 1.0]:
		var edge := Line2D.new()
		edge.points = _edge_points(side, 0.0)
		edge.closed = true
		edge.width = 10.0
		edge.default_color = Color(0.88, 0.88, 0.9)
		add_child(edge)

	# Linia de start/finish, perpendiculara pe traseu la offset 0.
	var dir := direction_at(0)
	var nor := normal_at(0)
	var half := track_width * 0.5
	var start_line := Polygon2D.new()
	start_line.polygon = PackedVector2Array([
		baked[0] + nor * half,
		baked[0] - nor * half,
		baked[0] - nor * half + dir * 26.0,
		baked[0] + nor * half + dir * 26.0])
	start_line.color = Color(0.95, 0.95, 0.95)
	add_child(start_line)

	skid_parent = Node2D.new()
	skid_parent.name = "SkidMarks"
	add_child(skid_parent)

func _build_walls() -> void:
	# BUILD_SEGMENTS trateaza poligonul ca un lant inchis de segmente —
	# exact ce trebuie pentru un "gard" pe conturul pistei.
	for side in [-1.0, 1.0]:
		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var poly := CollisionPolygon2D.new()
		poly.build_mode = CollisionPolygon2D.BUILD_SEGMENTS
		poly.polygon = _edge_points(side, 8.0)
		body.add_child(poly)
		add_child(body)

func _build_pickups() -> void:
	var n := baked.size()
	for frac in _item_box_fractions():
		var idx := int(frac * float(n)) % n
		for lat in [-0.55, 0.0, 0.55]:
			var box := ItemBox.new()
			box.position = baked[idx] + normal_at(idx) * lat * track_width * 0.5
			add_child(box)
	for frac in _boost_pad_fractions():
		var idx := int(frac * float(n)) % n
		var pad := BoostPad.new()
		pad.position = baked[idx]
		pad.rotation = direction_at(idx).angle()
		add_child(pad)

func _edge_points(side: float, extra: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	var n := baked.size()
	for i in range(0, n, 2):
		result.append(baked[i] + normal_at(i) * side * (track_width * 0.5 + extra))
	return result

# ---------------------------------------------------------------- interogari

func direction_at(index: int) -> Vector2:
	var n := baked.size()
	return (baked[(index + 1) % n] - baked[index % n]).normalized()

func normal_at(index: int) -> Vector2:
	return direction_at(index).orthogonal()

## Fractia (0..1) din traseu la care se afla punctul copt cu acest index.
## Punctele sunt aproximativ echidistante, deci index/n e o aproximare buna.
func frac_at(index: int) -> float:
	return float(index) / float(baked.size())

## Cautare locala in jurul ultimului index cunoscut — O(fereastra), nu O(n).
## Fereastra e orientata inainte pentru ca masinile merg (de regula) inainte.
func closest_index(from_index: int, global_pos: Vector2) -> int:
	var pos := to_local(global_pos)
	var n := baked.size()
	var best := ((from_index % n) + n) % n
	var best_d := pos.distance_squared_to(baked[best])
	for off in range(-12, 40):
		var idx := ((from_index + off) % n + n) % n
		var d := pos.distance_squared_to(baked[idx])
		if d < best_d:
			best_d = d
			best = idx
	return best

## Cautare completa — doar la spawn (O(n)).
func closest_index_global(global_pos: Vector2) -> int:
	var pos := to_local(global_pos)
	var best := 0
	var best_d := pos.distance_squared_to(baked[0])
	for i in baked.size():
		var d := pos.distance_squared_to(baked[i])
		if d < best_d:
			best_d = d
			best = i
	return best

## Punct de tintire pentru AI: la ahead_px in fata, cu abatere laterala
## exprimata ca fractie din semi-latimea pistei.
func lookahead_point(index: int, ahead_px: float, lateral_frac: float) -> Vector2:
	var n := baked.size()
	var steps := int(ahead_px / curve.bake_interval)
	var idx := ((index + steps) % n + n) % n
	return to_global(baked[idx] + normal_at(idx) * lateral_frac * track_width * 0.5)

## Grila de start: pozitii in spatele liniei de finish, pe doua coloane.
func spawn_transforms(count: int) -> Array[Transform2D]:
	var result: Array[Transform2D] = []
	var n := baked.size()
	for i in count:
		var back_px := 160.0 + float(i / 2) * 120.0
		var idx := ((n - int(back_px / curve.bake_interval)) % n + n) % n
		var side := (-1.0 if i % 2 == 0 else 1.0) * track_width * 0.18
		var pos := baked[idx] + normal_at(idx) * side
		result.append(Transform2D(direction_at(idx).angle(), to_global(pos)))
	return result
