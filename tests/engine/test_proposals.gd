extends GutTest

# Spec 23 etap 6b: propozycje dyplomatyczne NPC dla gracza.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const COPTS := "coptic_christianity"
const ARABS := "arabian_paganism"

var pm := ProposalManager.new()
var dm := DiplomacyManager.new()

# Gracz to Bizancjum. Bizancjum ma A 70, reszta po 50, więc sobór jest możliwy na osi A.
# Bez losowych kataklizmów i modlitw o łaskę; reszta NPC bez zmian.
class CalmAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func should_strike_disaster() -> bool:
		return false

func _state() -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(EAST, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in gs.all_religions():
		religion.prestige = 1000
		religion.axes = {"A": 50.0, "B": 50.0, "C": 50.0, "D": 50.0}
		religion.factions.clear()
		if religion.id != EAST:
			_rel(gs, religion.id, EAST).theological_trust = 60.0
	gs.get_player_religion().axes["A"] = 70.0
	_rel(gs, COPTS, ARABS).military_tension = DiplomacyManager.VASSAL_THREAT_TENSION
	gs.current_turn = 30
	return gs

func _rel(gs: Node, a: String, b: String) -> RelationState:
	return dm.get_or_create_relation(gs, a, b)

func test_a_proposal_waits_for_the_player_and_costs_nothing_yet() -> void:
	var gs := _state()
	assert_true(pm.submit(gs, "alliance", COPTS, EAST))
	assert_eq(gs.pending_proposals, [
		{"kind": "alliance", "from_id": COPTS, "to_id": EAST, "axis": "", "turn": 30}] as Array[Dictionary])
	assert_false(_rel(gs, COPTS, EAST).alliance_active)
	assert_eq(gs.get_religion(COPTS).prestige, 1000)

func test_npcs_agree_at_once() -> void:
	var gs := _state()
	_rel(gs, COPTS, WEST).theological_trust = 60.0
	assert_true(pm.submit(gs, "alliance", COPTS, WEST))
	assert_true(_rel(gs, COPTS, WEST).alliance_active)
	assert_eq(gs.pending_proposals.size(), 0)
	assert_eq(gs.next_proposal_turn, 0, "umowy między NPC nie zajmują kolejki gracza")

func test_accepting_does_what_the_proposal_says() -> void:
	for kind: String in ["alliance", "council", "patronage"]:
		var gs := _state()
		assert_true(pm.submit(gs, kind, COPTS, EAST, "A" if kind == "council" else ""), kind)
		gs.current_turn = 31
		assert_true(pm.answer(gs, gs.pending_proposals[0], true), kind)
		assert_eq(gs.pending_proposals.size(), 0)
		match kind:
			"alliance":
				assert_true(_rel(gs, COPTS, EAST).alliance_active)
				assert_eq(gs.get_religion(COPTS).prestige, 980, "płaci proponujący")
				assert_eq(gs.get_player_religion().prestige, 1000)
			"council":
				assert_eq(gs.get_player_religion().get_axis("A"), 62.0)
				assert_eq(gs.get_religion(COPTS).get_axis("A"), 58.0)
				assert_eq(gs.get_religion(COPTS).prestige, 985)
				assert_eq(gs.get_player_religion().prestige, 1015)
			"patronage":
				assert_eq(gs.get_religion(COPTS).suzerain_id, EAST)
				assert_eq(gs.get_player_religion().prestige, 1020)

func test_refusing_costs_nothing() -> void:
	var gs := _state()
	assert_true(pm.submit(gs, "alliance", COPTS, EAST))
	var offer: Dictionary = gs.pending_proposals[0]
	assert_false(pm.answer(gs, offer, false))
	assert_eq(gs.pending_proposals.size(), 0)
	assert_eq(gs.get_religion(COPTS).prestige, 1000)
	assert_eq(gs.get_player_religion().prestige, 1000)
	assert_false(_rel(gs, COPTS, EAST).alliance_active)
	assert_false(pm.answer(gs, offer, true), "odpowiada się raz")
	assert_false(_rel(gs, COPTS, EAST).alliance_active)

func test_the_gate_is_checked_again_at_the_answer() -> void:
	var gs := _state()
	assert_true(pm.submit(gs, "council", COPTS, EAST, "A"))
	var offer: Dictionary = gs.pending_proposals[0]
	assert_eq(pm.block_reason(gs, offer), "")
	gs.get_player_religion().axes["A"] = 52.0
	assert_eq(pm.block_reason(gs, offer), "axis_gap")
	assert_false(pm.answer(gs, offer, true))
	assert_eq(gs.pending_proposals.size(), 0)
	assert_eq(gs.get_religion(COPTS).prestige, 1000)

func test_a_proposer_who_lost_in_the_meantime_makes_no_deal() -> void:
	for kind: String in ["alliance", "council", "patronage"]:
		var gs := _state()
		assert_true(pm.submit(gs, kind, COPTS, EAST, "A" if kind == "council" else ""), kind)
		gs.get_religion(COPTS).defeated_at_turn = 30
		var offer: Dictionary = gs.pending_proposals[0]
		assert_eq(pm.block_reason(gs, offer), "target_defeated" if kind == "patronage" else "game_over", kind)
		assert_false(pm.answer(gs, offer, true), kind)
		assert_false(_rel(gs, COPTS, EAST).alliance_active)
		assert_eq(gs.get_religion(COPTS).suzerain_id, "")
		assert_eq(gs.get_player_religion().prestige, 1000, kind)

func test_a_proposer_who_can_no_longer_pay_makes_no_deal() -> void:
	for kind: String in ["alliance", "council"]:
		var gs := _state()
		assert_true(pm.submit(gs, kind, COPTS, EAST, "A" if kind == "council" else ""), kind)
		gs.get_religion(COPTS).prestige = 10
		var offer: Dictionary = gs.pending_proposals[0]
		assert_eq(pm.block_reason(gs, offer), "prestige", kind)
		assert_false(pm.answer(gs, offer, true), kind)
		assert_false(_rel(gs, COPTS, EAST).alliance_active)
		assert_eq(gs.get_religion(COPTS).prestige, 10, kind)
		assert_eq(gs.get_player_religion().prestige, 1000, kind)

func test_an_impossible_proposal_is_not_made() -> void:
	var gs := _state()
	assert_false(pm.submit(gs, "council", COPTS, EAST))
	_rel(gs, COPTS, EAST).theological_trust = 10.0
	for kind: String in ["alliance", "council", "patronage"]:
		assert_false(pm.submit(gs, kind, COPTS, EAST, "A"), kind)
	assert_eq(gs.pending_proposals.size(), 0)
	assert_eq(gs.next_proposal_turn, 0)

# Propozycja w turze 30: następna od kogokolwiek od 40, od religii, której odmówiono, od 50.
func test_one_proposal_per_ten_turns_and_twenty_after_a_refusal() -> void:
	for refuse: bool in [true, false]:
		var gs := _state()
		assert_true(pm.submit(gs, "alliance", COPTS, EAST))
		assert_false(pm.submit(gs, "alliance", WEST, EAST), "najwyżej jedna naraz")
		gs.current_turn = 31
		pm.answer(gs, gs.pending_proposals[0], not refuse)
		dm.break_alliance(gs, EAST, COPTS)
		_rel(gs, COPTS, EAST).military_tension = 0.0
		for row: Array in [[39, false, false], [40, true, not refuse], [49, true, not refuse], [50, true, true]]:
			gs.current_turn = row[0]
			assert_eq(pm.is_open(gs, WEST, EAST), row[1], "inna religia, tura %d" % row[0])
			assert_eq(pm.is_open(gs, COPTS, EAST), row[2], "ta sama religia, tura %d, odmowa %s" % [row[0], refuse])
			assert_true(pm.is_open(gs, COPTS, WEST), "limit dotyczy tylko gracza")

func test_an_unanswered_proposal_expires_and_is_not_a_refusal() -> void:
	var gs := _state()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new(rng))
	assert_true(pm.submit(gs, "alliance", COPTS, EAST))
	gs.current_turn = 31
	tm.process_turn(gs)
	assert_false(_rel(gs, COPTS, EAST).alliance_active)
	assert_eq(gs.pending_proposals.size(), 0)
	gs.current_turn = 40
	assert_true(pm.is_open(gs, COPTS, EAST))

# Pokonany gracz tylko obserwuje; bramka odmawia, bo przegrał.
func test_a_defeated_player_gets_no_proposals() -> void:
	var gs := _state()
	gs.get_player_religion().defeated_at_turn = 29
	assert_false(pm.submit(gs, "alliance", COPTS, EAST))
	assert_eq(gs.pending_proposals.size(), 0)
