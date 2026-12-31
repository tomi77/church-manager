extends GutTest

# Spec 23 etap 4: uczeni, misjonarze i idee.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const ISLAM := "islam"
const WEST := "western_christianity"

# Bez uczonych NPC i nowych wojen: osie zmieniają tylko badane idee.
class QuietAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func should_declare_war(_attacker: Religion, _defender: Religion, _state: Node) -> bool:
		return false

# Gracz: islam. Islam ma A 50, zachód A 80, pozostałe osie równe, więc idea dotyczy osi A.
func _game() -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(ISLAM, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	_set_a(gs.get_religion(ISLAM), 50.0)
	_set_a(gs.get_religion(WEST), 80.0)
	return gs

# baseline_axes idzie za osiami, żeby nowe osie nie podnosiły napięcia frakcji.
func _set_a(religion: Religion, a: float) -> void:
	religion.axes = {"A": a, "B": 50.0, "C": 50.0, "D": 50.0}
	religion.baseline_axes = religion.axes.duplicate()

# Jedna frakcja, więc wynik decyzji NPC jest pewny.
func _only_faction(religion: Religion, axis: String, direction: int) -> void:
	var faction := Faction.new()
	faction.id = "test"
	faction.influence = 1.0
	faction.axis_preferences = [{"axis": axis, "direction": direction}]
	religion.factions = [faction]

func _turns(gs: Node, count: int) -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(QuietAI.new())
	for i in count:
		tm.process_turn(gs)

func _send_missionaries(gs: Node) -> void:
	var dm := DiplomacyManager.new()
	dm.get_or_create_relation(gs, ISLAM, WEST).theological_trust = 50.0
	assert_true(dm.send_missionaries(gs, ISLAM, WEST))

func _ideas_for(gs: Node, religion_id: String) -> Array:
	return gs.pending_ideas.filter(func(idea: Idea) -> bool: return idea.recipient_id == religion_id)

func test_idea_moves_the_recipient_toward_the_source() -> void:
	var gs := _game()
	var dm := DoctrineManager.new()
	var idea := dm.generate_idea(ISLAM, WEST, gs)
	assert_eq(idea.recipient_id, ISLAM)
	assert_eq(idea.from_religion_id, WEST)
	assert_eq(idea.axis, "A")
	assert_almost_eq(idea.delta, 8.0, 0.001)
	var back := dm.generate_idea(WEST, ISLAM, gs)
	assert_eq(back.recipient_id, WEST)
	assert_eq(back.from_religion_id, ISLAM)
	assert_almost_eq(back.delta, -8.0, 0.001)

func test_missionary_idea_moves_the_player_toward_the_partner() -> void:
	var gs := _game()
	_send_missionaries(gs)
	_turns(gs, DiplomacyManager.MISSIONARIES_TURNS)
	var ideas := _ideas_for(gs, ISLAM)
	assert_eq(ideas.size(), 1)
	if ideas.size() == 1:
		assert_eq(ideas[0].from_religion_id, WEST)
		assert_almost_eq(ideas[0].delta, 8.0, 0.001)

func test_npc_rejects_a_missionary_idea_against_its_factions() -> void:
	var gs := _game()
	var west: Religion = gs.get_religion(WEST)
	_only_faction(west, "A", 1)
	_send_missionaries(gs)
	_turns(gs, DiplomacyManager.MISSIONARIES_TURNS)
	assert_eq(west.get_axis("A"), 80.0)
	assert_eq(west.absorbed_idea_sources.size(), 0)
	assert_eq(gs.pending_ideas.size(), 1, "w skrzynce tylko idea gracza")

func test_scholars_bring_the_npc_an_idea_from_the_visited_religion() -> void:
	var gs := _game()
	var west: Religion = gs.get_religion(WEST)
	_only_faction(west, "A", -1)
	gs.scholar_missions.append({"from_religion_id": WEST, "to_religion_id": ISLAM, "turns_remaining": 1})
	_turns(gs, 1)
	assert_almost_eq(west.get_axis("A"), 72.0, 0.001, "uczonych nie osłabia Dogmatyzm")
	assert_true(west.absorbed_idea_sources.has(ISLAM))
	assert_eq(gs.pending_ideas.size(), 0)

func test_defeated_recipient_gets_no_idea() -> void:
	for recipient_id: String in [ISLAM, WEST]:
		var gs := _game()
		var other_id: String = WEST if recipient_id == ISLAM else ISLAM
		var recipient: Religion = gs.get_religion(recipient_id)
		_only_faction(recipient, "A", 1 if recipient_id == ISLAM else -1)	# żywy NPC by przyjął
		recipient.defeated_at_turn = 1
		gs.scholar_missions.append({"from_religion_id": recipient_id, "to_religion_id": other_id, "turns_remaining": 1})
		var mission := MissionaryMission.new()
		mission.source_id = other_id
		mission.target_id = recipient_id
		mission.turns_remaining = 1
		gs.missionary_missions.append(mission)
		var before := recipient.get_axis("A")
		_turns(gs, 1)
		assert_eq(gs.pending_ideas.size(), 0, recipient_id)
		assert_eq(recipient.get_axis("A"), before, recipient_id)

# NPC z WEST zawsze chce wysłać uczonych do islamu, pozostali nigdy.
class EagerAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func should_dispatch_scholar(religion: Religion) -> bool:
		return religion.id == "western_christianity"
	func choose_scholar_target(_state: Node, _religion: Religion) -> String:
		return "islam"

func test_scholars_cost_prestige() -> void:
	var gs := _game()
	var player: Religion = gs.get_player_religion()
	player.prestige = DoctrineManager.SCHOLAR_PRESTIGE_COST	# dokładnie tyle wystarcza
	assert_true(DoctrineManager.new().dispatch_scholar(gs, ISLAM, WEST))
	assert_eq(player.prestige, 0)
	assert_eq(gs.scholar_missions.size(), 1)

func test_every_refusal_has_a_reason_and_costs_nothing() -> void:
	var dm := DoctrineManager.new()
	var expected := {"no_target": "invalid", "own": "self", "fallen_target": "target_defeated",
		"fallen_sender": "game_over", "finished": "game_over", "similar": "no_difference", "poor": "prestige"}
	for case: String in expected:
		var gs := _game()
		var player: Religion = gs.get_player_religion()
		var target_id := WEST
		match case:
			"no_target":
				target_id = ""
			"own":
				target_id = ISLAM
			"fallen_target":
				gs.get_religion(WEST).defeated_at_turn = 1
			"fallen_sender":
				player.defeated_at_turn = 1
			"finished":
				gs.game_outcome = GameOutcome.new()
			"similar":
				_set_a(gs.get_religion(WEST), 50.0 + DoctrineManager.IDEA_MIN_AXIS_DIFF - 0.1)
			"poor":
				player.prestige = DoctrineManager.SCHOLAR_PRESTIGE_COST - 1
		var prestige := player.prestige
		assert_eq(dm.scholar_block_reason(gs, player, gs.get_religion(target_id)), expected[case], case)
		assert_false(dm.dispatch_scholar(gs, ISLAM, target_id), case)
		assert_eq(player.prestige, prestige, case)
		assert_eq(gs.scholar_missions.size(), 0, case)
	var edge := _game()
	_set_a(edge.get_religion(WEST), 50.0 + DoctrineManager.IDEA_MIN_AXIS_DIFF)
	assert_eq(dm.scholar_block_reason(edge, edge.get_player_religion(), edge.get_religion(WEST)), "", "próg włącznie")

func test_only_the_player_is_limited_to_one_expedition() -> void:
	var gs := _game()
	var dm := DoctrineManager.new()
	var player: Religion = gs.get_player_religion()
	assert_true(dm.dispatch_scholar(gs, WEST, ISLAM))
	assert_true(dm.dispatch_scholar(gs, WEST, ISLAM), "NPC bez limitu")
	assert_true(dm.dispatch_scholar(gs, ISLAM, WEST), "cudze wyprawy nie blokują gracza")
	var prestige := player.prestige
	assert_eq(dm.scholar_block_reason(gs, player, gs.get_religion("slavic_paganism")), "in_transit")
	assert_false(dm.dispatch_scholar(gs, ISLAM, "slavic_paganism"))
	assert_eq(player.prestige, prestige)
	assert_eq(dm.scholar_mission_of(gs, ISLAM)["to_religion_id"], WEST)

func test_npc_pays_for_scholars() -> void:
	var gs := _game()
	var tm := TurnManager.new()
	tm.set_ai_override(EagerAI.new())
	var west: Religion = gs.get_religion(WEST)
	var prestige := west.prestige
	tm._npc_dispatch_scholars(gs)
	assert_eq(west.prestige, prestige - DoctrineManager.SCHOLAR_PRESTIGE_COST)
	assert_eq(gs.scholar_missions.size(), 1)

func test_npc_does_not_pay_when_the_target_is_blocked() -> void:
	var gs := _game()
	var tm := TurnManager.new()
	tm.set_ai_override(EagerAI.new())
	var west: Religion = gs.get_religion(WEST)
	_set_a(west, 50.0)
	var prestige := west.prestige
	tm._npc_dispatch_scholars(gs)
	assert_eq(west.prestige, prestige)
	assert_eq(gs.scholar_missions.size(), 0)

# Prawdziwe tury: wysłanie w turze 1, idea w turach 4–8, w turze 9 już jej nie ma.
func test_idea_waits_exactly_five_player_turns() -> void:
	var gs := _game()
	var dm := DoctrineManager.new()
	assert_true(dm.dispatch_scholar(gs, ISLAM, WEST))
	for i in DoctrineManager.SCHOLAR_MISSION_TURNS:
		assert_eq(gs.pending_ideas.size(), 0, "tura %d" % gs.current_turn)
		_turns(gs, 1)
	assert_eq(gs.current_turn, 4)
	for left in range(5, 0, -1):
		assert_eq(gs.pending_ideas.size(), 1, "tura %d" % gs.current_turn)
		if gs.pending_ideas.size() == 1:
			assert_eq(dm.idea_turns_left(gs.pending_ideas[0], gs), left)
		_turns(gs, 1)
	assert_eq(gs.current_turn, 9)
	assert_eq(gs.pending_ideas.size(), 0)
	assert_eq(gs.get_player_religion().get_axis("A"), 50.0, "wygasła idea nic nie zmienia")

func test_idea_can_be_accepted_on_its_last_turn() -> void:
	var gs := _game()
	var dm := DoctrineManager.new()
	dm.dispatch_scholar(gs, ISLAM, WEST)
	_turns(gs, DoctrineManager.SCHOLAR_MISSION_TURNS + DoctrineManager.IDEA_LIFETIME_TURNS - 1)
	assert_eq(gs.current_turn, 8)
	assert_eq(gs.pending_ideas.size(), 1)
	if gs.pending_ideas.size() == 1:
		assert_true(dm.decide_idea(gs, gs.pending_ideas[0], true))
		assert_almost_eq(gs.get_player_religion().get_axis("A"), 58.0, 0.001)
		assert_true(gs.get_player_religion().absorbed_idea_sources.has(WEST))

func test_fruitless_return_is_reported_only_to_the_player() -> void:
	var gs := _game()
	var dm := DoctrineManager.new()
	dm.dispatch_scholar(gs, ISLAM, WEST)
	dm.dispatch_scholar(gs, WEST, ISLAM)
	_set_a(gs.get_religion(WEST), 50.0)	# w trakcie wyprawy różnica zniknęła
	_turns(gs, DoctrineManager.SCHOLAR_MISSION_TURNS)
	assert_eq(gs.pending_ideas.size(), 0)
	assert_eq(gs.fruitless_returns.size(), 1)
	assert_true(gs.fruitless_returns.has(WEST))
	assert_eq(dm.inbox_count(gs, gs.get_player_religion()), 1)
	_turns(gs, 1)
	assert_eq(gs.fruitless_returns.size(), 1, "czeka, aż gracz ją zamknie")
	dm.dismiss_fruitless_return(gs, WEST)
	assert_eq(dm.inbox_count(gs, gs.get_player_religion()), 0)

func _add_idea(gs: Node) -> Idea:
	var idea := DoctrineManager.new().generate_idea(ISLAM, WEST, gs)
	gs.pending_ideas.append(idea)
	return idea

func test_accepting_is_free_and_keeps_the_doctrine_action() -> void:
	var gs := _game()
	var dm := DoctrineManager.new()
	var player: Religion = gs.get_player_religion()
	var prestige := player.prestige
	var idea := _add_idea(gs)
	assert_true(dm.decide_idea(gs, idea, true))
	assert_almost_eq(player.get_axis("A"), 58.0, 0.001)
	assert_eq(player.prestige, prestige)
	assert_eq(dm.block_reason(gs, player, DoctrineManager.ACTION_EDICT, "B", 1), "")
	assert_false(dm.decide_idea(gs, idea, true), "tej samej idei nie da się przyjąć dwa razy")
	assert_almost_eq(player.get_axis("A"), 58.0, 0.001)
	assert_true(dm.decide_idea(gs, _add_idea(gs), false))
	assert_eq(gs.pending_ideas.size(), 0)
	assert_almost_eq(player.get_axis("A"), 58.0, 0.001, "odrzucenie nic nie zmienia")

func test_no_decisions_after_defeat_or_game_over() -> void:
	for finished: bool in [true, false]:
		var gs := _game()
		var dm := DoctrineManager.new()
		var player: Religion = gs.get_player_religion()
		var idea := _add_idea(gs)
		assert_eq(dm.inbox_count(gs, player), 1)
		if finished:
			gs.game_outcome = GameOutcome.new()
		else:
			player.defeated_at_turn = 1
		assert_eq(dm.inbox_count(gs, player), 0)
		assert_false(dm.decide_idea(gs, idea, true))
		assert_eq(player.get_axis("A"), 50.0)
