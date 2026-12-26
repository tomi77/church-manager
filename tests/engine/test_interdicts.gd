extends GutTest

# Spec 23 etap 5b: interdykty, dołączanie do potępień, wyjście z sojuszu i wasalstwa.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const ISLAM := "islam"
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const COPTS := "coptic_christianity"
const SLAVS := "slavic_paganism"

var dm := DiplomacyManager.new()

# Bez relacji startowych: napięcia i zaufanie ustawia test.
func _state(player_id: String = ISLAM) -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in gs.all_religions():
		religion.prestige = 1000
	return gs

func _tension(gs: Node, a: String, b: String, value: float) -> RelationState:
	var rel := dm.get_or_create_relation(gs, a, b)
	rel.military_tension = value
	return rel

func _prestige(gs: Node, id: String) -> int:
	return gs.get_religion(id).prestige

# === Bramka i skutki ===

func test_interdict_gate_names_the_reason() -> void:
	var gs := _state()
	assert_eq(dm.interdict_block_reason(gs, WEST, EAST), "")
	assert_eq(dm.interdict_block_reason(gs, WEST, WEST), "invalid")
	assert_eq(dm.interdict_block_reason(gs, WEST, "nobody"), "invalid")
	gs.get_religion(EAST).interdict_immunity_until = gs.current_turn
	assert_eq(dm.interdict_block_reason(gs, WEST, EAST), "", "odporność do bieżącej tury już nie chroni")
	gs.game_outcome = GameOutcome.new()
	assert_eq(dm.interdict_block_reason(gs, WEST, EAST), "game_over")
	gs.game_outcome = null
	gs.get_religion(WEST).prestige = DiplomacyManager.INTERDICT_PRESTIGE_COST - 1
	assert_eq(dm.interdict_block_reason(gs, WEST, EAST), "prestige")
	gs.get_religion(EAST).interdict_immunity_until = gs.current_turn + 1
	assert_eq(dm.interdict_block_reason(gs, WEST, EAST), "immune")
	gs.get_religion(EAST).defeated_at_turn = 1
	assert_eq(dm.interdict_block_reason(gs, WEST, EAST), "target_defeated")
	gs.get_religion(WEST).defeated_at_turn = 1
	assert_eq(dm.interdict_block_reason(gs, WEST, EAST), "game_over")
	assert_false(dm.proclaim_interdict(gs, WEST, EAST))
	assert_eq(gs.get_religion(EAST).interdict_grievance_from_id, "")

func test_condemnation_raises_the_threat_for_ten_turns_without_stacking() -> void:
	var gs := _state()
	gs.current_turn = 30
	assert_true(dm.proclaim_interdict(gs, WEST, EAST))
	assert_true(dm.proclaim_interdict(gs, COPTS, EAST))
	assert_eq(dm.compute_threat_index(gs, EAST), 15.0)
	assert_eq(dm.compute_threat_index(gs, WEST), 0.0)
	gs.current_turn = 39
	assert_eq(dm.compute_threat_index(gs, EAST), 15.0)
	gs.current_turn = 40
	assert_eq(dm.compute_threat_index(gs, EAST), 0.0)

func test_the_player_and_npcs_condemn_the_same_religion_once_per_ten_turns() -> void:
	for source_id: String in [ISLAM, WEST]:
		var gs := _state(ISLAM)
		gs.current_turn = 30
		assert_true(dm.proclaim_interdict(gs, source_id, EAST))
		var prestige := _prestige(gs, source_id)
		for turn: int in [30, 39]:
			gs.current_turn = turn
			assert_eq(dm.interdict_block_reason(gs, source_id, EAST), "repeat", "%s, tura %d" % [source_id, turn])
			assert_false(dm.proclaim_interdict(gs, source_id, EAST))
		assert_eq(_prestige(gs, source_id), prestige, "odrzucony interdykt nic nie kosztuje")
		assert_eq(dm.interdict_block_reason(gs, source_id, COPTS), "", "inny cel bez limitu")
		assert_eq(dm.interdict_block_reason(gs, SLAVS, EAST), "", "inny autor bez limitu")
		gs.current_turn = 40
		assert_true(dm.proclaim_interdict(gs, source_id, EAST), "odrzucona próba nie przesuwa terminu")

func test_every_end_of_a_war_is_remembered() -> void:
	for by_defeat: bool in [false, true]:
		var gs := _state()
		gs.current_turn = 25
		var rel := _tension(gs, SLAVS, EAST, 0.0)
		assert_eq(rel.war_ended_turn, -1)
		var war := War.new()
		war.attacker_id = SLAVS
		war.defender_id = EAST
		gs.active_wars.append(war)
		if by_defeat:
			WarManager.new().force_loss(war, EAST, gs)
		else:
			WarManager.new().conclude_peace(war, {}, gs)
		assert_eq(rel.war_ended_turn, 25, "klęska: %s" % by_defeat)

# === Interdykty NPC ===

class EagerInterdictAI extends AIManager:
	func should_interdict() -> bool:
		return true

func _add_mission(gs: Node, source_id: String, province_id: String) -> void:
	var mission := PreacherMission.new()
	mission.source_id = source_id
	mission.province_id = province_id
	mission.turns_remaining = PreacherManager.MISSION_TURNS
	gs.preacher_missions.append(mission)

func _target(gs: Node, npc_id: String) -> String:
	return AIManager.new().choose_interdict_target(gs, gs.get_religion(npc_id))

func _turn_manager() -> TurnManager:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var tm := TurnManager.new()
	tm.set_ai_override(EagerInterdictAI.new(rng))
	return tm

func test_preachers_on_own_land_are_a_reason_from_tension_50() -> void:
	var gs := _state()
	var rel := _tension(gs, EAST, WEST, 50.0)
	assert_eq(_target(gs, EAST), "", "samo napięcie to za mało")
	_add_mission(gs, WEST, "tracja")
	assert_eq(_target(gs, EAST), WEST)
	assert_eq(_target(gs, WEST), "", "powód ma tylko właściciel ziemi")
	rel.military_tension = 49.9
	assert_eq(_target(gs, EAST), "")

func test_a_war_is_a_reason_for_ten_turns_after_it_ends() -> void:
	var gs := _state()
	gs.current_turn = 40
	var rel := _tension(gs, EAST, WEST, 60.0)
	for row: Array in [[40, WEST], [30, WEST], [29, ""], [-1, ""]]:
		rel.war_ended_turn = row[0]
		assert_eq(_target(gs, EAST), row[1], "koniec wojny w turze %d" % row[0])

func test_the_same_religion_is_condemned_again_after_ten_turns() -> void:
	var gs := _state()
	gs.current_turn = 30
	_tension(gs, EAST, WEST, 60.0)
	_add_mission(gs, WEST, "tracja")
	assert_true(dm.proclaim_interdict(gs, EAST, WEST))
	gs.current_turn = 39
	assert_eq(_target(gs, EAST), "")
	gs.current_turn = 40
	assert_eq(_target(gs, EAST), WEST)

func test_npc_condemns_the_most_hated_target_it_may() -> void:
	var gs := _state()
	_tension(gs, EAST, WEST, 60.0)
	_tension(gs, EAST, SLAVS, 80.0)
	_add_mission(gs, WEST, "karthago")
	_add_mission(gs, SLAVS, "tracja")
	assert_eq(_target(gs, EAST), SLAVS)
	gs.get_religion(SLAVS).defeated_at_turn = 1
	assert_eq(_target(gs, EAST), WEST)
	gs.get_religion(EAST).prestige = DiplomacyManager.INTERDICT_PRESTIGE_COST - 1
	assert_eq(_target(gs, EAST), "")

func test_npc_condemns_with_a_25_percent_chance() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var reference := RandomNumberGenerator.new()
	reference.seed = 1
	var ai := AIManager.new(rng)
	var cast := 0
	for i in 100:
		var expected := reference.randf() < 0.25
		assert_eq(ai.should_interdict(), expected)
		cast += int(expected)
	assert_between(cast, 1, 99, "próba obejmuje oba wyniki")

func test_grace_turns_allow_only_an_answer_to_the_player() -> void:
	var gs := _state(WEST)
	_tension(gs, EAST, WEST, 60.0)
	_tension(gs, EAST, SLAVS, 90.0)
	_add_mission(gs, WEST, "karthago")
	_add_mission(gs, SLAVS, "tracja")
	gs.current_turn = TurnManager.NPC_GRACE_TURNS
	_turn_manager()._npc_proclaim_interdicts(gs)
	assert_eq(gs.get_religion(WEST).interdict_grievance_from_id, "", "bez prowokacji")
	assert_eq(gs.get_religion(SLAVS).interdict_grievance_from_id, "")
	gs.provoked_by_player[EAST] = true
	_turn_manager()._npc_proclaim_interdicts(gs)
	assert_eq(gs.get_religion(WEST).interdict_grievance_from_id, EAST)
	assert_eq(gs.get_religion(SLAVS).interdict_grievance_from_id, "", "tylko przeciw graczowi")
	gs.current_turn += 1
	_turn_manager()._npc_proclaim_interdicts(gs)
	assert_eq(gs.get_religion(SLAVS).interdict_grievance_from_id, EAST, "po ochronie przeciw każdemu")

func test_the_turn_runs_npc_interdicts() -> void:
	var gs := _state()
	gs.current_turn = TurnManager.NPC_GRACE_TURNS + 1
	_tension(gs, EAST, WEST, 60.0)
	_add_mission(gs, WEST, "karthago")
	_tension(gs, ISLAM, WEST, 60.0)
	_turn_manager().process_turn(gs)
	assert_eq(gs.get_religion(WEST).interdict_grievance_from_id, EAST)
	assert_eq(gs.pending_condemnations, [{"from_id": EAST, "target_id": WEST}] as Array[Dictionary], "propozycja czeka na gracza")

func test_npc_never_condemns_its_ally_patron_or_vassal() -> void:
	for bond: String in ["none", "alliance", "patron", "vassal"]:
		var gs := _state()
		var rel := _tension(gs, EAST, WEST, 60.0)
		_add_mission(gs, WEST, "karthago")
		match bond:
			"alliance": rel.alliance_active = true
			"patron": gs.get_religion(EAST).suzerain_id = WEST
			"vassal": gs.get_religion(WEST).suzerain_id = EAST
		assert_eq(_target(gs, EAST), WEST if bond == "none" else "", bond)

func test_npc_does_not_condemn_a_religion_it_is_at_war_with() -> void:
	var gs := _state()
	var rel := _tension(gs, EAST, WEST, 60.0)
	_add_mission(gs, WEST, "karthago")
	var war := War.new()
	war.attacker_id = WEST
	war.defender_id = EAST
	gs.active_wars.append(war)
	assert_eq(_target(gs, EAST), "")
	WarManager.new().conclude_peace(war, {}, gs)
	rel.military_tension = 60.0
	assert_eq(_target(gs, EAST), WEST, "po wojnie znowu wolno")

class ReluctantInterdictAI extends AIManager:
	func should_interdict() -> bool:
		return false

# Świeżo zakończona wojna daje powód obu stronom.
func test_the_step_skips_the_player_and_respects_the_roll() -> void:
	var gs := _state()
	gs.current_turn = TurnManager.NPC_GRACE_TURNS + 1
	_tension(gs, ISLAM, WEST, 60.0).war_ended_turn = gs.current_turn
	var reluctant := TurnManager.new()
	reluctant.set_ai_override(ReluctantInterdictAI.new())
	reluctant._npc_proclaim_interdicts(gs)
	assert_eq(gs.get_religion(ISLAM).interdict_grievance_from_id, "", "los odmówił")
	_turn_manager()._npc_proclaim_interdicts(gs)
	assert_eq(gs.get_religion(ISLAM).interdict_grievance_from_id, WEST)
	assert_eq(gs.get_religion(WEST).interdict_grievance_from_id, "", "za gracza nikt nie rzuca")

# === Interdykt gracza a ochrona pierwszych tur ===

func test_only_a_successful_interdict_of_the_player_provokes() -> void:
	var gs := _state()
	gs.get_religion(ISLAM).prestige = 0
	assert_false(dm.proclaim_interdict(gs, ISLAM, EAST))
	assert_true(dm.proclaim_interdict(gs, WEST, ISLAM))
	assert_true(gs.provoked_by_player.is_empty())
	gs.get_religion(ISLAM).prestige = 1000
	assert_true(dm.proclaim_interdict(gs, ISLAM, EAST))
	assert_eq(gs.provoked_by_player, {EAST: true})

# Bizancjum graniczy z islamem i nie ma CB z osi, więc pierwszy na jego liście jest Rewanż.
func test_condemned_neighbour_answers_the_player_with_rewanz_in_the_grace_turns() -> void:
	var gs := _state()
	var rel := _tension(gs, EAST, ISLAM, 100.0)
	var tm := _turn_manager()
	for i in 100:	# szansa 20% na próbę
		tm._npc_declare_wars(gs)
	assert_eq(gs.active_wars.size(), 0, "bez interdyktu działa ochrona")
	rel.military_tension = 50.0
	assert_true(dm.proclaim_interdict(gs, ISLAM, EAST))
	assert_eq(rel.military_tension, 70.0)
	for i in 100:
		tm._npc_declare_wars(gs)
	assert_eq(gs.current_turn, 1)
	assert_eq(gs.active_wars.size(), 1)
	assert_eq(gs.active_wars[0].attacker_id, EAST)
	assert_eq(gs.active_wars[0].defender_id, ISLAM)
	assert_eq(gs.active_wars[0].casus_belli, "rewanz")

# === Dołączanie do potępienia ===

func test_hostile_npc_joins_unless_bound_to_the_condemned() -> void:
	for case: String in ["joins", "low_tension", "alliance", "patron", "vassal", "defeated"]:
		var gs := _state()
		var rel := _tension(gs, SLAVS, EAST, 50.0)
		var slavs: Religion = gs.get_religion(SLAVS)
		match case:
			"low_tension": rel.military_tension = 49.9
			"alliance": rel.alliance_active = true
			"patron": gs.get_religion(EAST).suzerain_id = SLAVS
			"vassal": slavs.suzerain_id = EAST
			"defeated": slavs.defeated_at_turn = 1
		var before := rel.military_tension
		assert_true(dm.proclaim_interdict(gs, WEST, EAST))
		var joined := case == "joins"
		assert_eq(slavs.prestige, 1005 if joined else 1000, case)
		assert_eq(rel.military_tension, before + 10.0 if joined else before, case)
		assert_eq(_prestige(gs, WEST), 1000 - DiplomacyManager.INTERDICT_PRESTIGE_COST, "autor nie dołącza do siebie")
		assert_eq(_prestige(gs, EAST), 1000)
		assert_eq(gs.get_religion(EAST).interdict_grievance_from_id, WEST, "Rewanż tylko przeciw autorowi")

func test_npcs_join_the_players_interdict_too() -> void:
	var gs := _state()
	_tension(gs, SLAVS, EAST, 60.0)
	_tension(gs, COPTS, EAST, 60.0)
	assert_eq(dm.condemnation_joiners(gs, ISLAM, EAST), [SLAVS, COPTS] as Array[String])
	assert_true(dm.proclaim_interdict(gs, ISLAM, EAST))
	assert_eq(_prestige(gs, SLAVS), 1005)
	assert_eq(_prestige(gs, COPTS), 1005)
	assert_eq(gs.pending_condemnations.size(), 0)

func test_the_player_gets_a_proposal_valid_for_one_turn() -> void:
	var gs := _state()
	var rel := _tension(gs, ISLAM, EAST, 49.0)
	assert_true(dm.proclaim_interdict(gs, COPTS, EAST))	# inny autor, bo ten sam mógłby dopiero po 10 turach
	assert_eq(gs.pending_condemnations.size(), 0, "bez powodu nie ma propozycji")
	rel.military_tension = 50.0
	assert_true(dm.proclaim_interdict(gs, WEST, EAST))
	assert_eq(gs.pending_condemnations, [{"from_id": WEST, "target_id": EAST}] as Array[Dictionary])
	assert_eq(_prestige(gs, ISLAM), 1000, "gracz decyduje sam")
	_turn_manager().process_turn(gs)
	assert_eq(gs.pending_condemnations.size(), 0)

func test_answering_the_proposal() -> void:
	for case: String in ["join", "refuse", "allied_since", "defeated_since"]:
		var gs := _state()
		var rel := _tension(gs, ISLAM, EAST, 50.0)
		assert_true(dm.proclaim_interdict(gs, WEST, EAST))
		var offer: Dictionary = gs.pending_condemnations[0]
		rel.military_tension = 49.0	# spadek na koniec tury nie unieważnia propozycji
		rel.alliance_active = case == "allied_since"
		if case == "defeated_since":
			gs.get_religion(EAST).defeated_at_turn = 1
		var joined := case == "join"
		assert_eq(dm.answer_condemnation(gs, offer, case != "refuse"), joined, case)
		assert_eq(_prestige(gs, ISLAM), 1005 if joined else 1000, case)
		assert_eq(rel.military_tension, 59.0 if joined else 49.0, case)
		assert_false(dm.answer_condemnation(gs, offer, true), "odpowiada się raz")
		assert_true(gs.provoked_by_player.is_empty(), "dołączenie nie zdejmuje ochrony")

# === Zerwanie sojuszu ===

func test_breaking_an_alliance_costs_prestige_and_allows_war_at_once() -> void:
	var gs := _state(SLAVS)
	var rel := _tension(gs, SLAVS, EAST, 40.0)
	rel.alliance_active = true
	var wm := WarManager.new()
	assert_eq(wm.declare_block_reason(SLAVS, EAST, WarManager.BORDER_DISPUTE_CB, gs), "alliance")
	assert_true(dm.break_alliance(gs, SLAVS, EAST))
	assert_false(rel.alliance_active)
	assert_eq(rel.military_tension, 60.0)
	assert_eq(_prestige(gs, SLAVS), 990)
	assert_eq(_prestige(gs, EAST), 1000)
	assert_eq(wm.declare_block_reason(SLAVS, EAST, WarManager.BORDER_DISPUTE_CB, gs), "")

func test_breaking_an_alliance_never_goes_below_zero_and_needs_an_alliance() -> void:
	var gs := _state(SLAVS)
	gs.get_religion(SLAVS).prestige = 4
	assert_false(dm.break_alliance(gs, SLAVS, EAST))
	assert_eq(_prestige(gs, SLAVS), 4)
	_tension(gs, SLAVS, EAST, 0.0).alliance_active = true
	assert_true(dm.break_alliance(gs, SLAVS, EAST))
	assert_eq(_prestige(gs, SLAVS), 0)

func test_alliance_cannot_be_broken_after_defeat_or_game_over() -> void:
	for reason: String in ["defeated", "game_over"]:
		var gs := _state(SLAVS)
		var rel := _tension(gs, SLAVS, EAST, 40.0)
		rel.alliance_active = true
		if reason == "defeated":
			gs.get_religion(SLAVS).defeated_at_turn = 1
		else:
			gs.game_outcome = GameOutcome.new()
		assert_false(dm.break_alliance(gs, SLAVS, EAST), reason)
		assert_true(rel.alliance_active, reason)
		assert_eq(rel.military_tension, 40.0, reason)
		assert_eq(_prestige(gs, SLAVS), 1000, reason)

# === Wyjście z wasalstwa ===

func test_vassal_renounces_its_patron() -> void:
	for start: int in [1000, 4]:
		var gs := _state()
		var client: Religion = gs.get_religion(ISLAM)
		client.prestige = start
		assert_false(dm.renounce_suzerainty(gs, ISLAM), "bez patrona nie ma czego wypowiadać")
		client.suzerain_id = EAST
		gs.defeat_progress[ISLAM] = {"zero_provinces_turns": 0, "vassalage_turns": 19, "total_schism_turns": 0}
		var rel := _tension(gs, ISLAM, EAST, 20.0)
		assert_true(dm.renounce_suzerainty(gs, ISLAM))
		assert_eq(client.suzerain_id, "")
		assert_eq(client.prestige, maxi(0, start - 10))
		assert_eq(rel.military_tension, 50.0)
		assert_eq(gs.defeat_progress[ISLAM]["vassalage_turns"], 0)
		assert_eq(WarManager.new().treaty_block_reason(client, gs.get_religion(EAST), gs), "", "bez karencji")

func test_patron_releases_only_its_own_vassal_for_free() -> void:
	var gs := _state()
	var client: Religion = gs.get_religion(COPTS)
	client.suzerain_id = ISLAM
	var rel := _tension(gs, ISLAM, COPTS, 25.0)
	assert_false(dm.release_vassal(gs, EAST, COPTS))
	assert_true(dm.release_vassal(gs, ISLAM, COPTS))
	assert_eq(client.suzerain_id, "")
	assert_eq(rel.military_tension, 15.0)
	assert_eq(_prestige(gs, ISLAM), 1000)
	assert_false(dm.release_vassal(gs, ISLAM, COPTS))

# Koptowie (NPC) zgadzają się na patronat islamu: ma ponad dwa razy więcej prowincji, a im grożą Religie Arabskie.
func _trusting_pair(gs: Node) -> RelationState:
	for province: Province in gs.province_graph.provinces_with_owner(EAST):
		province.owner = ISLAM
	_tension(gs, COPTS, "arabian_paganism", DiplomacyManager.VASSAL_THREAT_TENSION)
	gs.get_religion(COPTS).axes["A"] = 50.0
	var rel := _tension(gs, ISLAM, COPTS, 50.0)
	rel.theological_trust = 100.0
	return rel

# Darmowe zwolnienie nie może być źródłem prestiżu, współpracy ani spokoju.
func test_accepting_and_releasing_in_one_turn_pays_once() -> void:
	var gs := _state()
	var rel := _trusting_pair(gs)
	for i in 3:
		assert_true(dm.recognize_suzerainty(gs, COPTS, ISLAM), "przyjęcie działa bez premii")
		assert_true(dm.release_vassal(gs, ISLAM, COPTS), "zwolnienie działa bez spadku napięcia")
	assert_eq(_prestige(gs, ISLAM), 1000 + DiplomacyManager.SUZERAINTY_PATRON_PRESTIGE_GAIN)
	assert_eq(rel.economic_cooperation, DiplomacyManager.SUZERAINTY_ECON_GAIN)
	assert_eq(rel.military_tension, 40.0)

# Cykl bez premii (tury 19 i 29) nie przesuwa terminu.
func test_suzerainty_bonuses_renew_ten_turns_after_they_were_granted() -> void:
	var gs := _state()
	var rel := _trusting_pair(gs)
	for row: Array in [[10, 0, 1], [19, 1, 1], [20, 0, 2], [29, 1, 2], [30, 0, 3]]:
		gs.current_turn = row[0]
		var granted: int = row[2]
		var what := "tura %d" % row[0]
		assert_eq(dm.suzerainty_bonus_wait(gs, rel), row[1], what)
		assert_eq(dm.release_relief_wait(gs, rel), row[1], what)
		assert_true(dm.recognize_suzerainty(gs, COPTS, ISLAM))
		assert_true(dm.release_vassal(gs, ISLAM, COPTS))
		assert_eq(_prestige(gs, ISLAM), 1000 + granted * DiplomacyManager.SUZERAINTY_PATRON_PRESTIGE_GAIN, what)
		assert_eq(rel.economic_cooperation, granted * DiplomacyManager.SUZERAINTY_ECON_GAIN, what)
		assert_eq(rel.military_tension, 50.0 - granted * DiplomacyManager.RELEASE_TENSION_DROP, what)

func test_vassalage_cannot_be_ended_after_defeat_or_game_over() -> void:
	for reason: String in ["defeated", "game_over"]:
		for action: String in ["renounce", "release"]:
			var what := "%s, %s" % [action, reason]
			var gs := _state()
			var client_id := ISLAM if action == "renounce" else COPTS
			var patron_id := COPTS if action == "renounce" else ISLAM
			gs.get_religion(client_id).suzerain_id = patron_id
			gs.defeat_progress[client_id] = {"zero_provinces_turns": 0, "vassalage_turns": 7, "total_schism_turns": 0}
			var rel := _tension(gs, ISLAM, COPTS, 40.0)
			if reason == "defeated":
				gs.get_religion(ISLAM).defeated_at_turn = 1
			else:
				gs.game_outcome = GameOutcome.new()
			var done: bool = dm.renounce_suzerainty(gs, ISLAM) if action == "renounce" else dm.release_vassal(gs, ISLAM, COPTS)
			assert_false(done, what)
			assert_eq(gs.get_religion(client_id).suzerain_id, patron_id, what)
			assert_eq(gs.defeat_progress[client_id]["vassalage_turns"], 7, what)
			assert_eq(rel.military_tension, 40.0, what)
			assert_eq(rel.release_relief_turn, -1, what)
			assert_eq(_prestige(gs, ISLAM), 1000, what)

# Liczy się para: zamiana ról patrona i wasala nie daje drugiej premii ani drugiego spadku napięcia.
func test_swapping_patron_and_vassal_does_not_renew_the_bonuses() -> void:
	var gs := _state()
	var rel := _trusting_pair(gs)
	gs.get_religion(ISLAM).axes["A"] = 50.0
	var gain := DiplomacyManager.SUZERAINTY_PATRON_PRESTIGE_GAIN
	# [tura, patron, wasal, prestiż islamu, prestiż Koptów, ile razy przyznano bonusy pary]
	for row: Array in [
			[1, ISLAM, COPTS, 1000 + gain, 1000, 1],
			[1, COPTS, ISLAM, 1000 + gain, 1000, 1],
			[1 + DiplomacyManager.SUZERAINTY_BONUS_RENEWAL_TURNS, COPTS, ISLAM, 1000 + gain, 1000 + gain, 2]]:
		var what := "tura %d, patron %s" % [row[0], row[1]]
		gs.current_turn = row[0]
		assert_true(dm.recognize_suzerainty(gs, row[2], row[1]), what)
		assert_true(dm.release_vassal(gs, row[1], row[2]), what)
		assert_eq(_prestige(gs, ISLAM), row[3], what)
		assert_eq(_prestige(gs, COPTS), row[4], what)
		assert_eq(rel.economic_cooperation, row[5] * DiplomacyManager.SUZERAINTY_ECON_GAIN, what)
		assert_eq(rel.military_tension, 50.0 - row[5] * DiplomacyManager.RELEASE_TENSION_DROP, what)
