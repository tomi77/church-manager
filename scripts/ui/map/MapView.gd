class_name MapView
extends Control

# Mapa świata: warstwy w MapContent, przybliżanie i przesuwanie, wybór prowincji (spec 24a).
# Tylko odczytuje stan gry. Odświeżenie zmienia kolory i oznaczenia, nigdy widoku.

signal province_selected(province_id: String)
signal selection_cleared

const ProvinceNodeScene := preload("res://scenes/ui/map/ProvinceNode.tscn")
const MAX_ZOOM_RATIO := 6.0		# względem widoku całej mapy
const ZOOM_STEP := 1.25
const WHEEL_STEP := 1.12
const PAN_STEP := 60.0			# strzałki, w pikselach
const ZOOM_IN_KEYS: Array[Key] = [KEY_PLUS, KEY_EQUAL, KEY_KP_ADD]
const ZOOM_OUT_KEYS: Array[Key] = [KEY_MINUS, KEY_KP_SUBTRACT]
const DRAG_THRESHOLD := 6.0		# mniejszy ruch to nadal kliknięcie
# Krotność widoku całej mapy: początek i koniec przejścia między zestawami symboli.
# Zakres jest wąski i leży między krokami kółka i przycisków, żeby widok nie stawał na dwóch zestawach naraz.
# Dotyczy to okna 16:9; przy innych proporcjach i przy geście na gładziku może się to zdarzyć.
const NEAR_SYMBOLS_FROM := 2.31
const NEAR_SYMBOLS_FULL := 2.38
const HOME_MARGIN := 60.0
const FOCUS_MARGIN := 72.0		# mieści też przycisk × obok panelu
const TOWN_HIT := Rect2(-18, -16, 36, 30)

var state: Node = null
var selected_id: String = ""
var hovered_id: String = ""
var zoom: float = 1.0
var covered_right: float = 0.0:	# szerokość panelu, który zasłania prawy brzeg
	set(value):
		covered_right = value
		if not _nodes.is_empty():
			_apply_view()

var _nodes: Dictionary = {}		# id → ProvinceNode
var _occupiers: Dictionary = {}	# prowincja → okupant
var _offset := Vector2.ZERO		# punkt mapy w lewym górnym rogu widoku
var _view_owner: String = ""	# religia, dla której ustawiono widok startowy
var _pressed_at := Vector2.INF
var _dragging: bool = false
var _pulse: Tween = null

@onready var _content: Control = %MapContent
@onready var _fill: MapProvinceLayer = %Fill
@onready var _hover: MapProvinceLayer = %Hover
@onready var _marks: MapProvinceLayer = %Marks
@onready var _alert: MapProvinceLayer = %Alert
@onready var _water: MapTerrainLayer = %Water
@onready var _coast: MapTerrainLayer = %Coast
@onready var _far_symbols: Node2D = %FarSymbols
@onready var _near_symbols: Node2D = %NearSymbols
@onready var _people: MapPeopleLayer = %People
@onready var _nodes_layer: Control = %NodesLayer

func _ready() -> void:
	for layer: MapProvinceLayer in [_fill, _hover, _marks, _alert]:
		layer.map = self
	_people.map = self
	_add_symbols(_far_symbols, "far")
	_add_symbols(_near_symbols, "near")
	%ZoomInButton.pressed.connect(func() -> void: zoom_at(size * 0.5, ZOOM_STEP))
	%ZoomOutButton.pressed.connect(func() -> void: zoom_at(size * 0.5, 1.0 / ZOOM_STEP))
	%WholeMapButton.pressed.connect(show_whole_map)
	%HomeButton.pressed.connect(show_home)
	%AnimationsButton.set_pressed_no_signal(MapPeopleLayer.animated)
	%AnimationsButton.toggled.connect(_people.set_animated)
	resized.connect(_on_resized)
	mouse_exited.connect(_set_hovered.bind(""))
	visibility_changed.connect(_on_visibility_changed)
	if state != null:
		refresh()

func bind_state(s: Node) -> void:
	state = s
	if is_inside_tree():
		refresh()

func refresh() -> void:
	if state == null or state.province_graph == null:
		return
	_occupiers = _find_occupiers()
	for p: Province in state.province_graph.all_provinces():
		if not MapGeometry.shared().has_province(p.id):
			continue	# prowincje z testów nie mają kształtu
		if not _nodes.has(p.id):
			_spawn_node(p.id)
		_nodes[p.id].set_province(p)
		_nodes[p.id].set_selected(p.id == selected_id)
	for layer: MapProvinceLayer in [_fill, _hover, _marks, _alert]:
		layer.queue_redraw()
	_people.set_scenes(MapScenes.build(state))
	_update_pulse()
	_ensure_home_view()
	_update_names()

# ---------- odczyt dla warstw i testów ----------

func province_ids() -> Array:
	return _nodes.keys()

func owner_of(id: String) -> String:
	return _nodes[id].province.owner

func occupier_of(id: String) -> String:
	return _occupiers.get(id, "")

func threat_of(id: String) -> String:
	return _nodes[id].max_foreign_pressure().id

func threat_level(id: String) -> String:
	return _nodes[id].pressure_alert_state()

func get_node_for_id(id: String) -> ProvinceNode:
	return _nodes.get(id, null)

func get_node_count() -> int:
	return _nodes.size()

func _find_occupiers() -> Dictionary:
	var out := {}
	var wm := WarManager.new()
	for war: War in state.active_wars:
		if war.state == "ENDED":
			continue
		for side: String in [war.attacker_id, war.defender_id]:
			for id: String in wm.provinces_occupied_by(war, side, state):
				out[id] = side
	return out

# ---------- wybór ----------

func set_selected_id(id: String) -> void:
	selected_id = id
	for node_id: String in _nodes:
		_nodes[node_id].set_selected(node_id == id)
	_marks.queue_redraw()
	_update_names()

func _on_node_pressed(province_id: String) -> void:
	set_selected_id(province_id)
	emit_signal("province_selected", province_id)

# Prowincja pod punktem widoku; miasto i ludziki wygrywają z ziemią sąsiada, na którą nachodzą.
func province_at(point: Vector2) -> String:
	var town := _town_at(point)
	if town != "":
		return town
	var scene := _people.scene_at(point)
	if scene != null:
		return _province_of(scene)
	return _land_at(to_map(point))

func _town_at(point: Vector2) -> String:
	for id: String in _nodes:
		if TOWN_HIT.has_point(point - to_view(MapGeometry.shared().town(id))):
			return id
	return ""

func _land_at(at: Vector2) -> String:
	var found := MapGeometry.shared().province_at(at)
	return found if _nodes.has(found) else ""

# Misjonarz jest w drodze, więc otwiera prowincję, przez którą idzie; na morzu tę, do której zmierza.
func _province_of(scene: MapScene) -> String:
	var here := _land_at(_people.position_of(scene)) if scene.kind == "missionary" else ""
	return scene.province_id if here == "" else here

func _set_hovered(id: String) -> void:
	if hovered_id != id:
		hovered_id = id
		_hover.queue_redraw()

func _get_tooltip(at: Vector2) -> String:
	var scene := _people.scene_at(at) if _town_at(at) == "" else null
	if scene != null:
		return scene.description
	var id := province_at(at)
	return "" if id == "" else _nodes[id].province.display_name

# ---------- widok ----------

func to_view(point: Vector2) -> Vector2:
	return (point - _offset) * zoom

func to_map(point: Vector2) -> Vector2:
	return point / zoom + _offset

func min_zoom() -> float:
	var world := MapGeometry.shared().size
	return maxf(maxf(size.x / world.x, size.y / world.y), 0.01)

func zoom_at(point: Vector2, factor: float) -> void:
	var anchor := to_map(point)
	zoom = clampf(zoom * factor, min_zoom(), min_zoom() * MAX_ZOOM_RATIO)
	_offset = anchor - point / zoom
	_apply_view()

func pan(by: Vector2) -> void:
	_offset -= by / zoom
	_apply_view()

func show_whole_map() -> void:
	zoom = min_zoom()
	_offset = (MapGeometry.shared().size - size / zoom) * 0.5
	_apply_view()
	if covered_right > 0.0:
		reveal(selected_id)

func show_home() -> void:
	var box := Rect2()
	for id: String in _nodes:
		if owner_of(id) == state.player_religion_id:
			var land := MapGeometry.shared().bounds(id)
			box = box.merge(land) if box.has_area() else land
	if not box.has_area():
		show_whole_map()
		return
	var room := Vector2(size.x - covered_right, size.y)
	var usable := (room - Vector2.ONE * HOME_MARGIN * 2.0).max(Vector2.ONE)
	zoom = clampf(minf(usable.x / box.size.x, usable.y / box.size.y), min_zoom(), min_zoom() * MAX_ZOOM_RATIO * 0.5)
	_offset = box.get_center() - room * 0.5 / zoom
	_apply_view()

# Odsuwa mapę, gdy miasto leży pod panelem albo przy samym brzegu.
func reveal(id: String) -> void:
	if not _nodes.has(id):
		return
	var at := to_view(MapGeometry.shared().town(id))
	var room := Rect2(Vector2.ZERO, Vector2(size.x - covered_right, size.y)).grow(-FOCUS_MARGIN).abs()
	pan(at.clamp(room.position, room.end) - at)

func _ensure_home_view() -> void:
	if size.x > 0.0 and size.y > 0.0 and _view_owner != state.player_religion_id:
		_view_owner = state.player_religion_id
		show_home()

func _on_resized() -> void:
	if state == null or _nodes.is_empty() or size.x <= 0.0 or size.y <= 0.0:
		return
	if _view_owner == "":
		_ensure_home_view()
	else:
		zoom_at(size * 0.5, 1.0)
		if covered_right > 0.0:
			reveal(selected_id)

func _apply_view() -> void:
	# Pod panelem może być pusto, inaczej z daleka nie dałoby się wysunąć spod niego wschodnich prowincji.
	var room := Vector2(size.x - covered_right, size.y)
	_offset = _offset.clamp(Vector2.ZERO, (MapGeometry.shared().size - room / zoom).max(Vector2.ZERO))
	_content.scale = Vector2.ONE * zoom
	_content.position = -_offset * zoom
	# Grubość linii zmienia się skokami, żeby nie rysować mapy od nowa przy każdym ruchu kółka.
	var line_scale := 1.0 / pow(1.5, roundf(log(zoom) / log(1.5)))
	for layer: Node2D in [_water, _coast, _marks, _alert]:
		layer.line_scale = line_scale
	var near := smoothstep(NEAR_SYMBOLS_FROM, NEAR_SYMBOLS_FULL, zoom / min_zoom())
	_far_symbols.modulate.a = 1.0 - near
	_far_symbols.visible = near < 1.0
	_near_symbols.modulate.a = near
	_near_symbols.visible = near > 0.0
	_people.peace_alpha = near
	for id: String in _nodes:
		_nodes[id].place(MapGeometry.shared().town(id), zoom)
	_update_names()

# Nazwy nie nachodzą na siebie: najpierw wybrana, potem prowincje gracza, potem reszta.
func _update_names() -> void:
	var order: Array = _nodes.keys()
	var rank := func(id: String) -> int:
		return 0 if id == selected_id else (1 if owner_of(id) == state.player_religion_id else 2)
	order.sort_custom(func(a: String, b: String) -> bool:
		return a < b if rank.call(a) == rank.call(b) else rank.call(a) < rank.call(b))
	var towns := {}
	for id: String in order:
		var at := to_view(MapGeometry.shared().town(id))
		towns[id] = Rect2(TOWN_HIT.position + at, TOWN_HIT.size)
	var taken: Array[Rect2] = []
	for id: String in order:
		var node: ProvinceNode = _nodes[id]
		var rect := node.name_rect()
		rect.position += to_view(MapGeometry.shared().town(id))
		var free := not taken.any(func(other: Rect2) -> bool: return other.intersects(rect.grow(1.0)))
		for other: String in towns:	# nazwa nie wchodzi też na cudze miasto
			free = free and (other == id or not towns[other].intersects(rect))
		node.name_visible = free or id == selected_id
		if node.name_visible:
			taken.append(rect)

# ---------- wejście ----------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		_on_mouse_button(event)
	elif event is InputEventMouseMotion:
		_on_mouse_motion(event)
	elif event is InputEventMagnifyGesture:
		zoom_at(event.position, event.factor)
		accept_event()
	elif event is InputEventPanGesture:
		pan(-event.delta * 12.0)
		accept_event()
	elif event is InputEventKey and event.pressed:
		_on_key(event)

func _on_mouse_button(event: InputEventMouseButton) -> void:
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				zoom_at(event.position, WHEEL_STEP if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / WHEEL_STEP)
			accept_event()
		MOUSE_BUTTON_LEFT:
			if event.pressed:
				# Po pierwszym kliknięciu mapa mogła się przesunąć; drugie z pary trafiłoby gdzie indziej.
				if not event.double_click:
					_pressed_at = event.position
					_dragging = false
			elif _pressed_at != Vector2.INF:
				var clicked := not _dragging
				_pressed_at = Vector2.INF
				_dragging = false
				mouse_default_cursor_shape = Control.CURSOR_ARROW
				if clicked:
					_click(event.position)
			accept_event()

# Przeciąganie przerwane zmianą zakładki nie może trwać po powrocie.
func _on_visibility_changed() -> void:
	_pressed_at = Vector2.INF
	_dragging = false
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	_update_pulse()

func _click(at: Vector2) -> void:
	var id := province_at(at)
	if id != "":
		_on_node_pressed(id)
	elif selected_id != "":
		emit_signal("selection_cleared")

func _on_mouse_motion(event: InputEventMouseMotion) -> void:
	if _pressed_at == Vector2.INF:
		_set_hovered(province_at(event.position))
	elif _dragging:
		pan(event.relative)
	elif event.position.distance_to(_pressed_at) > DRAG_THRESHOLD:
		_dragging = true
		mouse_default_cursor_shape = Control.CURSOR_DRAG
		_set_hovered("")
		pan(event.position - _pressed_at)

# Po kliknięciu miasta albo przycisku fokus ma on, a klawisze przybliżania nadal należą do mapy.
func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and event.keycode in ZOOM_IN_KEYS + ZOOM_OUT_KEYS and is_visible_in_tree():
		var focused := get_viewport().gui_get_focus_owner()
		if focused != null and is_ancestor_of(focused):
			_on_key(event)

func _on_key(event: InputEventKey) -> void:
	if event.keycode in ZOOM_IN_KEYS:
		zoom_at(size * 0.5, ZOOM_STEP)
		accept_event()
		return
	if event.keycode in ZOOM_OUT_KEYS:
		zoom_at(size * 0.5, 1.0 / ZOOM_STEP)
		accept_event()
		return
	match event.keycode:
		KEY_LEFT:
			pan(Vector2(PAN_STEP, 0))
		KEY_RIGHT:
			pan(Vector2(-PAN_STEP, 0))
		KEY_UP:
			pan(Vector2(0, PAN_STEP))
		KEY_DOWN:
			pan(Vector2(0, -PAN_STEP))
		_:
			return
	accept_event()

# ---------- budowa ----------

func _spawn_node(id: String) -> void:
	var node: ProvinceNode = ProvinceNodeScene.instantiate()
	_nodes_layer.add_child(node)
	node.place(MapGeometry.shared().town(id), zoom)
	node.pressed.connect(_on_node_pressed)
	node.get_node("%ClickArea").focus_entered.connect(reveal.bind(id))	# Tab nie trafia na niewidoczne miasto
	_nodes[id] = node

func _add_symbols(layer: Node2D, set_name: String) -> void:
	for kind: String in MapGeometry.shared().symbols[set_name]:
		var instance := MultiMeshInstance2D.new()
		instance.multimesh = MapSymbols.multimesh(set_name, kind)
		layer.add_child(instance)

func _update_pulse() -> void:
	var needed: bool = is_visible_in_tree() \
			and _nodes.keys().any(func(id: String) -> bool: return threat_level(id) == "alert")
	if needed and _pulse == null and DisplayServer.get_name() != "headless":
		_pulse = create_tween().set_loops()
		_pulse.tween_property(_alert, "modulate:a", 0.25, 0.6)
		_pulse.tween_property(_alert, "modulate:a", 1.0, 0.6)
	elif not needed and _pulse != null:
		_pulse.kill()
		_pulse = null
		_alert.modulate.a = 1.0
