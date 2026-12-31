class_name MapView
extends MapCanvas

# Mapa świata w grze: prowincje, miasta i ich oznaczenia (spec 24a).
# Tylko odczytuje stan gry. Odświeżenie zmienia kolory i oznaczenia, nigdy widoku.

signal religion_picked(religion_id: String)
signal province_selected(province_id: String)

const ProvinceNodeScene := preload("res://scenes/ui/map/ProvinceNode.tscn")
const HOME_MARGIN := 60.0
const TOWN_HIT := Rect2(-18, -16, 36, 30)

var _nodes: Dictionary = {}		# id → ProvinceNode
var _occupiers: Dictionary = {}	# prowincja → okupant
var _view_owner: String = ""	# religia, dla której ustawiono widok startowy
var _pulse: Tween = null
var shown_religion: String = ""	# wybrana w oknie Świat; "" = okno zamknięte
var _outlined: Array = []	# prowincje, z których powstał jej obrys

func _ready() -> void:
	super()
	%HomeButton.pressed.connect(show_home)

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
	_refresh_outline()
	_update_pulse()
	_ensure_home_view()
	_update_names()

# ---------- odczyt dla warstw i testów ----------

func province_ids() -> Array:
	return _nodes.keys()

func area_ids() -> Array:
	return province_ids()

func polygons(id: String) -> Array[PackedVector2Array]:
	return MapGeometry.shared().polygons(id)

func inset(id: String, by: float = MapGeometry.BAND_INSET) -> Array[PackedVector2Array]:
	return MapGeometry.shared().inset(id, by)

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

# ---------- religia wybrana w oknie Świat ----------

# Obrys obejmuje całe ziemie religii, bez granic między jej prowincjami.
func show_religion(religion_id: String) -> void:
	shown_religion = religion_id
	_refresh_outline()

func _refresh_outline() -> void:
	var ids: Array = [] if shown_religion == "" else _nodes.keys().filter(
		func(id: String) -> bool: return owner_of(id) == shown_religion)
	if ids == _outlined:
		return
	_outlined = ids
	var pieces: Array[PackedVector2Array] = []
	for id: String in ids:
		pieces.append_array(polygons(id))
	religion_outline = MapGeometry.join(pieces) if not pieces.is_empty() else pieces
	_marks.queue_redraw()

# Przesuwa mapę tylko wtedy, gdy nie widać żadnego miasta tej religii.
func reveal_religion(religion_id: String) -> void:
	var room := free_room().grow_side(SIDE_TOP, -alerts_height)
	var nearest := ""
	var best := INF
	for id: String in _nodes:
		if owner_of(id) != religion_id:
			continue
		var at := to_view(MapGeometry.shared().town(id))
		if room.has_point(at):
			return
		var distance := at.distance_to(room.get_center())
		if distance < best:
			best = distance
			nearest = id
	reveal(nearest)

# ---------- wybór ----------

func set_selected_id(id: String) -> void:
	selected_id = id
	for node_id: String in _nodes:
		_nodes[node_id].set_selected(node_id == id)
	_marks.queue_redraw()
	_update_names()

func _select(province_id: String) -> void:
	# Przy otwartym oknie Świat obca ziemia wskazuje swoją religię, a własna otwiera się jak zwykle.
	if shown_religion != "" and owner_of(province_id) != state.player_religion_id:
		emit_signal("religion_picked", owner_of(province_id))
		return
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

# Poseł jest w drodze, więc otwiera prowincję, przez którą idzie; na morzu tę, do której zmierza.
func _province_of(scene: MapScene) -> String:
	var here := _land_at(_people.position_of(scene)) if scene.kind == "missionary" and not _people.is_visiting(scene) else ""
	return scene.province_id if here == "" else here

func area_at(point: Vector2) -> String:
	return province_at(point)

func _area_name(id: String) -> String:
	var province: Province = _nodes[id].province
	if province.disaster == "":
		return province.display_name
	return "%s: %s, jeszcze %s" % [province.display_name, UIConstants.DISASTER_NAMES[province.disaster],
		UIConstants.turns_text(DisasterManager.new().turns_left(state, province))]

func _covers_people(point: Vector2) -> bool:
	return _town_at(point) != ""

func _focus_box(id: String) -> Rect2:
	return Rect2(MapGeometry.shared().town(id), Vector2.ZERO)

# ---------- widok ----------

func show_home() -> void:
	var box := Rect2()
	for id: String in _nodes:
		if owner_of(id) == state.player_religion_id:
			var land := MapGeometry.shared().bounds(id)
			box = box.merge(land) if box.has_area() else land
	if not box.has_area():
		show_whole_map()
		return
	var room := free_room()
	var usable := (room.size - Vector2.ONE * HOME_MARGIN * 2.0).max(Vector2.ONE)
	zoom = clampf(minf(usable.x / box.size.x, usable.y / box.size.y), min_zoom(), min_zoom() * MAX_ZOOM_RATIO * 0.5)
	_offset = box.get_center() - room.get_center() / zoom
	_apply_view()
	at_home = true

func _on_left_grew() -> void:
	if at_home and state != null:
		show_home()

func _ensure_home_view() -> void:
	if size.x > 0.0 and size.y > 0.0 and _view_owner != state.player_religion_id:
		_view_owner = state.player_religion_id
		show_home()

func _on_resized() -> void:
	if _view_owner == "" and not _nodes.is_empty():
		_ensure_home_view()
	else:
		super()

func _on_view_changed(_near: float) -> void:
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

func _on_visibility_changed() -> void:
	super()
	_update_pulse()

# ---------- budowa ----------

func _spawn_node(id: String) -> void:
	var node: ProvinceNode = ProvinceNodeScene.instantiate()
	_nodes_layer.add_child(node)
	node.place(MapGeometry.shared().town(id), zoom)
	node.pressed.connect(_select)
	node.get_node("%ClickArea").focus_entered.connect(reveal.bind(id))	# Tab nie trafia na niewidoczne miasto
	_nodes[id] = node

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
