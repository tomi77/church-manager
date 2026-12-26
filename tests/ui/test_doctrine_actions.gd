extends GutTest

const FaithTabScene := preload("res://scenes/ui/faith/FaithTab.tscn")
const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")

func _state() -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("western_christianity", ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	add_child_autofree(gs)
	return gs

func _tab(state: Node) -> FaithTab:
	# FaithTab ma pełne kotwice, więc rozmiar nadaje rodzic.
	var host := Control.new()
	host.size = Vector2(1240, 580)
	add_child_autofree(host)
	var t: FaithTab = FaithTabScene.instantiate()
	host.add_child(t)
	await get_tree().process_frame
	t.bind_state(state)
	await get_tree().process_frame
	return t

func _pick(actions: DoctrineActions, button: String) -> void:
	(actions.get_node("%" + button) as Button).pressed.emit()

func test_nothing_selected_disables_actions() -> void:
	var t := await _tab(_state())
	var actions: DoctrineActions = t.get_node("%DoctrineActions")
	assert_true(actions.get_node("%EdictButton").disabled)
	assert_true(actions.get_node("%CouncilButton").disabled)

func test_selection_shows_direction_names_and_preview() -> void:
	var t := await _tab(_state())
	var actions: DoctrineActions = t.get_node("%DoctrineActions")
	_pick(actions, "BButton")
	_pick(actions, "DownButton")
	assert_eq(actions.get_node("%DownButton").text, "Równouprawnienie")
	var preview: String = actions.get_node("%PreviewLabel").text
	assert_string_contains(preview, "Papiestwo")
	assert_string_contains(preview, "20→28")
	assert_false(actions.get_node("%CouncilButton").disabled)

func test_council_button_changes_axis_and_blocks_the_turn() -> void:
	var state := _state()
	var t := await _tab(state)
	var actions: DoctrineActions = t.get_node("%DoctrineActions")
	watch_signals(t)
	var before: float = state.get_player_religion().get_axis("B")
	_pick(actions, "BButton")
	_pick(actions, "DownButton")
	_pick(actions, "CouncilButton")
	assert_eq(state.get_player_religion().get_axis("B"), before - 10.0)
	assert_signal_emitted(t, "state_changed")
	assert_true(actions.get_node("%EdictButton").disabled)
	assert_eq(actions.get_node("%EdictButton").tooltip_text, "W tej turze doktryna była już zmieniana.")
	assert_eq(t.get_node("%AxisRadar").get_node("%ValueLabelB").text, "B: %d" % int(before - 10.0))

func test_shell_refreshes_header_after_action() -> void:
	var state := _state()
	var shell: MainShell = MainShellScene.instantiate()
	shell.state = state
	add_child_autofree(shell)
	await get_tree().process_frame
	shell.bind_state(state)
	var header: Header = shell.get_node("%Header")
	var before: String = header.get_node("%PrestigeLabel").text
	var actions: DoctrineActions = shell.get_node("%FaithTab").get_node("%DoctrineActions")
	_pick(actions, "BButton")
	_pick(actions, "DownButton")
	_pick(actions, "EdictButton")
	assert_ne(header.get_node("%PrestigeLabel").text, before)

func test_content_clears_the_scrollbar() -> void:
	var t := await _tab(_state())
	t.get_node("%AxisRadar").visible = false	# jego 480 px wysokości rozpycha rząd
	(t.get_parent() as Control).size = Vector2(1240, 200)
	await get_tree().process_frame
	await get_tree().process_frame
	var bar: VScrollBar = (t.get_node("%Scroll") as ScrollContainer).get_v_scroll_bar()
	assert_true(bar.visible, "test wymaga widocznego paska")
	var card: Control = t.get_node("%TraitCard")
	assert_lt(card.get_global_rect().end.x, bar.get_global_rect().position.x - 8.0)

func _preview(actions: DoctrineActions) -> String:
	return (actions.get_node("%PreviewLabel") as Label).text

func test_used_turn_shows_reason_instead_of_forecast() -> void:
	var state := _state()
	var t := await _tab(state)
	var actions: DoctrineActions = t.get_node("%DoctrineActions")
	_pick(actions, "BButton")
	_pick(actions, "DownButton")
	assert_string_starts_with(_preview(actions), "Napięcie frakcji:\n")
	_pick(actions, "CouncilButton")
	assert_eq(_preview(actions), "W tej turze doktryna była już zmieniana.")
	state.advance_turn()
	t.refresh()
	assert_false(actions.get_node("%EdictButton").disabled)
	assert_false(actions.get_node("%CouncilButton").disabled)
	assert_string_starts_with(_preview(actions), "Napięcie frakcji:\n")

func test_unaffordable_council_is_named_next_to_the_forecast() -> void:
	var state := _state()
	state.get_player_religion().prestige = DoctrineManager.SOBOR_PRESTIGE_COST - 1
	var t := await _tab(state)
	var actions: DoctrineActions = t.get_node("%DoctrineActions")
	_pick(actions, "BButton")
	_pick(actions, "DownButton")
	assert_string_starts_with(_preview(actions), "Sobór: Za mało prestiżu.\nNapięcie frakcji:\n")
	assert_false(_preview(actions).contains("Edykt:"))

func test_axis_limit_shows_reason_without_forecast() -> void:
	var state := _state()
	state.get_player_religion().axes["B"] = 0.0
	var t := await _tab(state)
	var actions: DoctrineActions = t.get_node("%DoctrineActions")
	_pick(actions, "BButton")
	_pick(actions, "DownButton")
	assert_eq(_preview(actions), "Oś jest już na skraju.")

func test_defeated_player_sees_game_over_without_selection() -> void:
	var state := _state()
	var t := await _tab(state)
	var actions: DoctrineActions = t.get_node("%DoctrineActions")
	state.get_player_religion().defeated_at_turn = 1
	t.refresh()
	assert_eq(_preview(actions), "Twoja rozgrywka jest już zakończona.")
