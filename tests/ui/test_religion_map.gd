extends GutTest

const ReligionMapScene := preload("res://scenes/ui/map/ReligionMap.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const EXTENT := Vector2(1232, 602)	# miejsce mapy na ekranie wyboru w oknie 1280×720

func _make_state() -> Node:
	var gs: Node = GameStateScript.new()
	add_child_autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("", ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	return gs

func _view(extent := EXTENT) -> ReligionMap:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(extent)
	add_child_autofree(viewport)
	var map: ReligionMap = ReligionMapScene.instantiate()
	viewport.add_child(map)
	map.bind_state(_make_state())
	await get_tree().process_frame
	await get_tree().process_frame
	return map

func _click(map: ReligionMap, at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		map.get_viewport().push_input(event, true)

func _town(map: ReligionMap, id: String) -> Vector2:
	return map.to_view(MapGeometry.shared().town(id))

func _land_size(polygon: PackedVector2Array) -> float:
	return absf(MapGeometry.signed_area(polygon))

# ---------- ziemie ----------

func test_each_religions_land_is_one_area_without_inner_borders() -> void:
	var map := await _view()
	assert_eq(map.area_ids().size(), 7)
	for id: String in map.area_ids():
		var provinces := 0.0
		for province: Province in map.state.province_graph.provinces_with_owner(id):
			for polygon in MapGeometry.shared().polygons(province.id):
				provinces += _land_size(polygon)
		var joined := 0.0
		for polygon in map.polygons(id):
			joined += _land_size(polygon)
		assert_almost_eq(joined, provinces, provinces * 0.001, id)
	# Duże osobne kawałki to tylko ziemie rozdzielone morzem albo obcą prowincją.
	var pieces := {}
	for id: String in map.area_ids():
		pieces[id] = map.polygons(id).filter(func(polygon: PackedVector2Array) -> bool: return _land_size(polygon) > 5000.0).size()
	assert_eq(pieces, {"islam": 1, "western_christianity": 1, "eastern_christianity": 3, "zoroastrianism": 1,
		"coptic_christianity": 1, "arabian_paganism": 1, "slavic_paganism": 1})

func test_a_late_state_still_draws_the_map() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(EXTENT)
	add_child_autofree(viewport)
	var map: ReligionMap = ReligionMapScene.instantiate()
	viewport.add_child(map)
	await get_tree().process_frame
	await get_tree().process_frame
	watch_signals(map.get_node("%Fill"))
	map.bind_state(_make_state())
	await get_tree().process_frame
	assert_signal_emitted(map.get_node("%Fill"), "draw")

func test_joining_does_not_depend_on_the_order() -> void:
	var squares: Array[PackedVector2Array] = []
	for x: float in [0.0, 20.0, 10.0]:	# środkowy łączy dwa, które leżały osobno
		squares.append(PackedVector2Array([Vector2(x, 0), Vector2(x + 10, 0), Vector2(x + 10, 10), Vector2(x, 10)]))
	for i in 3:
		var joined := MapGeometry.join(squares)
		assert_eq(joined.size(), 1)
		assert_almost_eq(_land_size(joined[0]), 300.0, 0.1)
		squares.append(squares.pop_front())
	assert_eq(MapGeometry.join([squares[0], squares[1]] as Array[PackedVector2Array]).size() +
		MapGeometry.join([squares[1], squares[2]] as Array[PackedVector2Array]).size() +
		MapGeometry.join([squares[0], squares[2]] as Array[PackedVector2Array]).size(), 4, "osobne zostają osobne")

func test_the_preview_draws_no_occupation_or_threat() -> void:
	var map := await _view()
	for id: String in map.area_ids():
		assert_eq(map.owner_of(id), id)
		assert_eq(map.occupier_of(id), "")
		assert_eq(map.threat_level(id), "none")
		assert_gt(map.inset(id).size(), 0)

# ---------- wybór ----------

func test_a_click_on_any_province_or_name_selects_the_religion() -> void:
	var map := await _view()
	watch_signals(map)
	var count := 0
	for province: Province in map.state.province_graph.all_provinces():
		var at := _town(map, province.id)
		if not Rect2(Vector2.ZERO, map.size).has_point(at) or map._name_at(at) not in ["", province.owner]:
			continue
		_click(map, at)
		count += 1
		assert_eq(map.selected_id, province.owner, province.id)
		assert_signal_emit_count(map, "religion_selected", count)
	assert_gt(count, 20)
	for id: String in map.area_ids():
		_click(map, map.name_rect(id).get_center())
		assert_signal_emitted_with_parameters(map, "religion_selected", [id])

func test_a_click_on_a_boat_at_sea_selects_its_religion() -> void:
	var map := await _view()
	var people: MapPeopleLayer = map.get_node("%People")
	var boats := people.scenes.filter(func(scene: MapScene) -> bool: return scene.kind == "boat")
	assert_gt(boats.size(), 0)
	var at := map.to_view(people.position_of(boats[0]))
	assert_eq(MapGeometry.shared().province_at(map.to_map(at)), "", "łódź jest na morzu")
	_click(map, at)
	assert_eq(map.selected_id, boats[0].religion_id)

func test_selecting_redraws_the_ring_and_land_is_coloured_stronger_than_in_game() -> void:
	var map := await _view()
	await get_tree().process_frame
	watch_signals(map.get_node("%Marks"))
	map.set_selected_id("islam")
	await get_tree().process_frame
	assert_signal_emitted(map.get_node("%Marks"), "draw")
	var game: MapView = autofree(MapView.new())
	assert_gt(map.fill_alpha, game.fill_alpha)

func test_a_click_on_the_sea_clears_only_an_existing_selection() -> void:
	var map := await _view()
	watch_signals(map)
	var sea := map.to_view(Vector2(200, 600))
	_click(map, sea)
	assert_signal_not_emitted(map, "selection_cleared")
	_click(map, _town(map, "egipt"))
	_click(map, sea)
	assert_signal_emitted(map, "selection_cleared")

func test_hover_marks_the_whole_religion() -> void:
	var map := await _view()
	map.get_viewport().notification(Node.NOTIFICATION_VP_MOUSE_ENTER)	# bez tego osobny viewport nie śledzi kursora
	var event := InputEventMouseMotion.new()
	event.position = _town(map, "libia")
	map.get_viewport().push_input(event, true)
	assert_eq(map.hovered_id, "eastern_christianity")
	assert_eq(map._get_tooltip(map.name_rect("islam").get_center()), "Islam")

func test_the_keyboard_reaches_every_religion() -> void:
	var map := await _view()
	watch_signals(map)
	map.grab_focus()
	var reached := {}
	for i in map.area_ids().size():
		map.get_viewport().gui_get_focus_owner().find_next_valid_focus().grab_focus()
		for down: bool in [true, false]:
			var event := InputEventKey.new()
			event.keycode = KEY_ENTER
			event.pressed = down
			map.get_viewport().push_input(event, true)
		reached[map.selected_id] = true
		assert_eq(map.hovered_id, map.selected_id, "fokus podświetla ziemie")
	assert_eq(reached.size(), 7)
	assert_signal_emit_count(map, "religion_selected", 7)

# ---------- widok ----------

func test_it_starts_with_all_names_visible_and_apart() -> void:
	for extent: Vector2 in [EXTENT, Vector2(1552, 782)]:
		var map := await _view(extent)
		assert_almost_eq(map.zoom, map.min_zoom(), 0.001)
		var taken: Array[Rect2] = []
		for id: String in map.area_ids():
			var rect := map.name_rect(id)
			assert_true(Rect2(Vector2.ZERO, extent).encloses(rect), id)
			assert_false(taken.any(func(other: Rect2) -> bool: return other.intersects(rect)), id)
			assert_eq(map._owners.get(MapGeometry.shared().province_at(ReligionMap.NAME_AT[id])), id, "nazwa stoi na swojej ziemi")
			taken.append(rect)
	assert_eq(ReligionMap.NAME_AT.size(), 7)

func test_a_focused_name_is_brought_into_view() -> void:
	var map := await _view()
	map.zoom_at(Vector2.ZERO, 4.0)
	assert_false(Rect2(Vector2.ZERO, map.size).intersects(map.name_rect("islam")))
	map._names["islam"].grab_focus()
	assert_true(Rect2(Vector2.ZERO, map.size).encloses(map.name_rect("islam")))

func test_resizing_keeps_the_whole_map_or_the_chosen_zoom() -> void:
	var map := await _view()
	for extent: Vector2 in [Vector2(1232, 842), Vector2(1672, 602), EXTENT]:
		map.size = extent
		assert_almost_eq(map.zoom, map.min_zoom(), 0.001, str(extent))
	map.zoom_at(map.size * 0.5, 3.0)
	var zoom := map.zoom
	map.size = Vector2(1232, 700)
	assert_almost_eq(map.zoom, zoom, 0.001, "własne przybliżenie zostaje")

func test_names_keep_their_size_on_screen() -> void:
	var map := await _view()
	var before := map.name_rect("islam").size
	map.zoom_at(map.to_view(ReligionMap.NAME_AT["islam"]), 4.0)
	assert_eq(map.name_rect("islam").size, before)
	var button: Button = map._names["islam"]
	assert_almost_eq(button.scale.x * map.zoom, 1.0, 0.001)
	assert_almost_eq(button.get_global_rect().position, map.name_rect("islam").position, Vector2.ONE * 0.5)

func test_people_are_seen_from_afar_and_more_of_them_up_close() -> void:
	var map := await _view()
	var people: MapPeopleLayer = map.get_node("%People")
	var far := people.scenes
	var provinces := {}
	for scene in far:
		assert_true(scene.is_peaceful() and people.is_shown(scene))
		assert_false(provinces.has(scene.province_id), scene.province_id)
		provinces[scene.province_id] = true
		for id: String in map.area_ids():
			assert_false(map.name_rect(id).has_point(map.to_view(scene.at)), "%s pod nazwą" % scene.description)
	assert_gt(far.size(), 15)
	map.zoom_at(map.size * 0.5, 4.0)
	assert_gt(people.scenes.size(), far.size() * 2)
	map.show_whole_map()
	assert_eq(people.scenes, far)

func test_the_chosen_land_is_visible_beside_the_card() -> void:
	var map := await _view()
	for ratio: float in [1.0, 1.6]:
		for id: String in map.area_ids():
			map.covered_right = 0.0
			map.show_whole_map()
			map.zoom_at(Vector2.ZERO, ratio)
			map.covered_right = 330.0
			map.reveal(id)
			var name_ := map.name_rect(id)
			assert_true(name_.position.x >= 0.0 and name_.end.x <= map.size.x - 330.0, "%s ×%s" % [id, ratio])

func test_the_game_only_button_is_hidden() -> void:
	var map := await _view()
	assert_false(map.get_node("%HomeButton").visible)
	assert_true(map.get_node("%AnimationsButton").visible)
