class_name MapTerrainLayer
extends Node2D

# Nieruchome warstwy mapy. Każda instancja rysuje jedną część (part), bo między nie wchodzą kolory prowincji.

const SEA := Color("a3b7ae")
const PAPER := Color("e6d6ab")
const SAND := Color(0.89, 0.72, 0.42, 0.35)
const WATER_INK := Color("5b7f83")
const FOAM := Color(0.93, 0.92, 0.80)
const FOAM_RINGS: Array[Vector2] = [Vector2(7.5, 0.16), Vector2(5, 0.19), Vector2(2.5, 0.26)]	# zasięg od brzegu, krycie

@export_enum("ground", "water", "coast") var part: String = "ground"

static var _foam: ArrayMesh = null

var line_scale: float = 1.0:	# odwrotność przybliżenia: linie mają stałą grubość na ekranie
	set(value):
		if not is_equal_approx(line_scale, value):
			line_scale = value
			queue_redraw()

func _draw() -> void:
	var geometry := MapGeometry.shared()
	match part:
		"ground":
			draw_rect(Rect2(Vector2.ZERO, geometry.size), SEA)
			if _foam == null:
				_foam = _foam_mesh(geometry.land)
			draw_mesh(_foam, null)
			for polygon in geometry.land:
				draw_colored_polygon(polygon, PAPER)
			for polygon in geometry.deserts:
				draw_colored_polygon(polygon, SAND)
		"water":
			for river in geometry.rivers:
				draw_polyline(river, WATER_INK, 1.6 * line_scale)
			for polygon in geometry.lakes:
				draw_colored_polygon(polygon, SEA)
				outline(self, polygon, MapSymbols.INK, 1.1 * line_scale)
		"coast":
			for polygon in geometry.land:
				outline(self, polygon, MapSymbols.INK, 1.6 * line_scale)
			for pair: Array in geometry.routes:
				_route(geometry.town(pair[0]), geometry.town(pair[1]))

# Poświata brzegu. Kolory są już zmieszane z morzem i kryją w pełni, więc między wyspami nic się nie sumuje.
static func _foam_mesh(land: Array[PackedVector2Array]) -> ArrayMesh:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var color := SEA
	for ring in FOAM_RINGS:
		color = color.lerp(FOAM, ring.y)
		for polygon in land:
			points.append_array(foam_triangles(polygon, ring.x))
		var from := colors.size()
		colors.resize(points.size())
		for i in range(from, colors.size()):
			colors[i] = color
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	return mesh

# Pas o szerokości reach na zewnątrz wielokąta, z zaokrąglonymi narożnikami (draw_polyline robi z nich kolce).
static func foam_triangles(polygon: PackedVector2Array, reach: float) -> PackedVector2Array:
	var ring := polygon.duplicate()
	if Geometry2D.is_polygon_clockwise(ring):
		ring.reverse()
	var out := PackedVector2Array()
	var count := ring.size()
	for i in count:
		var at := ring[i]
		var next := ring[(i + 1) % count]
		var before := (at - ring[i - 1]).normalized().orthogonal() * reach
		var side := (next - at).normalized().orthogonal() * reach
		out.append_array([at, at + side, next + side, at, next + side, next])
		var turn := before.angle_to(side)
		if turn > 0.0:	# wypukły narożnik: wachlarz co najwyżej co 0,3 radiana
			var steps := ceili(turn / 0.3)
			for k in steps:
				out.append_array([at, at + before.rotated(turn * k / steps), at + before.rotated(turn * (k + 1) / steps)])
	return out

# Zamknięty obrys wielokąta na dowolnej warstwie mapy.
static func outline(canvas: CanvasItem, polygon: PackedVector2Array, color: Color, width: float) -> void:
	var ring := polygon.duplicate()
	ring.append(polygon[0])
	canvas.draw_polyline(ring, color, width)

func _route(from: Vector2, to: Vector2) -> void:
	var bend := (from + to) * 0.5 + (to - from).orthogonal() * 0.12
	var steps := int(from.distance_to(to) / (6.0 * line_scale))	# odstęp stały na ekranie, inaczej z daleka kropki się zlewają
	for i in range(2, steps - 1):
		var t := float(i) / steps
		draw_circle(from.lerp(bend, t).lerp(bend.lerp(to, t), t), 1.5 * line_scale, Color(MapSymbols.INK, 0.75))
