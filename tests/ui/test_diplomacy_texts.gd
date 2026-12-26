extends GutTest

# Spec 23 etap 6a: przed kliknięciem widać, czy NPC się zgodzi i czego brakuje.
const ActionPanelScene := preload("res://scenes/ui/world/ActionPanel.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const EAST := "eastern_christianity"
const COPTS := "coptic_christianity"
const ARABS := "arabian_paganism"

var dm := DiplomacyManager.new()

func _state() -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("islam", ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in gs.all_religions():
		religion.prestige = 1000
		religion.axes = {"A": 50.0, "B": 50.0, "C": 50.0, "D": 50.0}
		religion.factions.clear()
	return gs

func _panel(state: Node, target_id: String) -> ActionPanel:
	var panel: ActionPanel = ActionPanelScene.instantiate()
	add_child_autofree(panel)
	panel.bind_state(state)
	panel.set_target(target_id)
	return panel

func _terms(panel: ActionPanel) -> String:
	return panel.get_node("%TermsLabel").text

func test_alliance_text_lists_all_three_paths_and_the_common_enemy() -> void:
	var state := _state()
	var rel := dm.get_or_create_relation(state, "islam", EAST)
	rel.theological_trust = 34.0
	rel.economic_cooperation = 12.5
	for id: String in ["islam", EAST]:
		dm.get_or_create_relation(state, id, COPTS).military_tension = 60.0
	assert_eq(DiplomacyTexts.alliance(state, "islam", EAST),
		"Nie zgodzi się: potrzeba zaufania od 50 (jest 34.0), ekonomii od 60 (jest 12.5) albo zaufania od 35 przy wspólnym wrogu (%s)."
			% state.get_religion(COPTS).display_name)
	rel.theological_trust = 35.0
	assert_eq(DiplomacyTexts.alliance(state, "islam", EAST), "")

func test_refusals_of_the_npc_say_what_is_missing() -> void:
	var state := _state()
	var rel := dm.get_or_create_relation(state, COPTS, "islam")
	rel.theological_trust = 60.0
	state.get_religion(COPTS).axes["A"] = 80.0
	rel.military_tension = 50.0
	for text: String in [DiplomacyTexts.alliance(state, "islam", COPTS), DiplomacyTexts.council(state, "islam", COPTS),
			DiplomacyTexts.suzerainty(state, "islam", COPTS)]:
		assert_eq(text, "Nie zgodzi się: napięcie 50.0, a musi być poniżej 50.")
	rel.military_tension = 0.0
	state.get_religion(COPTS).axes["A"] = 50.0
	# islam ma jedną prowincję, Koptowie trzy.
	assert_eq(DiplomacyTexts.suzerainty(state, COPTS, "islam"),
		"Nie zgodzi się: masz za mało prowincji (1, potrzeba 6: 2 razy więcej niż ona).")
	for province: Province in state.province_graph.provinces_with_owner(EAST):
		province.owner = "islam"
	assert_string_contains(DiplomacyTexts.suzerainty(state, COPTS, "islam"), "nikt inny jej nie zagraża")
	dm.get_or_create_relation(state, COPTS, ARABS).military_tension = 70.0
	assert_eq(DiplomacyTexts.suzerainty(state, COPTS, "islam"), "")

func test_defeated_religion_gives_the_same_reason_everywhere() -> void:
	var state := _state()
	state.get_religion(COPTS).suzerain_id = "islam"
	state.get_religion(COPTS).defeated_at_turn = 1
	for text: String in [DiplomacyTexts.alliance(state, "islam", COPTS), DiplomacyTexts.council(state, "islam", COPTS),
			DiplomacyTexts.missionaries(state, "islam", COPTS), DiplomacyTexts.suzerainty(state, "islam", COPTS),
			DiplomacyTexts.vassal_council(state, "islam", COPTS), DiplomacyTexts.interdict(state, "islam", COPTS)]:
		assert_eq(text, UIConstants.TARGET_DEFEATED_TEXT)
	var panel := _panel(state, COPTS)
	for button: String in ["AllianceButton", "EcuCouncilButton", "MissionariesButton", "InterdictButton", "VassalCouncilButton"]:
		assert_true(panel.get_node("%" + button).disabled, button)
	assert_false(panel.get_node("%ReleaseButton").disabled, "wasala, który przegrał, można zwolnić")

func test_panel_shows_terms_and_real_costs_before_the_click() -> void:
	var state := _state()
	state.get_religion(EAST).axes["A"] = 70.0
	dm.get_or_create_relation(state, "islam", EAST).theological_trust = 60.0
	var panel := _panel(state, EAST)
	assert_true(panel.get_node("%TermsLabel").visible)
	for line: String in ["Sojusz: możliwe.", "Sobór: możliwe.", "Misjonarze: możliwe.", "Ty jako wasal: możliwe.",
			"Ty jako patron: Nie zgodzi się: masz za mało prowincji"]:
		assert_string_contains(_terms(panel), line)
	assert_false(_terms(panel).contains("Brak kontaktu"))
	assert_eq(panel.get_node("%AllianceButton").text, "🤝 Sojusz (20⚑)")
	panel.set_target("western_christianity")
	assert_string_contains(_terms(panel), "Brak kontaktu: sojusz, sobór i misjonarze kosztują więcej (×1.5).")
	assert_eq(panel.get_node("%AllianceButton").text, "🤝 Sojusz (30⚑)")
	assert_eq(panel.get_node("%EcuCouncilButton").text, "⚖ Sobór ekum. (45⚑)")
	assert_eq(panel.get_node("%MissionariesButton").text, "📜 Misjonarze (15⚑)")

# O swojej stronie decyduje gracz, więc przewaga prestiżu nie chowa przycisku (tu 1000 do 100).
func test_a_stronger_player_can_still_become_a_vassal() -> void:
	var state := _state()
	state.get_religion(EAST).prestige = 100
	dm.get_or_create_relation(state, "islam", EAST).theological_trust = 60.0
	var panel := _panel(state, EAST)
	var button: Button = panel.get_node("%VassalClientButton")
	assert_true(button.visible)
	assert_false(button.disabled)
	assert_string_contains(_terms(panel), "Ty jako wasal: możliwe.")
	button.emit_signal("pressed")
	assert_eq(state.get_player_religion().suzerain_id, EAST)

func test_interdict_and_vassal_council_reasons_are_visible_text() -> void:
	var state := _state()
	state.get_religion(COPTS).suzerain_id = "islam"
	var panel := _panel(state, COPTS)
	assert_string_contains(_terms(panel), "Sobór wasalski: Wymaga Hierarchii >75")
	assert_string_contains(_terms(panel), "Interdykt: możliwe.")
	state.get_player_religion().axes["B"] = 80.0
	state.get_player_religion().last_interdicts[COPTS] = state.current_turn
	panel.refresh()
	assert_string_contains(_terms(panel), "Sobór wasalski: możliwe.")
	assert_string_contains(_terms(panel), "Interdykt: Tę religię możesz potępić ponownie od tury %d." % (
		state.current_turn + DiplomacyManager.INTERDICT_REPEAT_TURNS))
	assert_eq(panel.get_node("%VassalCouncilButton").text, "⚖↓ Sobór wasalski (30⚑)")
	panel.set_target(EAST)
	assert_false(_terms(panel).contains("Sobór wasalski"), "nie jest naszym wasalem")

func test_a_running_exchange_is_announced() -> void:
	var state := _state()
	dm.get_or_create_relation(state, "islam", EAST).theological_trust = 60.0
	var panel := _panel(state, EAST)
	panel.get_node("%MissionariesButton").emit_signal("pressed")
	assert_true(panel.get_node("%MissionariesButton").disabled)
	assert_string_contains(_terms(panel), "Misjonarze: Wymiana misjonarzy z tą religią już trwa.")
