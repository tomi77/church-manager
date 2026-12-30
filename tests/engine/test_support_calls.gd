extends GutTest

# Spec 23 etap 7b: wezwanie sojuszników zaatakowanego.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const SLAVS := "slavic_paganism"
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const COPTS := "coptic_christianity"
const ISLAM := "islam"

var wm := WarManager.new()
var dm := DiplomacyManager.new()
var sm := SupportManager.new()

func _state(player_id: String = ISLAM) -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in gs.all_religions():
		religion.prestige = 100
	return gs

func _ally(gs: Node, a: String, b: String) -> RelationState:
	var rel := dm.get_or_create_relation(gs, a, b)
	rel.alliance_active = true
	return rel

func _declare(gs: Node) -> War:
	var war := wm.declare_war(SLAVS, EAST, "border_dispute", gs)
	assert_not_null(war)
	return war

func _events(gs: Node, kind: String) -> Array:
	return gs.turn_events.filter(func(e: Dictionary) -> bool: return e["kind"] == kind).map(
		func(e: Dictionary) -> Array: return [e["from_id"], e["to_id"], e["third_id"]])

func test_only_allies_of_the_attacked_are_called() -> void:
	var gs := _state()
	_ally(gs, WEST, EAST)
	_ally(gs, COPTS, WEST)	# sojusznik sojusznika
	_ally(gs, "zoroastrianism", SLAVS)	# sojusznik napastnika
	var war := _declare(gs)
	assert_eq(sm.supporters(war, EAST), [WEST] as Array[String])
	assert_eq(sm.supporters(war, SLAVS), [] as Array[String])
	assert_eq(_events(gs, "support_given"), [[WEST, EAST, SLAVS]])

func test_every_way_of_declaring_a_war_calls_the_allies() -> void:
	for cb: String in ["border_dispute", "rewanz", "dzihad"]:
		var gs := _state()
		var slavs: Religion = gs.get_religion(SLAVS)
		_ally(gs, WEST, EAST)
		slavs.interdict_grievance_from_id = EAST
		slavs.interdict_grievance_until = gs.current_turn + 5
		slavs.axes = {"A": 50.0, "B": 50.0, "C": 5.0, "D": 95.0}
		var war := wm.declare_war(SLAVS, EAST, cb, gs)
		assert_not_null(war, cb)
		if war != null:
			assert_eq(sm.supporters(war, EAST), [WEST] as Array[String], cb)

func test_a_tired_or_bound_npc_refuses_and_loses_the_alliance() -> void:
	for why: String in ["tired", "ally", "vassal", "patron"]:
		var gs := _state()
		var rel := _ally(gs, WEST, EAST)
		var tension := rel.military_tension
		match why:
			"tired": gs.get_religion(WEST).war_weariness = SupportManager.WEARINESS_LIMIT
			"ally": _ally(gs, WEST, SLAVS)
			"vassal": gs.get_religion(WEST).suzerain_id = SLAVS
			"patron": gs.get_religion(SLAVS).suzerain_id = WEST
		var war := _declare(gs)
		assert_eq(sm.supporters(war, EAST), [] as Array[String], why)
		assert_false(rel.alliance_active, why)
		assert_eq(gs.get_religion(WEST).prestige, 100 - DiplomacyManager.BREAK_ALLIANCE_PRESTIGE_LOSS, why)
		assert_eq(rel.military_tension, tension + DiplomacyManager.BREAK_ALLIANCE_TENSION_INCREASE, why)
		assert_eq(_events(gs, "support_refused"), [[WEST, EAST, SLAVS]], why)

func test_a_defeated_ally_is_not_called() -> void:
	var gs := _state()
	var rel := _ally(gs, WEST, EAST)
	gs.get_religion(WEST).defeated_at_turn = 1
	var war := _declare(gs)
	assert_eq(sm.supporters(war, EAST), [] as Array[String])
	assert_true(rel.alliance_active, "to nie odmowa")

func test_an_alliance_made_during_the_war_gives_no_help() -> void:
	var gs := _state()
	var war := _declare(gs)
	_ally(gs, WEST, EAST)
	assert_eq(sm.supporters(war, EAST), [] as Array[String])
	assert_eq(gs.pending_support_calls.size(), 0)

# === Gracz ===

func _call_to_player(gs: Node) -> Dictionary:
	_ally(gs, WEST, EAST)
	var war := _declare(gs)
	assert_eq(sm.supporters(war, EAST), [] as Array[String], "bez zgody gracza nic")
	assert_eq(gs.pending_support_calls.size(), 1)
	assert_eq(_events(gs, "support_called"), [[EAST, WEST, SLAVS]])
	return gs.pending_support_calls[0]

func test_the_player_decides() -> void:
	for helps: bool in [true, false]:
		var gs := _state(WEST)
		var offer := _call_to_player(gs)
		assert_true(sm.answer(gs, offer, helps))
		assert_eq(gs.pending_support_calls.size(), 0)
		assert_eq(sm.supporters(offer["war"], EAST).size(), 1 if helps else 0)
		assert_eq(dm.find_relation(gs, WEST, EAST).alliance_active, helps)
		assert_eq(gs.get_religion(WEST).prestige, 100 if helps else 100 - DiplomacyManager.BREAK_ALLIANCE_PRESTIGE_LOSS)
		assert_false(sm.answer(gs, offer, helps), "drugi raz nic")

func _second_war(gs: Node) -> War:
	var war := wm.declare_war(ISLAM, EAST, "border_dispute", gs)
	assert_not_null(war)
	return war

func test_refusing_the_second_call_also_ends_the_help_in_the_first_war() -> void:
	var gs := _state(WEST)
	var first := _call_to_player(gs)
	assert_true(sm.answer(gs, first, true))
	var second := _second_war(gs)
	assert_eq(sm.supporters(first["war"], EAST), [WEST] as Array[String])
	assert_true(sm.answer(gs, gs.pending_support_calls[0], false))
	assert_eq(sm.supporters(first["war"], EAST), [] as Array[String], "nie ma już sojuszu, z którego wynikała pomoc")
	assert_eq(sm.supporters(second, EAST), [] as Array[String])
	assert_eq(gs.get_religion(WEST).prestige, 100 - DiplomacyManager.BREAK_ALLIANCE_PRESTIGE_LOSS)

func test_refusing_one_of_two_calls_removes_the_other_with_one_penalty() -> void:
	var gs := _state(WEST)
	var first := _call_to_player(gs)
	_second_war(gs)
	assert_eq(gs.pending_support_calls.size(), 2)
	assert_true(sm.answer(gs, first, false))
	assert_eq(gs.pending_support_calls.size(), 0)
	assert_eq(gs.get_religion(WEST).prestige, 100 - DiplomacyManager.BREAK_ALLIANCE_PRESTIGE_LOSS)
	assert_eq(_events(gs, "support_refused"), [[WEST, EAST, SLAVS]])

func test_a_tired_player_can_only_refuse() -> void:
	var gs := _state(WEST)
	var offer := _call_to_player(gs)
	gs.get_religion(WEST).war_weariness = SupportManager.WEARINESS_LIMIT
	assert_false(sm.can_accept(gs, offer))
	assert_false(sm.answer(gs, offer, true))
	assert_eq(gs.pending_support_calls.size(), 1, "wezwanie nadal czeka")
	assert_true(sm.answer(gs, offer, false))

func test_a_call_without_a_reason_disappears_without_a_penalty() -> void:
	for how: String in ["peace", "alliance", "defeat", "ally_defeat", "attacker_defeat", "game_over"]:
		var gs := _state(WEST)
		var offer := _call_to_player(gs)
		match how:
			"peace": wm.conclude_peace(offer["war"], {}, gs)
			"alliance": dm.break_alliance(gs, EAST, WEST)
			"defeat":
				gs.get_religion(WEST).defeated_at_turn = 1
				sm.on_defeat(gs, WEST)
			"ally_defeat":
				gs.get_religion(EAST).defeated_at_turn = 1
				sm.on_defeat(gs, EAST)
			"attacker_defeat":
				gs.get_religion(SLAVS).defeated_at_turn = 1
				sm.on_defeat(gs, SLAVS)
			"game_over": gs.game_outcome = GameOutcome.new()
		var prestige: int = gs.get_religion(WEST).prestige
		assert_false(sm.is_call_valid(gs, offer), how)
		assert_false(sm.answer(gs, offer, false), how)
		assert_eq(gs.pending_support_calls.size(), 0, how)
		assert_eq(gs.get_religion(WEST).prestige, prestige, how)

class IdleAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func should_strike_disaster() -> bool:
		return false
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func should_preach(_religion: Religion) -> bool:
		return false
	func should_attack_in_war(_striker: Religion, _war: War) -> bool:
		return false
	func choose_war_target(_state: Node, _attacker: Religion, _only_id: String = "") -> Dictionary:
		return {}
	func should_start_diplomacy() -> bool:
		return false

func _turn(gs: Node) -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(IdleAI.new())
	tm.process_turn(gs)

# UI nie pozwala zakończyć tury bez odpowiedzi; tak kończy się tylko partia bez okienek.
func test_a_call_left_without_an_answer_counts_as_a_refusal() -> void:
	var gs := _state(WEST)
	var offer := _call_to_player(gs)
	_turn(gs)
	assert_eq(gs.pending_support_calls.size(), 0)
	assert_false(dm.find_relation(gs, WEST, EAST).alliance_active)
	assert_eq(sm.supporters(offer["war"], EAST), [] as Array[String])
	assert_eq(_events(gs, "support_refused"), [[WEST, EAST, SLAVS]], "widać w podsumowaniu")

class StrikingAI extends IdleAI:
	func should_attack_in_war(_striker: Religion, _war: War) -> bool:
		return true
	func choose_war_target(_state: Node, attacker: Religion, _only_id: String = "") -> Dictionary:
		return {"defender_id": EAST, "cb": "border_dispute"} if attacker.id == SLAVS else {}

# NPC wypowiada wojnę po bitwach tej tury, więc wezwany gracz odpowiada, zanim padnie pierwsze uderzenie.
func test_the_player_answers_before_the_first_strike() -> void:
	var gs := _state(WEST)
	_ally(gs, WEST, EAST)
	gs.current_turn = TurnManager.NPC_GRACE_TURNS + 1
	var tm := TurnManager.new()
	tm.set_ai_override(StrikingAI.new())
	tm.process_turn(gs)
	assert_eq(gs.pending_support_calls.size(), 1)
	assert_eq(gs.active_wars[0].last_strike_turn, {})
	assert_true(sm.answer(gs, gs.pending_support_calls[0], true))

func test_answers_from_the_players_turn_survive_until_the_summary() -> void:
	var gs := _state(SLAVS)
	_ally(gs, WEST, EAST)
	_ally(gs, COPTS, EAST)
	gs.get_religion(COPTS).war_weariness = SupportManager.WEARINESS_LIMIT
	_declare(gs)
	_turn(gs)
	assert_eq(_events(gs, "support_given"), [[WEST, EAST, SLAVS]])
	assert_eq(_events(gs, "support_refused"), [[COPTS, EAST, SLAVS]])
