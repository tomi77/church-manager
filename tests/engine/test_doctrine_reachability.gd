extends GutTest

const GameStateScript := preload("res://scripts/engine/GameState.gd")
const PLAYABLE: Array[String] = ["islam", "western_christianity", "eastern_christianity",
	"zoroastrianism", "coptic_christianity", "arabian_paganism", "slavic_paganism"]

class NoScholarAI extends AIManager:
	func should_feast() -> bool:
		return false
	func should_pray_grace() -> bool:
		return false
	func should_strike_disaster() -> bool:
		return false
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func should_preach(_religion: Religion) -> bool:
		return false	# utracone prowincje zablokowałyby schizmę

# Sobór przeciw pierwszej preferencji dominującej frakcji.
func _council_against_dominant(player_id: String) -> Array:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	autofree(gs)
	var r: Religion = gs.get_player_religion()
	var faction: Faction = r.dominant_faction()
	var pref: Dictionary = faction.axis_preferences[0]
	assert_true(DoctrineManager.new().perform(gs, r, DoctrineManager.ACTION_COUNCIL,
		pref["axis"], -int(pref["direction"])), player_id)
	return [gs, faction]

func _turns(gs: Node, count: int) -> void:
	seed(1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var tm := TurnManager.new()
	tm.set_ai_override(NoScholarAI.new(rng))
	for i in count:
		tm.process_turn(gs)

func test_one_council_wakes_the_dominant_faction() -> void:
	for player_id: String in PLAYABLE:
		var setup := _council_against_dominant(player_id)
		_turns(setup[0], 10)
		assert_gte(SchismManager.new().get_phase(setup[1]), 1, player_id)

func test_ignored_faction_eventually_splits() -> void:
	for player_id: String in PLAYABLE:
		var setup := _council_against_dominant(player_id)
		var gs: Node = setup[0]
		# Religia z jedną prowincją (islam) nie może się rozpaść (spec 23).
		if gs.province_graph.provinces_with_owner(player_id).size() < 2:
			continue
		_turns(gs, 45)
		var player_split: bool = gs.all_religions().any(
			func(r: Religion) -> bool: return r.parent_religion_id == player_id)
		assert_true(player_split, player_id + ": brak schizmy")
