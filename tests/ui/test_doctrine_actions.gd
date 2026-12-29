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

func _slider(actions: DoctrineActions, axis: String) -> AxisSlider:
	return actions.get_node("%%%sSlider" % axis)

func _choose(actions: DoctrineActions, axis: String, direction: int) -> void:
	(_slider(actions, axis).get_node("%RightButton" if direction == 1 else "%LeftButton") as Button).pressed.emit()

func test_nothing_selected_disables_actions() -> void:
	var t := await _tab(_state())
	var actions: DoctrineActions = t.get_node("%DoctrineActions")
	assert_true(actions.get_node("%EdictButton").disabled)
	assert_true(actions.get_node("%CouncilButton").disabled)

func test_selection_shows_direction_names_and_preview() -> void:
	var t := await _tab(_state())
	var actions: DoctrineActions = t.get_node("%DoctrineActions")
	_choose(actions, "B", -1)
	assert_eq(_slider(actions, "B").get_node("%LowLabel").text, "Równouprawnienie")
	assert_eq(_slider(actions, "B").get_node("%HighLabel").text, "Hierarchia")
	assert_true(_slider(actions, "B").get_node("%LeftButton").button_pressed)
	var preview := _forecast(actions)
	assert_string_contains(preview, "Papiestwo")
	assert_string_contains(preview, "20→28")
	assert_false(actions.get_node("%CouncilButton").disabled)
	var value := roundi(t.state.get_player_religion().get_axis("B"))
	assert_eq(actions.get_node("%EdictButton").text, "Edykt %d→%d (15⚑)" % [value, value - 5])
	assert_eq(actions.get_node("%CouncilButton").text, "Sobór %d→%d (30⚑)" % [value, value - 10])

func test_council_button_changes_axis_and_blocks_the_turn() -> void:
	var state := _state()
	var t := await _tab(state)
	var actions: DoctrineActions = t.get_node("%DoctrineActions")
	watch_signals(t)
	var before: float = state.get_player_religion().get_axis("B")
	_choose(actions, "B", -1)
	_pick(actions, "CouncilButton")
	assert_eq(state.get_player_religion().get_axis("B"), before - 10.0)
	assert_signal_emitted(t, "state_changed")
	assert_true(actions.get_node("%EdictButton").disabled)
	assert_eq(actions.get_node("%EdictButton").tooltip_text, "W tej turze doktryna była już zmieniana.")
	assert_eq(_slider(actions, "B").get_node("%ValueLabel").text, str(roundi(before - 10.0)))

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
	_choose(actions, "B", -1)
	_pick(actions, "EdictButton")
	assert_ne(header.get_node("%PrestigeLabel").text, before)

func test_content_clears_the_scrollbar() -> void:
	var t := await _tab(_state())
	(t.get_parent() as Control).size = Vector2(1240, 200)
	await get_tree().process_frame
	await get_tree().process_frame
	var bar: VScrollBar = (t.get_node("%Scroll") as ScrollContainer).get_v_scroll_bar()
	assert_true(bar.visible, "test wymaga widocznego paska")
	var card: Control = t.get_node("%TraitCard")
	assert_lt(card.get_global_rect().end.x, bar.get_global_rect().position.x - 8.0)

func _forecast(actions: Node) -> String:
	return "|".join(actions.get_node("%Forecast").get_children().map(func(cell: Label) -> String: return cell.text))

func _preview(actions: DoctrineActions) -> String:
	return (actions.get_node("%PreviewLabel") as Label).text

func test_used_turn_shows_reason_instead_of_forecast() -> void:
	var state := _state()
	var t := await _tab(state)
	var actions: DoctrineActions = t.get_node("%DoctrineActions")
	_choose(actions, "B", -1)
	assert_string_starts_with(_forecast(actions), "Napięcie frakcji|Edykt|Sobór|")
	_pick(actions, "CouncilButton")
	assert_eq(_preview(actions), "W tej turze doktryna była już zmieniana.")
	assert_eq(_forecast(actions), "")
	assert_false(_slider(actions, "B").get_node("%Track").tooltip_text.contains("Po edykcie"), "suwak niczego już nie zapowiada")
	assert_eq(actions.get_node("%EdictButton").text, "Edykt ±5 (15⚑)")
	assert_true(_slider(actions, "B").get_node("%LeftButton").disabled)
	state.advance_turn()
	t.refresh()
	assert_false(actions.get_node("%EdictButton").disabled)
	assert_false(actions.get_node("%CouncilButton").disabled)
	assert_string_starts_with(_forecast(actions), "Napięcie frakcji|Edykt|Sobór|")

func test_unaffordable_council_is_named_next_to_the_forecast() -> void:
	var state := _state()
	state.get_player_religion().prestige = DoctrineManager.SOBOR_PRESTIGE_COST - 1
	var t := await _tab(state)
	var actions: DoctrineActions = t.get_node("%DoctrineActions")
	_choose(actions, "B", -1)
	assert_eq(_preview(actions), "Sobór: Za mało prestiżu.")
	assert_false(_preview(actions).contains("Edykt:"))

func test_axis_limit_shows_reason_without_forecast() -> void:
	var state := _state()
	state.get_player_religion().axes["B"] = 0.0
	var t := await _tab(state)
	var actions: DoctrineActions = t.get_node("%DoctrineActions")
	_choose(actions, "B", -1)
	assert_eq(_preview(actions), "Oś jest już na skraju.")
	assert_eq(actions.get_node("%EdictButton").text, "Edykt ±5 (15⚑)")
	assert_eq(_forecast(actions), "")
	assert_false(_slider(actions, "B").get_node("%Track").tooltip_text.contains("Po edykcie"), "na skraju nic się nie zmieni")

func test_defeated_player_sees_game_over_without_selection() -> void:
	var state := _state()
	var t := await _tab(state)
	var actions: DoctrineActions = t.get_node("%DoctrineActions")
	state.get_player_religion().defeated_at_turn = 1
	t.refresh()
	assert_eq(_preview(actions), "Twoja rozgrywka jest już zakończona.")

func _effects(actions: DoctrineActions, axis: String) -> String:
	return (_slider(actions, axis).get_node("%EffectsLabel") as Label).text

func test_every_axis_says_what_the_current_position_gives() -> void:
	var state := _state()
	var west: Religion = state.get_player_religion()
	west.axes = {"A": DoctrineEffects.HIGH, "B": DoctrineEffects.LOW, "C": 50.0, "D": DoctrineEffects.HIGH - 1.0}
	var t := await _tab(state)
	var actions: DoctrineActions = t.get_node("%DoctrineActions")
	for axis: String in DoctrineActions.AXES:
		assert_eq(_effects(actions, axis), DoctrineTexts.line(axis, west.get_axis(axis)), axis)

func test_chosen_direction_says_what_the_change_will_do_until_taken_back() -> void:
	var state := _state()
	var west: Religion = state.get_player_religion()
	west.axes["B"] = DoctrineEffects.HIGH + DoctrineManager.EDICT_MAX_DELTA
	var t := await _tab(state)
	var actions: DoctrineActions = t.get_node("%DoctrineActions")
	var other := _effects(actions, "A")
	_choose(actions, "B", -1)
	assert_string_starts_with(_effects(actions, "B"), "Tylko sobór opuści")
	assert_eq(_effects(actions, "A"), other, "pozostałe osie bez zmian")
	_choose(actions, "B", -1)
	assert_eq(_effects(actions, "B"), DoctrineTexts.line("B", west.get_axis("B")))

func test_after_the_action_the_line_shows_the_new_position() -> void:
	var state := _state()
	var west: Religion = state.get_player_religion()
	west.axes["B"] = DoctrineEffects.HIGH
	var t := await _tab(state)
	var actions: DoctrineActions = t.get_node("%DoctrineActions")
	_choose(actions, "B", -1)
	_pick(actions, "EdictButton")
	assert_eq(_effects(actions, "B"), DoctrineTexts.line("B", west.get_axis("B")))

func test_slider_shows_now_the_start_and_both_changes() -> void:
	var state := _state()
	var west: Religion = state.get_player_religion()
	west.axes["B"] = 97.0
	west.baseline_axes["B"] = 80.0
	var t := await _tab(state)
	var actions: DoctrineActions = t.get_node("%DoctrineActions")
	var track: Control = _slider(actions, "B").get_node("%Track")
	var limits := "\n" + DoctrineTexts.limits("B")
	assert_eq(track.tooltip_text, "Teraz 97, na początku 80." + limits)
	_choose(actions, "B", 1)
	assert_eq(track.tooltip_text, "Teraz 97, na początku 80. Po edykcie 100, po soborze 100." + limits, "oś kończy się na 100")
	_choose(actions, "B", -1)
	assert_eq(track.tooltip_text, "Teraz 97, na początku 80. Po edykcie 92, po soborze 87." + limits)

func test_only_one_direction_is_chosen_and_a_second_press_takes_it_back() -> void:
	var t := await _tab(_state())
	var actions: DoctrineActions = t.get_node("%DoctrineActions")
	_choose(actions, "B", -1)
	_choose(actions, "D", 1)
	var pressed: Array = []
	for axis: String in DoctrineActions.AXES:
		for button: String in ["%LeftButton", "%RightButton"]:
			if (_slider(actions, axis).get_node(button) as Button).button_pressed:
				pressed.append(axis + button)
	assert_eq(pressed, ["D%RightButton"])
	assert_false(_slider(actions, "B").get_node("%Track").tooltip_text.contains("Po edykcie"))
	_choose(actions, "D", 1)
	assert_false(_slider(actions, "D").get_node("%RightButton").button_pressed)
	assert_true(actions.get_node("%EdictButton").disabled)
	assert_string_starts_with(_preview(actions), "Strzałką przy osi wybierz kierunek")
