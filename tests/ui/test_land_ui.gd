extends GutTest

# Wierni i świątynie w interfejsie (spec 23, etap 9d-1).

const GameStateScript := preload("res://scripts/engine/GameState.gd")
const HeaderScene := preload("res://scenes/ui/map/ProvinceDetailHeader.tscn")
const TopHeaderScene := preload("res://scenes/ui/Header.tscn")
const PanelScene := preload("res://scenes/ui/map/ProvinceDetailPanel.tscn")
const NodeScene := preload("res://scenes/ui/map/ProvinceNode.tscn")
const InputGuard := preload("res://tests/ui/input_guard.gd")

var _land := LandManager.new()

func _state(player_id: String = "western_christianity") -> Node:
	var gs: Node = GameStateScript.new()
	add_child_autofree(gs)
	gs.initialize(player_id, ReligionLoader.load_from_file("res://data/religions_historical.json"),
		ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json"))
	gs.get_player_religion().prestige = 500
	return gs

func _own(state: Node, index: int = 0) -> Province:
	return state.province_graph.provinces_with_owner(state.player_religion_id)[index]

func _war(state: Node, attacker_id: String, defender_id: String) -> War:
	var war := War.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	war.state = "BATTLING"
	state.active_wars.append(war)
	return war

func _population_text(state: Node, province: Province) -> String:
	var header: ProvinceDetailHeader = HeaderScene.instantiate()
	add_child_autofree(header)
	header.bind(state, province.id)
	return header.get_node("%PopulationLabel").text

func _panel(state: Node, province: Province) -> ProvinceDetailPanel:
	var panel: ProvinceDetailPanel = PanelScene.instantiate()
	add_child_autofree(panel)
	panel.bind_state(state)
	panel.set_province(province.id)
	InputGuard.expire(panel.get_node("%Temple"))
	return panel

func _section(panel: ProvinceDetailPanel) -> TempleSection:
	return panel.get_node("%Temple")

func test_population_shows_the_cap_and_the_growth() -> void:
	var state := _state()
	var p := _own(state)
	assert_eq(_population_text(state, p), "Wierni: %d z %d, +%d na turę" % [
		p.population, _land.population_cap(p), _land.growth_per_turn(state, p)])

func test_population_says_why_nothing_grows() -> void:
	var state := _state()
	var p: Province = state.province_graph.get_province("mekka")	# cudza prowincja: to samo
	var war := _war(state, p.owner, "islam")
	var head := "Wierni: %d z %d, nie przybywa: " % [p.population, _land.population_cap(p)]
	assert_eq(_population_text(state, p), head + "wojna")
	state.active_wars.clear()
	war = _war(state, "islam", "zoroastrianism")
	war.ally_supporters.append(p.owner)
	assert_eq(_population_text(state, p), head + "pomoc w wojnie")
	state.active_wars.clear()
	p.population = _land.population_cap(p)
	assert_eq(_population_text(state, p), "Wierni: %d z %d, nie przybywa: pełno" % [p.population, p.population])

func test_temple_names_follow_the_religion() -> void:
	for row: Array in [["western_christianity", "kościół"], ["eastern_christianity", "kościół"],
			["coptic_christianity", "kościół"], ["islam", "meczet"], ["zoroastrianism", "świątynia ognia"],
			["slavic_paganism", "święty gaj"], ["arabian_paganism", "sanktuarium"], ["judaism", "świątynia"],
			["islam_zealots_schizma", "świątynia"]]:
		assert_eq(UIConstants.temple_names(row[0])["name"], row[1], row[0])

func test_own_province_offers_the_temple_with_cost_and_effect() -> void:
	var state := _state("zoroastrianism")
	var section := _section(_panel(state, _own(state)))
	var button: Button = section.get_node("%BuildButton")
	assert_true(section.visible and button.visible)
	assert_false(button.disabled)
	assert_eq(button.text, "🏛 Zbuduj świątynię ognia (%d⚑)" % LandManager.TEMPLE_COST)
	assert_eq(section.get_node("%InfoLabel").text,
		"Budowa zajmie %s. Potem wzrost wiernych %d%% na turę zamiast %d%%, limit %d%% zamiast %d%% i +%d prestiżu na turę. Przepada, gdy prowincja zmieni właściciela." % [
			UIConstants.turns_text(LandManager.TEMPLE_BUILD_TURNS), roundi(LandManager.TEMPLE_GROWTH_RATE * 100.0),
			roundi(LandManager.GROWTH_RATE * 100.0), roundi(LandManager.TEMPLE_CAP_FACTOR * 100.0),
			roundi(LandManager.CAP_FACTOR * 100.0), LandManager.TEMPLE_PRESTIGE_PER_TURN])
	assert_false(section.get_node("%ReasonLabel").visible)

func test_building_once_and_then_waiting() -> void:
	var state := _state()
	var p := _own(state)
	var panel := _panel(state, p)
	var section := _section(panel)
	var button: Button = section.get_node("%BuildButton")
	watch_signals(panel)
	button.emit_signal("pressed")
	button.emit_signal("pressed")
	assert_eq(state.get_player_religion().prestige, 500 - LandManager.TEMPLE_COST)
	assert_signal_emit_count(panel, "temple_ordered", 1)
	assert_true(button.visible and button.disabled, "przycisk zostaje na miejscu")
	assert_eq(button.text, "🏛 Zbuduj kościół (%d⚑)" % LandManager.TEMPLE_COST)
	assert_eq(section.get_node("%ReasonLabel").text,
		"Budowa potrwa jeszcze %s." % UIConstants.turns_text(LandManager.TEMPLE_BUILD_TURNS))
	panel.set_province(_own(state, 1).id)
	assert_eq(section.get_node("%ReasonLabel").text,
		"Trwa już budowa w prowincji %s, a jednocześnie może być tylko jedna." % p.display_name)

# Drugi klik dwukliku nie trafia w akcje, które zjechały pod nowy powód.
func test_building_guards_the_buttons_below() -> void:
	var state := _state("zoroastrianism")
	state.get_player_religion().action_id = OwnActionManager.SACRED_FIRE
	var panel := _panel(state, _own(state))
	_section(panel).get_node("%BuildButton").emit_signal("pressed")
	assert_true(panel.get_node("%Actions")._is_guarded())

func test_temple_block_reasons() -> void:
	var state := _state()
	state.get_player_religion().prestige = LandManager.TEMPLE_COST - 1
	var panel := _panel(state, _own(state))
	var section := _section(panel)
	assert_true(section.get_node("%BuildButton").disabled)
	assert_eq(section.get_node("%ReasonLabel").text, "Za mało prestiżu: kościół kosztuje %d." % LandManager.TEMPLE_COST)
	state.get_player_religion().defeated_at_turn = 1
	panel.refresh()
	assert_eq(section.get_node("%ReasonLabel").text, ProvinceActions.DEFEATED_TEXT)

func test_standing_temple_is_described_also_abroad() -> void:
	var state := _state()
	var p: Province = state.province_graph.get_province("mekka")
	var panel := _panel(state, p)
	assert_false(_section(panel).visible, "cudza prowincja bez świątyni")
	p.temple = true
	panel.refresh()
	var section := _section(panel)
	assert_true(section.visible)
	assert_false(section.get_node("%BuildButton").visible)
	assert_eq(section.get_node("%InfoLabel").text,
		"Sanktuarium: wzrost wiernych %d%% na turę, limit %d%%, +%d prestiżu na turę." % [
			roundi(LandManager.TEMPLE_GROWTH_RATE * 100.0), roundi(LandManager.TEMPLE_CAP_FACTOR * 100.0),
			LandManager.TEMPLE_PRESTIGE_PER_TURN])

# W najmniejszym oknie przycisk budowy widać bez przewijania, a panel nie jest szerszy niż bez niego.
func test_province_panel_fits_the_smallest_window() -> void:
	for player_id: String in ["zoroastrianism", "slavic_paganism"]:
		var state := _state(player_id)
		var shell: MainShell = load("res://scenes/ui/MainShell.tscn").instantiate()
		add_child_autofree(shell)
		shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
		shell.size = Vector2(1280, 720)
		shell.bind_state(state)
		var map_tab: MapTab = shell.get_node("%MapTab")
		map_tab.open_province(_own(state).id)
		for i in 3:
			await get_tree().process_frame
		var panel: ProvinceDetailPanel = map_tab.get_node("%DetailPanel")
		var button: Button = panel.get_node("%Temple").get_node("%BuildButton")
		assert_lte(button.get_global_rect().end.y, panel.get_node("%Scroll").get_global_rect().end.y, player_id)
		assert_lte(panel.get_combined_minimum_size().x, 345.0, player_id)
		assert_eq(button.focus_mode, Control.FOCUS_ALL)

func _shell(state: Node) -> MainShell:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.disable_3d = true
	add_child_autofree(viewport)
	var shell: MainShell = load("res://scenes/ui/MainShell.tscn").instantiate()
	shell.state = state
	viewport.add_child(shell)
	shell.bind_state(state)
	for i in 3:
		await get_tree().process_frame
	return shell

func test_ordering_a_temple_updates_the_top_bar_at_once() -> void:
	for by_key: bool in [false, true]:
		var state := _state()
		var shell := await _shell(state)
		var map_tab: MapTab = shell.get_node("%MapTab")
		map_tab.open_province(_own(state).id)
		var section: TempleSection = map_tab.get_node("%DetailPanel").get_node("%Temple")
		InputGuard.expire(section)
		var button: Button = section.get_node("%BuildButton")
		var prestige: Label = shell.get_node("%Header").get_node("%PrestigeLabel")
		assert_eq(prestige.text, "⚑ 500")
		if by_key:
			button.grab_focus()
			for pressed: bool in [true, false]:
				var event := InputEventKey.new()
				event.keycode = KEY_ENTER
				event.physical_keycode = KEY_ENTER
				event.pressed = pressed
				button.get_viewport().push_input(event)
			await get_tree().process_frame
		else:
			button.emit_signal("pressed")
		assert_eq(prestige.text, "⚑ %d" % (500 - LandManager.TEMPLE_COST), "klawiatura %s" % by_key)

func test_exact_percentages() -> void:
	for row: Array in [[0.75, "0,75%"], [1.5, "1,5%"], [3.0, "3%"], [200.0, "200%"], [10.0, "10%"]]:
		assert_eq(UIConstants.exact_percent(row[0]), row[1])

func test_temple_texts_give_the_percentages() -> void:
	var state := _state()
	var panel := _panel(state, _own(state))
	assert_string_contains(_section(panel).get_node("%InfoLabel").text,
		"wzrost wiernych 2% na turę zamiast 1%, limit 200% zamiast 150%")

func test_a_defeated_religion_gets_no_temple_prestige() -> void:
	var state := _state()
	var p: Province = state.province_graph.get_province("mekka")
	p.temple = true
	state.get_religion(p.owner).defeated_at_turn = 1
	assert_eq(_section(_panel(state, p)).get_node("%InfoLabel").text,
		"Sanktuarium: wzrost wiernych 2% na turę, limit 200%.")

func test_the_province_and_the_bar_forecast_the_exodus() -> void:
	var state := _state()
	state.get_player_religion().factions[0].tension = SchismManager.PHASE2_THRESHOLD + 5.0
	var p := _own(state)
	p.population = _land.population_cap(p) + 100
	var war := _war(state, state.player_religion_id, "islam")
	assert_eq(_population_text(state, p), "Wierni: %d z %d, -%d na turę: odpływ wiernych" % [
		p.population, _land.population_cap(p), TurnManager.BELIEVER_EXODUS_PER_TURN])
	war.state = "ENDED"
	var header: Header = TopHeaderScene.instantiate()
	add_child_autofree(header)
	var total := 0
	for province: Province in state.province_graph.provinces_with_owner(state.player_religion_id):
		province.population = _land.population_cap(province) + 100
		total += province.population
	header.bind_state(state)
	var count: int = state.province_graph.provinces_with_owner(state.player_religion_id).size()
	var label: Label = header.get_node("%FaithfulLabel")
	assert_eq(label.text, "🙏 %d (-%d)" % [total, count * TurnManager.BELIEVER_EXODUS_PER_TURN])
	assert_string_contains(label.tooltip_text, "Ubywa: odpływ wiernych.")

func test_top_bar_sums_the_faithful() -> void:
	var state := _state()
	var total := 0
	var growth := 0
	for p: Province in state.province_graph.provinces_with_owner(state.player_religion_id):
		total += p.population
		growth += _land.growth_per_turn(state, p)
	var header: Header = TopHeaderScene.instantiate()
	add_child_autofree(header)
	header.bind_state(state)
	assert_gt(growth, 0)
	assert_eq(header.get_node("%FaithfulLabel").text, "🙏 %d (+%d)" % [total, growth])

func test_map_marks_the_temple_clear_of_the_name_and_the_star() -> void:
	var node: ProvinceNode = NodeScene.instantiate()
	add_child_autofree(node)
	var p := Province.new()
	p.id = "mekka"
	p.display_name = "Mekka"
	p.owner = "arabian_paganism"
	p.is_holy_site = true
	node.set_province(p)
	assert_false(node.temple_mark_rect().has_area())
	p.temple = true
	var mark := node.temple_mark_rect()
	assert_true(mark.has_area())
	assert_lt(mark.end.y, node.get_node("%NameLabel").position.y)
	assert_false(mark.intersects(Rect2(ProvinceNode.ICON_CENTER + ProvinceNode.STAR_AT - Vector2.ONE * 6.5, Vector2.ONE * 13.0)))

func test_relation_panel_explains_trust_for_a_common_war() -> void:
	var panel: ActionPanel = load("res://scenes/ui/world/ActionPanel.tscn").instantiate()
	add_child_autofree(panel)
	assert_eq(panel.get_node("%ComradeLabel").text, "Wspólny wróg w wojnie: zaufanie +%s na turę, do %d." % [
		UIConstants.format_number(LandManager.COMRADE_TRUST_PER_TURN), int(DiplomacyManager.ALLIANCE_TRUST_THRESHOLD)])
