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
