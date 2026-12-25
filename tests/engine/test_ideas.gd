extends GutTest

# Spec 23 etap 4: uczeni, misjonarze i idee.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const ISLAM := "islam"
const WEST := "western_christianity"

# Bez uczonych NPC i nowych wojen: osie zmieniają tylko badane idee.
class QuietAI extends AIManager:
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
	dm.get_or_create_relation(gs, ISLAM, WEST).theological_trust = 40.0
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
