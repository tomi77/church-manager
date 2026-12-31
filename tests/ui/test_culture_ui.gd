extends GutTest

# Kultura pogan i święto w interfejsie (spec 23, etap 9e).

const GameStateScript := preload("res://scripts/engine/GameState.gd")
const PanelScene := preload("res://scenes/ui/map/ProvinceDetailPanel.tscn")
const CardScene := preload("res://scenes/ui/ReligionCard.tscn")
const InputGuard := preload("res://tests/ui/input_guard.gd")
const SLAVS := "slavic_paganism"
const ARABS := "arabian_paganism"
const EAST := "eastern_christianity"
const WEST := "western_christianity"

var _culture := CultureManager.new()

# Bez inicjatyw NPC, żeby prognoza była porównywalna z rozliczeniem.
const QuietAI := preload("res://tests/engine/test_culture.gd").CalmAI

func _state(player_id: String = SLAVS) -> Node:
	var gs: Node = GameStateScript.new()
	add_child_autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	var religions := ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph)
	gs.initialize(player_id, religions, graph)
	gs.get_player_religion().prestige = 500
	return gs

func _province(state: Node, id: String) -> Province:
	return state.province_graph.get_province(id)

func _panel(state: Node, province_id: String) -> ProvinceDetailPanel:
	var panel: ProvinceDetailPanel = PanelScene.instantiate()
	add_child_autofree(panel)
	panel.bind_state(state)
	panel.set_province(province_id)
	InputGuard.expire(panel.get_node("%Culture"))
	return panel

func _section(panel: ProvinceDetailPanel) -> CultureSection:
	return panel.get_node("%Culture")

func _text(node: Node, path: String) -> String:
	var label: Control = node.get_node(path)
	return label.text if label.visible else ""

func _war(state: Node, attacker_id: String, defender_id: String) -> void:
	var war := War.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	war.state = "BATTLING"
	state.active_wars.append(war)

# ---------- liczby ----------

func test_numbers_are_polish_and_never_show_plus_zero() -> void:
	assert_eq(CultureTexts.gain(0.6), "+0,6")
	assert_eq(CultureTexts.gain(4.0), "+4")
	assert_eq(CultureTexts.gain(0.02), "+0,1")
	assert_eq(CultureTexts.gain(0.0), "0")
	assert_eq(CultureTexts.factor(0.7), "×0,7")
	assert_eq(CultureTexts.factor(7.0 / 9.0), "×0,78")
	assert_eq(CultureTexts.factor(3.0), "×3")

func test_provinces_are_declined() -> void:
	assert_eq(CultureTexts.provinces(1), "1 prowincja")
	assert_eq(CultureTexts.provinces(3), "3 prowincje")
	assert_eq(CultureTexts.provinces(7), "7 prowincji")
	assert_eq(CultureTexts.provinces(12), "12 prowincji")
	assert_eq(CultureTexts.provinces(22), "22 prowincje")

func test_feast_names() -> void:
	assert_eq(UIConstants.feast_name(SLAVS), "Dożynki")
	assert_eq(UIConstants.feast_name(ARABS), "Święto plemion")
	assert_eq(UIConstants.feast_name(SLAVS + "_volkhvy_schizma"), "Dożynki")
	for id: String in [SLAVS, ARABS]:
		assert_ne(UIConstants.feast_name(id), UIConstants.ACTION_INFO[OwnActionManager.KUPALA_FEAST]["name"])

# ---------- obca prowincja ----------

func test_foreign_province_shows_progress_instead_of_preachers() -> void:
	var state := _state()
	var target := _province(state, "tracja")
	target.pressure[SLAVS] = 20.0
	_province(state, "jemen").owner = SLAVS	# ósma prowincja, żeby liczba prowincji coś zmieniała
	var panel := _panel(state, target.id)
	assert_true(_section(panel).visible)
	var gain := _culture.gain_per_turn(state, SLAVS, target)
	assert_eq(_text(_section(panel), "%HeadLabel"), "Twoja kultura: 20 z %d, %s na turę" % [
		int(PreacherManager.CONVERSION_PRESSURE), CultureTexts.gain(gain)])
	var info := _text(_section(panel), "%InfoLabel")
	assert_string_contains(info, "%s %s" % [CultureTexts.provinces(8), CultureTexts.factor(
		float(CultureManager.REFERENCE_PROVINCES) / 8)])
	assert_false(info.contains("wierni") or info.contains("świątynia"), "pokazane tylko mnożniki różne od 1: " + info)
	assert_false(info.contains("święto"), info)
	assert_false(panel.get_node("%Actions").get_node("%PreachButton").visible)
	assert_false(panel.get_node("%Actions").get_node("%PreachInfoLabel").visible)
	assert_false(_section(panel).get_node("%FeastButton").visible)

func test_factors_of_each_source_are_listed() -> void:
	var state := _state()
	var panonia := _province(state, "panonia")
	panonia.temple = true
	panonia.festival_until = state.current_turn + 2
	_province(state, "kijow").population = 150
	var info := _text(_section(_panel(state, "tracja")), "%InfoLabel")
	assert_string_contains(info, "%s: świątynia %s, święto %s" % [panonia.display_name,
		CultureTexts.factor(1.0 + CultureManager.TEMPLE_BONUS), CultureTexts.factor(CultureManager.FEAST_FACTOR)])
	assert_string_contains(info, "%s: wierni %s" % [_province(state, "kijow").display_name, CultureTexts.factor(0.5)])

func test_shown_gain_equals_the_next_settlement() -> void:
	for start: float in [0.0, 49.5, 70.0]:
		var state := _state()
		state.set("turn_events", [] as Array[Dictionary])
		var target := _province(state, "tracja")
		target.pressure[SLAVS] = start
		var shown := _text(_section(_panel(state, target.id)), "%HeadLabel")
		var gain := _culture.gain_per_turn(state, SLAVS, target)
		assert_string_contains(shown, "%s na turę" % CultureTexts.gain(gain))
		var turns := TurnManager.new()
		turns.set_ai_override(QuietAI.new())
		turns.process_turn(state)
		assert_almost_eq(target.get_pressure(SLAVS) - start, gain, 0.001, "start %s" % start)

func test_war_says_why_the_culture_stands() -> void:
	var state := _state()
	var target := _province(state, "tracja")
	target.pressure[SLAVS] = 70.0
	_war(state, SLAVS, EAST)
	var section := _section(_panel(state, target.id))
	assert_eq(_text(section, "%HeadLabel"), "Twoja kultura: 70 z %d, stoi" % int(PreacherManager.CONVERSION_PRESSURE))
	assert_string_contains(_text(section, "%InfoLabel"), "Wojna zatrzymuje kulturę: presja opada o %d na turę do %d." % [
		int(PreacherManager.PRESSURE_DECAY), int(Province.PASSIVE_PRESSURE_CAP)])

func test_alliance_below_the_cap_warns_about_the_limit() -> void:
	var state := _state()
	DiplomacyManager.new().get_or_create_relation(state, SLAVS, EAST).alliance_active = true
	var section := _section(_panel(state, "tracja"))
	assert_string_contains(_text(section, "%HeadLabel"), "na turę")
	assert_string_contains(_text(section, "%InfoLabel"), "Sojusz: powyżej %d kultura nie przejdzie." % int(
		Province.PASSIVE_PRESSURE_CAP))

func test_lost_border_shows_the_decay() -> void:
	var state := _state()
	_province(state, "jemen").pressure[SLAVS] = 70.0
	var section := _section(_panel(state, "jemen"))
	assert_string_contains(_text(section, "%HeadLabel"), "70 z %d, stoi" % int(PreacherManager.CONVERSION_PRESSURE))
	assert_string_contains(_text(section, "%InfoLabel"), "Brak wspólnej granicy: presja opada")
	assert_false(_section(_panel(state, "mekka")).visible, "daleka prowincja bez presji")

func test_last_province_will_not_convert() -> void:
	var state := _state()
	state.province_graph.get_province("aleksandria").owner = SLAVS
	for p: Province in state.province_graph.provinces_with_owner(EAST):
		if p.id != "tracja":
			p.owner = SLAVS
	var target := _province(state, "tracja")
	target.pressure.erase(SLAVS)
	var gain := _culture.gain_per_turn(state, SLAVS, target)
	assert_eq(_text(_section(_panel(state, target.id)), "%HeadLabel"),
		"Twoja kultura: 0 z %d, %s na turę, ale ostatnia prowincja nie zmieni wiary" % [
		int(PreacherManager.CONVERSION_PRESSURE), CultureTexts.gain(gain)])

func test_sacred_fire_is_the_reason() -> void:
	var state := _state()
	var target := _province(state, "tracja")
	target.protected_until = state.current_turn + 3
	var section := _section(_panel(state, target.id))
	assert_string_contains(_text(section, "%HeadLabel"), "stoi")
	assert_string_contains(_text(section, "%InfoLabel"), "Chroni ją Święty Ogień.")

func test_conversion_countdown() -> void:
	var state := _state()
	var target := _province(state, "tracja")
	target.pressure[SLAVS] = 90.0
	assert_string_contains(_text(_section(_panel(state, target.id)), "%InfoLabel"), "za %s" % UIConstants.turns_text(
		PreacherManager.CONVERSION_TURNS))

func test_the_owners_defence_is_announced_and_remembered() -> void:
	var state := _state()
	var province := _province(state, "italia_polnocna")
	province.pressure = {SLAVS: 40.0}
	assert_false(_text(_section(_panel(state, "italia_polnocna")), "%InfoLabel").contains("stłumić"))
	province.pressure[SLAVS] = 83.0
	assert_string_contains(_text(_section(_panel(state, "italia_polnocna")), "%InfoLabel"),
		"Od 70 właściciel może je stłumić (−25): co turę 25% szans.")
	state.current_turn = 15
	state.get_religion(WEST).prestige = 100
	assert_true(PreacherManager.new().react(state, "italia_polnocna", "suppress"))
	assert_string_contains(_text(_section(_panel(state, "italia_polnocna")), "%InfoLabel"),
		"W turze 15 właściciel stłumił Twoje wpływy (−25).")

func test_monotheist_sees_the_preachers_and_no_culture() -> void:
	var state := _state(EAST)
	var panel := _panel(state, "panonia")
	assert_false(_section(panel).visible)
	assert_true(panel.get_node("%Actions").get_node("%PreachButton").visible)
	assert_false(_section(_panel(state, "tracja")).visible)

func test_sacred_fire_keeps_saying_why_the_pressure_falls() -> void:
	for reason: String in ["war", "alliance", "no_border"]:
		var state := _state()
		var id := "jemen" if reason == "no_border" else "tracja"
		var target := _province(state, id)
		target.pressure[SLAVS] = 70.0
		target.protected_until = state.current_turn + 3
		if reason == "war":
			_war(state, SLAVS, EAST)
		elif reason == "alliance":
			DiplomacyManager.new().get_or_create_relation(state, SLAVS, EAST).alliance_active = true
		var info := _text(_section(_panel(state, id)), "%InfoLabel")
		var cause: String = {"war": "Wojna zatrzymuje kulturę", "alliance": "Sojusz zatrzymuje kulturę",
			"no_border": "Brak wspólnej granicy"}[reason]
		assert_string_contains(info, "Chroni ją Święty Ogień. %s: presja opada o %d na turę do %d." % [cause,
			int(PreacherManager.PRESSURE_DECAY), int(Province.PASSIVE_PRESSURE_CAP)])

func test_stronger_pressure_of_another_religion_is_named() -> void:
	var state := _state()
	var target := _province(state, "tracja")
	var line := "Silniejszą presję ma: %s." % state.get_religion(WEST).display_name
	target.pressure[SLAVS] = 60.0
	target.pressure[WEST] = PreacherManager.CONVERSION_PRESSURE
	assert_false(_text(_section(_panel(state, target.id)), "%InfoLabel").contains("Silniejszą"), "poniżej progu")
	target.pressure[WEST] = PreacherManager.CONVERSION_PRESSURE + 5.0
	assert_string_contains(_text(_section(_panel(state, target.id)), "%InfoLabel"), line)
	target.pressure[SLAVS] = PreacherManager.CONVERSION_PRESSURE + 9.0
	assert_false(_text(_section(_panel(state, target.id)), "%InfoLabel").contains("Silniejszą"), "gracz silniejszy")

func _empty_slavs(state: Node) -> void:
	for province: Province in state.province_graph.provinces_with_owner(SLAVS):
		province.population = 0

func test_no_believers_next_door_is_the_reason() -> void:
	var state := _state()
	_empty_slavs(state)
	var target := _province(state, "tracja")
	var section := _section(_panel(state, target.id))
	assert_string_contains(_text(section, "%HeadLabel"), "stoi")
	assert_string_contains(_text(section, "%InfoLabel"), "Brak wiernych po sąsiedzku.")
	target.pressure[SLAVS] = 70.0
	assert_string_contains(_text(_section(_panel(state, target.id)), "%InfoLabel"),
		"Brak wiernych po sąsiedzku: presja opada o %d na turę do %d." % [
		int(PreacherManager.PRESSURE_DECAY), int(Province.PASSIVE_PRESSURE_CAP)])
	var own := _text(_section(_panel(state, "panonia")), "%InfoLabel")
	assert_string_contains(own, "bez zmian (brak wiernych)")
	assert_false(own.contains("pełna presja"), own)

func test_empty_feast_province_is_named_even_when_other_neighbours_pull() -> void:
	var state := _state()
	_province(state, "panonia").population = 0
	var info := _text(_section(_panel(state, "panonia")), "%InfoLabel")
	assert_string_contains(info, "bez zmian (brak wiernych)")
	assert_false(info.contains("pełna presja"), info)

func test_slowed_rate_is_read_from_the_constant() -> void:
	var state := _state()
	_province(state, "tracja").pressure[SLAVS] = 60.0
	assert_string_contains(_text(_section(_panel(state, "tracja")), "%InfoLabel"), "Powyżej %d tempo %d%%." % [
		int(Province.PASSIVE_PRESSURE_CAP), roundi(CultureManager.OVER_CAP_RATE * 100.0)])

# ---------- święto ----------

func test_own_border_province_offers_the_feast() -> void:
	var state := _state()
	var section := _section(_panel(state, "panonia"))
	var button: Button = section.get_node("%FeastButton")
	assert_true(section.visible)
	assert_eq(button.text, "🔥 Dożynki (%d⚑)" % CultureManager.FEAST_COST)
	assert_false(button.disabled)
	var info := _text(section, "%InfoLabel")
	assert_string_contains(info, "%s przy ogniskach" % UIConstants.turns_text(CultureManager.FEAST_TURNS))
	for effect: Dictionary in _culture.feast_effect(state, "panonia"):
		assert_string_contains(info, "%s: %s → %s" % [_province(state, effect["province_id"]).display_name,
			CultureTexts.gain(effect["before"]), CultureTexts.gain(effect["after"])])

func test_own_inner_province_and_monotheist_hide_the_section() -> void:
	assert_false(_section(_panel(_state(), "gnieszno")).visible)
	assert_false(_section(_panel(_state(EAST), "tracja")).visible)

func test_feast_starts_and_counts_down() -> void:
	var state := _state()
	var panel := _panel(state, "panonia")
	var section := _section(panel)
	var button: Button = section.get_node("%FeastButton")
	watch_signals(panel)
	button.emit_signal("pressed")
	assert_signal_emitted_with_parameters(panel, "feast_started", ["panonia"])
	assert_eq(state.get_player_religion().prestige, 500 - CultureManager.FEAST_COST)
	assert_true(button.visible)
	assert_true(button.disabled)
	assert_string_contains(_text(section, "%InfoLabel"), "Dożynki potrwają jeszcze %s" % UIConstants.turns_text(
		CultureManager.FEAST_TURNS))
	var other := _section(_panel(state, "kijow"))
	assert_eq(_text(other, "%ReasonLabel"),
		"Trwa już święto w prowincji %s, a naraz może być tylko jedno." % _province(state, "panonia").display_name)

func test_feast_reasons() -> void:
	var state := _state()
	state.get_player_religion().prestige = 0
	assert_eq(_text(_section(_panel(state, "panonia")), "%ReasonLabel"),
		"Za mało prestiżu: święto kosztuje %d." % CultureManager.FEAST_COST)
	state.get_player_religion().prestige = 500
	_province(state, "tracja").protected_until = state.current_turn + 3
	_province(state, "italia_polnocna").protected_until = state.current_turn + 3
	var section := _section(_panel(state, "panonia"))
	assert_eq(_text(section, "%ReasonLabel"), "Żadnemu sąsiadowi święto teraz nic nie doda.")
	assert_string_contains(_text(section, "%InfoLabel"), "bez zmian (Święty Ogień)")

func test_second_click_of_a_double_click_costs_nothing() -> void:
	var state := _state()
	var panel: ProvinceDetailPanel = PanelScene.instantiate()
	add_child_autofree(panel)
	panel.bind_state(state)
	panel.set_province("panonia")
	_section(panel).get_node("%FeastButton").emit_signal("pressed")
	assert_eq(state.get_player_religion().prestige, 500)

# ---------- ostrzeżenie ----------

func test_threat_from_a_culture_is_named_so() -> void:
	var state := _state(EAST)
	state.current_turn = TurnManager.NPC_GRACE_TURNS + 1	# po ochronie początku gry
	var province := _province(state, "tracja")
	province.pressure[SLAVS] = 62.0
	var info := _text(_panel(state, province.id).get_node("%Defense"), "%InfoLabel")
	assert_string_contains(info, "⚠ Kultura: %s, presja 62." % state.get_religion(SLAVS).display_name)
	assert_string_contains(info, "%s na turę" % CultureTexts.gain(_culture.gain_per_turn(state, SLAVS, province)))
	assert_false(info.contains("kaznodziej"), info)
	assert_false(info.contains("przerywa misję"), info)

func test_early_protection_is_explained_on_the_players_land() -> void:
	var state := _state(EAST)
	state.current_turn = 1
	var province := _province(state, "tracja")
	province.pressure[SLAVS] = Province.PASSIVE_PRESSURE_CAP
	assert_eq(CultureTexts.stop_text(state, SLAVS, province),
		"Do tury %d chroni Cię początek gry: kultura zatrzyma się na 50." % TurnManager.NPC_GRACE_TURNS)

# ---------- mapa ----------

func test_feast_has_people_by_a_fire() -> void:
	for player_id: String in [SLAVS, EAST]:
		var state := _state(player_id)
		assert_true(MapScenes.build(state).filter(func(s: MapScene) -> bool: return s.kind == "feast").is_empty())
		assert_true(_culture.start_feast(state, SLAVS, "panonia") if player_id == SLAVS else true)
		_province(state, "panonia").festival_until = state.current_turn + 3
		var feasts := MapScenes.build(state).filter(func(s: MapScene) -> bool: return s.kind == "feast")
		assert_eq(feasts.size(), 1)
		assert_eq(feasts[0].province_id, "panonia")
		assert_eq(feasts[0].religion_id, SLAVS)
		assert_eq(feasts[0].description, "Dożynki: %s, jeszcze przez %s" % [
			_province(state, "panonia").display_name, UIConstants.turns_text(3)])
		assert_true(MapPeopleLayer.HIT.has("feast"))

# ---------- podsumowanie tury ----------

func test_summary_of_culture_conversions_and_feasts() -> void:
	var state := _state()
	var tag := CultureManager.CONVERSION_TAG
	state.record_event("converted", EAST, SLAVS, "tracja", 0, tag)
	assert_eq(TurnSummary.build(state)["own"], ["Prowincja sama przyjmuje Twoją wiarę: Tracja (tracący: %s)." %
		state.get_religion(EAST).display_name])
	var east := _state(EAST)
	east.record_event("converted", EAST, SLAVS, "tracja", 0, tag)
	assert_eq(TurnSummary.build(east)["own"], ["Tracisz prowincję, przyjęła obcą kulturę: Tracja (przejmuje: %s)." %
		east.get_religion(SLAVS).display_name])
	# Nazwy w innym rodzaju i liczbie nie psują zdań.
	for id: String in ["egipt", "morawy"]:
		var name := _province(state, id).display_name
		for row: Array in [[state, "Prowincja sama przyjmuje Twoją wiarę: %s (tracący: %s)." % [name,
				state.get_religion(EAST).display_name]], [east,
				"Tracisz prowincję, przyjęła obcą kulturę: %s (przejmuje: %s)." % [name,
				east.get_religion(SLAVS).display_name]]]:
			row[0].turn_events.clear()
			row[0].record_event("converted", EAST, SLAVS, id, 0, tag)
			assert_eq(TurnSummary.build(row[0])["own"], [row[1]])
	east.turn_events.clear()
	east.record_event(CultureManager.FEAST_EVENT, SLAVS, "", "panonia")
	assert_eq(TurnSummary.build(east)["own"], ["Tuż obok Twoich ziem święto: Dożynki, Panonia (%s)." %
		east.get_religion(SLAVS).display_name])
	east.turn_events.clear()
	east.record_event(CultureManager.FEAST_EVENT, SLAVS, "", "nowogrod")
	assert_eq(TurnSummary.build(east), {}, "dalekie święto")
	state.turn_events.clear()
	state.record_event(CultureManager.FEAST_EVENT, SLAVS, "", "panonia")
	assert_eq(TurnSummary.build(state), {}, "własne święto")

# ---------- cecha, doktryna, karta, ostrzeżenie przed krokiem ----------

func test_trait_and_doctrine_speak_about_culture() -> void:
	var state := _state(ARABS)
	assert_string_contains(TraitTexts.status(state, state.get_player_religion()), "kultura")
	for axis_value: float in [DoctrineEffects.LOW, DoctrineEffects.HIGH]:
		var text := DoctrineTexts.line("A", axis_value, true)
		assert_string_contains(text, "Twoja kultura")
		assert_false(text.contains("kaznodz"), text)
	assert_false(DoctrineTexts.limits("A", true).contains("kaznodz"))
	assert_false(DoctrineTexts.change_line("A", 50.0, 70.0, 75.0, true).contains("kaznodz"))
	assert_string_contains(DoctrineTexts.line("A", DoctrineEffects.LOW), "kaznodzieje")

func test_pagan_cards_do_not_promise_preachers() -> void:
	var state := _state()
	var card: ReligionCard = CardScene.instantiate()
	add_child_autofree(card)
	for id: String in [SLAVS, ARABS]:
		card.show_religion(state.get_religion(id), state)
		for label: Label in card.find_children("*", "Label", true, false):
			assert_false(label.text.contains("kaznodz"), label.text)

func test_aggression_against_pagans_does_not_threaten_with_preachers() -> void:
	var state := _state(EAST)
	assert_false(ProvinceActions.aggression_warning(state, SLAVS).contains("kaznodz"))
	assert_string_contains(ProvinceActions.aggression_warning(state, SLAVS), "wypowiedzieć Ci wojnę")
	assert_string_contains(ProvinceActions.aggression_warning(state, SLAVS), "nawracać Twoje ziemie kulturą")
	assert_string_contains(ProvinceActions.aggression_warning(state, WEST), "kaznodziejów")

# ---------- układ 1280x720 i klawiatura ----------

func _shell(state: Node) -> MainShell:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.disable_3d = true
	add_child_autofree(viewport)
	var shell: MainShell = load("res://scenes/ui/MainShell.tscn").instantiate()
	shell.state = state
	viewport.add_child(shell)
	shell.bind_state(state)
	for i in 4:
		await get_tree().process_frame
	return shell

# Świątynia, kataklizm, święto i ostrzeżenie o presji naraz.
func test_province_panel_fits_the_smallest_window() -> void:
	for player_id: String in [SLAVS, ARABS]:
		var state := _state(player_id)
		var id := "panonia" if player_id == SLAVS else "mekka"
		var p := _province(state, id)
		p.pressure[WEST] = 100.0
		p.temple = true
		state.get_player_religion().unheard_prayers = 1
		assert_true(DisasterManager.new().start(state, p, DisasterManager.FAMINE, QuietAI.new()) != null)
		var shell := await _shell(state)
		var map_tab: MapTab = shell.get_node("%MapTab")
		map_tab.open_province(id)
		for i in 4:
			await get_tree().process_frame
		var panel: ProvinceDetailPanel = map_tab.get_node("%DetailPanel")
		var button: Button = _section(panel).get_node("%FeastButton")
		var scroll: ScrollContainer = panel.get_node("%Scroll")
		assert_lte(panel.get_combined_minimum_size().x, 345.0, player_id)
		assert_eq(button.focus_mode, Control.FOCUS_ALL)
		scroll.ensure_control_visible(button)
		await get_tree().process_frame
		assert_true(scroll.get_global_rect().grow(1.0).encloses(button.get_global_rect()), player_id)

func test_feast_by_keyboard_updates_the_top_bar_and_the_map() -> void:
	var state := _state()
	var shell := await _shell(state)
	var map_tab: MapTab = shell.get_node("%MapTab")
	map_tab.open_province("panonia")
	var section: CultureSection = map_tab.get_node("%DetailPanel").get_node("%Culture")
	InputGuard.expire(section)
	var button: Button = section.get_node("%FeastButton")
	button.grab_focus()
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ENTER
		event.physical_keycode = KEY_ENTER
		event.pressed = pressed
		button.get_viewport().push_input(event)
	await get_tree().process_frame
	var prestige: Label = shell.get_node("%Header").get_node("%PrestigeLabel")
	assert_eq(prestige.text, "⚑ %d" % (500 - CultureManager.FEAST_COST))
	var people: Array = map_tab.find_children("*", "Node2D", true, false).filter(
		func(n: Node) -> bool: return n is MapPeopleLayer)
	assert_true(people[0].scenes.any(func(s: MapScene) -> bool: return s.kind == "feast"))
	var focus := button.get_viewport().gui_get_focus_owner()
	assert_not_null(focus)
	assert_true(map_tab.get_node("%DetailPanel").is_ancestor_of(focus))
