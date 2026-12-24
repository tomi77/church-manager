extends GutTest

const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")

func _settle() -> void:
	for i in range(4):
		await get_tree().process_frame

func _click(viewport: SubViewport, button: Button) -> void:
	var center := button.get_global_transform() * (button.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = center
	viewport.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = center
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		viewport.push_input(event, true)
	await _settle()

func _assert_layout(map: MapView, graph: ProvinceGraph) -> void:
	var area := map.get_global_rect()
	var bounds := Rect2()
	var rectangles: Array[Rect2] = []
	for province: Province in graph.all_provinces():
		var tile := map.get_node_for_id(province.id)
		var rect := tile.get_global_rect()
		assert_true(area.encloses(rect.grow(1.0)), province.id + ": cały kafelek z obrysem w mapie")
		for previous in rectangles:
			assert_false(rect.grow(1.0).intersects(previous), province.id + ": brak nakładania")
		bounds = rect if rectangles.is_empty() else bounds.merge(rect)
		rectangles.append(rect)
		var label: Label = tile.get_node("%NameLabel")
		assert_eq(label.get_visible_line_count(), label.get_line_count(), province.id + ": pełna nazwa")
		assert_true(Rect2(Vector2.ZERO, tile.size).encloses(Rect2(label.position, label.size)), province.id + ": etykieta w kafelku")
		var transform := tile.get_global_transform()
		assert_almost_eq(transform.x.length(), transform.y.length(), 0.001, "Jednakowa skala osi")
		assert_gte(label.get_theme_font_size("font_size") * transform.x.length(), 10.0, "Czytelny rozmiar tekstu")
	assert_almost_eq(bounds.get_center().x, area.get_center().x, 0.1, "Mapa wycentrowana w poziomie")
	assert_almost_eq(bounds.get_center().y, area.get_center().y, 0.1, "Mapa wycentrowana w pionie")

func test_map_fits_and_receives_clicks_after_panel_toggle_and_resize():
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.disable_3d = true
	add_child_autofree(viewport)
	var state := GameStateScript.new()
	add_child_autofree(state)
	state.initialize("coptic_christianity", ReligionLoader.load_from_file("res://data/religions_historical.json"), ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json"))
	var shell: MainShell = MainShellScene.instantiate()
	viewport.add_child(shell)
	shell.bind_state(state)
	shell.set_current_tab("map")
	await _settle()
	var tab: MapTab = shell.get_node("%MapTab")
	var map: MapView = tab.get_node("%MapView")
	var panel: ProvinceDetailPanel = tab.get_node("%DetailPanel")
	for extent in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1280, 720)]:
		viewport.size = extent
		await _settle()
		for show_panel in [false, true]:
			panel.visible = show_panel
			await _settle()
			_assert_layout(map, state.province_graph)
			assert_true(tab.get_global_rect().encloses(map.get_global_rect()), "Mapa w dostępnym obszarze")
			assert_eq(map.find_children("*", "ScrollBar", true, false).size(), 0, "Brak pasków przewijania mapy")
			for id in ["aleksandria", "persja", "persepolis", "morawy", "italia_polnocna", "tracja"]:
				await _click(viewport, map.get_node_for_id(id).get_node("%ClickArea"))
				assert_eq(panel.current_province_id, id, "Trafienie po przeskalowaniu: " + id)
				assert_true(map.get_node_for_id(id).is_selected)
			_assert_layout(map, state.province_graph)
			shell.refresh()
			await _settle()
			_assert_layout(map, state.province_graph)
