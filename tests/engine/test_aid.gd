extends GutTest

# Spec 23 etap 9f: pomoc przy kataklizmie.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const SLAVS := "slavic_paganism"
const WEST := "western_christianity"
const COPTS := "coptic_christianity"
const FAMINE := DisasterManager.FAMINE
const PEOPLE := AidManager.PEOPLE

var aid := AidManager.new()

# Nikt poza pomocą nic nie losuje.
class HelpfulAI extends AIManager:
	var helps := true
	func should_send_aid() -> bool:
		return helps
	func should_strike_disaster() -> bool:
		return false
	func should_spread_plague() -> bool:
		return false
	func should_destroy_temple() -> bool:
		return false

func _state(player_id: String = SLAVS) -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	gs.current_turn = DisasterManager.QUIET_TURNS + 1
	for province: Province in graph.all_provinces():
		province.population = 1000
		province.base_population = 1000
	return gs

func _strike(state: Node, id: String, kind: String = FAMINE) -> Province:
	var province: Province = state.province_graph.get_province(id)
	DisasterManager.new().start(state, province, kind, HelpfulAI.new())
	return province

func _rel(state: Node, a: String, b: String) -> RelationState:
	return DiplomacyManager.new().get_or_create_relation(state, a, b)

func _total(state: Node) -> int:
	var sum := 0
	for province: Province in state.province_graph.all_provinces():
		sum += province.population
	return sum

func test_people_really_move_and_stay() -> void:
	var state := _state()
	var target := _strike(state, "italia_polnocna")
	var home := aid.source(state, SLAVS, target.id)
	assert_true(state.province_graph.are_neighbors(home.id, target.id), "ruszają z najbliższej prowincji")
	var before := [_total(state), home.population, target.population, state.get_religion(SLAVS).prestige]
	assert_true(aid.send(state, state.get_religion(SLAVS), target.id))
	assert_eq([_total(state), home.population, target.population, state.get_religion(SLAVS).prestige],
		[before[0], before[1] - PEOPLE, before[2] + PEOPLE, before[3]])
	DisasterManager.new().end(target, state.current_turn)
	assert_eq(target.population, before[2] + PEOPLE, "zostają po kataklizmie")

func test_pressure_is_the_share_of_newcomers() -> void:
	for row: Array in [[950, 5.0], [350, 12.5], [50, AidManager.MAX_PRESSURE]]:
		var state := _state()
		var target := _strike(state, "italia_polnocna")
		target.population = row[0]
		target.pressure[SLAVS] = 20.0
		assert_true(aid.send(state, state.get_religion(SLAVS), target.id))
		assert_almost_eq(target.get_pressure(SLAVS), 20.0 + row[1], 0.001)

func test_relations_improve_and_the_change_is_remembered() -> void:
	var state := _state()
	var target := _strike(state, "italia_polnocna")
	var rel := _rel(state, SLAVS, WEST)
	rel.theological_trust = 20.0
	rel.military_tension = 30.0
	aid.send(state, state.get_religion(SLAVS), target.id)
	assert_eq([rel.theological_trust, rel.military_tension], [20.0 + AidManager.TRUST, 30.0 - AidManager.TENSION_DROP])
	assert_eq([rel.last_trust_reason, rel.last_trust_actor_id, rel.last_trust_change], ["aid", SLAVS, AidManager.TRUST])

func test_the_effect_is_limited_and_matches_what_happens() -> void:
	var state := _state()
	var target := _strike(state, "italia_polnocna")
	var rel := _rel(state, SLAVS, WEST)
	rel.theological_trust = 95.0
	rel.military_tension = 4.0
	target.pressure[SLAVS] = 98.0
	assert_eq(aid.effect(state, SLAVS, target), {"pressure": 2.0, "trust": 5.0, "tension": 4.0})
	aid.send(state, state.get_religion(SLAVS), target.id)
	assert_eq([target.get_pressure(SLAVS), rel.theological_trust, rel.military_tension], [100.0, 100.0, 0.0])

func test_sacred_fire_lets_people_in_but_not_their_pressure() -> void:
	var state := _state()
	var target := _strike(state, "italia_polnocna")
	target.pressure[SLAVS] = 20.0
	target.protected_until = state.current_turn + 3
	assert_true(aid.send(state, state.get_religion(SLAVS), target.id))
	assert_eq(target.get_pressure(SLAVS), 20.0)
	assert_eq(target.population, 980 + PEOPLE)
	assert_eq(state.turn_events[-1]["third_id"], "", "podsumowanie nie obiecuje presji")

func test_who_can_be_helped() -> void:
	var state := _state()
	var slavs: Religion = state.get_religion(SLAVS)
	var target: Province = state.province_graph.get_province("italia_polnocna")
	assert_eq(aid.block_reason(state, slavs, target.id), "no_disaster")
	assert_eq(aid.block_reason(state, slavs, "nie_ma"), "invalid")
	_strike(state, target.id)
	assert_eq(aid.block_reason(state, slavs, target.id), "")
	assert_eq(aid.block_reason(state, slavs, _strike(state, "morawy").id), "own")
	var war := War.new()
	war.attacker_id = WEST
	war.defender_id = SLAVS
	state.active_wars.append(war)
	assert_eq(aid.block_reason(state, slavs, target.id), "war")
	state.active_wars.clear()
	slavs.defeated_at_turn = 5
	assert_eq(aid.block_reason(state, slavs, target.id), "game_over")
	slavs.defeated_at_turn = -1
	for province: Province in state.province_graph.provinces_with_owner(SLAVS):
		province.population = 500 + PEOPLE - 1
	assert_eq(aid.block_reason(state, slavs, target.id), "people")
	assert_false(aid.send(state, slavs, target.id))
	state.province_graph.get_province("nowogrod").population += 1
	assert_eq(aid.source(state, SLAVS, target.id).id, "nowogrod", "bliższych nie stać")

func test_once_for_every_disaster_and_religion() -> void:
	var state := _state()
	var target := _strike(state, "italia_polnocna")
	var slavs: Religion = state.get_religion(SLAVS)
	assert_true(aid.send(state, slavs, target.id))
	assert_eq(aid.block_reason(state, slavs, target.id), "sent")
	assert_false(aid.send(state, slavs, target.id))
	assert_true(aid.send(state, state.get_religion(COPTS), target.id), "inna religia też może pomóc")
	DisasterManager.new().end(target, state.current_turn)
	assert_eq(target.aided_by, {})
	_strike(state, target.id)
	assert_eq(aid.block_reason(state, slavs, target.id), "", "następny kataklizm")

func test_npc_helps_only_whom_it_trusts() -> void:
	for row: Array in [[AidManager.NPC_MIN_TRUST, false], [AidManager.NPC_MIN_TRUST + 1.0, true]]:
		var state := _state()
		var target := _strike(state, "morawy")
		for religion: Religion in state.all_religions():
			if religion.id != SLAVS:
				_rel(state, religion.id, SLAVS).theological_trust = row[0] if religion.id == WEST else 0.0
		TurnManager.new()._npc_send_aid(state)	# bez podstawionego AI: los może nie wypaść, ale nie może złamać zasad
		assert_true(target.aided_by.keys().all(func(id: String) -> bool: return row[1] and id == WEST))
		target.aided_by.clear()
		var turns := TurnManager.new()
		turns.set_ai_override(HelpfulAI.new())
		turns._npc_send_aid(state)
		assert_eq(target.aided_by.keys(), [WEST] if row[1] else [])

func test_npc_helps_at_most_once_a_turn_and_the_player_never_automatically() -> void:
	var state := _state(WEST)
	for id: String in ["italia_polnocna", "rzym", "egipt"]:
		_strike(state, id)
	for religion: Religion in state.all_religions():
		if religion.id != SLAVS:
			_rel(state, SLAVS, religion.id).theological_trust = 60.0
		if religion.id != WEST:
			_rel(state, WEST, religion.id).theological_trust = 60.0
	var turns := TurnManager.new()
	turns.set_ai_override(HelpfulAI.new())
	turns._npc_send_aid(state)
	var helped: Array = state.province_graph.all_provinces().filter(
		func(p: Province) -> bool: return p.aided_by.has(SLAVS))
	assert_eq(helped.size(), 1)
	assert_false(state.province_graph.all_provinces().any(func(p: Province) -> bool: return p.aided_by.has(WEST)))

func test_npc_chance_uses_its_constant() -> void:
	var ai := AIManager.new()
	var reference := RandomNumberGenerator.new()
	ai.rng.seed = 7
	reference.seed = 7
	for i in 50:
		assert_eq(ai.should_send_aid(), reference.randf() < AidManager.NPC_CHANCE)

func test_aid_happens_in_the_turn_and_is_reported() -> void:
	var state := _state()
	var target := _strike(state, "morawy")
	state.advance_turn()
	_rel(state, WEST, SLAVS).theological_trust = 40.0
	var turns := TurnManager.new()
	turns.set_ai_override(HelpfulAI.new())
	turns.process_turn(state)
	var events: Array = state.turn_events.filter(func(e: Dictionary) -> bool:
		return e["kind"] == "aid_sent" and e["from_id"] == WEST)
	assert_eq(events.size(), 1)
	assert_eq([events[0]["to_id"], events[0]["province_id"], events[0]["amount"]], [SLAVS, target.id, PEOPLE])

func test_npc_does_not_set_out_in_the_last_settlement() -> void:
	for left: int in [0, 1]:
		var state := _state()
		var target := _strike(state, "morawy")
		target.disaster_end_turn = state.current_turn + left
		_rel(state, WEST, SLAVS).theological_trust = 40.0
		assert_eq(AIManager.new().wants_to_aid(state, state.get_religion(WEST), target), left == 1)

func test_occupied_land_sends_nobody() -> void:
	var state := _state()
	var target := _strike(state, "italia_polnocna")
	var home := aid.source(state, SLAVS, target.id)
	var war := War.new()
	war.attacker_id = "zoroastrianism"
	war.defender_id = SLAVS
	war.contested_provinces = [home.id] as Array[String]
	state.active_wars.append(war)
	assert_eq(WarManager.new().occupied_provinces(war, state), [home.id] as Array[String])
	assert_ne(aid.source(state, SLAVS, target.id).id, home.id)

func test_newcomers_do_not_reduce_what_a_prayer_restores() -> void:
	var state := _state()
	var target := _strike(state, "morawy", DisasterManager.EARTHQUAKE)
	target.population = LandManager.new().population_cap(target) - 20
	var prayers := PrayerManager.new()
	var before := prayers.restorable(state.get_religion(SLAVS), target)
	assert_eq(before, 20)
	assert_true(aid.send(state, state.get_religion(WEST), target.id))
	assert_eq(prayers.restorable(state.get_religion(SLAVS), target), before)

func test_aid_survives_a_change_of_owner() -> void:
	var state := _state()
	var target := _strike(state, "italia_polnocna")
	aid.send(state, state.get_religion(SLAVS), target.id)
	target.change_owner(COPTS)
	assert_eq(aid.block_reason(state, state.get_religion(SLAVS), target.id), "sent")
	assert_eq(aid.block_reason(state, state.get_religion(WEST), target.id), "", "dawny właściciel może pomóc")
