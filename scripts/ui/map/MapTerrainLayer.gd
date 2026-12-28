class_name MapTerrainLayer
extends Node2D

# Nieruchome warstwy mapy. Każda instancja rysuje jedną część (part), bo między nie wchodzą kolory prowincji.

const SEA := Color("a3b7ae")
const PAPER := Color("e6d6ab")
const SAND := Color(0.89, 0.72, 0.42, 0.35)
const WATER_INK := Color("5b7f83")
const FOAM := Color(0.93, 0.92, 0.80)

@export_enum("ground", "water", "coast") var part: String = "ground"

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
			for ring: Vector2 in [Vector2(15, 0.16), Vector2(10, 0.19), Vector2(5, 0.26)]:	# grubość, krycie
				for polygon in geometry.land:
					outline(self, polygon, Color(FOAM, ring.y), ring.x)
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
