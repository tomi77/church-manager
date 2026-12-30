extends GutTest

# Spec 23 etap 9d-2: kataklizmy.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const ISLAM := "islam"
const QUAKE := DisasterManager.EARTHQUAKE
const FAMINE := DisasterManager.FAMINE
const PLAGUE := DisasterManager.PLAGUE
const START := DisasterManager.QUIET_TURNS + 1

var dm := DisasterManager.new()
var lm := LandManager.new()

# Wszystkie losy kataklizmów ustawiane z testu; reszta NPC stoi.
class ScriptedAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	var strike := false
	var province_id := ""
	var kind := ""
	var destroy := false
	var spread := false
	func should_strike_disaster() -> bool:
		return strike
	func choose_disaster_province(provinces: Array) -> Province:
		for province: Province in provinces:
			if province.id == province_id:
				return province
		return null
	func choose_disaster_kind() -> String:
		return kind
	func should_destroy_temple() -> bool:
		return destroy
	func should_spread_plague() -> bool:
		return spread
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

var ai: ScriptedAI

func before_each() -> void:
	ai = ScriptedAI.new()

func _state() -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(ISLAM, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	gs.current_turn = START
	for province: Province in graph.all_provinces():
		province.population = 1000
		province.base_population = 1000
	return gs

func _own(gs: Node) -> Province:
	return gs.province_graph.provinces_with_owner(ISLAM)[0]

func _neighbors(gs: Node, province: Province) -> Array:
	return gs.province_graph.get_neighbors(province.id).map(
		func(id: String) -> Province: return gs.province_graph.get_province(id))

func _affected(gs: Node) -> Array:
	return gs.province_graph.all_provinces().filter(func(p: Province) -> bool: return p.disaster != "")

# Rozliczenie samych kataklizmów: krok i przejście do następnej tury.
func _settle(gs: Node) -> void:
	dm.process(gs, ai)
	gs.advance_turn()

# Wybuch w rozliczeniu bieżącej tury, jak w process_turn.
func _strike(gs: Node, province: Province, kind: String) -> bool:
	var started := dm.start(gs, province, kind, ai)
	gs.advance_turn()
	return started

func _events(gs: Node, kind: String) -> Array:
	return gs.turn_events.filter(func(e: Dictionary) -> bool: return e["kind"] == kind)

func test_nothing_strikes_in_the_quiet_turns() -> void:
	var gs := _state()
	ai.strike = true
	ai.province_id = _own(gs).id
	ai.kind = FAMINE
	gs.current_turn = 1
	while gs.current_turn <= DisasterManager.QUIET_TURNS:
		_settle(gs)
		assert_eq(_affected(gs).size(), 0, "tura %d" % (gs.current_turn - 1))
	_settle(gs)
	assert_eq(_own(gs).disaster, FAMINE)

func test_the_ai_roll_uses_its_own_generator() -> void:
	var first := RandomNumberGenerator.new()
	var second := RandomNumberGenerator.new()
	first.seed = 7
	second.seed = 7
	var a := AIManager.new(first)
	var b := AIManager.new(second)
	var rolls_a: Array = []
	var rolls_b: Array = []
	for i in 100:
		rolls_a.append([a.should_strike_disaster(), a.choose_disaster_kind()])
		rolls_b.append([b.should_strike_disaster(), b.choose_disaster_kind()])
	assert_eq(rolls_a, rolls_b)
	for kind: String in DisasterManager.KINDS:
		assert_true(rolls_a.any(func(r: Array) -> bool: return r[1] == kind), kind)

# Głód i zaraza: pierwszy ubytek w turze wybuchu, razem tyle ubytków, ile trwa; gracz widzi kataklizm
# w turach po wszystkich ubytkach oprócz ostatniego.
func _check_lasting(kind: String) -> void:
	var gs := _state()
	var province := _own(gs)
	var turns: int = DisasterManager.LASTING_TURNS
	var expected := 1000
	var dead := roundi(expected * DisasterManager.LOSS_RATES[kind])
	assert_true(_strike(gs, province, kind))
	expected -= dead
	assert_eq(province.population, expected, "pierwszy ubytek od razu")
	for i in range(1, turns):
		assert_eq(province.disaster, kind, "gracz może się modlić po ubytku %d" % i)
		assert_eq(dm.turns_left(gs, province), turns - i)
		assert_eq(dm.turn_loss(province, province.population), roundi(expected * DisasterManager.LOSS_RATES[kind]))
		_settle(gs)
		expected -= roundi(expected * DisasterManager.LOSS_RATES[kind])
		assert_eq(province.population, expected, "ubytek %d" % (i + 1))
	assert_eq(province.disaster, "", "kończy się razem z ostatnim ubytkiem")
	assert_eq(province.disaster_losses, 0)
	assert_eq(dm.turns_left(gs, province), 0)
	_settle(gs)
	assert_eq(province.population, expected, "potem już nic nie ginie")

func test_famine_takes_the_faithful_four_times() -> void:
	assert_eq(DisasterManager.LASTING_TURNS, 4)
	_check_lasting(FAMINE)

func test_plague_takes_the_faithful_four_times() -> void:
	_check_lasting(PLAGUE)

func test_an_earthquake_kills_once_and_stays_for_the_prayer_turns() -> void:
	var gs := _state()
	var province := _own(gs)
	assert_true(_strike(gs, province, QUAKE))
	var dead := roundi(1000 * DisasterManager.EARTHQUAKE_LOSS_RATE)
	assert_eq(province.population, 1000 - dead)
	assert_eq(province.disaster_losses, dead)
	var seen := 0
	while province.disaster == QUAKE:
		seen += 1
		assert_eq(dm.turns_left(gs, province), DisasterManager.EARTHQUAKE_PRAYER_TURNS - seen + 1)
		assert_eq(dm.turn_loss(province, province.population), 0)
		_settle(gs)
	assert_eq(seen, DisasterManager.EARTHQUAKE_PRAYER_TURNS)
	assert_eq(province.population, 1000 - dead)
	assert_eq(province.disaster_losses, 0)

func test_a_disaster_stops_at_half_of_the_starting_faithful() -> void:
	var gs := _state()
	var province := _own(gs)
	province.population = 511
	province.base_population = 1001
	_strike(gs, province, PLAGUE)
	for i in DisasterManager.LASTING_TURNS:
		_settle(gs)
	assert_eq(province.population, 501, "nie poniżej połowy")
	var quake: Province = _neighbors(gs, province)[0]
	quake.population = 100
	assert_true(_strike(gs, quake, QUAKE))
	assert_eq(quake.population, 100, "już poniżej połowy: nikt nie ginie")

func test_a_province_without_faithful_gets_no_disaster() -> void:
	var gs := _state()
	var province := _own(gs)
	province.base_population = 0
	assert_false(_strike(gs, province, QUAKE))
	province.base_population = 1000
	province.population = 0
	assert_false(_strike(gs, province, FAMINE))
	assert_eq(province.disaster, "")

func test_a_province_has_one_disaster_at_a_time() -> void:
	var gs := _state()
	var province := _own(gs)
	_strike(gs, province, FAMINE)
	ai.strike = true
	ai.province_id = province.id
	ai.kind = QUAKE
	_settle(gs)
	assert_eq(province.disaster, FAMINE)
	assert_eq(_affected(gs).size(), 1)

func test_plague_leaves_immunity_for_a_while() -> void:
	var gs := _state()
	var province := _own(gs)
	_strike(gs, province, PLAGUE)
	while province.disaster != "":
		_settle(gs)
	var ended: int = gs.current_turn - 1
	gs.current_turn = ended + DisasterManager.PLAGUE_IMMUNITY_TURNS
	assert_false(dm.start(gs, province, PLAGUE, ai), "ostatnia tura odporności")
	gs.current_turn += 1
	assert_true(dm.start(gs, province, PLAGUE, ai))

func test_immunity_does_not_stop_famine_and_famine_leaves_none() -> void:
	var gs := _state()
	var province := _own(gs)
	province.plague_immune_until = gs.current_turn + 5
	assert_true(_strike(gs, province, FAMINE))
	while province.disaster != "":
		_settle(gs)
	assert_true(dm.start(gs, province, PLAGUE, ai) == false, "odporność z wcześniej dalej działa")
	province.plague_immune_until = 0
	assert_true(dm.start(gs, province, PLAGUE, ai))

func test_plague_spreads_to_one_neighbour_a_turn_also_foreign() -> void:
	var gs := _state()
	var province := _own(gs)
	for neighbor: Province in _neighbors(gs, province):
		neighbor.owner = "zoroastrianism"
	_strike(gs, province, PLAGUE)
	assert_eq(_affected(gs).size(), 1, "w turze wybuchu nie przechodzi")
	ai.spread = true
	_settle(gs)
	var infected := _affected(gs)
	assert_eq(infected.size(), 2, "zarażona w tym rozliczeniu nie zaraża dalej")
	var other: Province = infected.filter(func(p: Province) -> bool: return p != province)[0]
	assert_has(_neighbors(gs, province), other)
	assert_eq(other.disaster, PLAGUE)
	assert_eq(other.population, 1000 - roundi(1000 * DisasterManager.LOSS_RATES[PLAGUE]))
	var spread := _events(gs, "plague_spread")
	assert_eq(spread.size(), 1)
	assert_eq([spread[0]["from_id"], spread[0]["to_id"], spread[0]["province_id"], spread[0]["third_id"]],
		[other.owner, ISLAM, other.id, province.id])
	assert_eq(spread[0]["amount"], other.disaster_losses)

func test_plague_skips_immune_and_affected_neighbours() -> void:
	var gs := _state()
	var province := _own(gs)
	_strike(gs, province, PLAGUE)
	var neighbors := _neighbors(gs, province)
	for neighbor: Province in neighbors:
		neighbor.plague_immune_until = gs.current_turn + 10
	neighbors[0].plague_immune_until = 0
	neighbors[0].disaster = FAMINE
	neighbors[0].disaster_end_turn = gs.current_turn + 10
	ai.spread = true
	_settle(gs)
	assert_eq(_affected(gs).size(), 2)
	assert_eq(neighbors[0].disaster, FAMINE)

func test_the_last_loss_can_still_spread_the_plague() -> void:
	var gs := _state()
	var province := _own(gs)
	_strike(gs, province, PLAGUE)
	for i in DisasterManager.LASTING_TURNS - 2:
		_settle(gs)
	ai.spread = true
	_settle(gs)
	assert_eq(province.disaster, "")
	assert_eq(_affected(gs).size(), 1)

func test_a_new_owner_keeps_the_disaster() -> void:
	var gs := _state()
	var province := _own(gs)
	_strike(gs, province, FAMINE)
	var population := province.population
	var losses := province.disaster_losses
	province.change_owner("zoroastrianism")
	assert_eq(province.disaster, FAMINE)
	assert_eq(province.disaster_losses, losses)
	_settle(gs)
	assert_lt(province.population, population)
	assert_eq(_events(gs, "disaster_losses")[0]["from_id"], "zoroastrianism")

func test_an_earthquake_can_destroy_the_temple() -> void:
	var gs := _state()
	var province := _own(gs)
	province.temple = true
	province.temple_cost = LandManager.TEMPLE_COST
	var religion: Religion = gs.get_religion(ISLAM)
	ai.destroy = true
	_strike(gs, province, QUAKE)
	assert_false(province.temple)
	assert_eq(lm.renown(gs, religion), religion.prestige, "koszt nie liczy się już do hegemonii")
	var lost := _events(gs, "temple_lost")
	assert_eq(lost.size(), 1)
	assert_eq([lost[0]["from_id"], lost[0]["province_id"], lost[0]["third_id"]], [ISLAM, province.id, QUAKE])

func test_an_earthquake_can_spare_the_temple_and_never_stops_a_construction() -> void:
	var gs := _state()
	var province := _own(gs)
	province.temple = true
	_strike(gs, province, QUAKE)
	assert_true(province.temple)
	var building: Province = _neighbors(gs, province)[0]
	building.temple_done_turn = gs.current_turn + 3
	building.temple_cost = LandManager.TEMPLE_COST
	ai.destroy = true
	_strike(gs, building, QUAKE)
	assert_gt(building.temple_done_turn, 0)
	assert_eq(building.temple_cost, LandManager.TEMPLE_COST)
	assert_eq(_events(gs, "temple_lost").size(), 0)

func test_events_tell_the_start_the_losses_and_the_end() -> void:
	var gs := _state()
	var province := _own(gs)
	_strike(gs, province, FAMINE)
	var started := _events(gs, "disaster_started")
	assert_eq([started[0]["from_id"], started[0]["province_id"], started[0]["third_id"], started[0]["amount"]],
		[ISLAM, province.id, FAMINE, 1000 - province.population])
	for i in DisasterManager.LASTING_TURNS - 1:
		_settle(gs)
	var losses := _events(gs, "disaster_losses")
	assert_eq(losses.size(), DisasterManager.LASTING_TURNS - 1)
	assert_eq(losses[0]["third_id"], FAMINE)
	var ended := _events(gs, "disaster_ended")
	assert_eq(ended.size(), 1)
	assert_eq([ended[0]["from_id"], ended[0]["province_id"], ended[0]["third_id"]], [ISLAM, province.id, FAMINE])

func test_famine_and_plague_stop_growth_through_the_last_loss() -> void:
	var gs := _state()
	var province := _own(gs)
	assert_eq(lm.growth_block_reason(gs, province), "")
	_strike(gs, province, FAMINE)
	assert_eq(lm.growth_block_reason(gs, province), "disaster")
	assert_eq(lm.growth_per_turn(gs, province), 0)
	assert_has(ProvinceDetailHeader.NO_GROWTH_TEXTS, "disaster")	# panel prowincji pokazuje ten powód
	for i in DisasterManager.LASTING_TURNS - 2:
		_settle(gs)
	dm.process(gs, ai)	# ostatni ubytek i koniec; wzrost w tym samym rozliczeniu dalej stoi
	assert_eq(province.disaster, "")
	assert_eq(lm.growth_block_reason(gs, province), "disaster")
	gs.advance_turn()
	assert_eq(lm.growth_block_reason(gs, province), "")

func test_an_earthquake_does_not_stop_growth() -> void:
	var gs := _state()
	_strike(gs, _own(gs), QUAKE)
	assert_eq(lm.growth_block_reason(gs, _own(gs)), "")

func test_the_forecast_matches_the_settlement() -> void:
	var gs := _state()
	var province := _own(gs)
	_strike(gs, province, PLAGUE)
	var tm := TurnManager.new()
	tm.set_ai_override(ai)
	for i in DisasterManager.LASTING_TURNS + 1:
		var expected := province.population + lm.forecast_change(gs, province)
		tm.process_turn(gs)
		assert_eq(province.population, expected, "rozliczenie %d" % i)

func test_a_turn_strikes_after_the_quiet_turns() -> void:
	var gs := _state()
	var province := _own(gs)
	ai.strike = true
	ai.province_id = province.id
	ai.kind = FAMINE
	var tm := TurnManager.new()
	tm.set_ai_override(ai)
	tm.process_turn(gs)
	assert_eq(province.disaster, FAMINE)
	assert_eq(_events(gs, "disaster_started").size(), 1)
	assert_eq(province.population, 1000 - roundi(1000 * DisasterManager.LOSS_RATES[FAMINE]), "bez wzrostu")

# Stałe ziarno i szeroki przedział wokół stałej.
func test_the_rolls_have_their_frequencies() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var real := AIManager.new(rng)
	for row: Array in [[real.should_strike_disaster, DisasterManager.CHANCE],
			[real.should_destroy_temple, DisasterManager.EARTHQUAKE_TEMPLE_CHANCE],
			[real.should_spread_plague, DisasterManager.PLAGUE_SPREAD_CHANCE]]:
		var hits := 0
		for i in 10000:
			if (row[0] as Callable).call():
				hits += 1
		assert_almost_eq(hits / 10000.0, row[1], 0.02, str(row[0]))

func test_different_provinces_are_drawn() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var real := AIManager.new(rng)
	var provinces: Array = _state().province_graph.all_provinces()
	var drawn := {}
	for i in 2000:
		drawn[real.choose_disaster_province(provinces).id] = true
	assert_eq(drawn.size(), provinces.size())

func test_the_forecast_matches_with_exodus_and_plague_at_once() -> void:
	var gs := _state()
	var province := _own(gs)
	gs.get_religion(ISLAM).factions[0].tension = SchismManager.PHASE2_THRESHOLD + 5.0
	_strike(gs, province, PLAGUE)
	var tm := TurnManager.new()
	tm.set_ai_override(ai)
	for i in 3:
		var expected := province.population + lm.forecast_change(gs, province)
		assert_lt(expected, province.population - TurnManager.BELIEVER_EXODUS_PER_TURN, "odpływ i zaraza naraz")
		tm.process_turn(gs)
		assert_eq(province.population, expected, "rozliczenie %d" % i)
