extends GutTest

# Kataklizmy i modlitwa w interfejsie (spec 23, etap 9d-2).

const GameStateScript := preload("res://scripts/engine/GameState.gd")
const HeaderScene := preload("res://scenes/ui/map/ProvinceDetailHeader.tscn")
const TopHeaderScene := preload("res://scenes/ui/Header.tscn")
const PanelScene := preload("res://scenes/ui/map/ProvinceDetailPanel.tscn")
const NodeScene := preload("res://scenes/ui/map/ProvinceNode.tscn")
const CardScene := preload("res://scenes/ui/faith/PrayerCard.tscn")
const InputGuard := preload("res://tests/ui/input_guard.gd")
const ISLAM := "islam"
const WEST := "western_christianity"
const SLAVS := "slavic_paganism"
const ARABS := "arabian_paganism"
const ZORO := "zoroastrianism"
const QUAKE := DisasterManager.EARTHQUAKE
const FAMINE := DisasterManager.FAMINE
const PLAGUE := DisasterManager.PLAGUE
const COST := PrayerManager.COST

var _dm := DisasterManager.new()
var _pm := PrayerManager.new()
var _land := LandManager.new()

# Kataklizm bez losowania świątyni.
class CalmAI extends AIManager:
	func should_destroy_temple() -> bool:
		return false

func _state(player_id: String = WEST) -> Node:
	var gs: Node = GameStateScript.new()
	add_child_autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	gs.current_turn = DisasterManager.QUIET_TURNS + 1
	for province: Province in graph.all_provinces():
		province.population = 1000
		province.base_population = 1000
	gs.get_player_religion().prestige = 500
	return gs

func _own(state: Node, index: int = 0) -> Province:
	return state.province_graph.provinces_with_owner(state.player_religion_id)[index]

# Kataklizm po pełnym wybuchu: gracz widzi go w następnej turze.
func _strike(state: Node, province: Province, kind: String) -> void:
	assert_true(_dm.start(state, province, kind, CalmAI.new()))
	state.advance_turn()

# Ziarno, przy którym pierwszy rzut wypada poniżej (wysłuchana) albo powyżej każdej szansy.
func _rng(heard: bool) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	for candidate in 1000:
		rng.seed = candidate
		var roll := rng.randf()
		if (roll < 0.05) if heard else (roll > 0.95):
			rng.seed = candidate
			return rng
	fail_test("brak ziarna")
	return rng

func _pct(value: float) -> String:
	return UIConstants.exact_percent(value * 100.0)

func _panel(state: Node, province: Province) -> ProvinceDetailPanel:
	var panel: ProvinceDetailPanel = PanelScene.instantiate()
	add_child_autofree(panel)
	panel.bind_state(state)
	panel.set_province(province.id)
	InputGuard.expire(panel.get_node("%Disaster"))
	return panel

func _text(node: Node, label: String) -> String:
	return node.get_node(label).text

func _card(state: Node) -> PrayerCard:
	var card: PrayerCard = CardScene.instantiate()
	add_child_autofree(card)
	card.bind_state(state)
	return card

# ---------- panel prowincji ----------

func test_no_disaster_no_section() -> void:
	var state := _state()
	assert_false(_panel(state, _own(state)).get_node("%Disaster").visible)

func test_own_province_with_famine_offers_the_prayer() -> void:
	var state := _state()
	var p := _own(state)
	_strike(state, p, FAMINE)
	var section: DisasterSection = _panel(state, p).get_node("%Disaster")
	assert_true(section.visible)
	assert_eq(_text(section, "%InfoLabel"), "Kataklizm: głód. Potrwa jeszcze %s, w najbliższej ubędzie wiernych: %d. Wierni nie przybywają." % [
		UIConstants.turns_text(_dm.turns_left(state, p)), _dm.turn_loss(p, p.population)])
	var button: Button = section.get_node("%PrayButton")
	assert_true(button.visible and not button.disabled)
	assert_eq(button.text, "Módl się do Boga (%d⚑, szansa %s)" % [COST, _pct(PrayerManager.CHANCE_MONOTHEIST)])
	assert_eq(_text(section, "%EffectLabel"),
		"Wysłuchana modlitwa kończy kataklizm, przywraca %s strat (wiernych: %d) i daje +%d prestiżu." % [
			_pct(PrayerManager.RESTORE_LASTING_MONOTHEIST),
			roundi(p.disaster_losses * PrayerManager.RESTORE_LASTING_MONOTHEIST), PrayerManager.GLORY_MONOTHEIST])
	assert_false(section.get_node("%ReasonLabel").visible)
	assert_false(section.get_node("%ResultLabel").visible)

func test_earthquake_gives_the_time_to_pray_and_the_chance_with_parts() -> void:
	var state := _state(SLAVS)
	var p := _own(state)
	p.temple = true
	state.get_player_religion().unheard_prayers = 1
	_strike(state, p, QUAKE)
	var section: DisasterSection = _panel(state, p).get_node("%Disaster")
	assert_eq(_text(section, "%InfoLabel"), "Kataklizm: trzęsienie ziemi. Straty wiernych: %d. Modlić się można jeszcze przez %s." % [
		p.disaster_losses, UIConstants.turns_text(_dm.turns_left(state, p))])
	var total := PrayerManager.CHANCE_POLYTHEIST + PrayerManager.RESCUE_TEMPLE_BONUS + PrayerManager.UNHEARD_BONUS
	assert_eq(_text(section, "%PrayButton"), "Módl się do Welesa (%d⚑, szansa %s)" % [COST, _pct(total)])
	assert_eq(_text(section, "%ChanceLabel"), "Szansa: podstawa %s, świątynia +%s, niewysłuchane modlitwy +%s." % [
		_pct(PrayerManager.CHANCE_POLYTHEIST), _pct(PrayerManager.RESCUE_TEMPLE_BONUS), _pct(PrayerManager.UNHEARD_BONUS)])
	assert_eq(_text(section, "%EffectLabel"),
		"Wysłuchana modlitwa kończy kataklizm, przywraca %s strat (wiernych: %d) i daje +%d prestiżu." % [
			_pct(PrayerManager.RESTORE_QUAKE_POLYTHEIST),
			roundi(p.disaster_losses * PrayerManager.RESTORE_QUAKE_POLYTHEIST), PrayerManager.GLORY_POLYTHEIST])

func test_polytheist_plague_restores_nobody() -> void:
	var state := _state(ARABS)
	var p := _own(state)
	_strike(state, p, PLAGUE)
	var section: DisasterSection = _panel(state, p).get_node("%Disaster")
	assert_eq(_text(section, "%PrayButton"), "Módl się do Manat (%d⚑, szansa %s)" % [COST, _pct(PrayerManager.CHANCE_POLYTHEIST)])
	assert_eq(_text(section, "%EffectLabel"), "Wysłuchana modlitwa kończy kataklizm i daje +%d prestiżu." % PrayerManager.GLORY_POLYTHEIST)
	assert_false(section.get_node("%ChanceLabel").visible, "sama podstawa stoi już na przycisku")

func test_god_names() -> void:
	for row: Array in [[WEST, "Boga"], [ISLAM, "Allaha"], [ZORO, "Ahura Mazdy"], [SLAVS, "Welesa"], [ARABS, "Manat"],
			[SLAVS + "_wolchwi_schizma", "Welesa"], [ISLAM + "_sufis_schizma", "Allaha"]]:
		var religion := Religion.new()
		religion.id = row[0]
		religion.religious_family = "pagan" if (row[0] as String).begins_with("slavic") or row[0] == ARABS else "abrahamic"
		assert_eq(PrayerTexts.rescue_god(religion), row[1], row[0])
	var pagans := Religion.new()
	pagans.id = SLAVS + "_wolchwi_schizma"
	pagans.religious_family = "pagan"
	assert_eq(PrayerTexts.grace_god(pagans, PrayerManager.STRENGTH), "Peruna")
	assert_eq(PrayerTexts.grace_god(pagans, PrayerManager.HARVEST), "Mokoszy")
	pagans.id = ARABS
	assert_eq(PrayerTexts.grace_god(pagans, PrayerManager.STRENGTH), "Hubala")
	assert_eq(PrayerTexts.grace_god(pagans, PrayerManager.HARVEST), "Al-Lat")

func test_heard_prayer_shows_the_result_and_keeps_it() -> void:
	var state := _state()
	var p := _own(state)
	_strike(state, p, FAMINE)
	var restored := roundi(p.disaster_losses * PrayerManager.RESTORE_LASTING_MONOTHEIST)
	var panel := _panel(state, p)
	var section: DisasterSection = panel.get_node("%Disaster")
	section.rng = _rng(true)
	watch_signals(panel)
	section.get_node("%PrayButton").emit_signal("pressed")
	assert_signal_emit_count(panel, "prayed", 1)
	assert_eq(p.disaster, "")
	assert_true(section.visible, "wynik widać, choć kataklizm ustał")
	assert_false(section.get_node("%PrayButton").visible)
	assert_false(section.get_node("%InfoLabel").visible)
	var expected := "Modlitwa wysłuchana: kataklizm ustał. Wróciło wiernych: %d. Prestiż +%d." % [restored, PrayerManager.GLORY_MONOTHEIST]
	assert_eq(_text(section, "%ResultLabel"), expected)
	panel.refresh()
	assert_eq(_text(section, "%ResultLabel"), expected)
	panel.set_province(_own(state, 1).id)
	assert_false(section.visible, "inna prowincja nie pokazuje cudzego wyniku")

func test_unheard_prayer_tells_the_next_chance_and_costs_once() -> void:
	var state := _state()
	var p := _own(state)
	_strike(state, p, FAMINE)
	var panel := _panel(state, p)
	var section: DisasterSection = panel.get_node("%Disaster")
	section.rng = _rng(false)
	var button: Button = section.get_node("%PrayButton")
	var temple: TempleSection = panel.get_node("%Temple")
	var actions: ProvinceActions = panel.get_node("%Actions")
	InputGuard.expire(temple)
	InputGuard.expire(actions)
	var at_signal: Array[bool] = []
	# Blokada stoi przed sygnałem, a po odświeżeniu jest ustawiana jeszcze raz.
	panel.prayed.connect(func(_id: String) -> void:
		at_signal.append(actions._is_guarded() and temple._guard_until_msec > 0)
		InputGuard.expire(temple)
		InputGuard.expire(actions))
	button.emit_signal("pressed")
	button.emit_signal("pressed")
	assert_eq(at_signal, [true] as Array[bool])
	assert_eq(state.get_player_religion().prestige, 500 - COST)
	assert_true(button.visible and button.disabled)
	assert_eq(_text(section, "%ResultLabel"), "Modlitwa niewysłuchana. Szansa następnej wzrosła do %s." % _pct(
		PrayerManager.CHANCE_MONOTHEIST + PrayerManager.UNHEARD_BONUS))
	assert_eq(_text(section, "%ReasonLabel"), PrayerManager.BLOCK_TEXTS["prayed"])
	assert_gt(temple._guard_until_msec, 0, "pod kursor zjeżdża świątynia")
	assert_true(actions._is_guarded())
	state.advance_turn()
	panel.refresh()
	assert_false(section.get_node("%ResultLabel").visible, "w następnej turze wynik znika")

# Drugi klik dwukliku, który otworzył panel, nie kosztuje.
func test_opening_the_panel_guards_the_prayer() -> void:
	var state := _state()
	var p := _own(state)
	_strike(state, p, FAMINE)
	var panel: ProvinceDetailPanel = PanelScene.instantiate()
	add_child_autofree(panel)
	panel.bind_state(state)
	panel.set_province(p.id)
	panel.get_node("%Disaster").get_node("%PrayButton").emit_signal("pressed")
	assert_eq(state.get_player_religion().prestige, 500)

func test_block_reasons_under_the_button() -> void:
	var state := _state()
	var p := _own(state)
	_strike(state, p, FAMINE)
	state.get_player_religion().prestige = COST - 1
	var panel := _panel(state, p)
	var section: DisasterSection = panel.get_node("%Disaster")
	assert_true(section.get_node("%PrayButton").disabled)
	assert_eq(_text(section, "%ReasonLabel"), PrayerManager.BLOCK_TEXTS["prestige"] % COST)
	state.get_player_religion().defeated_at_turn = 1
	panel.refresh()
	assert_eq(_text(section, "%ReasonLabel"), ProvinceActions.DEFEATED_TEXT)

func test_abroad_the_description_and_no_prayer() -> void:
	var state := _state()
	var p: Province = state.province_graph.get_province("mekka")
	_strike(state, p, PLAGUE)
	var section: DisasterSection = _panel(state, p).get_node("%Disaster")
	assert_true(section.visible)
	assert_eq(_text(section, "%InfoLabel"), "Kataklizm: zaraza. Potrwa jeszcze %s. Wierni nie przybywają." % UIConstants.turns_text(_dm.turns_left(state, p)))
	for node: String in ["%PrayButton", "%ChanceLabel", "%ReasonLabel", "%ResultLabel"]:
		assert_false(section.get_node(node).visible, node)

# ---------- wierni ----------

func _population_text(state: Node, province: Province) -> String:
	var header: ProvinceDetailHeader = HeaderScene.instantiate()
	add_child_autofree(header)
	header.bind(state, province.id)
	return header.get_node("%PopulationLabel").text

func test_the_loss_has_its_own_cause() -> void:
	var state := _state()
	var p := _own(state)
	_strike(state, p, FAMINE)
	var head := "Wierni: %d z %d, " % [p.population, _land.population_cap(p)]
	assert_eq(_population_text(state, p), head + "%+d na turę: kataklizm" % _land.forecast_change(state, p))
	state.get_player_religion().factions[0].tension = SchismManager.PHASE2_THRESHOLD + 5.0
	assert_eq(_population_text(state, p), head + "%+d na turę: odpływ wiernych i kataklizm" % _land.forecast_change(state, p))
	var header: Header = TopHeaderScene.instantiate()
	add_child_autofree(header)
	header.bind_state(state)
	assert_string_contains(header.get_node("%FaithfulLabel").tooltip_text, "Ubywa: odpływ wiernych i kataklizm.")

# ---------- mapa ----------

func test_map_marks_each_disaster_clear_of_name_temple_and_star() -> void:
	var node: ProvinceNode = NodeScene.instantiate()
	add_child_autofree(node)
	var p := Province.new()
	p.id = "mekka"
	p.display_name = "Mekka"
	p.owner = ARABS
	p.is_holy_site = true
	p.temple = true
	node.set_province(p)
	assert_false(node.disaster_mark_rect().has_area())
	for kind: String in DisasterManager.KINDS:
		p.disaster = kind
		node.set_province(p)
		var mark := node.disaster_mark_rect()
		assert_gte(mark.size.x, 12.0 * 1.7, kind)
		assert_true(Rect2(Vector2.ZERO, UIConstants.MAP_NODE_SIZE).encloses(mark), kind)
		assert_gte(mark.position.x, ProvinceNode.ICON_CENTER.x + 17.0, "obok krążka miejscowości: " + kind)
		assert_lte(mark.end.y, node.get_node("%NameLabel").position.y, kind)
		assert_false(mark.intersects(node.temple_mark_rect()), kind)
		assert_false(mark.intersects(Rect2(ProvinceNode.ICON_CENTER + ProvinceNode.STAR_AT - Vector2.ONE * 6.5, Vector2.ONE * 13.0)), kind)
		assert_true(ProvinceNode.DISASTER_COLORS.has(kind), kind)

# ---------- karta w zakładce Wiara ----------

func test_polytheist_card_has_a_button_for_each_god() -> void:
	var state := _state(SLAVS)
	var card := _card(state)
	assert_eq(_text(card, "%FirstButton"), "Módl się do Peruna (%d⚑)" % COST)
	assert_eq(_text(card, "%FirstLabel"), "Siła w bitwie: przez %s armia silniejsza o %s. Przyda się tylko w wojnie." % [
		UIConstants.turns_text(PrayerManager.STRENGTH_TURNS), _pct(PrayerManager.STRENGTH_BONUS_POLYTHEIST)])
	assert_eq(_text(card, "%SecondButton"), "Módl się do Mokoszy (%d⚑)" % COST)
	assert_eq(_text(card, "%SecondLabel"), "Urodzaj: przez %s podwójny przyrost wiernych." % UIConstants.turns_text(
		PrayerManager.HARVEST_TURNS_POLYTHEIST))
	assert_eq(_text(card, "%ChanceLabel"), "Szansa: %s." % _pct(PrayerManager.CHANCE_POLYTHEIST))
	assert_string_contains(_text(card, "%IntroLabel"), "Welesa")

func test_monotheist_card_says_what_the_miracle_gives_now() -> void:
	var state := _state(ISLAM)
	_own(state).temple = true
	var card := _card(state)
	assert_false(card.get_node("%SecondButton").visible or card.get_node("%SecondLabel").visible)
	assert_eq(_text(card, "%FirstButton"), "Módl się do Allaha (%d⚑)" % COST)
	assert_eq(_text(card, "%FirstLabel"), "Teraz, w pokoju, cud da urodzaj: przez %s podwójny przyrost wiernych." % UIConstants.turns_text(
		PrayerManager.HARVEST_TURNS_MONOTHEIST))
	assert_eq(_text(card, "%ChanceLabel"), "Szansa %s: podstawa %s, świątynie +%s." % [
		_pct(PrayerManager.CHANCE_MONOTHEIST + PrayerManager.GRACE_TEMPLE_BONUS),
		_pct(PrayerManager.CHANCE_MONOTHEIST), _pct(PrayerManager.GRACE_TEMPLE_BONUS)])
	var war := War.new()
	war.attacker_id = ISLAM
	war.defender_id = WEST
	war.state = "BATTLING"
	state.active_wars.append(war)
	card.refresh()
	assert_eq(_text(card, "%FirstLabel"), "Teraz, w wojnie, cud da siłę w bitwie: przez %s armia silniejsza o %s." % [
		UIConstants.turns_text(PrayerManager.STRENGTH_TURNS), _pct(PrayerManager.STRENGTH_BONUS_MONOTHEIST)])

func test_granted_grace_shows_at_once_with_the_turns_left() -> void:
	var state := _state(SLAVS)
	var card := _card(state)
	card.rng = _rng(true)
	watch_signals(card)
	card.get_node("%SecondButton").emit_signal("pressed")
	assert_signal_emit_count(card, "prayed", 1)
	assert_eq(_text(card, "%ResultLabel"), "Modlitwa wysłuchana: urodzaj przez %s. Prestiż +%d." % [
		UIConstants.turns_text(PrayerManager.HARVEST_TURNS_POLYTHEIST), PrayerManager.GLORY_POLYTHEIST])
	assert_eq(_text(card, "%StatusLabel"), "Trwa łaska: urodzaj, jeszcze przez %s." % UIConstants.turns_text(
		PrayerManager.HARVEST_TURNS_POLYTHEIST))
	assert_true(card.get_node("%FirstButton").disabled and card.get_node("%SecondButton").disabled)
	assert_eq(_text(card, "%ReasonLabel"), PrayerManager.BLOCK_TEXTS["prayed"])
	state.advance_turn()
	card.refresh()
	assert_false(card.get_node("%ResultLabel").visible)
	assert_eq(_text(card, "%ReasonLabel"), PrayerManager.BLOCK_TEXTS["grace"] % _pm.grace_turns_left(state, state.get_player_religion()))

func test_card_double_click_costs_once() -> void:
	var state := _state(SLAVS)
	var card := _card(state)
	card.rng = _rng(false)
	var button: Button = card.get_node("%FirstButton")
	button.emit_signal("pressed")
	button.emit_signal("pressed")
	assert_eq(state.get_player_religion().prestige, 500 - COST)
	assert_eq(_text(card, "%ResultLabel"), "Modlitwa niewysłuchana. Szansa następnej wzrosła do %s." % _pct(
		PrayerManager.CHANCE_POLYTHEIST + PrayerManager.UNHEARD_BONUS))

# ---------- układ 1280x720 ----------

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

# Świątynia, kataklizm i ostrzeżenie o presji naraz.
func test_province_panel_fits_the_smallest_window() -> void:
	for player_id: String in [ZORO, SLAVS, ISLAM, ARABS, WEST]:
		var state := _state(player_id)
		var p := _own(state)
		p.pressure[ISLAM if player_id != ISLAM else WEST] = 100.0
		state.get_player_religion().unheard_prayers = 1
		_strike(state, p, QUAKE)
		var shell := await _shell(state)
		var map_tab: MapTab = shell.get_node("%MapTab")
		map_tab.open_province(p.id)
		for i in 4:
			await get_tree().process_frame
		var panel: ProvinceDetailPanel = map_tab.get_node("%DetailPanel")
		var button: Button = panel.get_node("%Disaster").get_node("%PrayButton")
		assert_lte(button.get_global_rect().end.y, panel.get_node("%Scroll").get_global_rect().end.y, player_id)
		assert_lte(panel.get_combined_minimum_size().x, 345.0, player_id)
		assert_eq(button.focus_mode, Control.FOCUS_ALL)

func test_praying_by_keyboard_updates_the_top_bar_and_keeps_focus() -> void:
	var state := _state()
	var p := _own(state)
	_strike(state, p, FAMINE)
	var shell := await _shell(state)
	var map_tab: MapTab = shell.get_node("%MapTab")
	map_tab.open_province(p.id)
	var section: DisasterSection = map_tab.get_node("%DetailPanel").get_node("%Disaster")
	InputGuard.expire(section)
	section.rng = _rng(true)
	var button: Button = section.get_node("%PrayButton")
	button.grab_focus()
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ENTER
		event.physical_keycode = KEY_ENTER
		event.pressed = pressed
		button.get_viewport().push_input(event)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(shell.get_node("%Header").get_node("%PrestigeLabel").text,
		"⚑ %d" % (500 - COST + PrayerManager.GLORY_MONOTHEIST))
	assert_eq(shell.get_viewport().gui_get_focus_owner(), map_tab.close_button())

func test_prayer_page_fits_the_smallest_window() -> void:
	for player_id: String in [ZORO, SLAVS, ARABS, ISLAM, WEST]:
		var state := _state(player_id)
		var shell := await _shell(state)
		shell.set_current_tab("faith")
		var tab: FaithTab = shell.get_node("%FaithTab")
		tab.show_page(FaithTab.Page.PRAYER)
		var card: PrayerCard = tab.get_node("%PrayerCard")
		card.rng = _rng(true)
		card.get_node("%FirstButton").emit_signal("pressed")
		for i in 4:
			await get_tree().process_frame
		var scroll: ScrollContainer = tab.get_node("%Scroll")
		assert_true(card.is_visible_in_tree())
		assert_lte(card.get_global_rect().end.y, scroll.get_global_rect().end.y + 0.5, player_id)
		assert_lte(card.get_global_rect().end.x, 1280.0, player_id)
		assert_eq(card.get_node("%FirstButton").focus_mode, Control.FOCUS_ALL)
		assert_eq(shell.get_node("%Header").get_node("%PrestigeLabel").text,
			"⚑ %d" % state.get_player_religion().prestige)

# ---------- podsumowanie tury ----------

func _lines(state: Node) -> Array:
	var summary := TurnSummary.build(state)
	return [] if summary.is_empty() else Array(summary["own"])

func test_summary_of_own_disasters() -> void:
	var state := _state()
	var a := _own(state)
	var b := _own(state, 1)
	state.record_event("disaster_started", WEST, "", a.id, 100, QUAKE)
	state.record_event("temple_lost", WEST, "", a.id, 0, QUAKE)
	state.record_event("plague_spread", WEST, ISLAM, b.id, 40, "egipt")
	state.record_event("disaster_losses", WEST, "", a.id, 20, FAMINE)
	state.record_event("disaster_losses", WEST, "", b.id, 40, PLAGUE)
	state.record_event("disaster_ended", WEST, "", a.id, 0, FAMINE)
	state.record_event("disaster_ended", WEST, "", b.id, 0, PLAGUE)
	var egypt: String = state.province_graph.get_province("egipt").display_name
	assert_eq(_lines(state), [
		"Kataklizm w prowincji %s: trzęsienie ziemi. Zginęło wiernych: 100." % a.display_name,
		"Kościół zburzony przez trzęsienie ziemi: %s." % a.display_name,
		"Zaraza przeszła na Twoją ziemię: %s (z prowincji %s). Zginęło wiernych: 40." % [b.display_name, egypt],
		"Kataklizmy zabierają wiernych: 60 (%s: głód, %s: zaraza)." % [a.display_name, b.display_name],
		"Kataklizm minął: %s (głód), %s (zaraza)." % [a.display_name, b.display_name]])

func test_summary_tells_of_foreign_disasters_as_news() -> void:
	var state := _state()
	var near: Province = null
	var far: Province = null
	for province: Province in state.province_graph.all_provinces():
		if province.owner == WEST:
			continue
		var touches: bool = state.province_graph.get_neighbors(province.id).any(
			func(id: String) -> bool: return state.province_graph.get_province(id).owner == WEST)
		if touches and near == null:
			near = province
		elif not touches and far == null:
			far = province
	state.record_event("disaster_started", far.owner, "", far.id, 10, PLAGUE)
	state.record_event("disaster_started", near.owner, "", near.id, 10, FAMINE)
	state.record_event("disaster_losses", near.owner, "", near.id, 10, PLAGUE)
	state.record_event("disaster_ended", near.owner, "", near.id, 0, PLAGUE)
	var name_of := func(p: Province) -> String: return state.get_religion(p.owner).display_name
	var news := ["Kataklizmy: %s (zaraza, %s), %s (głód, %s)." % [
		far.display_name, name_of.call(far), near.display_name, name_of.call(near)]]
	assert_eq(TurnSummary.build(state), {"own": [], "world": news})
	state.record_event("plague_spread", near.owner, WEST, near.id, 10, _own(state).id)
	assert_eq(TurnSummary.build(state), {"own": ["Zaraza tuż obok Twoich ziem: %s." % near.display_name], "world": news})

func test_the_map_tooltip_names_the_disaster() -> void:
	var state := _state()
	var map: MapView = load("res://scenes/ui/map/MapView.tscn").instantiate()
	add_child_autofree(map)
	map.bind_state(state)
	assert_eq(map._area_name("rzym"), "Rzym")
	assert_true(_dm.start(state, state.province_graph.get_province("rzym"), FAMINE, AIManager.new()))
	assert_eq(map._area_name("rzym"), "Rzym: głód, jeszcze %s" % UIConstants.turns_text(
		_dm.turns_left(state, state.province_graph.get_province("rzym"))))

func test_temple_lost_without_earthquake_keeps_the_old_text() -> void:
	var state := _state()
	state.record_event("temple_lost", WEST, "", "egipt")
	assert_eq(_lines(state), ["Kościół utracony: %s." % state.province_graph.get_province("egipt").display_name])

func test_temple_ruined_by_a_quake_in_every_gender() -> void:
	for row: Array in [[SLAVS, "Święty gaj zburzony"], [ZORO, "Świątynia ognia zburzona"], [ARABS, "Sanktuarium zburzone"]]:
		var state := _state(row[0])
		state.record_event("temple_lost", row[0], "", "egipt", 0, QUAKE)
		assert_string_starts_with(_lines(state)[0], row[1])

# Modlitwa w turze gracza dotrwa do podsumowania po jej zakończeniu.
func test_the_players_prayers_survive_into_the_summary() -> void:
	var state := _state()
	var p := _own(state)
	_strike(state, p, FAMINE)
	var restored := roundi(p.disaster_losses * PrayerManager.RESTORE_LASTING_MONOTHEIST)
	assert_true(_pm.pray_rescue(state, state.get_player_religion(), p.id, _rng(true))["heard"])
	TurnManager.new()._clear_turn_events(state)
	assert_has(_lines(state), "Modlitwa wysłuchana: koniec kataklizmu w prowincji %s (głód). Wróciło wiernych: %d. Prestiż +%d." % [
		p.display_name, restored, PrayerManager.GLORY_MONOTHEIST])

func test_every_prayer_outcome_has_a_line() -> void:
	var state := _state(SLAVS)
	var p := _own(state)
	var glory := PrayerManager.GLORY_POLYTHEIST
	for row: Array in [
			["prayer_heard", p.id, FAMINE, "Modlitwa wysłuchana: koniec kataklizmu w prowincji %s (głód). Prestiż +%d." % [p.display_name, glory]],
			["prayer_unheard", p.id, FAMINE, "Modlitwa o ratunek niewysłuchana: %s (głód)." % p.display_name],
			["prayer_heard", "", PrayerManager.STRENGTH, "Modlitwa wysłuchana: siła w bitwie. Prestiż +%d." % glory],
			["prayer_unheard", "", PrayerManager.HARVEST, "Modlitwa o łaskę niewysłuchana (urodzaj)."]]:
		state.turn_events.clear()
		state.record_event(row[0], SLAVS, "", row[1], 0, row[2])
		assert_eq(_lines(state), [row[3]])

# ---------- poprawki po recenzji ----------

# Urodzaj w wojnie nic nie da, także gdy religia tylko pomaga; politeista może go mimo to wymodlić.
func test_polytheist_card_warns_about_a_useless_grace() -> void:
	for helping: bool in [false, true]:
		var state := _state(SLAVS)
		var war := War.new()
		war.attacker_id = ISLAM if helping else SLAVS
		war.defender_id = WEST
		war.state = "BATTLING"
		if helping:
			war.ally_supporters.append(SLAVS)
		state.active_wars.append(war)
		var card := _card(state)
		assert_eq(_text(card, "%SecondLabel"), "Urodzaj: przez %s podwójny przyrost wiernych. Teraz nic nie da: w czasie wojny wierni nie przybywają." % UIConstants.turns_text(
			PrayerManager.HARVEST_TURNS_POLYTHEIST), str(helping))
		assert_false(_text(card, "%FirstLabel").contains("Przyda się"), str(helping))
		assert_false(card.get_node("%SecondButton").disabled, "silnik tego nie blokuje")

func test_the_effect_counts_only_who_fits_under_the_cap() -> void:
	var state := _state()
	var p := _own(state)
	_strike(state, p, FAMINE)
	var section: DisasterSection = _panel(state, p).get_node("%Disaster")
	p.population = _land.population_cap(p) - 3
	section.refresh()
	assert_string_contains(_text(section, "%EffectLabel"), "(wiernych: 3)")
	p.population = _land.population_cap(p)
	section.refresh()
	assert_eq(_text(section, "%EffectLabel"), "Wysłuchana modlitwa kończy kataklizm i daje +%d prestiżu." % PrayerManager.GLORY_MONOTHEIST)

func test_zero_dead_is_not_mentioned() -> void:
	var state := _state()
	var p := _own(state)
	p.base_population = 2000	# poniżej połowy stanu ze startu nikt już nie zginie
	_strike(state, p, FAMINE)
	var section: DisasterSection = _panel(state, p).get_node("%Disaster")
	assert_eq(_text(section, "%InfoLabel"), "Kataklizm: głód. Potrwa jeszcze %s. Wierni nie przybywają." % UIConstants.turns_text(
		_dm.turns_left(state, p)))
	p.disaster = QUAKE
	section.refresh()
	assert_eq(_text(section, "%InfoLabel"), "Kataklizm: trzęsienie ziemi. Modlić się można jeszcze przez %s." % UIConstants.turns_text(
		_dm.turns_left(state, p)))
	state.turn_events.clear()
	state.record_event("disaster_started", WEST, "", p.id, 0, QUAKE)
	state.record_event("plague_spread", WEST, ISLAM, p.id, 0, "egipt")
	assert_eq(_lines(state), [
		"Kataklizm w prowincji %s: trzęsienie ziemi." % p.display_name,
		"Zaraza przeszła na Twoją ziemię: %s (z prowincji %s)." % [
			p.display_name, state.province_graph.get_province("egipt").display_name]])

func test_the_end_of_an_earthquake_has_no_line() -> void:
	var state := _state()
	state.record_event("disaster_ended", WEST, "", _own(state).id, 0, QUAKE)
	assert_eq(TurnSummary.build(state), {})

# --- Pomoc (etap 9f) ---

func _foreign(state: Node) -> Province:
	return state.province_graph.get_province("italia_polnocna")

func test_foreign_disaster_offers_aid_with_its_effect() -> void:
	var state := _state(SLAVS)
	var p := _foreign(state)
	var rel := DiplomacyManager.new().get_or_create_relation(state, SLAVS, WEST)
	rel.theological_trust = 20.0
	rel.military_tension = 30.0
	_strike(state, p, FAMINE)
	p.population = 350
	var section: DisasterSection = _panel(state, p).get_node("%Disaster")
	var button: Button = section.get_node("%AidButton")
	assert_true(button.visible)
	assert_false(button.disabled)
	assert_false(section.get_node("%PrayButton").visible)
	assert_eq(button.text, "Wyślij pomoc (50 wiernych)")
	assert_eq(_text(section, "%EffectLabel"), "Wyruszą z miejsca: %s, i zostaną tu na stałe. Twoja presja +12,5, zaufanie +8, napięcie −10."
		% AidManager.new().source(state, SLAVS, p.id).display_name)

func test_own_or_calm_province_offers_no_aid() -> void:
	var state := _state()
	var p := _own(state)
	_strike(state, p, FAMINE)
	assert_false(_panel(state, p).get_node("%Disaster").get_node("%AidButton").visible)
	assert_false(_panel(state, state.province_graph.get_province("mekka")).get_node("%Disaster").visible)

func test_sending_aid_moves_people_once_and_survives_a_double_click() -> void:
	var state := _state(SLAVS)
	var p := _foreign(state)
	_strike(state, p, FAMINE)
	var panel := _panel(state, p)
	watch_signals(panel)
	var section: DisasterSection = panel.get_node("%Disaster")
	var before := p.population
	var button: Button = section.get_node("%AidButton")
	InputGuard.expire(section)
	button.emit_signal("pressed")
	button.emit_signal("pressed")
	assert_eq(p.population, before + AidManager.PEOPLE)
	assert_signal_emit_count(panel, "aid_sent", 1)
	assert_true(button.disabled)
	assert_eq(_text(section, "%ReasonLabel"), "Twoja pomoc już tu dotarła. Wysyła się ją raz na kataklizm.")
	assert_false(section.get_node("%EffectLabel").visible)

func test_the_click_that_opened_the_panel_sends_nothing() -> void:
	var state := _state(SLAVS)
	var p := _foreign(state)
	_strike(state, p, FAMINE)
	var panel: ProvinceDetailPanel = PanelScene.instantiate()
	add_child_autofree(panel)
	panel.bind_state(state)
	panel.set_province(p.id)
	panel.get_node("%Disaster").get_node("%AidButton").emit_signal("pressed")
	assert_eq(p.aided_by, {})

func test_blocked_aid_says_why() -> void:
	var state := _state(SLAVS)
	var p := _foreign(state)
	_strike(state, p, FAMINE)
	var section: DisasterSection = _panel(state, p).get_node("%Disaster")
	var war := War.new()
	war.attacker_id = SLAVS
	war.defender_id = WEST
	state.active_wars.append(war)
	section.refresh()
	assert_true(section.get_node("%AidButton").disabled)
	assert_eq(_text(section, "%ReasonLabel"), "Nie pomożesz religii, z którą prowadzisz wojnę.")
	state.active_wars.clear()
	for province: Province in state.province_graph.provinces_with_owner(SLAVS):
		province.population = 500
	section.refresh()
	assert_string_contains(_text(section, "%ReasonLabel"), "połowa stanu z początku gry")

func test_world_window_names_aid_as_the_reason_of_trust() -> void:
	assert_eq(DiplomacyTexts.trust_reason("aid", SLAVS), "pomoc przy kataklizmie")
