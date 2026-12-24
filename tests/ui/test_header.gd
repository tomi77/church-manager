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

# --- Postęp hegemonii prestiżu (spec 23) ---

func _set_streak(state: Node, religion_id: String, turns: int) -> void:
	state.victory_progress[religion_id] = {"prestige_hegemony_turns": turns}

func _hegemony_label_for(state: Node) -> Label:
	add_child_autofree(state)
	var h := await _instance_header(state)
	return h.get_node("%HegemonyLabel")

func test_header_hegemony_hidden_without_streak():
	var state := _make_state()
	_set_streak(state, "eastern_christianity", 0)
	var label := await _hegemony_label_for(state)
	assert_false(label.visible)

func test_header_hegemony_shows_rival_as_warning():
	var state := _make_state()
	_set_streak(state, "eastern_christianity", 7)
	var label := await _hegemony_label_for(state)
	var rival: Religion = state.get_religion("eastern_christianity")
	assert_true(label.visible)
	assert_eq(label.text, "👑 Hegemonia: %s 7/%d" % [rival.display_name, VictoryManager.PRESTIGE_HEGEMONY_TURNS_REQUIRED])
	assert_eq(label.theme_type_variation, &"Warning")
	assert_ne(label.mouse_filter, Control.MOUSE_FILTER_IGNORE, "tooltip musi działać")

func test_header_hegemony_shows_own_without_warning():
	var state := _make_state()
	_set_streak(state, "islam", 3)
	var label := await _hegemony_label_for(state)
	assert_eq(label.text, "👑 Twoja hegemonia: 3/%d" % VictoryManager.PRESTIGE_HEGEMONY_TURNS_REQUIRED)
	assert_eq(label.theme_type_variation, &"")

func test_header_hegemony_tooltip_explains_rule():
	var state := _make_state()
	_set_streak(state, "islam", 3)
	var label := await _hegemony_label_for(state)
	assert_eq(label.tooltip_text, "%s\nZwycięstwo: prestiż co najmniej %s× wyższy niż u drugiej religii w rankingu, przez %d tur z rzędu.\nPrzerwanie tej przewagi zeruje licznik." % [
		label.text, String.num(VictoryManager.PRESTIGE_HEGEMONY_RATIO).trim_suffix(".0"), VictoryManager.PRESTIGE_HEGEMONY_TURNS_REQUIRED])
	assert_string_contains(label.tooltip_text, "2×")

func test_header_hegemony_follows_leader_change_and_disappears():
	var state := _make_state()
	add_child_autofree(state)
	_set_streak(state, "eastern_christianity", 5)
	var h := await _instance_header(state)
	var label: Label = h.get_node("%HegemonyLabel")
	_set_streak(state, "eastern_christianity", 0)
	_set_streak(state, "islam", 1)
	h.refresh()
	assert_eq(label.theme_type_variation, &"")
	assert_string_starts_with(label.text, "👑 Twoja")
	_set_streak(state, "islam", 0)
	h.refresh()
	assert_false(label.visible)

func test_header_hegemony_ignores_defeated_religion():
	var state := _make_state()
	_set_streak(state, "eastern_christianity", 6)
	state.get_religion("eastern_christianity").defeated_at_turn = 4
	var label := await _hegemony_label_for(state)
	assert_false(label.visible)

func _end_game(state: Node, winner_id: String, reason: String) -> void:
	var outcome := GameOutcome.new()
	outcome.winner_id = winner_id
	outcome.reason = reason
	state.game_outcome = outcome

func test_header_hegemony_keeps_final_count_after_hegemony_win():
	var state := _make_state()
	_set_streak(state, "eastern_christianity", 10)
	_end_game(state, "eastern_christianity", "prestige_hegemony")
	var label := await _hegemony_label_for(state)
	assert_true(label.visible)
	assert_string_ends_with(label.text, "10/10")

func test_header_hegemony_hidden_after_other_game_end():
	var state := _make_state()
	_set_streak(state, "eastern_christianity", 4)
	_end_game(state, "islam", "islam_caliphate")
	var label := await _hegemony_label_for(state)
	assert_false(label.visible)

# Prawdziwy MainShell (marginesy 24 px) w 1280x720: oba ostrzeżenia naraz.
func _assert_both_alerts_fit(faction_name: String, rival_name: String) -> Header:
	var state := _make_state()
	add_child_autofree(state)
	state.current_turn = 120
	state.get_player_religion().prestige = 1170
	var faction: Faction = state.get_player_religion().get_faction("sufis")
	faction.display_name = faction_name
	faction.tension = 90.0
	faction.turns_in_phase3 = 1
	state.get_religion("eastern_christianity").display_name = rival_name
	_set_streak(state, "eastern_christianity", 9)
	var shell: MainShell = load("res://scenes/ui/MainShell.tscn").instantiate()
	add_child_autofree(shell)
	shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
	shell.size = Vector2(1280, 720)
	shell.bind_state(state)
	await get_tree().process_frame
	await get_tree().process_frame
	var h: Header = shell.get_node("%Header")
	var alert: Label = h.get_node("%FactionAlertLabel")
	var hegemony: Label = h.get_node("%HegemonyLabel")
	var button: Button = h.get_node("%EndTurnButton")
	assert_true(alert.visible)
	assert_true(hegemony.visible)
	assert_false(h.get_node("%Spacer").visible)
	assert_lte(button.get_global_rect().end.x, shell.global_position.x + 1280.0, "przycisk w oknie")
	assert_gt(alert.size.x, 300.0, "ostrzeżenie frakcji czytelne")
	assert_gt(hegemony.size.x, 300.0, "hegemonia czytelna")
	assert_lte(alert.get_global_rect().end.x, hegemony.global_position.x, "bez nakładania")
	return h

func test_header_fits_both_alerts_with_long_religion_names():
	var h := await _assert_both_alerts_fit("Cesarze-Teologowie", "Chrześcijaństwo Wschodnie (Cesarze-Teologowie)")
	var label: Label = h.get_node("%HegemonyLabel")
	var width := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
	assert_lte(width, label.size.x, "licznik N/10 nie jest przycięty")

func test_header_fits_both_alerts_with_absurdly_long_names():
	await _assert_both_alerts_fit("Cesarze-Teologowie ".repeat(10), "Chrześcijaństwo Wschodnie ".repeat(10))
