extends GutTest

const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const InputGuard := preload("res://tests/ui/input_guard.gd")

func _make_state() -> Node:
	var gs: Node = GameStateScript.new()
	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("islam", religions, graph)
	return gs

func _instantiate_with_state(state: Node) -> MainShell:
	var shell: MainShell = MainShellScene.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	shell.bind_state(state)
	return shell

func test_main_shell_does_not_show_dialog_when_no_outcome():
	var gs := _make_state()
	add_child_autofree(gs)
	var shell := await _instantiate_with_state(gs)
	shell.refresh()
	assert_eq(shell.get_active_game_over_dialog_count(), 0)

func test_main_shell_shows_dialog_when_game_outcome_set():
	var gs := _make_state()
	add_child_autofree(gs)
	var outcome := GameOutcome.new()
	outcome.winner_id = "islam"
	outcome.reason = "domination"
	outcome.end_turn = 42
	gs.game_outcome = outcome
	var shell := await _instantiate_with_state(gs)
	shell.refresh()
	assert_eq(shell.get_active_game_over_dialog_count(), 1)

func test_main_shell_shows_dialog_only_once_on_repeated_refresh():
	var gs := _make_state()
	add_child_autofree(gs)
	var outcome := GameOutcome.new()
	outcome.winner_id = "islam"
	outcome.reason = "domination"
	gs.game_outcome = outcome
	var shell := await _instantiate_with_state(gs)
	shell.refresh()
	shell.refresh()
	shell.refresh()
	assert_eq(shell.get_active_game_over_dialog_count(), 1)

func test_main_shell_disables_end_turn_button_when_game_over():
	var gs := _make_state()
	add_child_autofree(gs)
	var outcome := GameOutcome.new()
	outcome.winner_id = "islam"
	outcome.reason = "domination"
	gs.game_outcome = outcome
	var shell := await _instantiate_with_state(gs)
	shell.refresh()
	# Header dostępne przez shell
	assert_true(shell.is_end_turn_disabled())

func test_main_shell_keeps_end_turn_enabled_after_player_defeat():
	# Gracz przegrał, ale nikt nie wygrał — gra trwa, gracz może obserwować swoją religię
	var gs := _make_state()
	add_child_autofree(gs)
	var rel: Religion = gs.get_religion("islam")
	rel.defeated_at_turn = 30
	rel.defeated_reason = "elimination"
	var shell := await _instantiate_with_state(gs)
	shell.refresh()
	assert_false(shell.is_end_turn_disabled())

func test_main_shell_shows_defeat_dialog_when_player_defeated():
	var gs := _make_state()
	add_child_autofree(gs)
	var rel: Religion = gs.get_religion("islam")
	rel.defeated_at_turn = 30
	rel.defeated_reason = "elimination"
	var shell := await _instantiate_with_state(gs)
	shell.refresh()
	assert_eq(shell.get_active_game_over_dialog_count(), 1)

func test_main_shell_shows_player_defeat_dialog_only_once():
	var gs := _make_state()
	add_child_autofree(gs)
	var rel: Religion = gs.get_religion("islam")
	rel.defeated_at_turn = 30
	rel.defeated_reason = "elimination"
	var shell := await _instantiate_with_state(gs)
	shell.refresh()
	shell.refresh()
	assert_eq(shell.get_active_game_over_dialog_count(), 1)

# Powłoka w osobnym viewporcie, żeby prawdziwe klawisze przechodziły przez GUI.
func _viewport_shell(state: Node) -> MainShell:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.disable_3d = true
	add_child_autofree(viewport)
	var shell: MainShell = MainShellScene.instantiate()
	shell.state = state
	viewport.add_child(shell)
	shell.bind_state(state)
	await _settle()
	return shell

func _settle() -> void:
	for i in range(4):
		await get_tree().process_frame

# Bez klatek, żeby test zdążył przytrzymać blokadę, zanim minie.
func _push_key(viewport: Viewport, keycode: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = down
		viewport.push_input(event, true)

func _key(viewport: Viewport, keycode: Key) -> void:
	_push_key(viewport, keycode)
	await get_tree().process_frame

func _end_turn_button(shell: MainShell) -> Button:
	return shell.get_node("%Header").get_node("%EndTurnButton")

func _dialog_button(shell: MainShell, button_name: String) -> Button:
	return shell._active_dialog.get_node("%" + button_name)

# Pokonany obserwator ma aktywny End Turn, więc pod okienkiem chroni go tylko blokada fokusa.
func _open_defeat_dialog_over_focused_end_turn(state: Node) -> MainShell:
	var shell := await _viewport_shell(state)
	_end_turn_button(shell).grab_focus()
	state.get_player_religion().defeated_at_turn = state.current_turn
	shell.refresh()
	await _settle()
	return shell

func test_enter_does_not_reach_end_turn_under_the_dialog():
	var gs := _make_state()
	add_child_autofree(gs)
	var shell := await _open_defeat_dialog_over_focused_end_turn(gs)
	await _key(shell.get_viewport(), KEY_ENTER)
	assert_eq(gs.current_turn, 1)

func test_dialog_is_keyboard_usable_and_closing_it_unlocks_the_shell():
	var gs := _make_state()
	add_child_autofree(gs)
	var shell := await _open_defeat_dialog_over_focused_end_turn(gs)
	var viewport := shell.get_viewport()
	var close := _dialog_button(shell, "CloseButton")
	assert_eq(viewport.gui_get_focus_owner(), close, "Nowa gra kasuje stan, więc nie jest domyślna")
	await _key(viewport, KEY_LEFT)
	assert_eq(viewport.gui_get_focus_owner(), _dialog_button(shell, "NewGameButton"))
	for keycode: Key in [KEY_TAB, KEY_TAB, KEY_TAB, KEY_UP, KEY_DOWN]:
		await _key(viewport, keycode)
		assert_true(shell._active_dialog.is_ancestor_of(viewport.gui_get_focus_owner()))
	close.grab_focus()
	await _key(viewport, KEY_ENTER)
	await _settle()
	assert_eq(shell.get_active_game_over_dialog_count(), 0)
	assert_eq(viewport.gui_get_focus_owner(), shell.get_node("%MapTab").get_node("%MapView"))
	await _key(viewport, KEY_ENTER)
	assert_eq(gs.current_turn, 1, "kolejny Enter nie może od razu zakończyć tury")
	_end_turn_button(shell).grab_focus()
	await _key(viewport, KEY_ENTER)
	assert_eq(gs.current_turn, 2)

func test_closing_the_dialog_over_an_open_window_focuses_its_close_button():
	var gs := _make_state()
	add_child_autofree(gs)
	var shell := await _viewport_shell(gs)
	shell.set_current_tab("faith")
	gs.get_player_religion().defeated_at_turn = gs.current_turn
	shell.refresh()
	await _settle()
	_dialog_button(shell, "CloseButton").grab_focus()
	await _key(shell.get_viewport(), KEY_ENTER)
	await _settle()
	assert_eq(shell.get_viewport().gui_get_focus_owner(), shell.get_node("%WindowCloseButton"))

func test_second_enter_after_end_turn_does_not_answer_the_defeat_dialog():
	var gs := _make_state()
	add_child_autofree(gs)
	for province: Province in gs.province_graph.provinces_with_owner("islam"):
		province.owner = "eastern_christianity"
	gs.defeat_progress["islam"] = {"zero_provinces_turns": VictoryManager.ELIMINATION_TURNS_REQUIRED - 1}
	gs.get_player_religion().ever_owned_province = true
	var shell := await _viewport_shell(gs)
	var viewport := shell.get_viewport()
	_end_turn_button(shell).grab_focus()
	_push_key(viewport, KEY_ENTER)
	InputGuard.hold(shell)
	await get_tree().process_frame
	assert_eq(gs.current_turn, 2)
	assert_eq(shell.get_active_game_over_dialog_count(), 1, "tura kończy się klęską")
	await _key(viewport, KEY_ENTER)
	await _key(viewport, KEY_SPACE)
	assert_eq(shell.get_active_game_over_dialog_count(), 1)
	assert_eq(gs.current_turn, 2)
	await InputGuard.wait_out(shell)
	assert_eq(viewport.gui_get_focus_owner(), _dialog_button(shell, "CloseButton"))

func test_outcome_dialog_replaces_the_defeat_dialog():
	var gs := _make_state()
	add_child_autofree(gs)
	var shell := await _open_defeat_dialog_over_focused_end_turn(gs)
	gs.game_outcome = GameOutcome.new()
	shell.refresh()
	await _settle()
	assert_eq(shell.get_active_game_over_dialog_count(), 1)
	assert_string_contains(shell._active_dialog.get_title_text(), "KONIEC GRY")
	assert_eq(shell.get_viewport().gui_get_focus_owner(), _dialog_button(shell, "CloseButton"))
