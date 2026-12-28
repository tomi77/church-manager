extends GutTest

const GameStateScript := preload("res://scripts/engine/GameState.gd")
const RelationStateScript := preload("res://scripts/engine/RelationState.gd")
const CoalitionScript := preload("res://scripts/engine/Coalition.gd")
const DiplomacyManagerScript := preload("res://scripts/engine/DiplomacyManager.gd")
const MissionaryMissionScript := preload("res://scripts/engine/MissionaryMission.gd")
const TurnManagerScript := preload("res://scripts/engine/TurnManager.gd")

# Inicjatywa NPC (spec 23 etap 6b) zmienia zaufanie i więzi, więc testy dryfu i cyklu wasalstwa ją wyłączają.
class NoDiplomacyAI extends AIManager:
	func should_start_diplomacy() -> bool:
		return false
	func should_break_alliance() -> bool:
		return false
	func should_renounce_suzerainty(_state: Node, _client: Religion) -> bool:
		return false
	func should_use_own_action() -> bool:	# legat i targ też zmieniają zaufanie i współpracę
		return false

func _turns_without_npc_diplomacy() -> TurnManager:
	var tm := TurnManager.new()
	tm.set_ai_override(NoDiplomacyAI.new())
	return tm

func _make_state() -> Node:
	var gs: Node = GameStateScript.new()
	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("islam", religions, graph)
	return gs

func test_relation_state_defaults() -> void:
	var rs: RelationState = RelationStateScript.new()
	assert_eq(rs.religion_a_id, "")
	assert_eq(rs.religion_b_id, "")
	assert_almost_eq(rs.theological_trust, 0.0, 0.001)
	assert_almost_eq(rs.economic_cooperation, 0.0, 0.001)
	assert_almost_eq(rs.military_tension, 0.0, 0.001)
	assert_false(rs.alliance_active)
	assert_eq(rs.vassal_council_cooldown_until, 0)

func test_coalition_defaults() -> void:
	var c: Coalition = CoalitionScript.new()
	assert_eq(c.target_id, "")
	assert_eq(c.members.size(), 0)
	assert_eq(c.turns_without_reason, 0)

func test_game_state_has_relations_empty() -> void:
	var gs := _make_state()
	assert_not_null(gs.relations)
	assert_eq(gs.relations.size(), 0)

func test_game_state_has_active_coalitions_empty() -> void:
	var gs := _make_state()
	assert_not_null(gs.active_coalitions)
	assert_eq(gs.active_coalitions.size(), 0)

func test_pair_key_sorts_alphabetically() -> void:
	var dm: DiplomacyManager = DiplomacyManagerScript.new()
	var key1 := dm._pair_key("islam", "western_christianity")
	var key2 := dm._pair_key("western_christianity", "islam")
	assert_eq(key1, key2)
	assert_eq(key1[0], "islam")
	assert_eq(key1[1], "western_christianity")

func test_get_or_create_relation_creates_new() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	assert_not_null(rel)
	assert_eq(rel.religion_a_id, "islam")  # sorted
	assert_eq(rel.religion_b_id, "western_christianity")
	assert_eq(gs.relations.size(), 1)

func test_get_or_create_relation_returns_existing() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var rel1 := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel1.theological_trust = 42.0
	var rel2 := dm.get_or_create_relation(gs, "western_christianity", "islam")
	assert_eq(rel2, rel1)
	assert_almost_eq(rel2.theological_trust, 42.0, 0.001)
	assert_eq(gs.relations.size(), 1)

func test_get_or_create_relation_symmetric_lookup() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	dm.get_or_create_relation(gs, "islam", "western_christianity")
	dm.get_or_create_relation(gs, "western_christianity", "islam")
	dm.get_or_create_relation(gs, "islam", "hinduism")
	assert_eq(gs.relations.size(), 2)

func _pin_axes(rel: Religion, a: float, b: float, c: float, d: float) -> void:
	rel.axes["A"] = a
	rel.axes["B"] = b
	rel.axes["C"] = c
	rel.axes["D"] = d

func test_declare_alliance_success_high_trust() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 50
	_pin_axes(src, 50.0, 50.0, 60.0, 50.0)	# C=60 → Ekskluzywizm 40 (brak blokady)
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 55.0
	rel.military_tension = 20.0
	var ok := dm.declare_alliance(gs, "islam", "western_christianity")
	assert_true(ok)
	assert_true(rel.alliance_active)
	assert_eq(src.prestige, 20)	 # 50 - 20 × 1,5: islam i Zachód nie mają kontaktu
	assert_almost_eq(rel.military_tension, 5.0, 0.001)	# 20 - 15

func test_declare_alliance_success_high_economic() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 30
	_pin_axes(src, 50.0, 50.0, 60.0, 50.0)
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.economic_cooperation = 65.0
	var ok := dm.declare_alliance(gs, "islam", "western_christianity")
	assert_true(ok)
	assert_true(rel.alliance_active)

func test_declare_alliance_fails_no_thresholds() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 50
	_pin_axes(src, 50.0, 50.0, 60.0, 50.0)
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 30.0
	rel.economic_cooperation = 30.0
	var ok := dm.declare_alliance(gs, "islam", "western_christianity")
	assert_false(ok)
	assert_false(rel.alliance_active)
	assert_eq(src.prestige, 50)	 # bez potrącenia

func test_declare_alliance_blocked_by_exclusivity_and_partner_synkretyzm() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 50
	_pin_axes(src, 50.0, 50.0, 15.0, 50.0)	# C=15 → Ekskluzywizm 85
	var dst: Religion = gs.get_religion("western_christianity")
	_pin_axes(dst, 50.0, 50.0, 70.0, 50.0)	# C=70 → Synkretyzm 70 (>60 partnera)
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 70.0
	var ok := dm.declare_alliance(gs, "islam", "western_christianity")
	assert_false(ok)
	assert_false(rel.alliance_active)
	assert_eq(src.prestige, 50)

func test_declare_alliance_passes_high_exclusivity_low_partner_synkretyzm() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 50
	_pin_axes(src, 50.0, 50.0, 15.0, 50.0)	# C=15 → Ekskluzywizm 85
	var dst: Religion = gs.get_religion("western_christianity")
	_pin_axes(dst, 50.0, 50.0, 40.0, 50.0)	# C=40 → Synkretyzm 40 (≤60, nie blokuje)
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 70.0
	var ok := dm.declare_alliance(gs, "islam", "western_christianity")
	assert_true(ok)
	assert_true(rel.alliance_active)

func test_declare_alliance_passes_high_exclusivity_partner_synkretyzm_at_threshold() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 50
	_pin_axes(src, 50.0, 50.0, 15.0, 50.0)	# C=15 → Ekskluzywizm 85
	var dst: Religion = gs.get_religion("western_christianity")
	_pin_axes(dst, 50.0, 50.0, 60.0, 50.0)	# C=60 exact threshold → NOT blocked (strict >)
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 70.0
	var ok := dm.declare_alliance(gs, "islam", "western_christianity")
	assert_true(ok)
	assert_true(rel.alliance_active)

func test_declare_alliance_fails_insufficient_prestige() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 10  # < 30 (bez kontaktu)
	_pin_axes(src, 50.0, 50.0, 60.0, 50.0)
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 70.0
	var ok := dm.declare_alliance(gs, "islam", "western_christianity")
	assert_false(ok)
	assert_false(rel.alliance_active)
	assert_eq(src.prestige, 10)

func test_proclaim_interdict_success() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 50
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.military_tension = 10.0
	rel.theological_trust = 40.0
	var ok := dm.proclaim_interdict(gs, "islam", "western_christianity")
	assert_true(ok)
	assert_eq(src.prestige, 35)	 # 50 - 15
	assert_almost_eq(rel.military_tension, 30.0, 0.001)
	assert_almost_eq(rel.theological_trust, 15.0, 0.001)

func test_proclaim_interdict_clamps_trust_at_zero() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 50
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 10.0
	var ok := dm.proclaim_interdict(gs, "islam", "western_christianity")
	assert_true(ok)
	assert_almost_eq(rel.theological_trust, 0.0, 0.001)

func test_proclaim_interdict_clamps_tension_at_100() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 50
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.military_tension = 90.0
	var ok := dm.proclaim_interdict(gs, "islam", "western_christianity")
	assert_true(ok)
	assert_almost_eq(rel.military_tension, 100.0, 0.001)

func test_proclaim_interdict_fails_low_prestige() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 10
	var ok := dm.proclaim_interdict(gs, "islam", "western_christianity")
	assert_false(ok)
	assert_eq(src.prestige, 10)

func test_peace_council_reduces_weariness() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 50
	src.war_weariness = 60.0
	var ok := dm.peace_council(gs, "islam")
	assert_true(ok)
	assert_eq(src.prestige, 25)	 # 50 - 25
	assert_almost_eq(src.war_weariness, 30.0, 0.001)

func test_peace_council_clamps_weariness_at_zero() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 50
	src.war_weariness = 10.0
	var ok := dm.peace_council(gs, "islam")
	assert_true(ok)
	assert_almost_eq(src.war_weariness, 0.0, 0.001)

func test_peace_council_fails_low_prestige() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 20
	src.war_weariness = 60.0
	var ok := dm.peace_council(gs, "islam")
	assert_false(ok)
	assert_eq(src.prestige, 20)
	assert_almost_eq(src.war_weariness, 60.0, 0.001)

func test_missionary_mission_defaults() -> void:
	var m: MissionaryMission = MissionaryMissionScript.new()
	assert_eq(m.source_id, "")
	assert_eq(m.target_id, "")
	assert_eq(m.turns_remaining, 0)

func test_game_state_has_missionary_missions_empty() -> void:
	var gs := _make_state()
	assert_not_null(gs.missionary_missions)
	assert_eq(gs.missionary_missions.size(), 0)

# --- Modyfikatory osi ---

func test_axis_cost_modifier_default() -> void:
	var dm := DiplomacyManager.new()
	var gs := _make_state()
	var src: Religion = gs.get_religion("islam")
	_pin_axes(src, 50.0, 50.0, 50.0, 50.0)
	assert_almost_eq(dm._axis_cost_modifier(src), 1.0, 0.001)

func test_axis_cost_modifier_hierarchia_high() -> void:
	var dm := DiplomacyManager.new()
	var gs := _make_state()
	var src: Religion = gs.get_religion("islam")
	_pin_axes(src, 50.0, 70.0, 50.0, 50.0)	# B=70 → Hierarchia (próg 60)
	assert_almost_eq(dm._axis_cost_modifier(src), 0.8, 0.001)

func test_axis_trust_gain_modifier_default() -> void:
	var dm := DiplomacyManager.new()
	var gs := _make_state()
	var src: Religion = gs.get_religion("islam")
	_pin_axes(src, 50.0, 50.0, 50.0, 50.0)
	assert_almost_eq(dm._axis_trust_gain_modifier(src), 1.0, 0.001)

func test_axis_trust_gain_modifier_synkretyzm_mid() -> void:
	var dm := DiplomacyManager.new()
	var gs := _make_state()
	var src: Religion = gs.get_religion("islam")
	_pin_axes(src, 50.0, 50.0, 65.0, 50.0)	# C=65 → Synkretyzm średni (>60)
	assert_almost_eq(dm._axis_trust_gain_modifier(src), 1.20, 0.001)

func test_axis_trust_gain_modifier_synkretyzm_high() -> void:
	var dm := DiplomacyManager.new()
	var gs := _make_state()
	var src: Religion = gs.get_religion("islam")
	_pin_axes(src, 50.0, 50.0, 80.0, 50.0)	# C=80 → Synkretyzm wysoki (>75)
	assert_almost_eq(dm._axis_trust_gain_modifier(src), 1.35, 0.001)

func test_axis_cost_modifier_hierarchia_at_threshold() -> void:
	var dm := DiplomacyManager.new()
	var gs := _make_state()
	var src: Religion = gs.get_religion("islam")
	_pin_axes(src, 50.0, 60.0, 50.0, 50.0)	# B=60 → exact threshold, no discount
	assert_almost_eq(dm._axis_cost_modifier(src), 1.0, 0.001)

func test_axis_trust_gain_modifier_synkretyzm_at_low_threshold() -> void:
	var dm := DiplomacyManager.new()
	var gs := _make_state()
	var src: Religion = gs.get_religion("islam")
	_pin_axes(src, 50.0, 50.0, 60.0, 50.0)	# C=60 → exact threshold, no bonus
	assert_almost_eq(dm._axis_trust_gain_modifier(src), 1.0, 0.001)

func test_axis_trust_gain_modifier_synkretyzm_at_high_threshold() -> void:
	var dm := DiplomacyManager.new()
	var gs := _make_state()
	var src: Religion = gs.get_religion("islam")
	_pin_axes(src, 50.0, 50.0, 75.0, 50.0)	# C=75 → exact threshold, only low bonus
	assert_almost_eq(dm._axis_trust_gain_modifier(src), 1.20, 0.001)

# --- Sobór Ekumeniczny ---

# Reguły soboru i zgodę NPC sprawdza test_npc_consent.gd; tu zostają modyfikatory z osi.
# Zachód różni się od islamu osią A.
func _council_state(b: float, c: float) -> Node:
	var gs := _make_state()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 100
	_pin_axes(src, 50.0, b, c, 50.0)
	var dst: Religion = gs.get_religion("western_christianity")
	_pin_axes(dst, 70.0, 50.0, 50.0, 50.0)
	dst.factions.clear()	# bez frakcji nikt się nie sprzeciwia
	DiplomacyManager.new().get_or_create_relation(gs, "islam", "western_christianity").theological_trust = 65.0
	return gs

func test_ecumenical_council_hierarchia_discount() -> void:
	var gs := _council_state(70.0, 50.0)	# B=70 → Hierarchia
	assert_true(DiplomacyManager.new().ecumenical_council(gs, "islam", "western_christianity", "A"))
	assert_eq(gs.get_religion("islam").prestige, 79)	# 100 - 30 × 0,8 × 1,5 (brak kontaktu) + 15

func test_ecumenical_council_synkretyzm_trust_bonus() -> void:
	var gs := _council_state(50.0, 80.0)	# C=80 → Synkretyzm wysoki (1.35x)
	var dm := DiplomacyManager.new()
	assert_true(dm.ecumenical_council(gs, "islam", "western_christianity", "A"))
	# trust gain = 15 * 1.35 = 20.25
	assert_almost_eq(dm.get_or_create_relation(gs, "islam", "western_christianity").theological_trust, 65.0 + 20.25, 0.001)

# --- Misjonarze Wymienni (akcja) ---

func test_send_missionaries_success() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 30
	_pin_axes(src, 50.0, 50.0, 50.0, 50.0)
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 40.0
	var ok := dm.send_missionaries(gs, "islam", "western_christianity")
	assert_true(ok)
	assert_eq(src.prestige, 15)	 # 30 - 10 × 1,5 (brak kontaktu)
	assert_eq(gs.missionary_missions.size(), 2)
	assert_almost_eq(rel.theological_trust, 50.0, 0.001)  # 40 + 10

func test_send_missionaries_creates_symmetric_pair() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 30
	_pin_axes(src, 50.0, 50.0, 50.0, 50.0)
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 40.0
	dm.send_missionaries(gs, "islam", "western_christianity")
	var sources: Array[String] = []
	var targets: Array[String] = []
	for m: MissionaryMission in gs.missionary_missions:
		sources.append(m.source_id)
		targets.append(m.target_id)
		assert_eq(m.turns_remaining, 3)
		assert_eq(m.initiator_id, "islam")
	assert_true("islam" in sources)
	assert_true("western_christianity" in sources)
	assert_true("islam" in targets)
	assert_true("western_christianity" in targets)

func test_send_missionaries_fails_low_trust() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 30
	_pin_axes(src, 50.0, 50.0, 50.0, 50.0)
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 20.0  # <30
	var ok := dm.send_missionaries(gs, "islam", "western_christianity")
	assert_false(ok)
	assert_eq(src.prestige, 30)
	assert_eq(gs.missionary_missions.size(), 0)

func test_send_missionaries_fails_high_exclusivity() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 30
	_pin_axes(src, 50.0, 50.0, 15.0, 50.0)	# C=15 → Ekskluzywizm 85 (>80)
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 40.0
	var ok := dm.send_missionaries(gs, "islam", "western_christianity")
	assert_false(ok)
	assert_eq(gs.missionary_missions.size(), 0)

func test_send_missionaries_fails_high_tension() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 30
	_pin_axes(src, 50.0, 50.0, 50.0, 50.0)
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 40.0
	rel.military_tension = 90.0	 # >85
	var ok := dm.send_missionaries(gs, "islam", "western_christianity")
	assert_false(ok)

func test_send_missionaries_fails_insufficient_prestige() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 14  # koszt bez kontaktu: 15
	_pin_axes(src, 50.0, 50.0, 50.0, 50.0)
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 40.0
	assert_false(dm.has_contact(gs, "islam", "western_christianity"))
	var ok := dm.send_missionaries(gs, "islam", "western_christianity")
	assert_false(ok)
	assert_eq(src.prestige, 14)

func test_send_missionaries_hierarchia_discount() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 30
	_pin_axes(src, 50.0, 70.0, 50.0, 50.0)	# B=70 → koszt 10 × 0,8 × 1,5 (brak kontaktu) = 12
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 40.0
	var ok := dm.send_missionaries(gs, "islam", "western_christianity")
	assert_true(ok)
	assert_eq(src.prestige, 18)	 # 30 - 12

func test_send_missionaries_synkretyzm_trust_bonus() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 30
	_pin_axes(src, 50.0, 50.0, 80.0, 50.0)	# C=80 → Synkretyzm wysoki (1.35x)
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 40.0
	var ok := dm.send_missionaries(gs, "islam", "western_christianity")
	assert_true(ok)
	# trust gain = 10 * 1.35 = 13.5
	assert_almost_eq(rel.theological_trust, 40.0 + 13.5, 0.001)

# --- Misjonarze Wymienni (powrót i efekty) ---

func test_missionary_decrement_per_turn() -> void:
	var gs := _make_state()
	var tm := TurnManagerScript.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 30
	_pin_axes(src, 50.0, 50.0, 50.0, 50.0)
	var dst: Religion = gs.get_religion("western_christianity")
	_pin_axes(dst, 50.0, 50.0, 50.0, 50.0)
	var dm := DiplomacyManager.new()
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 40.0
	dm.send_missionaries(gs, "islam", "western_christianity")
	# Po wysłaniu: turns_remaining=3 dla obu misji
	for m: MissionaryMission in gs.missionary_missions:
		assert_eq(m.turns_remaining, 3)
	tm.process_turn(gs)
	# Po 1 turze: turns_remaining=2
	for m: MissionaryMission in gs.missionary_missions:
		assert_eq(m.turns_remaining, 2)

func test_missionary_returns_after_three_turns_spawns_ideas() -> void:
	var gs := _make_state()
	var tm := TurnManagerScript.new()
	# Plan 18: pin NPC prestige=0 by block NPC scholar dispatch (gate blocks all).
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	var src: Religion = gs.get_religion("islam")
	src.prestige = 30
	_pin_axes(src, 50.0, 50.0, 50.0, 50.0)
	var dst: Religion = gs.get_religion("western_christianity")
	# Wymuszamy różnicę osi > IDEA_MIN_AXIS_DIFF (=10), żeby Idea powstała
	_pin_axes(dst, 80.0, 50.0, 50.0, 50.0)	# A=80 vs source A=50 → diff 30
	var dm := DiplomacyManager.new()
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 40.0
	dm.send_missionaries(gs, "islam", "western_christianity")
	tm.process_turn(gs)
	tm.process_turn(gs)
	tm.process_turn(gs)
	# Misje powinny już zniknąć
	assert_eq(gs.missionary_missions.size(), 0)
	# W skrzynce jest tylko idea gracza; NPC rozstrzyga swoją od razu (spec 23 etap 4)
	assert_eq(gs.pending_ideas.size(), 1)
	assert_eq(gs.pending_ideas[0].recipient_id, "islam")
	assert_eq(gs.pending_ideas[0].from_religion_id, "western_christianity")

# Obie idee powstają z tych samych osi: decyzja NPC nie może osłabić idei gracza.
func test_missionary_dogmatyzm_reduces_idea_delta() -> void:
	var gs := _make_state()
	var tm := TurnManagerScript.new()
	# Bez uczonych NPC, którzy mogliby zmienić osie w trakcie misji.
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	var src: Religion = gs.get_religion("islam")
	src.prestige = 30
	_pin_axes(src, 50.0, 50.0, 50.0, 50.0)
	var dst: Religion = gs.get_religion("western_christianity")
	_pin_axes(dst, 80.0, 50.0, 50.0, 50.0)	# Dogmatyzm 80 (>70)
	# Jedyna frakcja popiera spadek Dogmatyzmu, więc NPC przyjmie ideę.
	var mystics := Faction.new()
	mystics.id = "test_mystics"
	mystics.influence = 1.0
	mystics.axis_preferences = [{"axis": "A", "direction": -1}]
	dst.factions = [mystics]
	var dm := DiplomacyManager.new()
	dm.get_or_create_relation(gs, "islam", "western_christianity").theological_trust = 40.0
	dm.send_missionaries(gs, "islam", "western_christianity")
	for i in DiplomacyManager.MISSIONARIES_TURNS:
		tm.process_turn(gs)
	# Różnica 30 × 0,3 = 9, obcięte do 8; u odbiorcy z wysokim Dogmatyzmem połowa.
	assert_almost_eq(dst.get_axis("A"), 76.0, 0.001)
	assert_eq(gs.pending_ideas.size(), 1)
	if gs.pending_ideas.size() == 1:
		assert_eq(gs.pending_ideas[0].recipient_id, "islam")
		assert_almost_eq(gs.pending_ideas[0].delta, 8.0, 0.001, "z osi sprzed decyzji NPC, nie 7,8")

func test_missionary_exclusivity_bumps_faction_tension() -> void:
	var gs := _make_state()
	var tm := TurnManagerScript.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 30
	# Pin osie islam tak żeby JEGO dominująca frakcja nie dryfowała w _update_faction_tensions:
	# islam dominant faction = "ulama" (prefs A+1, B+1), nie diverged przy A=80,B=80.
	_pin_axes(src, 80.0, 80.0, 50.0, 50.0)	# Ekskluzywizm 50 (nie >70), brak dryfu napięcia
	var dst: Religion = gs.get_religion("western_christianity")
	# Pin western_christianity tak by: (a) C=20 → Ekskluzywizm 80 (>70) wywoła bump,
	# (b) papiestwo (dominant, prefs A+1, B+1) NIE diverged przy A=80,B=80 → brak dryfu.
	# Pozostałe frakcje (zakonnicy/reformatorzy) mogą dryfować, ale nie są dominujące.
	_pin_axes(dst, 80.0, 80.0, 20.0, 50.0)
	assert_true(dst.factions.size() > 0, "western_christianity powinno mieć frakcje w danych historycznych")
	var dom_before := dst.dominant_faction()
	var initial_tension := dom_before.tension
	var dm := DiplomacyManager.new()
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 40.0
	dm.send_missionaries(gs, "islam", "western_christianity")
	tm.process_turn(gs)
	tm.process_turn(gs)
	tm.process_turn(gs)
	var dom_after := dst.dominant_faction()
	# Misjonarz z islam→chr (m1) wraca: target=western_christianity, C=20 (Eksklu>70) → bump +10.0
	# Misjonarz z chr→islam (m2) wraca: target=islam, C=50 (Eksklu 50, nie >70) → brak bumpa
	# → tylko western_christianity's dominant faction (papiestwo) dostaje +10.0
	assert_almost_eq(dom_after.tension, initial_tension + 10.0, 0.001)

# --- Integration test Plan 05: cykl doktrynalny ---

func test_integration_council_and_missionaries() -> void:
	var gs := _make_state()
	var tm := TurnManagerScript.new()
	var dm := DiplomacyManager.new()
	# Plan 18: pin NPC prestige=0 by block NPC scholar dispatch (gate blocks all).
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0

	var islam: Religion = gs.get_religion("islam")
	islam.prestige = 200
	_pin_axes(islam, 50.0, 50.0, 50.0, 50.0)
	var chr_zach: Religion = gs.get_religion("western_christianity")
	# Sobór zbliża obie strony o 8, więc różnica 30 zostawia 14: dość na ideę od misjonarzy (próg 10)
	_pin_axes(chr_zach, 80.0, 50.0, 50.0, 50.0)
	chr_zach.factions.clear()	# bez frakcji nikt się nie sprzeciwia soborowi
	var rel_islam_chr := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel_islam_chr.theological_trust = 65.0
	rel_islam_chr.military_tension = 20.0

	# 1. Sobór Ekumeniczny: islam A 50 → 58, Zachód 80 → 72
	var sobor_ok := dm.ecumenical_council(gs, "islam", "western_christianity", "A")
	assert_true(sobor_ok, "Sobór powinien przejść (zaufanie 65, Synkretyzm 50, brak wojny)")
	assert_almost_eq(islam.get_axis("A"), 58.0, 0.001)
	assert_almost_eq(chr_zach.get_axis("A"), 72.0, 0.001)
	assert_almost_eq(rel_islam_chr.theological_trust, 80.0, 0.001)	# 65 + 15

	# 2. Misjonarze Wymienni: islam ↔ western_christianity (trust=80>30, nie Eksklu, napięcie 10 po Sobór)
	var send_ok := dm.send_missionaries(gs, "islam", "western_christianity")
	assert_true(send_ok, "Misjonarze powinni zostać wysłani")
	assert_eq(gs.missionary_missions.size(), 2)
	assert_almost_eq(rel_islam_chr.theological_trust, 90.0, 0.001)	# 80 + 10

	# 3. process_turn × 3 — misjonarze wracają na turze 3
	tm.process_turn(gs)
	tm.process_turn(gs)
	tm.process_turn(gs)

	# 4a. Misjonarze wrócili
	assert_eq(gs.missionary_missions.size(), 0, "misje powinny się zakończyć po 3 turach")
	# 4b. Idea gracza w pending_ideas (diff A=14 ≥ IDEA_MIN_AXIS_DIFF=10); NPC rozstrzyga swoją od razu
	assert_eq(gs.pending_ideas.size(), 1, "idea od misjonarzy trafia do gracza")

# --- recognize_suzerainty (Plan 06) ---

func test_recognize_suzerainty_success() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var client: Religion = gs.get_religion("judaism")
	var patron: Religion = gs.get_religion("western_christianity")
	_pin_axes(client, 50.0, 50.0, 50.0, 50.0)  # A=50 (<80) OK
	patron.prestige = 0
	var rel := dm.get_or_create_relation(gs, "judaism", "western_christianity")
	rel.theological_trust = 45.0  # >40 OK
	# Klient NPC zgadza się dopiero zagrożony (spec 23 etap 6a).
	dm.get_or_create_relation(gs, "judaism", "zoroastrianism").military_tension = DiplomacyManager.VASSAL_THREAT_TENSION
	var ok := dm.recognize_suzerainty(gs, "judaism", "western_christianity")
	assert_true(ok, "akceptacja przy A<80, trust>40, brak wojny")
	assert_eq(client.suzerain_id, "western_christianity")
	assert_eq(patron.prestige, TraitManager.new().vassal_prestige(patron))
	assert_almost_eq(rel.economic_cooperation, DiplomacyManager.SUZERAINTY_ECON_GAIN, 0.001)

func test_recognize_suzerainty_blocked_dogmatyzm() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var client: Religion = gs.get_religion("judaism")
	_pin_axes(client, 85.0, 50.0, 50.0, 50.0)  # A=85 → Dogmatyzm >80 blokuje
	var rel := dm.get_or_create_relation(gs, "judaism", "western_christianity")
	rel.theological_trust = 60.0
	var ok := dm.recognize_suzerainty(gs, "judaism", "western_christianity")
	assert_false(ok, "A>=80 blokuje uznanie")
	assert_eq(dm.suzerainty_block_reason(gs, "judaism", "western_christianity"), "dogmatism")
	assert_eq(client.suzerain_id, "")

func test_recognize_suzerainty_blocked_dogmatyzm_threshold() -> void:
	# Próg jest <80 (ostry); A=80 dokładnie nadal blokuje (warunek: A >= 80)
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var client: Religion = gs.get_religion("judaism")
	_pin_axes(client, 80.0, 50.0, 50.0, 50.0)
	var rel := dm.get_or_create_relation(gs, "judaism", "western_christianity")
	rel.theological_trust = 60.0
	assert_false(dm.recognize_suzerainty(gs, "judaism", "western_christianity"), "A==80 blokuje")
	assert_eq(dm.suzerainty_block_reason(gs, "judaism", "western_christianity"), "dogmatism")

func test_recognize_suzerainty_blocked_low_trust() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var client: Religion = gs.get_religion("judaism")
	_pin_axes(client, 50.0, 50.0, 50.0, 50.0)
	var rel := dm.get_or_create_relation(gs, "judaism", "western_christianity")
	rel.theological_trust = 40.0  # próg ostry: trust > 40
	var ok := dm.recognize_suzerainty(gs, "judaism", "western_christianity")
	assert_false(ok, "trust<=40 blokuje")
	assert_eq(dm.suzerainty_block_reason(gs, "judaism", "western_christianity"), "trust")

func test_recognize_suzerainty_blocked_active_war() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var client: Religion = gs.get_religion("judaism")
	_pin_axes(client, 50.0, 50.0, 50.0, 50.0)
	var rel := dm.get_or_create_relation(gs, "judaism", "western_christianity")
	rel.theological_trust = 70.0
	var war := War.new()
	war.attacker_id = "western_christianity"
	war.defender_id = "judaism"
	war.state = "BATTLING"
	gs.active_wars.append(war)
	assert_false(dm.recognize_suzerainty(gs, "judaism", "western_christianity"))
	assert_eq(dm.suzerainty_block_reason(gs, "judaism", "western_christianity"), "at_war")
	assert_eq(client.suzerain_id, "", "mutacja nie powinna była zajść mimo blokady wojny")

func test_recognize_suzerainty_blocked_existing_patron() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var client: Religion = gs.get_religion("judaism")
	client.suzerain_id = "islam"  # już ma patrona
	_pin_axes(client, 50.0, 50.0, 50.0, 50.0)
	var rel := dm.get_or_create_relation(gs, "judaism", "western_christianity")
	rel.theological_trust = 70.0
	assert_false(dm.recognize_suzerainty(gs, "judaism", "western_christianity"), "klient z istniejącym patronem nie może uznać kolejnego")
	assert_eq(client.suzerain_id, "islam", "istniejący patron nie powinien być nadpisany")

func test_recognize_suzerainty_returns_false_on_null_religions() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	assert_false(dm.recognize_suzerainty(gs, "nonexistent", "western_christianity"))
	assert_false(dm.recognize_suzerainty(gs, "judaism", "nonexistent"))

# --- _process_resources (Plan 06) ---

func test_process_resources_passive_income_only() -> void:
	var gs := _make_state()
	var tm := TurnManagerScript.new()
	var islam: Religion = gs.get_religion("islam")
	var chr_z: Religion = gs.get_religion("western_christianity")
	islam.resources = 0
	chr_z.resources = 0
	tm._process_resources(gs)
	assert_eq(islam.resources, DiplomacyManager.PASSIVE_INCOME_PER_TURN, "islam: passive income +5")
	assert_eq(chr_z.resources, DiplomacyManager.PASSIVE_INCOME_PER_TURN, "western_christianity: passive income +5")

func test_process_resources_tribute_flows_client_to_patron() -> void:
	var gs := _make_state()
	var tm := TurnManagerScript.new()
	var client: Religion = gs.get_religion("judaism")
	var patron: Religion = gs.get_religion("western_christianity")
	client.suzerain_id = "western_christianity"
	client.resources = 10
	patron.resources = 0
	tm._process_resources(gs)
	# klient: +5 passive, -3 trybut = +2 netto → 12
	assert_eq(client.resources, 12, "klient: passive +5 minus trybut 3 = +2 netto")
	# patron: +5 passive, +3 trybut = 8
	assert_eq(patron.resources, 8, "patron: passive +5 plus trybut 3")

func test_process_resources_tribute_floor_zero() -> void:
	var gs := _make_state()
	var tm := TurnManagerScript.new()
	var client: Religion = gs.get_religion("judaism")
	var patron: Religion = gs.get_religion("western_christianity")
	client.suzerain_id = "western_christianity"
	# Worst case: klient startuje turę z 0. Passive income daje mu 5, trybut pobiera min(3,5)=3.
	client.resources = 0
	patron.resources = 0
	tm._process_resources(gs)
	# klient: 0 + 5 passive = 5, potem -min(3,5) = 2 → patron dostaje 3
	assert_eq(client.resources, 2)
	assert_eq(patron.resources, 8, "patron: passive +5 + trybut 3")

func test_process_resources_no_patron_no_tribute() -> void:
	var gs := _make_state()
	var tm := TurnManagerScript.new()
	var orphan: Religion = gs.get_religion("judaism")
	orphan.suzerain_id = ""	 # bez patrona
	orphan.resources = 0
	tm._process_resources(gs)
	assert_eq(orphan.resources, DiplomacyManager.PASSIVE_INCOME_PER_TURN, "religia bez patrona: tylko passive income")

func test_process_resources_dangling_patron_skipped() -> void:
	var gs := _make_state()
	var tm := TurnManagerScript.new()
	var client: Religion = gs.get_religion("judaism")
	client.suzerain_id = "nonexistent_religion"
	client.resources = 10
	tm._process_resources(gs)
	# patron==null → trybut się nie wykonuje, tylko passive
	assert_eq(client.resources, 15, "dangling patron: klient dostaje tylko passive, brak utraty trybutu")

func test_process_resources_does_not_leak_into_unrelated_state() -> void:
	# Sanity regression: passive income nie wpływa na prestiż, war_weariness, axes innych religii.
	# Strzeże przed pułapką polegającą na przypadkowej modyfikacji pól używanych w innych testach.
	var gs := _make_state()
	var tm := TurnManagerScript.new()
	var probe: Religion = gs.get_religion("buddhism")  # religia nieuczestnicząca w żadnym scenariuszu
	probe.prestige = 50
	probe.war_weariness = 12.5
	var a_before := probe.get_axis("A")
	for _i in range(5):
		tm._process_resources(gs)
	assert_eq(probe.prestige, 50, "prestiż nietknięty przez _process_resources")
	assert_almost_eq(probe.war_weariness, 12.5, 0.001)
	assert_almost_eq(probe.get_axis("A"), a_before, 0.001)
	assert_eq(probe.resources, 5 * DiplomacyManager.PASSIVE_INCOME_PER_TURN, "tylko resources naliczane")

# --- _process_vassal_revolts (Plan 06) ---

func _make_client_with_faction_tension(gs: Node, client_id: String, patron_id: String, tension: float) -> void:
	var client: Religion = gs.get_religion(client_id)
	client.suzerain_id = patron_id
	# Zapewnij dominującą frakcję z określonym tension
	if client.factions.is_empty():
		var f := Faction.new()
		f.id = "test_dom"
		f.influence = 100.0
		f.tension = tension
		client.factions.append(f)
	else:
		var dom := client.dominant_faction()
		dom.tension = tension

func test_vassal_revolt_triggers_above_threshold() -> void:
	var gs := _make_state()
	var tm := TurnManagerScript.new()
	var dm := DiplomacyManager.new()
	_make_client_with_faction_tension(gs, "judaism", "western_christianity", 85.0)	 # >80
	var rel := dm.get_or_create_relation(gs, "judaism", "western_christianity")
	rel.military_tension = 10.0
	tm._process_vassal_revolts(gs)
	var client: Religion = gs.get_religion("judaism")
	assert_eq(client.suzerain_id, "", "klient się wyzwala")
	assert_almost_eq(rel.military_tension, 10.0 + DiplomacyManager.REVOLT_TENSION_INCREASE, 0.001, "military_tension += 30")
	assert_almost_eq(client.dominant_faction().tension, 85.0 - DiplomacyManager.REVOLT_TENSION_RELIEF, 0.001, "ulga po buncie -40")

func test_vassal_revolt_threshold_boundary() -> void:
	# Próg ostry: tension > 80; dokładnie 80.0 NIE triggeruje
	var gs := _make_state()
	var tm := TurnManagerScript.new()
	_make_client_with_faction_tension(gs, "judaism", "western_christianity", 80.0)
	tm._process_vassal_revolts(gs)
	var client: Religion = gs.get_religion("judaism")
	assert_eq(client.suzerain_id, "western_christianity", "tension==80 nie triggeruje buntu")

func test_vassal_revolt_no_op_below_threshold() -> void:
	var gs := _make_state()
	var tm := TurnManagerScript.new()
	_make_client_with_faction_tension(gs, "judaism", "western_christianity", 50.0)
	tm._process_vassal_revolts(gs)
	var client: Religion = gs.get_religion("judaism")
	assert_eq(client.suzerain_id, "western_christianity", "klient bez buntu pod progiem")

func test_vassal_revolt_skips_religions_without_patron() -> void:
	var gs := _make_state()
	var tm := TurnManagerScript.new()
	# Religia bez patrona, ale z wysokim tension dominującej frakcji — NIE powinno wywoływać akcji
	var orphan: Religion = gs.get_religion("judaism")
	if orphan.factions.is_empty():
		var f := Faction.new()
		f.id = "test_dom"
		f.influence = 100.0
		f.tension = 95.0
		orphan.factions.append(f)
	tm._process_vassal_revolts(gs)
	assert_eq(orphan.suzerain_id, "")  # bez zmian

func test_vassal_revolt_skips_client_without_factions() -> void:
	var gs := _make_state()
	var tm := TurnManagerScript.new()
	var client: Religion = gs.get_religion("judaism")
	client.factions.clear()	 # brak frakcji
	client.suzerain_id = "western_christianity"
	tm._process_vassal_revolts(gs)
	# klient bez frakcji → dominant_faction() == null → no-op
	assert_eq(client.suzerain_id, "western_christianity", "klient bez frakcji nie buntuje się")

# --- vassal_council (Plan 06) ---

func _setup_vassal_council(gs: Node, patron_id: String, client_id: String) -> RelationState:
	var patron: Religion = gs.get_religion(patron_id)
	var client: Religion = gs.get_religion(client_id)
	_pin_axes(patron, 50.0, 80.0, 50.0, 50.0)  # B=80 → Hierarchia >75
	patron.prestige = 100
	client.suzerain_id = patron_id
	# Zapewnij dominującą frakcję u klienta z czystym tension=0
	if client.factions.is_empty():
		var f := Faction.new()
		f.id = "test_dom"
		f.influence = 100.0
		f.tension = 0.0
		client.factions.append(f)
	else:
		client.dominant_faction().tension = 0.0
	var dm := DiplomacyManager.new()
	return dm.get_or_create_relation(gs, patron_id, client_id)

func test_vassal_council_success() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var rel := _setup_vassal_council(gs, "western_christianity", "judaism")
	var client: Religion = gs.get_religion("judaism")
	var patron: Religion = gs.get_religion("western_christianity")
	var client_d_before := client.get_axis("D")
	var ok := dm.vassal_council(gs, "western_christianity", "judaism", "D", 5.0)
	assert_true(ok)
	assert_almost_eq(client.get_axis("D"), client_d_before + 5.0, 0.001, "klient shift +5 na osi D")
	assert_eq(patron.prestige, 100 - DiplomacyManager.VASSAL_COUNCIL_PRESTIGE_COST)
	assert_almost_eq(client.dominant_faction().tension, DiplomacyManager.VASSAL_COUNCIL_CLIENT_TENSION_BUMP, 0.001)
	assert_eq(rel.vassal_council_cooldown_until, gs.current_turn + DiplomacyManager.VASSAL_COUNCIL_COOLDOWN_TURNS, "cooldown_until zapisany po sukcesie")

func test_vassal_council_blocked_low_hierarchia() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	_setup_vassal_council(gs, "western_christianity", "judaism")
	var patron: Religion = gs.get_religion("western_christianity")
	_pin_axes(patron, 50.0, 75.0, 50.0, 50.0)  # B=75 dokładnie — próg ostry: B>75
	assert_false(dm.vassal_council(gs, "western_christianity", "judaism", "D", 5.0), "B==75 nie wystarczy")

func test_vassal_council_blocked_low_prestige() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	_setup_vassal_council(gs, "western_christianity", "judaism")
	var patron: Religion = gs.get_religion("western_christianity")
	patron.prestige = DiplomacyManager.VASSAL_COUNCIL_PRESTIGE_COST - 1
	assert_false(dm.vassal_council(gs, "western_christianity", "judaism", "D", 5.0))

func test_vassal_council_blocked_not_suzerain() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	_setup_vassal_council(gs, "western_christianity", "judaism")
	var client: Religion = gs.get_religion("judaism")
	client.suzerain_id = "islam"  # patron to ktoś inny
	assert_false(dm.vassal_council(gs, "western_christianity", "judaism", "D", 5.0))

func test_vassal_council_blocked_no_relation_no_suzerain() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	_setup_vassal_council(gs, "western_christianity", "judaism")
	var client: Religion = gs.get_religion("judaism")
	client.suzerain_id = ""	 # klient bez patrona
	assert_false(dm.vassal_council(gs, "western_christianity", "judaism", "D", 5.0))

func test_vassal_council_cooldown_blocks_second_call() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	_setup_vassal_council(gs, "western_christianity", "judaism")
	assert_true(dm.vassal_council(gs, "western_christianity", "judaism", "D", 5.0))
	assert_false(dm.vassal_council(gs, "western_christianity", "judaism", "D", 5.0), "cooldown blokuje drugi raz")

func test_vassal_council_cooldown_expires() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	_setup_vassal_council(gs, "western_christianity", "judaism")
	var patron: Religion = gs.get_religion("western_christianity")
	patron.prestige = 200  # dość na 2 użycia
	assert_true(dm.vassal_council(gs, "western_christianity", "judaism", "D", 5.0))
	# Przewińmy turę poza cooldown (5 tur)
	for i in range(DiplomacyManager.VASSAL_COUNCIL_COOLDOWN_TURNS + 1):
		gs.advance_turn()
	assert_true(dm.vassal_council(gs, "western_christianity", "judaism", "D", 5.0), "cooldown wygasł, akcja dostępna")

func test_vassal_council_cooldown_boundary_exact_turn() -> void:
	# Guard: current_turn <= cooldown_until → blokada. Sprawdza zachowanie DOKŁADNIE na granicy.
	# Po pierwszym wywołaniu na turze T: cooldown_until = T + 5.
	# Turn T+5: guard T+5 <= T+5 → true → blokada (oczekiwane).
	# Turn T+6: guard T+6 <= T+5 → false → przejdzie (oczekiwane).
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	_setup_vassal_council(gs, "western_christianity", "judaism")
	var patron: Religion = gs.get_religion("western_christianity")
	patron.prestige = 200
	var t_start: int = gs.current_turn
	assert_true(dm.vassal_council(gs, "western_christianity", "judaism", "D", 5.0))
	# przewinięcie do T+5 (cooldown_until)
	while gs.current_turn < t_start + DiplomacyManager.VASSAL_COUNCIL_COOLDOWN_TURNS:
		gs.advance_turn()
	assert_eq(gs.current_turn, t_start + DiplomacyManager.VASSAL_COUNCIL_COOLDOWN_TURNS)
	assert_false(dm.vassal_council(gs, "western_christianity", "judaism", "D", 5.0), "dokładnie na cooldown_until: nadal zablokowane")
	# przewinięcie do T+6 — pierwszy dostępny tick
	gs.advance_turn()
	assert_true(dm.vassal_council(gs, "western_christianity", "judaism", "D", 5.0), "T+6 (cooldown+1): odblokowane")

func test_vassal_council_delta_clamped() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	_setup_vassal_council(gs, "western_christianity", "judaism")
	var client: Religion = gs.get_religion("judaism")
	_pin_axes(client, 50.0, 50.0, 50.0, 50.0)
	var ok := dm.vassal_council(gs, "western_christianity", "judaism", "D", 20.0)	# przekracza MAX=8
	assert_true(ok)
	assert_almost_eq(client.get_axis("D"), 50.0 + DiplomacyManager.VASSAL_COUNCIL_MAX_AXIS_DELTA, 0.001, "delta clampnięta do MAX=8")

func test_vassal_council_negative_delta_clamped() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	_setup_vassal_council(gs, "western_christianity", "judaism")
	var client: Religion = gs.get_religion("judaism")
	_pin_axes(client, 50.0, 50.0, 50.0, 50.0)
	var ok := dm.vassal_council(gs, "western_christianity", "judaism", "D", -20.0)
	assert_true(ok)
	assert_almost_eq(client.get_axis("D"), 50.0 - DiplomacyManager.VASSAL_COUNCIL_MAX_AXIS_DELTA, 0.001, "delta -20 clampnięta do -8")

func test_vassal_council_delta_zero_returns_false() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	_setup_vassal_council(gs, "western_christianity", "judaism")
	assert_false(dm.vassal_council(gs, "western_christianity", "judaism", "D", 0.0), "delta=0 → no-op false")

func test_vassal_council_below_min_delta_clamped_up() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	_setup_vassal_council(gs, "western_christianity", "judaism")
	var client: Religion = gs.get_religion("judaism")
	_pin_axes(client, 50.0, 50.0, 50.0, 50.0)
	var ok := dm.vassal_council(gs, "western_christianity", "judaism", "D", 1.0)  # poniżej MIN=3
	assert_true(ok)
	assert_almost_eq(client.get_axis("D"), 50.0 + DiplomacyManager.VASSAL_COUNCIL_MIN_AXIS_DELTA, 0.001, "delta 1 clampnięta do MIN=3 z zachowanym znakiem")

# --- people_council (Plan 06) ---

func test_people_council_success() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("judaism")
	_pin_axes(src, 50.0, 20.0, 50.0, 50.0)	# B=20 → Równouprawnienie >70
	src.prestige = 50
	var ok := dm.people_council(gs, "judaism")
	assert_true(ok)
	assert_eq(src.prestige, 50 - DiplomacyManager.PEOPLE_COUNCIL_PRESTIGE_COST)
	assert_eq(src.interdict_immunity_until, gs.current_turn + DiplomacyManager.PEOPLE_COUNCIL_IMMUNITY_TURNS)

func test_people_council_blocked_high_hierarchia() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("judaism")
	_pin_axes(src, 50.0, 30.0, 50.0, 50.0)	# B=30 dokładnie — próg ostry: B<30
	src.prestige = 50
	assert_false(dm.people_council(gs, "judaism"), "B==30 nie kwalifikuje")

func test_people_council_blocked_low_prestige() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("judaism")
	_pin_axes(src, 50.0, 20.0, 50.0, 50.0)
	src.prestige = DiplomacyManager.PEOPLE_COUNCIL_PRESTIGE_COST - 1
	assert_false(dm.people_council(gs, "judaism"))

func test_people_council_null_religion() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	assert_false(dm.people_council(gs, "nonexistent"))

# --- proclaim_interdict guard (Plan 06) ---

func test_proclaim_interdict_blocked_by_immunity() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 100
	var target: Religion = gs.get_religion("judaism")
	target.interdict_immunity_until = gs.current_turn + 3  # 3 tury immunity w przyszłość
	assert_false(dm.proclaim_interdict(gs, "islam", "judaism"), "immunity blokuje Interdykt")
	assert_eq(src.prestige, 100, "prestiż nietknięty przy zablokowanej akcji")

func test_proclaim_interdict_passes_when_immunity_expired() -> void:
	# Granica wygaśnięcia: guard używa `>` (immunity_until > current_turn).
	# Gdy current_turn DOGONI immunity_until (jest mu równy), guard zwraca false → akcja przechodzi.
	# To zdefiniowana semantyka "ostatniej tury immunity" — immunity działa do tury T-1 włącznie,
	# przestaje działać dokładnie w turze T (== immunity_until).
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 100
	var target: Religion = gs.get_religion("judaism")
	target.interdict_immunity_until = gs.current_turn  # immunity równe current_turn → już nie blokuje
	assert_true(dm.proclaim_interdict(gs, "islam", "judaism"), "immunity == current_turn już nie blokuje")
	assert_eq(src.prestige, 100 - DiplomacyManager.INTERDICT_PRESTIGE_COST)

func test_proclaim_interdict_baseline_no_immunity() -> void:
	# Sanity: bez immunity Interdykt powinien przechodzić jak wcześniej
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 100
	assert_true(dm.proclaim_interdict(gs, "islam", "judaism"))
	assert_eq(src.prestige, 100 - DiplomacyManager.INTERDICT_PRESTIGE_COST, "prestiż źródła powinien zostać zmniejszony o koszt Interdyktu")


# --- Integration test (Plan 06) ---

func test_integration_vassalage_lifecycle() -> void:
	# Cykl: uznanie zwierzchnictwa → trybut (5 tur) → vassal_council × 4 z cooldownem → auto-bunt.
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var tm := _turns_without_npc_diplomacy()

	var client: Religion = gs.get_religion("judaism")
	var patron: Religion = gs.get_religion("western_christianity")
	_pin_axes(client, 50.0, 50.0, 50.0, 50.0)
	_pin_axes(patron, 50.0, 80.0, 50.0, 50.0)  # B=80 → uprawniony do Soboru Wasalnego
	patron.prestige = 200
	client.resources = 0

	# Zapewnij dominującą frakcję u klienta (tension=0).
	# Wyzeruj axis_preferences — w przeciwnym razie _update_faction_tensions w process_turn
	# dodaje +2 tension per diverged axis per turę i scenariusz przestaje być deterministyczny
	# (5 tur cooldownu × 4 sobory = 20+ tur naliczania, zaszumiałoby próg buntu).
	# Workaround sprzęga test z mechaniką, ale to świadoma decyzja: testujemy cykl wasalstwa,
	# nie napięcie frakcji z dryfu doktrynalnego (to pokrywa test_faction.gd).
	if client.factions.is_empty():
		var f := Faction.new()
		f.id = "test_dom"
		f.influence = 100.0
		f.tension = 0.0
		f.axis_preferences = []
		client.factions.append(f)
	else:
		var dom_init := client.dominant_faction()
		dom_init.tension = 0.0
		dom_init.axis_preferences = []

	# 1. Trust > 40 wymagany dla uznania
	var rel := dm.get_or_create_relation(gs, "judaism", "western_christianity")
	rel.theological_trust = 60.0

	# 2. Uznanie Zwierzchnictwa; klient NPC zgadza się dopiero zagrożony (spec 23 etap 6a)
	var threat := dm.get_or_create_relation(gs, "judaism", "zoroastrianism")
	threat.military_tension = DiplomacyManager.VASSAL_THREAT_TENSION
	assert_true(dm.recognize_suzerainty(gs, "judaism", "western_christianity"), "krok 1: uznanie")
	threat.military_tension = 0.0
	assert_eq(client.suzerain_id, "western_christianity")
	assert_eq(patron.prestige, 200 + TraitManager.new().vassal_prestige(patron), "premia patrona")

	# 3. Sobór Wasalny × 4 (każdy +15 tension dominującej frakcji = 60 łącznie; nadal < 80, brak buntu na tym etapie)
	#	 Cooldown 5 tur — między każdym wywołaniem przewijamy 6 tur procesem TurnManager.
	var dom: Faction = client.dominant_faction()
	var tension_before := dom.tension
	for i in range(4):
		assert_true(dm.vassal_council(gs, "western_christianity", "judaism", "D", 4.0), "sobór wasalny iteracja %d" % i)
		# 6 tur, żeby cooldown wygasł przed następnym wywołaniem
		var after_council := dom.tension
		for _t in range(DiplomacyManager.VASSAL_COUNCIL_COOLDOWN_TURNS + 1):
			tm.process_turn(gs)
		dom.tension = after_council  # test cyklu wasalstwa, nie dryfu do 20
	# Tension dominującej frakcji: 0 + 4*15 = 60 (poniżej progu 80)
	assert_almost_eq(dom.tension, tension_before + 4.0 * DiplomacyManager.VASSAL_COUNCIL_CLIENT_TENSION_BUMP, 0.001, "tension dominującej frakcji = 60 po 4 soborach")
	assert_eq(client.suzerain_id, "western_christianity", "klient nadal wasalem po 4 soborach")

	# 4. Pchnięcie tension na próg buntu (uproszczenie testowe).
	#	 Naturalna saturacja wymaga 6 sobórów (6×15=90), co przy cooldownie 5 daje 30+ tur.
	#	 Test integracyjny pomija to ręcznym ustawieniem tension=90 — sprawdzamy ścieżkę buntu,
	#	 nie wytrzymałość mechaniki cooldown (pokryta w unit teście test_vassal_council_cooldown_*).
	dom.tension = 90.0
	tm._process_vassal_revolts(gs)
	assert_eq(client.suzerain_id, "", "krok 4: klient się buntuje przy tension>80")
	# rel jest tym samym RelationState (klucz pary jest symetryczny)
	assert_almost_eq(rel.military_tension, DiplomacyManager.REVOLT_TENSION_INCREASE, 0.001, "military_tension == 30 po buncie")
	assert_almost_eq(dom.tension, 90.0 - DiplomacyManager.REVOLT_TENSION_RELIEF, 0.001, "ulga -40")

	# 5. Sanity: trybut przestał płynąć po buncie
	patron.resources = 0
	client.resources = 100
	tm._process_resources(gs)
	# Klient: 100 + 5 passive (suzerain_id == "", brak trybutu) = 105
	assert_eq(client.resources, 105, "po buncie brak trybutu — klient zachowuje passive income")
	assert_eq(patron.resources, DiplomacyManager.PASSIVE_INCOME_PER_TURN, "patron: tylko passive income, brak trybutu")


func test_integration_people_council_protects_against_interdict() -> void:
	# Sobór Ludowy → immunity → próba Interdyktu z różnych stron, każda blokowana → wygasa po 5 turach
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var tm := TurnManagerScript.new()

	var defender: Religion = gs.get_religion("judaism")
	_pin_axes(defender, 50.0, 20.0, 50.0, 50.0)	 # B=20 → Równouprawnienie >70
	defender.prestige = 50

	var attacker_a: Religion = gs.get_religion("islam")
	attacker_a.prestige = 100
	var attacker_b: Religion = gs.get_religion("hinduism")
	attacker_b.prestige = 100

	# 1. Defender wystawia Sobór Ludowy
	assert_true(dm.people_council(gs, "judaism"))
	var immunity_turn := defender.interdict_immunity_until
	assert_eq(immunity_turn, gs.current_turn + DiplomacyManager.PEOPLE_COUNCIL_IMMUNITY_TURNS)

	# 2. Dwa różne aktorzy próbują Interdyktu — oba blokowane
	assert_false(dm.proclaim_interdict(gs, "islam", "judaism"), "atakujący A blokowany")
	assert_false(dm.proclaim_interdict(gs, "hinduism", "judaism"), "atakujący B blokowany")
	assert_eq(attacker_a.prestige, 100, "prestiż A nietknięty")
	assert_eq(attacker_b.prestige, 100, "prestiż B nietknięty")

	# 3. Przewińmy turę aż immunity wygaśnie (proclaim_interdict używa `>` więc immunity == current_turn już nie blokuje)
	for _t in range(DiplomacyManager.PEOPLE_COUNCIL_IMMUNITY_TURNS):
		tm.process_turn(gs)
	assert_eq(gs.current_turn, immunity_turn, "current_turn dogonił immunity_until po IMMUNITY_TURNS turach process_turn")

	# 4. Po wygaśnięciu — Interdykt przechodzi
	assert_true(dm.proclaim_interdict(gs, "islam", "judaism"), "po wygaśnięciu immunity Interdykt działa")

func test_recognize_suzerainty_blocked_self_suzerainty() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var solo: Religion = gs.get_religion("judaism")
	_pin_axes(solo, 50.0, 50.0, 50.0, 50.0)
	var relations_before: int = gs.relations.size()
	assert_false(dm.recognize_suzerainty(gs, "judaism", "judaism"), "religia nie może być własnym patronem")
	assert_eq(solo.suzerain_id, "", "suzerain_id nie zmienia się")
	assert_eq(gs.relations.size(), relations_before, "brak self-relation w state.relations")

# --- proclaim_interdict + grievance (Plan 07) ---

func test_proclaim_interdict_blocked_when_source_equals_target() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 100
	var ok := dm.proclaim_interdict(gs, "islam", "islam")
	assert_false(ok, "self-Interdykt zabroniony")
	assert_eq(src.prestige, 100, "prestiż nie pobrany")
	assert_eq(src.interdict_grievance_from_id, "", "własna grievance nie ustawiona")

func test_proclaim_interdict_records_grievance_on_target() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 100
	var target: Religion = gs.get_religion("judaism")
	var t_before: int = gs.current_turn
	var ok := dm.proclaim_interdict(gs, "islam", "judaism")
	assert_true(ok, "Interdykt przeszedł")
	assert_eq(target.interdict_grievance_from_id, "islam", "grievance ustawione na sprawcę")
	assert_eq(target.interdict_grievance_until, t_before + DiplomacyManager.GRIEVANCE_WINDOW_TURNS + 1)

func test_proclaim_interdict_overwrites_previous_grievance() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var target: Religion = gs.get_religion("judaism")
	# Symulacja: poprzednia zniewaga od hinduismu, zapisana 5 tur wcześniej (już ustabilizowana)
	target.interdict_grievance_from_id = "hinduism"
	target.interdict_grievance_until = gs.current_turn + 2
	var src: Religion = gs.get_religion("islam")
	src.prestige = 100
	assert_true(dm.proclaim_interdict(gs, "islam", "judaism"), "nowy Interdykt przechodzi")
	assert_eq(target.interdict_grievance_from_id, "islam", "nowy źródło nadpisuje stary")
	assert_eq(target.interdict_grievance_until, gs.current_turn + DiplomacyManager.GRIEVANCE_WINDOW_TURNS + 1, "okno zresetowane")

func test_proclaim_interdict_does_not_set_grievance_on_immunity_block() -> void:
	# Spec sek.3: grievance jest zapisywane PRZED 'return true' — czyli tylko gdy akcja przeszła.
	# Immunity z Plan 06 blokuje akcję wcześniej, więc grievance NIE jest zapisywane.
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var src: Religion = gs.get_religion("islam")
	src.prestige = 100
	var target: Religion = gs.get_religion("judaism")
	target.interdict_immunity_until = gs.current_turn + 3
	assert_false(dm.proclaim_interdict(gs, "islam", "judaism"))
	assert_eq(target.interdict_grievance_from_id, "", "grievance NIE ustawione gdy Interdykt zablokowany przez immunity")
	assert_eq(target.interdict_grievance_until, 0)

# === Plan 21: compute_affinity ===

func test_plan21_constants_exist() -> void:
	assert_almost_eq(DiplomacyManager.AFFINITY_SAME_FAMILY, 35.0, 0.001)
	assert_almost_eq(DiplomacyManager.AFFINITY_RELATED_FAMILY, 20.0, 0.001)
	assert_almost_eq(DiplomacyManager.AFFINITY_CROSS_FAMILY, 5.0, 0.001)
	assert_almost_eq(DiplomacyManager.TRUST_AFFINITY_DRIFT_PER_TURN, 0.5, 0.001)
	assert_eq(DiplomacyManager.RELATED_FAMILY_PAIRS.size(), 3, "3 related pairs (Iranian bridge)")

func test_compute_affinity_same_family() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	# islam i western_christianity oba "abrahamic"
	var aff := dm.compute_affinity(gs.get_religion("islam"), gs.get_religion("western_christianity"))
	assert_almost_eq(aff, 35.0, 0.001)

func test_compute_affinity_related_family() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	# islam (abrahamic) + zoroastrianism (iranian) — pair w RELATED_FAMILY_PAIRS
	var aff := dm.compute_affinity(gs.get_religion("islam"), gs.get_religion("zoroastrianism"))
	assert_almost_eq(aff, 20.0, 0.001)

func test_compute_affinity_cross_family() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	# islam (abrahamic) + hinduism (dharmic) — brak w RELATED_FAMILY_PAIRS
	var aff := dm.compute_affinity(gs.get_religion("islam"), gs.get_religion("hinduism"))
	assert_almost_eq(aff, 5.0, 0.001)

func test_compute_affinity_no_family_default_cross() -> void:
	# Religia bez religious_family → cross
	var dm := DiplomacyManager.new()
	var r1 := Religion.new()
	r1.id = "test_a"
	r1.religious_family = ""
	var r2 := Religion.new()
	r2.id = "test_b"
	r2.religious_family = "abrahamic"
	var aff := dm.compute_affinity(r1, r2)
	assert_almost_eq(aff, 5.0, 0.001, "Empty family → cross")

func test_compute_affinity_symmetric() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	# Wszystkie 3 tiery symetryczne
	var islam: Religion = gs.get_religion("islam")
	var western: Religion = gs.get_religion("western_christianity")
	var zoro: Religion = gs.get_religion("zoroastrianism")
	var hindu: Religion = gs.get_religion("hinduism")
	assert_eq(dm.compute_affinity(islam, western), dm.compute_affinity(western, islam))
	assert_eq(dm.compute_affinity(islam, zoro), dm.compute_affinity(zoro, islam))
	assert_eq(dm.compute_affinity(islam, hindu), dm.compute_affinity(hindu, islam))

func test_compute_affinity_self_pair_returns_same_family() -> void:
	# Spec §4.2 edge case — self-pair zwraca SAME (35). State.relations w produkcji nigdy nie zawiera self-pair.
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var islam: Religion = gs.get_religion("islam")
	assert_almost_eq(dm.compute_affinity(islam, islam), 35.0, 0.001)

# === Plan 21: integration ===

func test_interdict_recovers_via_drift() -> void:
	var tm := _turns_without_npc_diplomacy()
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	# Setup trust = 35 (same-family baseline, islam ↔ western_christianity)
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 35.0
	# Interdykt obniża −25 → 10
	var islam: Religion = gs.get_religion("islam")
	islam.prestige = 100  # wymagany dla interdict cost
	dm.proclaim_interdict(gs, "islam", "western_christianity")
	assert_almost_eq(rel.theological_trust, 10.0, 0.001, "Interdykt −25")
	# Po 50 turach drift powinien recover do 35
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	for i in range(50):
		tm.process_turn(gs)
	assert_almost_eq(rel.theological_trust, 35.0, 0.001, "Drift recovery do baseline po 50 turach (10 → 10+50*0.5=35)")

func test_bootstrap_unlocks_missionaries_for_same_family() -> void:
	var tm := _turns_without_npc_diplomacy()
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	# Setup: start trust=0 (default), islam ↔ western_christianity (same family abrahamic, baseline 35)
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	assert_almost_eq(rel.theological_trust, 0.0, 0.001, "Start trust = 0")
	var western: Religion = gs.get_religion("western_christianity")
	var islam: Religion = gs.get_religion("islam")
	western.prestige = 100
	islam.prestige = 100
	# Explicit pre-check: send_missionaries failuje przed bootstrap (trust=0 ≤ 30)
	assert_false(dm.send_missionaries(gs, "western_christianity", "islam"),
		"Pre-bootstrap: misjonarze blokowani trust=0")
	# Odmowa niczego nie pobiera, więc prestiż western/islam pozostaje 100 — brak potrzeby re-pin.
	# Disable scholar/declare noise dla pozostałych NPC (nie islam, nie western)
	for r: Religion in gs.all_religions():
		if r.id != "islam" and r.id != "western_christianity":
			r.prestige = 0
	# Drift przez 70 turn (0 → 35). UWAGA: passive pressure / inne mechaniki tury mogą zmienić prestige
	# islam/western, więc po pętli re-pin'ujemy explicit.
	for i in range(70):
		tm.process_turn(gs)
	# Po drift trust == 35 (drift cap na affinity baseline) → > 30 unlock misjonarzy.
	# Stronger assertion: weryfikuje że drift terminuje na baseline (nie overshootuje) i jednocześnie spełnia próg.
	assert_almost_eq(rel.theological_trust, 35.0, 0.001, "Drift cap na affinity baseline (same family abrahamic = 35)")
	# Anti-flake: re-pin prestige before send_missionaries (po 70 turach prestige mógł się zmienić)
	western.prestige = 100
	islam.prestige = 100
	# Na sztucznej mapie z 6 prowincjami partię zakończyła już dominacja, a bramka odmawia po końcu gry.
	gs.game_outcome = null
	var success := dm.send_missionaries(gs, "western_christianity", "islam")
	assert_true(success, "Misjonarze unlocked po bootstrap")

# === Plan 22: compute_economic_affinity ===

func test_plan22_constants_exist() -> void:
	assert_almost_eq(DiplomacyManager.ECON_AFFINITY_STRONG_BORDER, 30.0, 0.001)
	assert_almost_eq(DiplomacyManager.ECON_AFFINITY_LIMITED_CONTACT, 15.0, 0.001)
	assert_almost_eq(DiplomacyManager.ECON_AFFINITY_NO_CONTACT, 5.0, 0.001)
	assert_almost_eq(DiplomacyManager.ECON_AFFINITY_DRIFT_PER_TURN, 0.5, 0.001)
	assert_eq(DiplomacyManager.ECON_STRONG_BORDER_PAIRS_THRESHOLD, 3)

func test_compute_econ_affinity_strong_border() -> void:
	# 3+ par sąsiednich prowincji między religiami → 30
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	# Buduj sztuczny graph: 3 prowincje religion A sąsiadujące z 3 prowincjami religion B
	var graph := ProvinceGraph.new()
	for i in range(3):
		var pa := Province.new()
		pa.id = "a%d" % i
		pa.owner = "islam"
		graph.add_province(pa)
		var pb := Province.new()
		pb.id = "b%d" % i
		pb.owner = "western_christianity"
		graph.add_province(pb)
		graph.add_edge("a%d" % i, "b%d" % i)
	var islam: Religion = gs.get_religion("islam")
	var western: Religion = gs.get_religion("western_christianity")
	var aff := dm.compute_economic_affinity(islam, western, graph)
	assert_almost_eq(aff, 30.0, 0.001)

func test_compute_econ_affinity_limited_contact_one_pair() -> void:
	# 1 para → 15
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var graph := ProvinceGraph.new()
	var pa := Province.new()
	pa.id = "a"
	pa.owner = "islam"
	graph.add_province(pa)
	var pb := Province.new()
	pb.id = "b"
	pb.owner = "western_christianity"
	graph.add_province(pb)
	graph.add_edge("a", "b")
	var islam: Religion = gs.get_religion("islam")
	var western: Religion = gs.get_religion("western_christianity")
	var aff := dm.compute_economic_affinity(islam, western, graph)
	assert_almost_eq(aff, 15.0, 0.001)

func test_compute_econ_affinity_limited_contact_two_pairs() -> void:
	# 2 pary (boundary, wciąż < threshold=3) → 15
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var graph := ProvinceGraph.new()
	for i in range(2):
		var pa := Province.new()
		pa.id = "a%d" % i
		pa.owner = "islam"
		graph.add_province(pa)
		var pb := Province.new()
		pb.id = "b%d" % i
		pb.owner = "western_christianity"
		graph.add_province(pb)
		graph.add_edge("a%d" % i, "b%d" % i)
	var islam: Religion = gs.get_religion("islam")
	var western: Religion = gs.get_religion("western_christianity")
	var aff := dm.compute_economic_affinity(islam, western, graph)
	assert_almost_eq(aff, 15.0, 0.001)

func test_compute_econ_affinity_no_contact() -> void:
	# 0 par → 5
	var dm := DiplomacyManager.new()
	var gs := _make_state()
	var graph := ProvinceGraph.new()
	var pa := Province.new()
	pa.id = "a"
	pa.owner = "islam"
	graph.add_province(pa)
	var pb := Province.new()
	pb.id = "b"
	pb.owner = "western_christianity"
	graph.add_province(pb)
	# BRAK add_edge — bez krawędzi
	var islam: Religion = gs.get_religion("islam")
	var western: Religion = gs.get_religion("western_christianity")
	var aff := dm.compute_economic_affinity(islam, western, graph)
	assert_almost_eq(aff, 5.0, 0.001)

func test_compute_econ_affinity_null_graph() -> void:
	# graph == null → 5 (defensive)
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var islam: Religion = gs.get_religion("islam")
	var western: Religion = gs.get_religion("western_christianity")
	var aff := dm.compute_economic_affinity(islam, western, null)
	assert_almost_eq(aff, 5.0, 0.001)

func test_compute_econ_affinity_self_pair() -> void:
	# Spec §4.2 edge case — self-pair → 5 (defensive divergence od Plan 21 trust=35).
	# Econ = przepływ, nie dziedziczenie — religia "nie handluje sama ze sobą".
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var islam: Religion = gs.get_religion("islam")
	var aff := dm.compute_economic_affinity(islam, islam, gs.province_graph)
	assert_almost_eq(aff, 5.0, 0.001)

func test_compute_econ_affinity_symmetric() -> void:
	# Symetryczność: compute(a, b) == compute(b, a) dla 3 tierów.
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var islam: Religion = gs.get_religion("islam")
	var western: Religion = gs.get_religion("western_christianity")
	var graph_strong := ProvinceGraph.new()
	for i in range(3):
		var pa := Province.new()
		pa.id = "a%d" % i
		pa.owner = "islam"
		graph_strong.add_province(pa)
		var pb := Province.new()
		pb.id = "b%d" % i
		pb.owner = "western_christianity"
		graph_strong.add_province(pb)
		graph_strong.add_edge("a%d" % i, "b%d" % i)
	assert_eq(dm.compute_economic_affinity(islam, western, graph_strong),
		dm.compute_economic_affinity(western, islam, graph_strong))
	# Empty graph (0 par) — also symmetric
	var graph_empty := ProvinceGraph.new()
	assert_eq(dm.compute_economic_affinity(islam, western, graph_empty),
		dm.compute_economic_affinity(western, islam, graph_empty))

func test_count_adjacent_pairs_helper() -> void:
	# Helper bezpośredni — counts dla 0/1/2/3 par bez konwersji do tier.
	# GDScript zezwala na wywołanie metod prefiksowanych `_` z testów.
	var dm := DiplomacyManager.new()
	# 0 par
	var g0 := ProvinceGraph.new()
	var p_a := Province.new(); p_a.id = "a"; p_a.owner = "islam"; g0.add_province(p_a)
	var p_b := Province.new(); p_b.id = "b"; p_b.owner = "western_christianity"; g0.add_province(p_b)
	assert_eq(dm._count_adjacent_province_pairs(g0, "islam", "western_christianity"), 0)
	# 1 para
	g0.add_edge("a", "b")
	assert_eq(dm._count_adjacent_province_pairs(g0, "islam", "western_christianity"), 1)
	# 3 pary
	var g3 := ProvinceGraph.new()
	for i in range(3):
		var pa := Province.new(); pa.id = "a%d" % i; pa.owner = "islam"; g3.add_province(pa)
		var pb := Province.new(); pb.id = "b%d" % i; pb.owner = "western_christianity"; g3.add_province(pb)
		g3.add_edge("a%d" % i, "b%d" % i)
	assert_eq(dm._count_adjacent_province_pairs(g3, "islam", "western_christianity"), 3)

# === Plan 22: integration ===

func test_suzerainty_plus_drift_unlocks_partial_economy() -> void:
	# Strong border → drift do 30 → +20 suzerainty → 50 (< alliance threshold 60, ale meaningful budget)
	var tm := TurnManager.new()
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	# Setup strong border graph
	var graph := ProvinceGraph.new()
	for i in range(3):
		var pa := Province.new(); pa.id = "a%d" % i; pa.owner = "islam"; graph.add_province(pa)
		var pb := Province.new(); pb.id = "b%d" % i; pb.owner = "western_christianity"; graph.add_province(pb)
		graph.add_edge("a%d" % i, "b%d" % i)
	gs.province_graph = graph
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.economic_cooperation = 0.0
	# Trust bootstrap (Plan 21) niech już zrobi swoje, by suzerainty (>40) był dostępny.
	# Skrót testowy: set trust direct, bo trust drift jest osobny system.
	rel.theological_trust = 50.0
	# Disable NPC noise
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	# Drift przez 60 turn — econ powinno osiągnąć 30
	for i in range(60):
		tm.process_turn(gs)
	# Anti-flake: trust mógł driftować jeśli ustawiony na 50 i affinity > 50 (nie w abrahamic-abrahamic — affinity=35, so trust stable above).
	# Econ powinien być capped na 30 (strong border baseline).
	assert_almost_eq(rel.economic_cooperation, 30.0, 0.001, "Po 60t drift econ at baseline 30")
	# Now apply suzerainty — wymaga prestige + trust > 40. Re-pin prestige.
	var western: Religion = gs.get_religion("western_christianity")
	var islam: Religion = gs.get_religion("islam")
	western.prestige = 100
	islam.prestige = 100
	# Re-pin trust (drift mógł zmienić)
	rel.theological_trust = 50.0
	# Na sztucznej mapie z 6 prowincjami partię zakończyła już dominacja, a bramka odmawia po końcu gry.
	gs.game_outcome = null
	# Klientem jest gracz, więc nie obowiązują warunki interesu klienta NPC (spec 23 etap 6a).
	var ok := dm.recognize_suzerainty(gs, "islam", "western_christianity")
	assert_true(ok, "Suzerainty powinien przejść (trust>40)")
	# Suzerainty add'uje +20 → 50
	assert_almost_eq(rel.economic_cooperation, 50.0, 0.001, "Suzerainty bonus addytywny do drift baseline")

func test_econ_drift_with_trust_drift_independent() -> void:
	# Cross-family (trust affinity=5) ale strong border geographic (econ affinity=30).
	# Drift'ują oba pola w _process_diplomacy niezależnie.
	var tm := TurnManager.new()
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	# islam (abrahamic) ↔ hinduism (dharmic) — cross-family (trust=5)
	# Symuluj strong border geographically (3+ par)
	var graph := ProvinceGraph.new()
	for i in range(3):
		var pa := Province.new(); pa.id = "i%d" % i; pa.owner = "islam"; graph.add_province(pa)
		var pb := Province.new(); pb.id = "h%d" % i; pb.owner = "hinduism"; graph.add_province(pb)
		graph.add_edge("i%d" % i, "h%d" % i)
	gs.province_graph = graph
	var rel := dm.get_or_create_relation(gs, "islam", "hinduism")
	rel.theological_trust = 0.0
	rel.economic_cooperation = 0.0
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	# Drift przez 60 turn — trust osiągnie 5 (cap), econ osiągnie 30 (cap). NIEZALEŻNIE.
	for i in range(60):
		tm.process_turn(gs)
	assert_almost_eq(rel.theological_trust, 5.0, 0.001, "Trust cross-family cap=5")
	assert_almost_eq(rel.economic_cooperation, 30.0, 0.001, "Econ strong border cap=30")
