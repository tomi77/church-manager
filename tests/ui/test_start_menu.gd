extends GutTest

const StartMenuScene := preload("res://scenes/ui/StartMenu.tscn")

func _instance_menu() -> StartMenu:
	var m: StartMenu = StartMenuScene.instantiate()
	add_child_autofree(m)
	await get_tree().process_frame
	return m

func test_grid_populated_with_7_playable_religions():
	var m := await _instance_menu()
	var grid: GridContainer = m.get_node("%ReligionGrid")
	assert_eq(grid.get_child_count(), 7)

func test_with_provinces_drops_landless_religions():
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	var all := ReligionLoader.load_from_file("res://data/religions_historical.json")
	var ids: Array = ReligionLoader.with_provinces(all, graph).map(func(r): return r.id)
	assert_eq(ids.size(), 7)
	assert_false(ids.has("buddhism"))
	assert_true(ids.has("slavic_paganism"))

func test_start_button_disabled_initially():
	var m := await _instance_menu()
	assert_true(m.get_node("%StartButton").disabled)

func test_card_click_enables_start_button():
	var m := await _instance_menu()
	watch_signals(m)
	var first_card: Button = m.get_node("%ReligionGrid").get_child(0)
	first_card.emit_signal("pressed")
	assert_false(m.get_node("%StartButton").disabled)
	assert_signal_emitted(m, "religion_selected")

func test_selected_info_updates_on_card_click():
	var m := await _instance_menu()
	var first_card: Button = m.get_node("%ReligionGrid").get_child(0)
	first_card.emit_signal("pressed")
	var info_text: String = m.get_node("%SelectedInfoLabel").text
	assert_string_contains(info_text, "Wybrana:")

func test_religion_selected_signal_carries_id():
	var m := await _instance_menu()
	watch_signals(m)
	var first_card: Button = m.get_node("%ReligionGrid").get_child(0)
	first_card.emit_signal("pressed")
	var params = get_signal_parameters(m, "religion_selected", 0)
	assert_typeof(params[0], TYPE_STRING)
	assert_true(params[0].length() > 0)

func test_new_game_starts_with_historical_relations():
	var m := await _instance_menu()
	m._start_game("islam")
	assert_eq(GameState.player_religion_id, "islam")
	assert_eq(DiplomacyManager.new().get_or_create_relation(GameState, "islam", "zoroastrianism").military_tension, 80.0)
	GameState.reset()
