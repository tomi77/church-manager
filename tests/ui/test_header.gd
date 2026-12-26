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

# --- Postęp do zwycięstwa (spec 23 etap 3c) ---

const EAST := "eastern_christianity"

func _set_counter(state: Node, religion_id: String, counter: String, turns: int) -> void:
	if not state.victory_progress.has(religion_id):
		state.victory_progress[religion_id] = {}
	state.victory_progress[religion_id][counter] = turns

func _required(counter: String) -> int:
	for entry: Dictionary in VictoryManager.VICTORY_COUNTERS:
		if entry["counter"] == counter:
			return entry["required"]
	return 0

# Licznik, któremu brakuje `left` tur do wygranej, niezależnie od progu.
func _set_left(state: Node, religion_id: String, counter: String, left: int) -> void:
	_set_counter(state, religion_id, counter, _required(counter) - left)

func _header_for(state: Node) -> Header:
	add_child_autofree(state)
	return await _instance_header(state)

func test_turns_text_uses_polish_plural() -> void:
	var expected := {1: "1 turę", 2: "2 tury", 4: "4 tury", 5: "5 tur", 11: "11 tur", 12: "12 tur",
		14: "14 tur", 19: "19 tur", 21: "21 tur", 22: "22 tury", 49: "49 tur"}
	for n: int in expected:
		assert_eq(UIConstants.turns_text(n), expected[n])

func test_header_victory_progress_hidden_without_counters() -> void:
	var state := _make_state()
	_set_counter(state, EAST, "prestige_hegemony_turns", 0)
	var h := await _header_for(state)
	assert_false(h.get_node("%RivalVictoryLabel").visible)
	assert_false(h.get_node("%OwnVictoryLabel").visible)
	assert_true(h.get_node("%Spacer").visible)

func test_header_shows_rival_progress_as_warning() -> void:
	var state := _make_state()
	state.get_religion(EAST).prestige = 100000
	_set_left(state, EAST, "prestige_hegemony_turns", 3)
	var h := await _header_for(state)
	var label: Label = h.get_node("%RivalVictoryLabel")
	assert_true(label.visible)
	assert_eq(label.text, "👑 Za 3 tury wygra: %s" % state.get_religion(EAST).display_name)
	assert_eq(label.theme_type_variation, &"Warning")
	assert_ne(label.mouse_filter, Control.MOUSE_FILTER_IGNORE, "tooltip musi działać")
	assert_false(h.get_node("%OwnVictoryLabel").visible)

func test_header_shows_own_progress_without_warning() -> void:
	var state := _make_state()
	state.get_player_religion().prestige = 100000
	_set_left(state, "islam", "prestige_hegemony_turns", 5)
	var h := await _header_for(state)
	var label: Label = h.get_node("%OwnVictoryLabel")
	assert_true(label.visible)
	assert_eq(label.text, "👑 Za 5 tur wygrasz")
	assert_eq(label.theme_type_variation, &"")
	assert_true(h.get_node("%Spacer").visible, "sam własny postęp nie wypełnia wiersza")
	assert_ne(label.mouse_filter, Control.MOUSE_FILTER_IGNORE, "tooltip musi działać")
	assert_false(h.get_node("%RivalVictoryLabel").visible)

# Lista oznacza warunki niespełnione, więc testy ustawiają też prowincje i prestiż.
func _islam_owns_the_rest(state: Node) -> void:
	for province: Province in state.province_graph.all_provinces():
		if province.id != "konstantynopol" and not VictoryManager.SLAVIC_SACRED_GROVES_IDS.has(province.id):
			province.owner = "islam"

# Najszersza nazwa religii, jaka może powstać w grze: „Plemienna Starszyzna (Schizma)”.
func _slavic_schism(state: Node, birth_turn: int) -> Religion:
	var slavs: Religion = state.get_religion("slavic_paganism")
	state.current_turn = birth_turn
	var child := SchismManager.new().trigger_schism(slavs.get_faction("plemienna_starszyzna"), slavs, state)
	child.prestige = 100000
	return child

func _many_counters_state() -> Node:
	var state := _make_state()
	_islam_owns_the_rest(state)
	state.get_religion(EAST).prestige = 100000
	state.get_religion("slavic_paganism").homeland_secured = true
	_set_left(state, EAST, "prestige_hegemony_turns", 4)
	_set_left(state, "slavic_paganism", "slavic_sacred_groves_turns", 1)
	_set_left(state, "islam", "holy_land_turns", 15)
	_set_left(state, "islam", "domination_turns", 2)
	return state

func test_header_picks_the_nearest_rival_and_the_nearest_own_victory() -> void:
	var state := _many_counters_state()
	var h := await _header_for(state)
	assert_eq(h.get_node("%RivalVictoryLabel").text,
		"👑 Za 1 turę wygra: %s" % state.get_religion("slavic_paganism").display_name)
	assert_eq(h.get_node("%OwnVictoryLabel").text, "👑 Za 2 tury wygrasz")

func test_header_tooltip_lists_every_progress_with_its_rule() -> void:
	var state := _many_counters_state()
	var h := await _header_for(state)
	var tooltip: String = h.get_node("%RivalVictoryLabel").tooltip_text
	assert_eq(h.get_node("%OwnVictoryLabel").tooltip_text, tooltip)
	var east_name: String = state.get_religion(EAST).display_name
	for expected: Array in [
			[east_name + ": Hegemonia prestiżu", "prestige_hegemony_turns", 4],
			[state.get_religion("slavic_paganism").display_name + ": Ziemia Świętych Gajów", "slavic_sacred_groves_turns", 1],
			["Ty: Dominacja terytorialna", "domination_turns", 2],
			["Ty: Święta Ziemia", "holy_land_turns", 15]]:
		var required := _required(expected[1])
		assert_string_contains(tooltip, "%s %d/%d, za %s" % [
			expected[0], required - expected[2], required, UIConstants.turns_text(expected[2])])
	var entries := VictoryManager.new().victory_progress_list(state)
	assert_eq(entries.size(), 4)
	for entry: Dictionary in entries:
		assert_string_contains(tooltip, entry["rule"])
	assert_false(tooltip.contains("wygra pierwszy z listy"), "bez remisu")
	assert_string_contains(tooltip, "Gra kończy się przy pierwszej wygranej.")
	assert_string_ends_with(tooltip, "Utrata warunku zeruje licznik.")

func test_header_victory_progress_follows_changes_and_disappears() -> void:
	var state := _make_state()
	state.get_religion(EAST).prestige = 100000
	_set_counter(state, EAST, "prestige_hegemony_turns", 5)
	var h := await _header_for(state)
	assert_true(h.get_node("%RivalVictoryLabel").visible)
	state.get_religion(EAST).prestige = 0
	_set_counter(state, EAST, "prestige_hegemony_turns", 0)
	state.get_player_religion().prestige = 100000
	_set_left(state, "islam", "prestige_hegemony_turns", 9)
	h.refresh()
	assert_false(h.get_node("%RivalVictoryLabel").visible)
	assert_eq(h.get_node("%OwnVictoryLabel").text, "👑 Za 9 tur wygrasz")
	_set_counter(state, "islam", "prestige_hegemony_turns", 0)
	h.refresh()
	assert_false(h.get_node("%OwnVictoryLabel").visible)

const RIVAL_UNMET_NOTE := "warunek teraz niespełniony; licznik wyzeruje się na koniec tury, jeśli go nie odzyska."
const OWN_UNMET_NOTE := "warunek teraz niespełniony; licznik wyzeruje się na koniec tury, jeśli go nie odzyskasz."

# Akcje gracza i decyzje wojenne odświeżają nagłówek bez process_turn, więc licznik jeszcze stoi.
func test_header_marks_progress_broken_during_the_turn() -> void:
	var state := _make_state()
	state.get_religion(EAST).prestige = 100000
	_set_left(state, EAST, "prestige_hegemony_turns", 3)
	var h := await _header_for(state)
	var label: Label = h.get_node("%RivalVictoryLabel")
	assert_false(label.tooltip_text.contains("niespełniony"))
	state.get_religion(EAST).prestige = 0
	h.refresh()
	assert_true(label.visible)
	assert_eq(label.text, "👑 Może za 3 tury wygra: %s" % state.get_religion(EAST).display_name)
	assert_string_contains(label.tooltip_text, RIVAL_UNMET_NOTE)

func test_header_marks_own_broken_progress() -> void:
	var state := _make_state()
	_set_left(state, "islam", "prestige_hegemony_turns", 1)
	state.get_player_religion().prestige = 0
	var h := await _header_for(state)
	var label: Label = h.get_node("%OwnVictoryLabel")
	assert_true(label.visible)
	assert_eq(label.text, "👑 Może za 1 turę wygrasz")
	assert_string_contains(label.tooltip_text, OWN_UNMET_NOTE)

# Niespełniony licznik z mniejszą liczbą tur nie zasłania spełnionego zagrożenia.
func test_header_prefers_a_met_rival_over_a_nearer_unmet_one() -> void:
	var state := _make_state()
	state.get_religion(EAST).prestige = 100000
	_set_left(state, EAST, "prestige_hegemony_turns", 9)
	_set_left(state, "western_christianity", "holy_land_turns", 1)
	var h := await _header_for(state)
	var label: Label = h.get_node("%RivalVictoryLabel")
	assert_eq(label.text, "👑 Za 9 tur wygra: %s" % state.get_religion(EAST).display_name)
	assert_string_contains(label.tooltip_text, GameOverDialog.reason_name("holy_land"))

func test_header_prefers_a_met_own_victory_over_a_nearer_unmet_one() -> void:
	var state := _make_state()
	state.get_player_religion().prestige = 100000
	_set_left(state, "islam", "prestige_hegemony_turns", 9)
	_set_left(state, "islam", "holy_land_turns", 1)
	var h := await _header_for(state)
	assert_eq(h.get_node("%OwnVictoryLabel").text, "👑 Za 9 tur wygrasz")

# Remis tłumi napis tylko między dwoma spełnionymi.
func test_header_shows_both_on_a_tie_between_met_and_unmet() -> void:
	var state := _make_state()
	state.get_player_religion().prestige = 100000
	_set_left(state, "islam", "prestige_hegemony_turns", 2)
	_set_left(state, EAST, "holy_land_turns", 2)
	var h := await _header_for(state)
	assert_eq(h.get_node("%OwnVictoryLabel").text, "👑 Za 2 tury wygrasz")
	assert_eq(h.get_node("%RivalVictoryLabel").text,
		"👑 Może za 2 tury wygra: %s" % state.get_religion(EAST).display_name)
	assert_true(h.get_node("%RivalVictoryLabel").visible)
	assert_false(h.get_node("%OwnVictoryLabel").tooltip_text.contains("wygra pierwszy z listy"))

# Oba niespełnione: wygra ten, kto odzyska warunek, więc żaden nie znika (ID rywala przed i po islamie).
func test_header_shows_both_on_an_unmet_tie() -> void:
	for rival_id: String in [EAST, "western_christianity"]:
		var state := _make_state()
		_set_left(state, "islam", "holy_land_turns", 2)
		_set_left(state, rival_id, "holy_land_turns", 2)
		var h := await _header_for(state)
		assert_true(h.get_node("%RivalVictoryLabel").visible, rival_id)
		assert_true(h.get_node("%OwnVictoryLabel").visible, rival_id)
		assert_false(h.get_node("%OwnVictoryLabel").tooltip_text.contains("wygra pierwszy z listy"), rival_id)

# W jednej turze wygra tylko mniejsze ID: eastern_christianity < islam < slavic_paganism.
func test_header_promises_only_one_winner_on_a_tie() -> void:
	var state := _many_counters_state()
	_set_left(state, "slavic_paganism", "slavic_sacred_groves_turns", 2)
	var h := await _header_for(state)
	assert_eq(h.get_node("%OwnVictoryLabel").text, "👑 Za 2 tury wygrasz")
	assert_false(h.get_node("%RivalVictoryLabel").visible)
	assert_string_contains(h.get_node("%OwnVictoryLabel").tooltip_text, "wygra pierwszy z listy")
	_set_left(state, EAST, "prestige_hegemony_turns", 2)
	h.refresh()
	assert_eq(h.get_node("%RivalVictoryLabel").text, "👑 Za 2 tury wygra: %s" % state.get_religion(EAST).display_name)
	assert_true(h.get_node("%RivalVictoryLabel").visible)
	assert_false(h.get_node("%OwnVictoryLabel").visible)

func test_header_tooltip_explains_the_schism_grace() -> void:
	var state := _make_state()
	var child := _slavic_schism(state, 1)
	_set_left(state, child.id, "prestige_hegemony_turns", 5)
	var h := await _header_for(state)
	var label: Label = h.get_node("%RivalVictoryLabel")
	var grace := UIConstants.turns_text(VictoryManager.SCHISM_GRACE_TURNS)
	assert_eq(label.text, "👑 Za %s wygra: %s" % [grace, child.display_name])
	assert_string_contains(label.tooltip_text, "za %s (do tego czasu nie może wygrać: okres ochronny po schizmie)" % grace)
	state.current_turn = child.birth_turn + VictoryManager.SCHISM_GRACE_TURNS
	h.refresh()
	assert_eq(label.text, "👑 Za 5 tur wygra: %s" % child.display_name)
	assert_false(label.tooltip_text.contains("okres ochronny"))

func test_header_victory_progress_ignores_defeated_religion() -> void:
	var state := _make_state()
	state.get_religion(EAST).prestige = 100000
	_set_counter(state, EAST, "prestige_hegemony_turns", 6)
	var h := await _header_for(state)
	assert_true(h.get_node("%RivalVictoryLabel").visible)
	state.get_religion(EAST).defeated_at_turn = 4
	h.refresh()
	assert_false(h.get_node("%RivalVictoryLabel").visible)

func test_header_victory_progress_hidden_after_any_game_end() -> void:
	for reason: String in ["prestige_hegemony", "islam_caliphate", "turn_limit"]:
		var state := _many_counters_state()
		assert_eq(VictoryManager.new().victory_progress_list(state).size(), 4)
		var outcome := GameOutcome.new()
		outcome.winner_id = EAST
		outcome.reason = reason
		state.game_outcome = outcome
		var h := await _header_for(state)
		assert_false(h.get_node("%RivalVictoryLabel").visible, reason)
		assert_false(h.get_node("%OwnVictoryLabel").visible, reason)

# Liczba na ekranie = liczba kliknięć „Zakończ turę” do końca gry.
func test_header_countdown_matches_end_turn_clicks() -> void:
	var state := _make_state()
	state.get_religion(EAST).prestige = 100000
	var h := await _header_for(state)
	var label: Label = h.get_node("%RivalVictoryLabel")
	var button: Button = h.get_node("%EndTurnButton")
	button.emit_signal("pressed")
	for left in range(VictoryManager.PRESTIGE_HEGEMONY_TURNS_REQUIRED - 1, 0, -1):
		assert_null(state.game_outcome, "zostało %d" % left)
		assert_string_starts_with(label.text, "👑 Za %s wygra: " % UIConstants.turns_text(left))
		button.emit_signal("pressed")
	assert_not_null(state.game_outcome)
	if state.game_outcome != null:
		assert_eq(state.game_outcome.winner_id, EAST)
	assert_false(label.visible)

func test_header_shows_no_resources_or_food() -> void:
	var state := _make_state()
	add_child_autofree(state)
	var h := await _instance_header(state)
	for label: Label in h.find_children("*", "Label", true, false):
		assert_false(label.text.contains("📦") or label.text.contains("🌾"), str(label.name))

# Prawdziwy MainShell (marginesy 24 px) w 1280x720: ostrzeżenie frakcji, rywal i własny postęp naraz.
func _assert_all_alerts_fit(faction_name: String, rival_name: String = "", unmet: bool = false) -> Header:
	var state := _make_state()
	add_child_autofree(state)
	# Komplet świętych miejsc, a przy okazji dwie prowincje, których wymaga rozłam.
	_islam_owns_the_rest(state)
	var rival_religion := _slavic_schism(state, 100)
	if rival_name != "":
		rival_religion.display_name = rival_name
	state.current_turn = 120
	state.get_player_religion().prestige = 1170
	var faction: Faction = state.get_player_religion().get_faction("sufis")
	faction.display_name = faction_name
	faction.tension = 90.0
	faction.turns_in_phase3 = 1
	_set_left(state, rival_religion.id, "prestige_hegemony_turns", 9)
	_set_left(state, "islam", "holy_land_turns", 19)
	if unmet:
		# Rywal bez przewagi prestiżu, gracz bez świętych miejsc.
		rival_religion.prestige = 0
		for province: Province in state.province_graph.provinces_with_owner("islam"):
			if province.is_holy_site:
				province.owner = "zoroastrianism"
	var shell: MainShell = load("res://scenes/ui/MainShell.tscn").instantiate()
	add_child_autofree(shell)
	shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
	shell.size = Vector2(1280, 720)
	shell.bind_state(state)
	await get_tree().process_frame
	await get_tree().process_frame
	var h: Header = shell.get_node("%Header")
	var alert: Label = h.get_node("%FactionAlertLabel")
	var rival: Label = h.get_node("%RivalVictoryLabel")
	var own: Label = h.get_node("%OwnVictoryLabel")
	var button: Button = h.get_node("%EndTurnButton")
	for label: Label in [alert, rival, own]:
		assert_true(label.visible, label.name)
	assert_false(h.get_node("%Spacer").visible)
	assert_lte(button.get_global_rect().end.x, shell.global_position.x + 1280.0, "przycisk w oknie")
	assert_gt(alert.size.x, 300.0, "ostrzeżenie frakcji czytelne")
	assert_gt(rival.size.x, 300.0, "rywal czytelny")
	assert_lte(alert.get_global_rect().end.x, rival.global_position.x, "bez nakładania")
	assert_lte(rival.get_global_rect().end.x, own.global_position.x, "bez nakładania")
	assert_lte(own.get_global_rect().end.x, button.global_position.x, "własny postęp przed przyciskiem")
	return h

func _text_width(label: Label) -> float:
	return label.get_theme_font("font").get_string_size(
		label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x

func test_header_fits_all_alerts_with_the_longest_real_names() -> void:
	var h := await _assert_all_alerts_fit("Plemienna Starszyzna")
	assert_eq(h.get_node("%RivalVictoryLabel").text, "👑 Za 9 tur wygra: Plemienna Starszyzna (Schizma)")
	assert_eq(h.get_node("%FactionAlertLabel").text, "⚠ Plemienna Starszyzna: schizma w następnej turze!")
	for label_name: String in ["%FactionAlertLabel", "%RivalVictoryLabel", "%OwnVictoryLabel"]:
		var label: Label = h.get_node(label_name)
		assert_lte(_text_width(label), label.size.x, label_name + " nie jest przycięty")

func test_header_fits_unmet_progress_with_the_longest_real_names() -> void:
	var h := await _assert_all_alerts_fit("Plemienna Starszyzna", "", true)
	assert_eq(h.get_node("%RivalVictoryLabel").text, "👑 Może za 9 tur wygra: Plemienna Starszyzna (Schizma)")
	assert_eq(h.get_node("%OwnVictoryLabel").text, "👑 Może za 19 tur wygrasz")
	for label_name: String in ["%FactionAlertLabel", "%RivalVictoryLabel", "%OwnVictoryLabel"]:
		var label: Label = h.get_node(label_name)
		assert_lte(_text_width(label), label.size.x, label_name + " nie jest przycięty")

func test_header_fits_unmet_progress_with_absurdly_long_names() -> void:
	var h := await _assert_all_alerts_fit("Cesarze-Teologowie ".repeat(10), "Plemienna Starszyzna ".repeat(10), true)
	assert_string_starts_with(h.get_node("%RivalVictoryLabel").text, "👑 Może za 9 tur wygra: ")

# Liczba tur stoi na początku, więc przycięcie długiej nazwy jej nie zasłoni.
func test_header_fits_all_alerts_with_absurdly_long_names() -> void:
	var h := await _assert_all_alerts_fit("Cesarze-Teologowie ".repeat(10), "Plemienna Starszyzna ".repeat(10))
	assert_string_starts_with(h.get_node("%RivalVictoryLabel").text, "👑 Za 9 tur wygra: ")
