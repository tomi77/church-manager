extends GutTest

const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const InputGuard := preload("res://tests/ui/input_guard.gd")

func _state(player_id: String) -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	add_child_autofree(gs)
	return gs

func _shell(state: Node) -> MainShell:
	var shell: MainShell = MainShellScene.instantiate()
	shell.state = state
	add_child_autofree(shell)
	shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
	shell.size = Vector2(1280, 720)
	await get_tree().process_frame
	shell.bind_state(state)
	await InputGuard.wait_out(shell)	# partia wczytana z czekającą decyzją (spec 27)
	return shell

# Słowianie okupują Trację i żądają jej od gracza (Bizancjum).
func _annexation_offer(state: Node) -> War:
	var war := War.new()
	war.attacker_id = "slavic_paganism"
	war.defender_id = "eastern_christianity"
	war.state = "BATTLING"
	war.battles_won = 1
	war.contested_provinces = ["tracja"]
	state.active_wars.append(war)
	var wm := WarManager.new()
	assert_true(wm.propose_peace(war, "slavic_paganism", wm.annexation_terms(war, state), state))
	return war

func _defeat(state: Node) -> void:
	var war := War.new()
	war.attacker_id = state.player_religion_id
	war.defender_id = "slavic_paganism"
	state.active_wars.append(war)
	WarManager.new().force_loss(war, state.player_religion_id, state)

func _option(shell: MainShell, index: int) -> Button:
	return shell._war_dialog.get_node("%OptionsBox").get_child(index)

func test_no_decision_no_dialog() -> void:
	var shell := await _shell(_state("eastern_christianity"))
	assert_null(shell._war_dialog)
	assert_false(shell.is_end_turn_disabled())

func test_accepting_the_offer_hands_over_the_province() -> void:
	var state := _state("eastern_christianity")
	_annexation_offer(state)
	var shell := await _shell(state)
	assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text, "Oddasz: Tracja.")
	assert_true(shell.is_end_turn_disabled())
	_option(shell, 0).emit_signal("pressed")
	assert_eq(state.province_graph.get_province("tracja").owner, "slavic_paganism")
	assert_null(shell._war_dialog)
	assert_false(shell.is_end_turn_disabled())

func test_peace_offer_shows_the_prestige_change_before_the_click() -> void:
	# [gracz, czy żądają prowincji, tekst, zmiana prestiżu gracza]; Słowianie zawsze atakują, bitwa już była.
	for row: Array in [
			["eastern_christianity", true, "Ty -15, oni +30.", -15],
			["eastern_christianity", false, "Ty +20, oni bez zmian.", 20],
			["slavic_paganism", false, "Ty bez zmian, oni +20.", 0]]:
		var state := _state(row[0])
		var war := War.new()
		war.attacker_id = "slavic_paganism"
		war.defender_id = "eastern_christianity"
		war.state = "BATTLING"
		war.battles_won = 1
		war.contested_provinces = ["tracja"]
		state.active_wars.append(war)
		var offer := PeaceOffer.new()
		offer.war = war
		offer.from_id = war.defender_id if row[0] == war.attacker_id else war.attacker_id
		offer.terms = WarManager.new().annexation_terms(war, state) if row[1] else {}
		state.pending_peace_offers.append(offer)
		state.get_player_religion().prestige = 100
		var shell := await _shell(state)
		assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text, "Zmiana prestiżu po pokoju: " + row[2])
		_option(shell, 0).emit_signal("pressed")
		assert_eq(war.state, "ENDED")
		assert_eq(state.get_player_religion().prestige, 100 + row[3], row[2])

# Zyski obu stron: kto okupuje, zależy od przebiegu wojny, nie od tego, kto ją zaczął.
func test_white_peace_says_whose_provinces_go_back() -> void:
	# [gracz, kto okupuje, prowincja, tekst]
	for row: Array in [
			["slavic_paganism", "slavic_paganism", "tracja", "Oddasz okupowane prowincje: Tracja."],
			["slavic_paganism", "eastern_christianity", "panonia", "Odzyskasz okupowane prowincje: Panonia."],
			["eastern_christianity", "eastern_christianity", "panonia", "Oddasz okupowane prowincje: Panonia."],
			["eastern_christianity", "slavic_paganism", "tracja", "Odzyskasz okupowane prowincje: Tracja."]]:
		var state := _state(row[0])
		var war := War.new()
		war.attacker_id = "slavic_paganism"
		war.defender_id = "eastern_christianity"
		war.state = "BATTLING"
		war.taken_by(row[1]).append(row[2])
		state.active_wars.append(war)
		var offer := PeaceOffer.new()
		offer.war = war
		offer.from_id = war.other_side(row[0])
		state.pending_peace_offers.append(offer)
		var shell := await _shell(state)
		assert_string_starts_with(shell._war_dialog.get_node("%BodyLabel").text, row[3])

func test_a_defender_demands_land_from_the_attacking_player() -> void:
	var state := _state("slavic_paganism")
	var war := War.new()
	war.attacker_id = "slavic_paganism"
	war.defender_id = "eastern_christianity"
	war.state = "BATTLING"
	war.battles_lost = 1
	war.counter_provinces = ["panonia"]
	state.active_wars.append(war)
	state.get_player_religion().prestige = 100
	var wm := WarManager.new()
	assert_true(wm.propose_peace(war, "eastern_christianity", wm.annexation_terms(war, state), state))
	var shell := await _shell(state)
	var body: String = shell._war_dialog.get_node("%BodyLabel").text
	assert_string_starts_with(body, "Oddasz: Panonia.")
	assert_string_contains(body, "Zmiana prestiżu po pokoju: Ty -15, oni +30.")
	_option(shell, 0).emit_signal("pressed")
	assert_eq(state.province_graph.get_province("panonia").owner, "eastern_christianity")

# Po oddaniu prowincji drugie żądanie tej samej jest nieaktualne: nie otwiera okienka i nie blokuje tury.
func test_a_second_demand_for_a_lost_province_is_dropped() -> void:
	var state := _state("eastern_christianity")
	var first := _annexation_offer(state)
	var second := War.new()
	second.attacker_id = "islam"
	second.defender_id = "eastern_christianity"
	second.state = "BATTLING"
	second.contested_provinces = ["tracja"]
	state.active_wars.append(second)
	var wm := WarManager.new()
	assert_true(wm.propose_peace(second, "islam", wm.annexation_terms(second, state), state))
	var shell := await _shell(state)
	_option(shell, 0).emit_signal("pressed")
	assert_eq(first.state, "ENDED")
	assert_eq(state.province_graph.get_province("tracja").owner, "slavic_paganism")
	assert_eq(second.state, "BATTLING")
	assert_null(shell._war_dialog)
	assert_false(shell.is_end_turn_disabled())
	var turn: int = state.current_turn
	shell.get_node("%Header").get_node("%EndTurnButton").emit_signal("pressed")
	assert_eq(state.current_turn, turn + 1)

func test_rejecting_the_offer_keeps_the_war() -> void:
	var state := _state("eastern_christianity")
	var war := _annexation_offer(state)
	var shell := await _shell(state)
	_option(shell, 1).emit_signal("pressed")
	assert_eq(war.state, "BATTLING")
	assert_eq(state.pending_peace_offers.size(), 0)
	assert_null(shell._war_dialog)

func test_defeat_requires_a_choice_before_end_turn() -> void:
	var state := _state("eastern_christianity")
	_defeat(state)
	var shell := await _shell(state)
	assert_true(shell.is_end_turn_disabled())
	assert_eq(shell._war_dialog.get_node("%OptionsBox").get_child_count(), 3)
	assert_eq(_option(shell, 1).text, "Wola niezbadana (Mistycyzm +8)")
	var before: float = state.get_player_religion().get_axis("A")
	_option(shell, 1).emit_signal("pressed")
	assert_eq(state.get_player_religion().get_axis("A"), before - 8.0)
	assert_false(shell.is_end_turn_disabled())

func test_decisions_come_one_at_a_time_defeat_first() -> void:
	var state := _state("eastern_christianity")
	_annexation_offer(state)
	_defeat(state)
	var shell := await _shell(state)
	assert_string_contains(shell._war_dialog.get_node("%TitleLabel").text, "Klęska")
	_option(shell, 0).emit_signal("pressed")
	assert_string_contains(shell._war_dialog.get_node("%TitleLabel").text, "żąda ziem")
	assert_true(shell.is_end_turn_disabled())
	_option(shell, 0).emit_signal("pressed")
	assert_null(shell._war_dialog)
	assert_false(shell.is_end_turn_disabled())

func test_game_over_wins_over_pending_decisions() -> void:
	var state := _state("eastern_christianity")
	_defeat(state)
	state.game_outcome = GameOutcome.new()
	var shell := await _shell(state)
	assert_null(shell._war_dialog)
	assert_eq(shell.get_active_game_over_dialog_count(), 1)
	assert_true(shell.is_end_turn_disabled())

func test_open_dialog_closes_when_the_game_is_decided() -> void:
	var state := _state("eastern_christianity")
	_defeat(state)
	var shell := await _shell(state)
	assert_not_null(shell._war_dialog)
	state.game_outcome = GameOutcome.new()
	shell.refresh()
	assert_null(shell._war_dialog)
	assert_true(shell.is_end_turn_disabled())

# Pokonany gracz obserwuje dalej, więc End Turn zostaje aktywny.
func test_open_dialog_closes_when_the_player_is_defeated() -> void:
	var state := _state("eastern_christianity")
	_annexation_offer(state)
	var shell := await _shell(state)
	assert_not_null(shell._war_dialog)
	state.get_player_religion().defeated_at_turn = state.current_turn
	shell.refresh()
	assert_null(shell._war_dialog)
	assert_false(shell.is_end_turn_disabled())

func test_defeated_player_gets_no_dialog() -> void:
	var state := _state("eastern_christianity")
	_defeat(state)
	state.get_player_religion().defeated_at_turn = state.current_turn
	var shell := await _shell(state)
	assert_null(shell._war_dialog)
	assert_false(shell.is_end_turn_disabled())

func _settle() -> void:
	for i in range(4):
		await get_tree().process_frame

# Powłoka w osobnym viewporcie, żeby prawdziwe kliknięcia przechodziły przez GUI.
func _viewport_shell(state: Node) -> MainShell:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.disable_3d = true
	add_child_autofree(viewport)
	var shell: MainShell = MainShellScene.instantiate()
	shell.state = state
	viewport.add_child(shell)
	shell.bind_state(state)
	shell.set_current_tab("map")
	await InputGuard.wait_out(shell)	# partia wczytana z czekającą decyzją (spec 27)
	await _settle()
	return shell

# Bez klatek, żeby test zdążył przytrzymać blokadę, zanim minie.
func _push_click(viewport: Viewport, position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	viewport.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		viewport.push_input(event, true)

func _click_at(viewport: Viewport, position: Vector2) -> void:
	_push_click(viewport, position)
	await _settle()

func test_double_click_does_not_answer_the_next_decision() -> void:
	var state := _state("eastern_christianity")
	_defeat(state)
	_defeat(state)
	var shell := await _viewport_shell(state)
	var before: float = state.get_player_religion().get_axis("A")
	var position := _option(shell, 1).get_global_rect().get_center()
	_push_click(shell.get_viewport(), position)
	InputGuard.hold(shell)
	await _settle()
	assert_eq(state.pending_defeat_events.size(), 1, "pierwsze kliknięcie rozstrzyga pierwszą klęskę")
	assert_true(_option(shell, 1).get_global_rect().has_point(position), "ten sam przycisk w następnym okienku")
	await _click_at(shell.get_viewport(), position)
	assert_eq(state.pending_defeat_events.size(), 1)
	assert_eq(state.get_player_religion().get_axis("A"), before - 8.0)
	await InputGuard.wait_out(shell)
	await _click_at(shell.get_viewport(), position)
	assert_eq(state.pending_defeat_events.size(), 0, "blokada mija")

func test_double_click_does_not_hit_the_map_underneath() -> void:
	var state := _state("eastern_christianity")
	_defeat(state)
	var shell := await _viewport_shell(state)
	var map_view: MapView = shell.get_node("%MapTab").get_node("%MapView")
	var alerts := shell.get_node("%AlertBar").get_children().map(func(c: Control) -> Rect2: return c.get_global_rect() if c.visible else Rect2())
	var position := Vector2.INF
	for option: Button in shell._war_dialog.get_node("%OptionsBox").get_children():
		for province: Province in state.province_graph.all_provinces():
			var area: Button = map_view.get_node_for_id(province.id).get_node("%ClickArea")
			var overlap := option.get_global_rect().intersection(area.get_global_rect())
			if position == Vector2.INF and overlap.has_area() and not alerts.any(
					func(rect: Rect2) -> bool: return rect.intersects(overlap)) \
					and map_view.province_at(overlap.get_center() - map_view.global_position) != "":
				position = overlap.get_center()
	assert_ne(position, Vector2.INF, "test ma sens tylko, gdy pod opcją leży prowincja")
	watch_signals(map_view)
	_push_click(shell.get_viewport(), position)
	InputGuard.hold(shell)
	await _settle()
	assert_null(shell._war_dialog)
	await _click_at(shell.get_viewport(), position)
	assert_signal_not_emitted(map_view, "province_selected")
	await InputGuard.wait_out(shell)
	await _click_at(shell.get_viewport(), position)
	assert_signal_emitted(map_view, "province_selected")

func _push_key(viewport: Viewport, keycode: Key, shift: bool = false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.shift_pressed = shift
		event.pressed = down
		viewport.push_input(event, true)

func _key(viewport: Viewport, keycode: Key, shift: bool = false) -> void:
	_push_key(viewport, keycode, shift)
	await get_tree().process_frame

func _focusable_behind(shell: MainShell) -> Array[String]:
	var result: Array[String] = []
	for node: Node in shell.find_children("*", "Control", true, false):
		var control := node as Control
		if shell._war_dialog != null and shell._war_dialog.is_ancestor_of(control):
			continue
		if control.is_visible_in_tree() and control.get_focus_mode_with_override() != Control.FOCUS_NONE:
			result.append(str(shell.get_path_to(control)))
	return result

# Tab, Shift+Tab i strzałki nie mogą wyprowadzić fokusa poza okienko.
func test_keyboard_stays_inside_the_open_dialog() -> void:
	var state := _state("eastern_christianity")
	_defeat(state)
	var shell := await _viewport_shell(state)
	var viewport := shell.get_viewport()
	for tab: String in ["map", "faith", "world", "factions"]:
		shell.set_current_tab(tab)
		await _settle()
		assert_eq(_focusable_behind(shell), [] as Array[String], tab)
		var outside: Array[String] = []
		for keycode: Key in [KEY_TAB, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
			for shift: bool in [false, true]:
				for i in 5:
					await _key(viewport, keycode, shift)
					var owner := viewport.gui_get_focus_owner()
					if owner == null or not shell._war_dialog.is_ancestor_of(owner):
						outside.append("%s %s" % [OS.get_keycode_string(keycode), owner])
		assert_eq(outside, [] as Array[String], tab)
	assert_eq(state.current_turn, 1)

func test_dialog_is_answered_with_the_keyboard() -> void:
	var state := _state("eastern_christianity")
	_defeat(state)
	var shell := await _viewport_shell(state)
	var viewport := shell.get_viewport()
	assert_eq(viewport.gui_get_focus_owner(), _option(shell, 0))
	var before: float = state.get_player_religion().get_axis("A")
	await _key(viewport, KEY_DOWN)
	await _key(viewport, KEY_ENTER)
	assert_eq(state.get_player_religion().get_axis("A"), before - 8.0)
	assert_null(shell._war_dialog)

func test_keys_do_nothing_right_after_a_decision() -> void:
	var state := _state("eastern_christianity")
	_defeat(state)
	_defeat(state)
	var shell := await _viewport_shell(state)
	var viewport := shell.get_viewport()
	_push_key(viewport, KEY_ENTER)
	InputGuard.hold(shell)
	assert_eq(state.pending_defeat_events.size(), 1)
	for keycode: Key in [KEY_ENTER, KEY_SPACE, KEY_TAB, KEY_ENTER, KEY_DOWN, KEY_SPACE]:
		await _key(viewport, keycode)
	assert_eq(state.pending_defeat_events.size(), 1, "następne okienko nie przyjmuje klawiszy od razu")
	assert_null(viewport.gui_get_focus_owner())
	await InputGuard.wait_out(shell)
	assert_eq(viewport.gui_get_focus_owner(), _option(shell, 0))
	await _key(viewport, KEY_ENTER)
	assert_eq(state.pending_defeat_events.size(), 0)

func test_end_turn_takes_keys_again_after_the_last_decision() -> void:
	var state := _state("eastern_christianity")
	_defeat(state)
	var shell := await _viewport_shell(state)
	var viewport := shell.get_viewport()
	_push_key(viewport, KEY_ENTER)
	InputGuard.hold(shell)
	await get_tree().process_frame
	assert_eq(_focusable_behind(shell), [] as Array[String], "blokada po decyzji")
	for keycode: Key in [KEY_TAB, KEY_ENTER, KEY_SPACE]:
		await _key(viewport, keycode)
	assert_null(viewport.gui_get_focus_owner())
	assert_eq(state.current_turn, 1)
	await InputGuard.wait_out(shell)
	var end_turn: Button = shell.get_node("%Header").get_node("%EndTurnButton")
	end_turn.grab_focus()
	await _key(viewport, KEY_ENTER)
	assert_eq(state.current_turn, 2)

func test_second_enter_after_end_turn_does_not_accept_the_offer() -> void:
	var state := _state("eastern_christianity")
	# Okupacja Tracji sprawia, że Słowianie w swojej turze żądają jej za pokój.
	var war := War.new()
	war.attacker_id = "slavic_paganism"
	war.defender_id = "eastern_christianity"
	war.state = "BATTLING"
	war.battles_won = 1
	war.contested_provinces = ["tracja"]
	state.active_wars.append(war)
	var shell := await _viewport_shell(state)
	var viewport := shell.get_viewport()
	var end_turn: Button = shell.get_node("%Header").get_node("%EndTurnButton")
	end_turn.grab_focus()
	_push_key(viewport, KEY_ENTER)
	InputGuard.hold(shell)
	await get_tree().process_frame
	assert_eq(state.current_turn, 2)
	assert_not_null(shell._war_dialog, "tura kończy się propozycją")
	await _key(viewport, KEY_ENTER)
	await _key(viewport, KEY_SPACE)
	assert_eq(state.pending_peace_offers.size(), 1)
	assert_eq(state.province_graph.get_province("tracja").owner, "eastern_christianity")
	await InputGuard.wait_out(shell)
	assert_eq(viewport.gui_get_focus_owner(), _option(shell, 0))

# Po przyjęciu pierwszej propozycji druga żąda już cudzej prowincji.
func test_offer_with_nothing_left_to_demand_opens_no_dialog() -> void:
	var state := _state("eastern_christianity")
	var wm := WarManager.new()
	for attacker_id: String in ["slavic_paganism", "arabian_paganism"]:
		var war := War.new()
		war.attacker_id = attacker_id
		war.defender_id = "eastern_christianity"
		war.state = "BATTLING"
		war.contested_provinces = ["tracja"]
		state.active_wars.append(war)
		assert_true(wm.propose_peace(war, attacker_id, wm.annexation_terms(war, state), state))
	var shell := await _shell(state)
	_option(shell, 0).emit_signal("pressed")
	assert_eq(state.province_graph.get_province("tracja").owner, "slavic_paganism")
	assert_null(shell._war_dialog)
	assert_false(shell.is_end_turn_disabled())

func _assert_dialog_on_screen(shell: MainShell) -> void:
	await _settle()
	var screen := Rect2(0, 0, 1280, 720)
	var panel: Control = shell._war_dialog.get_node("Center/Panel")
	assert_true(screen.encloses(panel.get_global_rect()), "panel: %s" % panel.get_global_rect())
	for option: Button in shell._war_dialog.get_node("%OptionsBox").get_children():
		assert_true(screen.encloses(option.get_global_rect()), option.text)

# Najdłuższa treść: wszystkie prowincje gracza utracone albo żądane.
func test_dialogs_fit_1280x720() -> void:
	var state := _state("eastern_christianity")
	var ids: Array[String] = []
	for province: Province in state.province_graph.provinces_with_owner("eastern_christianity"):
		ids.append(province.id)
	var war := War.new()
	war.attacker_id = "slavic_paganism"
	war.defender_id = "eastern_christianity"
	war.state = "BATTLING"
	war.contested_provinces = ids
	state.active_wars.append(war)
	var wm := WarManager.new()
	assert_true(wm.propose_peace(war, "slavic_paganism", wm.annexation_terms(war, state), state))
	_defeat(state)
	state.pending_defeat_events[0].lost_provinces = ids
	var shell := await _shell(state)
	await _assert_dialog_on_screen(shell)
	_option(shell, 0).emit_signal("pressed")
	assert_string_contains(shell._war_dialog.get_node("%TitleLabel").text, "żąda ziem")
	await _assert_dialog_on_screen(shell)

func test_end_turn_and_war_controls_fit_1280x720() -> void:
	var state := _state("western_christianity")
	var player: Religion = state.get_player_religion()
	player.get_faction("papiestwo").tension = 90.0
	for other_id: String in ["eastern_christianity", "coptic_christianity", "arabian_paganism"]:
		var war := War.new()
		war.attacker_id = player.id
		war.defender_id = other_id
		war.casus_belli = "nawrocenie_mieczem"
		war.contested_provinces.append(state.province_graph.provinces_with_owner(other_id)[0].id)
		state.active_wars.append(war)
	var shell := await _shell(state)
	for tab: String in ["map", "world"]:
		shell.set_current_tab(tab)
		if tab == "map":
			shell.get_node("%MapTab").get_node("%MapView").get_node_for_id("karthago").get_node("%ClickArea").emit_signal("pressed")
		await get_tree().process_frame
		await get_tree().process_frame
		var end_turn: Rect2 = shell.get_node("%Header").get_node("%EndTurnButton").get_global_rect()
		assert_true(Rect2(0, 0, 1280, 720).encloses(end_turn), "%s: %s" % [tab, end_turn])
	var rows: Array = shell.get_node("%WorldTab").get_node("%ConflictSection").get_node("%ListVBox").get_children().filter(
		func(r: Node) -> bool: return not r.is_queued_for_deletion())
	assert_eq(rows.size(), 3, "wiersz na każdą wojnę")
	var list: ScrollContainer = shell.get_node("%WorldTab").get_node("%ConflictSection").get_node("%ListScroll")
	for button: Button in rows[0].get_child(1).get_children():
		assert_true(list.get_global_rect().encloses(button.get_global_rect()), "bez przewijania: " + button.text)
	for row: Node in rows:
		assert_true(row.is_visible_in_tree())
		for button: Button in row.get_child(1).get_children():
			var rect := button.get_global_rect()
			assert_true(rect.position.x >= 0.0 and rect.end.x <= 1280.0, button.text)

# Zachód potępia islam, a gracz (Bizancjum) ma z islamem napięcie 60.
func _condemnation(state: Node) -> RelationState:
	var dm := DiplomacyManager.new()
	var rel := dm.get_or_create_relation(state, "eastern_christianity", "islam")
	rel.military_tension = 60.0
	state.get_religion("western_christianity").prestige = 100
	assert_true(dm.proclaim_interdict(state, "western_christianity", "islam"))
	return rel

func test_joining_or_refusing_a_condemnation() -> void:
	for join: bool in [true, false]:
		var state := _state("eastern_christianity")
		var rel := _condemnation(state)
		var before: int = state.get_player_religion().prestige
		var shell := await _shell(state)
		assert_string_contains(shell._war_dialog.get_node("%TitleLabel").text, state.get_religion("islam").display_name)
		assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text,
			state.get_religion("western_christianity").display_name)
		assert_eq(_option(shell, 0).text, "Dołącz")
		assert_eq(_option(shell, 1).text, "Nie")
		assert_true(shell.is_end_turn_disabled())
		await _assert_dialog_on_screen(shell)
		_option(shell, 0 if join else 1).emit_signal("pressed")
		assert_null(shell._war_dialog)
		assert_false(shell.is_end_turn_disabled())
		assert_eq(state.get_player_religion().prestige, before + (5 if join else 0))
		assert_eq(rel.military_tension, 70.0 if join else 60.0)

func test_condemnation_waits_for_the_peace_offer() -> void:
	var state := _state("eastern_christianity")
	_condemnation(state)
	state.get_religion("slavic_paganism").prestige = 100
	assert_true(DiplomacyManager.new().proclaim_interdict(state, "slavic_paganism", "islam"))
	_annexation_offer(state)
	var shell := await _shell(state)
	assert_string_contains(shell._war_dialog.get_node("%TitleLabel").text, "żąda ziem")
	_option(shell, 1).emit_signal("pressed")
	assert_string_contains(shell._war_dialog.get_node("%TitleLabel").text, "Interdykt przeciw")
	# Po pokoju propozycje idą po kolei, w kolejności interdyktów.
	for author_id: String in ["western_christianity", "slavic_paganism"]:
		assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text,
			state.get_religion(author_id).display_name)
		assert_true(shell.is_end_turn_disabled())
		_option(shell, 1).emit_signal("pressed")
	assert_null(shell._war_dialog)
	assert_false(shell.is_end_turn_disabled())

func test_outdated_condemnation_opens_no_dialog() -> void:
	var state := _state("eastern_christianity")
	_condemnation(state).alliance_active = true
	var shell := await _shell(state)
	assert_null(shell._war_dialog)
	assert_false(shell.is_end_turn_disabled())

# === Spec 23 etap 6b: propozycje NPC ===

# Gracz to Bizancjum z A 70; pozostali mają osie 50 i zaufanie 60 do gracza, a Koptom ktoś zagraża.
func _proposal_state() -> Node:
	var state := _state("eastern_christianity")
	var dm := DiplomacyManager.new()
	for religion: Religion in state.all_religions():
		religion.prestige = 1000
		religion.axes = {"A": 50.0, "B": 50.0, "C": 50.0, "D": 50.0}
		religion.factions.clear()
		if religion.id != "eastern_christianity":
			dm.get_or_create_relation(state, religion.id, "eastern_christianity").theological_trust = 60.0
	state.get_player_religion().axes["A"] = 70.0
	dm.get_or_create_relation(state, "coptic_christianity", "arabian_paganism").military_tension = 70.0
	return state

func test_each_proposal_says_what_it_changes_and_waits_for_the_answer() -> void:
	var copts := "coptic_christianity"
	for row: Array in [
			["alliance", "", "Propozycja sojuszu: ", ["wyklucza wojnę", "obniża napięcie o 15", "Koszt ponosi druga strona"]],
			["council", "A", "Zaproszenie na sobór: ", ["Dogmatyzm / Mistycyzm: Ty 60 → 55, druga strona 50 → 55",
				"po 15 prestiżu", "Koszt ponosi druga strona"]],
			["patronage", "", "Prośba o patronat: ", ["+20 prestiżu",
				"Wasal może później wypowiedzieć zwierzchnictwo; napięcie między wami wzrośnie wtedy o 30."]]]:
		for accept: bool in [true, false]:
			var state := _proposal_state()
			assert_true(ProposalManager.new().submit(state, row[0], copts, "eastern_christianity", row[1]), row[0])
			# Oś zmienia się po złożeniu: prognoza soboru ma brać wartości z chwili otwarcia okienka.
			state.get_player_religion().axes["A"] = 60.0
			var before: int = state.get_player_religion().prestige
			var shell := await _shell(state)
			assert_eq(shell._war_dialog.get_node("%TitleLabel").text, row[2] + state.get_religion(copts).display_name)
			for part: String in row[3] + ["Odmowa nic nie kosztuje."]:
				assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text, part)
			assert_eq(_option(shell, 0).text, "Przyjmij")
			assert_eq(_option(shell, 1).text, "Odmów")
			assert_true(shell.is_end_turn_disabled())
			await _assert_dialog_on_screen(shell)
			_option(shell, 0 if accept else 1).emit_signal("pressed")
			assert_null(shell._war_dialog)
			assert_false(shell.is_end_turn_disabled())
			var rel := DiplomacyManager.new().get_or_create_relation(state, copts, "eastern_christianity")
			var done: bool = {"alliance": rel.alliance_active, "council": rel.council_turn != -1,
				"patronage": state.get_religion(copts).suzerain_id == "eastern_christianity"}[row[0]]
			assert_eq(done, accept, row[0])
			if not accept:
				assert_eq(state.get_player_religion().prestige, before)

func test_the_council_invitation_shows_the_trust_it_really_gives() -> void:
	var copts := "coptic_christianity"
	var shown: Array[String] = []
	for syncretism: float in [DoctrineEffects.LOW, 50.0, DoctrineEffects.HIGH]:
		var state := _proposal_state()
		state.get_religion(copts).axes["C"] = syncretism
		assert_true(ProposalManager.new().submit(state, "council", copts, "eastern_christianity", "A"))
		var rel := DiplomacyManager.new().get_or_create_relation(state, copts, "eastern_christianity")
		var before := rel.theological_trust
		var shell := await _shell(state)
		var text: String = shell._war_dialog.get_node("%BodyLabel").text
		_option(shell, 0).emit_signal("pressed")
		var gain := UIConstants.format_number(rel.theological_trust - before)
		assert_string_contains(text, "zaufanie wzrośnie o %s," % gain)
		shown.append(gain)
	assert_ne(shown[0], shown[1])
	assert_ne(shown[1], shown[2])

func test_the_west_sees_its_bigger_patron_bonus() -> void:
	var state := _proposal_state()
	var west := "western_christianity"
	state.player_religion_id = west
	for province: Province in state.province_graph.provinces_with_owner("eastern_christianity"):
		province.owner = west	# patron musi mieć dwa razy więcej prowincji niż klient
	DiplomacyManager.new().get_or_create_relation(state, "coptic_christianity", west).theological_trust = 60.0
	assert_true(ProposalManager.new().submit(state, "patronage", "coptic_christianity", west))
	var shell := await _shell(state)
	assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text, "+25 prestiżu")

func test_the_proposal_comes_after_the_condemnation() -> void:
	var state := _proposal_state()
	_condemnation(state)
	assert_true(ProposalManager.new().submit(state, "alliance", "coptic_christianity", "eastern_christianity"))
	var shell := await _shell(state)
	assert_string_contains(shell._war_dialog.get_node("%TitleLabel").text, "Interdykt przeciw")
	_option(shell, 1).emit_signal("pressed")
	assert_string_contains(shell._war_dialog.get_node("%TitleLabel").text, "Propozycja sojuszu")

func test_an_outdated_proposal_opens_no_dialog() -> void:
	var state := _proposal_state()
	assert_true(ProposalManager.new().submit(state, "alliance", "coptic_christianity", "eastern_christianity"))
	DiplomacyManager.new().get_or_create_relation(state, "coptic_christianity", "eastern_christianity").military_tension = 50.0
	var shell := await _shell(state)
	assert_null(shell._war_dialog)
	assert_false(shell.is_end_turn_disabled())

# === Spec 23 etap 7b: wezwanie do wsparcia ===

# Napastnik (Słowianie) napada Koptów, sojusznika gracza (Bizancjum).
func _support_call(state: Node, attacker_id: String = "slavic_paganism") -> War:
	var rel := DiplomacyManager.new().get_or_create_relation(state, "coptic_christianity", "eastern_christianity")
	rel.alliance_active = true
	var war := War.new()
	war.attacker_id = attacker_id
	war.defender_id = "coptic_christianity"
	war.state = "MOBILIZING"
	state.active_wars.append(war)
	SupportManager.new().call_supporters(state, war)
	return war

func test_a_call_says_what_help_and_refusal_mean() -> void:
	for helps: bool in [true, false]:
		var state := _state("eastern_christianity")
		state.get_player_religion().prestige = 100
		var war := _support_call(state)
		var shell := await _shell(state)
		assert_eq(shell._war_dialog.get_node("%TitleLabel").text,
			"Wezwanie na pomoc: " + state.get_religion("coptic_christianity").display_name)
		var penalty := DiplomacyManager.BREAK_ALLIANCE_PRESTIGE_LOSS
		for part: String in [state.get_religion("slavic_paganism").display_name, "%d%%" % roundi(SupportManager.SHARE * 100.0),
				"+%d zmęczenia na turę za tę wojnę" % int(SupportManager.WEARINESS_PER_TURN),
				"tylko bronić i odbijać ziemie zaatakowanego", "przy zmęczeniu %d" % int(SupportManager.WEARINESS_LIMIT),
				"wzrośnie najwyżej o %d" % int(SupportManager.TENSION_INCREASE), "Odmowa zrywa sojusz: −%d prestiżu" % penalty,
				"+%d" % int(DiplomacyManager.BREAK_ALLIANCE_TENSION_INCREASE)]:
			assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text, part)
		for absent: String in ["Odmowa zakończy też", "Odmowa odbierze Ci", "Odmowa odwoła też"]:
			assert_false(shell._war_dialog.get_node("%BodyLabel").text.contains(absent), absent)
		assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text,
			"W bitwach, w których pomagasz, będą ginąć Twoi wierni: 3% najludniejszej prowincji po przegranej, 1,5% po wygranej. Dopóki pomagasz, Twoje prowincje nie rosną.")
		assert_eq(_option(shell, 0).text, "Pomóż")
		assert_eq(_option(shell, 1).text, "Odmów")
		assert_true(shell.is_end_turn_disabled())
		await _assert_dialog_on_screen(shell)
		_option(shell, 0 if helps else 1).emit_signal("pressed")
		assert_null(shell._war_dialog)
		assert_false(shell.is_end_turn_disabled())
		assert_eq(SupportManager.new().supporters(war, "coptic_christianity").size(), 1 if helps else 0)
		assert_eq(state.get_player_religion().prestige, 100 if helps else 100 - penalty)

func test_a_call_warns_that_refusal_ends_earlier_help() -> void:
	var state := _state("eastern_christianity")
	var first := _support_call(state)
	assert_true(SupportManager.new().answer(state, state.pending_support_calls[0], true))
	_support_call(state, "islam")
	var shell := await _shell(state)
	assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text, "Odmowa zakończy też Twoją pomoc w wojnach: %s – %s." % [
		state.get_religion("slavic_paganism").display_name, state.get_religion("coptic_christianity").display_name])
	await _assert_dialog_on_screen(shell)
	_option(shell, 1).emit_signal("pressed")
	assert_eq(SupportManager.new().supporters(first, "coptic_christianity"), [] as Array[String])

func _war_names(state: Node, attacker_id: String, defender_id: String) -> String:
	return "%s – %s" % [state.get_religion(attacker_id).display_name, state.get_religion(defender_id).display_name]

# Zachód nie styka się ani z Zoroastryzmem, ani z islamem.
func test_a_call_without_contact_offers_a_smaller_share() -> void:
	var state := _state("western_christianity")
	DiplomacyManager.new().get_or_create_relation(state, "western_christianity", "islam").alliance_active = true
	var war := War.new()
	war.attacker_id = "zoroastrianism"
	war.defender_id = "islam"
	state.active_wars.append(war)
	SupportManager.new().call_supporters(state, war)
	var shell := await _shell(state)
	assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text,
		"Dołożysz %d%% swojej siły" % roundi(SupportManager.SHARE_WITHOUT_CONTACT * 100.0))

# Koniec sojuszu działa w obie strony: sojusznik też przestaje pomagać graczowi, a jego pozostałe wezwania znikają.
func test_a_call_warns_about_every_effect_of_a_refusal() -> void:
	var state := _state("eastern_christianity")
	var own_war := War.new()
	own_war.attacker_id = "slavic_paganism"
	own_war.defender_id = "eastern_christianity"
	own_war.state = "BATTLING"
	state.active_wars.append(own_war)
	var sm := SupportManager.new()
	sm.add(state, own_war, "coptic_christianity", "eastern_christianity", true)
	_support_call(state, "zoroastrianism")
	assert_true(sm.answer(state, state.pending_support_calls[0], true))
	_support_call(state, "islam")
	_support_call(state, "arabian_paganism")
	state.get_player_religion().war_weariness = SupportManager.WEARINESS_LIMIT	# najdłuższa treść
	var shell := await _shell(state)
	var body: String = shell._war_dialog.get_node("%BodyLabel").text
	assert_string_contains(body, "Odmowa zakończy też Twoją pomoc w wojnach: %s."
		% _war_names(state, "zoroastrianism", "coptic_christianity"))
	assert_string_contains(body, "Odmowa odbierze Ci wsparcie w Twoich wojnach: %s (%s)." % [
		_war_names(state, "slavic_paganism", "eastern_christianity"), state.get_religion("coptic_christianity").display_name])
	assert_string_contains(body, "Odmowa odwoła też, bez osobnej kary, wezwania do wojen: %s."
		% _war_names(state, "arabian_paganism", "coptic_christianity"))
	await _assert_dialog_on_screen(shell)
	_option(shell, 1).emit_signal("pressed")
	assert_eq(sm.supporters(own_war, "eastern_christianity"), [] as Array[String])
	assert_null(shell._war_dialog, "drugie wezwanie zniknęło")

# Drugie wezwanie ma też rolę członka koalicji przeciw Słowianom, więc zerwanie sojuszu go nie odwoła.
func test_a_call_kept_by_the_coalition_is_not_announced_as_gone() -> void:
	var state := _state("eastern_christianity")
	_coalition_against_slavs(state)
	_support_call(state, "islam")
	_support_call(state)
	var shell := await _shell(state)
	assert_false(shell._war_dialog.get_node("%BodyLabel").text.contains("Odmowa odwoła też"))
	_option(shell, 1).emit_signal("pressed")
	assert_not_null(shell._war_dialog)
	assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text,
		"przeciwnik: " + state.get_religion("slavic_paganism").display_name)

# Bez sojuszy: odmowa to wyjście z koalicji, a z nią znika też wezwanie do wojny drugiego członka.
func test_a_member_refusing_one_call_loses_the_other_with_one_penalty() -> void:
	var state := _state("eastern_christianity")
	state.get_player_religion().prestige = 100
	_coalition_against_slavs(state)
	state.active_coalitions[0].members.append("western_christianity")
	for defender_id: String in ["coptic_christianity", "western_christianity"]:
		var war := War.new()
		war.attacker_id = "slavic_paganism"
		war.defender_id = defender_id
		war.state = "MOBILIZING"
		state.active_wars.append(war)
		SupportManager.new().call_supporters(state, war)
	assert_eq(state.pending_support_calls.size(), 2)
	var shell := await _shell(state)
	assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text,
		"Odmowa odwoła też, bez osobnej kary, wezwania do wojen: %s."
		% _war_names(state, "slavic_paganism", "western_christianity"))
	await _assert_dialog_on_screen(shell)
	_option(shell, 1).emit_signal("pressed")
	assert_null(shell._war_dialog)
	assert_eq(state.get_player_religion().prestige, 100 - CoalitionManager.LEAVE_PRESTIGE_LOSS)

func _coalition_against_slavs(state: Node) -> void:
	var coalition := Coalition.new()
	coalition.target_id = "slavic_paganism"
	coalition.convener_id = "coptic_christianity"
	coalition.members = ["coptic_christianity", "eastern_christianity"]
	state.active_coalitions.append(coalition)

# Kto jest i sojusznikiem, i członkiem koalicji, dostaje jedno wezwanie, a odmowa ma oba skutki.
func test_a_call_to_an_allied_coalition_member_names_both_penalties() -> void:
	var state := _state("eastern_christianity")
	state.get_player_religion().prestige = 100
	_coalition_against_slavs(state)
	_support_call(state)
	var shell := await _shell(state)
	assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text, "Odmowa zrywa sojusz: −10 prestiżu")
	assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text,
		"wyjście z koalicji przeciw: %s, −10 prestiżu" % state.get_religion("slavic_paganism").display_name)
	assert_false(shell._war_dialog.get_node("%BodyLabel").text.contains("tylko bronić"), "koalicja wspiera też zdobywanie")
	await _assert_dialog_on_screen(shell)
	_option(shell, 1).emit_signal("pressed")
	assert_null(shell._war_dialog)
	assert_eq(state.get_player_religion().prestige, 80)

func test_a_tired_player_sees_why_only_refusal_is_left() -> void:
	var state := _state("eastern_christianity")
	_support_call(state)
	state.get_player_religion().war_weariness = 75.0
	var shell := await _shell(state)
	assert_true(_option(shell, 0).disabled)
	assert_false(_option(shell, 1).disabled)
	assert_true(shell._war_dialog.get_node("%BodyLabel").text.begins_with("Twoje zmęczenie wojną to 75"), "powód na początku")
	await _settle()
	assert_eq(shell.get_viewport().gui_get_focus_owner(), _option(shell, 1), "fokus na jedynym aktywnym przycisku")

func test_the_call_comes_after_peace_and_before_the_condemnation() -> void:
	var state := _state("eastern_christianity")
	_condemnation(state)
	_annexation_offer(state)
	_support_call(state)
	var shell := await _shell(state)
	for title: String in ["żąda ziem", "Wezwanie na pomoc", "Interdykt przeciw"]:
		assert_string_contains(shell._war_dialog.get_node("%TitleLabel").text, title)
		_option(shell, 1).emit_signal("pressed")
	assert_null(shell._war_dialog)
	assert_false(shell.is_end_turn_disabled())

# Wezwanie znika razem z wojną, której dotyczyło.
func test_an_outdated_call_opens_no_dialog() -> void:
	var state := _state("eastern_christianity")
	var war := _support_call(state)
	WarManager.new().conclude_peace(war, {}, state)
	var shell := await _shell(state)
	assert_null(shell._war_dialog)
	assert_false(shell.is_end_turn_disabled())

# === Spec 23 etap 7b: zaproszenie do koalicji ===

# Koptowie, Zachód i gracz (Bizancjum) mają napięcie 60 ze Słowianami, którzy napadli Koptów.
func _coalition_invite(state: Node) -> War:
	var dm := DiplomacyManager.new()
	for id: String in ["coptic_christianity", "western_christianity", "eastern_christianity"]:
		dm.get_or_create_relation(state, id, "slavic_paganism").military_tension = 60.0
	state.get_religion("coptic_christianity").prestige = 100
	var war := War.new()
	war.attacker_id = "slavic_paganism"
	war.defender_id = "coptic_christianity"
	war.state = "BATTLING"
	state.active_wars.append(war)
	assert_true(CoalitionManager.new().convene(state, "coptic_christianity", "slavic_paganism"))
	return war

func test_joining_or_refusing_a_coalition() -> void:
	for joins: bool in [true, false]:
		var state := _state("eastern_christianity")
		var war := _coalition_invite(state)
		var before: int = state.get_player_religion().prestige
		var shell := await _shell(state)
		assert_eq(shell._war_dialog.get_node("%TitleLabel").text,
			"Koalicja przeciw: " + state.get_religion("slavic_paganism").display_name)
		for part: String in ["Zwołuje: " + state.get_religion("coptic_christianity").display_name,
				state.get_religion("western_christianity").display_name, "Powód: cel prowadzi wojnę",
				"30% siły (15%", "za każdą wojnę",
				"w której od razu pomożesz: %s." % state.get_religion("coptic_christianity").display_name, "Odmowa teraz nic nie kosztuje", "−10 prestiżu"]:
			assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text, part)
		assert_false(shell._war_dialog.get_node("%BodyLabel").text.contains("pomogą Ci"))
		assert_eq(_option(shell, 0).text, "Dołącz")
		assert_eq(_option(shell, 1).text, "Odmów")
		assert_true(shell.is_end_turn_disabled())
		await _assert_dialog_on_screen(shell)
		_option(shell, 0 if joins else 1).emit_signal("pressed")
		assert_null(shell._war_dialog)
		assert_false(shell.is_end_turn_disabled())
		assert_eq(state.get_player_religion().prestige, before)
		var coalition := CoalitionManager.new().find_against(state, "slavic_paganism")
		assert_eq("eastern_christianity" in coalition.members, joins)
		assert_eq(war.is_supported_by("eastern_christianity"), joins)

func test_an_invitation_tells_a_player_at_war_who_will_help() -> void:
	var state := _state("eastern_christianity")
	var own_war := War.new()
	own_war.attacker_id = "slavic_paganism"
	own_war.defender_id = "eastern_christianity"
	own_war.state = "BATTLING"
	state.active_wars.append(own_war)
	_coalition_invite(state)
	state.get_religion("coptic_christianity").war_weariness = SupportManager.WEARINESS_LIMIT	# ten nie pomoże
	var shell := await _shell(state)
	assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text,
		"Walczysz już z celem, więc od razu pomogą Ci: %s." % state.get_religion("western_christianity").display_name)
	await _assert_dialog_on_screen(shell)
	_option(shell, 0).emit_signal("pressed")
	assert_eq(SupportManager.new().supporters(own_war, "eastern_christianity"), ["western_christianity"] as Array[String])

# Bizancjum i Koptowie mają napięcie 60 ze Słowianami; poza graczem (Bizancjum) nikt chętny.
func _only_the_player_is_willing(state: Node) -> void:
	var dm := DiplomacyManager.new()
	for id: String in ["coptic_christianity", "eastern_christianity"]:
		dm.get_or_create_relation(state, id, "slavic_paganism").military_tension = 60.0
	state.get_religion("coptic_christianity").prestige = 100
	assert_true(CoalitionManager.new().convene(state, "coptic_christianity", "slavic_paganism"))

func test_an_invitation_gives_its_reason_and_says_that_all_depends_on_the_player() -> void:
	for reason: String in ["annexation", "condemned"]:
		var state := _state("eastern_christianity")
		if reason == "annexation":
			state.get_religion("slavic_paganism").offensive_annexation_turn = state.current_turn
		else:
			state.get_religion("slavic_paganism").condemned_until = state.current_turn + 5
		_only_the_player_is_willing(state)
		var shell := await _shell(state)
		var body: String = shell._war_dialog.get_node("%BodyLabel").text
		assert_string_contains(body, "Powód: cel %s." % DiplomacyTexts.COALITION_REASONS[reason])
		assert_string_contains(body, "Zwołuje: %s. Bez Twojej zgody koalicja nie powstanie."
			% state.get_religion("coptic_christianity").display_name)
		assert_false(body.contains("Członkowie:"))
		assert_string_contains(body, "a napięcie z celem wzrośnie najwyżej o %d." % int(SupportManager.TENSION_INCREASE))
		await _assert_dialog_on_screen(shell)

# Zapraszają Koptowie, ale koalicję zwołał przed odpowiedzią zmęczony Zachód, który walczy z celem.
func test_an_invitation_names_who_really_convened() -> void:
	var state := _state("eastern_christianity")
	state.get_religion("slavic_paganism").condemned_until = state.current_turn + 5
	_only_the_player_is_willing(state)
	var west: Religion = state.get_religion("western_christianity")
	west.prestige = 100
	west.war_weariness = SupportManager.WEARINESS_LIMIT
	DiplomacyManager.new().get_or_create_relation(state, west.id, "slavic_paganism").military_tension = 60.0
	var war := War.new()
	war.attacker_id = "slavic_paganism"
	war.defender_id = west.id
	war.state = "BATTLING"
	state.active_wars.append(war)
	assert_true(CoalitionManager.new().convene(state, west.id, "slavic_paganism"))
	var shell := await _shell(state)
	assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text, "Zwołuje: %s. Członkowie: %s, %s." % [
		west.display_name, west.display_name, state.get_religion("coptic_christianity").display_name])

# Wszystkie decyzje naraz: każda się pokazuje i żadna nie blokuje następnej.
func test_all_kinds_of_decisions_come_one_after_another() -> void:
	var state := _proposal_state()
	for religion: Religion in state.all_religions():
		religion.war_weariness = 0.0
	_condemnation(state)
	_annexation_offer(state)
	_support_call(state)
	_coalition_invite(state)
	assert_true(ProposalManager.new().submit(state, "council", "coptic_christianity", "eastern_christianity", "A"))
	_defeat(state)
	var shell := await _shell(state)
	for title: String in ["Klęska w wojnie", "żąda ziem", "Wezwanie na pomoc", "Interdykt przeciw", "Koalicja przeciw",
			"Zaproszenie na sobór"]:
		assert_not_null(shell._war_dialog, title)
		if shell._war_dialog == null:
			return
		assert_string_contains(shell._war_dialog.get_node("%TitleLabel").text, title)
		assert_true(shell.is_end_turn_disabled())
		_option(shell, 1).emit_signal("pressed")
	assert_null(shell._war_dialog)
	assert_false(shell.is_end_turn_disabled())

func test_an_outdated_invite_opens_no_dialog() -> void:
	var state := _state("eastern_christianity")
	_coalition_invite(state)
	DiplomacyManager.new().get_or_create_relation(state, "eastern_christianity", "slavic_paganism").military_tension = 0.0
	var shell := await _shell(state)
	assert_null(shell._war_dialog)
	assert_false(shell.is_end_turn_disabled())

# Biały pokój w okienku przed zaproszeniem kończy jedyny powód działającej już koalicji.
func test_peace_that_removes_the_reason_leaves_no_invite_dialog() -> void:
	var state := _state("eastern_christianity")
	var dm := DiplomacyManager.new()
	for id: String in ["coptic_christianity", "western_christianity", "eastern_christianity"]:
		dm.get_or_create_relation(state, id, "slavic_paganism").military_tension = 100.0
	state.get_religion("coptic_christianity").prestige = 100
	var war := War.new()
	war.attacker_id = "slavic_paganism"
	war.defender_id = "eastern_christianity"
	war.state = "BATTLING"
	state.active_wars.append(war)
	var offer := PeaceOffer.new()
	offer.war = war
	offer.from_id = war.attacker_id
	state.pending_peace_offers.append(offer)
	var cm := CoalitionManager.new()
	assert_true(cm.convene(state, "coptic_christianity", "slavic_paganism"))
	var shell := await _shell(state)
	_option(shell, 0).emit_signal("pressed")
	assert_eq(war.state, "ENDED")
	assert_not_null(cm.find_against(state, "slavic_paganism"))
	assert_null(shell._war_dialog)
	assert_false(shell.is_end_turn_disabled())

func test_an_open_proposal_closes_when_the_game_is_decided() -> void:
	var state := _proposal_state()
	assert_true(ProposalManager.new().submit(state, "alliance", "coptic_christianity", "eastern_christianity"))
	var shell := await _shell(state)
	assert_not_null(shell._war_dialog)
	state.game_outcome = GameOutcome.new()
	shell.refresh()
	assert_null(shell._war_dialog)
	assert_true(shell.is_end_turn_disabled())
	assert_false(DiplomacyManager.new().get_or_create_relation(state, "coptic_christianity", "eastern_christianity").alliance_active)

# Dołączenie, które od razu włącza pomoc w trwającej wojnie, uprzedza o stratach i wzroście.
func test_a_coalition_invite_warns_about_losses_only_when_help_starts() -> void:
	for at_war: bool in [true, false]:
		var state := _state("eastern_christianity")
		var war := _coalition_invite(state)
		if not at_war:	# zostaje powód „niedawna aneksja”, ale nie ma wojny, w której można pomóc
			state.active_wars.erase(war)
			state.get_religion("slavic_paganism").offensive_annexation_turn = state.current_turn
		var shell := await _shell(state)
		var body: String = shell._war_dialog.get_node("%BodyLabel").text
		var warning := "Pomagając, stracisz w bitwach wiernych"
		assert_eq(body.contains(warning), at_war, body)
		if at_war:
			var share := SupportManager.new().share(war, "eastern_christianity", state)
			var loss := LandManager.SIDE_LOSS_RATE * share * 100.0
			assert_string_contains(body, "%s: do %s najludniejszej prowincji po przegranej i %s po wygranej, a Twoje prowincje przestaną rosnąć." % [
				warning, UIConstants.exact_percent(loss), UIConstants.exact_percent(loss * LandManager.WINNER_LOSS_FACTOR)])
		await _assert_dialog_on_screen(shell)

# Pomagający z daleka traci połowę tego co sąsiad.
func test_a_call_from_afar_gives_exact_percentages() -> void:
	var state := _state("eastern_christianity")
	_support_call(state)
	var war: War = state.active_wars[0]
	for province: Province in state.province_graph.provinces_with_owner("eastern_christianity"):
		province.owner = "western_christianity"
	state.province_graph.get_province("persepolis").owner = "eastern_christianity"
	assert_eq(SupportManager.new().share(war, "eastern_christianity", state), SupportManager.SHARE_WITHOUT_CONTACT)
	var shell := await _shell(state)
	assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text,
		"1,5% najludniejszej prowincji po przegranej, 0,75% po wygranej")
