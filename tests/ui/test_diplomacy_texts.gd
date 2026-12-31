extends GutTest

# Spec 23 etap 6a: przed kliknięciem widać, czy NPC się zgodzi i czego brakuje.
const ActionPanelScene := preload("res://scenes/ui/world/ActionPanel.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const InputGuard := preload("res://tests/ui/input_guard.gd")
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

# Skutek albo powód blokady obok przycisku.
func _info(panel: ActionPanel, action: String) -> String:
	var button: Button = panel.get_node("%%%sButton" % action)
	return button.get_parent().get_child(1).text if button.visible else ""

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
		"Nie zgodzi się: potrzeba zaufania od 50 (jest 34), gospodarki od 60 (jest 12.5) albo zaufania od 35 przy wspólnym wrogu (%s)."
			% state.get_religion(COPTS).display_name)
	# Obcinamy zamiast zaokrąglać, żeby wartość pod progiem nie wyglądała na spełniającą go.
	rel.theological_trust = 34.9
	rel.economic_cooperation = 59.96
	assert_string_contains(DiplomacyTexts.alliance(state, "islam", EAST), "(jest 34.9), gospodarki od 60 (jest 59.9)")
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
	assert_eq(DiplomacyTexts.council(state, "islam", EAST), "Wspólna narada z tą religią znowu od tury 11.")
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
	for row: Array in [["Alliance", "Zgodzi się. Napięcie spada o 15."], ["EcuCouncil", "Zgodzi się. "],
			["Missionaries", "Zaufanie rośnie od razu, a za %s mogą przyjść idee." % UIConstants.turns_text(
				DiplomacyManager.MISSIONARIES_TURNS)], ["VassalClient", "Ta religia zostaje Twoim patronem"],
			["VassalPatron", "Nie zgodzi się: masz za mało prowincji"]]:
		assert_string_starts_with(_info(panel, row[0]), row[1])
	assert_false(panel.get_node("%TermsLabel").visible, "w kontakcie nie ma uwagi o cenach")
	assert_eq(panel.get_node("%AllianceButton").text, "🔗 Sojusz (20⚑)")
	assert_eq(panel.get_node("%TrustBar").get_node("%ValueLabel").text, "60")
	dm.get_or_create_relation(state, "islam", EAST).theological_trust = 49.96
	panel.refresh()
	assert_eq(panel.get_node("%TrustBar").get_node("%ValueLabel").text, "49.9")
	assert_string_contains(_info(panel, "Alliance"), "(jest 49.9)")
	dm.get_or_create_relation(state, "islam", EAST).theological_trust = 60.0
	panel.set_target("western_christianity")
	assert_string_contains(_terms(panel), "Brak kontaktu: sojusz, wspólna narada i wymiana posłów kosztują więcej (×1.5).")
	assert_eq(panel.get_node("%AllianceButton").text, "🔗 Sojusz (30⚑)")
	assert_eq(panel.get_node("%EcuCouncilButton").text, "⚖ Wspólna narada (45⚑)")
	assert_eq(panel.get_node("%MissionariesButton").text, "📜 Wymiana posłów (%d⚑)" % dm.missionaries_cost(state, "islam", "western_christianity"))
	dm.get_or_create_relation(state, "islam", "western_christianity").alliance_active = true
	panel.refresh()
	assert_string_contains(_terms(panel), "Brak kontaktu: wspólna narada i wymiana posłów kosztują więcej (×1.5).")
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
	assert_string_contains(_info(panel, "VassalClient"), "Ta religia zostaje Twoim patronem")
	button.emit_signal("pressed")
	assert_eq(state.get_player_religion().suzerain_id, EAST)

func test_interdict_and_vassal_council_reasons_are_visible_text() -> void:
	var state := _state()
	state.get_religion(COPTS).suzerain_id = "islam"
	var panel := _panel(state, COPTS)
	assert_string_contains(_info(panel, "VassalCouncil"), "Wymaga Hierarchii >75.")
	assert_string_contains(_info(panel, "Interdict"), "Zaufanie spada o 25, a napięcie rośnie o 20.")
	state.get_player_religion().axes["B"] = 80.0
	state.get_player_religion().last_interdicts[COPTS] = state.current_turn
	panel.refresh()
	assert_string_contains(_info(panel, "VassalCouncil"), "Przesuwasz wybraną oś wasala.")
	assert_string_contains(_info(panel, "Interdict"), "Tę religię możesz potępić ponownie od tury %d." % (
		state.current_turn + DiplomacyManager.INTERDICT_REPEAT_TURNS))
	assert_eq(panel.get_node("%VassalCouncilButton").text, "⚖↓ Szura wasalska (30⚑)")
	panel.set_target(EAST)
	assert_false(panel.get_node("%VassalCouncilButton").is_visible_in_tree(), "nie jest naszym wasalem")
	dm.get_or_create_relation(state, "islam", COPTS).vassal_council_cooldown_until = 5
	state.current_turn = 5
	assert_eq(DiplomacyTexts.vassal_council(state, "islam", COPTS), "Szura wasalska: znowu od tury 6.")
	state.current_turn = 6
	assert_eq(DiplomacyTexts.vassal_council(state, "islam", COPTS), "")

func test_a_running_exchange_is_announced() -> void:
	var state := _state()
	dm.get_or_create_relation(state, "islam", EAST).theological_trust = 60.0
	var panel := _panel(state, EAST)
	panel.get_node("%MissionariesButton").emit_signal("pressed")
	assert_true(panel.get_node("%MissionariesButton").disabled)
	assert_string_contains(_info(panel, "Missionaries"), "Wymiana posłów z tą religią już trwa.")
	# Limit obejmuje tylko wymiany wysłane przez gracza.
	state.missionary_missions.clear()
	for i in DiplomacyManager.MISSIONARIES_MAX_EXCHANGES:
		_add_mission(state, EAST, COPTS)
	assert_eq(DiplomacyTexts.missionaries(state, "islam", EAST), "")
	for i in DiplomacyManager.MISSIONARIES_MAX_EXCHANGES:
		_add_mission(state, "islam", COPTS)
	assert_eq(DiplomacyTexts.missionaries(state, "islam", EAST),
		"Twoje trwające wymiany: 3. Więcej naraz nie rozpoczniesz.")

# === Spec 23 etap 7b: koalicje i pomoc sojusznika ===

# Bizancjum jest potępione; islam (gracz) i Koptowie mają z nim napięcie 60.
func _coalition_state() -> Node:
	var state := _state()
	state.get_religion(EAST).condemned_until = 100
	for id: String in ["islam", COPTS]:
		dm.get_or_create_relation(state, id, EAST).military_tension = 60.0
	return state

func test_the_coalition_button_shows_the_reason_and_who_agrees() -> void:
	var state := _coalition_state()
	var panel := _panel(state, EAST)
	var button: Button = panel.get_node("%ConveneButton")
	assert_eq(button.text, "🔻 Zwołaj koalicję (20⚑)")
	assert_false(button.disabled)
	var call_text := "cel jest potępiony. Zgodzą się: %s." % state.get_religion(COPTS).display_name
	assert_string_contains(_info(panel, "Convene"), call_text.left(1).to_upper() + call_text.substr(1))
	button.emit_signal("pressed")
	assert_string_contains(panel.get_node("%ConfirmDialog").dialog_text, "Powód: " + call_text)
	assert_eq(state.active_coalitions.size(), 0, "dopiero po potwierdzeniu")
	panel._on_confirmed()
	panel._on_confirmed()	# drugi raz nic
	assert_eq(state.active_coalitions.size(), 1)
	assert_eq(state.get_player_religion().prestige, 980)
	assert_false(button.visible)
	assert_string_contains(panel.get_node("%CoalitionLabel").text,
		"Koalicja przeciw: %s\nCzłonkowie (2)" % state.get_religion(EAST).display_name)

func test_leaving_the_coalition_needs_a_confirmation() -> void:
	var state := _coalition_state()
	assert_true(CoalitionManager.new().convene(state, "islam", EAST))
	var panel := _panel(state, EAST)
	var button: Button = panel.get_node("%LeaveCoalitionButton")
	assert_true(button.visible)
	assert_eq(button.text, "🔻 Wystąp z koalicji (−10⚑)")
	button.emit_signal("pressed")
	var text: String = panel.get_node("%ConfirmDialog").dialog_text
	assert_string_contains(text, "Tracisz 10 prestiżu, a koalicja nie pomoże Ci już")
	assert_string_contains(text, "koalicja się rozpadnie")
	assert_false(text.contains("Przestaniesz pomagać") or text.contains("stracisz wsparcie"), "nie ma wojny")
	panel._on_confirmed()
	assert_null(CoalitionManager.new().find_against(state, EAST))
	assert_eq(state.get_player_religion().prestige, 970)
	assert_false(button.visible)

func test_leaving_names_only_the_support_that_really_ends() -> void:
	for allied: bool in [true, false]:
		var state := _coalition_state()
		dm.get_or_create_relation(state, ARABS, EAST).military_tension = 60.0
		dm.get_or_create_relation(state, "islam", COPTS).alliance_active = allied
		assert_true(CoalitionManager.new().convene(state, "islam", EAST))
		for id: String in ["islam", COPTS]:
			var war := War.new()
			war.attacker_id = EAST
			war.defender_id = id
			war.state = "BATTLING"
			state.active_wars.append(war)
			SupportManager.new().call_supporters(state, war)
		for offer: Dictionary in state.pending_support_calls.duplicate():
			assert_true(SupportManager.new().answer(state, offer, true))
		var text := DiplomacyTexts.coalition_leave(state, "islam", EAST)
		var helpers: Array[String] = [ARABS]
		if not allied:
			helpers = [COPTS, ARABS]
		for id: String in [COPTS, ARABS]:
			assert_eq(text.get_slice("stracisz wsparcie: ", 1).get_slice("\n", 0).contains(state.get_religion(id).display_name),
				id in helpers, id)
		assert_eq(text.contains("Przestaniesz pomagać w wojnach: "), not allied, "sojusznik pomaga dalej")
		assert_false(text.contains("się rozpadnie"), "zostają dwie religie")
		# Koptowie i gracz są też sojusznikami, więc po wyjściu dalej bronią się nawzajem, ale nie pomagają w ataku.
		var copts: String = state.get_religion(COPTS).display_name
		assert_eq(text.contains("Tylko w walce o Twoje ziemie pomogą Ci nadal: %s." % copts), allied)
		assert_eq(text.contains("Tylko w walce o ziemie zaatakowanego pomożesz nadal w wojnach: %s – %s." % [
			state.get_religion(EAST).display_name, copts]), allied)
		assert_eq(text.contains("nadal"), allied)
		if allied:
			assert_eq(state.active_wars[0].coalition_supporters.size(), 2, "przed wyjściem pomaga też koalicja")
		assert_true(CoalitionManager.new().leave(state, "islam", EAST))
		var sm := SupportManager.new()
		assert_eq(sm.supporters(state.active_wars[0], "islam"), ([COPTS] if allied else []) as Array[String])
		assert_eq("islam" in sm.supporters(state.active_wars[1], COPTS), allied)
		for war: War in state.active_wars:
			assert_false(war.coalition_supporters.has("islam"), "w ataku gracz już nie pomaga")
		assert_eq(state.active_wars[0].coalition_supporters, {})

func _add_war(state: Node, attacker_id: String, defender_id: String) -> War:
	var war := War.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	war.state = "BATTLING"
	state.active_wars.append(war)
	return war

# Kto już pomaga jako sojusznik, w koalicji zyskuje tylko pomoc w ataku.
func test_convening_names_the_running_wars_and_who_already_helps() -> void:
	for allied: bool in [false, true]:
		var state := _coalition_state()
		var own := _add_war(state, EAST, "islam")
		var others := _add_war(state, EAST, COPTS)
		if allied:
			var sm := SupportManager.new()
			sm.add(state, own, COPTS, "islam", true)
			sm.add(state, others, "islam", COPTS, true)
		var panel := _panel(state, EAST)
		panel.get_node("%ConveneButton").emit_signal("pressed")
		var text: String = panel.get_node("%ConfirmDialog").dialog_text
		var copts: String = state.get_religion(COPTS).display_name
		assert_string_contains(text, "od razu pomogą Ci: %s%s." % [copts, " (już pomaga; teraz także w ataku)" if allied else ""])
		assert_string_contains(text, "od razu pomożesz: %s%s." % [copts, " (już pomagasz; teraz także w ataku)" if allied else ""])
		panel.get_node("%ConfirmDialog").hide()

func test_breaking_an_alliance_names_the_wars_that_lose_support() -> void:
	for how: String in ["ally", "also_member", "none"]:
		var state := _state()
		dm.get_or_create_relation(state, "islam", COPTS).alliance_active = true
		if how == "also_member":
			var coalition := Coalition.new()
			coalition.target_id = EAST
			coalition.members = ["islam", COPTS]
			state.active_coalitions.append(coalition)
		var sm := SupportManager.new()
		if how != "none":
			for pair: Array in [["islam", COPTS], [COPTS, "islam"]]:
				var war := _add_war(state, EAST, pair[1])
				sm.add(state, war, pair[0], pair[1], true)
				if how == "also_member":
					sm.add(state, war, pair[0], pair[1], false)
		var panel := _panel(state, COPTS)
		panel.get_node("%BreakAllianceButton").emit_signal("pressed")
		var text: String = panel.get_node("%ConfirmDialog").dialog_text
		var east: String = state.get_religion(EAST).display_name
		var copts: String = state.get_religion(COPTS).display_name
		var islam: String = state.get_religion("islam").display_name
		assert_eq(text.contains("Przestaniesz pomagać w wojnach: %s – %s." % [east, copts]), how == "ally", how)
		assert_eq(text.contains("Stracisz wsparcie w swoich wojnach: %s – %s (%s)." % [east, islam, copts]), how == "ally", how)
		assert_eq(text.contains("wojnach"), how == "ally", how)
		panel.get_node("%ConfirmDialog").hide()
		panel._on_confirmed()
		if how != "none":
			assert_eq(sm.supporters(state.active_wars[0], COPTS).is_empty(), how == "ally")
			assert_eq(sm.supporters(state.active_wars[1], "islam").is_empty(), how == "ally")

# Licznik rusza się dopiero przy rozliczeniu tury, więc nowy powód od razu chowa odliczanie.
func test_the_countdown_is_shown_only_without_a_reason() -> void:
	var state := _coalition_state()
	assert_true(CoalitionManager.new().convene(state, "islam", EAST))
	state.active_coalitions[0].turns_without_reason = CoalitionManager.DISSOLUTION_TURNS - 1
	var panel := _panel(state, EAST)
	var label: Label = panel.get_node("%CoalitionLabel")
	assert_false(label.text.contains("nie daje już powodu"), label.text)
	state.get_religion(EAST).condemned_until = 0
	panel.refresh()
	assert_string_contains(label.text, "Cel nie daje już powodu. Rozpadnie się za 1 turę.")

# OK okienka leży nad siatką przycisków, a część z nich działa bez potwierdzenia.
func test_a_double_click_on_the_dialog_does_not_start_another_action() -> void:
	for confirms: bool in [true, false]:
		var state := _coalition_state()
		var client: Religion = state.get_religion(EAST)
		state.active_wars.clear()
		var rel := dm.get_or_create_relation(state, "islam", EAST)
		rel.military_tension = 40.0
		rel.theological_trust = 90.0
		var panel := _panel(state, EAST)
		var alliance: Button = panel.get_node("%AllianceButton")
		assert_false(alliance.disabled, alliance.tooltip_text)
		panel.get_node("%InterdictButton").emit_signal("pressed")
		panel.get_node("%ConfirmDialog").hide()
		if confirms:
			panel._pending_action = ""	# sama blokada, bez skutków potępienia
			panel._on_confirmed()
		else:
			panel._on_confirm_canceled()
		InputGuard.prolong(panel)
		for name: String in ["Alliance", "Missionaries", "VassalPatron", "VassalClient", "EcuCouncil", "Interdict"]:
			panel.get_node("%" + name + "Button").emit_signal("pressed")
		assert_false(rel.alliance_active)
		assert_eq(state.missionary_missions.size(), 0)
		assert_eq(client.suzerain_id + state.get_player_religion().suzerain_id, "")
		assert_false(panel.get_node("%PickerContainer").visible)
		assert_eq(panel._pending_action, "")
		InputGuard.expire(panel)
		alliance.emit_signal("pressed")
		assert_true(rel.alliance_active)

# Silnik pozwala na każdą z tych akcji, więc po OK okienka zatrzymuje je tylko blokada.
func test_the_guard_stops_actions_that_the_engine_allows() -> void:
	for action: String in ["patron", "council", "vassal_council"]:
		var state := _state()
		var player: Religion = state.get_player_religion()
		var copts: Religion = state.get_religion(COPTS)
		dm.get_or_create_relation(state, "islam", COPTS).theological_trust = 60.0
		var run: Callable
		var panel := _panel(state, COPTS)
		match action:
			"patron":
				for province: Province in state.province_graph.provinces_with_owner(EAST):
					province.change_owner("islam")
				dm.get_or_create_relation(state, COPTS, ARABS).military_tension = 70.0
				assert_eq(dm.suzerainty_block_reason(state, COPTS, "islam"), "")
				run = panel._invoke_vassal_patron
			"council":
				copts.axes["A"] = 70.0
				assert_eq(dm.council_block_reason(state, "islam", COPTS), "")
				run = panel._on_council_axis_chosen.bind("A")
			"vassal_council":
				copts.suzerain_id = "islam"
				player.axes["B"] = 80.0
				assert_eq(dm.vassal_council_block_reason(state, "islam", COPTS), "")
				run = panel._on_picker_executed.bind("A", 5.0)
		var before := [player.prestige, copts.suzerain_id, copts.axes.duplicate()]
		panel._guard_next_click()
		InputGuard.prolong(panel)
		run.call()
		assert_eq([player.prestige, copts.suzerain_id, copts.axes], before, action)
		InputGuard.expire(panel)
		run.call()
		assert_ne([player.prestige, copts.suzerain_id, copts.axes], before, action)

func test_the_guard_works_during_the_refresh_and_is_renewed_after_it() -> void:
	var panel := _panel(_coalition_state(), EAST)
	var during_refresh: Array[int] = []
	panel.state_changed.connect(func() -> void:
		during_refresh.append(panel._guard_until_msec)
		panel._guard_until_msec = 0)
	panel._on_confirmed()
	assert_gt(during_refresh[0], 0)
	assert_gt(panel._guard_until_msec, 0)

func test_the_missing_reason_for_a_coalition_names_the_annexation_in_a_war() -> void:
	var state := _coalition_state()
	state.get_religion(EAST).condemned_until = 0
	assert_string_contains(DiplomacyTexts.coalition(state, "islam", EAST),
		"nie zabrała ziemi w takiej wojnie od %d tur" % CoalitionManager.ANNEXATION_MEMORY_TURNS)

func test_every_reason_against_a_coalition_has_a_text() -> void:
	for code: String in ["target_defeated", "bond", "partner", "exists", "tension", "no_reason", "tired",
			"prestige", "nobody"]:
		var state := _coalition_state()
		match code:
			"target_defeated": state.get_religion(EAST).defeated_at_turn = 1
			"bond": dm.get_or_create_relation(state, "islam", EAST).alliance_active = true
			"partner", "exists":
				var coalition := Coalition.new()
				coalition.target_id = COPTS if code == "partner" else EAST
				coalition.members.assign(["islam", EAST] if code == "partner" else [COPTS, ARABS])
				state.active_coalitions.append(coalition)
			"tension": dm.get_or_create_relation(state, "islam", EAST).military_tension = 39.0
			"no_reason": state.get_religion(EAST).condemned_until = 0
			"tired": state.get_player_religion().war_weariness = 60.0
			"prestige": state.get_player_religion().prestige = 0
			"nobody": dm.get_or_create_relation(state, COPTS, EAST).military_tension = 0.0
		assert_eq(CoalitionManager.new().block_reason(state, "islam", EAST), code)
		var text := DiplomacyTexts.coalition(state, "islam", EAST)
		assert_ne(text, "", code)
		assert_ne(text, DiplomacyTexts.UNAVAILABLE, code)
		assert_string_contains(_info(_panel(state, EAST), "Convene"), text)

func test_an_ally_shows_whether_one_can_count_on_it() -> void:
	var state := _state()
	dm.get_or_create_relation(state, "islam", COPTS).alliance_active = true
	assert_string_contains(_terms(_panel(state, COPTS)), "Pomoc w obronie: możesz na nią liczyć.")
	dm.get_or_create_relation(state, COPTS, EAST).alliance_active = true
	assert_string_contains(_terms(_panel(state, COPTS)), "chyba że napadnie Cię ktoś, z kim łączy ją więź (%s)"
		% state.get_religion(EAST).display_name)
	state.get_religion(COPTS).war_weariness = 65.0
	assert_string_contains(_terms(_panel(state, COPTS)), "teraz odmówi, bo jej zmęczenie wojną to 65")
	state.get_religion(COPTS).defeated_at_turn = 1
	assert_string_contains(_terms(_panel(state, COPTS)), "Pomoc w obronie: żadnej, bo ta religia już przegrała.")
	assert_false(_terms(_panel(state, EAST)).contains("Pomoc w obronie"), "tylko przy własnym sojuszniku")

# === Prognoza przed wypowiedzeniem wojny ===

func test_the_forecast_names_the_helpers_and_the_change_of_the_chance() -> void:
	var state := _coalition_state()
	dm.get_or_create_relation(state, "western_christianity", EAST).alliance_active = true
	assert_true(CoalitionManager.new().convene(state, "islam", EAST))
	var before: int = state.relations.size()
	var text := DiplomacyTexts.war_forecast(state, EAST, ["border_dispute"], "lewant")
	var sm := SupportManager.new()
	var wm := WarManager.new()
	var war := sm.forecast(state, "islam", EAST, "border_dispute")
	var with_help := roundi(100.0 * wm.win_chance(war, "islam", "lewant", state))
	sm.end_war(state, war)
	var alone := roundi(100.0 * wm.win_chance(war, "islam", "lewant", state))
	assert_eq(text, DiplomacyTexts.army_strength(state, EAST) + "\nWesprą Cię: %s.\nObrońcę wesprą: %s.\nSzansa ataku dziś: %d%%, bez wsparcia %d%%." % [
		state.get_religion(COPTS).display_name, state.get_religion("western_christianity").display_name, with_help, alone])
	assert_eq(state.active_wars.size(), 0)
	assert_eq(state.relations.size(), before)

func test_a_forecast_without_helpers_shows_one_chance() -> void:
	var text := DiplomacyTexts.war_forecast(_state(), EAST, ["border_dispute"], "lewant")
	assert_true(text.begins_with(DiplomacyTexts.army_strength(_state(), EAST) + "\nObrońcy nikt nie wesprze.\nSzansa ataku dziś: "), text)
	assert_false(text.contains("bez wsparcia"))
	assert_eq(DiplomacyTexts.war_forecast(_state(), EAST, [], "lewant"), "", "bez powodu nie ma wojny")

# Rewanż nie wskazuje prowincji, więc pokazuje najlepszy atak; bez wspólnej granicy nie ma czego atakować.
func test_the_rewanz_forecast_speaks_of_the_best_attack() -> void:
	var state := _state()
	var best := roundi(100.0 * AIManager.best_attack_chance(SupportManager.new().forecast(state, "islam", EAST, "rewanz"), state))
	assert_eq(DiplomacyTexts.war_forecast(state, EAST, ["rewanz"]),
		DiplomacyTexts.army_strength(state, EAST) + "\nObrońcy nikt nie wesprze.\nSzansa najlepszego ataku dziś: %d%%." % best)
	dm.get_or_create_relation(state, EAST, "western_christianity").alliance_active = true
	assert_eq(DiplomacyTexts.war_forecast(state, "western_christianity", ["rewanz"]),
		DiplomacyTexts.army_strength(state, "western_christianity") + "\nObrońcę wesprą: %s." % state.get_religion(EAST).display_name)

func test_a_hopeless_attack_shows_zero_percent() -> void:
	var state := _state()
	state.get_player_religion().prestige = 0
	for province: Province in state.province_graph.provinces_with_owner("islam"):
		province.population = 0
	assert_string_contains(DiplomacyTexts.war_forecast(state, EAST, ["rewanz"]), "Szansa najlepszego ataku dziś: 0%.")
	assert_string_contains(DiplomacyTexts.war_forecast(state, EAST, ["rewanz"], "lewant"), "Szansa ataku dziś: 0%.")

# Prestiż to część siły, więc droższy powód daje mniejszą szansę; zapowiedź ma się zgadzać z pierwszym uderzeniem.
func test_the_forecast_counts_the_cost_of_each_reason() -> void:
	var chances: Array[int] = []
	for cb: String in ["rewanz", "border_dispute"]:
		var state := _state()
		var player: Religion = state.get_player_religion()
		player.prestige = 40
		player.interdict_grievance_from_id = EAST
		player.interdict_grievance_until = state.current_turn + 5
		var both := DiplomacyTexts.war_forecast(state, EAST, ["rewanz", "border_dispute"], "lewant")
		assert_eq(player.prestige, 40)
		var war := WarManager.new().declare_war("islam", EAST, cb, state)
		assert_not_null(war)
		chances.append(roundi(100.0 * WarManager.new().win_chance(war, "islam", "lewant", state)))
		assert_string_contains(both, "\nSzansa ataku dziś:\n")
		assert_string_contains(both, "\n%s: %d%%" % [UIConstants.casus_belli_label(cb), chances[-1]])
		assert_false(both.contains("bez wsparcia"), "nikt nie wspiera")
	assert_gt(chances[0], chances[1])

func test_several_reasons_share_one_header() -> void:
	var state := _state()
	dm.get_or_create_relation(state, COPTS, EAST).alliance_active = true
	var sm := SupportManager.new()
	var wm := WarManager.new()
	var expected := DiplomacyTexts.army_strength(state, EAST) + "\nObrońcę wesprą: %s.\nSzansa ataku dziś (w nawiasie bez wsparcia):" % state.get_religion(COPTS).display_name
	for cb: String in ["rewanz", "border_dispute"]:
		var war := sm.forecast(state, "islam", EAST, cb)
		var with_help := roundi(100.0 * wm.win_chance(war, "islam", "lewant", state))
		sm.end_war(state, war)
		var alone := roundi(100.0 * wm.win_chance(war, "islam", "lewant", state))
		assert_ne(with_help, alone)
		expected += "\n%s: %d%% (%d%%)" % [UIConstants.casus_belli_label(cb), with_help, alone]
	assert_eq(DiplomacyTexts.war_forecast(state, EAST, ["rewanz", "border_dispute"], "lewant"), expected)

func test_the_forecast_is_shown_before_both_ways_of_declaring_a_war() -> void:
	var state := _state()
	dm.get_or_create_relation(state, COPTS, EAST).alliance_active = true
	var actions: ProvinceActions = load("res://scenes/ui/map/ProvinceActions.tscn").instantiate()
	add_child_autofree(actions)
	actions.bind(state, "lewant")
	actions.get_node("%WarButton").emit_signal("pressed")
	var shown: String = actions.get_node("%CBPicker").get_node("%ForecastLabel").text
	assert_eq(shown, DiplomacyTexts.war_forecast(state, EAST,
		WarManager.new().declarable_casus_belli(state.get_player_religion(), state.get_religion(EAST), state), "lewant"))
	assert_string_contains(shown, "Obrońcę wesprą: " + state.get_religion(COPTS).display_name)
	var player: Religion = state.get_player_religion()
	player.interdict_grievance_from_id = EAST
	player.interdict_grievance_until = state.current_turn + 5
	var panel := _panel(state, EAST)
	panel.get_node("%RewanzButton").emit_signal("pressed")
	assert_string_contains(panel.get_node("%ConfirmDialog").dialog_text, DiplomacyTexts.war_forecast(state, EAST, ["rewanz"]))
