extends GutTest

# Zakładka Mapa w prawdziwym układzie okna: mapa na całą szerokość, panel wysuwany nad nią.

const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const InputGuard := preload("res://tests/ui/input_guard.gd")

var _tab: MapTab
var _map: MapView
var _panel: ProvinceDetailPanel

func _settle() -> void:
	for i in 4:
		await get_tree().process_frame

func _shell(extent: Vector2i, player_id := "coptic_christianity") -> MainShell:
	var viewport := SubViewport.new()
	viewport.size = extent
	add_child_autofree(viewport)
	var state := GameStateScript.new()
	add_child_autofree(state)
	state.initialize(player_id, ReligionLoader.load_from_file("res://data/religions_historical.json"),
		ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json"))
	var shell: MainShell = MainShellScene.instantiate()
	viewport.add_child(shell)
	shell.bind_state(state)
	shell.set_current_tab("map")
	await _settle()
	_tab = shell.get_node("%MapTab")
	_map = _tab.get_node("%MapView")
	_panel = _tab.get_node("%DetailPanel")
	return shell

func _click(at: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		_tab.get_viewport().push_input(event, true)
	await _settle()

func _escape() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	_tab.get_viewport().push_input(event, true)
	await _settle()

func _town(id: String) -> Vector2:
	return _map.global_position + _map.to_view(MapGeometry.shared().town(id))

func test_the_map_fills_the_tab_and_the_panel_slides_over_it() -> void:
	for extent: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 900)]:
		await _shell(extent)
		assert_eq(_map.get_global_rect(), _tab.get_global_rect())
		assert_false(_panel.visible)
		assert_false(_tab.get_node("%CloseButton").visible)
		await _click(_town("egipt"))
		assert_eq(_panel.current_province_id, "egipt")
		assert_eq(_map.get_global_rect(), _tab.get_global_rect(), "panel nie zwęża mapy")
		assert_true(_tab.get_global_rect().grow(1.0).encloses(_panel.get_global_rect()))
		assert_lt(_town("egipt").x, _panel.get_global_rect().position.x, "wybrane miasto nie chowa się pod panelem")
		var close: Rect2 = _tab.get_node("%CloseButton").get_global_rect()
		assert_false(close.intersects(_panel.get_global_rect()))

func test_the_panel_closes_with_the_button_escape_and_the_sea() -> void:
	await _shell(Vector2i(1280, 720))
	for way: String in ["button", "escape", "sea"]:
		await _click(_town("egipt"))
		assert_true(_panel.visible, way)
		match way:
			"button":
				await _click(_tab.get_node("%CloseButton").get_global_rect().get_center())
			"escape":
				await _escape()
			"sea":
				_map.show_whole_map()
				await _click(_map.global_position + _map.to_view(Vector2(200, 600)))
		assert_false(_panel.visible, way)
		assert_false(_tab.get_node("%CloseButton").visible, way)
		assert_eq(_map.selected_id, "", way)
		assert_eq(_map.covered_right, 0.0, way)

func test_every_selected_town_stays_clear_of_the_panel_on_the_whole_map() -> void:
	await _shell(Vector2i(1280, 720))
	for id: String in _map.province_ids():
		_map.show_whole_map()
		_map.get_node_for_id(id).get_node("%ClickArea").emit_signal("pressed")
		await get_tree().process_frame
		var town := Rect2(MapView.TOWN_HIT.position + _town(id), MapView.TOWN_HIT.size)
		assert_lt(town.end.x, _panel.get_global_rect().position.x, id)
		assert_false(town.intersects(_tab.get_node("%CloseButton").get_global_rect()), "%s pod ×" % id)
	_tab.get_node("%MapView").get_node_for_id("persepolis").get_node("%ClickArea").emit_signal("pressed")
	_map.show_whole_map()
	assert_lt(_town("persepolis").x, _panel.get_global_rect().position.x, "Cała mapa przy otwartym panelu")
	_tab.close_panel()
	var world := Rect2(_map.to_view(Vector2.ZERO), MapGeometry.shared().size * _map.zoom).grow(0.5)
	assert_true(world.encloses(Rect2(Vector2.ZERO, _map.size)), "po zamknięciu nie zostaje pusty pas")

func test_narrowing_the_window_keeps_the_selected_town_clear_of_the_panel() -> void:
	await _shell(Vector2i(1720, 720))
	await _click(_town("mezopotamia"))
	_map.pan(Vector2(_panel.get_global_rect().position.x - MapView.FOCUS_MARGIN - _town("mezopotamia").x, 0))
	assert_gt(_town("mezopotamia").x, 1280.0 - _panel.size.x, "bez tego test niczego nie sprawdza")
	(_tab.get_viewport() as SubViewport).size = Vector2i(1280, 720)
	await _settle()
	assert_true(_panel.visible)
	assert_lt(_town("mezopotamia").x, _panel.get_global_rect().position.x)

func test_a_double_click_keeps_the_panel_open_when_the_map_moves() -> void:
	await _shell(Vector2i(1280, 720), "islam")
	_map.get_node("%HomeButton").emit_signal("pressed")
	var at := _town("konstantynopol")
	for double: bool in [false, true]:
		for down: bool in [true, false]:
			var event := InputEventMouseButton.new()
			event.position = at
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = down
			event.double_click = double and down
			_tab.get_viewport().push_input(event, true)
		await _settle()
	assert_gt(_town("konstantynopol").distance_to(at), MapView.TOWN_HIT.size.x, "mapa przesunęła się po pierwszym kliknięciu")
	assert_true(_panel.visible)
	assert_eq(_panel.current_province_id, "konstantynopol")

func test_opening_the_panel_guards_the_actions_against_a_double_click() -> void:
	await _shell(Vector2i(1280, 720))
	await _click(_town("jerozolima"))
	var actions: ProvinceActions = _panel.get_node("%Actions")
	InputGuard.prolong(actions)
	watch_signals(actions)
	_tab.state.get_player_religion().prestige = 1000
	for name_: String in ["%WarButton", "%MissionButton", "%PreachButton", "%DiplomacyButton"]:
		actions.get_node(name_).emit_signal("pressed")
	assert_false(actions.get_node("%CBPicker").visible)
	for signal_name: String in ["missionaries_sent", "preachers_sent", "navigate_to_diplomacy"]:
		assert_signal_not_emitted(actions, signal_name)

func test_clicks_and_wheel_on_the_panel_do_not_reach_the_map() -> void:
	await _shell(Vector2i(1280, 720))
	await _click(_town("egipt"))
	var zoom := _map.zoom
	var at := _panel.get_global_rect().end - Vector2(60, 40)
	var wheel := InputEventMouseButton.new()
	wheel.position = at
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	_tab.get_viewport().push_input(wheel, true)
	await _click(at)
	assert_eq(_map.zoom, zoom)
	assert_eq(_panel.current_province_id, "egipt")

func test_changing_the_tab_keeps_the_view_and_the_selection() -> void:
	var shell := await _shell(Vector2i(1280, 720))
	await _click(_town("egipt"))
	var town := _town("egipt")
	assert_eq(_map.selected_id, "egipt")
	shell.set_current_tab("faith")
	shell.set_current_tab("map")
	shell.refresh()
	await _settle()
	assert_almost_eq(_town("egipt"), town, Vector2.ONE * 0.1)
	assert_eq(_panel.current_province_id, "egipt")
	assert_eq(_map.selected_id, "egipt")
	assert_true(_map.get_node_for_id("egipt").is_selected)

func test_escape_under_a_dialog_does_not_close_the_panel() -> void:
	var shell := await _shell(Vector2i(1280, 720))
	await _click(_town("egipt"))
	shell.get_node("VBox").focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED	# tak robi MainShell pod okienkiem
	await _escape()
	assert_true(_panel.visible)
