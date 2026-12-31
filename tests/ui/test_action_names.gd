extends GutTest

# Spec 23, etap 9c-1: nazwy czynności zależą od religii, która działa.

const GameStateScript := preload("res://scripts/engine/GameState.gd")
const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const InputGuard := preload("res://tests/ui/input_guard.gd")
const WEST := "western_christianity"
const EAST := "eastern_christianity"
const SLAVS := "slavic_paganism"
const ARABS := "arabian_paganism"
const ISLAM := "islam"
const ZORO := "zoroastrianism"
# religia → edykt, sobór, sobór ekumeniczny, wymiana, interdykt, uczeni, schizma
const EXPECTED: Dictionary = {
	WEST: ["Edykt", "Sobór", "Sobór ekumeniczny", "Wymiana posłów", "Interdykt", "Uczeni", "Schizma"],
	"coptic_christianity": ["Edykt", "Sobór", "Sobór ekumeniczny", "Wymiana posłów", "Interdykt", "Uczeni", "Schizma"],
	SLAVS: ["Zmiana obyczaju", "Wiec", "Wspólny wiec", "Goście z darami", "Klątwa", "Żercy", "Rozłam"],
	ARABS: ["Zmiana obyczaju", "Rada plemion", "Wspólna rada", "Goście z darami", "Klątwa", "Wieszczowie", "Rozłam"],
	ISLAM: ["Fatwa", "Szura", "Wspólna narada", "Wymiana posłów", "Potępienie", "Uczeni", "Rozłam"],
	ZORO: ["Orędzie magów", "Rada magów", "Wspólna narada", "Wymiana posłów", "Potępienie", "Magowie", "Rozłam"],
}
const KEYS: Array[String] = ["edict", "council", "joint", "exchange", "interdict", "scholars", "schism"]

func _state(player_id: String) -> Node:
	var gs: Node = GameStateScript.new()
	gs.initialize(player_id, ReligionLoader.load_from_file("res://data/religions_historical.json"),
		ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json"))
	add_child_autofree(gs)
	for religion: Religion in gs.all_religions():
		religion.prestige = 1000
	return gs

func _shell(state: Node) -> MainShell:
	var shell: MainShell = MainShellScene.instantiate()
	add_child_autofree(shell)
	shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
	shell.size = Vector2(1280, 720)
	shell.bind_state(state)
	return shell

func _world(state: Node, religion_id: String) -> ActionPanel:
	var shell := _shell(state)
	shell.set_current_tab("world")
	(shell.get_node("%WorldTab") as WorldTab).preselect_religion(religion_id)
	return shell.get_node("%WorldTab").get_node("%ActionPanel")

func _button(node: Node, id: String) -> Button:
	return node.get_node("%" + id)

# Dymek zaczyna się od wyjaśnienia tylko przy nazwie innej niż chrześcijańska.
func _assert_hint(button: Button, hint: String) -> void:
	if hint == "":
		assert_false(button.tooltip_text.contains("jak "), "%s: %s" % [button.text, button.tooltip_text])
	else:
		assert_string_contains(button.tooltip_text, hint, button.text)

func _record(state: Node, kind: String, from_id: String, to_id: String) -> String:
	state.turn_events.clear()
	state.record_event(kind, from_id, to_id)
	var summary := TurnSummary.build(state)
	return "\n".join(summary.get("own", []) + summary.get("world", []))

# ---------- tabela ----------

func test_every_religion_has_every_name() -> void:
	for religion_id: String in EXPECTED:
		for i in KEYS.size():
			assert_eq(ActionNames.word(religion_id, KEYS[i]), EXPECTED[religion_id][i], "%s %s" % [religion_id, KEYS[i]])
	for religion: Religion in ReligionLoader.load_from_file("res://data/religions_historical.json"):
		for key: String in ActionNames.CHRISTIAN:
			assert_ne(ActionNames.word(religion.id, key), "", "%s %s" % [religion.id, key])

func test_religion_outside_the_table_uses_christian_names() -> void:
	for key: String in ActionNames.CHRISTIAN:
		assert_eq(ActionNames.word("judaism", key), ActionNames.CHRISTIAN[key], key)

func test_every_set_only_overrides_known_keys() -> void:
	for names: Dictionary in [ActionNames.SLAVIC, ActionNames.ARABIAN, ActionNames.ISLAMIC, ActionNames.ZOROASTRIAN]:
		for key: String in names:
			assert_true(ActionNames.CHRISTIAN.has(key), key)

func test_schism_child_inherits_the_names() -> void:
	for religion_id: String in EXPECTED:
		for key: String in ActionNames.CHRISTIAN:
			assert_eq(ActionNames.word(religion_id + "_frakcja_schizma", key), ActionNames.word(religion_id, key), key)

func test_schism_religion_is_named_after_the_split() -> void:
	for row: Array in [[WEST, "(Schizma)"], [SLAVS, "(Rozłam)"], [ISLAM, "(Rozłam)"], [ZORO, "(Rozłam)"]]:
		var state := _state(row[0])
		var religion: Religion = state.get_player_religion()
		var faction: Faction = religion.factions[0]
		faction.influence = 0.6
		var child := SchismManager.new().trigger_schism(faction, religion, state)
		assert_eq(child.display_name, "%s %s" % [faction.display_name, row[1]])

# ---------- przyciski gracza ----------

func test_faith_window_uses_the_player_names() -> void:
	for player_id: String in EXPECTED:
		var names: Array = EXPECTED[player_id]
		var plain: bool = names[0] == "Edykt"
		var shell := _shell(_state(player_id))
		shell.set_current_tab("faith")
		var faith: Node = shell.get_node("%FaithTab")
		var actions: DoctrineActions = faith.find_children("*", "DoctrineActions", true, false)[0]
		var edict := _button(actions, "EdictButton")
		var council := _button(actions, "CouncilButton")
		assert_string_starts_with(edict.text, names[0] + " ")
		assert_string_starts_with(council.text, names[1] + " ")
		_assert_hint(edict, "" if plain else "Działa jak edykt.")
		_assert_hint(council, "" if plain else "Działa jak sobór.")
		assert_string_starts_with((faith.get_node("%ScholarsButton") as Button).text, names[5] + " i idee")
		var scholars: ScholarPanel = faith.get_node("%ScholarPanel")
		assert_eq((scholars.get_node("Heading") as Label).text, names[5])
		var send := _button(scholars, "SendButton")
		assert_string_starts_with(send.text, "Wyślij %s (" % ActionNames.word(player_id, "scholars_acc"))
		_assert_hint(send, "" if names[5] == "Uczeni" else "Działają jak uczeni.")

func test_world_window_uses_the_player_names() -> void:
	for player_id: String in EXPECTED:
		var names: Array = EXPECTED[player_id]
		var plain: bool = names[0] == "Edykt"
		var state := _state(player_id)
		var panel := _world(state, EAST)
		var joint := _button(panel, "EcuCouncilButton")
		var exchange := _button(panel, "MissionariesButton")
		var interdict := _button(panel, "InterdictButton")
		assert_string_starts_with(joint.text, "⚖ " + ("Sobór ekum." if plain else names[2]))
		assert_string_starts_with(exchange.text, "📜 " + names[3])
		assert_string_starts_with(interdict.text, "⛔ " + names[4])
		_assert_hint(joint, "" if plain else "Działa jak sobór ekumeniczny.")
		_assert_hint(exchange, "Działa jak wymiana posłów." if names[3] != "Wymiana posłów" else "")
		_assert_hint(interdict, "" if plain else "Działa jak interdykt.")
		# istniejąca treść dymka (powód blokady) zostaje
		var reason := DiplomacyTexts.interdict(state, player_id, EAST)
		if reason != "":
			assert_string_contains(interdict.tooltip_text, reason)

func test_interdict_confirmation_names_the_action() -> void:
	for row: Array in [[WEST, "Rzucić interdykt?", "Rzuć interdykt"], [SLAVS, "Rzucić klątwę?", "Rzuć klątwę"],
			[ISLAM, "Ogłosić potępienie?", "Ogłoś potępienie"]]:
		var panel := _world(_state(row[0]), EAST)
		_button(panel, "InterdictButton").emit_signal("pressed")
		var confirm: ConfirmPopup = panel.get_node("%ConfirmDialog")
		assert_string_starts_with(confirm.dialog_text, row[1])
		assert_eq(confirm.get_ok_button().text, row[2])
		confirm.hide()

func test_vassal_and_peace_councils_are_named_after_the_council() -> void:
	for row: Array in [[WEST, "Sobór wasalski", "Sobór Pokojowy"], [SLAVS, "Wiec wasalski", "Wiec pokojowy"],
			[ARABS, "Rada wasalska", "Rada pokojowa"], [ISLAM, "Szura wasalska", "Szura pokojowa"],
			[ZORO, "Rada wasalska", "Rada pokojowa"]]:
		var state := _state(row[0])
		state.get_religion(EAST).suzerain_id = row[0]
		var panel := _world(state, EAST)
		assert_string_starts_with(_button(panel, "VassalCouncilButton").text, "⚖↓ " + row[1])
		var war := War.new()
		war.attacker_id = row[0]
		war.defender_id = ZORO if row[0] != ZORO else ISLAM
		war.state = "BATTLING"
		state.active_wars.append(war)
		var section: ConflictSection = load("res://scenes/ui/world/ConflictSection.tscn").instantiate()
		add_child_autofree(section)
		section.bind_state(state)
		section.refresh()
		var found := section.find_children("*", "Button", true, false).filter(
			func(button: Button) -> bool: return button.text.begins_with(row[2] + " ("))
		assert_eq(found.size(), 1, row[2])
		assert_eq(found[0].tooltip_text, "" if row[0] == WEST else "Działa jak Sobór Pokojowy.")

func test_province_button_sends_the_exchange() -> void:
	for row: Array in [[SLAVS, "📜 Wyślij gości z darami", "Goście z darami: "], [ISLAM, "📜 Wyślij posłów", "Wymiana posłów: "]]:
		var state := _state(row[0])
		var actions: ProvinceActions = load("res://scenes/ui/map/ProvinceActions.tscn").instantiate()
		add_child_autofree(actions)
		actions.bind(state, "lewant" if row[0] != ISLAM else "rzym")
		var button := _button(actions, "MissionButton")
		assert_eq(button.text, row[1])
		assert_string_contains(button.tooltip_text, row[2])

# ---------- kto działa ----------

func test_turn_summary_names_the_action_after_the_actor() -> void:
	var state := _state(WEST)
	for row: Array in [
			["interdict", WEST, SLAVS, "Rzucasz interdykt: "], ["interdict", SLAVS, WEST, "Klątwa przeciw Tobie, autor: "],
			["interdict", ISLAM, WEST, "Potępienie przeciw Tobie, autor: "],
			["condemnation_joined", WEST, SLAVS, "Dołączasz do potępienia: "],
			["condemnation_joined", SLAVS, WEST, "Do potępienia Twojej religii dołącza: "],
			["council_held", WEST, SLAVS, "Sobór ekumeniczny z Twoim udziałem: "],
			["council_held", ISLAM, WEST, "Wspólna narada z Twoim udziałem: "],
			["council_held", ARABS, ISLAM, "Wspólna rada: "],
			["missionaries_sent", WEST, SLAVS, "Wysyłasz posłów: "],
			["missionaries_sent", SLAVS, WEST, "Przybywają do Ciebie goście z darami: "],
			["schism", SLAVS, ISLAM, "Rozłam, "], ["schism", EAST, ISLAM, "Schizma, "],
			["schism", WEST, EAST, "Schizma w Twojej religii."]]:
		assert_string_starts_with(_record(state, row[0], row[1], row[2]), row[3])
	state = _state(SLAVS)
	for row: Array in [
			["interdict", SLAVS, WEST, "Rzucasz klątwę: "], ["interdict", WEST, SLAVS, "Interdykt przeciw Tobie, autor: "],
			["missionaries_sent", SLAVS, WEST, "Wysyłasz gości z darami: "],
			["condemnation_joined", SLAVS, WEST, "Dołączasz do potępienia: "],
			["condemnation_joined", WEST, SLAVS, "Do potępienia Twojej religii dołącza: "],
			["missionaries_sent", ISLAM, SLAVS, "Przybywają do Ciebie posłowie: "],
			["schism", SLAVS, ISLAM, "Rozłam w Twojej religii."]]:
		assert_string_starts_with(_record(state, row[0], row[1], row[2]), row[3])
	for row: Array in [[SLAVS, "Żercy wrócili"], [ISLAM, "Uczeni wrócili"], [ZORO, "Magowie wrócili"], [ARABS, "Wieszczowie wrócili"]]:
		assert_string_starts_with(_record(_state(row[0]), "scholar_fruitless", row[0], EAST), row[1])

func test_world_window_names_what_others_did() -> void:
	var state := _state(WEST)
	var rel := DiplomacyManager.new().get_or_create_relation(state, WEST, SLAVS)
	rel.theological_trust = 50.0
	rel.change_trust(-10.0, "interdict", SLAVS, 1)
	assert_string_contains(DiplomacyTexts.trust_change(state, rel), "(klątwa, autor: ")
	rel.change_trust(5.0, "missionaries", SLAVS, 1)
	assert_string_contains(DiplomacyTexts.trust_change(state, rel), "(goście z darami, autor: ")
	state.get_player_religion().interdict_grievance_from_id = SLAVS
	state.get_player_religion().interdict_grievance_until = state.current_turn + 5
	var panel := _world(state, SLAVS)
	assert_string_starts_with((panel.get_node("%GrievanceLabel") as Label).text, "⚠ Klątwa przeciw Tobie")
	var item := RelationListItem.new()
	add_child_autofree(item)
	item.set_data(state.get_religion(SLAVS), "⚠")
	assert_string_ends_with(item.tooltip_text, ": klątwa przeciw Tobie")

func test_dialogs_name_the_action_after_the_sender() -> void:
	var state := _state(WEST)
	var dialog: WarDecisionDialog = load("res://scenes/ui/dialogs/WarDecisionDialog.tscn").instantiate()
	add_child_autofree(dialog)
	dialog.bind_state(state)
	dialog.show_condemnation({"from_id": SLAVS, "target_id": ISLAM})
	assert_string_starts_with((dialog.get_node("%TitleLabel") as Label).text, "Klątwa przeciw: ")
	dialog = load("res://scenes/ui/dialogs/WarDecisionDialog.tscn").instantiate()
	add_child_autofree(dialog)
	dialog.bind_state(state)
	dialog.show_proposal({"from_id": ARABS, "to_id": WEST, "kind": "council", "axis": "A"})
	assert_string_starts_with((dialog.get_node("%TitleLabel") as Label).text, "Zaproszenie na wspólną radę: ")

func test_map_people_name_the_exchange_after_the_sender() -> void:
	for row: Array in [[SLAVS, "Goście z darami: "], [WEST, "Wymiana posłów: "]]:
		var state := _state(ISLAM)
		var mission := MissionaryMission.new()
		mission.source_id = row[0]
		mission.target_id = ISLAM
		mission.initiator_id = row[0]
		mission.turns_remaining = 3
		state.missionary_missions.append(mission)
		var scenes := MapScenes.build(state).filter(
			func(scene: MapScene) -> bool: return scene.kind == "missionary")
		assert_eq(scenes.size(), 1)
		assert_string_starts_with(scenes[0].description, row[1])

# Obie połówki wymiany to na mapie jedno poselstwo: jej inicjatora.
func test_an_exchange_shows_only_the_envoys_of_its_initiator() -> void:
	var state := _state(ISLAM)
	for pair: Array in [[SLAVS, ISLAM], [ISLAM, SLAVS]]:
		var mission := MissionaryMission.new()
		mission.initiator_id = SLAVS
		mission.source_id = pair[0]
		mission.target_id = pair[1]
		mission.turns_remaining = 3
		state.missionary_missions.append(mission)
	var scenes := MapScenes.build(state).filter(
		func(scene: MapScene) -> bool: return scene.kind == "missionary")
	assert_eq(scenes.size(), 1)
	assert_eq(scenes[0].religion_id, SLAVS)
	assert_string_starts_with(scenes[0].description, "Goście z darami: ")

# ---------- przegląd ----------

# Wszystkie teksty i dymki widocznych węzłów.
func _visible_texts(node: Node) -> String:
	var result: Array[String] = []
	for child: Node in [node] + node.find_children("*", "Control", true, false):
		var control := child as Control
		if control == null or not control.is_visible_in_tree():
			continue
		if child is Label or child is Button:
			result.append(child.text)
		result.append(control.tooltip_text)
	return "\n".join(result)

func test_no_missionaries_in_any_ui_text() -> void:
	var dirs: Array[String] = ["res://scripts/ui", "res://scenes/ui"]
	var regex := RegEx.new()
	regex.compile("\"[^\"\\n]*[Mm]isjonar[^\"\\n]*\"")
	while not dirs.is_empty():
		var dir: String = dirs.pop_back()
		for sub: String in DirAccess.get_directories_at(dir):
			dirs.append(dir.path_join(sub))
		for file: String in DirAccess.get_files_at(dir):
			if file.get_extension() in ["gd", "tscn"]:
				var found := regex.search(FileAccess.get_file_as_string(dir.path_join(file)))
				assert_null(found, "%s: %s" % [file, "" if found == null else found.get_string()])

func test_pagan_windows_have_no_christian_names() -> void:
	for player_id: String in [SLAVS, ARABS]:
		var state := _state(player_id)
		var shell := _shell(state)
		# Religie bez chrześcijańskich czynności: u chrześcijan te słowa są na miejscu.
		for tab: String in ["faith", "world", "factions"]:
			shell.set_current_tab(tab)
			if tab == "world":
				(shell.get_node("%WorldTab") as WorldTab).preselect_religion(ARABS if player_id == SLAVS else SLAVS)
			var text := _visible_texts(shell).to_lower()
			for hint: String in ["działa jak edykt.", "działa jak sobór ekumeniczny.", "działa jak sobór wasalski.",
					"działa jak sobór.", "działa jak interdykt."]:
				text = text.replace(hint, "")
			for word: String in ["sobór", "sobor", "edykt", "interdykt", "misjonar", "schizm"]:
				var at := text.find(word)
				assert_eq(at, -1, "%s, %s: %s" % [player_id, tab, "" if at < 0 else text.substr(maxi(0, at - 60), 120)])

func test_longest_names_fit_the_smallest_window() -> void:
	for player_id: String in EXPECTED:
		var state := _state(player_id)
		state.get_religion(EAST).suzerain_id = player_id
		var shell := _shell(state)
		for tab: String in ["faith", "world"]:
			shell.set_current_tab(tab)
			if tab == "world":
				(shell.get_node("%WorldTab") as WorldTab).preselect_religion(EAST)
			else:
				var actions: DoctrineActions = shell.get_node("%FaithTab").find_children("*", "DoctrineActions", true, false)[0]
				actions.get_node("%BSlider").choose(-1)
			for i in 4:
				await get_tree().process_frame
			var window: Control = shell.get_node("%GameWindow")
			assert_lte(window.get_global_rect().end.x, 1280.5, "%s %s" % [player_id, tab])
			for button: Node in window.find_children("*", "Button", true, false):
				if (button as Button).is_visible_in_tree():
					assert_lte((button as Button).get_global_rect().end.x, 1280.5, "%s: %s" % [player_id, button.text])
