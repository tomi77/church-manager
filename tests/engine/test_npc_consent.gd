extends GutTest

# Spec 23 etap 6a: zgoda NPC, koszt i kontakt, sobór, misjonarze.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const ISLAM := "islam"
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const COPTS := "coptic_christianity"
const ARABS := "arabian_paganism"
const ZORO := "zoroastrianism"

var dm := DiplomacyManager.new()

# Osie wszędzie 50 i 1000 prestiżu; relacje ustawia test.
func _state(player_id: String = ISLAM) -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in gs.all_religions():
		religion.prestige = 1000
		religion.axes = {"A": 50.0, "B": 50.0, "C": 50.0, "D": 50.0}
	return gs

func _rel(gs: Node, a: String, b: String, trust: float, tension: float = 0.0) -> RelationState:
	var rel := dm.get_or_create_relation(gs, a, b)
	rel.theological_trust = trust
	rel.military_tension = tension
	return rel

func _prestige(gs: Node, id: String) -> int:
	return gs.get_religion(id).prestige

func _add_war(gs: Node, attacker_id: String, defender_id: String) -> War:
	var war := War.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	gs.active_wars.append(war)
	return war

# === Kontakt i koszt ===

func test_twelve_of_the_starting_pairs_have_contact() -> void:
	var gs := _state()
	var religions: Array = gs.all_religions()
	var by_border := 0
	var by_one_province: Array[Array] = []
	for i in religions.size():
		for j in range(i + 1, religions.size()):
			var a: String = religions[i].id
			var b: String = religions[j].id
			assert_eq(dm.has_contact(gs, a, b), dm.has_contact(gs, b, a), "%s, %s" % [a, b])
			if WarManager.new().shares_border(a, b, gs):
				assert_true(dm.has_contact(gs, a, b))
				by_border += 1
			elif dm.has_contact(gs, a, b):
				by_one_province.append(dm._pair_key(a, b))
	assert_eq(by_border, 9)
	assert_eq(by_one_province, [[COPTS, ISLAM], [ARABS, EAST], [ARABS, ZORO]] as Array[Array])

func test_cost_combines_hierarchy_and_missing_contact() -> void:
	var gs := _state()
	for row: Array in [[DoctrineEffects.HIGH - 1.0, EAST, 20, 30, 10], [DoctrineEffects.HIGH, EAST, 16, 24, 8],
			[DoctrineEffects.HIGH - 1.0, WEST, 30, 45, 15], [DoctrineEffects.HIGH, WEST, 24, 36, 12]]:
		gs.get_religion(ISLAM).axes["B"] = row[0]
		assert_eq(dm.action_cost(gs, DiplomacyManager.ALLIANCE_PRESTIGE_COST, ISLAM, row[1]), row[2], str(row))
		assert_eq(dm.action_cost(gs, DiplomacyManager.COUNCIL_PRESTIGE_COST, ISLAM, row[1]), row[3], str(row))
		assert_eq(dm.action_cost(gs, DiplomacyManager.MISSIONARIES_PRESTIGE_COST, ISLAM, row[1]), row[4], str(row))

# === Sojusz ===

func test_alliance_needs_trust_economy_or_a_common_enemy() -> void:
	# [zaufanie, ekonomia, napięcie islamu i Bizancjum z Koptami, powód]
	for row: Array in [[50.0, 0.0, 0.0, 0.0, ""], [49.9, 0.0, 0.0, 0.0, "closeness"],
			[0.0, 60.0, 0.0, 0.0, ""], [0.0, 59.9, 0.0, 0.0, "closeness"],
			[35.0, 0.0, 50.0, 50.0, ""], [34.9, 0.0, 50.0, 50.0, "closeness"],
			[35.0, 0.0, 49.9, 50.0, "closeness"], [35.0, 0.0, 50.0, 49.9, "closeness"]]:
		var gs := _state()
		_rel(gs, ISLAM, EAST, row[0]).economic_cooperation = row[1]
		_rel(gs, ISLAM, COPTS, 0.0, row[2])
		_rel(gs, EAST, COPTS, 0.0, row[3])
		assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), row[4], "gracz %s" % str(row))
		assert_eq(dm.alliance_block_reason(gs, EAST, ISLAM), row[4], "NPC %s" % str(row))

func test_a_defeated_religion_is_nobodys_common_enemy() -> void:
	var gs := _state()
	_rel(gs, ISLAM, COPTS, 0.0, 80.0)
	_rel(gs, EAST, COPTS, 0.0, 80.0)
	assert_eq(dm.common_enemy(gs, ISLAM, EAST), COPTS)
	gs.get_religion(COPTS).defeated_at_turn = 1
	assert_eq(dm.common_enemy(gs, ISLAM, EAST), "")

func test_checking_conditions_creates_no_third_party_relations() -> void:
	# Sprawdzanie warunków nie zakłada relacji z osobami trzecimi, więc nie zaczynają dryfować.
	var gs := _state()
	_rel(gs, ISLAM, EAST, 40.0)
	_rel(gs, COPTS, EAST, 40.1)
	var before: int = gs.relations.size()
	assert_eq(dm.common_enemy(gs, ISLAM, EAST), "")
	assert_false(dm.is_threatened(gs, COPTS, EAST))
	assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), "closeness")
	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "npc_threat")
	assert_eq(gs.relations.size(), before)

func test_alliance_gate_names_the_reason() -> void:
	var gs := _state()
	var rel := _rel(gs, ISLAM, EAST, 80.0, 49.9)
	assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), "")
	assert_eq(dm.alliance_block_reason(gs, ISLAM, ISLAM), "invalid")
	assert_eq(dm.alliance_block_reason(gs, ISLAM, "nobody"), "invalid")
	gs.get_religion(ISLAM).prestige = 19
	assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), "prestige")
	gs.get_religion(ISLAM).axes["C"] = 19.9
	gs.get_religion(EAST).axes["C"] = 60.1
	assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), "exclusivity")
	assert_eq(dm.alliance_block_reason(gs, EAST, ISLAM), "", "liczy się Ekskluzywizm proponującego")
	rel.military_tension = 50.0
	assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), "tension")
	_add_war(gs, EAST, ISLAM)
	assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), "at_war")
	rel.alliance_active = true
	assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), "allied")
	gs.get_religion(EAST).defeated_at_turn = 1
	assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), "target_defeated")
	assert_eq(dm.alliance_block_reason(gs, EAST, ISLAM), "game_over")
	gs.get_religion(EAST).defeated_at_turn = -1
	gs.game_outcome = GameOutcome.new()
	assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), "game_over")

func test_a_second_alliance_costs_nothing_because_it_is_refused() -> void:
	var gs := _state()
	_rel(gs, ISLAM, WEST, 80.0)
	assert_true(dm.declare_alliance(gs, ISLAM, WEST))
	assert_eq(_prestige(gs, ISLAM), 970, "bez kontaktu 30 zamiast 20")
	assert_false(dm.declare_alliance(gs, ISLAM, WEST))
	assert_false(dm.declare_alliance(gs, WEST, ISLAM))
	assert_eq(_prestige(gs, ISLAM), 970)
	assert_eq(_prestige(gs, WEST), 1000)

# === Wasalstwo ===

# Koptowie (3 prowincje) pod patronatem Bizancjum (8), zagrożeni przez Religie Arabskie.
func _threatened_copts(player_id: String) -> Node:
	var gs := _state(player_id)
	_rel(gs, COPTS, EAST, 40.1, 0.0)
	_rel(gs, COPTS, ARABS, 0.0, 70.0)
	return gs

func test_npc_accepts_a_patron_only_when_weaker_and_threatened() -> void:
	var gs := _threatened_copts(ISLAM)
	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "")
	var threat := _rel(gs, COPTS, ARABS, 0.0, 69.9)
	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "npc_threat")
	_rel(gs, COPTS, EAST, 40.1, 49.0)
	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "npc_threat", "patron sam nie jest zagrożeniem")
	var war := _add_war(gs, COPTS, ARABS)
	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "", "wojna z kimś innym wystarcza, także zaczepna")
	gs.active_wars.erase(war)
	threat.military_tension = 90.0
	gs.get_religion(ARABS).defeated_at_turn = 1
	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "npc_threat", "przegrana religia nie zagraża")

func test_npc_client_needs_a_patron_twice_as_big() -> void:
	var gs := _threatened_copts(ISLAM)
	var east: Array = gs.province_graph.provinces_with_owner(EAST)
	for i in 2:
		east[i].owner = WEST
	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "", "6 do 3")
	east[2].owner = WEST
	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "npc_advantage", "5 do 3")

func test_npc_patron_refuses_only_a_hostile_client() -> void:
	var gs := _threatened_copts(COPTS)
	var rel := _rel(gs, COPTS, EAST, 40.1, 49.9)
	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "")
	rel.military_tension = 50.0
	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "npc_tension")

func test_the_player_judges_its_own_interest() -> void:
	# Gracz jako klient: bez przewagi patrona i bez zagrożenia.
	var gs := _state(EAST)
	_rel(gs, EAST, COPTS, 40.1, 0.0)
	assert_eq(dm.suzerainty_block_reason(gs, EAST, COPTS), "")
	# Gracz jako patron: napięcie go nie wiąże.
	gs = _threatened_copts(EAST)
	_rel(gs, COPTS, EAST, 40.1, 90.0)
	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "")
	# Pokonany gracz tylko obserwuje, więc nikogo nie przyjmie.
	gs.get_religion(EAST).defeated_at_turn = 1
	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "target_defeated")

func test_suzerainty_gate_names_the_hard_reasons() -> void:
	var gs := _threatened_copts(ISLAM)
	assert_eq(dm.suzerainty_block_reason(gs, COPTS, COPTS), "invalid")
	_rel(gs, COPTS, EAST, 40.0)
	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "trust")
	gs.get_religion(COPTS).axes["A"] = 80.0
	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "dogmatism")
	_add_war(gs, EAST, COPTS)
	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "at_war")
	gs.get_religion(COPTS).suzerain_id = ISLAM
	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "has_patron")
	gs.game_outcome = GameOutcome.new()
	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "game_over")

func test_nobody_becomes_the_patron_of_its_own_patron() -> void:
	var gs := _threatened_copts(EAST)
	_rel(gs, EAST, ISLAM, 80.0)
	gs.get_religion(COPTS).suzerain_id = EAST
	assert_eq(dm.suzerainty_block_reason(gs, EAST, COPTS), "loop")
	gs.get_religion(ISLAM).suzerain_id = COPTS
	assert_eq(dm.suzerainty_block_reason(gs, EAST, ISLAM), "loop", "także przez pośrednika")
	assert_false(dm.recognize_suzerainty(gs, EAST, ISLAM))
	assert_eq(gs.get_religion(EAST).suzerain_id, "")

# Jedna reguła dla gracza, NPC i UI: kto ma patrona, sam nim nie zostanie.
func test_a_vassal_cannot_become_a_patron() -> void:
	for player_id: String in [EAST, COPTS, ISLAM]:
		var gs := _threatened_copts(player_id)
		assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "", player_id)
		gs.get_religion(EAST).suzerain_id = WEST
		assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "patron_is_vassal", player_id)
		assert_false(dm.recognize_suzerainty(gs, COPTS, EAST))

# W drugą stronę wolno: patron może sam uznać zwierzchnictwo i zachować swoich wasali.
func test_a_patron_can_still_become_a_vassal() -> void:
	var gs := _state(EAST)
	_rel(gs, EAST, WEST, 40.1)
	gs.get_religion(COPTS).suzerain_id = EAST
	assert_true(dm.recognize_suzerainty(gs, EAST, WEST))
	assert_eq(gs.get_religion(COPTS).suzerain_id, EAST)

func test_vassal_council_with_a_defeated_vassal_is_refused_but_release_works() -> void:
	var gs := _state()
	gs.get_religion(ISLAM).axes["B"] = 80.0
	gs.get_religion(COPTS).suzerain_id = ISLAM
	assert_eq(dm.vassal_council_block_reason(gs, ISLAM, COPTS), "")
	assert_eq(dm.vassal_council_block_reason(gs, ISLAM, EAST), "not_vassal")
	gs.get_religion(ISLAM).axes["B"] = DiplomacyManager.VASSAL_COUNCIL_HIERARCHIA_THRESHOLD
	assert_eq(dm.vassal_council_block_reason(gs, ISLAM, COPTS), "hierarchy")
	gs.get_religion(ISLAM).axes["B"] = 80.0
	var rel := dm.get_or_create_relation(gs, ISLAM, COPTS)
	rel.vassal_council_cooldown_until = gs.current_turn
	assert_eq(dm.vassal_council_block_reason(gs, ISLAM, COPTS), "cooldown")
	rel.vassal_council_cooldown_until = 0
	gs.get_religion(ISLAM).prestige = DiplomacyManager.VASSAL_COUNCIL_PRESTIGE_COST - 1
	assert_eq(dm.vassal_council_block_reason(gs, ISLAM, COPTS), "prestige")
	gs.get_religion(ISLAM).prestige = 1000
	gs.get_religion(COPTS).defeated_at_turn = 1
	assert_eq(dm.vassal_council_block_reason(gs, ISLAM, COPTS), "target_defeated")
	assert_false(dm.vassal_council(gs, ISLAM, COPTS, "A", 5.0))
	assert_eq(_prestige(gs, ISLAM), 1000)
	assert_true(dm.release_vassal(gs, ISLAM, COPTS))

# === Sobór ekumeniczny ===

# Islam zwołuje, Bizancjum różni się tylko osią A; jedna frakcja Bizancjum popiera dany kierunek na A.
func _council_state(gap: float, direction: int = 0) -> Node:
	var gs := _state()
	var east: Religion = gs.get_religion(EAST)
	east.axes["A"] = 50.0 + gap
	var faction := Faction.new()
	faction.influence = 1.0
	if direction != 0:
		faction.axis_preferences = [{"axis": "A", "direction": direction}]
	east.factions = [faction]
	_rel(gs, ISLAM, EAST, 40.1, 20.0)
	return gs

func test_council_moves_both_sides_toward_each_other() -> void:
	# [różnica, przesunięcie każdej strony]
	for row: Array in [[6.0, 3.0], [10.0, 5.0], [16.0, 8.0], [40.0, 8.0], [-10.0, -5.0], [-40.0, -8.0]]:
		var gs := _council_state(row[0])
		assert_true(dm.ecumenical_council(gs, ISLAM, EAST, "A"), str(row))
		assert_almost_eq(gs.get_religion(ISLAM).get_axis("A"), 50.0 + row[1], 0.001, str(row))
		assert_almost_eq(gs.get_religion(EAST).get_axis("A"), 50.0 + row[0] - row[1], 0.001, str(row))
	for gap: float in [0.0, 5.9, -5.9]:
		assert_eq(dm.council_block_reason(_council_state(gap), ISLAM, EAST, "A"), "axis_gap", str(gap))

func test_council_pays_first_and_rewards_both() -> void:
	var gs := _council_state(20.0)
	var rel := _rel(gs, ISLAM, EAST, 40.1, 20.0)
	gs.get_religion(ISLAM).prestige = DiplomacyManager.COUNCIL_PRESTIGE_COST - 1
	assert_eq(dm.council_block_reason(gs, ISLAM, EAST, "A"), "prestige", "nagroda nie opłaca soboru")
	assert_false(dm.ecumenical_council(gs, ISLAM, EAST, "A"))
	assert_eq(_prestige(gs, ISLAM), DiplomacyManager.COUNCIL_PRESTIGE_COST - 1)
	gs.get_religion(ISLAM).prestige = DiplomacyManager.COUNCIL_PRESTIGE_COST
	assert_true(dm.ecumenical_council(gs, ISLAM, EAST, "A"))
	assert_eq(_prestige(gs, ISLAM), 15)
	assert_eq(_prestige(gs, EAST), 1015)
	assert_almost_eq(rel.theological_trust, 55.1, 0.001)
	assert_almost_eq(rel.military_tension, 10.0, 0.001)

func test_council_repeats_for_the_pair_after_ten_turns() -> void:
	var gs := _council_state(60.0)
	gs.current_turn = 30
	assert_true(dm.ecumenical_council(gs, ISLAM, EAST, "A"))
	for row: Array in [[30, "repeat"], [39, "repeat"], [40, ""]]:
		gs.current_turn = row[0]
		assert_eq(dm.council_block_reason(gs, ISLAM, EAST), row[1], "tura %d" % row[0])
		assert_eq(dm.council_block_reason(gs, EAST, ISLAM), row[1], "druga strona, tura %d" % row[0])

func test_council_gate_names_the_reason() -> void:
	var gs := _council_state(20.0)
	var rel := _rel(gs, ISLAM, EAST, 40.1, 49.9)
	gs.get_religion(ISLAM).axes["C"] = 35.0
	assert_eq(dm.council_block_reason(gs, ISLAM, EAST, "A"), "")
	assert_eq(dm.council_block_reason(gs, ISLAM, EAST, "X"), "invalid")
	assert_false(dm.ecumenical_council(gs, ISLAM, EAST, ""))
	rel.military_tension = 50.0
	assert_eq(dm.council_block_reason(gs, ISLAM, EAST, "A"), "npc_tension")
	rel.theological_trust = 40.0
	assert_eq(dm.council_block_reason(gs, ISLAM, EAST, "A"), "trust")
	gs.get_religion(ISLAM).axes["C"] = 34.9
	assert_eq(dm.council_block_reason(gs, ISLAM, EAST, "A"), "syncretism")
	var war := _add_war(gs, EAST, ISLAM)
	assert_eq(dm.council_block_reason(gs, ISLAM, EAST, "A"), "at_war")
	gs.active_wars.erase(war)
	gs.get_religion(EAST).defeated_at_turn = 1
	assert_eq(dm.council_block_reason(gs, ISLAM, EAST, "A"), "target_defeated")

func test_npc_refuses_a_shift_against_its_factions() -> void:
	# Bizancjum ma A 70 i zeszłoby w dół.
	for row: Array in [[-1, ""], [0, ""], [1, "npc_axis"]]:
		var gs := _council_state(20.0, row[0])
		assert_eq(dm.council_block_reason(gs, ISLAM, EAST, "A"), row[1], str(row))
		assert_eq(dm.council_block_reason(gs, ISLAM, EAST), row[1], "bez osi %s" % str(row))
		# Gdy zwołuje NPC, a decyduje gracz, jego frakcje i napięcie do 85 włącznie nie są przeszkodą.
		gs.player_religion_id = EAST
		_rel(gs, ISLAM, EAST, 40.1, DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE)
		assert_eq(dm.council_block_reason(gs, ISLAM, EAST, "A"), "", "gracz %s" % str(row))
		_rel(gs, ISLAM, EAST, 40.1, DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE + 1.0)
		assert_eq(dm.council_block_reason(gs, ISLAM, EAST, "A"), "tension")

func test_another_axis_can_still_open_the_council() -> void:
	var gs := _council_state(20.0, 1)
	gs.get_religion(EAST).axes["D"] = 80.0
	assert_eq(dm.council_block_reason(gs, ISLAM, EAST, "A"), "npc_axis")
	assert_eq(dm.council_block_reason(gs, ISLAM, EAST), "")
	assert_false(dm.ecumenical_council(gs, ISLAM, EAST, "A"), "otwarta oś D nie otwiera osi A")
	assert_true(dm.ecumenical_council(gs, ISLAM, EAST, "D"))

# === Misjonarze ===

func _friendly_world() -> Node:
	var gs := _state()
	for religion: Religion in gs.all_religions():
		for other: Religion in gs.all_religions():
			if religion.id < other.id:
				_rel(gs, religion.id, other.id, 60.0)
	return gs

func test_missionaries_are_limited_per_pair_and_per_sender() -> void:
	var gs := _friendly_world()
	assert_true(dm.send_missionaries(gs, ISLAM, EAST))
	assert_eq(_prestige(gs, ISLAM), 990)
	assert_eq(dm.missionaries_block_reason(gs, ISLAM, EAST), "pair_active")
	assert_eq(dm.missionaries_block_reason(gs, EAST, ISLAM), "pair_active", "ta sama wymiana")
	assert_false(dm.send_missionaries(gs, ISLAM, EAST))
	assert_eq(_prestige(gs, ISLAM), 990)
	assert_true(dm.send_missionaries(gs, ISLAM, COPTS))
	assert_true(dm.send_missionaries(gs, ISLAM, ARABS))
	assert_eq(dm.missionary_exchanges(gs, ISLAM), DiplomacyManager.MISSIONARIES_MAX_EXCHANGES)
	assert_eq(dm.missionaries_block_reason(gs, ISLAM, ZORO), "limit")
	assert_eq(dm.missionaries_block_reason(gs, ZORO, ISLAM), "", "wyczerpany limit religii nie broni innym wysyłać do niej")
	for i in DiplomacyManager.MISSIONARIES_TURNS:
		TurnManager.new()._process_missionaries(gs)
	assert_eq(dm.missionaries_block_reason(gs, ISLAM, EAST), "", "po powrocie miejsca się zwalniają")

# Decyzja użytkownika (etap 6b): do limitu liczą się tylko wymiany, które religia sama wysłała.
func test_received_missionaries_do_not_use_up_the_limit() -> void:
	var gs := _friendly_world()
	for sender_id: String in [EAST, COPTS, ARABS]:
		assert_true(dm.send_missionaries(gs, sender_id, ISLAM), sender_id)
	assert_eq(dm.missionary_exchanges(gs, ISLAM), 0)
	assert_eq(dm.missionary_exchanges(gs, EAST), 1)
	assert_eq(dm.missionaries_block_reason(gs, ISLAM, EAST), "pair_active", "jedna wymiana na parę zostaje")
	assert_true(dm.send_missionaries(gs, ISLAM, ZORO))

func test_missionaries_gate_names_the_reason_and_needs_no_consent() -> void:
	var gs := _state()
	var rel := _rel(gs, ISLAM, EAST, 30.1, DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE)
	assert_eq(dm.missionaries_block_reason(gs, ISLAM, EAST), "", "napięcie 85 to jeszcze nie odmowa")
	gs.get_religion(ISLAM).prestige = DiplomacyManager.MISSIONARIES_PRESTIGE_COST - 1
	assert_eq(dm.missionaries_block_reason(gs, ISLAM, EAST), "prestige")
	gs.get_religion(ISLAM).prestige = 1000
	rel.theological_trust = 0.0
	assert_eq(dm.missionaries_block_reason(gs, ISLAM, EAST), "", "niskie zaufanie nie blokuje")
	rel.military_tension = 85.1
	assert_eq(dm.missionaries_block_reason(gs, ISLAM, EAST), "tension")
	gs.get_religion(ISLAM).axes["C"] = 19.9
	assert_eq(dm.missionaries_block_reason(gs, ISLAM, EAST), "exclusivity")
	gs.get_religion(EAST).defeated_at_turn = 1
	assert_eq(dm.missionaries_block_reason(gs, ISLAM, EAST), "target_defeated")
	assert_false(dm.send_missionaries(gs, ISLAM, EAST))
	assert_eq(gs.missionary_missions.size(), 0)
