extends GutTest

const DefenseScene := preload("res://scenes/ui/map/DefenseActions.tscn")
const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const InputGuard := preload("res://tests/ui/input_guard.gd")
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const COPTS := "coptic_christianity"

# Gracz: chrześcijaństwo wschodnie; zachód wywiera presję na Kartaginę.
func _state(pressure: float) -> Node:
	var gs: Node = GameStateScript.new()
	add_child_autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(EAST, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	graph.get_province("karthago").pressure[WEST] = pressure
	return gs

func _panel(state: Node, province_id: String = "karthago") -> DefenseActions:
	var panel: DefenseActions = DefenseScene.instantiate()
	add_child_autofree(panel)
	panel.bind(state, province_id)
	return panel

func _info(state: Node) -> String:
	return _panel(state).get_node("%InfoLabel").text

func _settle() -> void:
	for i in range(4):
		await get_tree().process_frame

# Powłoka w osobnym viewporcie, żeby prawdziwe kliknięcia i klawisze przechodziły przez GUI.
func _viewport_shell(state: Node, height: int = 720) -> MainShell:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, height)
	viewport.disable_3d = true
	add_child_autofree(viewport)
	var shell: MainShell = MainShellScene.instantiate()
	shell.state = state
	viewport.add_child(shell)
	shell.bind_state(state)
	shell.set_current_tab("map")
	await _settle()
	return shell

func _detail(shell: MainShell) -> ProvinceDetailPanel:
	return shell.get_node("%MapTab").get_node("%DetailPanel")

func _select(shell: MainShell, province_id: String) -> DefenseActions:
	shell.get_node("%MapTab").get_node("%MapView").get_node_for_id(province_id).get_node("%ClickArea").emit_signal("pressed")
	await _settle()
	return _detail(shell).get_node("%Defense")

# Blokada reakcji po otwarciu panelu.
func _wait_out_the_guard() -> void:
	await get_tree().create_timer(ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC / 1000.0 + 0.1).timeout

# frames = 0: bez klatek, żeby test zdążył przytrzymać blokadę, zanim minie.
func _click_at(viewport: Viewport, position: Vector2, frames: int = 4) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	viewport.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		viewport.push_input(event, true)
	for i in range(frames):
		await get_tree().process_frame

func _push_key(viewport: Viewport, keycode: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = down
		viewport.push_input(event, true)

func _key(viewport: Viewport, keycode: Key) -> void:
	_push_key(viewport, keycode)
	await _settle()

func _center(control: Control) -> Vector2:
	return control.get_global_rect().get_center()

func test_hidden_without_a_threat_and_on_foreign_provinces() -> void:
	assert_false(_panel(_state(50.0)).visible)
	assert_true(_panel(_state(51.0)).visible)
	var state := _state(51.0)
	state.province_graph.get_province("egipt").pressure[EAST] = 80.0
	assert_false(_panel(state, "egipt").visible)

func test_warning_shows_the_threat_the_countdown_and_angered_factions() -> void:
	var state := _state(90.0)
	var info: Label = _panel(state).get_node("%InfoLabel")
	var west_name: String = state.get_religion(WEST).display_name
	assert_string_contains(info.text, "%s: presja 90." % west_name)
	assert_string_contains(info.text, "Nawrócenie za 3 tury")
	var preview := DoctrineManager.new().preview_shift(state.get_player_religion(), "C", PreacherManager.DIALOG_AXIS_C)
	assert_string_contains(info.text, UIConstants.angered_text(preview))
	state.province_graph.get_province("karthago").pressure[WEST] = 70.0
	assert_false(_panel(state).get_node("%InfoLabel").text.contains("Nawrócenie za"))

func test_suppress_mentions_a_mission_only_when_the_threat_has_one() -> void:
	var tension := "napięcie militarne rośnie o %d" % int(PreacherManager.SUPPRESS_TENSION)
	var state := _state(80.0)
	assert_string_contains(_info(state), tension)
	assert_false(_info(state).contains("przerywa misję"), "brak misji")
	assert_true(PreacherManager.new().dispatch(state, WEST, "karthago"))
	assert_string_contains(_info(state), "Stłum przerywa misję")
	state.province_graph.get_province("karthago").pressure[COPTS] = 90.0
	assert_string_contains(_info(state), "Obcy kaznodzieje")
	assert_false(_info(state).contains("przerywa misję"), "misja innej religii niż zagrożenie")

func test_last_province_has_no_countdown() -> void:
	var state := _state(90.0)
	for province: Province in state.province_graph.provinces_with_owner(EAST):
		if province.id != "karthago":
			province.change_owner(COPTS)
	assert_string_contains(_info(state), "ostatnia prowincja")
	assert_false(_info(state).contains("Nawrócenie za"))

func test_foreign_preachers_are_visible_before_the_warning() -> void:
	var state := _state(20.0)
	assert_true(PreacherManager.new().dispatch(state, WEST, "karthago"))
	var panel := _panel(state)
	assert_true(panel.visible)
	assert_string_contains(panel.get_node("%InfoLabel").text, "jeszcze przez 6 tur")
	assert_false(panel.get_node("%SuppressButton").visible)
	# Własna misja w prowincji, którą gracz w międzyczasie przejął.
	state.get_player_religion().prestige = 100
	assert_true(PreacherManager.new().dispatch(state, EAST, "egipt"))
	state.province_graph.get_province("egipt").change_owner(EAST)
	assert_false(_panel(state, "egipt").visible, "własna misja to nie obcy kaznodzieje")

func test_buttons_react_and_signal() -> void:
	for row: Array in [["%SuppressButton", 85, 35.0], ["%DialogButton", 95, 50.0], ["%IgnoreButton", 100, 60.0]]:
		var state := _state(60.0)
		state.get_player_religion().prestige = 100
		var panel := _panel(state)
		watch_signals(panel)
		panel.get_node(row[0]).emit_signal("pressed")
		assert_signal_emitted_with_parameters(panel, "reacted", ["karthago"])
		assert_eq(state.get_player_religion().prestige, row[1], row[0])
		assert_eq(state.province_graph.get_province("karthago").get_pressure(WEST), row[2], row[0])

func test_refusals_have_visible_reasons() -> void:
	var state := _state(80.0)
	state.get_player_religion().prestige = 5
	var panel := _panel(state)
	assert_true(panel.get_node("%SuppressButton").disabled)
	assert_false(panel.get_node("%DialogButton").disabled)
	assert_eq(panel.get_node("%ReasonLabel").text, "Za mało prestiżu na: Stłum.")
	panel.get_node("%DialogButton").emit_signal("pressed")
	assert_true(panel.get_node("%DialogButton").disabled)
	assert_eq(panel.get_node("%ReasonLabel").text, "W tej turze już reagowano w tej prowincji.")
	assert_false(panel.get_node("%IgnoreButton").visible, "po reakcji nie ma czego wyciszać")

func test_muting_hides_only_the_mute_button() -> void:
	var state := _state(80.0)
	state.get_player_religion().prestige = 100
	var panel := _panel(state)
	assert_eq(panel.get_node("%IgnoreButton").text, "Wycisz ostrzeżenie")
	panel.get_node("%IgnoreButton").emit_signal("pressed")
	assert_false(panel.get_node("%IgnoreButton").visible)
	assert_false(panel.get_node("%SuppressButton").disabled, "bronić się nadal można")

func test_reaction_from_the_map_refreshes_the_shell_and_fits_1280x720() -> void:
	var state := _state(80.0)
	state.get_player_religion().prestige = 100
	var shell: MainShell = MainShellScene.instantiate()
	shell.state = state
	add_child_autofree(shell)
	shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
	shell.size = Vector2(1280, 720)
	shell.bind_state(state)
	shell.set_current_tab("map")
	await get_tree().process_frame
	shell.get_node("%MapTab").get_node("%MapView").get_node_for_id("karthago").get_node("%ClickArea").emit_signal("pressed")
	await get_tree().process_frame
	await get_tree().process_frame
	var defense: DefenseActions = shell.get_node("%MapTab").get_node("%DetailPanel").get_node("%Defense")
	for button_name: String in ["%SuppressButton", "%DialogButton", "%IgnoreButton"]:
		var rect: Rect2 = defense.get_node(button_name).get_global_rect()
		assert_true(Rect2(0, 0, 1280, 720).encloses(rect), "%s: %s" % [button_name, rect])
	var alert: Button = shell.get_node("%AlertBar").get_node("%ThreatAlert")
	assert_string_ends_with(alert.text, ": 1")
	await _wait_out_the_guard()
	defense.get_node("%IgnoreButton").emit_signal("pressed")
	assert_false(alert.visible, "reakcja odświeża całą powłokę")

# Najdłuższe opisy: misja i odliczanie. Opis z kosztami nie może być ucięty przez przewijany panel.
func test_warning_and_buttons_are_not_clipped_and_do_not_widen_the_panel() -> void:
	for pressure: float in [80.0, 90.0]:
		var state := _state(50.0)
		state.get_player_religion().prestige = 5
		var shell := await _viewport_shell(state)
		await _select(shell, "karthago")
		var width := _detail(shell).size.x
		assert_true(PreacherManager.new().dispatch(state, WEST, "karthago"))
		state.province_graph.get_province("karthago").pressure[WEST] = pressure
		var defense := await _select(shell, "karthago")
		assert_eq(_detail(shell).size.x, width, "presja %d" % pressure)
		var area: Rect2 = _detail(shell).get_node("%Scroll").get_global_rect().grow(1.0)
		for node_name: String in ["%InfoLabel", "%SuppressButton", "%DialogButton", "%IgnoreButton"]:
			var node: Control = defense.get_node(node_name)
			if node.visible:
				assert_true(area.encloses(node.get_global_rect()),
					"%d %s: %s poza %s" % [pressure, node_name, node.get_global_rect(), area])

# Przewinięcie z poprzedniej prowincji mogłoby ukryć opis nad przyciskami.
func test_selecting_a_province_scrolls_the_panel_to_the_top() -> void:
	var state := _state(80.0)
	var shell := await _viewport_shell(state, 320)
	await _select(shell, "tracja")
	var scroll: ScrollContainer = _detail(shell).get_node("%Scroll")
	scroll.scroll_vertical = 100000
	await _settle()
	assert_gt(scroll.scroll_vertical, 0, "przypadek wymaga przewinięcia")
	await _select(shell, "karthago")
	assert_gt(scroll.get_v_scroll_bar().max_value, scroll.get_v_scroll_bar().page, "ten panel też się przewija")
	assert_eq(scroll.scroll_vertical, 0)

# Pierwsze kliknięcie dwukliku w mapę otwiera panel, a płatna reakcja może wtedy wylądować pod kursorem.
func test_reaction_waits_after_the_panel_opens() -> void:
	var state := _state(20.0)
	state.player_religion_id = "zoroastrianism"
	state.get_player_religion().prestige = 100
	var province: Province = state.province_graph.get_province("persja")
	province.pressure[EAST] = 80.0
	var shell := await _viewport_shell(state)
	var tab: MapTab = shell.get_node("%MapTab")
	var map: MapView = tab.get_node("%MapView")
	var defense: DefenseActions = _detail(shell).get_node("%Defense")
	# Miasto trafia dokładnie tam, gdzie otwarty panel ma płatną reakcję.
	await _select(shell, "persja")
	var position: Vector2 = defense.get_node("%SuppressButton").get_global_rect().get_center()
	tab.close_panel()
	map.zoom_at(map.size * 0.5, 2.0)
	map.pan(position - map.global_position - map.to_view(MapGeometry.shared().town("persja")))
	await _settle()
	assert_eq(map.province_at(position - map.global_position), "persja")
	await _click_at(shell.get_viewport(), position, 0)
	InputGuard.prolong(defense)
	await _settle()
	assert_true(defense.get_node("%SuppressButton").get_global_rect().has_point(position),
		"test ma sens tylko, gdy pod kursorem jest płatna reakcja")
	await _click_at(shell.get_viewport(), position)
	assert_eq(state.get_player_religion().prestige, 100)
	assert_eq(province.last_reaction_turn, Province.new().last_reaction_turn)
	# Darmowe „Wycisz ostrzeżenie” też czeka: dwuklik nie może zgasić ostrzeżenia.
	defense.get_node("%IgnoreButton").emit_signal("pressed")
	assert_eq(province.ignored_threats.size(), 0)
	InputGuard.expire(defense)
	await _click_at(shell.get_viewport(), position)
	assert_eq(province.last_reaction_turn, state.current_turn, "blokada mija")

# Po reakcji przyciski przeskakują (albo pojawia się darmowe „Wycisz ostrzeżenie”), więc drugie kliknięcie
# dwukliku nie może trafić w nic.
func test_double_click_after_a_reaction_hits_nothing() -> void:
	for row: Array in [["%SuppressButton", 80.0, 85, 0], ["%DialogButton", 90.0, 95, 0], ["%IgnoreButton", 80.0, 100, 1]]:
		var state := _state(20.0)
		assert_true(PreacherManager.new().dispatch(state, WEST, "karthago"))
		state.province_graph.get_province("karthago").pressure[WEST] = row[1]
		state.get_player_religion().prestige = 100
		var province: Province = state.province_graph.get_province("karthago")
		var shell := await _viewport_shell(state)
		var defense := await _select(shell, "karthago")
		await _wait_out_the_guard()
		var position := _center(defense.get_node(row[0]))
		await _click_at(shell.get_viewport(), position, 0)
		InputGuard.hold(shell)
		await _settle()
		assert_eq(state.get_player_religion().prestige, row[2], row[0])
		assert_eq(province.ignored_threats.size(), row[3], row[0])
		await _click_at(shell.get_viewport(), position)
		# Niezależnie od układu: także w przycisk, który mógłby wylądować pod kursorem.
		for button_name: String in ["%SuppressButton", "%DialogButton", "%IgnoreButton"]:
			var button: Button = defense.get_node(button_name)
			if button.is_visible_in_tree():
				await _click_at(shell.get_viewport(), _center(button))
		await _click_at(shell.get_viewport(), _center(shell.get_node("%TabBar").get_node("%WorldButton")))
		assert_eq(state.get_player_religion().prestige, row[2], row[0])
		assert_eq(province.ignored_threats.size(), row[3], row[0])
		assert_eq(shell.get_node("%TabBar").current_tab, "map", row[0])
		assert_eq(state.current_turn, 1, row[0])
		await InputGuard.wait_out(shell)
		await _click_at(shell.get_viewport(), _center(shell.get_node("%TabBar").get_node("%WorldButton")))
		assert_eq(shell.get_node("%TabBar").current_tab, "world", "blokada mija")

func test_double_enter_after_a_reaction_does_nothing_more() -> void:
	for row: Array in [["%SuppressButton", 80.0, 85, 0], ["%DialogButton", 90.0, 95, 0], ["%IgnoreButton", 80.0, 100, 1]]:
		var state := _state(row[1])
		state.get_player_religion().prestige = 100
		var province: Province = state.province_graph.get_province("karthago")
		var shell := await _viewport_shell(state)
		var defense := await _select(shell, "karthago")
		await _wait_out_the_guard()
		defense.get_node(row[0]).grab_focus()
		_push_key(shell.get_viewport(), KEY_ENTER)
		InputGuard.hold(shell)
		await _settle()
		assert_eq(state.get_player_religion().prestige, row[2], row[0])
		assert_null(shell.get_viewport().gui_get_focus_owner(), row[0])
		# W czasie blokady żaden przycisk reakcji nie przyjmie fokusu.
		for button_name: String in ["%SuppressButton", "%DialogButton", "%IgnoreButton"]:
			assert_eq(defense.get_node(button_name).get_focus_mode_with_override(), Control.FOCUS_NONE, button_name)
		await _key(shell.get_viewport(), KEY_ENTER)
		assert_eq(state.get_player_religion().prestige, row[2], row[0])
		assert_eq(province.ignored_threats.size(), row[3], row[0])
		assert_eq(shell.get_node("%TabBar").current_tab, "map", row[0])
		assert_eq(state.current_turn, 1, row[0])
