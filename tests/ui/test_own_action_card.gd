extends GutTest

const GameStateScript := preload("res://scripts/engine/GameState.gd")
const FaithTabScene := preload("res://scenes/ui/faith/FaithTab.tscn")
const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const ZORO := "zoroastrianism"
const COPTS := "coptic_christianity"
const ARABS := "arabian_paganism"
const SLAVS := "slavic_paganism"

func _state(player_id: String) -> Node:
	var gs: Node = GameStateScript.new()
	add_child_autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	gs.get_player_religion().prestige = 100
	return gs

func _show(scene: PackedScene, gs: Node) -> Control:
	var node: Control = scene.instantiate()
	add_child_autofree(node)
	await get_tree().process_frame
	node.bind_state(gs)
	return node

func _card(gs: Node) -> OwnActionCard:
	return (await _show(FaithTabScene, gs)).get_node("%OwnActionCard")

func _text(node: Node, label: String) -> String:
	return node.get_node("%" + label).text

# === Teksty ===

func test_every_action_has_a_name_and_a_description() -> void:
	assert_eq(UIConstants.ACTION_INFO.size(), OwnActionManager.COSTS.size())
	for id: String in OwnActionManager.COSTS:
		assert_ne(UIConstants.ACTION_INFO[id]["name"], "", id)
		assert_false(UIConstants.ACTION_INFO[id]["description"].contains("%d"), id)

func test_every_block_reason_has_a_text() -> void:
	var gs := _state(SLAVS)
	for reason: String in ["game_over", "cooldown", "prestige", "target_defeated", "at_war", "full", "no_mecca", "no_partners",
			"calm", "own", "alliance", "last_province", "in_transit", "too_far"]:
		assert_ne(OwnActionTexts.block_text(gs, gs.get_player_religion(), reason), "Niedostępne.", reason)

# === Karta w zakładce Wiara ===

func test_card_uses_an_action_without_a_target() -> void:
	var gs := _state(SLAVS)
	for faction: Faction in gs.get_player_religion().factions:
		faction.tension = 30.0
	var tab: FaithTab = await _show(FaithTabScene, gs)
	var card: OwnActionCard = tab.get_node("%OwnActionCard")
	assert_eq(_text(card, "NameLabel"), "Własna akcja: Święto Kupały")
	assert_eq(_text(card, "DescriptionLabel"), "Napięcie wszystkich frakcji spada o 10. Koszt 20 prestiżu, co 12 tur.")
	assert_string_contains(_text(card, "StatusLabel"), "30→20")
	var button: Button = card.get_node("%UseButton")
	assert_eq(button.text, "Święto Kupały (20⚑)")
	watch_signals(tab)
	button.pressed.emit()
	assert_signal_emitted(tab, "state_changed")
	assert_eq(gs.get_player_religion().prestige, 80)
	assert_true(button.disabled)
	assert_eq(_text(card, "StatusLabel"), "Następne użycie za 12 tur.")

func test_card_says_why_the_action_is_unavailable() -> void:
	var gs := _state(ARABS)
	var card := await _card(gs)
	assert_string_contains(_text(card, "StatusLabel"), "Gotowa. Skorzystają: ")
	gs.province_graph.get_province("mekka").owner = COPTS
	card.refresh()
	assert_eq(_text(card, "StatusLabel"), "Mekka nie należy do Ciebie.")
	assert_true(card.get_node("%UseButton").disabled)

func test_card_counts_down_the_umma_bonus() -> void:
	var gs := _state("islam")
	var card := await _card(gs)
	assert_string_contains(_text(card, "StatusLabel"), "Nie prowadzisz teraz wojny")
	card.get_node("%UseButton").pressed.emit()
	assert_eq(_text(card, "StatusLabel"), "Armia jest silniejsza jeszcze przez 5 tur.\nNastępne użycie za 12 tur.")

func test_card_counts_a_supported_war_as_fighting() -> void:
	var gs := _state("islam")
	var war := War.new()
	war.attacker_id = WEST
	war.defender_id = EAST
	war.ally_supporters.append("islam")
	gs.active_wars.append(war)
	assert_eq(_text(await _card(gs), "StatusLabel"), "Gotowa.")

func test_card_shows_the_protected_province() -> void:
	var gs := _state(ZORO)
	var province: Province = gs.province_graph.provinces_with_owner(ZORO)[0]
	province.protected_until = gs.current_turn + 3
	assert_string_contains(_text(await _card(gs), "StatusLabel"),
		"Święty Ogień chroni prowincję %s jeszcze przez 3 tury." % province.display_name)

func test_card_waits_a_turn_after_another_doctrine_change() -> void:
	var gs := _state(EAST)
	gs.get_player_religion().last_doctrine_action_turn = gs.current_turn
	assert_eq(_text(await _card(gs), "StatusLabel"), "Od następnej tury: w tej doktryna była już zmieniana.")

func test_card_hidden_without_an_action() -> void:
	var gs := _state(SLAVS)
	gs.get_player_religion().action_id = ""
	assert_false((await _card(gs)).visible)

func test_card_leads_to_the_tab_with_the_target() -> void:
	for row: Array in [[WEST, "world"], [ZORO, "map"], [COPTS, "map"]]:
		var shell: MainShell = await _show(MainShellScene, _state(row[0]))
		shell.set_current_tab("faith")
		shell.find_child("OwnActionCard", true, false).get_node("%UseButton").pressed.emit()
		assert_eq(shell.get_node("%TabBar").current_tab, row[1], row[0])

# === Sobór cesarski ===

func test_imperial_council_button_sits_with_the_other_doctrine_actions() -> void:
	var gs := _state(EAST)
	var tab: FaithTab = await _show(FaithTabScene, gs)
	assert_false(tab.get_node("%OwnActionCard").get_node("%UseButton").visible)
	var doctrine: DoctrineActions = tab.get_node("%DoctrineActions")
	var button: Button = doctrine.get_node("%ImperialCouncilButton")
	assert_true(button.visible)
	assert_true(button.disabled, "nie wybrano osi")
	doctrine.get_node("%ASlider").choose(-1)
	assert_false(button.disabled)
	for entry: Dictionary in DoctrineManager.new().preview(gs.get_player_religion(), DoctrineManager.ACTION_IMPERIAL_COUNCIL, "A", -1):
		assert_true(doctrine.get_node("%Forecast").get_children().any(func(cell: Label) -> bool:
			return cell.text.begins_with("%d→%d, potem" % [roundi(entry["faction"].tension), roundi(entry["tension_after"])])))
	assert_eq(doctrine.get_node("%Forecast").columns, 4, "kolumna Soboru cesarskiego")
	var before: float = gs.get_player_religion().get_axis("A")
	button.pressed.emit()
	assert_eq(gs.get_player_religion().get_axis("A"), before - DoctrineManager.COUNCIL_MAX_DELTA)
	assert_eq(gs.get_player_religion().prestige, 100)
	assert_true(button.disabled)
	gs.current_turn += 1
	doctrine.refresh()
	assert_eq(button.tooltip_text, "Następne użycie za %s." % UIConstants.turns_text(
		OwnActionManager.new().cooldown_left(gs, gs.get_player_religion())))
	assert_false((await _show(FaithTabScene, _state(WEST))).get_node("%DoctrineActions").get_node("%ImperialCouncilButton").visible)
