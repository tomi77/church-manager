class_name ReligionMap
extends MapCanvas

# Mapa wyboru religii (spec 24c): ziemie każdej religii to jeden obszar z jej kolorem i nazwą.
# Teren, przybliżanie i ludziki są te same co w grze.

signal religion_selected(religion_id: String)

const NAME_FONT_SIZE := 24
# Środek nazwy na mapie, dobrany tak, żeby z daleka nazwy nie nachodziły na siebie.
const NAME_AT: Dictionary = {
	"islam": Vector2(1635, 770),
	"western_christianity": Vector2(985, 400),
	"eastern_christianity": Vector2(1390, 505),
	"zoroastrianism": Vector2(1775, 640),
	"coptic_christianity": Vector2(1400, 860),
	"arabian_paganism": Vector2(1660, 880),
	"slavic_paganism": Vector2(1290, 215),
}

var _areas: Dictionary = {}		# religia → Array[PackedVector2Array]
var _insets: Dictionary = {}	# "religia odsunięcie" → Array[PackedVector2Array]
var _owners: Dictionary = {}	# prowincja → religia
var _names: Dictionary = {}		# religia → Button
var _scenes: Array[MapScene] = []
var _far_scenes: Array[MapScene] = []	# z daleka najwyżej jedna na prowincję, nie pod nazwą
var _placed: bool = false
var _whole: bool = true			# widać całą mapę; zmiana okna ma to zachować

func _init() -> void:
	fill_alpha = 0.42	# bez granic prowincji i miast to kolor mówi, czyja jest ziemia

func refresh() -> void:
	if state == null or state.province_graph == null or not _areas.is_empty():
		return	# przed grą nic się nie zmienia, więc mapa powstaje raz; kolejny stan jest ignorowany (nowa mapa = nowa scena)
	for religion: Religion in state.all_religions():
		var pieces: Array[PackedVector2Array] = []
		for province: Province in state.province_graph.provinces_with_owner(religion.id):
			if MapGeometry.shared().has_province(province.id):
				_owners[province.id] = religion.id
				pieces.append_array(MapGeometry.shared().polygons(province.id))
		if not pieces.is_empty():
			_areas[religion.id] = MapGeometry.join(pieces)
			_spawn_name(religion)
	_scenes = MapScenes.build(state)
	for layer: MapProvinceLayer in [_fill, _hover, _marks]:
		layer.queue_redraw()
	_on_resized()

func set_selected_id(id: String) -> void:
	selected_id = id
	_marks.queue_redraw()

# ---------- obszary ----------

func area_ids() -> Array:
	return _areas.keys()

func polygons(id: String) -> Array[PackedVector2Array]:
	return _areas[id]

func inset(id: String, by: float = MapGeometry.BAND_INSET) -> Array[PackedVector2Array]:
	var key := "%s %.2f" % [id, by]
	if not _insets.has(key):
		_insets[key] = MapGeometry.shrink(polygons(id), by)
	return _insets[key]

# Nazwa i ludziki wygrywają z ziemią sąsiada, na którą nachodzą.
func area_at(point: Vector2) -> String:
	var named := _name_at(point)
	if named != "":
		return named
	var scene := _people.scene_at(point)
	if scene != null:
		return scene.religion_id
	return _owners.get(MapGeometry.shared().province_at(to_map(point)), "")

func _name_at(point: Vector2) -> String:
	for id: String in _names:
		if name_rect(id).has_point(point):
			return id
	return ""

# Prostokąt nazwy w pikselach widoku.
func name_rect(id: String) -> Rect2:
	var extent: Vector2 = _names[id].size
	return Rect2(to_view(NAME_AT[id]) - extent * 0.5, extent)

func _area_name(id: String) -> String:
	return state.get_religion(id).display_name

func _covers_people(point: Vector2) -> bool:
	return _name_at(point) != ""

func _focus_box(id: String) -> Rect2:
	var extent: Vector2 = _names[id].size / zoom
	var box := Rect2(NAME_AT[id] - extent * 0.5, extent)
	for polygon in polygons(id):
		for point in polygon:
			box = box.expand(point)
	return box

func _select(id: String) -> void:
	set_selected_id(id)
	emit_signal("religion_selected", id)

# ---------- widok ----------

func _on_resized() -> void:
	if _areas.is_empty() or size.x <= 0.0 or size.y <= 0.0:	# przed ułożeniem okna mapa nie ma rozmiaru
		return
	if not _placed:
		_placed = true
		zoom = min_zoom()
		_pick_far_scenes()
		show_whole_map()
	elif _whole:
		show_whole_map()
	else:
		super()

func _on_view_changed(near: float) -> void:
	_whole = is_equal_approx(zoom, min_zoom())
	_people.peace_alpha = 1.0	# tu ludziki widać także z daleka
	var scenes := _scenes if near > 0.0 else _far_scenes
	if not is_same(_people.scenes, scenes):
		_people.set_scenes(scenes)
	for id: String in _names:
		var button: Button = _names[id]
		button.scale = Vector2.ONE / zoom
		button.position = NAME_AT[id] - button.size * 0.5 / zoom

# Klawiatura podświetla ziemie tak jak mysz, a Tab nie trafia na niewidoczną nazwę.
func _on_name_focused(id: String) -> void:
	reveal(id)
	_set_hovered(id)

# Z daleka nazwy zajmują dużo miejsca, więc zostają tylko scenki, których nie zasłaniają.
func _pick_far_scenes() -> void:
	var seen := {}
	for scene in _scenes:
		var people := Rect2(to_view(scene.at), Vector2.ZERO).grow(MapPeopleLayer.DRAW_MARGIN * 0.5)
		if not seen.has(scene.province_id) and not _names.keys().any(func(id: String) -> bool:
				return name_rect(id).intersects(people)):
			seen[scene.province_id] = true
			_far_scenes.append(scene)

# ---------- budowa ----------

func _spawn_name(religion: Religion) -> void:
	var button := Button.new()
	button.text = religion.display_name.replace(" ", "\n")
	button.accessibility_name = religion.display_name
	button.theme_type_variation = &"OverlayButton"
	button.mouse_filter = Control.MOUSE_FILTER_IGNORE	# mysz obsługuje mapa, przycisk służy klawiaturze
	button.add_theme_font_override("font", get_theme_font("font", "Heading"))
	button.add_theme_font_size_override("font_size", NAME_FONT_SIZE)
	button.add_theme_constant_override("line_spacing", -10)
	button.add_theme_constant_override("outline_size", 8)
	button.add_theme_color_override("font_outline_color", Color(MapTerrainLayer.PAPER, 0.9))
	for role: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(role, UIConstants.map_color(religion.id).darkened(0.6))
	button.pressed.connect(_select.bind(religion.id))
	button.focus_entered.connect(_on_name_focused.bind(religion.id))
	button.focus_exited.connect(_set_hovered.bind(""))
	_nodes_layer.add_child(button)
	button.size = button.get_combined_minimum_size()
	_names[religion.id] = button
