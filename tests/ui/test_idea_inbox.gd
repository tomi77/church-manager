extends GutTest

const FaithTabScene := preload("res://scenes/ui/faith/FaithTab.tscn")
const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const InputGuard := preload("res://tests/ui/input_guard.gd")
const ISLAM := "islam"
const WEST := "western_christianity"

func _state() -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(WEST, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	add_child_autofree(gs)
	return gs

# Jak w grze: idea powstaje na koniec tury, a gracz widzi ją w następnej.
func _add_ideas(state: Node, count: int = 1, recipient_id: String = WEST, source_id: String = ISLAM) -> void:
	for i in count:
		state.pending_ideas.append(DoctrineManager.new().generate_idea(recipient_id, source_id, state))
	state.advance_turn()

func _tab(state: Node) -> FaithTab:
	var host := Control.new()
	host.size = Vector2(1240, 580)
	add_child_autofree(host)
	var t: FaithTab = FaithTabScene.instantiate()
	host.add_child(t)
	await get_tree().process_frame
	t.bind_state(state)
	await get_tree().process_frame
	return t

# Niskie okno, żeby zawartość dała się przewinąć.
func _short_tab(state: Node) -> FaithTab:
	var t := await _tab(state)
	(t.get_parent() as Control).size = Vector2(1240, 200)
	await get_tree().process_frame
	await get_tree().process_frame
	return t

func _shell(state: Node) -> MainShell:
	var shell: MainShell = MainShellScene.instantiate()
	add_child_autofree(shell)
	shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
	shell.size = Vector2(1280, 720)
	shell.bind_state(state)
	shell.set_current_tab("faith")
	await get_tree().process_frame
	await get_tree().process_frame
	return shell

func _cards(tab: FaithTab) -> Array:
	return tab.get_node("%IdeaInbox").get_node("%Cards").get_children()

func _press(card: Node, button_name: String) -> void:
	(card.get_node(button_name) as Button).pressed.emit()

func test_empty_inbox_is_hidden() -> void:
	var tab := await _tab(_state())
	assert_false(tab.get_node("%IdeaInbox").visible)

func test_card_describes_the_idea_in_polish() -> void:
	var state := _state()
	_add_ideas(state)
	var tab := await _tab(state)
	assert_true(tab.get_node("%IdeaInbox").visible)
	assert_eq(_cards(tab).size(), 1)
	var card: IdeaCard = _cards(tab)[0]
	assert_eq(card.get_node("%TitleLabel").text, "Źródło idei: Islam")
	var body: String = card.get_node("%BodyLabel").text
	assert_string_contains(body, "Zmiana: Transcendencja o 6.0 (55 → 61).")
	# D +6 drażni tylko Reformatorów (Doczesność): 6 × 0,2 = 1,2 na turę, a Hierarchia to przyspiesza.
	assert_string_contains(body, "Zdenerwuje: Reformatorzy (napięcie +%.1f/turę)." % (1.2 * (1.0 + DoctrineEffects.TENSION)))
	assert_string_contains(body, "Przepadnie za 5 tur.")
	assert_false(body.contains("western_christianity"))
	state.current_turn = state.pending_ideas[0].expires_turn
	tab.refresh()
	assert_string_contains(_cards(tab)[0].get_node("%BodyLabel").text, "Ostatnia tura na decyzję.")

func test_card_says_when_nobody_gets_angry() -> void:
	var state := _state()
	state.get_player_religion().axes["D"] = 40.0	# powrót w stronę wyjściowego 55
	_add_ideas(state)
	var tab := await _tab(state)
	assert_string_contains(_cards(tab)[0].get_node("%BodyLabel").text, "Żadna frakcja się nie zdenerwuje.")

func test_accepting_moves_the_axis_and_keeps_the_doctrine_action() -> void:
	var state := _state()
	_add_ideas(state)
	var tab := await _tab(state)
	watch_signals(tab)
	_press(_cards(tab)[0], "%AcceptButton")
	assert_almost_eq(state.get_player_religion().get_axis("D"), 61.0, 0.001)
	assert_eq(tab.get_node("%DoctrineActions").get_node("%DSlider").get_node("%ValueLabel").text, "61")
	assert_signal_emitted(tab, "state_changed")
	assert_false(tab.get_node("%IdeaInbox").visible)
	assert_eq(DoctrineManager.new().block_reason(
		state, state.get_player_religion(), DoctrineManager.ACTION_EDICT, "B", 1), "")

func test_rejecting_only_removes_the_card() -> void:
	var state := _state()
	_add_ideas(state, 2)
	var tab := await _tab(state)
	_press(_cards(tab)[0], "%RejectButton")
	assert_eq(_cards(tab).size(), 1)
	assert_eq(state.get_player_religion().get_axis("D"), 55.0)

func test_only_living_players_ideas_are_shown() -> void:
	var state := _state()
	_add_ideas(state, 1, ISLAM, WEST)
	var tab := await _tab(state)
	assert_false(tab.get_node("%IdeaInbox").visible, "cudza idea")
	_add_ideas(state)
	tab.refresh()
	assert_eq(_cards(tab).size(), 1)
	state.get_player_religion().defeated_at_turn = 1
	tab.refresh()
	assert_false(tab.get_node("%IdeaInbox").visible, "pokonany gracz tylko obserwuje")

func test_fruitless_return_is_explained_until_dismissed() -> void:
	var state := _state()
	state.fruitless_returns.append(ISLAM)
	var tab := await _tab(state)
	assert_true(tab.get_node("%IdeaInbox").visible)
	var row := _cards(tab)[0] as HBoxContainer
	assert_string_contains((row.get_child(0) as Label).text, "Islam: wysłannicy wrócili bez idei")
	(row.get_child(1) as Button).pressed.emit()
	assert_eq(state.fruitless_returns.size(), 0)
	assert_false(tab.get_node("%IdeaInbox").visible)

func test_new_idea_opens_its_page_from_the_top() -> void:
	var state := _state()
	var tab := await _short_tab(state)
	var button: Button = tab.get_node("%ScholarsButton")
	assert_eq(button.text, "Uczeni i idee")
	tab.get_node("%Scroll").scroll_vertical = 100
	assert_eq(tab.get_node("%Scroll").scroll_vertical, 100, "test wymaga przewinięcia")
	tab.refresh()
	assert_eq(tab.page, FaithTab.Page.DOCTRINE, "samo odświeżenie nie zmienia strony")
	assert_eq(tab.get_node("%Scroll").scroll_vertical, 100)
	_add_ideas(state, 2)
	tab.refresh()
	assert_eq(tab.page, FaithTab.Page.SCHOLARS)
	assert_eq(tab.get_node("%Scroll").scroll_vertical, 0)
	assert_eq(button.text, "Uczeni i idee (2)")
	tab.show_page(FaithTab.Page.DOCTRINE)
	tab.refresh()
	assert_eq(tab.page, FaithTab.Page.DOCTRINE, "ta sama idea nie wraca na wierzch")

class QuietAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func should_declare_war(_attacker: Religion, _defender: Religion, _state: Node) -> bool:
		return false

func _turns(state: Node, count: int) -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(QuietAI.new())
	for i in count:
		tm.process_turn(state)

# Wyprawy z tur 1 i 6: na koniec tury 8 pierwsza idea przepada, a druga przychodzi.
func test_replaced_item_opens_the_page_although_the_count_is_the_same() -> void:
	var state := _state()
	var dm := DoctrineManager.new()
	var tab := await _short_tab(state)
	assert_true(dm.dispatch_scholar(state, WEST, ISLAM))
	_turns(state, 5)
	assert_true(dm.dispatch_scholar(state, WEST, ISLAM))
	_turns(state, 2)
	assert_eq(state.current_turn, 8)
	assert_eq(state.pending_ideas.size(), 1)
	var first: Idea = state.pending_ideas[0]
	tab.refresh()
	tab.show_page(FaithTab.Page.DOCTRINE)
	_turns(state, 1)
	assert_eq(state.pending_ideas.size(), 1)
	assert_false(state.pending_ideas.has(first), "to już druga idea")
	tab.refresh()
	assert_eq(tab.page, FaithTab.Page.SCHOLARS, "idea za ideę")
	tab.show_page(FaithTab.Page.DOCTRINE)
	state.pending_ideas.clear()
	state.fruitless_returns.append(ISLAM)
	tab.refresh()
	assert_eq(tab.page, FaithTab.Page.SCHOLARS, "powrót bez idei za ideę")

# Najwyższe strony: trzy idee z wyborem uczonych i prognoza edyktu z soborem.
func test_full_inbox_with_a_chosen_council_stays_reachable() -> void:
	var state := _state()
	_add_ideas(state, 3)
	var shell := await _shell(state)
	var tab: FaithTab = shell.get_node("%FaithTab")
	var actions: Node = tab.get_node("%DoctrineActions")
	actions.get_node("%DSlider").choose(1)
	assert_false(actions.get_node("%CouncilButton").disabled)
	assert_true(actions.get_node("%Forecast").get_child_count() > 0)
	await get_tree().process_frame
	await get_tree().process_frame
	var scroll: ScrollContainer = tab.get_node("%Scroll")
	var window := Rect2(shell.global_position, Vector2(1280, 720))
	assert_true(window.encloses(scroll.get_global_rect()))
	assert_true(window.encloses(shell.get_node("%Header").get_node("%EndTurnButton").get_global_rect()))
	var pages := {
		FaithTab.Page.SCHOLARS: _cards(tab) + [tab.get_node("%ScholarPanel").get_node("%SendButton")],
		FaithTab.Page.DOCTRINE: [actions.get_node("%CouncilButton"), actions.get_node("%Forecast")],
	}
	for page: int in pages:
		tab.show_page(page)
		await get_tree().process_frame
		await get_tree().process_frame
		for control: Control in pages[page]:
			scroll.ensure_control_visible(control)
			await get_tree().process_frame
			await get_tree().process_frame
			assert_true(scroll.get_global_rect().encloses(control.get_global_rect()), String(control.name))

func test_shell_blocks_clicks_after_a_decision_and_fits_the_window() -> void:
	var state := _state()
	_add_ideas(state, 3)
	var shell := await _shell(state)
	var tab: FaithTab = shell.get_node("%FaithTab")
	var scroll: Rect2 = tab.get_node("%Scroll").get_global_rect()
	assert_lte(scroll.end.x, shell.global_position.x + 1280.0)
	assert_lte(scroll.end.y, shell.global_position.y + 720.0)
	for card: Control in _cards(tab):
		assert_lte(card.get_global_rect().end.x, scroll.end.x)
	var end_turn: Button = shell.get_node("%Header").get_node("%EndTurnButton")
	assert_true(Rect2(shell.global_position, Vector2(1280, 720)).encloses(end_turn.get_global_rect()))
	_press(_cards(tab)[0], "%AcceptButton")
	assert_not_null(shell._click_blocker, "drugie kliknięcie nie trafi w następną kartę")
	await InputGuard.wait_out(shell)
	assert_null(shell._click_blocker)
	assert_eq(_cards(tab).size(), 2)
