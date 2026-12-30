extends GutTest

const GameStateScript := preload("res://scripts/engine/GameState.gd")
const SchismManagerScript := preload("res://scripts/engine/SchismManager.gd")

# Bez losowych kataklizmów i modlitw o łaskę; reszta NPC bez zmian.
class CalmAI extends AIManager:
	func should_strike_disaster() -> bool:
		return false
	func should_pray_grace() -> bool:
		return false

func _calm_turns() -> TurnManager:
	var turns := TurnManager.new()
	turns.set_ai_override(CalmAI.new())
	return turns

func _make_state() -> Node:
	var gs: Node = GameStateScript.new()
	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("islam", religions, graph)
	return gs

func _get_faction(gs: Node) -> Faction:
	return gs.get_religion("islam").factions[0]

func test_schism_phase_0_when_tension_low() -> void:
	var sm := SchismManagerScript.new()
	var faction := _get_faction(_make_state())
	faction.tension = 20.0
	assert_eq(sm.get_phase(faction), 0)

func test_schism_phase_1_when_tension_above_40() -> void:
	var sm := SchismManagerScript.new()
	var faction := _get_faction(_make_state())
	faction.tension = 45.0
	assert_eq(sm.get_phase(faction), 1)

func test_schism_phase_2_when_tension_above_65() -> void:
	var sm := SchismManagerScript.new()
	var faction := _get_faction(_make_state())
	faction.tension = 70.0
	assert_eq(sm.get_phase(faction), 2)

func test_schism_phase_3_when_tension_above_85() -> void:
	var sm := SchismManagerScript.new()
	var faction := _get_faction(_make_state())
	faction.tension = 90.0
	assert_eq(sm.get_phase(faction), 3)

func test_stlumienie_reduces_tension_and_influence() -> void:
	var sm := SchismManagerScript.new()
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")
	rel.prestige = 50
	var faction := _get_faction(gs)
	faction.tension = 60.0
	faction.influence = 0.5
	assert_true(sm.respond_stlumienie(faction, rel))
	assert_almost_eq(faction.tension, 60.0 - SchismManagerScript.TENSION_REDUCE_STLUM, 0.001)
	assert_almost_eq(faction.influence, 0.5 - SchismManagerScript.INFLUENCE_REDUCE_STLUM, 0.001)
	assert_eq(rel.prestige, 50 - SchismManagerScript.SUPPRESS_PRESTIGE_COST)

func test_stlumienie_fails_without_prestige_and_keeps_turn_response() -> void:
	var sm := SchismManagerScript.new()
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")
	rel.prestige = SchismManagerScript.SUPPRESS_PRESTIGE_COST - 1
	var faction := rel.factions[0]
	faction.tension = 60.0
	faction.influence = 0.5
	var turn_before: int = rel.last_faction_response_turn
	assert_false(sm.respond(gs, rel, faction, "suppress"))
	assert_almost_eq(faction.tension, 60.0, 0.001)
	assert_almost_eq(faction.influence, 0.5, 0.001)
	assert_eq(rel.prestige, SchismManagerScript.SUPPRESS_PRESTIGE_COST - 1)
	assert_eq(rel.last_faction_response_turn, turn_before)
	assert_true(sm.respond(gs, rel, faction, "dialog"))

func test_dialog_reduces_tension_less() -> void:
	var sm := SchismManagerScript.new()
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")
	var faction := rel.factions[0]
	faction.tension = 60.0
	sm.respond_dialoguj(faction, rel)
	assert_almost_eq(faction.tension, 60.0 - SchismManagerScript.TENSION_REDUCE_DIALOGUJ, 0.001)

func test_dialog_shifts_axis_toward_faction_preference() -> void:
	var sm := SchismManagerScript.new()
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")
	var faction := rel.factions[0]	# ulama: axis_preferences = [{axis: A, direction: 1}, {axis: B, direction: 1}]
	faction.tension = 60.0
	assert_true(faction.axis_preferences.size() > 0, "Test wymaga frakcji z axis_preferences — ulama powinno je mieć")
	var pref: Dictionary = faction.axis_preferences[0]
	var axis: String = pref.get("axis", "A")
	var axis_before := rel.get_axis(axis)
	sm.respond_dialoguj(faction, rel)
	assert_ne(rel.get_axis(axis), axis_before)

func test_koncesja_reduces_tension_most() -> void:
	var sm := SchismManagerScript.new()
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")
	rel.prestige = 50
	var faction := rel.factions[0]
	faction.tension = 70.0
	var ok := sm.respond_koncesja(faction, rel)
	assert_true(ok)
	assert_almost_eq(faction.tension, 70.0 - SchismManagerScript.TENSION_REDUCE_KONCESJA, 0.001)
	assert_eq(rel.prestige, 50 - SchismManagerScript.KONCESJA_PRESTIGE_COST)

func test_koncesja_fails_without_prestige() -> void:
	var sm := SchismManagerScript.new()
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")
	rel.prestige = 5
	var faction := rel.factions[0]
	faction.tension = 70.0
	var ok := sm.respond_koncesja(faction, rel)
	assert_false(ok)
	assert_almost_eq(faction.tension, 70.0, 0.001)
	assert_eq(rel.prestige, 5)

func test_stlumienie_clamps_at_zero() -> void:
	var sm := SchismManagerScript.new()
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")
	rel.prestige = 50
	var faction := _get_faction(gs)
	faction.tension = 5.0
	faction.influence = 0.05
	assert_true(sm.respond_stlumienie(faction, rel))
	assert_almost_eq(faction.tension, 0.0, 0.001)
	assert_almost_eq(faction.influence, 0.0, 0.001)

func test_dialog_handles_empty_axis_preferences() -> void:
	var sm := SchismManagerScript.new()
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")
	var faction := rel.factions[0]
	faction.axis_preferences.clear()
	faction.tension = 60.0
	sm.respond_dialoguj(faction, rel)
	assert_almost_eq(faction.tension, 60.0 - SchismManagerScript.TENSION_REDUCE_DIALOGUJ, 0.001)

func test_trigger_schism_creates_new_religion() -> void:
	var sm := SchismManagerScript.new()
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")
	var faction := rel.factions[0]
	faction.tension = 90.0
	faction.influence = 0.5
	var count_before: int = gs.all_religions().size()
	var new_rel := sm.trigger_schism(faction, rel, gs)
	assert_not_null(new_rel)
	assert_ne(new_rel.id, rel.id)
	assert_eq(gs.all_religions().size(), count_before + 1)
	assert_eq(gs.get_religion(new_rel.id), new_rel)

func test_trigger_schism_requires_min_influence() -> void:
	var sm := SchismManagerScript.new()
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")
	var faction := rel.factions[0]
	faction.tension = 90.0
	faction.influence = 0.10
	var new_rel := sm.trigger_schism(faction, rel, gs)
	assert_null(new_rel)

func test_trigger_schism_new_religion_has_offset_axes() -> void:
	var sm := SchismManagerScript.new()
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")
	var faction := rel.factions[0]	# ulama: axis_preferences = [{axis: A, direction: 1}, {axis: B, direction: 1}]
	assert_true(faction.axis_preferences.size() > 0, "Test wymaga frakcji z axis_preferences")
	rel.axes["A"] = 60.0  # Pin: 60 + 15 (SCHISM_AXIS_OFFSET) = 75, in range
	faction.tension = 90.0
	faction.influence = 0.5
	var new_rel := sm.trigger_schism(faction, rel, gs)
	assert_not_null(new_rel)
	# Oś A przesunięta o SCHISM_AXIS_OFFSET w kierunku ulemy (direction=1)
	assert_almost_eq(new_rel.get_axis("A"), 60.0 + SchismManagerScript.SCHISM_AXIS_OFFSET, 0.001)

func test_trigger_schism_new_religion_has_initial_prestige() -> void:
	var sm := SchismManagerScript.new()
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")
	var faction := rel.factions[0]
	faction.tension = 90.0
	faction.influence = 0.5
	var new_rel := sm.trigger_schism(faction, rel, gs)
	assert_not_null(new_rel)
	assert_eq(new_rel.prestige, SchismManagerScript.SCHISM_INITIAL_PRESTIGE)

func test_trigger_schism_removes_faction_from_parent() -> void:
	var sm := SchismManagerScript.new()
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")
	var faction := rel.factions[0]
	var faction_id := faction.id
	faction.tension = 90.0
	faction.influence = 0.5
	sm.trigger_schism(faction, rel, gs)
	assert_null(rel.get_faction(faction_id))

func test_trigger_schism_faction_belongs_to_new_religion() -> void:
	var sm := SchismManagerScript.new()
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")
	var faction := rel.factions[0]
	var faction_id := faction.id
	faction.tension = 90.0
	faction.influence = 0.5
	var new_rel := sm.trigger_schism(faction, rel, gs)
	assert_not_null(new_rel)
	assert_not_null(new_rel.get_faction(faction_id))

func test_trigger_schism_sets_parent_religion_id() -> void:
	var sm := SchismManagerScript.new()
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")
	var faction := rel.factions[0]
	faction.tension = 90.0
	faction.influence = 0.5
	var new_rel := sm.trigger_schism(faction, rel, gs)
	assert_not_null(new_rel)
	assert_eq(new_rel.parent_religion_id, rel.id)

func test_trigger_schism_sets_birth_turn_to_current_turn() -> void:
	# spec 12 §6: nowa religia ze schizmy startuje z birth_turn == state.current_turn,
	# VictoryManager używa tego do nakładania 10-turowego schism grace.
	var sm := SchismManagerScript.new()
	var gs := _make_state()
	gs.current_turn = 42
	var rel: Religion = gs.get_religion("islam")
	var faction := rel.factions[0]
	faction.tension = 90.0
	faction.influence = 0.5
	var new_rel := sm.trigger_schism(faction, rel, gs)
	assert_not_null(new_rel, "schism powinien się powieść (influence >= SCHISM_MIN_INFLUENCE)")
	assert_eq(new_rel.birth_turn, 42, "nowa religia powinna mieć birth_turn == state.current_turn")

func test_schism_waits_one_turn_then_splits_provinces() -> void:
	var gs := _make_state()
	var rel: Religion = gs.get_religion("eastern_christianity")  # 8 prowincji
	var faction: Faction = rel.factions[0]  # wpływ 0.45
	faction.tension = 90.0
	var sm := SchismManagerScript.new()
	var count: int = gs.all_religions().size()
	sm.process_schisms(gs)
	assert_eq(gs.all_religions().size(), count, "pierwsza tura to ostrzeżenie")
	sm.process_schisms(gs)
	var new_id: String = rel.id + "_" + faction.id + "_schizma"
	var child: Religion = gs.get_religion(new_id)
	assert_not_null(child)
	assert_eq(gs.province_graph.provinces_with_owner(new_id).size(), 3)
	assert_eq(gs.province_graph.provinces_with_owner(rel.id).size(), 5)
	assert_eq(child.religious_family, rel.religious_family)
	assert_eq(child.baseline_axes, child.axes)
	var total := 0.0
	for f: Faction in rel.factions:
		total += f.influence
	assert_almost_eq(total, 1.0, 0.001)

func test_at_most_one_schism_per_religion_per_turn() -> void:
	var gs := _make_state()
	var rel: Religion = gs.get_religion("eastern_christianity")
	for f: Faction in rel.factions:
		f.tension = 95.0
	var sm := SchismManagerScript.new()
	sm.process_schisms(gs)
	sm.process_schisms(gs)
	assert_eq(rel.factions.size(), 2)

func test_schism_counter_resets_when_tension_drops() -> void:
	var gs := _make_state()
	var faction: Faction = gs.get_religion("eastern_christianity").factions[0]
	var sm := SchismManagerScript.new()
	faction.tension = 90.0
	sm.process_schisms(gs)
	faction.tension = 70.0
	sm.process_schisms(gs)
	assert_eq(faction.turns_in_phase3, 0)

func test_one_province_religion_cannot_split() -> void:
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")  # 1 prowincja
	rel.factions[0].tension = 90.0
	var sm := SchismManagerScript.new()
	sm.process_schisms(gs)
	sm.process_schisms(gs)
	assert_eq(rel.factions.size(), 3)

func test_turn_pipeline_runs_after_schism_and_child_shares_parent_color() -> void:
	var gs := _make_state()
	var rel: Religion = gs.get_religion("eastern_christianity")
	var faction: Faction = rel.factions[0]
	faction.tension = 100.0
	gs.player_religion_id = rel.id	# gracz nie reaguje automatycznie, więc koncesja NPC nie blokuje schizmy
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	tm.process_turn(gs)
	tm.process_turn(gs)
	var new_id: String = rel.id + "_" + faction.id + "_schizma"
	assert_not_null(gs.get_religion(new_id), "schizma przez pipeline tury")
	for i in 5:
		tm.process_turn(gs)
	assert_true(gs.victory_progress.has(new_id))
	assert_true(gs.defeat_progress.has(new_id))
	assert_eq(UIConstants.religion_color(new_id), UIConstants.religion_color(rel.id))

func test_schism_does_not_leave_stale_counter_on_skipped_faction() -> void:
	var gs := _make_state()
	var rel: Religion = gs.get_religion("eastern_christianity")
	var first: Faction = rel.factions[0]
	var second: Faction = rel.factions[1]
	first.tension = 90.0
	second.tension = 90.0
	var sm := SchismManagerScript.new()
	sm.process_schisms(gs)
	second.tension = 70.0
	sm.process_schisms(gs)
	assert_null(rel.get_faction(first.id))
	assert_eq(second.turns_in_phase3, 0)

func test_respond_once_per_turn() -> void:
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")
	var faction: Faction = rel.factions[0]
	faction.tension = 60.0
	var sm := SchismManagerScript.new()
	assert_true(sm.respond(gs, rel, faction, "suppress"))
	assert_false(sm.respond(gs, rel, faction, "suppress"))
	gs.current_turn += 1
	assert_true(sm.respond(gs, rel, faction, "dialog"))

func test_respond_requires_phase1() -> void:
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")
	assert_false(SchismManagerScript.new().respond(gs, rel, rel.factions[0], "concession"))

func test_npc_uses_concession_above_65_and_player_is_skipped() -> void:
	var gs := _make_state()  # gracz = islam
	var npc: Religion = gs.get_religion("eastern_christianity")
	var mine: Religion = gs.get_religion("islam")
	npc.factions[0].tension = 70.0
	mine.factions[0].tension = 70.0
	TurnManager.new()._npc_respond_factions(gs)
	assert_almost_eq(npc.factions[0].tension, 50.0, 0.001)
	assert_almost_eq(mine.factions[0].tension, 70.0, 0.001)

# eastern_christianity ma 8 prowincji i 3 frakcje; frakcja 0 po turze ostrzeżenia.
# Gracz = ta religia, więc koncesja NPC nie zmienia napięcia w trakcie tury.
func _make_imminent(gs: Node) -> Faction:
	gs.player_religion_id = "eastern_christianity"
	var faction: Faction = gs.get_religion("eastern_christianity").factions[0]
	faction.tension = 90.0
	faction.turns_in_phase3 = 1
	return faction

# Osie odsunięte od preferencji frakcji: napięcie rośnie o TENSION_MAX_GROWTH na turę.
func _oppose(gs: Node, faction: Faction) -> void:
	var rel: Religion = gs.get_religion("eastern_christianity")
	for pref: Dictionary in faction.axis_preferences:
		rel.baseline_axes[pref["axis"]] = rel.get_axis(pref["axis"]) + 40.0 * pref["direction"]

# [prognoza, czy process_turn faktycznie oderwał frakcję]
func _forecast_then_turn(gs: Node, faction: Faction) -> Array:
	var rel: Religion = gs.get_religion("eastern_christianity")
	var forecast: bool = SchismManagerScript.new().will_split_next_turn(gs, rel, faction)
	_calm_turns().process_turn(gs)
	return [forecast, rel.get_faction(faction.id) == null]

func test_next_tension_predicts_turn_without_mutating() -> void:
	var gs := _make_state()
	var faction := _make_imminent(gs)
	_oppose(gs, faction)
	var rel: Religion = gs.get_religion("eastern_christianity")
	var growth := TurnManager.TENSION_MAX_GROWTH * (1.0 - TraitManager.CAESAROPAPISM_TENSION_CUT) \
			* (1.0 + DoctrineEffects.TENSION)	# Bizancjum zaczyna z Hierarchią
	assert_almost_eq(TurnManager.next_tension(rel, faction), 90.0 + growth, 0.001)
	assert_almost_eq(faction.tension, 90.0, 0.001)

func test_forecast_matches_turn() -> void:
	var gs := _make_state()
	assert_eq(_forecast_then_turn(gs, _make_imminent(gs)), [true, true])

func test_forecast_counts_growth_below_phase3() -> void:
	var gs := _make_state()
	var faction := _make_imminent(gs)
	_oppose(gs, faction)
	faction.tension = 84.0
	assert_eq(_forecast_then_turn(gs, faction), [true, true])

func test_forecast_counts_decay_out_of_phase3() -> void:
	var gs := _make_state()
	var faction := _make_imminent(gs)
	faction.tension = 85.5
	assert_eq(_forecast_then_turn(gs, faction), [false, false])

func test_no_forecast_before_warning_turn() -> void:
	var gs := _make_state()
	var faction := _make_imminent(gs)
	_oppose(gs, faction)
	faction.tension = 83.0
	faction.turns_in_phase3 = 0
	assert_eq(_forecast_then_turn(gs, faction), [false, false])
	assert_eq(faction.turns_in_phase3, 1)

func test_no_forecast_with_low_influence() -> void:
	var gs := _make_state()
	var faction := _make_imminent(gs)
	faction.influence = 0.29
	assert_eq(_forecast_then_turn(gs, faction), [false, false])

func test_no_forecast_with_single_faction() -> void:
	var gs := _make_state()
	var faction := _make_imminent(gs)
	gs.get_religion("eastern_christianity").factions.assign([faction])
	assert_eq(_forecast_then_turn(gs, faction), [false, false])

func test_no_forecast_for_defeated_religion() -> void:
	var gs := _make_state()
	var faction := _make_imminent(gs)
	gs.get_religion("eastern_christianity").defeated_at_turn = 1
	assert_eq(_forecast_then_turn(gs, faction), [false, false])

func test_forecast_only_first_eligible_faction() -> void:
	var gs := _make_state()
	var first := _make_imminent(gs)
	var rel: Religion = gs.get_religion("eastern_christianity")
	var second: Faction = rel.factions[1]
	second.influence = 0.35
	second.tension = 95.0
	second.turns_in_phase3 = 1
	assert_false(SchismManagerScript.new().will_split_next_turn(gs, rel, second))
	assert_eq(_forecast_then_turn(gs, first), [true, true])
	assert_not_null(rel.get_faction(second.id))
