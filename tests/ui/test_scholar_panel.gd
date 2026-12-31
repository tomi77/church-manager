extends GutTest

const FaithTabScene := preload("res://scenes/ui/faith/FaithTab.tscn")
const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const ISLAM := "islam"
const WEST := "western_christianity"

# Gracz: zachód (D 55). Najbardziej różni się od islamu na osi D (75), więc idea to +6.
func _state() -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(WEST, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	add_child_autofree(gs)
	return gs

func _tab(state: Node) -> FaithTab:
	var host := Control.new()
	host.size = Vector2(1240, 580)
	add_child_autofree(host)
	var t: FaithTab = FaithTabScene.instantiate()
	host.add_child(t)
	await get_tree().process_frame
	t.bind_state(state)
	await get_tree().process_frame
	return t

func _pick(panel: ScholarPanel, religion_id: String) -> void:
	for button: Button in panel.get_node("%Targets").get_children():
		if button.get_meta("religion_id") == religion_id:
			button.pressed.emit()

func _info(panel: ScholarPanel) -> String:
	return (panel.get_node("%InfoLabel") as Label).text

func test_lists_every_other_living_religion() -> void:
	var state := _state()
	state.get_religion("slavic_paganism").defeated_at_turn = 1
	var panel: ScholarPanel = (await _tab(state)).get_node("%ScholarPanel")
	var ids: Array = panel.get_node("%Targets").get_children().map(
		func(button: Button) -> String: return button.get_meta("religion_id"))
	assert_eq(ids.size(), 5)
	assert_false(ids.has(WEST))
	assert_false(ids.has("slavic_paganism"))
	assert_true(panel.get_node("%SendButton").disabled)
	assert_eq(_info(panel), ScholarPanel.block_text("islam", "invalid"))

func test_forecast_names_the_axis_and_the_size() -> void:
	var panel: ScholarPanel = (await _tab(_state())).get_node("%ScholarPanel")
	_pick(panel, ISLAM)
	assert_false(panel.get_node("%SendButton").disabled)
	assert_string_contains(_info(panel), "Przewidywana zmiana: Transcendencja o 6.0.")
	assert_string_contains(_info(panel), "Idea powstanie dopiero po powrocie, za 3 tury")

func test_sending_pays_and_shows_the_expedition() -> void:
	var state := _state()
	var tab := await _tab(state)
	var panel: ScholarPanel = tab.get_node("%ScholarPanel")
	watch_signals(tab)
	var prestige: int = state.get_player_religion().prestige
	_pick(panel, ISLAM)
	(panel.get_node("%SendButton") as Button).pressed.emit()
	assert_eq(state.get_player_religion().prestige, prestige - DoctrineManager.SCHOLAR_PRESTIGE_COST)
	assert_eq(state.scholar_missions.size(), 1)
	assert_signal_emitted(tab, "state_changed")
	assert_eq(_info(panel), "W drodze: Islam. Uczeni wrócą za 3 tury.")
	assert_false(panel.get_node("%Targets").visible)
	assert_false(panel.get_node("%SendButton").visible)
	state.scholar_missions[0]["turns_remaining"] = 1
	tab.refresh()
	assert_eq(_info(panel), "W drodze: Islam. Uczeni wrócą za 1 turę.")

func test_refusals_are_visible_text() -> void:
	var state := _state()
	var tab := await _tab(state)
	var panel: ScholarPanel = tab.get_node("%ScholarPanel")
	_pick(panel, ISLAM)
	state.get_player_religion().prestige = DoctrineManager.SCHOLAR_PRESTIGE_COST - 1
	tab.refresh()
	assert_true(panel.get_node("%SendButton").disabled)
	assert_string_starts_with(_info(panel), "Za mało prestiżu.\nPrzewidywana zmiana: ")
	state.get_religion(ISLAM).axes = state.get_player_religion().axes.duplicate()
	tab.refresh()
	assert_eq(_info(panel), ScholarPanel.BLOCK_TEXTS["no_difference"])

func test_fallen_target_and_defeated_player() -> void:
	var state := _state()
	var tab := await _tab(state)
	var panel: ScholarPanel = tab.get_node("%ScholarPanel")
	_pick(panel, ISLAM)
	state.get_religion(ISLAM).defeated_at_turn = 1
	tab.refresh()
	assert_eq(panel.get_node("%Targets").get_child_count(), 5)
	assert_eq(_info(panel), ScholarPanel.block_text("islam", "invalid"), "upadły cel znika z wyboru")
	state.get_player_religion().defeated_at_turn = 1
	tab.refresh()
	assert_eq(_info(panel), ScholarPanel.BLOCK_TEXTS["game_over"])
	assert_false(panel.get_node("%Targets").visible)

func test_fits_the_window_without_scrolling() -> void:
	var state := _state()
	state.get_religion("slavic_paganism").display_name = "Plemienna Starszyzna (Schizma)"
	var shell: MainShell = MainShellScene.instantiate()
	add_child_autofree(shell)
	shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
	shell.size = Vector2(1280, 720)
	shell.bind_state(state)
	shell.set_current_tab("faith")
	var tab: FaithTab = shell.get_node("%FaithTab")
	tab.show_page(FaithTab.Page.SCHOLARS)
	var panel: ScholarPanel = tab.get_node("%ScholarPanel")
	_pick(panel, ISLAM)
	await get_tree().process_frame
	await get_tree().process_frame
	var scroll: Rect2 = tab.get_node("%Scroll").get_global_rect()
	for node_name: String in ["%Targets", "%SendButton", "%InfoLabel"]:
		assert_true(scroll.encloses(panel.get_node(node_name).get_global_rect()), node_name)
	assert_lte(scroll.end.x, shell.global_position.x + 1280.0)
	assert_lte(shell.get_node("%Header").get_node("%EndTurnButton").get_global_rect().end.x,
		shell.global_position.x + 1280.0)
