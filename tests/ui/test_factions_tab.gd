extends GutTest

const FactionsTabScene := preload("res://scenes/ui/factions/FactionsTab.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")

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

func _make_state(player_id: String = "islam") -> Node:
	var gs: Node = GameStateScript.new()
	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, religions, graph)
	return gs

func _instance_tab(state: Node = null) -> FactionsTab:
	var t: FactionsTab = FactionsTabScene.instantiate()
	add_child_autofree(t)
	await get_tree().process_frame
	if state != null:
		t.bind_state(state)
	return t

func _cards(t: FactionsTab) -> Array:
	return t.get_node("%CardsContainer").get_children()

func test_tab_renders_without_state():
	var t: FactionsTab = FactionsTabScene.instantiate()
	add_child_autofree(t)
	await get_tree().process_frame
	assert_not_null(t)
	assert_eq(_cards(t).size(), 0)

func test_tab_renders_three_islam_factions():
	var state := _make_state("islam")
	add_child_autofree(state)
	var t := await _instance_tab(state)
	assert_eq(_cards(t).size(), 3)

func test_tab_card_names_match_islam_factions():
	# Islam JSON: ulama (0.40), sufis (0.30), warriors_of_faith (0.30)
	# Sortowanie DESC po influence → ulama pierwsza
	var state := _make_state("islam")
	add_child_autofree(state)
	var t := await _instance_tab(state)
	var cards := _cards(t)
	assert_eq(cards[0].get_node("%NameLabel").text, "Ulema")

func test_tab_handles_zero_factions():
	var state := _make_state("islam")
	add_child_autofree(state)
	state.get_player_religion().factions.clear()
	var t := await _instance_tab(state)
	assert_eq(_cards(t).size(), 0)

func test_tab_handles_two_factions():
	var state := _make_state("islam")
	add_child_autofree(state)
	var rel: Religion = state.get_player_religion()
	rel.factions.pop_back()  # 3 → 2
	var t := await _instance_tab(state)
	assert_eq(_cards(t).size(), 2)

func test_tab_handles_four_or_more_factions():
	# Uzasadnia dynamiczny rebuild zamiast 3 statycznych slotow
	var state := _make_state("islam")
	add_child_autofree(state)
	var rel: Religion = state.get_player_religion()
	var extra := Faction.new()
	extra.id = "synthetic"
	extra.display_name = "Synthetic"
	extra.influence = 0.1
	rel.factions.append(extra)
	var t := await _instance_tab(state)
	assert_eq(_cards(t).size(), 4)

func test_tab_sorts_by_influence_desc():
	var state := _make_state("islam")
	add_child_autofree(state)
	var rel: Religion = state.get_player_religion()
	# Force unique influences
	rel.factions[0].influence = 0.30  # ulama
	rel.factions[1].influence = 0.50  # sufis (sztucznie najwyzsze)
	rel.factions[2].influence = 0.20  # warriors_of_faith
	var t := await _instance_tab(state)
	var cards := _cards(t)
	assert_eq(cards[0].get_node("%NameLabel").text, "Sufici")
	assert_eq(cards[1].get_node("%NameLabel").text, "Ulema")
	assert_eq(cards[2].get_node("%NameLabel").text, "Wojownicy Wiary")

func test_tab_sort_is_stable_preserves_json_order_on_ties():
	# Sufici i warriors_of_faith oba na 0.30 w JSON. JSON order: sufis przed warriors.
	# Stable sort musi to zachowac.
	var state := _make_state("islam")
	add_child_autofree(state)
	var rel: Religion = state.get_player_religion()
	# rel.factions[1] = sufis, rel.factions[2] = warriors_of_faith
	# influence z JSON: 0.40, 0.30, 0.30
	var t := await _instance_tab(state)
	var cards := _cards(t)
	# Indeks 0 to ulama (najwyzszy 0.40), 1 i 2 = sufis i warriors w JSON order
	assert_eq(cards[1].get_node("%NameLabel").text, "Sufici")
	assert_eq(cards[2].get_node("%NameLabel").text, "Wojownicy Wiary")

func test_tab_marks_dominant_via_engine_helper():
	var state := _make_state("islam")
	add_child_autofree(state)
	var rel: Religion = state.get_player_religion()
	var dominant: Faction = rel.dominant_faction()
	var t := await _instance_tab(state)
	var cards := _cards(t)
	var dominant_found := false
	for card: FactionCard in cards:
		var is_dom: bool = card.get_node("%NameLabel").text == dominant.display_name
		if is_dom:
			dominant_found = true
			var sb: StyleBoxFlat = card.get_theme_stylebox("panel")
			assert_eq(sb.border_color.to_html(false), "9a6c1f", "Dominant card must have gold border")
		else:
			var sb: StyleBoxFlat = card.get_theme_stylebox("panel")
			assert_ne(sb.border_color.to_html(false), "9a6c1f", "Non-dominant card must not have the gold border")
	assert_true(dominant_found, "Dominant card not rendered")

func test_tab_refresh_rebuilds_on_faction_removed():
	var state := _make_state("islam")
	add_child_autofree(state)
	var t := await _instance_tab(state)
	assert_eq(_cards(t).size(), 3)
	state.get_player_religion().factions.pop_back()
	t.refresh()
	# queue_free jest deferred — czekamy na frame zeby stare karty zniknely
	await get_tree().process_frame
	assert_eq(_cards(t).size(), 2)

func test_tab_handles_null_player_religion():
	var gs: Node = GameStateScript.new()
	# Brak initialize() → player_religion_id == ""
	add_child_autofree(gs)
	var t: FactionsTab = FactionsTabScene.instantiate()
	add_child_autofree(t)
	await get_tree().process_frame
	t.bind_state(gs)
	# Brak crasha, brak kart
	assert_eq(_cards(t).size(), 0)

func test_response_buttons_hidden_below_phase1():
	var state := _make_state("islam")
	add_child_autofree(state)
	var t := await _instance_tab(state)
	assert_false(_cards(t)[0].get_node("%Responses").visible)

func test_response_button_applies_and_emits_state_changed():
	var state := _make_state("islam")
	add_child_autofree(state)
	var ulama: Faction = state.get_player_religion().get_faction("ulama")
	ulama.tension = 60.0
	var t := await _instance_tab(state)
	watch_signals(t)
	_cards(t)[0].get_node("%SuppressButton").emit_signal("pressed")
	await get_tree().process_frame
	assert_almost_eq(ulama.tension, 45.0, 0.001)
	assert_signal_emitted(t, "state_changed")
	assert_true(_cards(t)[0].get_node("%SuppressButton").disabled, "jedna reakcja na turę")

func test_suppress_button_disabled_below_cost_dialog_enabled():
	var state := _make_state("islam")
	add_child_autofree(state)
	var rel: Religion = state.get_player_religion()
	rel.prestige = SchismManager.SUPPRESS_PRESTIGE_COST - 1
	rel.get_faction("ulama").tension = 60.0
	var t := await _instance_tab(state)
	assert_true(_cards(t)[0].get_node("%SuppressButton").disabled)
	assert_false(_cards(t)[0].get_node("%DialogButton").disabled)

func test_suppress_button_enabled_at_cost_and_tooltip_states_cost():
	var state := _make_state("islam")
	add_child_autofree(state)
	var rel: Religion = state.get_player_religion()
	rel.prestige = SchismManager.SUPPRESS_PRESTIGE_COST
	rel.get_faction("ulama").tension = 60.0
	var t := await _instance_tab(state)
	var button: Button = _cards(t)[0].get_node("%SuppressButton")
	assert_false(button.disabled)
	assert_string_contains(button.tooltip_text, "koszt %d prestiżu" % SchismManager.SUPPRESS_PRESTIGE_COST)

func test_response_blocked_for_defeated_player():
	var state := _make_state("islam")
	add_child_autofree(state)
	var rel: Religion = state.get_player_religion()
	var ulama: Faction = rel.get_faction("ulama")
	ulama.tension = 60.0
	rel.defeated_at_turn = 1
	var t := await _instance_tab(state)
	var button: Button = _cards(t)[0].get_node("%SuppressButton")
	assert_true(button.disabled)
	button.emit_signal("pressed")
	assert_almost_eq(ulama.tension, 60.0, 0.001)

func test_response_blocked_after_game_over():
	var state := _make_state("islam")
	add_child_autofree(state)
	var ulama: Faction = state.get_player_religion().get_faction("ulama")
	ulama.tension = 60.0
	state.game_outcome = GameOutcome.new()
	var t := await _instance_tab(state)
	var button: Button = _cards(t)[0].get_node("%SuppressButton")
	assert_true(button.disabled)
	button.emit_signal("pressed")
	assert_almost_eq(ulama.tension, 60.0, 0.001)

# sufis (niedominująca) po turze ostrzegawczej; dwie prowincje, więc rozłam możliwy.
func _make_imminent_state() -> Node:
	var state := _make_state("islam")
	var sufis: Faction = state.get_player_religion().get_faction("sufis")
	sufis.tension = 90.0
	sufis.turns_in_phase3 = 1
	_set_province_count(state, 2)
	return state

func _set_province_count(state: Node, count: int) -> void:
	var i := 0
	for prov: Province in state.province_graph.all_provinces():
		prov.owner = "islam" if i < count else "zoroastrianism"
		i += 1

func _card(t: FactionsTab, faction_name: String) -> FactionCard:
	for card: FactionCard in _cards(t):
		if not card.is_queued_for_deletion() and card.get_node("%NameLabel").text == faction_name:
			return card
	return null

func _warning(t: FactionsTab, faction_name: String) -> Label:
	return _card(t, faction_name).get_node("%SchismWarningLabel")

func test_schism_warning_shown_only_on_imminent_faction():
	var state := _make_imminent_state()
	add_child_autofree(state)
	var t := await _instance_tab(state)
	assert_true(_warning(t, "Sufici").visible)
	assert_eq(_warning(t, "Sufici").text, "Rozłam w następnej turze!")
	assert_false(_warning(t, "Ulema").visible)

func test_schism_warning_hidden_before_first_phase3_turn_ends():
	var state := _make_imminent_state()
	add_child_autofree(state)
	state.get_player_religion().get_faction("sufis").turns_in_phase3 = 0
	var t := await _instance_tab(state)
	assert_false(_warning(t, "Sufici").visible)

func test_schism_warning_hidden_when_influence_too_low():
	var state := _make_imminent_state()
	add_child_autofree(state)
	state.get_player_religion().get_faction("sufis").influence = 0.29
	var t := await _instance_tab(state)
	assert_false(_warning(t, "Sufici").visible)

func test_schism_warning_hidden_with_single_province():
	var state := _make_imminent_state()
	add_child_autofree(state)
	_set_province_count(state, 1)
	var t := await _instance_tab(state)
	assert_false(_warning(t, "Sufici").visible)

func test_schism_warning_hidden_after_game_over():
	var state := _make_imminent_state()
	add_child_autofree(state)
	state.game_outcome = GameOutcome.new()
	var t := await _instance_tab(state)
	assert_false(_warning(t, "Sufici").visible)

# Osie odsunięte od preferencji frakcji: napięcie rośnie w kolejnej turze.
func _oppose_sufis(state: Node) -> void:
	var rel: Religion = state.get_player_religion()
	for pref: Dictionary in rel.get_faction("sufis").axis_preferences:
		rel.baseline_axes[pref["axis"]] = rel.get_axis(pref["axis"]) + 40.0 * pref["direction"]

func test_schism_warning_stays_when_growth_brings_tension_back():
	var state := _make_imminent_state()
	add_child_autofree(state)
	_oppose_sufis(state)
	var sufis: Faction = state.get_player_religion().get_faction("sufis")
	sufis.tension = 92.0
	var t := await _instance_tab(state)
	_card(t, "Sufici").get_node("%DialogButton").emit_signal("pressed")
	await get_tree().process_frame
	assert_almost_eq(sufis.tension, 84.0, 0.001)
	assert_true(_warning(t, "Sufici").visible)
	_calm_turns().process_turn(state)
	assert_null(state.get_player_religion().get_faction("sufis"))

func test_schism_warning_hidden_when_tension_will_decay():
	var state := _make_imminent_state()
	add_child_autofree(state)
	var sufis: Faction = state.get_player_religion().get_faction("sufis")
	sufis.tension = 85.5
	var t := await _instance_tab(state)
	assert_false(_warning(t, "Sufici").visible)
	_calm_turns().process_turn(state)
	assert_not_null(state.get_player_religion().get_faction("sufis"))

func test_schism_warning_only_on_faction_that_splits():
	var state := _make_imminent_state()
	add_child_autofree(state)
	var ulama: Faction = state.get_player_religion().get_faction("ulama")
	ulama.tension = 90.0
	ulama.turns_in_phase3 = 1
	var t := await _instance_tab(state)
	assert_true(_warning(t, "Ulema").visible)
	assert_false(_warning(t, "Sufici").visible)
	_calm_turns().process_turn(state)
	assert_null(state.get_player_religion().get_faction("ulama"))
	assert_not_null(state.get_player_religion().get_faction("sufis"))

func test_schism_warning_disappears_after_tension_lowered():
	var state := _make_imminent_state()
	add_child_autofree(state)
	var t := await _instance_tab(state)
	_card(t, "Sufici").get_node("%SuppressButton").emit_signal("pressed")
	await get_tree().process_frame
	assert_false(_warning(t, "Sufici").visible)

func test_window_names_the_effects_and_then_why_there_is_no_answer() -> void:
	var state := _make_state("islam")
	add_child_autofree(state)
	var rel: Religion = state.get_player_religion()
	rel.prestige = SchismManager.SUPPRESS_PRESTIGE_COST
	rel.get_faction("ulama").tension = 60.0
	var t := await _instance_tab(state)
	var card: FactionCard = _cards(t)[0]
	var info: Label = t.get_node("%InfoLabel")
	assert_string_contains(info.text, "Stłum (napięcie −15, wpływ −10%)")
	assert_string_contains(info.text, "Na wyszarzone brakuje prestiżu.")
	card.get_node("%DialogButton").grab_focus()
	card.get_node("%DialogButton").pressed.emit()
	assert_eq(info.text, "W tej turze była już odpowiedź na żądania frakcji.")
	assert_true(card.get_node("%DialogButton").has_focus(), "odświeżenie nie zabiera fokusu")
	rel.defeated_at_turn = 1
	t.refresh()
	assert_eq(info.text, "Twoja rozgrywka jest już zakończona.")
	rel.get_faction("ulama").tension = 0.0
	t.refresh()
	assert_eq(info.text, "Twoja rozgrywka jest już zakończona.")
	rel.defeated_at_turn = -1
	t.refresh()
	assert_eq(info.text, "Odpowiedzieć możesz frakcji o napięciu od 40. Teraz panuje spokój.")

func test_cards_follow_their_factions_when_the_order_changes() -> void:
	var state := _make_state("islam")
	add_child_autofree(state)
	var rel: Religion = state.get_player_religion()
	rel.get_faction("ulama").tension = 60.0
	var t := await _instance_tab(state)
	var card: FactionCard = _cards(t)[0]
	var button: Button = card.get_node("%DialogButton")
	button.grab_focus()
	rel.get_faction("ulama").influence = 0.1
	t.refresh()
	assert_eq(_cards(t)[2], card)
	assert_eq(card.get_node("%NameLabel").text, "Ulema")
	assert_true(button.has_focus())

# Spec 25: trzy karty, w tym jedna z odpowiedziami, mieszczą się w najmniejszym oknie.
func test_three_cards_fit_the_smallest_window() -> void:
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	var ids := ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph).map(
		func(religion: Religion) -> String: return religion.id)
	assert_eq(ids.size(), 7)
	var warnings := 0
	var provoked := 0
	for id: String in ids:
		var state := _make_state(id)
		add_child(state)
		var shell: MainShell = preload("res://scenes/ui/MainShell.tscn").instantiate()
		add_child(shell)
		shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
		shell.size = Vector2(1280, 720)
		shell.bind_state(state)
		shell.set_current_tab("factions")
		var tab: FactionsTab = shell.get_node("%FactionsTab")
		var bar: VScrollBar = tab.get_node("Scroll").get_v_scroll_bar()
		var religion: Religion = state.get_player_religion()
		var factions: Array = religion.factions
		for tense: Faction in factions:
			# [napięcie, tury w fazie 3]: odpowiedzi w fazie 2 i ostrzeżenie o schizmie.
			for c: Array in [[70.0, 0], [90.0, 1]]:
				for faction: Faction in factions:
					faction.tension = c[0] if faction == tense else 20.0
					faction.turns_in_phase3 = c[1] if faction == tense else 0
				shell.refresh()
				# Zawijanie tekstu ustala wysokość dopiero po kilku klatkach.
				for i in 4:
					await get_tree().process_frame
				assert_lte(bar.max_value, bar.page, "%s, %s, napięcie %d" % [id, tense.id, int(c[0])])
				for card: FactionCard in _cards(tab):
					if card.get_node("%SchismWarningLabel").visible:
						warnings += 1
				# Spec 23, etap 9c-1: ocena drażniącej doktryny nie może wypchnąć kart poza okno.
				var axes: Dictionary = religion.axes.duplicate()
				for axis: String in ["A", "B", "C", "D"]:
					for shift: float in [5.0, -5.0]:
						religion.shift_axis(axis, shift)
						shell.refresh()
						for i in 4:
							await get_tree().process_frame
						assert_lte(bar.max_value, bar.page,
							"%s, %s, napięcie %d, oś %s %+d" % [id, tense.id, int(c[0]), axis, int(shift)])
						for card: FactionCard in _cards(tab):
							if card.get_node("%MoodLabel").theme_type_variation == &"Warning":
								provoked += 1
						religion.axes = axes.duplicate()
		# Najdłuższe zdanie o preferencjach: cztery osie, po kolei u każdej frakcji (w danych ma je jedna na religię),
		# także u tej z odpowiedziami i ostrzeżeniem.
		var four: Array = [{"axis": "D", "direction": 1}, {"axis": "B", "direction": 1},
			{"axis": "C", "direction": -1}, {"axis": "A", "direction": 1}]
		for faction: Faction in factions:
			var preferences: Array = faction.axis_preferences
			faction.axis_preferences = four
			for tense: Faction in factions:
				for other: Faction in factions:
					other.tension = 90.0 if other == tense else 20.0
					other.turns_in_phase3 = 1 if other == tense else 0
				shell.refresh()
				for i in 4:
					await get_tree().process_frame
				assert_lte(bar.max_value, bar.page, "%s, cztery preferencje: %s, napięta %s" % [id, faction.id, tense.id])
			faction.axis_preferences = preferences
		shell.free()
		state.free()
	assert_gt(warnings, 0, "żaden stan nie pokazał ostrzeżenia o schizmie")
	assert_gt(provoked, 0, "żaden stan nie pokazał drażniącej doktryny")

# Spec 23, etap 9c-1: zdanie o preferencjach i ocena obecnej doktryny, ta sama reguła, co przy napięciu.
func test_every_faction_has_a_sentence_and_a_mood() -> void:
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	for religion: Religion in ReligionLoader.load_from_file("res://data/religions_historical.json"):
		var state := _make_state(religion.id)
		add_child_autofree(state)
		var t := await _instance_tab(state)
		for card: FactionCard in _cards(t):
			assert_string_starts_with(card.get_node("%PreferencesList").text, "Zadowoli ich: ")
			assert_eq(card.get_node("%MoodLabel").text, "Doktryna ich nie drażni")

func test_the_card_tells_when_the_doctrine_provokes_the_faction() -> void:
	var state := _make_state("islam")
	add_child_autofree(state)
	var religion: Religion = state.get_player_religion()
	var faction: Faction = religion.factions[0]
	var pref: Dictionary = faction.axis_preferences[0]
	religion.shift_axis(pref["axis"], -10.0 * pref["direction"])
	var t := await _instance_tab(state)
	for card: FactionCard in _cards(t):
		var shown: Faction = card._faction
		assert_eq(card.get_node("%MoodLabel").text,
			"Doktryna ich drażni" if TurnManager.raises_tension(religion.opposed_shift(shown))
			else "Doktryna ich nie drażni", shown.id)
	var mine: FactionCard = _cards(t).filter(func(c: FactionCard) -> bool: return c._faction == faction)[0]
	assert_string_contains(mine.get_node("%MoodLabel").text, "ich drażni")
	assert_eq(mine.get_node("%MoodLabel").theme_type_variation, &"Warning")
