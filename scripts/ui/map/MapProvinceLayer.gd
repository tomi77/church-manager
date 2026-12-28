class_name MapProvinceLayer
extends Node2D

# Kolory prowincji i oznaczenia stanu. „fill” leży pod rzekami, „marks” nad nimi, „alert” pulsuje osobno.
# „hover” to sama najechana prowincja, żeby ruch myszy nie rysował od nowa wszystkich kolorów.

@export_enum("fill", "hover", "marks", "alert") var part: String = "fill"

const SELECTED_WIDTH := 5.5
const THREAT_WIDTH := 4.5

var map: MapView = null
var line_scale: float = 1.0:
	set(value):
		if not is_equal_approx(line_scale, value):
			line_scale = value
			queue_redraw()

func _draw() -> void:
	if map == null or map.state == null:
		return
	var geometry := MapGeometry.shared()
	var ids := map.province_ids()
	match part:
		"fill":
			for id: String in ids:
				_draw_fill(geometry, id)
		"hover":
			if map.hovered_id in ids:	# na wierzchu koloru z „fill”: razem krycie około 0,42
				for polygon in geometry.polygons(map.hovered_id):
					draw_colored_polygon(polygon, Color(UIConstants.map_color(map.owner_of(map.hovered_id)), 0.2))
		"marks":	# osobne przebiegi, żeby granica sąsiada nie przecięła obwódki
			for id: String in ids:
				for polygon in geometry.polygons(id):
					_outline(polygon, Color(MapSymbols.INK, 0.8), 1.2 * line_scale)
			for id: String in ids:
				if map.threat_level(id) == "subtle":
					_draw_threat(geometry, id, 0.7)
			if map.selected_id in ids:
				for polygon in geometry.polygons(map.selected_id):
					_outline(polygon, MapSymbols.INK, SELECTED_WIDTH * line_scale)
					_outline(polygon, Color("fff6d8"), 3.2 * line_scale)
		"alert":
			for id: String in ids:
				if map.threat_level(id) == "alert":
					_draw_threat(geometry, id, 0.95)

func _draw_fill(geometry: MapGeometry, id: String) -> void:
	var color := UIConstants.map_color(map.owner_of(id))
	for polygon in geometry.polygons(id):
		draw_colored_polygon(polygon, Color(color, 0.27))
	for ring in geometry.inset(id):
		_outline(ring, Color(color, 0.5), MapGeometry.BAND_INSET * 2.0)
	var occupier := map.occupier_of(id)
	if occupier != "":
		for line in geometry.stripes(id):
			draw_polyline(line, Color(UIConstants.map_color(occupier), 0.72), 3.2)

func _draw_threat(geometry: MapGeometry, id: String, alpha: float) -> void:
	for ring in geometry.inset(id, threat_inset(line_scale)):
		_outline(ring, Color(UIConstants.map_color(map.threat_of(id)), alpha), THREAT_WIDTH * line_scale)

# Zagrożenie zaczyna się za obwódką wyboru, więc obie widać naraz przy każdym przybliżeniu.
static func threat_inset(scale_: float) -> float:
	return (SELECTED_WIDTH + THREAT_WIDTH) * 0.5 * scale_

func _outline(polygon: PackedVector2Array, color: Color, width: float) -> void:
	var ring := polygon.duplicate()
	ring.append(polygon[0])
	draw_polyline(ring, color, width)
