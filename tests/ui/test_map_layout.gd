extends GutTest

# Prawdziwy układ gry: mapa na całe okno, a nad nią pasek, ostrzeżenia, okna zakładek i panel prowincji.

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
		var shell := await _shell(extent)
		assert_eq(_map.get_global_rect(), Rect2(Vector2.ZERO, extent))
		assert_false(_panel.visible)
		assert_false(_tab.get_node("%CloseButton").is_visible_in_tree())
		await _click(_town("egipt"))
		assert_eq(_panel.current_province_id, "egipt")
		assert_eq(_map.get_global_rect(), _tab.get_global_rect(), "panel nie zwęża mapy")
		assert_true(_tab.get_global_rect().grow(1.0).encloses(_panel.get_global_rect()))
		assert_lt(_town("egipt").x, _panel.get_global_rect().position.x, "wybrane miasto nie chowa się pod panelem")
		var close: Rect2 = _tab.get_node("%CloseButton").get_global_rect()
		assert_true(_panel.get_global_rect().encloses(close))
		var bar: Rect2 = shell.get_node("%TopBar").get_global_rect()
		assert_almost_eq(_panel.global_position.y, bar.end.y, 0.5, "panel zaczyna się pod paskiem")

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
		assert_false(_tab.get_node("%CloseButton").is_visible_in_tree(), way)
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
	assert_true(world.encloses(_map.free_room()), "po zamknięciu nie zostaje pusty pas")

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

func test_a_window_replaces_the_province_and_keeps_the_view() -> void:
	var shell := await _shell(Vector2i(1280, 720))
	var window: Control = shell.get_node("%GameWindow")
	await _click(_town("egipt"))
	var town := _town("egipt")
	shell.set_current_tab("faith")
	await _settle()
	assert_false(_panel.visible)
	assert_eq(_map.selected_id, "")
	assert_eq(_map.covered_right, window.size.x)
	assert_almost_eq(_town("egipt"), town, Vector2.ONE * 0.1, "okno nie przesuwa mapy")
	_map.show_home()
	await _click(_town("egipt"))
	assert_false(window.visible, "prowincja zastępuje okno")
	assert_eq(shell.get_node("%TabBar").current_tab, UITabBar.MAP)
	assert_eq(_panel.current_province_id, "egipt")
	assert_eq(_map.covered_right, _panel.size.x)

func test_a_window_lies_between_the_bar_and_the_edges() -> void:
	for extent: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(2560, 1440)]:
		var shell := await _shell(extent)
		var window: Control = shell.get_node("%GameWindow")
		for tab: String in UITabBar.TABS:
			shell.set_current_tab(tab)
			await _settle()
			var rect := window.get_global_rect()
			assert_almost_eq(rect.end, Vector2(extent), Vector2.ONE, tab)
			assert_almost_eq(rect.position.y, shell.get_node("%TopBar").get_global_rect().end.y, 0.5, tab)
			assert_almost_eq(rect.size.x, clampf(extent.x * 0.5, MainShell.WINDOW_MIN_WIDTH, MainShell.WINDOW_MAX_WIDTH), 0.5, tab)

func test_a_window_closes_with_the_button_escape_and_its_tab() -> void:
	var shell := await _shell(Vector2i(1280, 720))
	var window: Control = shell.get_node("%GameWindow")
	var tab_button: Button = shell.get_node("%TabBar").get_node("%WorldButton")
	for way: String in ["button", "escape", "tab"]:
		await _click(tab_button.get_global_rect().get_center())
		assert_true(window.visible, way)
		match way:
			"button":
				await _click(shell.get_node("%WindowCloseButton").get_global_rect().get_center())
			"escape":
				await _escape()
			"tab":
				await _click(tab_button.get_global_rect().get_center())
		assert_false(window.visible, way)
		assert_eq(_map.covered_right, 0.0, way)
		assert_true(tab_button.has_focus(), way)

# Tab z klawiatury prowadzi z paska do okna, a nie przez miasta na mapie.
func test_the_keyboard_goes_from_the_bar_to_the_window() -> void:
	var shell := await _shell(Vector2i(1280, 720))
	var end_turn: Button = shell.get_node("%Header").get_node("%EndTurnButton")
	shell.set_current_tab("faith")
	assert_eq(end_turn.find_next_valid_focus(), shell.get_node("%WindowCloseButton"))
	shell.set_current_tab(UITabBar.MAP)
	assert_ne(end_turn.find_next_valid_focus(), shell.get_node("%WindowCloseButton"))

func _key(code: Key, shift := false) -> Control:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.shift_pressed = shift
		event.pressed = down
		_tab.get_viewport().push_input(event, true)
	return _tab.get_viewport().gui_get_focus_owner()

# Wiara, Świat, Frakcje, Zakończ turę.
func _bar(shell: MainShell) -> Array[Control]:
	var row: Array[Control] = []
	for path: String in ["%FaithButton", "%WorldButton", "%FactionsButton"]:
		row.append(shell.get_node("%TabBar").get_node(path))
	row.append(shell.get_node("%Header").get_node("%EndTurnButton"))
	return row

# Tab od Wiary aż z powrotem do niej; oddaje odwiedzone kontrolki po kolei.
func _tab_round(shell: MainShell) -> Array[Control]:
	var first := _bar(shell)[0]
	first.grab_focus()
	var visited: Array[Control] = [first]
	for i in 200:
		var focused := _key(KEY_TAB)
		if focused == first:
			return visited
		visited.append(focused)
	fail_test("Tab nie wraca na Wiarę")
	return visited

func _assert_round(shell: MainShell, row: Array[Control], tab: String) -> void:
	var visited := _tab_round(shell)
	var close: Control = shell.get_node("%WindowCloseButton")
	assert_eq(visited.slice(0, row.size() + 1), row + [close], tab)
	var window: Control = shell.get_node("%GameWindow")
	for control: Control in visited.slice(row.size()):
		assert_true(window.is_ancestor_of(control), "%s: %s poza oknem" % [tab, control.get_path()])
	close.grab_focus()
	assert_eq(_key(KEY_TAB, true), row[-1], "%s: Shift+Tab z ×" % tab)

func test_tab_goes_round_the_bar_and_the_open_window() -> void:
	var shell := await _shell(Vector2i(1280, 720))
	for tab: String in UITabBar.TABS:
		shell.set_current_tab(tab)
		await _settle()
		_assert_round(shell, _bar(shell), tab)

func test_arrows_walk_the_bar_and_stop_at_its_ends() -> void:
	var shell := await _shell(Vector2i(1280, 720))
	var row := _bar(shell)
	for tab: String in [UITabBar.MAP, "faith", "world", "factions"]:
		shell.set_current_tab(tab)
		await _settle()
		row[0].grab_focus()
		for i: int in [1, 2, 3, 3]:
			assert_eq(_key(KEY_RIGHT), row[i], "%s: w prawo" % tab)
		for i: int in [2, 1, 0, 0]:
			assert_eq(_key(KEY_LEFT), row[i], "%s: w lewo" % tab)

# Po końcu gry „Zakończ turę” jest nieaktywny, a okna nadal można przeglądać.
func test_a_disabled_end_turn_does_not_cut_off_the_window() -> void:
	var shell := await _shell(Vector2i(1280, 720))
	var outcome := GameOutcome.new()
	outcome.winner_id = "islam"
	outcome.reason = "turn_limit"
	_tab.state.game_outcome = outcome
	shell.refresh()
	for child: Node in shell.get_children():
		if child is GameOverDialog:
			child.emit_signal("closed")
	assert_true(shell.is_end_turn_disabled())
	var row := _bar(shell).slice(0, 3)
	for tab: String in UITabBar.TABS:
		shell.set_current_tab(tab)
		await _settle()
		_assert_round(shell, row, tab)
	row[2].grab_focus()
	assert_eq(_key(KEY_RIGHT), row[2], "w prawo nie ma dokąd")

var _view_before: Array = []

func _wheel(at: Vector2) -> void:
	for button: MouseButton in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.button_index = button
		event.pressed = true
		_tab.get_viewport().push_input(event, true)
		assert_eq([_map.zoom, _map.to_view(Vector2.ZERO)], _view_before, "kółko %d w %s" % [button, at])

func test_clicks_and_wheel_on_a_window_and_the_bar_do_not_reach_the_map() -> void:
	var shell := await _shell(Vector2i(1280, 720))
	_map.zoom_at(_map.size * 0.5, 2.0)	# kółko ma miejsce w obie strony
	_view_before = [_map.zoom, _map.to_view(Vector2.ZERO)]
	watch_signals(_map)
	var bar_corner: Vector2 = shell.get_node("%TopBar").get_global_rect().position + Vector2(2, 2)
	_wheel(bar_corner)
	await _click(bar_corner)
	var scrolled := 0
	for tab: String in ["faith", "world", "factions"]:
		shell.set_current_tab(tab)
		await _settle()
		_view_before = [_map.zoom, _map.to_view(Vector2.ZERO)]	# okno Świat samo przesuwa mapę na wybraną religię
		for scroll: ScrollContainer in shell.get_node("%GameWindow").find_children("*", "ScrollContainer", true, false):
			if not scroll.is_visible_in_tree():
				continue
			for end: int in [0, 100000]:
				scroll.scroll_vertical = end
				await _settle()
				if scroll.scroll_vertical > 0:
					scrolled += 1
				_wheel(scroll.get_global_rect().get_center())
	assert_gt(scrolled, 0, "któraś lista da się przewinąć na koniec")
	var rect: Rect2 = shell.get_node("%GameWindow").get_global_rect()
	for at: Vector2 in [rect.position + Vector2(8, 8), rect.get_center(), rect.end - Vector2(60, 8)]:
		_wheel(at)
		await _click(at)
	assert_signal_not_emitted(_map, "province_selected")
	assert_signal_not_emitted(_map, "selection_cleared")
	assert_true(shell.get_node("%GameWindow").visible)

func test_an_alert_opens_the_threatened_province_and_the_rival() -> void:
	var shell := await _shell(Vector2i(1280, 720))
	shell.get_node("%AlertBar").emit_signal("province_requested", "egipt")
	await _settle()
	assert_eq(_panel.current_province_id, "egipt")
	assert_eq(_map.selected_id, "egipt")
	shell.get_node("%AlertBar").emit_signal("religion_requested", "islam")
	await _settle()
	assert_false(_panel.visible)
	assert_true(shell.get_node("%WorldTab").is_visible_in_tree())
	assert_eq(shell.get_node("%WorldTab").get_node("%ActionPanel").target_id, "islam")

func test_end_turn_keeps_the_window_open() -> void:
	var shell := await _shell(Vector2i(1280, 720))
	shell.set_current_tab("world")
	shell.get_node("%Header").get_node("%EndTurnButton").emit_signal("pressed")
	await _settle()
	assert_true(shell.get_node("%GameWindow").visible)
	assert_true(shell.get_node("%WorldTab").visible)

func _set_focus(shell: MainShell, usable: bool) -> void:
	for child: Node in shell.get_children():
		if child is Control:
			child.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED if usable else Control.FOCUS_BEHAVIOR_DISABLED

func test_escape_under_a_dialog_does_not_close_the_panel_or_the_window() -> void:
	var shell := await _shell(Vector2i(1280, 720))
	await _click(_town("egipt"))
	_set_focus(shell, false)	# tak robi MainShell pod okienkiem
	await _escape()
	assert_true(_panel.visible)
	_set_focus(shell, true)
	shell.set_current_tab("faith")
	_set_focus(shell, false)
	await _escape()
	assert_true(shell.get_node("%GameWindow").visible)

# Pod przyciskiem dyplomacji pojawia się okno Świat, a w nim akcje, które od razu kosztują.
func test_a_double_click_on_diplomacy_spends_nothing() -> void:
	var shell := await _shell(Vector2i(1280, 720), "western_christianity")
	var actions: ProvinceActions = _panel.get_node("%Actions")
	for id: String in ["anatolia", "persja", "egipt"]:
		_tab.open_province(id)
		await _settle()
		InputGuard.expire(actions)
		var prestige: int = _tab.state.get_player_religion().prestige
		var at: Vector2 = actions.get_node("%DiplomacyButton").get_global_rect().get_center()
		_press(at)
		InputGuard.hold(shell)
		_press(at)
		await _settle()
		assert_true(shell.get_node("%WorldTab").is_visible_in_tree(), id)
		assert_eq(_tab.state.get_player_religion().prestige, prestige, id)
		await InputGuard.wait_out(shell)
		assert_true(shell.get_node("%WindowCloseButton").has_focus(), "fokus idzie do okna, nie na mapę")
		shell.set_current_tab(UITabBar.MAP)

func _press(at: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		_tab.get_viewport().push_input(event, true)

func test_the_first_tab_key_stays_on_the_bar() -> void:
	var shell := await _shell(Vector2i(1280, 720))
	var focused := _tab.get_viewport().gui_get_focus_owner()
	assert_true(shell.get_node("%TopBar").is_ancestor_of(focused))
	assert_true(shell.get_node("%TopBar").is_ancestor_of(focused.find_next_valid_focus()))

func test_escape_leaves_the_focus_on_end_turn() -> void:
	var shell := await _shell(Vector2i(1280, 720))
	shell.set_current_tab("world")
	var button: Button = shell.get_node("%Header").get_node("%EndTurnButton")
	button.grab_focus()
	await _escape()
	assert_false(shell.get_node("%GameWindow").visible)
	assert_true(button.has_focus())

func test_a_selected_town_stays_clear_of_the_alerts() -> void:
	var shell := await _shell(Vector2i(1280, 720), "islam")
	var state: Node = _tab.state
	var player: Religion = state.get_player_religion()
	player.factions[0].tension = 90.0
	player.factions[0].display_name = "Plemienna Starszyzna z bardzo długą nazwą"
	state.province_graph.get_province("mezopotamia").pressure["zoroastrianism"] = 90.0
	state.get_religion("eastern_christianity").prestige = 100000
	state.victory_progress["eastern_christianity"] = {"prestige_hegemony_turns": 2}
	shell.refresh()
	await _settle()
	var alerts: AlertBar = shell.get_node("%AlertBar")
	for id: String in _map.province_ids():
		_tab.close_panel()	# bez panelu ostrzeżenia mają inny układ
		await _settle()
		_map.show_whole_map()
		_tab.open_province(id)
		await _settle()
		var town := Rect2(MapView.TOWN_HIT.position + _town(id), MapView.TOWN_HIT.size)
		assert_false(town.intersects(alerts.get_global_rect()), id)
		_tab.close_panel()
		assert_lte(_map.to_view(Vector2.ZERO).y, shell.get_node("%TopBar").size.y + 0.5, "%s: pusty pas nad mapą" % id)
		_tab.open_province(id)
		await _settle()
	assert_gt(alerts.size.y, 60.0, "ostrzeżenia zajmują kilka wierszy, inaczej test sprawdza mało")

func test_a_double_click_on_threatened_provinces_shows_the_first() -> void:
	var shell := await _shell(Vector2i(1280, 720), "islam")
	for id: String in ["lewant", "persja"]:
		var province: Province = _tab.state.province_graph.get_province(id)
		province.owner = "islam"
		province.pressure["zoroastrianism"] = 90.0
	shell.refresh()
	await _settle()
	var alerts: AlertBar = shell.get_node("%AlertBar")
	watch_signals(alerts)
	var at: Vector2 = alerts.get_node("%ThreatAlert").get_global_rect().get_center()
	_press(at)
	InputGuard.hold(shell)
	_press(at)
	assert_signal_emit_count(alerts, "province_requested", 1)
	await InputGuard.wait_out(shell)
	assert_true(alerts.get_node("%ThreatAlert").has_focus(), "następny Enter pokazuje kolejną")

func test_the_shortcuts_in_faith_guard_the_click_and_move_the_focus() -> void:
	var shell := await _shell(Vector2i(1280, 720))
	for row: Array in [["world", "%WindowCloseButton"], ["map", "%TabBar/%FaithButton"]]:
		shell.set_current_tab("faith")
		shell.get_node("%FaithTab").emit_signal("tab_requested", row[0])
		InputGuard.hold(shell)
		await InputGuard.wait_out(shell)
		assert_eq(shell.get_node("%TabBar").current_tab, row[0])
		assert_true(shell.get_node(row[1]).has_focus(), row[0])

# Ostrzeżenia rosną przy otwartej prowincji, np. po End Turn: zasłonięte miasto zjeżdża pod nie.
func test_alerts_that_grow_do_not_cover_the_selected_town() -> void:
	for id: String in ["nowogrod", "persepolis"]:
		var shell := await _shell(Vector2i(1280, 720), "islam")
		var state: Node = _tab.state
		_map.show_whole_map()
		_tab.open_province(id)
		await _settle()
		var before := _town(id)
		var player: Religion = state.get_player_religion()
		player.factions[0].tension = 90.0
		player.factions[0].display_name = "Plemienna Starszyzna z bardzo długą nazwą"
		state.province_graph.get_province("mezopotamia").pressure["zoroastrianism"] = 90.0
		state.get_religion("eastern_christianity").prestige = 100000
		state.victory_progress["eastern_christianity"] = {"prestige_hegemony_turns": 2}
		shell.refresh()
		await _settle()
		var town := Rect2(MapView.TOWN_HIT.position + _town(id), MapView.TOWN_HIT.size)
		var shown := 0
		for name_: String in ["%FactionAlert", "%ThreatAlert", "%RivalVictory", "%OwnVictory"]:
			var chip: Control = shell.get_node("%AlertBar").get_node(name_)
			if chip.is_visible_in_tree():
				shown += 1
				assert_false(town.intersects(chip.get_global_rect()), "%s pod %s" % [id, name_])
		assert_gt(shown, 2, "bez ostrzeżeń test niczego nie sprawdza")
		if id == "persepolis":
			assert_almost_eq(_town(id), before, Vector2.ONE * 0.1, "niższe miasto zostaje na miejscu")

# Zakres przejścia symboli zależy od wysokości paska, więc mierzy się go w prawdziwej powłoce.
func test_wheel_and_buttons_never_stop_between_symbol_sets() -> void:
	var homes := {}
	await _shell(Vector2i(1280, 720))
	for id: String in _map.province_ids():
		homes[_map.owner_of(id)] = id
	assert_eq(homes.size(), 7)
	for religion_id: String in homes:	# każda religia zaczyna z innym przybliżeniem
		var shell := await _shell(Vector2i(1280, 720), religion_id)
		var far: Node2D = _map.get_node("%FarSymbols")
		var near: Node2D = _map.get_node("%NearSymbols")
		var closest := func() -> void: _map.zoom_at(_map.free_room().get_center(), 100.0)
		for view: String in ["mapa", "okno", "prowincja"]:
			match view:
				"okno":
					shell.set_current_tab("faith")
				"prowincja":
					shell.set_current_tab(UITabBar.MAP)
					_tab.open_province(homes[religion_id])
			await _settle()
			for step: float in [MapView.WHEEL_STEP, MapView.ZOOM_STEP]:
				for start: Callable in [_map.show_home, _map.show_whole_map, closest]:
					for factor: float in [step, 1.0 / step]:
						start.call()
						for i in 16:
							_map.zoom_at(_map.free_room().get_center(), factor)
							assert_false(far.visible and near.visible,
								"%s, %s, krok %.2f, %.3f widoku całej mapy" % [religion_id, view, factor, _map.zoom / _map.min_zoom()])

func test_the_game_starts_with_the_view_of_my_lands() -> void:
	await _shell(Vector2i(1280, 720))
	var zoom := _map.zoom
	var offset := _map._offset
	_map.show_home()
	assert_eq(_map.zoom, zoom)
	assert_eq(_map._offset, offset)

# Okno Świat i mapa wskazują tę samą religię; obca ziemia ją zmienia, własna otwiera prowincję.
func test_the_world_window_and_the_map_choose_the_same_religion() -> void:
	var shell := await _shell(Vector2i(1280, 720))
	var panel: ActionPanel = shell.get_node("%WorldTab").get_node("%ActionPanel")
	assert_true(_map.religion_outline.is_empty())
	_map.reveal("arkona")
	shell.set_current_tab("world")
	await _settle()
	var towns := _map._nodes.keys().filter(func(id: String) -> bool: return _map.owner_of(id) == panel.target_id)
	assert_true(towns.any(func(id: String) -> bool: return _map.free_room().has_point(_town(id) - _map.global_position)),
		"otwarcie okna pokazuje ziemie wybranej religii")
	shell.get_node("%WorldTab").preselect_religion("western_christianity")
	assert_eq(_map.shown_religion, "western_christianity")
	assert_false(_map.religion_outline.is_empty())
	_map.reveal("konstantynopol")
	await _click(_town("konstantynopol"))
	assert_eq(panel.target_id, "eastern_christianity")
	assert_eq(_map.shown_religion, "eastern_christianity")
	assert_true(shell.get_node("%WorldTab").get_node("%RelationList")._items["eastern_christianity"].is_selected)
	assert_true(shell.get_node("%GameWindow").visible)
	assert_false(_panel.visible, "prowincja się nie otwiera")
	assert_eq(_map.selected_id, "")
	_map.reveal("egipt")
	await _click(_town("egipt"))
	assert_true(_panel.visible, "własna ziemia otwiera prowincję")
	assert_eq(_map.shown_religion, "", "okno Świat się zamknęło")
	assert_true(_map.religion_outline.is_empty())
	_map.reveal("rzym")
	await _click(_town("rzym"))
	assert_eq(_panel.current_province_id, "rzym", "bez okna Świat obca prowincja otwiera się jak zwykle")

func test_the_outline_follows_the_owners_and_only_the_world_window_shows_it() -> void:
	var shell := await _shell(Vector2i(1280, 720))
	shell.set_current_tab("faith")
	assert_true(_map.religion_outline.is_empty())
	shell.set_current_tab("world")
	shell.get_node("%WorldTab").preselect_religion("western_christianity")
	var before := _map.religion_outline.duplicate()
	shell.refresh()
	assert_eq(_map.religion_outline, before)
	_tab.state.province_graph.get_province("rzym").owner = "islam"
	shell.refresh()
	assert_ne(_map.religion_outline, before)
	for province: Province in _tab.state.province_graph.provinces_with_owner("western_christianity"):
		province.owner = "islam"
	shell.refresh()
	assert_true(_map.religion_outline.is_empty(), "religia bez ziem")

func test_the_map_moves_only_to_lands_out_of_sight() -> void:
	var shell := await _shell(Vector2i(1280, 720), "western_christianity")
	var world: WorldTab = shell.get_node("%WorldTab")
	_map.zoom_at(_map.size * 0.5, 2.0)
	shell.set_current_tab("world")
	await _settle()
	for id: String in ["islam", "slavic_paganism", "coptic_christianity"]:
		world.get_node("%RelationList")._items[id].pressed.emit()
		var towns: Array = _map.province_ids().filter(func(p: String) -> bool: return _map.owner_of(p) == id)
		assert_true(towns.any(func(p: String) -> bool: return _map.free_room().has_point(_town(p) - _map.global_position)), id)
	var seen := _map._offset
	world.get_node("%RelationList")._items["coptic_christianity"].pressed.emit()
	assert_eq(_map._offset, seen)

func test_the_map_stands_when_a_town_is_in_sight_but_not_under_the_alerts() -> void:
	var shell := await _shell(Vector2i(1280, 720))
	shell.set_current_tab("world")
	await _settle()
	_map.zoom_at(_map.size * 0.5, 3.0)
	_map.alerts_height = 90.0
	var place := func(at: Vector2) -> void:
		_map.pan(at - _map.to_view(MapGeometry.shared().town("mezopotamia")))
		assert_almost_eq(_map.to_view(MapGeometry.shared().town("mezopotamia")), at, Vector2.ONE, "miasto stoi tam, gdzie zakłada test")
	place.call(Vector2(40, 400))	# przy samym brzegu, ale widoczne
	var before := _map._offset
	shell.get_node("%WorldTab").preselect_religion(_map.owner_of("mezopotamia"))
	assert_eq(_map._offset, before, "widoczne miasto nie przesuwa mapy")
	place.call(Vector2(300, _map.covered_top + 30.0))
	shell.get_node("%WorldTab").preselect_religion(_map.owner_of("mezopotamia"))
	assert_gt(_map.to_view(MapGeometry.shared().town("mezopotamia")).y, _map.covered_top + _map.alerts_height, "miasto wyjeżdża spod ostrzeżeń")

func test_going_to_diplomacy_keeps_the_province_in_sight() -> void:
	var shell := await _shell(Vector2i(1280, 720))
	shell.get_node("%WorldTab").preselect_religion("islam")
	_map.zoom_at(_map.size * 0.5, 2.0)
	_tab.open_province("tracja")
	await _settle()
	_map.reveal("tracja")
	_tab.emit_signal("navigate_to_diplomacy", "eastern_christianity")
	await _settle()
	assert_eq(_map.shown_religion, "eastern_christianity")
	assert_true(_map.free_room().has_point(_town("tracja") - _map.global_position), "mapa nie idzie najpierw do islamu")
