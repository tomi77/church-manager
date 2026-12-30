extends GutTest

# Spec 23 etap 9d-1: świątynie.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const ISLAM := "islam"
const SLAVS := "slavic_paganism"
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const COPTS := "coptic_christianity"
const ZORO := "zoroastrianism"

var lm := LandManager.new()

# Bez losu: własne akcje i obrona przed kaznodziejami (stłumienie zatrzymałoby nawrócenie).
class QuietAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func should_use_own_action() -> bool:
		return false
	func should_react() -> bool:
		return false

# Gracz to islam. Prestiż po 300.
func _state() -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(ISLAM, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in gs.all_religions():
		religion.prestige = 300
	return gs

func _province(gs: Node, id: String) -> Province:
	return gs.province_graph.get_province(id)

func _temple(gs: Node, id: String, cost: int = LandManager.TEMPLE_COST) -> Province:
	var province := _province(gs, id)
	province.temple = true
	province.temple_cost = cost
	return province

func _war(gs: Node, attacker_id: String, defender_id: String) -> War:
	var war := War.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	war.casus_belli = WarManager.BORDER_DISPUTE_CB
	war.state = "BATTLING"
	gs.active_wars.append(war)
	return war

func _reason(gs: Node, religion_id: String, province_id: String) -> String:
	return lm.temple_block_reason(gs, gs.get_religion(religion_id), province_id)

func _build(gs: Node, religion_id: String, province_id: String) -> bool:
	return lm.build_temple(gs, gs.get_religion(religion_id), province_id)

func _events(gs: Node, kind: String) -> Array:
	return gs.turn_events.filter(func(e: Dictionary) -> bool: return e["kind"] == kind).map(
		func(e: Dictionary) -> Array: return [e["from_id"], e["province_id"]])

func _no_temple(province: Province) -> void:
	assert_false(province.temple, province.id)
	assert_eq(province.temple_done_turn, 0, province.id)
	assert_eq(province.temple_cost, 0, province.id)

func test_every_reason_blocks_the_build() -> void:
	var gs := _state()
	assert_eq(_reason(gs, EAST, "tracja"), "")
	assert_eq(_reason(gs, EAST, "rzym"), "not_owned")
	assert_eq(_reason(gs, EAST, "atlantyda"), "invalid")
	_temple(gs, "tracja")
	assert_eq(_reason(gs, EAST, "tracja"), "built")
	_province(gs, "anatolia").temple_done_turn = gs.current_turn + 1
	assert_eq(_reason(gs, EAST, "anatolia"), "busy")
	assert_eq(_reason(gs, EAST, "lewant"), "busy")
	_province(gs, "anatolia").temple_done_turn = 0
	var cost := lm.temple_cost(gs, EAST)
	gs.get_religion(EAST).prestige = cost - 1
	assert_eq(_reason(gs, EAST, "lewant"), "prestige")
	assert_false(_build(gs, EAST, "lewant"))
	_no_temple(_province(gs, "lewant"))
	gs.get_religion(EAST).prestige = cost
	assert_eq(_reason(gs, EAST, "lewant"), "")
	gs.get_religion(EAST).defeated_at_turn = 1
	assert_eq(_reason(gs, EAST, "lewant"), "game_over")
	gs.get_religion(EAST).defeated_at_turn = -1
	gs.game_outcome = GameOutcome.new()
	assert_eq(_reason(gs, EAST, "lewant"), "game_over")

func test_the_player_may_build_during_a_war() -> void:
	var gs := _state()
	_war(gs, ISLAM, EAST)
	assert_true(_build(gs, ISLAM, "arabia_polnocna"))

func test_the_cost_grows_with_standing_temples() -> void:
	var gs := _state()
	assert_eq(lm.temple_cost(gs, EAST), LandManager.TEMPLE_COST)
	_temple(gs, "tracja")
	_temple(gs, "anatolia")
	assert_eq(lm.temple_cost(gs, EAST), LandManager.TEMPLE_COST + 2 * LandManager.TEMPLE_COST_STEP)
	_province(gs, "tracja").change_owner(SLAVS)
	assert_eq(lm.temple_cost(gs, EAST), LandManager.TEMPLE_COST + LandManager.TEMPLE_COST_STEP)

func test_the_temple_stands_after_the_build_time() -> void:
	var gs := _state()
	var province := _province(gs, "tracja")
	var started: int = gs.current_turn
	assert_true(_build(gs, EAST, "tracja"))
	assert_eq(gs.get_religion(EAST).prestige, 300 - LandManager.TEMPLE_COST)
	assert_eq(province.temple_cost, LandManager.TEMPLE_COST)
	assert_eq(province.temple_done_turn, started + LandManager.TEMPLE_BUILD_TURNS)
	assert_eq(lm.temple_turns_left(gs, province), LandManager.TEMPLE_BUILD_TURNS)
	for i in LandManager.TEMPLE_BUILD_TURNS - 1:
		lm.advance_temples(gs)
		gs.advance_turn()
		assert_false(province.temple, "tura %d" % gs.current_turn)
	assert_eq(lm.temple_turns_left(gs, province), 1)
	lm.advance_temples(gs)
	gs.advance_turn()
	assert_eq(gs.current_turn, started + LandManager.TEMPLE_BUILD_TURNS)
	assert_true(province.temple)
	assert_eq(province.temple_done_turn, 0)
	assert_eq(lm.temple_turns_left(gs, province), 0)
	assert_eq(_events(gs, "temple_built"), [[EAST, "tracja"]])

func test_a_temple_speeds_up_growth_and_raises_the_limit() -> void:
	var gs := _state()
	var province := _temple(gs, "tracja")
	province.base_population = 1000
	province.population = 1000
	assert_eq(lm.population_cap(province), int(1000 * LandManager.TEMPLE_CAP_FACTOR))
	assert_eq(lm.growth_per_turn(gs, province), roundi(1000 * LandManager.TEMPLE_GROWTH_RATE))

func test_each_temple_gives_prestige_unless_the_religion_is_defeated() -> void:
	var gs := _state()
	_temple(gs, "tracja")
	_temple(gs, "anatolia")
	_temple(gs, "rzym")
	gs.get_religion(WEST).defeated_at_turn = 1
	lm.advance_temples(gs)
	assert_eq(gs.get_religion(EAST).prestige, 300 + 2 * LandManager.TEMPLE_PRESTIGE_PER_TURN)
	assert_eq(gs.get_religion(WEST).prestige, 300)

func test_a_turn_finishes_the_construction() -> void:
	var gs := _state()
	_province(gs, "arabia_polnocna").temple_done_turn = gs.current_turn + 1
	var tm := TurnManager.new()
	tm.set_ai_override(QuietAI.new())
	tm.process_turn(gs)
	assert_true(_province(gs, "arabia_polnocna").temple)
	assert_eq(_events(gs, "temple_built"), [[ISLAM, "arabia_polnocna"]])

func test_annexation_takes_the_temple_away() -> void:
	var gs := _state()
	var province := _temple(gs, "arabia_polnocna")
	var war := _war(gs, EAST, ISLAM)
	war.contested_provinces = ["arabia_polnocna"]
	var wm := WarManager.new()
	assert_true(wm.conclude_peace(war, wm.annexation_terms(war, gs), gs))
	_no_temple(province)
	assert_eq(_events(gs, "temple_lost"), [[ISLAM, "arabia_polnocna"]])
	assert_has(TurnManager.PLAYER_TURN_KINDS, "temple_lost")

func test_conversion_takes_the_construction_away() -> void:
	var gs := _state()
	var province := _province(gs, "karthago")
	province.temple_done_turn = gs.current_turn + 3
	province.temple_cost = LandManager.TEMPLE_COST
	province.pressure[WEST] = 100.0
	province.conversion_turns[WEST] = PreacherManager.CONVERSION_TURNS - 1
	PreacherManager.new().process(gs, QuietAI.new())
	assert_eq(province.owner, WEST)
	_no_temple(province)
	assert_eq(_events(gs, "temple_lost"), [[EAST, "karthago"]])

func test_a_schism_takes_the_temples_away() -> void:
	var gs := _state()
	for province: Province in gs.province_graph.provinces_with_owner(ZORO):
		_temple(gs, province.id)
	var parent: Religion = gs.get_religion(ZORO)
	parent.factions[0].influence = 0.5
	var child := SchismManager.new().trigger_schism(parent.factions[0], parent, gs)
	var moved: Array = gs.province_graph.provinces_with_owner(child.id)
	assert_gt(moved.size(), 0)
	for province: Province in moved:
		_no_temple(province)
	for province: Province in gs.province_graph.provinces_with_owner(ZORO):
		assert_true(province.temple, province.id)
	assert_eq(_events(gs, "temple_lost").size(), moved.size())

func test_temple_costs_count_towards_hegemony_on_both_sides() -> void:
	var gs := _state()
	for religion: Religion in gs.all_religions():
		religion.prestige = 10
	var east: Religion = gs.get_religion(EAST)
	var zoro: Religion = gs.get_religion(ZORO)
	# Drugi ma na świątynię; lider najpierw za mało na hegemonię, potem akurat tyle.
	var second := LandManager.TEMPLE_COST * 2
	var enough := ceili(VictoryManager.PRESTIGE_HEGEMONY_RATIO * second)
	east.prestige = enough - 1
	zoro.prestige = second
	var vm := VictoryManager.new()
	assert_false(vm._condition_met("prestige_hegemony", east, gs))
	# Drugi w rankingu wydaje na świątynię: nikt od tego nie zyskuje przewagi.
	assert_true(_build(gs, ZORO, "persja"))
	assert_eq(lm.renown(gs, zoro), second)
	assert_false(vm._condition_met("prestige_hegemony", east, gs))
	# Lider też niczego nie traci, także w trakcie budowy.
	east.prestige = enough
	assert_true(_build(gs, EAST, "tracja"))
	assert_eq(lm.renown(gs, east), enough)
	assert_true(vm._condition_met("prestige_hegemony", east, gs))
	vm.update_counters(gs)
	assert_eq(gs.victory_progress[EAST]["prestige_hegemony_turns"], 1)
	assert_string_contains(vm.victory_rule("prestige_hegemony", gs), "świątyń")

func test_temple_costs_do_not_count_for_the_western_victory_or_the_army() -> void:
	var gs := _state()
	var west: Religion = gs.get_religion(WEST)
	for id: String in ["lewant", "anatolia", "tracja"]:
		_province(gs, id).change_owner(WEST)
	west.prestige = VictoryManager.WESTERN_PRESTIGE_REQUIRED - 1
	var war := _war(gs, WEST, SLAVS)
	var strength := WarManager.new().compute_army_strength(west, null, war, gs)
	_temple(gs, "rzym")
	assert_false(VictoryManager.new()._condition_met("western_reformation", west, gs))
	assert_eq(WarManager.new().compute_army_strength(west, null, war, gs), strength)

func _npc_turn(gs: Node, ai: AIManager) -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(ai)
	tm._npc_build_temples(gs)

# Ziarno, którego pierwszy rzut spełnia warunek względem szansy budowy.
func _ai(below: bool) -> AIManager:
	for seed_value in 1000:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		if (rng.randf() < LandManager.NPC_TEMPLE_CHANCE) == below:
			rng.seed = seed_value
			return AIManager.new(rng)
	return null

class EagerBuilder extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func should_build_temple() -> bool:
		return true

func _constructions(gs: Node, religion_id: String) -> Array:
	return gs.province_graph.provinces_with_owner(religion_id).filter(
		func(p: Province) -> bool: return p.temple_done_turn > 0).map(func(p: Province) -> String: return p.id)

func test_npcs_build_in_their_most_populous_province() -> void:
	var gs := _state()
	_npc_turn(gs, EagerBuilder.new())
	assert_eq(_constructions(gs, EAST), ["konstantynopol"])
	assert_eq(_constructions(gs, ISLAM), [], "za gracza nikt nie buduje")
	_npc_turn(gs, EagerBuilder.new())
	assert_eq(_constructions(gs, EAST).size(), 1, "jedna budowa naraz")

func test_npcs_follow_the_roll() -> void:
	var gs := _state()
	for religion: Religion in gs.all_religions():
		if religion.id != ZORO:
			religion.prestige = 0
	_npc_turn(gs, _ai(false))
	assert_eq(_constructions(gs, ZORO), [])
	_npc_turn(gs, _ai(true))
	assert_eq(_constructions(gs, ZORO).size(), 1)

func test_npcs_do_not_build_in_war_or_without_a_reserve() -> void:
	var gs := _state()
	var war := _war(gs, SLAVS, EAST)
	SupportManager.new().add(gs, war, WEST, EAST, true)
	gs.get_religion(ZORO).prestige = LandManager.TEMPLE_COST + LandManager.NPC_TEMPLE_RESERVE - 1
	gs.get_religion(COPTS).prestige = LandManager.TEMPLE_COST + LandManager.NPC_TEMPLE_RESERVE
	_npc_turn(gs, EagerBuilder.new())
	for id: String in [SLAVS, EAST, WEST, ZORO]:
		assert_eq(_constructions(gs, id), [], id)
	assert_eq(_constructions(gs, COPTS).size(), 1)

func test_the_west_keeps_the_prestige_its_victory_needs() -> void:
	var gs := _state()
	var west: Religion = gs.get_religion(WEST)
	west.prestige = VictoryManager.WESTERN_PRESTIGE_REQUIRED + LandManager.TEMPLE_COST - 1
	_npc_turn(gs, EagerBuilder.new())
	assert_eq(_constructions(gs, WEST), [])
	west.prestige += 1
	_npc_turn(gs, EagerBuilder.new())
	assert_eq(_constructions(gs, WEST).size(), 1)
	assert_eq(west.prestige, VictoryManager.WESTERN_PRESTIGE_REQUIRED)

# Cała tura bez losu; NPC buduje zawsze, gdy może.
class TurnBuilder extends QuietAI:
	func should_build_temple() -> bool:
		return true
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func should_start_diplomacy() -> bool:
		return false

func _rich_state() -> Node:
	var gs := _state()
	for religion: Religion in gs.all_religions():
		religion.prestige = 1000
	return gs

func _turn(gs: Node) -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(TurnBuilder.new())
	tm.process_turn(gs)

func test_npcs_build_in_a_real_turn_and_finish_together_with_the_player() -> void:
	var gs := _rich_state()
	assert_true(_build(gs, ISLAM, "arabia_polnocna"))
	_turn(gs)
	assert_eq(_constructions(gs, EAST), ["konstantynopol"])
	assert_eq(_province(gs, "konstantynopol").temple_done_turn, _province(gs, "arabia_polnocna").temple_done_turn)
	for i in LandManager.TEMPLE_BUILD_TURNS - 2:
		_turn(gs)
	assert_false(_province(gs, "konstantynopol").temple)
	assert_false(_province(gs, "arabia_polnocna").temple)
	_turn(gs)
	assert_true(_province(gs, "konstantynopol").temple)
	assert_true(_province(gs, "arabia_polnocna").temple)

# Najpierw kończą się budowy, potem NPC zleca następne: w turze ukończenia może już zacząć nową.
func test_an_npc_starts_the_next_temple_in_the_turn_the_last_one_is_done() -> void:
	var gs := _rich_state()
	_province(gs, "konstantynopol").temple_done_turn = gs.current_turn + 1
	_turn(gs)
	assert_true(_province(gs, "konstantynopol").temple)
	assert_eq(_constructions(gs, EAST).size(), 1)
