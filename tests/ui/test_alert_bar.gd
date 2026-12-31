extends GutTest

# Ostrzeżenia pod górnym paskiem (spec 25): frakcje, zagrożone prowincje i postęp do zwycięstwa.

const AlertBarScene := preload("res://scenes/ui/AlertBar.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const OldStart := preload("res://tests/old_start.gd")

# Bez losowych kataklizmów i modlitw o łaskę; reszta NPC bez zmian.
class CalmAI extends AIManager:
	func should_strike_disaster() -> bool:
		return false
	func should_pray_grace() -> bool:
		return false

func _calm_turns() -> TurnManager:
	var turns := TurnManager.new()
	turns.set_ai_override(CalmAI.new())
	return turns

func _make_state() -> Node:
	var gs: Node = GameStateScript.new()
	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("islam", religions, graph)
	return gs

func _instance_bar(state: Node) -> AlertBar:
	var bar: AlertBar = AlertBarScene.instantiate()
	add_child_autofree(bar)
	bar.size = Vector2(1200, 80)
	await get_tree().process_frame
	bar.bind_state(state)
	return bar

func test_faction_alert_visible_when_tension_over_80():
	var state := _make_state()
	add_child_autofree(state)
	var player: Religion = state.get_player_religion()
	player.factions[0].tension = 85.0
	player.factions[0].influence = 50.0	 # dominant
	var bar := await _instance_bar(state)
	assert_true(bar.get_node("%FactionAlert").visible)

func test_faction_alert_hidden_when_low_tension():
	var state := _make_state()
	add_child_autofree(state)
	var bar := await _instance_bar(state)
	assert_false(bar.get_node("%FactionAlert").visible)

func test_alerts_non_dominant_faction_with_display_name():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().get_faction("sufis").tension = 90.0
	var bar := await _instance_bar(state)
	var alert: Button = bar.get_node("%FactionAlert")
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

func test_alert_prefers_splitting_faction_over_more_tense():
	var state := _make_state()
	add_child_autofree(state)
	_make_sufis_imminent(state, 90.0)
	state.get_player_religion().get_faction("ulama").tension = 99.0
	var bar := await _instance_bar(state)
	assert_eq(bar.get_node("%FactionAlert").text, "⚠ Sufici: schizma w następnej turze!")
	_calm_turns().process_turn(state)
	assert_null(state.get_player_religion().get_faction("sufis"))

func test_alert_no_schism_text_when_tension_will_decay():
	var state := _make_state()
	add_child_autofree(state)
	_make_sufis_imminent(state, 85.5)
	var bar := await _instance_bar(state)
	assert_eq(bar.get_node("%FactionAlert").text, "⚠ Frakcja Sufici: napięcie 85")

func test_alert_picks_most_tense_faction():
	var state := _make_state()
	add_child_autofree(state)
	var player: Religion = state.get_player_religion()
	player.get_faction("ulama").tension = 85.0
	player.get_faction("sufis").tension = 95.0
	var bar := await _instance_bar(state)
	assert_eq(bar.get_node("%FactionAlert").text, "⚠ Frakcja Sufici: napięcie 95")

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

func _bar_for(state: Node) -> AlertBar:
	add_child_autofree(state)
	return await _instance_bar(state)

func test_victory_progress_hidden_without_counters() -> void:
	var state := _make_state()
	_set_counter(state, EAST, "prestige_hegemony_turns", 0)
	var bar := await _bar_for(state)
	assert_false(bar.get_node("%RivalVictory").visible)
	assert_false(bar.get_node("%OwnVictory").visible)

func test_shows_rival_progress_as_warning() -> void:
	var state := _make_state()
	state.get_religion(EAST).prestige = 100000
	_set_left(state, EAST, "prestige_hegemony_turns", 3)
	var bar := await _bar_for(state)
	var label: Button = bar.get_node("%RivalVictory")
	assert_true(label.visible)
	assert_eq(label.text, "👑 Za 3 tury wygra: %s" % state.get_religion(EAST).display_name)
	assert_eq(label.theme_type_variation, &"AlertButton")
	assert_ne(label.mouse_filter, Control.MOUSE_FILTER_IGNORE, "tooltip musi działać")
	assert_false(bar.get_node("%OwnVictory").visible)

func test_shows_own_progress_without_warning() -> void:
	var state := _make_state()
	state.get_player_religion().prestige = 100000
	_set_left(state, "islam", "prestige_hegemony_turns", 5)
	var bar := await _bar_for(state)
	var label: Label = bar.get_node("%OwnVictory")
	assert_true(label.visible)
	assert_eq(label.text, "👑 Wygrasz za 5 tur")
	assert_eq(label.theme_type_variation, &"AlertLabel")
	assert_ne(label.mouse_filter, Control.MOUSE_FILTER_IGNORE, "tooltip musi działać")
	assert_false(bar.get_node("%RivalVictory").visible)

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
	for id: String in ["armenia", "anatolia", "tracja", "lewant"]:
		state.province_graph.get_province(id).owner = "slavic_paganism"
	_set_left(state, EAST, "prestige_hegemony_turns", 4)
	_set_left(state, "slavic_paganism", "slavic_sacred_groves_turns", 1)
	_set_left(state, "islam", "holy_land_turns", 15)
	_set_left(state, "islam", "domination_turns", 2)
	return state

func test_picks_the_nearest_rival_and_the_nearest_own_victory() -> void:
	var state := _many_counters_state()
	var bar := await _bar_for(state)
	assert_eq(bar.get_node("%RivalVictory").text,
		"👑 Za 1 turę wygra: %s" % state.get_religion("slavic_paganism").display_name)
	assert_eq(bar.get_node("%OwnVictory").text, "👑 Wygrasz za 2 tury")

func test_tooltip_lists_every_progress_with_its_rule() -> void:
	var state := _many_counters_state()
	var bar := await _bar_for(state)
	var tooltip: String = bar.get_node("%RivalVictory").tooltip_text
	assert_eq(bar.get_node("%OwnVictory").tooltip_text, tooltip)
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
	# Ziemie wasali liczą się tylko do własnych zwycięstw.
	for entry: Dictionary in entries:
		var vassals: bool = entry["reason"] in VictoryManager.UNIQUE_VICTORIES.values()
		assert_string_contains(tooltip, "Warunek: %s.%s\n" % [entry["rule"], " Liczą się też ziemie wasali." if vassals else ""])
	assert_eq(tooltip.count("ziemie wasali"), 1, "jedno własne zwycięstwo na liście")
	assert_string_contains(tooltip, "Gra kończy się przy pierwszej wygranej.")
	assert_string_ends_with(tooltip, "Utrata warunku zeruje licznik.")

func test_victory_progress_follows_changes_and_disappears() -> void:
	var state := _make_state()
	state.get_religion(EAST).prestige = 100000
	_set_counter(state, EAST, "prestige_hegemony_turns", 5)
	var bar := await _bar_for(state)
	assert_true(bar.get_node("%RivalVictory").visible)
	state.get_religion(EAST).prestige = 0
	_set_counter(state, EAST, "prestige_hegemony_turns", 0)
	state.get_player_religion().prestige = 100000
	_set_left(state, "islam", "prestige_hegemony_turns", 9)
	bar.refresh()
	assert_false(bar.get_node("%RivalVictory").visible)
	assert_eq(bar.get_node("%OwnVictory").text, "👑 Wygrasz za 9 tur")
	_set_counter(state, "islam", "prestige_hegemony_turns", 0)
	bar.refresh()
	assert_false(bar.get_node("%OwnVictory").visible)

const RIVAL_UNMET_NOTE := "warunek teraz niespełniony; licznik wyzeruje się na koniec tury, jeśli go nie odzyska."
const OWN_UNMET_NOTE := "warunek teraz niespełniony; licznik wyzeruje się na koniec tury, jeśli go nie odzyskasz."

# Akcje gracza i decyzje wojenne odświeżają nagłówek bez process_turn, więc licznik jeszcze stoi.
func test_marks_progress_broken_during_the_turn() -> void:
	var state := _make_state()
	state.get_religion(EAST).prestige = 100000
	_set_left(state, EAST, "prestige_hegemony_turns", 3)
	var bar := await _bar_for(state)
	var label: Button = bar.get_node("%RivalVictory")
	assert_false(label.tooltip_text.contains("niespełniony"))
	state.get_religion(EAST).prestige = 0
	bar.refresh()
	assert_true(label.visible)
	assert_eq(label.text, "👑 Może za 3 tury wygra: %s" % state.get_religion(EAST).display_name)
	assert_string_contains(label.tooltip_text, RIVAL_UNMET_NOTE)

func test_marks_own_broken_progress() -> void:
	var state := _make_state()
	_set_left(state, "islam", "prestige_hegemony_turns", 1)
	state.get_player_religion().prestige = 0
	var bar := await _bar_for(state)
	var label: Label = bar.get_node("%OwnVictory")
	assert_true(label.visible)
	assert_eq(label.text, "👑 Możesz wygrać za 1 turę")
	assert_string_contains(label.tooltip_text, OWN_UNMET_NOTE)

# Niespełniony licznik z mniejszą liczbą tur nie zasłania spełnionego zagrożenia.
func test_prefers_a_met_rival_over_a_nearer_unmet_one() -> void:
	var state := _make_state()
	state.get_religion(EAST).prestige = 100000
	_set_left(state, EAST, "prestige_hegemony_turns", 9)
	_set_left(state, "western_christianity", "holy_land_turns", 1)
	var bar := await _bar_for(state)
	var label: Button = bar.get_node("%RivalVictory")
	assert_eq(label.text, "👑 Za 9 tur wygra: %s" % state.get_religion(EAST).display_name)
	assert_string_contains(label.tooltip_text, GameOverDialog.reason_name("holy_land"))

func test_prefers_a_met_own_victory_over_a_nearer_unmet_one() -> void:
	var state := _make_state()
	state.get_player_religion().prestige = 100000
	_set_left(state, "islam", "prestige_hegemony_turns", 9)
	_set_left(state, "islam", "holy_land_turns", 1)
	var bar := await _bar_for(state)
	assert_eq(bar.get_node("%OwnVictory").text, "👑 Wygrasz za 9 tur")

# Remis tłumi napis tylko między dwoma spełnionymi.
func test_shows_both_on_a_tie_between_met_and_unmet() -> void:
	var state := _make_state()
	state.get_player_religion().prestige = 100000
	_set_left(state, "islam", "prestige_hegemony_turns", 2)
	_set_left(state, EAST, "holy_land_turns", 2)
	var bar := await _bar_for(state)
	assert_eq(bar.get_node("%OwnVictory").text, "👑 Wygrasz za 2 tury")
	assert_eq(bar.get_node("%RivalVictory").text,
		"👑 Może za 2 tury wygra: %s" % state.get_religion(EAST).display_name)
	assert_true(bar.get_node("%RivalVictory").visible)
	assert_false(bar.get_node("%OwnVictory").tooltip_text.contains("wygra pierwszy z listy"))

# Oba niespełnione: wygra ten, kto odzyska warunek, więc żaden nie znika (ID rywala przed i po islamie).
func test_shows_both_on_an_unmet_tie() -> void:
	for rival_id: String in [EAST, "western_christianity"]:
		var state := _make_state()
		_set_left(state, "islam", "holy_land_turns", 2)
		_set_left(state, rival_id, "holy_land_turns", 2)
		var bar := await _bar_for(state)
		assert_true(bar.get_node("%RivalVictory").visible, rival_id)
		assert_true(bar.get_node("%OwnVictory").visible, rival_id)
		assert_false(bar.get_node("%OwnVictory").tooltip_text.contains("wygra pierwszy z listy"), rival_id)

# W jednej turze wygra tylko mniejsze ID: eastern_christianity < islam < slavic_paganism.
func test_promises_only_one_winner_on_a_tie() -> void:
	var state := _many_counters_state()
	_set_left(state, "slavic_paganism", "slavic_sacred_groves_turns", 2)
	var bar := await _bar_for(state)
	assert_eq(bar.get_node("%OwnVictory").text, "👑 Wygrasz za 2 tury")
	assert_false(bar.get_node("%RivalVictory").visible)
	assert_string_contains(bar.get_node("%OwnVictory").tooltip_text, "wygra pierwszy z listy")
	_set_left(state, EAST, "prestige_hegemony_turns", 2)
	bar.refresh()
	assert_eq(bar.get_node("%RivalVictory").text, "👑 Za 2 tury wygra: %s" % state.get_religion(EAST).display_name)
	assert_true(bar.get_node("%RivalVictory").visible)
	assert_false(bar.get_node("%OwnVictory").visible)

func test_tooltip_explains_the_schism_grace() -> void:
	var state := _make_state()
	var child := _slavic_schism(state, 1)
	_set_left(state, child.id, "prestige_hegemony_turns", 5)
	var bar := await _bar_for(state)
	var label: Button = bar.get_node("%RivalVictory")
	var grace := UIConstants.turns_text(VictoryManager.SCHISM_GRACE_TURNS)
	assert_eq(label.text, "👑 Za %s wygra: %s" % [grace, child.display_name])
	assert_string_contains(label.tooltip_text, "za %s (do tego czasu nie może wygrać: okres ochronny po schizmie)" % grace)
	state.current_turn = child.birth_turn + VictoryManager.SCHISM_GRACE_TURNS
	bar.refresh()
	assert_eq(label.text, "👑 Za 5 tur wygra: %s" % child.display_name)
	assert_false(label.tooltip_text.contains("okres ochronny"))

func test_victory_progress_ignores_defeated_religion() -> void:
	var state := _make_state()
	state.get_religion(EAST).prestige = 100000
	_set_counter(state, EAST, "prestige_hegemony_turns", 6)
	var bar := await _bar_for(state)
	assert_true(bar.get_node("%RivalVictory").visible)
	state.get_religion(EAST).defeated_at_turn = 4
	bar.refresh()
	assert_false(bar.get_node("%RivalVictory").visible)

func test_victory_progress_hidden_after_any_game_end() -> void:
	for reason: String in ["prestige_hegemony", "islam_caliphate", "turn_limit"]:
		var state := _many_counters_state()
		assert_eq(VictoryManager.new().victory_progress_list(state).size(), 4)
		var outcome := GameOutcome.new()
		outcome.winner_id = EAST
		outcome.reason = reason
		state.game_outcome = outcome
		var bar := await _bar_for(state)
		assert_false(bar.get_node("%RivalVictory").visible, reason)
		assert_false(bar.get_node("%OwnVictory").visible, reason)

# Liczba na ekranie = liczba kliknięć „Zakończ turę” do końca gry.
func test_countdown_matches_end_turn_clicks() -> void:
	var state := _make_state()
	state.get_religion(EAST).prestige = 100000
	add_child_autofree(state)
	var shell: MainShell = load("res://scenes/ui/MainShell.tscn").instantiate()
	add_child_autofree(shell)
	shell.bind_state(state)
	var label: Button = shell.get_node("%AlertBar").get_node("%RivalVictory")
	var button: Button = shell.get_node("%Header").get_node("%EndTurnButton")
	button.emit_signal("pressed")
	for left in range(VictoryManager.PRESTIGE_HEGEMONY_TURNS_REQUIRED - 1, 0, -1):
		assert_null(state.game_outcome, "zostało %d" % left)
		assert_string_starts_with(label.text, "👑 Za %s wygra: " % UIConstants.turns_text(left))
		button.emit_signal("pressed")
	assert_not_null(state.game_outcome)
	if state.game_outcome != null:
		assert_eq(state.game_outcome.winner_id, EAST)
	assert_false(label.visible)

func test_turns_text_uses_polish_plural() -> void:
	var expected := {1: "1 turę", 2: "2 tury", 4: "4 tury", 5: "5 tur", 11: "11 tur", 12: "12 tur",
		14: "14 tur", 19: "19 tur", 21: "21 tur", 22: "22 tury", 49: "49 tur"}
	for n: int in expected:
		assert_eq(UIConstants.turns_text(n), expected[n])

func test_threatened_provinces_are_counted_and_named() -> void:
	var state := _make_state()
	OldStart.apply(state)
	var bar := await _bar_for(state)
	var alert: Button = bar.get_node("%ThreatAlert")
	assert_false(alert.visible)
	state.province_graph.get_province("mezopotamia").pressure["zoroastrianism"] = 60.0
	bar.refresh()
	assert_true(alert.visible)
	assert_eq(alert.text, "⚠ Zagrożone prowincje: 1")
	assert_string_contains(alert.tooltip_text, "Mezopotamia")
	state.get_player_religion().defeated_at_turn = 1
	bar.refresh()
	assert_false(alert.visible)

func test_every_alert_leads_to_the_place_where_it_can_be_handled() -> void:
	var state := _make_state()
	for id: String in ["lewant", "persja"]:
		state.province_graph.get_province(id).owner = "islam"
		state.province_graph.get_province(id).pressure["zoroastrianism"] = 90.0
	state.get_player_religion().get_faction("sufis").tension = 90.0
	state.get_religion(EAST).prestige = 100000
	_set_left(state, EAST, "prestige_hegemony_turns", 3)
	var bar := await _bar_for(state)
	watch_signals(bar)
	bar.get_node("%FactionAlert").emit_signal("pressed")
	assert_signal_emitted_with_parameters(bar, "tab_requested", ["factions"])
	bar.get_node("%RivalVictory").emit_signal("pressed")
	assert_signal_emitted_with_parameters(bar, "religion_requested", [EAST])
	var shown: Array[String] = []
	for i in 3:
		bar.get_node("%ThreatAlert").emit_signal("pressed")
		shown.append(get_signal_parameters(bar, "province_requested")[0])
	assert_ne(shown[0], shown[1], "drugie kliknięcie pokazuje następną")
	assert_eq(shown[2], shown[0], "potem od początku")

# Otwarte okno zostawia połowę szerokości; nic się nie nakłada, a za długi napis jest przycinany.
func test_all_alerts_fit_next_to_an_open_window() -> void:
	for long: bool in [false, true]:
		var state := _make_state()
		add_child_autofree(state)
		_islam_owns_the_rest(state)
		var rival := _slavic_schism(state, 100)
		state.current_turn = 120
		var faction: Faction = state.get_player_religion().get_faction("sufis")
		faction.display_name = "Plemienna Starszyzna"
		if long:
			faction.display_name = "Cesarze-Teologowie ".repeat(10)
			rival.display_name = "Plemienna Starszyzna ".repeat(10)
		faction.tension = 90.0
		faction.turns_in_phase3 = 1
		state.province_graph.get_province("lewant").pressure["zoroastrianism"] = 90.0
		_set_left(state, rival.id, "prestige_hegemony_turns", 9)
		_set_left(state, "islam", "holy_land_turns", 19)
		var shell: MainShell = load("res://scenes/ui/MainShell.tscn").instantiate()
		add_child_autofree(shell)
		shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
		shell.size = Vector2(1280, 720)
		shell.bind_state(state)
		shell.set_current_tab("world")
		for i in 4:
			await get_tree().process_frame
		var bar: AlertBar = shell.get_node("%AlertBar")
		var taken: Array[Rect2] = []
		for name_: String in ["%FactionAlert", "%ThreatAlert", "%RivalVictory", "%OwnVictory"]:
			var chip: Control = bar.get_node(name_)
			assert_true(chip.visible, name_)
			var rect := chip.get_global_rect()
			assert_lte(rect.end.x, shell.get_node("%GameWindow").global_position.x, "%s pod oknem" % name_)
			assert_gte(rect.position.y, shell.get_node("%TopBar").get_global_rect().end.y, "%s pod paskiem" % name_)
			assert_false(taken.any(func(other: Rect2) -> bool: return other.intersects(rect)), name_)
			taken.append(rect)
			if not long:
				assert_gte(chip.size.x, UIConstants.text_width(chip) + chip.get_theme_stylebox("normal").get_minimum_size().x, "%s przycięty" % name_)
		assert_string_starts_with(bar.get_node("%RivalVictory").text, "👑 Za 9 tur wygra: ")
		if long:
			for name_: String in ["%FactionAlert", "%RivalVictory"]:
				assert_gt(bar.get_node(name_).size.x, 300.0, "%s czytelny mimo przycięcia" % name_)
		assert_eq(bar.get_node("%FactionAlert").tooltip_text, bar.get_node("%FactionAlert").text, "pełna nazwa w podpowiedzi")
		rival.prestige = 0
		state.province_graph.get_province("jerozolima").owner = EAST
		shell.refresh()
		await get_tree().process_frame
		assert_eq(bar.get_node("%OwnVictory").text, "👑 Możesz wygrać za 19 tur")
		assert_string_starts_with(bar.get_node("%RivalVictory").text, "👑 Może za 9 tur wygra: ")
		for name_: String in ["%RivalVictory", "%OwnVictory"]:
			assert_lte(bar.get_node(name_).get_global_rect().end.x, shell.get_node("%GameWindow").global_position.x, name_)
		assert_almost_eq(bar.needed_height(), bar.get_combined_minimum_size().y, 0.5, "wyliczona wysokość wierszy")

# --- Własne zwycięstwa na ziemi (spec 23 etap 9b-2) ---

class QuietAI extends AIManager:
	func should_feast() -> bool:
		return false
	func should_pray_grace() -> bool:
		return false
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func should_declare_war(_attacker: Religion, _defender: Religion, _state: Node) -> bool:
		return false
	func should_preach(_religion: Religion) -> bool:
		return false

# [religia, powód, ziemie dające warunek]; równy prestiż, żeby hegemonia nie wyprzedziła.
func _land_victory_state(player_id: String, religion_id: String, lands: Array) -> Node:
	var state: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	state.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in state.all_religions():
		religion.prestige = 1000
	for id: String in lands:
		state.province_graph.get_province(id).owner = religion_id
	# Kultura pogan (etap 9e) zabrałaby część tych ziem w czasie odliczania.
	for province: Province in state.province_graph.all_provinces():
		province.protected_until = 1000
	return state

func test_new_land_victories_count_down_to_the_real_winning_turn() -> void:
	for row: Array in [
			["islam", "islam_caliphate", ["mekka", "jerozolima", "mezopotamia", "arabia_polnocna"]],
			["western_christianity", "western_reformation", ["rzym", "italia_polnocna", "karthago", "libia", "egipt"]],
			[EAST, "east_christianity_pentarchy", VictoryManager.EAST_CHRISTIANITY_IDS]]:
		for player_id: String in [row[0], "zoroastrianism"]:
			var own: bool = player_id == row[0]
			var state := _land_victory_state(player_id, row[0], row[2])
			var tm := TurnManager.new()
			tm.set_ai_override(QuietAI.new())
			tm.process_turn(state)
			var bar := await _bar_for(state)
			var required := VictoryManager.UNIQUE_VICTORY_TURNS_REQUIRED
			var predicted: int = state.current_turn + required - 1
			for left in range(required - 1, 0, -1):
				var label: Control = bar.get_node("%OwnVictory" if own else "%RivalVictory")
				assert_true(label.visible, row[1])
				assert_eq(label.get("text"), "👑 Wygrasz za %s" % UIConstants.turns_text(left) if own
					else "👑 Za %s wygra: %s" % [UIConstants.turns_text(left), state.get_religion(row[0]).display_name])
				assert_string_contains(label.tooltip_text, GameOverDialog.reason_name(row[1]))
				assert_null(state.game_outcome, "%s: za wcześnie" % row[1])
				tm.process_turn(state)
				bar.refresh()
			assert_not_null(state.game_outcome, row[1])
			if state.game_outcome != null:
				assert_eq([state.game_outcome.winner_id, state.game_outcome.reason, state.game_outcome.end_turn],
					[row[0], row[1], predicted])
