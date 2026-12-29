class_name MapProvinceLayer
extends Node2D

# Kolory obszarów mapy (prowincji albo ziem religii) i oznaczenia stanu. „fill” leży pod rzekami, „marks” nad nimi, „alert” pulsuje osobno.
# „hover” to sam najechany obszar, żeby ruch myszy nie rysował od nowa wszystkich kolorów.

@export_enum("fill", "hover", "marks", "alert") var part: String = "fill"

const HIGHLIGHT := Color("fff6d8")	# wybór i najechanie
const SELECTED_WIDTH := 5.5
const THREAT_WIDTH := 4.5

var map: MapCanvas = null
var line_scale: float = 1.0:
	set(value):
		if not is_equal_approx(line_scale, value):
			line_scale = value
			queue_redraw()

func _draw() -> void:
	if map == null or map.state == null:
		return
	var ids := map.area_ids()
	match part:
		"fill":
			for id: String in ids:
				_draw_fill(id)
		"hover":
			if map.hovered_id in ids:	# neutralne rozjaśnienie: kolor właściciela zmieniałby odcień pasów okupanta
				for polygon in map.polygons(map.hovered_id):
					draw_colored_polygon(polygon, Color(HIGHLIGHT, 0.2))
		"marks":	# osobne przebiegi, żeby granica sąsiada nie przecięła obwódki
			for id: String in ids:
				for polygon in map.polygons(id):
					MapTerrainLayer.outline(self, polygon, Color(MapSymbols.INK, 0.8), 1.2 * line_scale)
			for id: String in ids:
				if map.threat_level(id) == "subtle":
					_draw_threat(id, 0.7)
			for polygon in map.religion_outline:
				MapTerrainLayer.outline(self, polygon, MapSymbols.INK, SELECTED_WIDTH * line_scale)
				MapTerrainLayer.outline(self, polygon, HIGHLIGHT, 3.2 * line_scale)
			if map.selected_id in ids:
				for polygon in map.polygons(map.selected_id):
					MapTerrainLayer.outline(self, polygon, MapSymbols.INK, SELECTED_WIDTH * line_scale)
					MapTerrainLayer.outline(self, polygon, HIGHLIGHT, 3.2 * line_scale)
		"alert":
			for id: String in ids:
				if map.threat_level(id) == "alert":
					_draw_threat(id, 0.95)

func _draw_fill(id: String) -> void:
	var color := UIConstants.map_color(map.owner_of(id))
	for polygon in map.polygons(id):
		draw_colored_polygon(polygon, Color(color, map.fill_alpha))
	for ring in map.inset(id):
		MapTerrainLayer.outline(self, ring, Color(color, 0.5), MapGeometry.BAND_INSET * 2.0)
	var occupier := map.occupier_of(id)
	if occupier != "":
		for line in MapGeometry.shared().stripes(id):
			draw_polyline(line, Color(UIConstants.map_color(occupier), 0.72), 3.2)

func _draw_threat(id: String, alpha: float) -> void:
	for ring in map.inset(id, threat_inset(line_scale)):
		MapTerrainLayer.outline(self, ring, Color(UIConstants.map_color(map.threat_of(id)), alpha), THREAT_WIDTH * line_scale)

# Zagrożenie zaczyna się za obwódką wyboru, więc obie widać naraz przy każdym przybliżeniu.
static func threat_inset(scale_: float) -> float:
	return (SELECTED_WIDTH + THREAT_WIDTH) * 0.5 * scale_
