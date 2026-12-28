extends GutTest

const MapViewScene := preload("res://scenes/ui/map/MapView.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const EAST := "eastern_christianity"

func _make_state(player_id: String = "islam") -> Node:
	var gs: Node = GameStateScript.new()
	add_child_autofree(gs)
	gs.initialize(player_id, ReligionLoader.load_from_file("res://data/religions_historical.json"),
		ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json"))
	return gs

func _view(state: Node, extent := Vector2(1232, 578)) -> MapView:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(extent)
	add_child_autofree(viewport)
	var map: MapView = MapViewScene.instantiate()
	viewport.add_child(map)
	map.bind_state(state)
	await get_tree().process_frame
	await get_tree().process_frame
	return map

func _town(map: MapView, id: String) -> Vector2:
	return map.to_view(MapGeometry.shared().town(id))

func _button(map: MapView, at: Vector2, down: bool, index := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = index
	event.pressed = down
	map.get_viewport().push_input(event, true)

func _move(map: MapView, at: Vector2, relative := Vector2.ZERO) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.relative = relative
	map.get_viewport().push_input(event, true)

func _key(map: MapView, code: Key, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	map.get_viewport().push_input(event, true)

func _click(map: MapView, at: Vector2) -> void:
	_move(map, at)
	_button(map, at, true)
	_button(map, at, false)

# ---------- prowincje ----------

func test_view_shows_26_provinces() -> void:
	assert_eq((await _view(_make_state())).get_node_count(), 26)

func test_a_click_on_land_or_town_selects_the_province() -> void:
	var map := await _view(_make_state())
	watch_signals(map)
	_click(map, _town(map, "mezopotamia"))
	assert_signal_emitted_with_parameters(map, "province_selected", ["mezopotamia"])
	assert_true(map.get_node_for_id("mezopotamia").is_selected)
	var land := _town(map, "lewant") + Vector2(0, 40)	# poza rysunkiem miasta
	assert_eq(map.province_at(land), "lewant")
	_click(map, land)
	assert_signal_emitted_with_parameters(map, "province_selected", ["lewant"])
	assert_false(map.get_node_for_id("mezopotamia").is_selected)

func test_the_keyboard_can_select_a_town() -> void:
	var map := await _view(_make_state())
	watch_signals(map)
	map.get_node_for_id("mekka").get_node("%ClickArea").grab_focus()
	for down: bool in [true, false]:
		_key(map, KEY_ENTER, down)
	assert_signal_emitted_with_parameters(map, "province_selected", ["mekka"])

func test_a_click_on_the_sea_clears_only_an_existing_selection() -> void:
	var map := await _view(_make_state())
	map.show_whole_map()
	var sea := map.to_view(Vector2(200, 600))
	watch_signals(map)
	_click(map, sea)
	assert_signal_not_emitted(map, "selection_cleared")
	map.set_selected_id("mekka")
	_click(map, sea)
	assert_signal_emitted(map, "selection_cleared")

func test_dragging_moves_the_map_and_selects_nothing() -> void:
	var map := await _view(_make_state())
	watch_signals(map)
	var from := _town(map, "mezopotamia")
	_button(map, from, true)
	_move(map, from + Vector2(4, 0), Vector2(4, 0))
	assert_almost_eq(_town(map, "mezopotamia"), from, Vector2.ONE * 0.01, "drżenie ręki to nie przeciąganie")
	_move(map, from + Vector2(-50, 0), Vector2(-54, 0))
	_move(map, from + Vector2(-80, 0), Vector2(-30, 0))
	_button(map, from + Vector2(-80, 0), false)
	assert_almost_eq(_town(map, "mezopotamia"), from + Vector2(-80, 0), Vector2.ONE * 0.1)
	assert_signal_not_emitted(map, "province_selected")

func test_hover_marks_the_province_under_the_cursor() -> void:
	var map := await _view(_make_state())
	map.get_viewport().notification(Node.NOTIFICATION_VP_MOUSE_ENTER)	# bez tego osobny viewport nie śledzi kursora
	_move(map, _town(map, "mezopotamia"))
	assert_eq(map.hovered_id, "mezopotamia")
	assert_eq(map._get_tooltip(_town(map, "mezopotamia")), "Mezopotamia")

func test_hover_redraws_only_the_hover_layer() -> void:
	var map := await _view(_make_state())
	map.get_viewport().notification(Node.NOTIFICATION_VP_MOUSE_ENTER)
	await get_tree().process_frame
	var drawn := {}
	for part: String in ["Fill", "Hover"]:
		var layer := map.get_node_or_null("%" + part)
		if layer != null:
			layer.draw.connect(func() -> void: drawn[part] = true)
	_move(map, _town(map, "mezopotamia"))
	await get_tree().process_frame
	assert_eq(drawn.keys(), ["Hover"])

# ---------- widok ----------

func test_zoom_keeps_the_point_under_the_cursor() -> void:
	var map := await _view(_make_state())
	var at := _town(map, "mezopotamia")
	var before := map.zoom
	_button(map, at, true, MOUSE_BUTTON_WHEEL_UP)
	assert_gt(map.zoom, before)
	assert_almost_eq(_town(map, "mezopotamia"), at, Vector2.ONE * 0.1)
	_button(map, at, true, MOUSE_BUTTON_WHEEL_DOWN)
	assert_almost_eq(map.zoom, before, 0.001, "kółko w dół oddala")

func test_trackpad_gestures_zoom_and_pan() -> void:
	var map := await _view(_make_state())
	var at := _town(map, "mezopotamia")
	var before := map.zoom
	var pinch := InputEventMagnifyGesture.new()
	pinch.position = at
	pinch.factor = 1.3
	map.get_viewport().push_input(pinch, true)
	assert_almost_eq(map.zoom, before * 1.3, 0.001)
	assert_almost_eq(_town(map, "mezopotamia"), at, Vector2.ONE * 0.1)
	var swipe := InputEventPanGesture.new()
	swipe.position = at
	swipe.delta = Vector2(2, 1)
	map.get_viewport().push_input(swipe, true)
	assert_lt(_town(map, "mezopotamia").x, at.x)
	assert_lt(_town(map, "mezopotamia").y, at.y)

func test_zoom_and_pan_stay_within_the_map() -> void:
	for extent: Vector2 in [Vector2(1232, 578), Vector2(1552, 758), Vector2(500, 900)]:
		var map := await _view(_make_state(), extent)
		for factor: float in [0.001, 1000.0]:
			map.zoom_at(Vector2(10, 10), factor)
			for by: Vector2 in [Vector2(1e6, 1e6), Vector2(-1e6, -1e6)]:
				map.pan(by)
				var world := Rect2(map.to_view(Vector2.ZERO), MapGeometry.shared().size * map.zoom).grow(0.5)
				assert_true(world.encloses(Rect2(Vector2.ZERO, map.size)), "%s ×%s" % [extent, factor])
		assert_almost_eq(map.zoom / map.min_zoom(), MapView.MAX_ZOOM_RATIO, 0.01)

func test_the_game_starts_at_the_players_provinces() -> void:
	for player_id: String in UIConstants.MAP_COLORS:
		var state := _make_state(player_id)
		var map := await _view(state)
		for p: Province in state.province_graph.provinces_with_owner(player_id):
			assert_true(Rect2(Vector2.ZERO, map.size).has_point(_town(map, p.id)), p.id)
		assert_gt(map.zoom, map.min_zoom() * 1.1, "%s: to nie widok całej mapy" % player_id)

func test_refresh_and_resize_keep_the_view() -> void:
	var map := await _view(_make_state())
	map.zoom_at(Vector2(300, 200), 1.7)
	var town := _town(map, "mekka")
	map.refresh()
	assert_eq(_town(map, "mekka"), town)
	var zoom := map.zoom
	map.size += Vector2(10, 0)
	assert_eq(map.zoom, zoom)
	map.show_whole_map()
	map.size = Vector2(1600, 900)
	assert_almost_eq(map.zoom, map.min_zoom(), 0.001)
	var world := Rect2(map.to_view(Vector2.ZERO), MapGeometry.shared().size * map.zoom).grow(0.5)
	assert_true(world.encloses(Rect2(Vector2.ZERO, map.size)), "większe okno nie odsłania pustki")
	map.size = Vector2(900, 500)
	map.reveal("mekka")
	watch_signals(map)
	_click(map, _town(map, "mekka"))
	assert_signal_emitted_with_parameters(map, "province_selected", ["mekka"])

func test_reveal_moves_a_covered_town_out_of_the_panel() -> void:
	var map := await _view(_make_state())
	map.covered_right = 330.0
	map.pan(Vector2(map.size.x - 100.0, 200) - _town(map, "mezopotamia"))
	map.reveal("mezopotamia")
	assert_lte(_town(map, "mezopotamia").x, map.size.x - 330.0)

func test_the_focused_town_is_always_on_screen() -> void:
	var map := await _view(_make_state())
	map.zoom_at(Vector2.ZERO, 1000.0)
	for id: String in ["jemen", "nowogrod", "karthago"]:
		map.get_node_for_id(id).get_node("%ClickArea").grab_focus()
		assert_true(Rect2(Vector2.ZERO, map.size).has_point(_town(map, id)), id)

func test_leaving_the_tab_ends_dragging() -> void:
	var map := await _view(_make_state())
	var from := _town(map, "mezopotamia")
	_button(map, from, true)
	_move(map, from + Vector2(-50, 0), Vector2(-50, 0))
	map.hide()
	map.show()
	var town := _town(map, "mezopotamia")
	_move(map, from + Vector2(-90, 0), Vector2(-40, 0))
	assert_eq(_town(map, "mezopotamia"), town)

func test_buttons_and_keys_change_the_view() -> void:
	var map := await _view(_make_state())
	var home := map.zoom
	map.get_node("%WholeMapButton").emit_signal("pressed")
	assert_almost_eq(map.zoom, map.min_zoom(), 0.001)
	map.get_node("%ZoomInButton").emit_signal("pressed")
	assert_almost_eq(map.zoom, map.min_zoom() * MapView.ZOOM_STEP, 0.001)
	map.get_node("%ZoomOutButton").emit_signal("pressed")
	assert_almost_eq(map.zoom, map.min_zoom(), 0.001)
	map.get_node("%HomeButton").emit_signal("pressed")
	assert_almost_eq(map.zoom, home, 0.001)
	map.grab_focus()
	map.show_whole_map()
	map.zoom_at(map.size * 0.5, 3.0)
	var steps := {KEY_RIGHT: Vector2.LEFT, KEY_LEFT: Vector2.RIGHT, KEY_DOWN: Vector2.UP, KEY_UP: Vector2.DOWN}
	for code: Key in steps:
		var town := _town(map, "mezopotamia")
		_key(map, code)
		assert_almost_eq(_town(map, "mezopotamia"), town + steps[code] * MapView.PAN_STEP, Vector2.ONE * 0.1)
	var zoom := map.zoom
	_key(map, KEY_EQUAL)
	assert_almost_eq(map.zoom, zoom * MapView.ZOOM_STEP, 0.001)
	_key(map, KEY_MINUS)
	assert_almost_eq(map.zoom, zoom, 0.001)

func test_zoom_keys_work_while_a_map_button_has_focus() -> void:
	var map := await _view(_make_state())
	map.show_whole_map()
	var button: Button = map.get_node("%ZoomInButton")
	_click(map, button.get_global_rect().get_center())
	assert_eq(map.get_viewport().gui_get_focus_owner(), button)
	var zoom := map.zoom
	assert_almost_eq(zoom, map.min_zoom() * MapView.ZOOM_STEP, 0.001)
	_key(map, KEY_EQUAL)
	assert_almost_eq(map.zoom, zoom * MapView.ZOOM_STEP, 0.001, "dokładnie jeden krok")
	_key(map, KEY_MINUS)
	assert_almost_eq(map.zoom, zoom, 0.001)
	map.grab_focus()
	_key(map, KEY_EQUAL)
	assert_almost_eq(map.zoom, zoom * MapView.ZOOM_STEP, 0.001, "fokus na mapie też daje jeden krok")

func test_closer_view_shows_the_denser_terrain() -> void:
	var map := await _view(_make_state())
	map.show_whole_map()
	assert_true(map.get_node("%FarSymbols").visible)
	assert_false(map.get_node("%NearSymbols").visible)
	map.zoom_at(map.size * 0.5, 4.0)
	assert_false(map.get_node("%FarSymbols").visible)
	assert_true(map.get_node("%NearSymbols").visible)

func test_wheel_and_buttons_never_stop_between_symbol_sets() -> void:
	var state := _make_state()
	var map := await _view(state)
	var owners := {}
	for id: String in map.province_ids():
		owners[map.owner_of(id)] = true
	assert_eq(owners.size(), 7)
	for religion_id: String in owners:	# każda religia zaczyna z innym przybliżeniem
		state.player_religion_id = religion_id
		for step: float in [MapView.WHEEL_STEP, MapView.ZOOM_STEP]:
			for start: Callable in [map.show_home, map.show_whole_map]:
				for factor: float in [step, 1.0 / step]:
					start.call()
					for i in 16:
						map.zoom_at(map.size * 0.5, factor)
						assert_false(map.get_node("%FarSymbols").visible and map.get_node("%NearSymbols").visible,
							"%s, krok %.2f, %.3f widoku całej mapy" % [religion_id, factor, map.zoom / map.min_zoom()])

func test_the_selected_town_is_drawn_over_its_neighbours() -> void:
	var map := await _view(_make_state())
	var order := map.get_node("%NodesLayer").get_children()
	map.set_selected_id("lewant")
	for id: String in map.province_ids():	# sąsiedzi rysują się przed warstwą miast, wybrane po niej
		assert_eq(map.get_node_for_id(id).show_behind_parent, id != "lewant", id)
	assert_eq(map.get_node("%NodesLayer").get_children(), order, "kolejność fokusu")
	map.set_selected_id("")
	assert_true(map.get_node_for_id("lewant").show_behind_parent)

func test_visible_names_do_not_overlap_and_the_selected_one_stays() -> void:
	var map := await _view(_make_state())
	map.show_whole_map()
	map.set_selected_id("gnieszno")
	assert_true(map.get_node_for_id("gnieszno").name_visible)
	var shown: Array[Rect2] = []
	for id: String in map.province_ids():
		var node := map.get_node_for_id(id)
		if node.name_visible:
			var rect := node.name_rect()
			rect.position += _town(map, id)
			assert_false(shown.any(func(o: Rect2) -> bool: return o.intersects(rect)), id)
			shown.append(rect)
	assert_gt(shown.size(), 10)
	var label: Label = map.get_node_for_id("mekka").get_node("%NameLabel")
	assert_gte(label.get_theme_font_size("font_size"), 11)

func test_the_players_name_wins_over_an_alphabetically_earlier_one() -> void:
	var state := _make_state()
	var map := await _view(state, Vector2(800, 390))	# nazwy Abisynii i Jemenu nachodzą tu na siebie
	map.show_whole_map()
	var names: Array[Rect2] = []
	for id: String in ["abisynia", "jemen"]:
		var rect := map.get_node_for_id(id).name_rect()
		rect.position += _town(map, id)
		names.append(rect)
	assert_true(names[0].intersects(names[1]), "bez tego test niczego nie sprawdza")
	for p: Province in state.province_graph.provinces_with_owner("islam"):
		p.change_owner(EAST)
	map.refresh()
	assert_true(map.get_node_for_id("abisynia").name_visible)
	assert_false(map.get_node_for_id("jemen").name_visible)
	state.province_graph.get_province("jemen").change_owner("islam")
	map.refresh()
	assert_true(map.get_node_for_id("jemen").name_visible)
	assert_false(map.get_node_for_id("abisynia").name_visible)

# ---------- oznaczenia ----------

func test_occupation_names_the_occupier_and_ends_with_the_war() -> void:
	var state := _make_state()
	var war := War.new()
	war.attacker_id = "islam"
	war.defender_id = EAST
	war.state = "BATTLING"
	war.contested_provinces = ["lewant", "mezopotamia"]	# własna ziemia napastnika to wpis nieaktualny
	state.active_wars.append(war)
	var map := await _view(state)
	assert_eq(map.occupier_of("lewant"), "islam")
	assert_eq(map.occupier_of("mezopotamia"), "")
	war.contested_provinces.clear()
	war.counter_provinces = ["mezopotamia"]
	map.refresh()
	assert_eq(map.occupier_of("lewant"), "")
	assert_eq(map.occupier_of("mezopotamia"), EAST)
	war.state = "ENDED"
	map.refresh()
	assert_eq(map.occupier_of("mezopotamia"), "")

func test_threat_comes_from_the_strongest_foreign_pressure() -> void:
	var state := _make_state()
	var province: Province = state.province_graph.get_province("egipt")
	province.pressure = {"coptic_christianity": 99.0, EAST: 70.0, "islam": 90.0}
	var map := await _view(state)
	assert_eq(map.threat_level("egipt"), "alert")
	assert_eq(map.threat_of("egipt"), "islam")

func test_the_threat_ring_starts_behind_the_selection_ring() -> void:
	for line_scale: float in [0.2, 1.0, 2.25]:
		var threat_edge := MapProvinceLayer.threat_inset(line_scale) - MapProvinceLayer.THREAT_WIDTH * 0.5 * line_scale
		assert_gte(threat_edge + 0.001, MapProvinceLayer.SELECTED_WIDTH * 0.5 * line_scale)
	var map := await _view(_make_state())
	map.show_whole_map()
	for id: String in map.province_ids():
		var inset := MapProvinceLayer.threat_inset(map.get_node("%Marks").line_scale)
		assert_gt(MapGeometry.shared().inset(id, inset).size(), 0, "%s: obwódka mieści się z daleka" % id)

func test_a_new_owner_changes_the_town_after_refresh() -> void:
	var state := _make_state()
	var map := await _view(state)
	state.province_graph.get_province("lewant").change_owner("islam")
	await get_tree().process_frame
	var drawn := {}
	var parts := {"ziemia": map.get_node("%Fill"), "miasto": map.get_node_for_id("lewant")}
	for part: String in parts:
		parts[part].draw.connect(func() -> void: drawn[part] = true)
	map.refresh()
	await get_tree().process_frame
	assert_eq(map.owner_of("lewant"), "islam")
	assert_eq(drawn.size(), 2, "ziemia i miasto rysują się od nowa: %s" % drawn)

# Górny pasek gry leży nad mapą: niczego ważnego pod nim nie ma, a mapa sięga do krawędzi okna.
func test_a_covered_top_keeps_the_map_in_the_free_room() -> void:
	var state := _make_state()
	var map := await _view(state, Vector2(1280, 720))
	var zoom := map.min_zoom()
	map.covered_top = 50.0
	assert_lt(map.min_zoom(), zoom)
	map.show_whole_map()
	assert_almost_eq(map.to_view(MapGeometry.shared().size * 0.5), Vector2(640, 385), Vector2.ONE)
	for id: String in map.province_ids():
		for way: float in [1.0, -1.0]:
			map.zoom_at(map.size * 0.5, 100.0)
			map.pan(Vector2.ONE * 100000.0 * way)
			map.reveal(id)
			var room := map.free_room().grow(0.5 - MapCanvas.FOCUS_MARGIN)
			assert_true(room.has_point(_town(map, id)), id)
	map.pan(Vector2(100000, 100000))
	assert_almost_eq(map.to_view(Vector2.ZERO), Vector2(0, 50), Vector2.ONE * 0.1, "brzeg mapy kończy się pod paskiem")

# Przyciski i klawisze przybliżają to, co widać na środku wolnego miejsca, a nie pod oknem.
func test_zoom_buttons_and_keys_keep_the_middle_of_the_free_room() -> void:
	var map := await _view(_make_state(), Vector2(1280, 720))
	map.covered_top = 50.0
	map.covered_right = 620.0
	map.show_whole_map()
	map.zoom_at(map.free_room().get_center(), 3.0)
	map.grab_focus()
	var middle := map.free_room().get_center()
	var steps: Array[Callable] = [
		func() -> void: map.get_node("%ZoomInButton").emit_signal("pressed"),
		func() -> void: map.get_node("%ZoomOutButton").emit_signal("pressed"),
		func() -> void: _key(map, KEY_EQUAL),
		func() -> void: _key(map, KEY_MINUS),
	]
	for i in steps.size():
		var at := map.to_map(middle)
		var zoom := map.zoom
		steps[i].call()
		assert_ne(map.zoom, zoom, "krok %d" % i)
		assert_almost_eq(map.to_view(at), middle, Vector2.ONE * 0.1, "krok %d" % i)
