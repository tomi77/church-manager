extends GutTest

const HeaderScene := preload("res://scenes/ui/Header.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")

func _make_state() -> Node:
	var gs: Node = GameStateScript.new()
	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("islam", religions, graph)
	return gs

func _instance_header(state: Node) -> Header:
	var h: Header = HeaderScene.instantiate()
	add_child_autofree(h)
	await get_tree().process_frame
	h.bind_state(state)
	return h

func test_header_renders_player_name():
	var state := _make_state()
	add_child_autofree(state)
	var h := await _instance_header(state)
	var player: Religion = state.get_player_religion()
	assert_eq(h.get_node("%NameLabel").text, player.display_name)
	assert_eq(h.get_node("%IconLabel").text, player.icon)

func test_header_renders_turn():
	var state := _make_state()
	add_child_autofree(state)
	state.current_turn = 14
	var h := await _instance_header(state)
	assert_eq(h.get_node("%TurnLabel").text, "Tura 14")

func test_header_renders_prestige():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 285
	var h := await _instance_header(state)
	assert_eq(h.get_node("%PrestigeLabel").text, "⚑ 285")

func test_header_wars_label_red_when_active():
	var state := _make_state()
	add_child_autofree(state)
	var war := War.new()
	war.attacker_id = "islam"
	war.defender_id = "zoroastrianism"
	war.state = "BATTLING"
	state.active_wars.append(war)
	var h := await _instance_header(state)
	assert_eq(h.get_node("%WarsLabel").text, "⚔ 1 wojna")
	assert_almost_eq(h.get_node("%WarsLabel").modulate.r, 1.0, 0.01)

func test_header_wars_label_gray_when_no_active():
	var state := _make_state()
	add_child_autofree(state)
	var h := await _instance_header(state)
	assert_eq(h.get_node("%WarsLabel").text, "⚔ brak wojen")
	assert_lt(h.get_node("%WarsLabel").modulate.r, 1.0)

func test_header_faction_alert_visible_when_tension_over_80():
	var state := _make_state()
	add_child_autofree(state)
	var player: Religion = state.get_player_religion()
	player.factions[0].tension = 85.0
	player.factions[0].influence = 50.0	 # dominant
	var h := await _instance_header(state)
	assert_true(h.get_node("%FactionAlertLabel").visible)

func test_header_faction_alert_hidden_when_low_tension():
	var state := _make_state()
	add_child_autofree(state)
	var h := await _instance_header(state)
	assert_false(h.get_node("%FactionAlertLabel").visible)

func test_header_end_turn_button_emits_signal():
	var state := _make_state()
	add_child_autofree(state)
	var h := await _instance_header(state)
	watch_signals(h)
	h.get_node("%EndTurnButton").emit_signal("pressed")
	assert_signal_emitted(h, "turn_ended")

func test_header_end_turn_advances_turn():
	var state := _make_state()
	add_child_autofree(state)
	var initial_turn: int = state.current_turn
	var h := await _instance_header(state)
	h.get_node("%EndTurnButton").emit_signal("pressed")
	assert_eq(state.current_turn, initial_turn + 1)

func test_header_alerts_non_dominant_faction_with_display_name():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().get_faction("sufis").tension = 90.0
	var h := await _instance_header(state)
	var alert: Label = h.get_node("%FactionAlertLabel")
	assert_true(alert.visible)
	assert_eq(alert.text, "⚠ Frakcja Sufici: napięcie 90")

# sufis po turze ostrzegawczej, islam ma dwie prowincje: rozłam możliwy.
func _make_sufis_imminent(state: Node, tension: float) -> void:
	var sufis: Faction = state.get_player_religion().get_faction("sufis")
	sufis.tension = tension
	sufis.turns_in_phase3 = 1
	var i := 0
	for prov: Province in state.province_graph.all_provinces():
		prov.owner = "islam" if i < 2 else "zoroastrianism"
		i += 1

func test_header_alert_prefers_splitting_faction_over_more_tense():
	var state := _make_state()
	add_child_autofree(state)
	_make_sufis_imminent(state, 90.0)
	state.get_player_religion().get_faction("ulama").tension = 99.0
	var h := await _instance_header(state)
	assert_eq(h.get_node("%FactionAlertLabel").text, "⚠ Sufici: schizma w następnej turze!")
	TurnManager.new().process_turn(state)
	assert_null(state.get_player_religion().get_faction("sufis"))

func test_header_alert_no_schism_text_when_tension_will_decay():
	var state := _make_state()
	add_child_autofree(state)
	_make_sufis_imminent(state, 85.5)
	var h := await _instance_header(state)
	assert_eq(h.get_node("%FactionAlertLabel").text, "⚠ Frakcja Sufici: napięcie 85")

# Późna gra w Cesarstwie: długa nazwa frakcji nie może wypchnąć przycisku poza 1280 px.
func _assert_header_fits_viewport(faction_name: String) -> void:
	var state: Node = GameStateScript.new()
	state.initialize("eastern_christianity",
		ReligionLoader.load_from_file("res://data/religions_historical.json"),
		ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json"))
	add_child_autofree(state)
	state.current_turn = 120
	var player: Religion = state.get_player_religion()
	player.prestige = 1170
	var faction: Faction = player.get_faction("cesarze_teologowie")
	faction.display_name = faction_name
	faction.influence = 0.4
	faction.tension = 90.0
	faction.turns_in_phase3 = 1
	var h := await _instance_header(state)
	h.size = Vector2(1280, 32)
	await get_tree().process_frame
	await get_tree().process_frame
	var alert: Label = h.get_node("%FactionAlertLabel")
	var button: Button = h.get_node("%EndTurnButton")
	assert_lte(h.get_combined_minimum_size().x, 1280.0, "minimum nagłówka")
	assert_lte(button.position.x + button.size.x, 1280.0, "przycisk w oknie")
	assert_gt(alert.size.x, 100.0, "ostrzeżenie widoczne")
	var full := "⚠ %s: schizma w następnej turze!" % faction_name
	assert_eq(alert.text, full)
	assert_eq(alert.tooltip_text, full)
	assert_ne(alert.mouse_filter, Control.MOUSE_FILTER_IGNORE, "tooltip musi działać")

func test_header_fits_viewport_with_late_game_schism_warning():
	await _assert_header_fits_viewport("Cesarze-Teologowie")

func test_header_fits_viewport_with_very_long_faction_name():
	await _assert_header_fits_viewport("Cesarze-Teologowie ".repeat(10))

func test_header_alert_picks_most_tense_faction():
	var state := _make_state()
	add_child_autofree(state)
	var player: Religion = state.get_player_religion()
	player.get_faction("ulama").tension = 85.0
	player.get_faction("sufis").tension = 95.0
	var h := await _instance_header(state)
	assert_eq(h.get_node("%FactionAlertLabel").text, "⚠ Frakcja Sufici: napięcie 95")
