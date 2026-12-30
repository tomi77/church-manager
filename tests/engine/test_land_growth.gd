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
	func should_pray_grace() -> bool:
		return false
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

# --- Prognoza zmiany na najbliższą turę ---

class StillAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func should_use_own_action() -> bool:
		return false
	func should_react() -> bool:
		return false
	func should_build_temple() -> bool:
		return false
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func should_start_diplomacy() -> bool:
		return false
	func should_attack_in_war(_striker: Religion, _war: War) -> bool:
		return false

func _forecast_state() -> Node:
	var gs: Node = preload("res://scripts/engine/GameState.gd").new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("islam", ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	return gs

func _assert_forecast_comes_true(gs: Node) -> Dictionary:
	var land := LandManager.new()
	var expected := {}
	var before := {}
	for province: Province in gs.province_graph.all_provinces():
		expected[province.id] = land.forecast_change(gs, province)
		before[province.id] = province.population
	var tm := TurnManager.new()
	tm.set_ai_override(StillAI.new())
	tm.process_turn(gs)
	for province: Province in gs.province_graph.all_provinces():
		assert_eq(province.population - before[province.id], expected[province.id], province.id)
	return expected

func test_the_forecast_matches_the_turn() -> void:
	_assert_forecast_comes_true(_forecast_state())

func test_the_forecast_counts_the_exodus_also_in_war_and_at_the_cap() -> void:
	for at_war: bool in [false, true]:
		var gs := _forecast_state()
		gs.get_religion("islam").factions[0].tension = SchismManager.PHASE2_THRESHOLD + 5.0
		if at_war:
			var war := War.new()
			war.attacker_id = "islam"
			war.defender_id = "zoroastrianism"
			war.state = "MOBILIZING"
			gs.active_wars.append(war)
		var full: Province = gs.province_graph.provinces_with_owner("islam")[0]
		full.population = LandManager.new().population_cap(full) + 100
		var expected := _assert_forecast_comes_true(gs)
		assert_eq(expected[full.id], -TurnManager.BELIEVER_EXODUS_PER_TURN)

# Napięcie tuż pod progiem przekracza go dopiero w kroku tury.
func test_the_forecast_sees_the_tension_step() -> void:
	var gs := _forecast_state()
	var islam: Religion = gs.get_religion("islam")
	var faction: Faction = islam.factions[0]
	for pref: Dictionary in faction.axis_preferences:
		islam.axes[pref["axis"]] = 0.0 if pref["direction"] > 0 else 100.0
	faction.tension = SchismManager.PHASE2_THRESHOLD - 0.1
	assert_gt(TurnManager.next_tension(islam, faction), SchismManager.PHASE2_THRESHOLD)
	var province: Province = gs.province_graph.provinces_with_owner("islam")[0]
	province.population = LandManager.new().population_cap(province) + 100
	assert_eq(_assert_forecast_comes_true(gs)[province.id], -TurnManager.BELIEVER_EXODUS_PER_TURN)

# NPC łagodzi napiętą frakcję przed odpływem, więc u niego nikt nie ubywa.
func test_the_forecast_knows_the_npc_concession() -> void:
	var gs := _forecast_state()
	var east: Religion = gs.get_religion("eastern_christianity")
	east.factions[0].tension = SchismManager.PHASE2_THRESHOLD + 5.0
	east.prestige = 100
	var province: Province = gs.province_graph.provinces_with_owner(east.id)[0]
	assert_gt(_assert_forecast_comes_true(gs)[province.id], 0)
