class_name ProvinceNode
extends Control

# Miasto prowincji: budowle religii właściciela, nazwa i przycisk dla klawiatury.
# Rozmiar na ekranie jest stały; mysz obsługuje MapView, bo to samo miejsce służy też do przeciągania.

signal pressed(province_id: String)

const PRESSURE_SUBTLE_MIN: float = 61.0
const PRESSURE_ALERT_MIN: float = 85.0
const ICON_CENTER := Vector2(56, 15)
const STAR_AT := Vector2(18, -7)		# względem ICON_CENTER
const TEMPLE_AT := Vector2(-19, -8)	# po przeciwnej stronie niż gwiazdka
const DISASTER_AT := Vector2(36, 1)	# na prawo od miejscowości i gwiazdki, nad nazwą
const DISASTER_RADIUS := 11.5		# jasne tło pod znakiem
const DISASTER_SCALE := 1.7
const DISASTER_COLORS: Dictionary = {
	DisasterManager.EARTHQUAKE: Color("d98a4b"),
	DisasterManager.FAMINE: Color("e8cf6a"),
	DisasterManager.PLAGUE: Color("9fbf5a"),
}

var province: Province = null
var is_selected: bool = false
var name_visible: bool = true:
	set(value):
		name_visible = value
		if is_inside_tree():
			_name_label.visible = value

@onready var _name_label: Label = %NameLabel
@onready var _click_area: Button = %ClickArea

func _ready() -> void:
	size = UIConstants.MAP_NODE_SIZE
	_click_area.pressed.connect(_on_click_pressed)
	_name_label.visible = name_visible
	if province != null:
		_refresh()

func set_province(p: Province) -> void:
	province = p
	if is_inside_tree():
		_refresh()

func set_selected(sel: bool) -> void:
	is_selected = sel
	# Wybrane miasto rysuje się nad sąsiednimi. z_index wyniósłby je też nad panel i okienka.
	show_behind_parent = not sel
	if is_inside_tree():
		queue_redraw()

# Ustawia miasto w punkcie mapy tak, żeby po przeskalowaniu mapy zachowało rozmiar na ekranie.
func place(town: Vector2, zoom: float) -> void:
	scale = Vector2.ONE / zoom
	position = town - ICON_CENTER / zoom

# Prostokąt nazwy względem punktu miasta, w pikselach ekranu.
func name_rect() -> Rect2:
	var width := _name_label.get_minimum_size().x
	return Rect2(Vector2(-width * 0.5, _name_label.position.y - ICON_CENTER.y), Vector2(width, _name_label.size.y))

func _refresh() -> void:
	_name_label.text = province.display_name
	_click_area.accessibility_name = province.display_name
	queue_redraw()

func _on_click_pressed() -> void:
	if province != null:
		emit_signal("pressed", province.id)

# ---------- presja ----------

func max_foreign_pressure() -> Dictionary:
	var best := {"id": "", "value": 0.0}
	if province == null:
		return best
	for rid: String in province.pressure:
		var value := float(province.pressure[rid])
		if rid != province.owner and value > best.value:
			best = {"id": rid, "value": value}
	return best

func pressure_alert_state() -> String:
	var value: float = max_foreign_pressure().value
	if value > PRESSURE_ALERT_MIN:
		return "alert"
	return "subtle" if value >= PRESSURE_SUBTLE_MIN else "none"

# ---------- rysunek ----------

func _draw() -> void:
	if province == null:
		return
	var color := UIConstants.map_color(province.owner)
	var religion := UIConstants.base_religion(province.owner)
	draw_circle(ICON_CENTER, 17.0, Color(MapTerrainLayer.PAPER, 0.85 if is_selected else 0.6), true, -1.0, true)
	draw_set_transform(ICON_CENTER, 0.0, Vector2.ONE * 1.15)
	if religion == "slavic_paganism":
		_draw_grove(color)
	else:
		_draw_town(religion, color)
	draw_set_transform(Vector2.ZERO)
	if province.is_holy_site:
		_draw_star(ICON_CENTER + STAR_AT)
	if province.temple:
		_draw_temple(temple_mark_rect().get_center())
	if province.disaster != "":
		_draw_disaster(disaster_mark_rect().get_center())

# Miejsce znaku kataklizmu; puste, gdy go nie ma.
func disaster_mark_rect() -> Rect2:
	if province == null or province.disaster == "":
		return Rect2()
	return Rect2(ICON_CENTER + DISASTER_AT - Vector2.ONE * DISASTER_RADIUS, Vector2.ONE * DISASTER_RADIUS * 2.0)

# Każdy rodzaj ma inny kształt i kolor: pęknięty kamień, przekreślona pusta misa, czaszka.
func _draw_disaster(at: Vector2) -> void:
	draw_circle(at, DISASTER_RADIUS, Color(MapTerrainLayer.PAPER, 0.92), true, -1.0, true)
	draw_arc(at, DISASTER_RADIUS, 0, TAU, 32, MapSymbols.INK, 1.0, true)
	draw_set_transform(at, 0.0, Vector2.ONE * DISASTER_SCALE)
	var color: Color = DISASTER_COLORS[province.disaster]
	match province.disaster:
		DisasterManager.EARTHQUAKE:
			_shape([-6, -2.5, -2.5, -6, 2.5, -6, 6, -2.5, 6, 2.5, 2.5, 6, -2.5, 6, -6, 2.5], color)
			draw_polyline(PackedVector2Array([Vector2(1, -6), Vector2(-2, -2), Vector2(2, 1), Vector2(-1, 6)]),
				MapSymbols.INK, 1.5, true)
		DisasterManager.FAMINE:
			_shape([-6, -1, 6, -1, 3, 5, -3, 5], color)
			draw_line(Vector2(-3, -6), Vector2(3, -2), MapSymbols.INK, 1.2, true)
			draw_line(Vector2(3, -6), Vector2(-3, -2), MapSymbols.INK, 1.2, true)
		DisasterManager.PLAGUE:
			draw_circle(Vector2(0, -1), 5.0, color, true, -1.0, true)
			draw_arc(Vector2(0, -1), 5.0, 0, TAU, 20, MapSymbols.INK, 0.8, true)
			_shape([-3, 3, 3, 3, 3, 6, -3, 6], color)
			for x: float in [-2.0, 2.0]:
				draw_circle(Vector2(x, -1.5), 1.4, MapSymbols.INK, true, -1.0, true)
	draw_set_transform(Vector2.ZERO)

# Miejsce znaku świątyni w węźle; puste, gdy świątyni nie ma.
func temple_mark_rect() -> Rect2:
	if province == null or not province.temple:
		return Rect2()
	return Rect2(ICON_CENTER + TEMPLE_AT - Vector2(7, 7), Vector2(14, 14))

# Biały portyk ze złotym szczytem: inny kształt i kolor niż gwiazdka świętego miejsca.
func _draw_temple(at: Vector2) -> void:
	var stone := Color("fdf6e3")
	_shape([at.x - 7, at.y - 2, at.x, at.y - 7, at.x + 7, at.y - 2], Color("f2c230"))
	for x: float in [-5.0, -1.25, 2.5]:
		_shape([at.x + x, at.y + 4, at.x + x, at.y - 2, at.x + x + 2.5, at.y - 2, at.x + x + 2.5, at.y + 4], stone)
	_shape([at.x - 7, at.y + 7, at.x - 7, at.y + 4, at.x + 7, at.y + 4, at.x + 7, at.y + 7], stone)

func _draw_grove(color: Color) -> void:
	for x: float in [-8.0, 0.0, 8.0]:
		_shape([x - 1.8, 8, x - 1.8, -4, x, -8, x + 1.8, -4, x + 1.8, 8], Color("a07a4c"))
	draw_circle(Vector2(0, -10), 4.4, color, true, -1.0, true)
	draw_arc(Vector2(0, -10), 4.4, 0, TAU, 20, MapSymbols.INK, 1.0, true)

func _draw_town(religion: String, color: Color) -> void:
	var wall := Color("efe3c3")
	for h: Vector2 in [Vector2(-13, 1), Vector2(8, 2)]:
		_shape([h.x, 8, h.x, h.y, h.x + 5, h.y, h.x + 5, 8], wall)
		_shape([h.x - 1, h.y, h.x + 2.5, h.y - 4, h.x + 6, h.y], color.lightened(0.2))
	_shape([-6, 8, -6, -2, 6, -2, 6, 8], wall)
	match religion:
		"western_christianity":
			_shape([-7, -2, 0, -10, 7, -2], color)
			_cross(Vector2(0, -10))
		"zoroastrianism":
			_shape([-7, -2, -5, -5, 5, -5, 7, -2], color)
			_shape([-3, -5, -2, -10, 0, -14, 2.4, -9, 3, -5], Color("e8a03a"))
		"arabian_paganism":
			_shape([-7, -2, -7, -6, 7, -6, 7, -2], color)
		_:
			var dome: Array = []
			for i in 13:
				var v := Vector2(0, -2) + Vector2.from_angle(PI + PI * i / 12.0) * 6.2
				dome.append_array([v.x, v.y])
			_shape(dome, color)
			if religion == "islam":
				draw_arc(Vector2(0, -11.5), 2.4, 0.6, TAU - 0.6, 14, MapSymbols.INK, 1.5, true)
			else:
				_cross(Vector2(0, -8))
	_shape([-1.8, 8, -1.8, 3, 1.8, 3, 1.8, 8], Color("6b4b2c"))

func _draw_star(at: Vector2) -> void:
	var star: Array = []
	for i in 10:
		var v := at + Vector2.from_angle(-PI / 2 + TAU * i / 10.0) * (6.5 if i % 2 == 0 else 2.8)
		star.append_array([v.x, v.y])
	_shape(star, Color("f2c230"))

func _cross(base: Vector2) -> void:
	draw_line(base, base + Vector2(0, -6), MapSymbols.INK, 1.4, true)
	draw_line(base + Vector2(-2, -4), base + Vector2(2, -4), MapSymbols.INK, 1.4, true)

func _shape(flat: Array, fill: Color) -> void:
	var points := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		points.append(Vector2(flat[i], flat[i + 1]))
	draw_colored_polygon(points, fill)
	points.append(points[0])
	draw_polyline(points, MapSymbols.INK, 1.0, true)
