extends GutTest

# Spec 23 etap 9c-2: posłów można wysłać przy każdym zaufaniu, ale koszt i wynik od niego zależą.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const SLAVS := "slavic_paganism"
const WEST := "western_christianity"

var dm := DiplomacyManager.new()
var gs: Node
var rel: RelationState

func before_each() -> void:
	gs = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(SLAVS, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in gs.all_religions():
		religion.prestige = 1000
		religion.axes = {"A": 50.0, "B": 50.0, "C": 50.0, "D": 50.0}
	rel = dm.get_or_create_relation(gs, SLAVS, WEST)
	rel.theological_trust = 20.0
	rel.military_tension = 10.0

# Ziarno, przy którym wynik wypada właśnie taki.
func _rng_for(outcome: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	for number in 1000:
		rng.seed = number
		if dm._roll_envoys(rel.theological_trust, rng) == outcome:
			rng.seed = number
			return rng
	fail_test("brak ziarna dla: " + outcome)
	return rng

func test_the_cost_grows_as_trust_falls() -> void:
	assert_true(dm.has_contact(gs, SLAVS, WEST))
	for row: Array in [[0.0, 25], [5.0, 23], [20.0, 15], [30.0, 10], [80.0, 10]]:
		rel.theological_trust = row[0]
		assert_eq(dm.missionaries_cost(gs, SLAVS, WEST), row[1], str(row))

func test_the_odds_add_up_and_from_50_they_always_trust() -> void:
	for trust: float in [0.0, 5.0, 20.0, 49.0, 50.0, 100.0]:
		var odds := dm.missionaries_odds(trust)
		assert_almost_eq(odds["trusted"] + odds["wary"] + odds["refused"], 1.0, 0.0001)
	assert_almost_eq(dm.missionaries_odds(20.0)["trusted"], 0.61, 0.0001)
	assert_almost_eq(dm.missionaries_odds(20.0)["refused"], 0.195, 0.0001)
	rel.theological_trust = 50.0
	for i in 50:
		assert_eq(dm._roll_envoys(50.0, null), "trusted")

func test_trusted_envoys_raise_trust() -> void:
	assert_true(dm.send_missionaries(gs, SLAVS, WEST, _rng_for("trusted")))
	assert_almost_eq(rel.theological_trust, 30.0, 0.001)
	assert_eq(rel.military_tension, 10.0)
	assert_eq(gs.missionary_missions.size(), 2)
	assert_eq(gs.turn_events[-1]["kind"], "missionaries_sent")

func test_wary_envoys_exchange_ideas_without_trust() -> void:
	assert_true(dm.send_missionaries(gs, SLAVS, WEST, _rng_for("wary")))
	assert_eq(rel.theological_trust, 20.0)
	assert_eq(rel.military_tension, 10.0)
	assert_eq(gs.missionary_missions.size(), 2)
	assert_eq(gs.turn_events[-1]["kind"], "missionaries_wary")
	assert_string_starts_with(DiplomacyTexts.missionaries(gs, SLAVS, WEST), "Przyjęli podejrzliwie, zaufanie bez zmian. ")

func test_a_refusal_costs_prestige_and_tension_and_blocks_the_sender_for_3_turns() -> void:
	assert_true(dm.send_missionaries(gs, SLAVS, WEST, _rng_for("refused")))
	assert_eq(gs.get_religion(SLAVS).prestige, 985)
	assert_eq(rel.theological_trust, 20.0)
	assert_eq(rel.military_tension, 15.0)
	assert_eq(gs.missionary_missions.size(), 0)
	assert_eq(gs.turn_events[-1]["kind"], "missionaries_refused")
	assert_eq(DiplomacyTexts.missionaries(gs, SLAVS, WEST), "Odmówili, a napięcie wzrosło o 5. Kolejna próba od tury 4.")
	assert_eq(dm.missionaries_block_reason(gs, WEST, SLAVS), "", "odmawiający może wysłać swoich")
	gs.current_turn = 3
	assert_eq(dm.missionaries_block_reason(gs, SLAVS, WEST), "refused")
	assert_false(dm.send_missionaries(gs, SLAVS, WEST))
	gs.current_turn = 4
	assert_eq(dm.missionaries_block_reason(gs, SLAVS, WEST), "")

func test_each_side_keeps_its_own_pause_after_a_refusal() -> void:
	assert_true(dm.send_missionaries(gs, SLAVS, WEST, _rng_for("refused")))
	gs.current_turn = 2
	assert_true(dm.send_missionaries(gs, WEST, SLAVS, _rng_for("trusted")))
	gs.missionary_missions.clear()
	assert_eq(dm.missionaries_block_reason(gs, SLAVS, WEST), "refused", "cudzy posłowie nie kasują przerwy")
	assert_eq(DiplomacyTexts.missionaries(gs, SLAVS, WEST), "Odmówili, a napięcie wzrosło o 5. Kolejna próba od tury 4.")
	rel.theological_trust = 20.0
	assert_true(dm.send_missionaries(gs, WEST, SLAVS, _rng_for("refused")))
	gs.current_turn = 4
	assert_eq(dm.missionaries_block_reason(gs, SLAVS, WEST), "")
	assert_eq(dm.missionaries_block_reason(gs, WEST, SLAVS), "refused")
	assert_string_ends_with(DiplomacyTexts.missionaries(gs, WEST, SLAVS), "od tury 5.")

# Pewne przyjęcie tylko przy pełnej szansie; inaczej każdy wynik ma co najmniej 1%.
func test_the_effect_text_is_certain_only_when_the_odds_are() -> void:
	rel.theological_trust = 49.7
	assert_eq(DiplomacyTexts.missionaries_effect(gs, SLAVS, WEST),
		"Zaufają: 98%. Przyjmą podejrzliwie, bez zmiany zaufania: 1%. Odmówią: 1% (napięcie +5).")
	rel.theological_trust = 50.0
	assert_string_starts_with(DiplomacyTexts.missionaries_effect(gs, SLAVS, WEST), "Zaufanie rośnie od razu")
	rel.theological_trust = 5.0
	assert_string_starts_with(DiplomacyTexts.missionaries_effect(gs, SLAVS, WEST), "Zaufają: 42%.")
	assert_string_contains(DiplomacyTexts.missionaries_effect(gs, SLAVS, WEST), "zaufania: 29%. Odmówią: 29%")

func test_the_summary_tells_how_the_player_received_envoys() -> void:
	gs.record_event("missionaries_wary", WEST, SLAVS)
	gs.record_event("missionaries_refused", WEST, SLAVS, "", 5)
	var west: String = gs.get_religion(WEST).display_name
	assert_eq(TurnSummary.build(gs)["own"], [
		"Przybywają do Ciebie posłowie: %s. Twoi wierni są podejrzliwi, zaufanie bez zmian." % west,
		"Przybywają do Ciebie posłowie: %s. Twoi wierni ich odsyłają, napięcie +5." % west] as Array[String])
