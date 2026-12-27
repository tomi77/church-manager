extends GutTest

# Spec 23 etap 7b: koalicja w wojnach swoich członków z celem i sprzeczne role.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const SLAVS := "slavic_paganism"
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const COPTS := "coptic_christianity"
const ISLAM := "islam"
const ZORO := "zoroastrianism"
const ARABS := "arabian_paganism"

var wm := WarManager.new()
var dm := DiplomacyManager.new()
var cm := CoalitionManager.new()
var sm := SupportManager.new()

# Cel koalicji to Słowianie, potępieni interdyktem; napięcie 60 mają z nimi Bizancjum, Zachód i Koptowie.
func _state(player_id: String = ISLAM) -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in gs.all_religions():
		religion.prestige = 100
	gs.get_religion(SLAVS).condemned_until = 100
	for id: String in [EAST, WEST, COPTS]:
		dm.get_or_create_relation(gs, id, SLAVS).military_tension = 60.0
	return gs

func _convene(gs: Node) -> Coalition:
	assert_true(cm.convene(gs, EAST, SLAVS))
	return cm.find_against(gs, SLAVS)

func _sorted(ids: Array[String]) -> Array[String]:
	ids.sort()
	return ids

func test_the_coalition_supports_a_member_on_both_sides_of_a_war_with_the_target() -> void:
	for east_attacks: bool in [true, false]:
		var gs := _state()
		_convene(gs)
		var war := wm.declare_war(EAST if east_attacks else SLAVS, SLAVS if east_attacks else EAST, "border_dispute", gs)
		assert_not_null(war)
		assert_eq(_sorted(sm.supporters(war, EAST)), [COPTS, WEST] as Array[String])
		assert_eq(sm.supporters(war, SLAVS), [] as Array[String])

func test_the_coalition_stays_out_of_other_wars() -> void:
	var gs := _state()
	_convene(gs)
	var war := War.new()
	war.attacker_id = ISLAM
	war.defender_id = COPTS
	assert_eq(sm.callees(gs, war), [] as Array[Dictionary], "islam nie jest celem")

func test_a_running_war_gets_support_as_soon_as_the_coalition_forms() -> void:
	var gs := _state()
	var war := wm.declare_war(EAST, SLAVS, "border_dispute", gs)
	assert_eq(sm.supporters(war, EAST), [] as Array[String], "napastnikowi sojusz nie pomaga, a koalicji jeszcze nie ma")
	_convene(gs)
	assert_eq(_sorted(sm.supporters(war, EAST)), [COPTS, WEST] as Array[String])

# Koptowie nie byli wzywani do wojny z celem pierwszej koalicji, bo sami z nim walczyli i byli zmęczeni. Nowa
# koalicja przeciw komu innemu nie może ich teraz do tamtej wojny włączyć.
func test_a_new_coalition_starts_support_only_against_its_own_target() -> void:
	var gs := _state()
	_convene(gs)
	var own_war := War.new()
	own_war.attacker_id = SLAVS
	own_war.defender_id = COPTS
	own_war.state = "BATTLING"
	gs.active_wars.append(own_war)
	gs.get_religion(COPTS).war_weariness = SupportManager.WEARINESS_LIMIT
	var war := wm.declare_war(SLAVS, EAST, "border_dispute", gs)
	assert_eq(sm.supporters(war, EAST), [WEST] as Array[String])
	wm.conclude_peace(own_war, {}, gs)
	gs.get_religion(COPTS).war_weariness = 0.0
	gs.get_religion(ARABS).condemned_until = 100
	for id: String in [COPTS, ZORO]:
		dm.get_or_create_relation(gs, id, ARABS).military_tension = 60.0
	assert_true(cm.convene(gs, COPTS, ARABS))
	assert_eq(sm.supporters(war, EAST), [WEST] as Array[String])

func test_who_withdrew_from_the_war_does_not_come_back_with_the_coalition() -> void:
	var gs := _state()
	var war := wm.declare_war(EAST, SLAVS, "border_dispute", gs)
	war.withdrawn.append(WEST)
	_convene(gs)
	assert_eq(sm.supporters(war, EAST), [COPTS] as Array[String])

func test_refusing_a_call_means_leaving_the_coalition() -> void:
	var gs := _state()
	var coalition := _convene(gs)
	gs.get_religion(WEST).war_weariness = SupportManager.WEARINESS_LIMIT
	var war := wm.declare_war(SLAVS, EAST, "border_dispute", gs)
	assert_eq(sm.supporters(war, EAST), [COPTS] as Array[String])
	assert_eq(_sorted(coalition.members), [COPTS, EAST] as Array[String])
	assert_eq(gs.get_religion(WEST).prestige, 100 - CoalitionManager.LEAVE_PRESTIGE_LOSS)

func test_a_tired_member_at_war_with_the_target_is_not_called() -> void:
	for fights: bool in [true, false]:
		var gs := _state()
		var coalition := _convene(gs)
		if fights:
			var own_war := War.new()
			own_war.attacker_id = SLAVS
			own_war.defender_id = WEST
			own_war.state = "BATTLING"
			gs.active_wars.append(own_war)
		gs.get_religion(WEST).war_weariness = SupportManager.WEARINESS_LIMIT
		var war := wm.declare_war(SLAVS, EAST, "border_dispute", gs)
		assert_eq(sm.supporters(war, EAST), [COPTS] as Array[String])
		assert_eq(WEST in coalition.members, fights)
		assert_eq(gs.get_religion(WEST).prestige, 100 if fights else 100 - CoalitionManager.LEAVE_PRESTIGE_LOSS)

# Zmęczony walczy z celem, więc jako członek nie jest wzywany; jako sojusznik zaatakowanego musi odmówić.
func test_a_tired_member_at_war_with_the_target_refuses_only_as_an_ally() -> void:
	var gs := _state()
	dm.get_or_create_relation(gs, WEST, EAST).alliance_active = true
	var coalition := _convene(gs)
	var own_war := War.new()
	own_war.attacker_id = SLAVS
	own_war.defender_id = WEST
	own_war.state = "BATTLING"
	gs.active_wars.append(own_war)
	gs.get_religion(WEST).war_weariness = SupportManager.WEARINESS_LIMIT
	var war := wm.declare_war(SLAVS, EAST, "border_dispute", gs)
	assert_eq(sm.supporters(war, EAST), [COPTS] as Array[String])
	assert_false(dm.find_relation(gs, WEST, EAST).alliance_active)
	assert_eq(gs.get_religion(WEST).prestige, 100 - DiplomacyManager.BREAK_ALLIANCE_PRESTIGE_LOSS, "jedna kara")
	assert_has(coalition.members, WEST)

func test_a_tired_convener_gets_help_but_gives_none() -> void:
	var gs := _state()
	var wars: Array[War] = []
	for defender_id: String in [EAST, COPTS]:
		var war := War.new()
		war.attacker_id = SLAVS
		war.defender_id = defender_id
		war.state = "BATTLING"
		gs.active_wars.append(war)
		wars.append(war)
	gs.get_religion(EAST).war_weariness = SupportManager.WEARINESS_LIMIT
	_convene(gs)
	assert_eq(_sorted(sm.supporters(wars[0], EAST)), [COPTS, WEST] as Array[String])
	assert_eq(sm.supporters(wars[1], COPTS), [WEST] as Array[String])

func test_leaving_and_dissolution_end_the_support() -> void:
	for how: String in ["supporter", "supported", "dissolved"]:
		var gs := _state()
		_convene(gs)
		var war := wm.declare_war(SLAVS, EAST, "border_dispute", gs)
		match how:
			"supporter": assert_true(cm.leave(gs, WEST, SLAVS))
			"supported": assert_true(cm.leave(gs, EAST, SLAVS))
			"dissolved": cm._dissolve(gs, cm.find_against(gs, SLAVS))
		assert_eq(sm.supporters(war, EAST), ([COPTS] if how == "supporter" else []) as Array[String], how)

func test_an_ally_who_leaves_the_coalition_still_helps_as_an_ally() -> void:
	var gs := _state()
	dm.get_or_create_relation(gs, WEST, EAST).alliance_active = true
	_convene(gs)
	var war := wm.declare_war(SLAVS, EAST, "border_dispute", gs)
	assert_true(war.ally_supporters.has(WEST) and war.coalition_supporters.has(WEST))
	assert_true(cm.leave(gs, WEST, SLAVS))
	assert_eq(_sorted(sm.supporters(war, EAST)), [COPTS, WEST] as Array[String])
	assert_false(war.coalition_supporters.has(WEST))

# Zapowiedź w okienkach ma zgadzać się z tym, co się stanie.
func test_lost_support_names_the_wars_that_leaving_really_ends() -> void:
	for allied: bool in [true, false]:
		var gs := _state()
		dm.get_or_create_relation(gs, WEST, EAST).alliance_active = allied
		_convene(gs)
		var war := wm.declare_war(SLAVS, EAST, "border_dispute", gs)
		assert_eq(sm.lost_support(gs, WEST, EAST, ""), [] as Array[War], "zostaje rola członka")
		assert_eq(sm.lost_support(gs, WEST, "", SLAVS), ([] if allied else [war]) as Array[War])
		assert_eq(sm.lost_support(gs, WEST, EAST, SLAVS), [war] as Array[War])

# === Gracz jako członek ===

func test_a_member_player_is_called_and_the_call_follows_its_roles() -> void:
	var gs := _state(WEST)
	dm.get_or_create_relation(gs, WEST, EAST).alliance_active = true
	var coalition := _convene(gs)
	coalition.members.append(WEST)
	var war := wm.declare_war(SLAVS, EAST, "border_dispute", gs)
	assert_eq(gs.pending_support_calls.size(), 1, "jedno wezwanie na obie role")
	var offer: Dictionary = gs.pending_support_calls[0]
	assert_true(offer["as_ally"] and offer["as_member"])
	assert_true(dm.break_alliance(gs, EAST, WEST))
	assert_true(sm.is_call_valid(gs, offer), "zostaje rola członka")
	cm._dissolve(gs, coalition)
	assert_false(sm.is_call_valid(gs, offer), "żadna rola nie została")
	assert_eq(gs.pending_support_calls.size(), 0)
	assert_eq(sm.supporters(war, EAST), [] as Array[String])

func test_a_refusal_in_both_roles_has_both_penalties() -> void:
	var gs := _state(WEST)
	dm.get_or_create_relation(gs, WEST, EAST).alliance_active = true
	var coalition := _convene(gs)
	coalition.members.append(WEST)
	wm.declare_war(SLAVS, EAST, "border_dispute", gs)
	assert_true(sm.answer(gs, gs.pending_support_calls[0], false))
	assert_eq(gs.get_religion(WEST).prestige,
		100 - DiplomacyManager.BREAK_ALLIANCE_PRESTIGE_LOSS - CoalitionManager.LEAVE_PRESTIGE_LOSS)
	assert_false(dm.find_relation(gs, WEST, EAST).alliance_active)
	assert_does_not_have(coalition.members, WEST)

# === Sprzeczne role ===

func test_who_helps_a_members_enemy_is_not_invited() -> void:
	for copts_help: bool in [true, false]:
		var gs := _state()
		var war := War.new()
		war.attacker_id = ISLAM
		war.defender_id = EAST if copts_help else COPTS
		war.state = "BATTLING"
		gs.active_wars.append(war)
		sm.add(gs, war, COPTS if copts_help else EAST, ISLAM, false)
		assert_eq(cm.willing(gs, EAST, SLAVS), [WEST] as Array[String])

# Kto działa przeciw religii, nie może zostać jej sojusznikiem, wasalem ani patronem.
func test_opponents_make_no_bonds() -> void:
	for how: String in ["coalition", "support"]:
		var gs := _state()
		if how == "coalition":
			_convene(gs)
		else:
			var war := War.new()
			war.attacker_id = SLAVS
			war.defender_id = EAST
			gs.active_wars.append(war)
			sm.add(gs, war, COPTS, EAST, true)
		for pair: Array in [[COPTS, SLAVS], [SLAVS, COPTS]]:
			assert_true(sm.are_opposed(gs, pair[0], pair[1]), how)
			assert_eq(dm.alliance_block_reason(gs, pair[0], pair[1]), "opposed", how)
			assert_eq(dm.suzerainty_block_reason(gs, pair[0], pair[1]), "opposed", how)
			assert_eq(DiplomacyTexts.alliance(gs, pair[0], pair[1]), DiplomacyTexts.COMMON["opposed"])
		assert_false(sm.are_opposed(gs, COPTS, EAST), "po tej samej stronie")

# Cel nie należy do koalicji przeciw sobie, a uczestnik wojny nie jest w niej wspierającym.
func test_roles_never_overlap() -> void:
	var gs := _state()
	var coalition := _convene(gs)
	assert_does_not_have(coalition.members, SLAVS)
	var first := wm.declare_war(EAST, SLAVS, "border_dispute", gs)
	var second := War.new()
	second.attacker_id = SLAVS
	second.defender_id = COPTS
	gs.active_wars.append(second)
	sm.start_coalition_support(gs, coalition)
	assert_eq(_sorted(sm.supporters(first, EAST)), [COPTS, WEST] as Array[String], "drugi walczący też pomaga")
	assert_eq(_sorted(sm.supporters(second, COPTS)), [EAST, WEST] as Array[String])
	for war: War in [first, second]:
		assert_false(war.is_supported_by(SLAVS))
