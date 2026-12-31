extends GutTest

const StartMenuScene := preload("res://scenes/ui/StartMenu.tscn")
const InputGuard := preload("res://tests/ui/input_guard.gd")

# Prawdziwy ekran, tylko bez zmiany sceny na końcu.
class QuietMenu extends StartMenu:
	var opened: int = 0
	var quits: int = 0

	func _open_game() -> void:
		opened += 1

	func _quit_game() -> void:
		quits += 1

func after_each() -> void:
	GameState.reset()

func _instance_menu() -> StartMenu:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	add_child_autofree(viewport)
	var scene: Control = StartMenuScene.instantiate()
	scene.set_script(QuietMenu)
	var m: StartMenu = scene
	viewport.add_child(m)
	await get_tree().process_frame
	await get_tree().process_frame
	return m

func _map(m: StartMenu) -> ReligionMap:
	return m.get_node("%ReligionMap")

func _card(m: StartMenu) -> ReligionCard:
	return m.get_node("%Card")

func _text(m: StartMenu, label: String) -> String:
	return _card(m).get_node("%" + label).text

func _click(m: StartMenu, at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		m.get_viewport().push_input(event, true)

func _click_name(m: StartMenu, id: String) -> void:
	_click(m, _map(m).global_position + _map(m).name_rect(id).get_center())

func _key(m: StartMenu, code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		m.get_viewport().push_input(event, true)

func test_the_map_shows_7_playable_religions_and_no_card() -> void:
	var m := await _instance_menu()
	assert_eq(_map(m).area_ids().size(), 7)
	assert_false(_card(m).visible)
	assert_false(m.get_node("%CloseButton").is_visible_in_tree())

func test_people_move_from_the_start() -> void:
	var m := await _instance_menu()
	var people: MapPeopleLayer = _map(m).get_node("%People")
	assert_gt(people.scenes.size(), 0)
	assert_true(people.is_processing())

func test_with_provinces_drops_landless_religions() -> void:
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	var all := ReligionLoader.load_from_file("res://data/religions_historical.json")
	var ids: Array = ReligionLoader.with_provinces(all, graph).map(func(r): return r.id)
	assert_eq(ids.size(), 7)
	assert_false(ids.has("buddhism"))
	assert_true(ids.has("slavic_paganism"))

func test_a_click_opens_the_card() -> void:
	var m := await _instance_menu()
	watch_signals(m)
	_click_name(m, "coptic_christianity")
	assert_signal_emitted_with_parameters(m, "religion_selected", ["coptic_christianity"])
	assert_true(_card(m).visible)
	assert_eq(_text(m, "IconLabel"), "☥")
	assert_eq(_text(m, "NameLabel"), "Koptyjski Kościół")
	assert_eq(_text(m, "ProvincesLabel"), "Prowincje: 3")
	assert_eq(_text(m, "ProvinceNamesLabel"), "Egipt, Aleksandria, Abisynia")
	assert_eq(_text(m, "VictoryNameLabel"), "Cytadela Pustelnicza")
	assert_eq(_text(m, "VictoryRuleLabel"), "Aleksandria, Egipt, Abisynia; razem co najmniej %d prowincji; " % VictoryManager.COPTIC_PROVINCES_REQUIRED
		+ "Transcendencja ≥%d; " % VictoryManager.COPTIC_AXIS_D_REQUIRED
		+ "komplet frakcji, każda z napięciem <%d.\n" % VictoryManager.COPTIC_FACTION_TENSION_MAX + _hold_lines())
	assert_eq(_map(m).covered_right, 330.0)

# Dwa zdania wspólne dla własnych zwycięstw (spec 23, etap 9b-2).
func _hold_lines() -> String:
	return "Utrzymaj to przez %d kolejnych tur.\n" % VictoryManager.UNIQUE_VICTORY_TURNS_REQUIRED \
			+ "Ziemie wasali się liczą. Z patronem tak nie wygrasz."

func test_the_chosen_land_moves_out_from_under_the_card() -> void:
	var m := await _instance_menu()
	assert_gt(_map(m).name_rect("zoroastrianism").end.x, _map(m).size.x - 330.0, "bez tego test niczego nie sprawdza")
	_click_name(m, "zoroastrianism")
	assert_lte(_map(m).name_rect("zoroastrianism").end.x, _map(m).size.x - 330.0)

func _town(m: StartMenu, province_id: String) -> Vector2:
	return _map(m).to_view(MapGeometry.shared().town(province_id))

# Ustawia miasto w punkcie widoku i klika je. Zwraca miejsce sprzed kliknięcia, bo brzeg mapy może je przesunąć.
func _click_town(m: StartMenu, province_id: String, ratio: float, at: Vector2) -> Vector2:
	m.close_card()
	_map(m).show_whole_map()
	_map(m).zoom_at(Vector2.ZERO, ratio)
	_map(m).pan(at - _town(m, province_id))
	var before := _town(m, province_id)
	_click(m, _map(m).global_position + before)
	return before

func test_the_clicked_place_stays_beside_the_card() -> void:
	var m := await _instance_menu()
	var beside := Rect2(Vector2.ZERO, _map(m).size - Vector2(330, 0))
	for ratio: float in [3.0, 6.0]:
		for id: String in _map(m)._owners:
			var before := _click_town(m, id, ratio, _map(m).size * Vector2(0.85, 0.5))
			assert_gt(before.x, beside.end.x, "bez tego test niczego nie sprawdza: " + id)
			assert_true(_card(m).visible, id)
			assert_true(beside.has_point(_town(m, id)), "%s ×%d: %s" % [id, ratio, _town(m, id)])

func test_a_click_beside_the_card_does_not_move_a_land_too_big_to_fit() -> void:
	var m := await _instance_menu()
	var before := _click_town(m, "libia", 3.0, _map(m).size * Vector2(0.3, 0.5))
	assert_eq(_card(m).religion_id, "eastern_christianity")
	assert_almost_eq(_town(m, "libia"), before, Vector2(0.5, 0.5))

func test_the_keyboard_still_centers_a_land_too_big_to_fit() -> void:
	var m := await _instance_menu()
	_click_town(m, "libia", 3.0, _map(m).size * Vector2(0.3, 0.5))	# wcześniejsze kliknięcie nie może mieć wpływu
	m.close_card()
	_map(m)._names["eastern_christianity"].grab_focus()
	_key(m, KEY_ENTER)
	assert_true(_card(m).visible)
	var center := _map(m).to_view(_map(m)._focus_box("eastern_christianity").get_center())
	assert_almost_eq(center, (_map(m).size - Vector2(330, 0)) * 0.5, Vector2(0.5, 0.5))

func test_another_religion_replaces_the_card() -> void:
	var m := await _instance_menu()
	_click_name(m, "coptic_christianity")
	_click_name(m, "islam")
	assert_eq(_card(m).religion_id, "islam")
	assert_eq(_text(m, "VictoryNameLabel"), "Pełen Kalifat")
	assert_eq(_text(m, "VictoryRuleLabel"), "Mekka, Jerozolima; razem co najmniej %d prowincje.\n" % VictoryManager.ISLAM_PROVINCES_REQUIRED + _hold_lines())

func test_the_card_describes_the_trait() -> void:
	var m := await _instance_menu()
	_map(m)._select("coptic_christianity")
	assert_eq(_text(m, "TraitLabel"), "Cecha: Pamięć Pustynna. Obca presja w prowincjach tej religii rośnie o 25% wolniej.")

func test_the_card_describes_the_own_action() -> void:
	var m := await _instance_menu()
	_map(m)._select("slavic_paganism")
	assert_eq(_text(m, "ActionLabel"), "Akcja: Święto Kupały. Napięcie wszystkich frakcji spada o 10.")

func test_every_card_fits_in_the_smallest_window() -> void:
	var m := await _instance_menu()
	for id: String in _map(m).area_ids():
		_map(m)._select(id)
		await get_tree().process_frame
		await get_tree().process_frame
		assert_string_ends_with(_text(m, "VictoryRuleLabel"), _hold_lines())
		assert_lte(_card(m).size.y, _map(m).size.y, id)
		assert_eq(_card(m).size.x, 330.0, id)

func test_the_card_closes_with_escape_button_and_sea() -> void:
	var m := await _instance_menu()
	var ways := {
		"Esc": func() -> void: _key(m, KEY_ESCAPE),
		"×": func() -> void: _click(m, m.get_node("%CloseButton").get_global_rect().get_center()),
		"morze": func() -> void: _click(m, _map(m).global_position + Vector2(20, 200)),
	}
	for way: String in ways:
		_click_name(m, "coptic_christianity")
		await get_tree().process_frame
		assert_true(_card(m).visible)
		ways[way].call()
		assert_false(_card(m).visible, way)
		assert_false(m.get_node("%CloseButton").is_visible_in_tree(), way)
		assert_eq(_map(m).selected_id, "", way)
		assert_eq(_map(m).covered_right, 0.0, way)
		assert_eq(m.get_viewport().gui_get_focus_owner(), _map(m), way)

func test_start_waits_a_moment_after_the_card_opens() -> void:
	var m := await _instance_menu()
	_click_name(m, "islam")
	InputGuard.prolong(_card(m))
	_card(m).get_node("%StartButton").emit_signal("pressed")
	assert_eq(m.opened, 0)
	InputGuard.expire(_card(m))
	_click_name(m, "coptic_christianity")	# mysz zmienia religię w otwartej karcie bez blokady
	_card(m).get_node("%StartButton").emit_signal("pressed")
	assert_eq(m.opened, 1)
	assert_eq(GameState.player_religion_id, "coptic_christianity")

func test_the_keyboard_alone_starts_a_game() -> void:
	var m := await _instance_menu()
	_key(m, KEY_TAB)
	_key(m, KEY_ENTER)
	assert_true(_card(m).visible)
	assert_eq(m.get_viewport().gui_get_focus_owner(), _card(m).get_node("%StartButton"))
	InputGuard.prolong(_card(m))
	_key(m, KEY_ENTER)
	assert_eq(m.opened, 0, "podwójny Enter")
	InputGuard.expire(_card(m))
	_key(m, KEY_ENTER)
	assert_eq(m.opened, 1)

func test_a_double_enter_on_another_name_does_not_start() -> void:
	var m := await _instance_menu()
	_click_name(m, "islam")
	InputGuard.expire(_card(m))
	_map(m)._names["coptic_christianity"].grab_focus()
	_key(m, KEY_ENTER)
	assert_eq(_card(m).religion_id, "coptic_christianity")
	assert_gt(_card(m)._guard_until_msec, 0)

func test_the_mouse_does_not_move_focus_to_start() -> void:
	var m := await _instance_menu()
	_click_name(m, "islam")
	assert_eq(m.get_viewport().gui_get_focus_owner(), _map(m))

func test_the_preview_leaves_the_game_state_alone() -> void:
	GameState.reset()
	var m := await _instance_menu()
	_click_name(m, "islam")
	assert_eq(GameState.player_religion_id, "")
	assert_null(GameState.province_graph)
	assert_true(GameState.all_religions().is_empty())
	assert_true(GameState.relations.is_empty())

func test_new_game_starts_with_historical_relations() -> void:
	var m := await _instance_menu()
	m._start_game("islam")
	assert_eq(GameState.player_religion_id, "islam")
	assert_eq(DiplomacyManager.new().get_or_create_relation(GameState, "islam", "zoroastrianism").military_tension, 80.0)

func test_the_close_button_lies_inside_the_card() -> void:
	var m := await _instance_menu()
	_map(m)._select("western_christianity")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(m.get_node("%Card").get_global_rect().encloses(m.get_node("%CloseButton").get_global_rect()))

func test_the_web_version_has_no_quit_button() -> void:
	GameMenu.quit_available = false
	var m := await _instance_menu()
	GameMenu.quit_available = true
	assert_false(m.get_node("%QuitButton").visible)

func test_the_quit_button_leaves_the_game_and_stays_clear_of_the_card() -> void:
	var m := await _instance_menu()
	var quit: Button = m.get_node("%QuitButton")
	_click_name(m, "islam")
	await get_tree().process_frame
	assert_true(_card(m).visible)
	assert_false(quit.get_global_rect().intersects(_card(m).get_global_rect()))
	assert_true(Rect2(0, 0, 1280, 720).encloses(quit.get_global_rect()))
	_click(m, quit.get_global_rect().get_center())
	assert_eq(m.quits, 1)

func test_the_version_is_shown() -> void:
	assert_eq(UIConstants.version_text("0.4.1"), "Wersja 0.4.1")
	assert_eq(UIConstants.version_text(""), "Wersja robocza")
	var m := await _instance_menu()
	var label: Label = m.get_node("%VersionLabel")
	assert_true(label.is_visible_in_tree())
	assert_ne(label.text, "")
