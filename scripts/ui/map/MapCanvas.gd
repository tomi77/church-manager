@abstract
class_name MapCanvas
extends Control

# Wspólna mapa: teren, przybliżanie, przesuwanie, mysz i klawisze. Dzieli się na obszary (area):
# w MapView są nimi prowincje, a w ReligionMap całe ziemie religii. Podklasa mówi, jakie to obszary i co znaczy ich wybór.

signal selection_cleared

const MAX_ZOOM_RATIO := 6.0		# względem widoku całej mapy
const ZOOM_STEP := 1.25
const WHEEL_STEP := 1.12
const PAN_STEP := 60.0			# strzałki, w pikselach
const ZOOM_IN_KEYS: Array[Key] = [KEY_PLUS, KEY_EQUAL, KEY_KP_ADD]
const ZOOM_OUT_KEYS: Array[Key] = [KEY_MINUS, KEY_KP_SUBTRACT]
const DRAG_THRESHOLD := 6.0		# mniejszy ruch to nadal kliknięcie
# Krotność widoku całej mapy: początek i koniec przejścia między zestawami symboli.
# Zakres jest wąski i leży między krokami kółka i przycisków, żeby widok nie stawał na dwóch zestawach naraz.
# Zakres jest dobrany do układu 1280×720 (taki układ logiczny ma każde okno 16:9) i zależy od wysokości paska.
# Przy innych proporcjach i przy geście na gładziku może się to zdarzyć.
const NEAR_SYMBOLS_FROM := 2.344
const NEAR_SYMBOLS_FULL := 2.378
const FOCUS_MARGIN := 72.0		# mieści też przycisk × obok panelu
const ALERT_CLEARANCE := 20.0	# miasto wystaje 16 px nad swój punkt

var state: Node = null
var selected_id: String = ""
var hovered_id: String = ""
var religion_outline: Array[PackedVector2Array] = []	# obrys wyróżnionych ziem, rysowany jak wybrany obszar
var zoom: float = 1.0
var covered_right: float = 0.0:	# szerokość okna, które zasłania prawy brzeg
	set(value):
		covered_right = value
		if not area_ids().is_empty():
			_apply_view()
var covered_left: float = 0.0:	# szerokość listy, która zasłania lewy brzeg
	set(value):
		if is_equal_approx(value, covered_left):
			return
		var grew := value > covered_left
		if not grew:	# mapy ustawionej przez gracza nie cofamy: pas po liście zostaje, dopóki sam go nie zsunie
			_left_slack = maxf(_left_slack, -_offset.x * zoom)
		covered_left = value
		if not area_ids().is_empty():
			if grew:
				_on_left_grew()
			_apply_view()
var covered_top: float = 0.0:	# wysokość paska, który zasłania górny brzeg
	set(value):
		covered_top = value
		if not area_ids().is_empty():
			zoom_at(size * 0.5, 1.0)	# zmienia się najmniejsze przybliżenie

var alerts_height: float = 0.0:	# ostrzeżenia pod paskiem: mapa sięga pod nie, ale da się ją spod nich wysunąć
	set(value):
		var grew := value > alerts_height
		alerts_height = value
		if not area_ids().is_empty():
			_apply_view()
			if grew:
				_uncover_selected()

var fill_alpha: float = 0.27	# krycie koloru właściciela na terenie

var at_home: bool = false	# widok startowy, którego gracz jeszcze nie ruszył
var _left_slack: float = 0.0	# pusty pas po schowanej liście, w punktach widoku
var _offset := Vector2.ZERO		# punkt mapy w lewym górnym rogu widoku
var _pressed_at := Vector2.INF
var _clicked_at := Vector2.INF	# punkt widoku, tylko na czas wyboru obszaru myszą
var _dragging: bool = false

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
	%ZoomInButton.pressed.connect(func() -> void: zoom_at(free_room().get_center(), ZOOM_STEP))
	%ZoomOutButton.pressed.connect(func() -> void: zoom_at(free_room().get_center(), 1.0 / ZOOM_STEP))
	%WholeMapButton.pressed.connect(show_whole_map)
	%AnimationsButton.set_pressed_no_signal(MapPeopleLayer.animated)
	%AnimationsButton.toggled.connect(_people.set_animated)
	resized.connect(_on_resized)
	mouse_exited.connect(_set_hovered.bind(""))
	visibility_changed.connect(_on_visibility_changed)
	if state != null:
		refresh()

# Tło pod brzegiem świata, widoczne po wysunięciu mapy spod panelu albo ostrzeżeń.
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), MapTerrainLayer.SEA)

func bind_state(s: Node) -> void:
	state = s
	if is_inside_tree():
		refresh()

# ---------- obszary: uzupełnia podklasa ----------
# Metody abstrakcyjne podklasa musi mieć; reszta ma wartości domyślne i nadpisuje się ją w razie potrzeby.

@abstract func refresh() -> void

@abstract func area_ids() -> Array

@abstract func polygons(_id: String) -> Array[PackedVector2Array]

# Obrys obszaru odsunięty do środka o by.
@abstract func inset(_id: String, _by: float = MapGeometry.BAND_INSET) -> Array[PackedVector2Array]

func owner_of(id: String) -> String:
	return id

# Wartość inna niż "" ma sens tylko, gdy obszar jest prowincją (pasy okupacji rysuje się po id prowincji).
func occupier_of(_id: String) -> String:
	return ""

func threat_of(_id: String) -> String:
	return ""

func threat_level(_id: String) -> String:
	return "none"

# Obszar pod punktem widoku; "" = morze albo ziemia poza grą.
@abstract func area_at(_point: Vector2) -> String

@abstract func _area_name(_id: String) -> String

# Czy punkt zajmuje coś, co leży nad ludzikami.
func _covers_people(_point: Vector2) -> bool:
	return false

@abstract func _select(_id: String) -> void

# Prostokąt mapy, który po wyborze obszaru ma być widoczny obok panelu.
@abstract func _focus_box(_id: String) -> Rect2

# Widok się zmienił. Wołane na końcu _apply_view, więc podklasa może zmienić to, co ustawiła podstawa. near: 0 = z daleka, 1 = z bliska.
func _on_view_changed(_near: float) -> void:
	pass

# ---------- podświetlenie ----------

func _set_hovered(id: String) -> void:
	if hovered_id != id:
		hovered_id = id
		_hover.queue_redraw()

func _get_tooltip(at: Vector2) -> String:
	var scene := null if _covers_people(at) else _people.scene_at(at)
	if scene != null:
		return scene.description
	var id := area_at(at)
	return "" if id == "" else _area_name(id)

# ---------- widok ----------

func to_view(point: Vector2) -> Vector2:
	return (point - _offset) * zoom

func to_map(point: Vector2) -> Vector2:
	return point / zoom + _offset

func min_zoom() -> float:
	var world := MapGeometry.shared().size
	return maxf(maxf(size.x / world.x, (size.y - covered_top) / world.y), 0.01)

# Część widoku, której nic nie zasłania.
func free_room() -> Rect2:
	return Rect2(covered_left, covered_top, size.x - covered_left - covered_right, size.y - covered_top)

func zoom_at(point: Vector2, factor: float) -> void:
	at_home = at_home and factor == 1.0
	var anchor := to_map(point)
	zoom = clampf(zoom * factor, min_zoom(), min_zoom() * MAX_ZOOM_RATIO)
	_offset = anchor - point / zoom
	_apply_view()

func pan(by: Vector2) -> void:
	at_home = at_home and by == Vector2.ZERO
	_offset -= by / zoom
	_apply_view()

func show_whole_map() -> void:
	at_home = false
	zoom = min_zoom()
	var room := Rect2(0.0, covered_top, size.x, size.y - covered_top)
	_offset = MapGeometry.shared().size * 0.5 - room.get_center() / zoom
	_apply_view()
	if covered_right > 0.0:
		reveal(selected_id)

# Odsuwa mapę, gdy obszar leży pod panelem albo przy samym brzegu.
func reveal(id: String) -> void:
	if not area_ids().has(id):
		return
	var box := _focus_box(id)
	var at := to_view(box.position)
	var room := free_room().grow_side(SIDE_TOP, -alerts_height).grow(-FOCUS_MARGIN).abs()
	var slack := room.size - box.size * zoom	# ujemny: obszar się nie mieści
	var last := room.position + slack.max(Vector2.ZERO)
	var by := at.clamp(room.position, last) - at
	for axis in 2:
		if slack[axis] < 0.0:
			if _clicked_at == Vector2.INF:	# klawiatura, zmiana okna: obszar staje na środku
				by[axis] = room.position[axis] + slack[axis] * 0.5 - at[axis]
			else:	# mysz: wystarczy, że widać kliknięte miejsce
				by[axis] = clampf(_clicked_at[axis], room.position[axis], room.end[axis]) - _clicked_at[axis]
	pan(by)

# Ostrzeżenia urosły: miasto, które zasłoniły, zjeżdża pod nie. Poza tym widok się nie rusza.
func _uncover_selected() -> void:
	if covered_right <= 0.0 or not area_ids().has(selected_id):
		return
	var y := to_view(_focus_box(selected_id).position).y
	var edge := covered_top + alerts_height + ALERT_CLEARANCE
	if y >= covered_top and y < edge:
		pan(Vector2(0.0, edge - y))

func _on_resized() -> void:
	if state == null or area_ids().is_empty() or size.x <= 0.0 or size.y <= 0.0:
		return
	zoom_at(size * 0.5, 1.0)
	if covered_right > 0.0:
		reveal(selected_id)

func _apply_view() -> void:
	# Pod oknem i paskiem może być pusto, inaczej z daleka nie dałoby się wysunąć spod nich obszarów.
	var room := free_room()
	# Spod ostrzeżeń mapę wysuwa się tylko dla miasta obok panelu; po jego zamknięciu nie zostaje pusty pas.
	var slack := alerts_height if covered_right > 0.0 else 0.0
	var first := -Vector2(maxf(covered_left, _left_slack), room.position.y + slack) / zoom
	_offset = _offset.clamp(first, (MapGeometry.shared().size - room.end / zoom).max(first))
	_left_slack = clampf(-_offset.x * zoom, 0.0, _left_slack)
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
	_on_view_changed(near)

# Lista nad mapą urosła; MapView ustawia wtedy od nowa nietknięty widok startowy.
func _on_left_grew() -> void:
	pass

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

# Przeciąganie przerwane ukryciem mapy nie może trwać po powrocie.
func _on_visibility_changed() -> void:
	release_press()

# Zapomina wciśnięty przycisk myszy: jego puszczenie nie będzie już kliknięciem ani końcem przeciągania.
func release_press() -> void:
	_pressed_at = Vector2.INF
	_dragging = false
	mouse_default_cursor_shape = Control.CURSOR_ARROW

func _click(at: Vector2) -> void:
	var id := area_at(at)
	if id != "":
		_clicked_at = at
		_select(id)
		_clicked_at = Vector2.INF
	elif selected_id != "":
		emit_signal("selection_cleared")

func _on_mouse_motion(event: InputEventMouseMotion) -> void:
	if _pressed_at == Vector2.INF:
		_set_hovered(area_at(event.position))
	elif _dragging:
		pan(event.relative)
	elif event.position.distance_to(_pressed_at) > DRAG_THRESHOLD:
		_dragging = true
		mouse_default_cursor_shape = Control.CURSOR_DRAG
		_set_hovered("")
		pan(event.position - _pressed_at)

# Po kliknięciu nazwy, miasta albo przycisku fokus ma on, a klawisze przybliżania nadal należą do mapy.
func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and event.keycode in ZOOM_IN_KEYS + ZOOM_OUT_KEYS and is_visible_in_tree():
		var focused := get_viewport().gui_get_focus_owner()
		if focused != null and is_ancestor_of(focused):
			_on_key(event)

func _on_key(event: InputEventKey) -> void:
	if event.keycode in ZOOM_IN_KEYS:
		zoom_at(free_room().get_center(), ZOOM_STEP)
		accept_event()
		return
	if event.keycode in ZOOM_OUT_KEYS:
		zoom_at(free_room().get_center(), 1.0 / ZOOM_STEP)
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

func _add_symbols(layer: Node2D, set_name: String) -> void:
	for kind: String in MapGeometry.shared().symbols[set_name]:
		var instance := MultiMeshInstance2D.new()
		instance.multimesh = MapSymbols.multimesh(set_name, kind)
		layer.add_child(instance)
