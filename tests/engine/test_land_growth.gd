extends GutTest

# Spec 23 etap 9d-1: wzrost wiernych w pokoju i zaufanie za wspólną wojnę.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const ISLAM := "islam"
const SLAVS := "slavic_paganism"
const EAST := "eastern_christianity"
const WEST := "western_christianity"

var lm := LandManager.new()
var sm := SupportManager.new()
var dm := DiplomacyManager.new()

class QuietAI extends AIManager:
	func should_use_own_action() -> bool:
		return false

func _state() -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(ISLAM, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	return gs

func _province(gs: Node, id: String) -> Province:
	return gs.province_graph.get_province(id)

func _land(gs: Node, id: String, population: int, base: int) -> Province:
	var province := _province(gs, id)
	province.population = population
	province.base_population = base
	return province

func _war(gs: Node, attacker_id: String, defender_id: String) -> War:
	var war := War.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	war.casus_belli = WarManager.BORDER_DISPUTE_CB
	war.state = "BATTLING"
	gs.active_wars.append(war)
	return war

func _step(population: int, rate: float) -> int:
	return maxi(LandManager.GROWTH_MIN, roundi(population * rate))

func _trust(gs: Node, a: String, b: String) -> float:
	return dm.get_or_create_relation(gs, a, b).theological_trust

func test_the_loader_remembers_the_starting_population() -> void:
	var gs := _state()
	for province: Province in gs.province_graph.all_provinces():
		assert_eq(province.base_population, province.population, province.id)

func test_a_province_grows_by_a_percent_up_to_the_limit() -> void:
	var gs := _state()
	var big := _land(gs, "tracja", 1000, 1000)
	var small := _land(gs, "armenia", 50, 50)
	var near := _land(gs, "egipt", int(500 * LandManager.CAP_FACTOR) - 1, 500)
	var over := _land(gs, "libia", 900, 200)
	var unknown := _land(gs, "karthago", 300, 0)
	assert_eq(lm.population_cap(big), int(1000 * LandManager.CAP_FACTOR))
	assert_eq(lm.growth_per_turn(gs, big), _step(1000, LandManager.GROWTH_RATE))
	assert_eq(lm.growth_per_turn(gs, small), LandManager.GROWTH_MIN)
	assert_eq(lm.growth_per_turn(gs, near), 1)
	assert_eq(lm.growth_per_turn(gs, over), 0)
	assert_eq(lm.growth_block_reason(gs, over), "full")
	assert_eq(lm.growth_block_reason(gs, big), "")
	lm.grow(gs)
	assert_eq(big.population, 1000 + _step(1000, LandManager.GROWTH_RATE))
	assert_eq(small.population, 50 + LandManager.GROWTH_MIN)
	assert_eq(near.population, lm.population_cap(near))
	assert_eq(lm.growth_block_reason(gs, near), "full")
	assert_eq(over.population, 900, "nadwyżka nie przepada")
	assert_eq(unknown.population, 300, "bez wartości startowej nie rośnie")

func test_an_expelled_province_fills_up_again() -> void:
	var gs := _state()
	var empty := _land(gs, "tracja", 0, 300)
	lm.grow(gs)
	assert_eq(empty.population, LandManager.GROWTH_MIN)

func test_sides_and_supporters_of_a_war_do_not_grow() -> void:
	var gs := _state()
	var war := _war(gs, SLAVS, EAST)
	sm.add(gs, war, WEST, EAST, true)
	var before := {}
	for id: String in ["panonia", "tracja", "rzym", "persja"]:
		before[id] = _province(gs, id).population
	assert_eq(lm.growth_block_reason(gs, _province(gs, "panonia")), "war")
	assert_eq(lm.growth_block_reason(gs, _province(gs, "tracja")), "war")
	assert_eq(lm.growth_block_reason(gs, _province(gs, "rzym")), "support")
	assert_eq(lm.growth_per_turn(gs, _province(gs, "rzym")), 0)
	lm.grow(gs)
	for id: String in ["panonia", "tracja", "rzym"]:
		assert_eq(_province(gs, id).population, before[id], id)
	assert_gt(_province(gs, "persja").population, before["persja"], "kto nie walczy, rośnie")
	WarManager.new().conclude_peace(war, {}, gs)
	lm.grow(gs)
	for id: String in ["panonia", "tracja", "rzym"]:
		assert_gt(_province(gs, id).population, before[id], id)

func test_the_total_counts_every_own_province() -> void:
	var gs := _state()
	var expected := 0
	for province: Province in gs.province_graph.provinces_with_owner(EAST):
		expected += province.population
	assert_eq(lm.total_population(gs, EAST), expected)

func test_a_turn_grows_the_provinces_after_the_exodus() -> void:
	var gs := _state()
	var religion: Religion = gs.get_religion(ISLAM)
	religion.factions[0].tension = SchismManager.PHASE2_THRESHOLD + TurnManager.TENSION_MAX_GROWTH
	var province := _land(gs, "arabia_polnocna", 1000, 1000)
	var tm := TurnManager.new()
	tm.set_ai_override(QuietAI.new())
	tm.process_turn(gs)
	var left := 1000 - TurnManager.BELIEVER_EXODUS_PER_TURN
	assert_eq(province.population, left + _step(left, LandManager.GROWTH_RATE))

func test_two_enemies_of_the_same_religion_gain_trust() -> void:
	var gs := _state()
	_war(gs, SLAVS, EAST)
	_war(gs, ISLAM, EAST)
	var before := _trust(gs, SLAVS, ISLAM)
	lm.build_comrade_trust(gs)
	assert_eq(_trust(gs, SLAVS, ISLAM), before + LandManager.COMRADE_TRUST_PER_TURN)

func test_a_side_and_its_supporter_gain_trust() -> void:
	var gs := _state()
	var war := _war(gs, SLAVS, EAST)
	sm.add(gs, war, WEST, EAST, true)
	var before := _trust(gs, EAST, WEST)
	var enemies := _trust(gs, SLAVS, EAST)
	lm.build_comrade_trust(gs)
	assert_eq(_trust(gs, EAST, WEST), before + LandManager.COMRADE_TRUST_PER_TURN)
	assert_eq(_trust(gs, SLAVS, EAST), enemies)

func test_a_pair_gains_once_however_many_enemies_they_share() -> void:
	var gs := _state()
	for enemy: String in [EAST, WEST]:
		_war(gs, SLAVS, enemy)
		_war(gs, ISLAM, enemy)
	var before := _trust(gs, SLAVS, ISLAM)
	lm.build_comrade_trust(gs)
	assert_eq(_trust(gs, SLAVS, ISLAM), before + LandManager.COMRADE_TRUST_PER_TURN)

func test_no_trust_between_religions_fighting_each_other() -> void:
	var gs := _state()
	_war(gs, SLAVS, EAST)
	_war(gs, ISLAM, EAST)
	_war(gs, ISLAM, SLAVS)
	var direct := _trust(gs, SLAVS, ISLAM)
	lm.build_comrade_trust(gs)
	assert_eq(_trust(gs, SLAVS, ISLAM), direct)
	# Jeden pomaga przeciw drugiemu w innej wojnie: też walczą ze sobą.
	gs = _state()
	_war(gs, SLAVS, EAST)
	_war(gs, ISLAM, EAST)
	sm.add(gs, _war(gs, WEST, SLAVS), ISLAM, WEST, false)
	var helped := _trust(gs, SLAVS, ISLAM)
	lm.build_comrade_trust(gs)
	assert_eq(_trust(gs, SLAVS, ISLAM), helped)

func test_comrade_trust_stops_at_the_alliance_threshold() -> void:
	var gs := _state()
	_war(gs, SLAVS, EAST)
	_war(gs, ISLAM, EAST)
	var rel := dm.get_or_create_relation(gs, SLAVS, ISLAM)
	rel.theological_trust = DiplomacyManager.ALLIANCE_TRUST_THRESHOLD - 0.5
	lm.build_comrade_trust(gs)
	assert_eq(rel.theological_trust, DiplomacyManager.ALLIANCE_TRUST_THRESHOLD)
	rel.theological_trust = 70.0
	lm.build_comrade_trust(gs)
	assert_eq(rel.theological_trust, 70.0, "wyższego nie obniża")

func test_the_diplomacy_step_adds_comrade_trust() -> void:
	var gs := _state()
	_war(gs, SLAVS, EAST)
	_war(gs, ISLAM, EAST)
	var rel := dm.get_or_create_relation(gs, SLAVS, ISLAM)
	rel.theological_trust = 30.0
	TurnManager.new()._process_diplomacy(gs)
	assert_eq(rel.theological_trust, 30.0 + LandManager.COMRADE_TRUST_PER_TURN)
