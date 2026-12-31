extends GutTest

const ConflictSectionScene := preload("res://scenes/ui/world/ConflictSection.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const WarScript := preload("res://scripts/engine/War.gd")
const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const InputGuard := preload("res://tests/ui/input_guard.gd")
const OldStart := preload("res://tests/old_start.gd")

func _make_state() -> Node:
	var gs: Node = GameStateScript.new()
	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("islam", religions, graph)
	return gs

func _instance(state: Node) -> ConflictSection:
	var s: ConflictSection = ConflictSectionScene.instantiate()
	add_child_autofree(s)
	await get_tree().process_frame
	s.bind_state(state)
	return s

func test_invisible_when_no_wars():
	var state := _make_state()
	add_child_autofree(state)
	var s := await _instance(state)
	assert_false(s.visible)

func test_visible_when_player_has_war():
	var state := _make_state()
	add_child_autofree(state)
	var war: War = WarScript.new()
	war.attacker_id = "islam"
	war.defender_id = "zoroastrianism"
	war.state = "BATTLING"
	state.active_wars.append(war)
	var s := await _instance(state)
	assert_true(s.visible)

func test_lists_only_player_wars():
	var state := _make_state()
	add_child_autofree(state)
	var w1: War = WarScript.new()
	w1.attacker_id = "islam"
	w1.defender_id = "zoroastrianism"
	w1.state = "BATTLING"
	var w2: War = WarScript.new()
	w2.attacker_id = "western_christianity"
	w2.defender_id = "eastern_christianity"
	w2.state = "BATTLING"
	state.active_wars.append(w1)
	state.active_wars.append(w2)
	var s := await _instance(state)
	assert_eq(s.get_node("%ListVBox").get_child_count(), 1)

func test_ended_wars_excluded():
	var state := _make_state()
	add_child_autofree(state)
	var war: War = WarScript.new()
	war.attacker_id = "islam"
	war.defender_id = "zoroastrianism"
	war.state = "ENDED"
	state.active_wars.append(war)
	var s := await _instance(state)
	assert_false(s.visible)

func test_peace_council_button_disabled_when_low_prestige():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 10
	var war: War = WarScript.new()
	war.attacker_id = "islam"
	war.defender_id = "zoroastrianism"
	war.state = "BATTLING"
	state.active_wars.append(war)
	var s := await _instance(state)
	var row: VBoxContainer = s.get_node("%ListVBox").get_child(0)
	var btn: Button = row.get_child(1).get_child(0)
	assert_true(btn.disabled)

func test_peace_council_button_enabled_when_prestige_sufficient():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 100
	var war: War = WarScript.new()
	war.attacker_id = "islam"
	war.defender_id = "zoroastrianism"
	war.state = "BATTLING"
	state.active_wars.append(war)
	var s := await _instance(state)
	var row: VBoxContainer = s.get_node("%ListVBox").get_child(0)
	var btn: Button = row.get_child(1).get_child(0)
	assert_false(btn.disabled)

func test_peace_council_emits_state_changed():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 100
	state.get_player_religion().war_weariness = 60.0
	var war: War = WarScript.new()
	war.attacker_id = "islam"
	war.defender_id = "zoroastrianism"
	war.state = "BATTLING"
	state.active_wars.append(war)
	var s := await _instance(state)
	watch_signals(s)
	var row: VBoxContainer = s.get_node("%ListVBox").get_child(0)
	var btn: Button = row.get_child(1).get_child(0)
	btn.emit_signal("pressed")
	assert_signal_emitted(s, "state_changed")

# === Spec 23 etap 3: pokój ===

func _war(state: Node, attacker_id: String = "islam", defender_id: String = "zoroastrianism") -> War:
	var war: War = WarScript.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	war.casus_belli = "border_dispute"
	war.state = "BATTLING"
	state.active_wars.append(war)
	return war

# 0 = Sobór Pokojowy, 1 = biały pokój, 2 = pokój z aneksją
func _button(s: ConflictSection, index: int) -> Button:
	return _row(s).get_child(1).get_child(index)

func _row(s: ConflictSection) -> VBoxContainer:
	return s.get_node("%ListVBox").get_child(0)

func _details(s: ConflictSection) -> String:
	return _row(s).get_child(0).get_node("Details").text

func test_peace_refusals_are_visible_text():
	var state := _make_state()
	add_child_autofree(state)
	_war(state)
	var s := await _instance(state)
	assert_eq(_row(s).get_child(1).get_child_count(), 3)
	assert_eq(_button(s, 1).text, "Biały pokój")
	assert_true(_button(s, 1).disabled)
	assert_true(_button(s, 2).disabled)
	assert_string_contains(_details(s), "Biały pokój: odmówią, dopóki ich zmęczenie nie przekroczy 40.")
	assert_string_contains(_details(s), "Pokój z aneksją: najpierw zdobądź prowincję")
	assert_string_contains(_row(s).get_child(0).get_child(0).text, "Spór graniczny")

func test_annexation_button_takes_the_occupied_province():
	var state := _make_state()
	add_child_autofree(state)
	var war := _war(state)
	war.contested_provinces = ["persja"]
	state.get_religion("zoroastrianism").war_weariness = 61.0
	var s := await _instance(state)
	assert_string_contains(_details(s), "Okupujesz: Persja")
	watch_signals(s)
	_button(s, 2).emit_signal("pressed")
	assert_eq(state.province_graph.get_province("persja").owner, "islam")
	assert_signal_emitted(s, "state_changed")
	assert_false(s.visible)

func test_white_peace_button_ends_the_war_without_annexation():
	var state := _make_state()
	add_child_autofree(state)
	var war := _war(state)
	war.contested_provinces = ["persja"]
	state.get_religion("zoroastrianism").war_weariness = 41.0
	var s := await _instance(state)
	assert_true(_button(s, 2).disabled)
	_button(s, 1).emit_signal("pressed")
	assert_eq(state.active_wars.size(), 0)
	assert_eq(state.province_graph.get_province("persja").owner, "zoroastrianism")

func test_defender_annexes_what_it_occupies():
	var state := _make_state()
	add_child_autofree(state)
	var war := _war(state, "zoroastrianism", "islam")
	var s := await _instance(state)
	assert_eq(_button(s, 2).text, "Pokój z aneksją")
	assert_true(_button(s, 2).disabled)
	assert_string_contains(_details(s), "Pokój z aneksją: najpierw zdobądź prowincję (mapa → Kontratakuj).")
	war.counter_provinces = ["persja"]
	state.get_religion("zoroastrianism").war_weariness = 61.0
	s.refresh()
	await get_tree().process_frame
	assert_string_contains(_details(s), "Okupujesz: Persja")
	_button(s, 2).emit_signal("pressed")
	assert_eq(state.province_graph.get_province("persja").owner, "islam")

func test_own_occupied_land_is_named_with_the_way_out():
	for player_attacks: bool in [true, false]:
		var state := _make_state()
		OldStart.apply(state)
		add_child_autofree(state)
		var war := _war(state) if player_attacks else _war(state, "zoroastrianism", "islam")
		war.taken_by("zoroastrianism").append("mezopotamia")
		var s := await _instance(state)
		assert_string_contains(_details(s), "Okupują Twoje: Mezopotamia. Dopóki trwa okupacja, możesz je odbijać z mapy.")
		assert_false(_details(s).contains("Okupujesz"))
		assert_true(_button(s, 2).disabled, "cudzej okupacji nie da się zaanektować")
		assert_string_contains(_details(s), "Pokój z aneksją: najpierw odbij własne prowincje.")

func test_nobody_is_told_to_recapture_when_it_is_too_late():
	for defeated: bool in [true, false]:
		var state := _make_state()
		OldStart.apply(state)
		add_child_autofree(state)
		var war := _war(state, "zoroastrianism", "islam")
		war.contested_provinces = ["mezopotamia"]
		war.resting_until = {"islam": state.current_turn + 2, "zoroastrianism": state.current_turn + 1}
		if defeated:
			state.get_player_religion().defeated_at_turn = 1
		else:
			state.game_outcome = GameOutcome.new()
		var s := await _instance(state)
		assert_string_contains(_details(s), "Okupują Twoje: Mezopotamia.")
		var details := _details(s).to_lower()
		assert_false(details.contains("odbić") or details.contains("odbij"), _details(s))
		assert_false(details.contains("po wygranej"), _details(s))

func test_battles_and_rest_are_shown_for_the_right_side():
	for player_attacks: bool in [true, false]:
		var state := _make_state()
		add_child_autofree(state)
		var war := _war(state) if player_attacks else _war(state, "zoroastrianism", "islam")
		war.battles_won = 3 if player_attacks else 1
		war.battles_lost = 1 if player_attacks else 3
		war.resting_until = {"islam": state.current_turn + 2, "zoroastrianism": state.current_turn + 1}
		var s := await _instance(state)
		assert_string_contains(_details(s), "Bitwy wygrane: Ty 3, oni 1 ")
		assert_string_contains(_details(s), "Umacniasz się po wygranej jeszcze przez 2 tury.")
		assert_string_contains(_details(s), "Oni się umacniają po wygranej jeszcze przez 1 turę.")
		state.current_turn += 2
		s.refresh()
		await get_tree().process_frame
		assert_false(_details(s).contains("po wygranej"))

# Wojna, w której każdy z trzech przycisków pokoju jest aktywny.
func _open_war_state() -> Node:
	var state := _make_state()
	add_child_autofree(state)
	var war := _war(state)
	war.contested_provinces = ["persja"]
	state.get_religion("zoroastrianism").war_weariness = 61.0
	state.get_player_religion().prestige = 100
	return state

func _assert_nobody_can_act(state: Node, s: ConflictSection) -> void:
	for i in [1, 2, 3]:
		assert_true(_button(s, i - 1).disabled, "zablokowany: %d" % i)
		_button(s, i - 1).emit_signal("pressed")
	assert_eq(state.active_wars.size(), 1)
	assert_eq(state.get_player_religion().prestige, 100)

func test_defeated_player_cannot_decide_about_war():
	var state := _open_war_state()
	var s := await _instance(state)
	for i in [1, 2, 3]:
		assert_false(_button(s, i - 1).disabled, "przed klęską: %d" % i)
	state.get_player_religion().defeated_at_turn = 1
	s.refresh()
	await get_tree().process_frame
	assert_string_contains(_details(s), "Twoja religia została pokonana")
	_assert_nobody_can_act(state, s)

func test_nobody_decides_about_war_after_the_game_is_over():
	var state := _open_war_state()
	state.game_outcome = GameOutcome.new()
	var s := await _instance(state)
	assert_string_contains(_details(s), "Gra jest rozstrzygnięta.")
	_assert_nobody_can_act(state, s)

func test_unaffordable_council_reason_is_visible_text():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 10
	_war(state)
	var s := await _instance(state)
	assert_string_contains(_details(s), "Szura pokojowa: potrzeba 25 prestiżu, masz 10.")

# === Dwuklik: prawdziwe kliknięcia przez GUI ===

func _settle() -> void:
	for i in range(4):
		await get_tree().process_frame

func _click_at(viewport: Viewport, position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	viewport.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		viewport.push_input(event, true)
	await _settle()

# Powłoka w oknie 1280x720, otwarta na zakładce Świat.
func _world_shell(state: Node) -> MainShell:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.disable_3d = true
	add_child_autofree(viewport)
	var shell: MainShell = MainShellScene.instantiate()
	shell.state = state
	viewport.add_child(shell)
	shell.bind_state(state)
	shell.set_current_tab("world")
	await _settle()
	return shell

func test_double_click_on_the_council_costs_one_council():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 100
	_war(state)
	var shell := await _world_shell(state)
	var viewport := shell.get_viewport()
	var s: ConflictSection = shell.find_child("ConflictSection", true, false)
	var council: Button = _button(s, 0)
	var position := council.get_global_transform() * (council.size * 0.5)
	# Każde odświeżenie listy udaje, że trwało dłużej niż blokada: musi zostać ustawiona jeszcze raz, po ostatnim.
	var during_refresh: Array[int] = []
	var outlast_guard := func(_new_row: Node) -> void:
		during_refresh.append(s._guard_until_msec)
		s._guard_until_msec = 0
	var list: Node = s.get_node("%ListVBox")
	list.child_entered_tree.connect(outlast_guard)
	await _click_at(viewport, position)
	list.child_entered_tree.disconnect(outlast_guard)
	assert_eq(state.get_player_religion().prestige, 75)
	assert_gt(during_refresh.size(), 0)
	assert_gt(during_refresh.max(), 0, "blokada działa już w trakcie odświeżania")
	InputGuard.prolong(s)
	assert_true(_button(s, 0).get_global_rect().has_point(position),
		"test ma sens tylko, gdy pod kursorem jest nadal Sobór")
	await _click_at(viewport, position)
	assert_eq(state.get_player_religion().prestige, 75)

func test_title_tells_who_attacks():
	for attacking: bool in [true, false]:
		var state := _make_state()
		add_child_autofree(state)
		if attacking:
			_war(state)
		else:
			_war(state, "zoroastrianism", "islam")
		var s := await _instance(state)
		var title: String = _row(s).get_child(0).get_child(0).text
		assert_string_contains(title, "atakujesz" if attacking else "bronisz się")

func test_weariness_is_shown_for_the_right_side():
	var state := _make_state()
	add_child_autofree(state)
	_war(state)
	state.get_player_religion().war_weariness = 12.0
	state.get_religion("zoroastrianism").war_weariness = 34.0
	var s := await _instance(state)
	assert_string_contains(_details(s), "zmęczenie: Ty 12, oni 34")

func test_annexation_refusal_names_its_own_threshold():
	var state := _make_state()
	add_child_autofree(state)
	var war := _war(state)
	war.contested_provinces = ["persja"]
	var s := await _instance(state)
	assert_string_contains(_details(s), "Pokój z aneksją: odmówią, dopóki ich zmęczenie nie przekroczy 60.")

func test_council_label_shows_its_cost():
	var state := _make_state()
	add_child_autofree(state)
	_war(state)
	var s := await _instance(state)
	assert_eq(_button(s, 0).text, "Szura pokojowa (%d⚑)" % DiplomacyManager.PEACE_COUNCIL_PRESTIGE_COST)

# === Wiele wojen: lista się przewija, relacje zostają na ekranie ===

func _many_wars_state(count: int) -> Node:
	var state := _make_state()
	add_child_autofree(state)
	var others: Array = state.all_religions().filter(
		func(r: Religion) -> bool: return r.id != state.player_religion_id)
	for i in count:
		_war(state, "islam", others[i].id)
	return state

func _scroll(s: ConflictSection) -> ScrollContainer:
	return s.get_node("%ListVBox").get_parent() as ScrollContainer

func test_six_wars_leave_room_for_relations():
	var shell := await _world_shell(_many_wars_state(6))
	var rect: Rect2 = shell.find_child("RelationList", true, false).get_global_rect()
	assert_true(Rect2(0, 0, 1280, 720).encloses(rect), str(rect))
	assert_gte(720.0 - rect.position.y, 200.0)
	var scroll := _scroll(shell.find_child("ConflictSection", true, false))
	assert_not_null(scroll)
	if scroll == null:
		return
	assert_eq(scroll.horizontal_scroll_mode, ScrollContainer.SCROLL_MODE_DISABLED)
	assert_gt(scroll.get_v_scroll_bar().max_value, scroll.size.y, "jest co przewijać")

func test_one_war_takes_only_its_own_height():
	var shell := await _world_shell(_many_wars_state(1))
	var s: ConflictSection = shell.find_child("ConflictSection", true, false)
	var scroll := _scroll(s)
	assert_not_null(scroll)
	if scroll == null:
		return
	assert_eq(scroll.size.y, _row(s).size.y)

func test_refresh_keeps_the_scroll_position():
	var shell := await _world_shell(_many_wars_state(6))
	var s: ConflictSection = shell.find_child("ConflictSection", true, false)
	var scroll := _scroll(s)
	assert_not_null(scroll)
	if scroll == null:
		return
	scroll.scroll_vertical = 150
	await _settle()
	assert_eq(scroll.scroll_vertical, 150)
	shell.refresh()
	await _settle()
	assert_eq(scroll.scroll_vertical, 150)

func test_double_click_on_peace_does_not_end_the_next_war():
	var state := _make_state()
	add_child_autofree(state)
	_war(state)
	_war(state, "islam", "eastern_christianity")
	state.get_religion("zoroastrianism").war_weariness = 41.0
	state.get_religion("eastern_christianity").war_weariness = 41.0
	var shell := await _world_shell(state)
	var viewport := shell.get_viewport()
	var s: ConflictSection = shell.find_child("ConflictSection", true, false)
	var first: Button = _button(s, 1)
	var position := first.get_global_transform() * (first.size * 0.5)
	await _click_at(viewport, position)
	assert_eq(state.active_wars.size(), 1)
	var next: Button = _button(s, 1)
	assert_true(next.get_global_rect().has_point(position),
		"test ma sens tylko, gdy pod kursorem jest przycisk drugiej wojny")
	assert_false(next.disabled)
	var guard_until := s._guard_until_msec
	assert_lte(guard_until, Time.get_ticks_msec() + ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC)
	InputGuard.prolong(s)
	await _click_at(viewport, position)
	assert_eq(state.active_wars.size(), 1)
	s._guard_until_msec = guard_until
	while Time.get_ticks_msec() < guard_until:
		await get_tree().process_frame
	await _click_at(viewport, position)
	assert_eq(state.active_wars.size(), 0, "blokada po akcji mija")

# === Spec 23 etap 7b: wsparcie ===

func _supported_war(state: Node, attacker_id: String, defender_id: String) -> War:
	var war: War = WarScript.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	war.state = "BATTLING"
	state.active_wars.append(war)
	SupportManager.new().add(state, war, "coptic_christianity", defender_id, true)
	return war

func test_a_war_lists_the_supporters_of_both_sides():
	for player_defends: bool in [true, false]:
		var state := _make_state()
		add_child_autofree(state)
		_supported_war(state, "zoroastrianism" if player_defends else "islam", "islam" if player_defends else "zoroastrianism")
		var s := await _instance(state)
		var details: Label = s.get_node("%ListVBox").get_child(0).find_child("Details", true, false)
		assert_string_contains(details.text, ("Wspierają Cię: %s (tylko w walce o Twoje ziemie)." if player_defends
			else "Wspierają przeciwnika: %s (tylko w walce o jego ziemie).") % state.get_religion("coptic_christianity").display_name)

# Koalicja pomaga w każdej walce i po obu stronach, także gdy jej członek jest zarazem sojusznikiem obrońcy.
func test_coalition_supporters_are_listed_without_the_limit():
	for player_attacks: bool in [true, false]:
		for supports_player: bool in [true, false]:
			var state := _make_state()
			add_child_autofree(state)
			var war := _war(state) if player_attacks else _war(state, "zoroastrianism", "islam")
			var side_id := "islam" if supports_player else "zoroastrianism"
			var sm := SupportManager.new()
			sm.add(state, war, "coptic_christianity", side_id, false)
			if side_id == war.defender_id:
				sm.add(state, war, "coptic_christianity", side_id, true)
			var s := await _instance(state)
			var copts: String = state.get_religion("coptic_christianity").display_name
			assert_eq(_details(s).contains("Wspierają Cię: %s." % copts), supports_player)
			assert_eq(_details(s).contains("Wspierają przeciwnika: %s." % copts), not supports_player)

# Napastnikowi gracz pomaga tylko jako członek koalicji.
func test_a_war_the_player_only_supports_is_visible():
	for supports_defender: bool in [true, false]:
		var state := _make_state()
		add_child_autofree(state)
		var war := _supported_war(state, "slavic_paganism", "eastern_christianity")
		var side_id := war.defender_id if supports_defender else war.attacker_id
		SupportManager.new().add(state, war, "islam", side_id, supports_defender)
		var s := await _instance(state)
		assert_true(s.visible)
		var label: Label = s.get_node("%ListVBox").get_child(0)
		assert_string_contains(label.text, "Wspierasz w wojnie: %s (przeciwnik: %s)%s. +" % [
			state.get_religion(side_id).display_name, state.get_religion(war.other_side(side_id)).display_name,
			", tylko w walce o ziemie zaatakowanego" if supports_defender else ""])
