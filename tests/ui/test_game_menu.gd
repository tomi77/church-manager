extends GutTest

# Menu gry (spec 26): Esc i „☰”, potwierdzenie, powrót na ekran startowy.

const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const InputGuard := preload("res://tests/ui/input_guard.gd")

# Prawdziwa powłoka, tylko bez zmiany sceny i bez zamykania programu.
class QuietShell extends MainShell:
	var starts: int = 0
	var quits: int = 0

	func _open_start_screen() -> void:
		starts += 1

	func _quit_game() -> void:
		quits += 1

var _shell: QuietShell
var _state: Node

func before_each() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	add_child_autofree(viewport)
	_state = GameStateScript.new()
	add_child_autofree(_state)
	_state.initialize("islam", ReligionLoader.load_from_file("res://data/religions_historical.json"),
		ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json"))
	var scene: Control = MainShellScene.instantiate()
	scene.set_script(QuietShell)
	_shell = scene
	viewport.add_child(_shell)
	_shell.bind_state(_state)
	await _settle()

func _settle() -> void:
	for i in 4:
		await get_tree().process_frame

func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		_shell.get_viewport().push_input(event, true)

func _click(button: Control) -> void:
	_click_at(button.get_global_rect().get_center())

func _click_at(at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		_shell.get_viewport().push_input(event, true)

func _bar_button(name_: String) -> Button:
	return _shell.get_node("%Header").get_node("%" + name_)

func _button(name_: String) -> Button:
	return _shell._menu.get_node("%" + name_)

func _focused() -> Control:
	return _shell.get_viewport().gui_get_focus_owner()

func _open() -> void:
	_click(_bar_button("GameMenuButton"))
	await _settle()

# Klika przycisk menu i czeka, aż nowa treść okienka przyjmie kliknięcia.
func _ask(name_: String) -> void:
	_click(_button(name_))
	await InputGuard.wait_out(_shell)

func test_the_bar_button_opens_the_menu_with_resume_focused() -> void:
	await _open()
	assert_not_null(_shell._menu)
	assert_eq(_focused(), _button("ResumeButton"))
	assert_false(_button("CancelButton").is_visible_in_tree())

func test_escape_first_closes_what_is_open_and_then_shows_the_menu() -> void:
	var map_tab: MapTab = _shell.get_node("%MapTab")
	_shell.set_current_tab("faith")
	_key(KEY_ESCAPE)
	assert_false(_shell.get_node("%GameWindow").visible)
	assert_null(_shell._menu)
	map_tab.open_province("mekka")
	_key(KEY_ESCAPE)
	assert_false(map_tab.has_open_province())
	assert_null(_shell._menu)
	_key(KEY_ESCAPE)
	assert_not_null(_shell._menu)

func test_escape_closes_a_confirmation_before_the_window_and_the_menu() -> void:
	(_shell.get_viewport() as SubViewport).gui_embed_subwindows = true	# klawisze idą do okienka przez grę
	_state.get_player_religion().prestige = 1000
	_shell.set_current_tab("world")
	await _settle()
	_shell.refresh()
	var panel: ActionPanel = _shell.get_node("%WorldTab").get_node("%ActionPanel")
	InputGuard.expire(panel)
	panel.get_node("%InterdictButton").pressed.emit()
	await _settle()
	var popup: ConfirmPopup = panel.get_node("%ConfirmDialog")
	assert_true(popup.visible)
	_key(KEY_ESCAPE)
	assert_false(popup.visible)
	_key(KEY_ESCAPE)
	assert_true(_shell.get_node("%GameWindow").visible, "w czasie blokady Esc nie działa")
	await InputGuard.wait_out(_shell)
	_key(KEY_ESCAPE)
	assert_false(_shell.get_node("%GameWindow").visible)
	assert_null(_shell._menu)
	_key(KEY_ESCAPE)
	assert_not_null(_shell._menu)

func test_escape_goes_back_from_the_question_and_then_to_the_game() -> void:
	_bar_button("EndTurnButton").grab_focus()
	_key(KEY_ESCAPE)
	await _settle()	# bez układu klik trafiłby w przypadkowy przycisk
	await _ask("EndGameButton")
	_key(KEY_ESCAPE)
	assert_true(_button("ResumeButton").is_visible_in_tree())
	_key(KEY_ESCAPE)
	assert_not_null(_shell._menu, "w czasie blokady Esc nie działa")
	await InputGuard.wait_out(_shell)
	assert_eq(_focused(), _button("ResumeButton"))
	_key(KEY_ESCAPE)
	assert_null(_shell._menu)
	await InputGuard.wait_out(_shell)
	assert_eq(_focused(), _bar_button("EndTurnButton"), "fokus wraca tam, gdzie był")
	assert_eq(_shell.starts + _shell.quits, 0)

func test_both_ways_out_ask_first() -> void:
	for way: Array in [["EndGameButton", "Wróć na ekran startowy"], ["QuitButton", "Wyjdź z gry"]]:
		await _open()
		await _ask(way[0])
		assert_eq(_focused(), _button("CancelButton"), way[1])
		assert_eq(_button("ConfirmButton").text, way[1])
		assert_eq(_shell.starts + _shell.quits, 0, way[1])
		await _ask("CancelButton")
		assert_eq(_focused(), _button("ResumeButton"), way[1])
		_click(_button("ResumeButton"))
		await InputGuard.wait_out(_shell)
		assert_null(_shell._menu)

func test_quit_closes_the_program_and_keeps_the_game() -> void:
	await _open()
	await _ask("QuitButton")
	_click(_button("ConfirmButton"))
	assert_eq([_shell.quits, _shell.starts], [1, 0])
	assert_eq(_state.player_religion_id, "islam")

func test_the_web_version_has_no_way_to_quit() -> void:
	GameMenu.quit_available = false
	await _open()
	GameMenu.quit_available = true
	assert_false(_button("QuitButton").is_visible_in_tree())
	for i in 5:
		_key(KEY_TAB)
		assert_true(_focused() in [_button("ResumeButton"), _button("FirstStepsButton"), _button("EndGameButton"),
			_shell._menu.get_node("%VolumeSlider"), _button("MuteCheck")], String(_focused().name))
	await _ask("EndGameButton")
	_click(_button("ConfirmButton"))
	assert_eq([_shell.quits, _shell.starts], [0, 1])

func test_ending_the_game_clears_the_whole_state() -> void:
	_bar_button("EndTurnButton").emit_signal("pressed")
	await InputGuard.wait_out(_shell)
	if _shell._summary_dialog != null:
		_shell._on_summary_closed()
		await InputGuard.wait_out(_shell)
	_shell._close_war_dialog()
	assert_eq(_state.current_turn, 2)
	_state.next_proposal_turn = 9	# tych pól jedna tura nie rusza
	_state.proposal_refused_until["zoroastrianism"] = 9
	_state.coalition_invite_after["zoroastrianism"] = 9
	_state.provoked_by_player["zoroastrianism"] = true
	await _open()
	await _ask("EndGameButton")
	_click(_button("ConfirmButton"))
	assert_eq([_shell.quits, _shell.starts], [0, 1])
	var fresh: Node = autofree(GameStateScript.new())
	for property: Dictionary in fresh.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			assert_eq(_state.get(property["name"]), fresh.get(property["name"]), property["name"])

func test_a_double_click_or_double_enter_never_ends_the_game() -> void:
	await _open()
	var at := _button("EndGameButton").get_global_rect().get_center()
	_click_at(at)
	InputGuard.hold(_shell)
	await _settle()
	for name_: String in ["ConfirmButton", "CancelButton"]:	# gdziekolwiek wypadnie drugi klik
		_click(_button(name_))
	_key(KEY_ENTER)
	assert_true(_button("ConfirmButton").is_visible_in_tree())
	assert_eq(_shell.starts, 0)

func test_a_double_click_on_resume_does_not_reach_the_map() -> void:
	await _open()
	var at := _button("ResumeButton").get_global_rect().get_center()
	_click_at(at)
	InputGuard.hold(_shell)
	_click_at(at)
	await _settle()
	assert_null(_shell._menu)
	assert_false(_shell.get_node("%MapTab").has_open_province())

func test_a_mouse_button_held_while_the_menu_opens_does_not_click_the_map() -> void:
	var map: MapView = _shell.get_node("%MapTab").get_node("%MapView")
	map.reveal("mekka")
	var at := map.global_position + map.to_view(MapGeometry.shared().town("mekka"))
	for held: bool in [false, true]:	# bez Esc to samo kliknięcie otwiera prowincję
		for down: bool in [true, false]:
			var event := InputEventMouseButton.new()
			event.position = at
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = down
			_shell.get_viewport().push_input(event, true)
			if down and held:
				_key(KEY_ESCAPE)
				assert_not_null(_shell._menu)
		assert_eq(_shell.get_node("%MapTab").has_open_province(), not held)
		_shell.get_node("%MapTab").close_panel()
		await InputGuard.wait_out(_shell)

func test_a_decided_game_ends_without_a_question() -> void:
	for case: String in ["wygrana", "klęska"]:
		if case == "klęska":
			_state.game_outcome = null
			_state.get_player_religion().defeated_at_turn = 5
		else:
			_state.game_outcome = GameOutcome.new()
		_shell.refresh()
		await _settle()
		_key(KEY_ESCAPE)
		_click(_bar_button("GameMenuButton"))
		_shell._open_menu()
		assert_null(_shell._menu, "%s: pod okienkiem końca gry menu się nie otwiera" % case)
		_shell._active_dialog.press_close()
		await _settle()
		await _open()
		_click(_button("QuitButton"))
		assert_eq(_shell.quits, 1, case)
		_shell.quits = 0
		_key(KEY_ESCAPE)
		await InputGuard.wait_out(_shell)
	await _open()
	_click(_button("EndGameButton"))
	assert_eq(_shell.starts, 1)

func test_the_menu_does_not_open_under_a_decision_a_summary_or_the_guard() -> void:
	_shell._block_input_briefly()
	InputGuard.hold(_shell)
	_key(KEY_ESCAPE)
	_shell._open_menu()
	assert_null(_shell._menu, "blokada")
	await InputGuard.wait_out(_shell)
	_shell._pending_summary = {"own": ["Coś się stało."], "world": []}
	_shell.refresh()
	assert_not_null(_shell._summary_dialog)
	_key(KEY_ESCAPE)
	_shell._open_menu()
	assert_null(_shell._menu, "podsumowanie tury")
	_shell._on_summary_closed()
	await InputGuard.wait_out(_shell)
	_state.pending_condemnations.append({"from_id": "zoroastrianism", "target_id": "eastern_christianity"})
	_shell._open_war_dialog().show_condemnation(_state.pending_condemnations[0])
	_shell._update_keyboard_lock()
	_key(KEY_ESCAPE)
	_shell._open_menu()
	assert_null(_shell._menu, "decyzja")

func test_the_keyboard_stays_in_the_menu() -> void:
	await _open()
	for code: Key in [KEY_TAB, KEY_TAB, KEY_TAB, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		_key(code)
		assert_true(_shell._menu.is_ancestor_of(_focused()), OS.get_keycode_string(code))

func test_the_menu_shows_the_version_and_still_fits() -> void:
	await _open()
	var label: Label = _shell._menu.get_node("%VersionLabel")
	assert_string_starts_with(label.text, "Wersja ")
	assert_true(Rect2(0, 0, 1280, 720).encloses(label.get_global_rect()))
