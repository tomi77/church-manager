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

func _add_mission(state: Node, source_id: String, target_id: String) -> void:
	var mission := MissionaryMission.new()
	mission.initiator_id = source_id
	mission.source_id = source_id
	mission.target_id = target_id
	state.missionary_missions.append(mission)

func test_alliance_text_lists_all_three_paths_and_the_common_enemy() -> void:
	var state := _state()
	var rel := dm.get_or_create_relation(state, "islam", EAST)
	rel.theological_trust = 34.0
	rel.economic_cooperation = 12.5
	for id: String in ["islam", EAST]:
		dm.get_or_create_relation(state, id, COPTS).military_tension = 60.0
	assert_eq(DiplomacyTexts.alliance(state, "islam", EAST),
		"Nie zgodzi się: potrzeba zaufania od 50 (jest 34), ekonomii od 60 (jest 12.5) albo zaufania od 35 przy wspólnym wrogu (%s)."
			% state.get_religion(COPTS).display_name)
	# Obcinamy zamiast zaokrąglać, żeby wartość pod progiem nie wyglądała na spełniającą go.
	rel.theological_trust = 34.9
	rel.economic_cooperation = 59.96
	assert_string_contains(DiplomacyTexts.alliance(state, "islam", EAST), "(jest 34.9), ekonomii od 60 (jest 59.9)")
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
		assert_eq(text, "Nie zgodzi się: napięcie 50, a musi być poniżej 50.")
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
	state.get_religion(COPTS).axes["A"] = 80.0
	assert_eq(DiplomacyTexts.suzerainty(state, COPTS, "islam"), "Dogmatyzm klienta jest za wysoki (≥80).")
	state.get_religion("islam").suzerain_id = COPTS
	assert_eq(DiplomacyTexts.suzerainty(state, COPTS, "islam"), "Patron nie może podlegać własnemu wasalowi.")
	state.get_religion("islam").suzerain_id = EAST
	assert_eq(DiplomacyTexts.suzerainty(state, COPTS, "islam"), "Religia, która sama ma patrona, nie może przyjmować wasali.")
	state.get_religion(COPTS).suzerain_id = ARABS
	assert_eq(DiplomacyTexts.suzerainty(state, COPTS, "islam"), "Klient ma już patrona.")

	# Sobór: kolejne powody w kolejności bramki.
	var player: Religion = state.get_religion("islam")
	var east: Religion = state.get_religion(EAST)
	var council_rel := dm.get_or_create_relation(state, "islam", EAST)
	player.axes["C"] = 30.0
	assert_eq(DiplomacyTexts.council(state, "islam", EAST), "Twój Synkretyzm jest za niski (30, potrzeba 35).")
	player.axes["C"] = 34.96
	assert_eq(DiplomacyTexts.council(state, "islam", EAST), "Twój Synkretyzm jest za niski (34.9, potrzeba 35).")
	player.axes["C"] = 50.0
	council_rel.theological_trust = 40.0
	assert_eq(DiplomacyTexts.council(state, "islam", EAST), "Za małe zaufanie (40, potrzeba ponad 40).")
	council_rel.theological_trust = 60.0
	assert_eq(DiplomacyTexts.council(state, "islam", EAST), "Na żadnej osi nie różnicie się o co najmniej 6.")
	east.axes["A"] = 70.0
	var against := Faction.new()
	against.influence = 1.0
	against.axis_preferences = [{"axis": "A", "direction": 1}]
	east.factions.append(against)
	assert_eq(DiplomacyTexts.council(state, "islam", EAST),
		"Nie zgodzi się: jej frakcje są przeciw na każdej osi, na której różnicie się o co najmniej 6.")
	east.factions.clear()
	council_rel.council_turn = 1
	state.current_turn = 10
	assert_eq(DiplomacyTexts.council(state, "islam", EAST), "Kolejny sobór z tą religią od tury 11.")
	state.current_turn = 11
	assert_eq(DiplomacyTexts.council(state, "islam", EAST), "")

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
	assert_eq(panel.get_node("%AllianceButton").text, "🔗 Sojusz (20⚑)")
	assert_eq(panel.get_node("%TrustLabel").text, "Zaufanie 60")
	dm.get_or_create_relation(state, "islam", EAST).theological_trust = 49.96
	panel.refresh()
	assert_eq(panel.get_node("%TrustLabel").text, "Zaufanie 49.9")
	assert_string_contains(_terms(panel), "(jest 49.9)")
	dm.get_or_create_relation(state, "islam", EAST).theological_trust = 60.0
	panel.set_target("western_christianity")
	assert_string_contains(_terms(panel), "Brak kontaktu: sojusz, sobór i misjonarze kosztują więcej (×1.5).")
	assert_eq(panel.get_node("%AllianceButton").text, "🔗 Sojusz (30⚑)")
	assert_eq(panel.get_node("%EcuCouncilButton").text, "⚖ Sobór ekum. (45⚑)")
	assert_eq(panel.get_node("%MissionariesButton").text, "📜 Misjonarze (15⚑)")
	dm.get_or_create_relation(state, "islam", "western_christianity").alliance_active = true
	panel.refresh()
	assert_string_contains(_terms(panel), "Brak kontaktu: sobór i misjonarze kosztują więcej (×1.5).")
	assert_eq(panel.get_node("%BreakAllianceButton").text, "💔 Zerwij sojusz (−10⚑)")
	assert_eq(panel.get_node("%RenounceButton").text, "⛓ Wypowiedz zwierzchnictwo (−10⚑)")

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
	assert_string_contains(_terms(panel), "Sobór wasalski: Wymaga Hierarchii >75.")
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
	dm.get_or_create_relation(state, "islam", COPTS).vassal_council_cooldown_until = 5
	state.current_turn = 5
	assert_eq(DiplomacyTexts.vassal_council(state, "islam", COPTS), "Kolejny sobór wasalski od tury 6.")
	state.current_turn = 6
	assert_eq(DiplomacyTexts.vassal_council(state, "islam", COPTS), "")

func test_a_running_exchange_is_announced() -> void:
	var state := _state()
	dm.get_or_create_relation(state, "islam", EAST).theological_trust = 60.0
	var panel := _panel(state, EAST)
	panel.get_node("%MissionariesButton").emit_signal("pressed")
	assert_true(panel.get_node("%MissionariesButton").disabled)
	assert_string_contains(_terms(panel), "Misjonarze: Wymiana misjonarzy z tą religią już trwa.")
	# Limit obejmuje tylko wymiany wysłane przez gracza.
	state.missionary_missions.clear()
	for i in DiplomacyManager.MISSIONARIES_MAX_EXCHANGES:
		_add_mission(state, EAST, COPTS)
	assert_eq(DiplomacyTexts.missionaries(state, "islam", EAST), "")
	for i in DiplomacyManager.MISSIONARIES_MAX_EXCHANGES:
		_add_mission(state, "islam", COPTS)
	assert_eq(DiplomacyTexts.missionaries(state, "islam", EAST),
		"Twoje misje w toku: 3. Więcej naraz nie wyślesz.")
