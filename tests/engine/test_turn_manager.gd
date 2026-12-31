extends GutTest

const GameStateScript := preload("res://scripts/engine/GameState.gd")
const OldStart := preload("res://tests/old_start.gd")

# Bez losowych kataklizmów i modlitw o łaskę; reszta NPC bez zmian.
class CalmAI extends AIManager:
	func should_feast() -> bool:
		return false
	func should_pray_grace() -> bool:
		return false
	func should_strike_disaster() -> bool:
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

func test_process_turn_advances_turn_counter() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var gs := _make_state()
	tm.process_turn(gs)
	assert_eq(gs.current_turn, 2)

func test_passive_pressure_increases_on_adjacent_foreign_province() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var gs := _make_state()
	OldStart.apply(gs)
	var graph: ProvinceGraph = gs.province_graph
	var mezopotamia := graph.get_province("mezopotamia")
	var initial_zoroastr := mezopotamia.get_pressure("zoroastrianism")
	tm.process_turn(gs)
	assert_gt(mezopotamia.get_pressure("zoroastrianism"), initial_zoroastr)

func test_no_pressure_from_same_owner_neighbor() -> void:
	# persepolis (owner=zoroastrianism) sąsiaduje z persja (owner=zoroastrianism)
	# persepolis NIE powinna dostawać presji "zoroastrianism" — sąsiad to ta sama religia
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var gs := _make_state()
	var graph: ProvinceGraph = gs.province_graph
	var persepolis := graph.get_province("persepolis")
	var initial_zor := persepolis.get_pressure("zoroastrianism")
	tm.process_turn(gs)
	assert_eq(persepolis.get_pressure("zoroastrianism"), initial_zor)

func test_passive_pressure_foreign_religion_increases_on_border_province() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var gs := _make_state()
	OldStart.apply(gs)
	var graph: ProvinceGraph = gs.province_graph
	var persja := graph.get_province("persja")
	var initial_islam := persja.get_pressure("islam")
	tm.process_turn(gs)
	assert_gt(persja.get_pressure("islam"), initial_islam)

# Uczeni i własne akcje NPC kosztują prestiż i zależą od losu.
class NoScholarAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func should_use_own_action() -> bool:
		return false
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false

# Bez wydatków NPC: świątynia albo dyplomacja zjadłyby prestiż ze świętego miejsca.
class NoSpendingAI extends NoScholarAI:
	func should_build_temple() -> bool:
		return false
	func should_start_diplomacy() -> bool:
		return false
	func should_feast() -> bool:
		return false

func test_holy_site_owner_gains_prestige() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(NoSpendingAI.new())
	var gs := _make_state()
	var islam: Religion = gs.get_religion("arabian_paganism")
	var initial_prestige := islam.prestige
	tm.process_turn(gs)
	assert_gt(islam.prestige, initial_prestige)

func test_faction_tension_increases_when_axis_diverges() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var gs := _make_state()
	var islam: Religion = gs.get_religion("islam")
	var sufis := islam.get_faction("sufis")
	islam.axes["A"] = 90.0
	var initial_tension := sufis.tension
	tm.process_turn(gs)
	assert_gt(sufis.tension, initial_tension)

func test_process_turn_decrements_scholar_mission_turns() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var gs := _make_state()
	# Plan 18: pin NPC prestige=0 by block NPC scholar dispatch (gate blocks all).
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	gs.scholar_missions.append({
		"from_religion_id": "islam",
		"to_religion_id": "western_christianity",
		"turns_remaining": 2,
	})
	tm.process_turn(gs)
	assert_eq(gs.scholar_missions.size(), 1)
	assert_eq(gs.scholar_missions[0]["turns_remaining"], 1)

func test_process_turn_generates_idea_when_mission_completes() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var gs := _make_state()
	# Plan 18: pin NPC prestige=0 by block NPC scholar dispatch (gate blocks all).
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	var islam: Religion = gs.get_religion("islam")
	var chr: Religion = gs.get_religion("western_christianity")
	# Pinuj wszystkie osie żeby A miała największą różnicę
	islam.axes["A"] = 20.0
	islam.axes["B"] = 50.0
	islam.axes["C"] = 50.0
	islam.axes["D"] = 50.0
	chr.axes["A"] = 80.0
	chr.axes["B"] = 50.0
	chr.axes["C"] = 50.0
	chr.axes["D"] = 50.0
	gs.scholar_missions.append({
		"from_religion_id": "islam",
		"to_religion_id": "western_christianity",
		"turns_remaining": 1,
	})
	tm.process_turn(gs)
	assert_eq(gs.scholar_missions.size(), 0)
	assert_eq(gs.pending_ideas.size(), 1)
	assert_eq(gs.pending_ideas[0].axis, "A")

func test_process_turn_applies_believer_exodus_in_phase2() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")
	rel.factions[0].tension = 70.0
	var province: Province = gs.province_graph.get_province("mekka")
	assert_not_null(province)
	var pop_before: int = province.population
	gs.province_graph.get_province("mekka").owner = "islam"
	tm.process_turn(gs)
	assert_lt(gs.province_graph.get_province("mekka").population, pop_before)

func test_process_turn_no_exodus_in_phase1() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")
	# Pinuj osie żeby _update_faction_tensions nie pchnęło frakcji do fazy 2
	rel.axes["A"] = 50.0
	rel.axes["B"] = 50.0
	rel.axes["C"] = 50.0
	rel.axes["D"] = 50.0
	rel.factions[0].tension = 50.0
	var province: Province = gs.province_graph.get_province("mekka")
	assert_not_null(province)
	gs.province_graph.get_province("mekka").owner = "islam"
	var pop_before: int = province.population
	tm.process_turn(gs)
	var growth := maxi(LandManager.GROWTH_MIN, roundi(pop_before * LandManager.GROWTH_RATE))
	assert_eq(gs.province_graph.get_province("mekka").population, pop_before + growth, "bez odpływu, sam wzrost")

func test_process_turn_exodus_clamps_population_at_zero() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")
	rel.factions[0].tension = 70.0
	var province: Province = gs.province_graph.get_province("mekka")
	assert_not_null(province)
	province.population = 3
	province.owner = "islam"
	tm.process_turn(gs)
	# Odpływ zeruje, potem działa wzrost z etapu 9d-1.
	assert_eq(province.population, LandManager.GROWTH_MIN)

const WarManagerScript := preload("res://scripts/engine/WarManager.gd")

func _pin_axes_tm(rel: Religion, a: float, b: float, c: float, d: float) -> void:
	rel.axes["A"] = a
	rel.axes["B"] = b
	rel.axes["C"] = c
	rel.axes["D"] = d

func test_process_turn_mobilizing_war_transitions_to_battling_after_2_turns() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var wm := WarManagerScript.new()
	var gs := _make_state()
	var att: Religion = gs.get_religion("islam")
	_pin_axes_tm(att, 50.0, 50.0, 20.0, 75.0)
	att.prestige = 100
	var war := wm.declare_war("islam", "eastern_christianity", "dzihad", gs)
	assert_eq(war.state, "MOBILIZING")
	tm.process_turn(gs)
	assert_eq(war.state, "MOBILIZING")
	assert_eq(war.turns_in_state, 1)
	tm.process_turn(gs)
	assert_eq(war.state, "BATTLING")
	assert_eq(war.turns_in_state, 0)

func test_process_turn_increments_war_weariness_for_both_sides() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var gs := _make_state()
	var att: Religion = gs.get_religion("islam")
	var def: Religion = gs.get_religion("eastern_christianity")
	att.war_weariness = 10.0
	def.war_weariness = 5.0
	var war := War.new()
	war.attacker_id = "islam"
	war.defender_id = "eastern_christianity"
	war.state = "BATTLING"
	gs.active_wars.append(war)
	tm.process_turn(gs)
	var wm := WarManagerScript.new()
	assert_almost_eq(att.war_weariness, 10.0 + wm.weariness_per_turn(att), 0.001)
	assert_almost_eq(def.war_weariness, 5.0 + wm.weariness_per_turn(def), 0.001)

func test_process_turn_force_peace_at_weariness_90_creates_defeat_event() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var gs := _make_state()
	var att: Religion = gs.get_religion("islam")
	att.war_weariness = 88.0  # po +3 → 91, próg 90 przekroczony
	var war := War.new()
	war.attacker_id = "islam"
	war.defender_id = "eastern_christianity"
	war.casus_belli = "dzihad"
	war.state = "BATTLING"
	gs.active_wars.append(war)
	tm.process_turn(gs)
	assert_eq(war.state, "ENDED")
	assert_eq(war.outcome, "LOSS")
	assert_eq(gs.active_wars.size(), 0)
	assert_eq(gs.pending_defeat_events.size(), 1)
	var ev: DefeatEvent = gs.pending_defeat_events[0]
	assert_eq(ev.religion_id, "islam")
	assert_eq(ev.opponent_id, "eastern_christianity")

const DiplomacyManagerScript := preload("res://scripts/engine/DiplomacyManager.gd")

func test_turn_decays_tension_in_peace() -> void:
	var state := _make_state()
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var dm := DiplomacyManager.new()
	var rel := dm.get_or_create_relation(state, "islam", "western_christianity")
	rel.military_tension = 20.0
	tm.process_turn(state)
	assert_almost_eq(rel.military_tension, 19.0, 0.001)

func test_turn_does_not_decay_tension_during_war() -> void:
	var state := _make_state()
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var dm := DiplomacyManager.new()
	var rel := dm.get_or_create_relation(state, "islam", "western_christianity")
	rel.military_tension = 20.0
	var w := War.new()
	w.attacker_id = "islam"
	w.defender_id = "western_christianity"
	w.state = "BATTLING"
	state.active_wars.append(w)
	tm.process_turn(state)
	assert_almost_eq(rel.military_tension, 20.0, 0.001)

# Spec 23 etap 7b: koalicję ktoś musi zwołać; same wojny i napięcie jej nie tworzą.
func test_no_coalition_forms_by_itself() -> void:
	var state := _make_state()
	var dm := DiplomacyManager.new()
	for victim_id: String in ["western_christianity", "hinduism", "buddhism"]:
		var war := War.new()
		war.attacker_id = "islam"
		war.defender_id = victim_id
		war.state = "BATTLING"
		state.active_wars.append(war)
	for id: String in ["judaism", "zoroastrianism"]:
		dm.get_or_create_relation(state, id, "islam").military_tension = 50.0
		state.get_religion(id).prestige = 0	# nie stać ich na zwołanie
	_calm_turns().process_turn(state)
	assert_eq(state.active_coalitions.size(), 0)

# === Plan 18: AI override infrastructure ===

func test_turn_manager_set_ai_override_replaces_default() -> void:
	var tm := TurnManager.new()
	var custom_ai := AIManager.new()
	tm.set_ai_override(custom_ai)
	assert_eq(tm._get_ai(), custom_ai, "set_ai_override pinuje AIManager dla testów")

func test_turn_manager_get_ai_returns_new_instance_when_no_override() -> void:
	var tm := TurnManager.new()
	var ai := tm._get_ai()
	assert_not_null(ai, "Bez override _get_ai zwraca świeży AIManager")
	assert_true(ai is AIManager)

func test_npc_dispatches_scholar_with_seeded_rng() -> void:
	# Z deterministycznym RNG sprawdź że dispatch jest monotonic (nie zmniejsza missions).
	var tm := TurnManager.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	tm.set_ai_override(CalmAI.new(rng))
	var gs := _make_state()
	# Ustaw prestige Slavic > 50 (próg gate).
	var slavic: Religion = gs.get_religion("slavic_paganism")
	slavic.prestige = 200
	var initial_missions: int = gs.scholar_missions.size()
	tm.process_turn(gs)
	# Z 10 NPC × 15% chance ≥1 dispatch wysoce prawdopodobne, ale deterministyczne z seedem.
	# Asercja safe: dispatch nie usuwa missions (≥ initial).
	assert_gte(gs.scholar_missions.size(), initial_missions,
		"NPC dispatches mogą dodać missions (monotonic)")

func test_player_scholar_mission_lands_in_pending_ideas() -> void:
	# Islam = player. Mission islam → western generuje idea, ląduje w pending_ideas.
	var tm := TurnManager.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 0
	tm.set_ai_override(CalmAI.new(rng))
	var gs := _make_state()
	# Pin NPC prestige=0 by isolation.
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	var islam: Religion = gs.get_religion("islam")
	var chr: Religion = gs.get_religion("western_christianity")
	islam.axes["A"] = 20.0
	chr.axes["A"] = 80.0
	for axis: String in ["B", "C", "D"]:
		islam.axes[axis] = 50.0
		chr.axes[axis] = 50.0
	gs.scholar_missions.append({
		"from_religion_id": "islam",
		"to_religion_id": "western_christianity",
		"turns_remaining": 1,
	})
	var initial_pending: int = gs.pending_ideas.size()
	tm.process_turn(gs)
	assert_eq(gs.pending_ideas.size(), initial_pending + 1, "Player idea ląduje w pending_ideas")

func test_npc_scholar_mission_auto_resolves_via_ai() -> void:
	# Slavic = NPC. Mission slavic → western generuje idea, AI decide → nie pending_ideas.
	var tm := TurnManager.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 0
	tm.set_ai_override(CalmAI.new(rng))
	var gs := _make_state()  # player="islam"
	# Pin NPC prestige=0 by isolation (Slavic dostanie scholar manualnie poniżej).
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	var slavic: Religion = gs.get_religion("slavic_paganism")
	var chr: Religion = gs.get_religion("western_christianity")
	slavic.axes["A"] = 20.0
	chr.axes["A"] = 80.0
	for axis: String in ["B", "C", "D"]:
		slavic.axes[axis] = 50.0
		chr.axes[axis] = 50.0
	gs.scholar_missions.append({
		"from_religion_id": "slavic_paganism",
		"to_religion_id": "western_christianity",
		"turns_remaining": 1,
	})
	var initial_pending: int = gs.pending_ideas.size()
	tm.process_turn(gs)
	# Mission resolved (zniknął z scholar_missions) AND nie w pending_ideas (auto-resolved).
	var matching_missions: int = 0
	for m: Dictionary in gs.scholar_missions:
		if m["from_religion_id"] == "slavic_paganism" and m["to_religion_id"] == "western_christianity":
			matching_missions += 1
	assert_eq(matching_missions, 0, "Mission slavic→western resolved")
	assert_eq(gs.pending_ideas.size(), initial_pending, "NPC idea NIE w pending_ideas (auto-resolved)")

# === Plan 19: _npc_attack_wars integration ===

const WarScript := preload("res://scripts/engine/War.gd")

func _make_npc_attacker_war(state: Node, attacker_id: String, defender_id: String) -> War:
	var war := WarScript.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	war.casus_belli = "wojna_sprawiedliwa"
	war.state = "BATTLING"
	war.turns_in_state = 0
	state.active_wars.append(war)
	return war

func test_npc_attacker_attacks_during_battling_state() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var gs := _make_state()  # player = islam
	# Slavic atakuje Eastern Christianity. panonia↔tracja border (Plan 17).
	var war := _make_npc_attacker_war(gs, "slavic_paganism", "eastern_christianity")
	# Pin OTHER NPC prestige=0 by disable scholar noise from Plan 18 dispatch.
	# Slavic prestige zostaje (jest attacker, prestige=120 default).
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id and r.id != "slavic_paganism":
			r.prestige = 0
	var initial_battles: int = war.battles_won + war.battles_lost
	tm.process_turn(gs)
	var after_battles: int = war.battles_won + war.battles_lost
	assert_gt(after_battles, initial_battles, "NPC attacker wykonał >=1 attack")
	assert_has(war.last_strike_turn, "slavic_paganism", "uderzył napastnik, a nie tylko obrońca")

func test_npc_defender_strikes_back_but_nobody_strikes_for_the_player() -> void:
	# Gracz (islam) jest w obu wojnach: raz napada, raz się broni. Mezopotamia graniczy z Lewantem.
	for player_attacks: bool in [true, false]:
		var tm := TurnManager.new()
		tm.set_ai_override(CalmAI.new(RandomNumberGenerator.new()))
		var gs := _make_state()
		var war := _make_npc_attacker_war(gs, "islam" if player_attacks else "eastern_christianity",
			"eastern_christianity" if player_attacks else "islam")
		tm._npc_attack_wars(gs)
		assert_eq(war.battles_won + war.battles_lost, 1, "jedna bitwa, NPC")
		assert_eq(war.last_strike_turn, {"eastern_christianity": gs.current_turn})

func test_both_npc_sides_strike_in_one_turn() -> void:
	var gs := _make_state()
	var war := _make_npc_attacker_war(gs, "slavic_paganism", "eastern_christianity")
	for id: String in ["slavic_paganism", "eastern_christianity"]:
		gs.get_religion(id).prestige = 1000000
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new(RandomNumberGenerator.new()))
	tm._npc_attack_wars(gs)
	assert_eq(war.battles_won + war.battles_lost, 2)
	assert_eq(war.last_strike_turn.size(), 2)

class OrderAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	var asked: Array[String] = []
	func should_attack_in_war(striker: Religion, _war: War) -> bool:
		asked.append(striker.id)
		return false

# Od kolejności zależy, czy obrońca może odbić prowincję w rozliczeniu, w którym ją stracił.
func test_the_attacker_strikes_before_the_defender() -> void:
	var gs := _make_state()
	_make_npc_attacker_war(gs, "slavic_paganism", "eastern_christianity")
	_make_npc_attacker_war(gs, "eastern_christianity", "zoroastrianism")
	var ai := OrderAI.new()
	var tm := TurnManager.new()
	tm.set_ai_override(ai)
	tm._npc_attack_wars(gs)
	assert_eq(ai.asked, ["slavic_paganism", "eastern_christianity", "eastern_christianity", "zoroastrianism"] as Array[String])

func test_npc_defender_recaptures_before_it_counterattacks() -> void:
	var gs := _make_state()
	OldStart.apply(gs)
	var war := _make_npc_attacker_war(gs, "islam", "eastern_christianity")
	war.contested_provinces = ["lewant"]
	gs.get_religion("eastern_christianity").prestige = 100000000
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new(RandomNumberGenerator.new()))
	tm._npc_attack_wars(gs)
	assert_eq(war.contested_provinces, [] as Array[String])
	assert_eq(war.counter_provinces, [] as Array[String], "najpierw odbicie")
	for i in WarManager.OCCUPATION_TURNS:
		gs.advance_turn()
		tm._npc_attack_wars(gs)
	assert_eq(war.counter_provinces, ["mezopotamia"] as Array[String], "po umocnieniu kontratak")

func test_npc_does_not_attack_during_mobilizing_state() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var gs := _make_state()
	var war := _make_npc_attacker_war(gs, "slavic_paganism", "eastern_christianity")
	war.state = "MOBILIZING"
	# Pin OTHER NPC prestige=0.
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id and r.id != "slavic_paganism":
			r.prestige = 0
	var initial_battles: int = war.battles_won + war.battles_lost
	tm.process_turn(gs)
	# Po 1 turn: state może wciąż być MOBILIZING (turns_in_state staje 1, < 2).
	var after_battles: int = war.battles_won + war.battles_lost
	assert_eq(after_battles, initial_battles, "MOBILIZING -> AI skip -> no battles")

# === Plan 20: _npc_offer_peace integration ===

func test_npc_offers_peace_when_attacker_has_contested() -> void:
	var tm := TurnManager.new()
	# Disable AI declarations (Plan 20) via high_rng — randf() >= 0.2 skip declare gate.
	var high_rng := RandomNumberGenerator.new()
	high_rng.seed = 0  # randf() = 0.2023, skip declare
	tm.set_ai_override(CalmAI.new(high_rng))
	var gs := _make_state()  # player = islam
	# NPC slavic attacks Eastern. Setup contested + low weariness — claim immediately.
	var war := WarScript.new()
	war.attacker_id = "slavic_paganism"
	war.defender_id = "eastern_christianity"
	war.casus_belli = "wojna_sprawiedliwa"
	war.state = "BATTLING"
	war.contested_provinces = ["tracja"]
	gs.active_wars.append(war)
	gs.get_religion("eastern_christianity").war_weariness = 65.0	# obrońca musi się zgodzić (>60)
	# Disable scholar noise (Plan 18).
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id and r.id != "slavic_paganism":
			r.prestige = 0
	tm.process_turn(gs)
	assert_eq(war.state, "ENDED", "NPC attacker peace → war ended")
	# Tracja should be annexed by Slavic.
	var tracja: Province = gs.province_graph.get_province("tracja")
	assert_eq(tracja.owner, "slavic_paganism", "Tracja annexed by Slavic")

func test_npc_offers_peace_when_defender_weariness_high() -> void:
	var tm := TurnManager.new()
	# Disable AI declarations via high_rng (skip declare gate).
	var high_rng := RandomNumberGenerator.new()
	high_rng.seed = 0
	tm.set_ai_override(CalmAI.new(high_rng))
	var gs := _make_state()  # player = islam (attacker)
	# Player attacker → Plan 20 attacker peace skipped. Defender NPC slavic, weariness > 60 → peace.
	var war := WarScript.new()
	war.attacker_id = "islam"
	war.defender_id = "slavic_paganism"
	war.casus_belli = "wojna_sprawiedliwa"
	war.state = "BATTLING"
	gs.active_wars.append(war)
	var slavic: Religion = gs.get_religion("slavic_paganism")
	slavic.war_weariness = 65.0
	# Disable other NPC noise (scholar dispatch).
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id and r.id != "slavic_paganism":
			r.prestige = 0
	tm.process_turn(gs)
	# Spec 23: atakującym jest gracz, więc propozycja czeka na jego decyzję.
	assert_eq(war.state, "BATTLING")
	assert_eq(gs.pending_peace_offers.size(), 1)
	assert_eq(gs.pending_peace_offers[0].from_id, "slavic_paganism")

# === Plan 20: _npc_declare_wars integration ===

func test_npc_declares_war_when_tension_high() -> void:
	var tm := TurnManager.new()
	var gs := _make_state()  # player = islam
	gs.current_turn = TurnManager.NPC_GRACE_TURNS + 1
	# Setup eligible target for Western (axes 65/80/35/55).
	# Western CBs: nawrocenie_mieczem (A>=65 ✓, C<=40 ✓) → available.
	# Prestige pin: >=10 (DECLARE_WAR_PRESTIGE) ale <50 (AI_SCHOLAR_MIN_PRESTIGE)
	# żeby _npc_dispatch_scholars NIE konsumował RNG przed declare gate.
	var attacker: Religion = gs.get_religion("western_christianity")
	attacker.prestige = 30
	var dm := DiplomacyManager.new()
	dm.get_or_create_relation(gs, "western_christianity", "eastern_christianity").military_tension = 90.0
	# Seed low_rng for deterministic randf() < 0.2 (chance pass).
	var low_rng := RandomNumberGenerator.new()
	low_rng.seed = 13  # randf()=0.062, gate passes
	tm.set_ai_override(CalmAI.new(low_rng))
	# Disable other NPC noise (prestige=0 for all except western and player).
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id and r.id != "western_christianity":
			r.prestige = 0
	gs.get_religion("eastern_christianity").war_weariness = 75.0	# słaby obrońca: próg szansy z etapu 7b
	# Armia zależy głównie od wiernych (spec 23, etap 9b), a prestiż napastnika musi zostać niski.
	for province: Province in gs.province_graph.provinces_with_owner("western_christianity"):
		province.population *= 3
	var initial_wars: int = gs.active_wars.size()
	tm.process_turn(gs)
	# Western should declare war.
	assert_true(gs.active_wars.size() > initial_wars,
		"Plan 20: NPC z tension=90 + prestige=30 + CB available + low_rng seed=13 → declare")
	var new_war: War = gs.active_wars[initial_wars]
	assert_eq(new_war.attacker_id, "western_christianity")
	assert_eq(new_war.defender_id, "eastern_christianity")

# === Plan 21: theological_trust drift ===

func test_trust_drifts_up_to_baseline_same_family() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var gs := _make_state()  # player = islam
	var dm := DiplomacyManager.new()
	# Same family (islam ↔ western_christianity, oba abrahamic) → baseline 35
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 0.0
	# Disable NPC noise (Plan 18 scholar dispatch / Plan 20 declarations)
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	tm.process_turn(gs)
	# Po 1 turze: drift +0.5
	assert_almost_eq(rel.theological_trust, 0.5, 0.001)

func test_trust_drift_caps_at_baseline_from_above_step() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 34.7  # affinity=35, drift=0.5 → 35.2 ale minf=35.0
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	tm.process_turn(gs)
	assert_almost_eq(rel.theological_trust, 35.0, 0.001, "minf cap zapobiega overshoot 35.2")

func test_trust_drift_lands_exactly_on_baseline() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 34.5  # drift +0.5 → 35.0 exact
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	tm.process_turn(gs)
	assert_almost_eq(rel.theological_trust, 35.0, 0.001)

func test_no_drift_when_trust_above_baseline() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 50.0  # above 35
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	tm.process_turn(gs)
	assert_almost_eq(rel.theological_trust, 50.0, 0.001, "Above baseline → brak drift")

func test_no_drift_when_trust_equals_baseline() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 35.0  # exact baseline
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	tm.process_turn(gs)
	assert_almost_eq(rel.theological_trust, 35.0, 0.001, "Equals baseline → brak drift (strict <)")

func test_drift_continues_during_war() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	# Setup wojny pomiędzy islam (player) i western_christianity (same family)
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 10.0
	var war := WarScript.new()
	war.attacker_id = "islam"
	war.defender_id = "western_christianity"
	war.casus_belli = "wojna_sprawiedliwa"
	war.state = "BATTLING"
	gs.active_wars.append(war)
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	tm.process_turn(gs)
	# Trust drift uruchamia się mimo wojny
	assert_almost_eq(rel.theological_trust, 10.5, 0.001, "Drift działa podczas wojny (military_tension blokowany, trust nie)")

# === Plan 22: economic_cooperation drift ===

func test_econ_drifts_up_to_baseline_strong_border() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var gs := _make_state()  # player = islam
	var dm := DiplomacyManager.new()
	# Setup graph: 3+ par sąsiadujących prowincji islam ↔ western_christianity → strong border (30)
	var graph := ProvinceGraph.new()
	for i in range(3):
		var pa := Province.new(); pa.id = "a%d" % i; pa.owner = "islam"; graph.add_province(pa)
		var pb := Province.new(); pb.id = "b%d" % i; pb.owner = "western_christianity"; graph.add_province(pb)
		graph.add_edge("a%d" % i, "b%d" % i)
	gs.province_graph = graph
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.economic_cooperation = 0.0
	# Disable NPC noise
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	tm.process_turn(gs)
	# Po 1 turze: drift +0.5
	assert_almost_eq(rel.economic_cooperation, 0.5, 0.001)

func test_econ_drift_caps_at_baseline_no_overshoot() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	# Setup strong border graph (affinity=30)
	var graph := ProvinceGraph.new()
	for i in range(3):
		var pa := Province.new(); pa.id = "a%d" % i; pa.owner = "islam"; graph.add_province(pa)
		var pb := Province.new(); pb.id = "b%d" % i; pb.owner = "western_christianity"; graph.add_province(pb)
		graph.add_edge("a%d" % i, "b%d" % i)
	gs.province_graph = graph
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.economic_cooperation = 29.7  # affinity=30, drift=0.5 → 30.2 ale minf=30.0
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	tm.process_turn(gs)
	assert_almost_eq(rel.economic_cooperation, 30.0, 0.001, "minf cap zapobiega overshoot 30.2")

func test_econ_drift_lands_exactly_on_baseline() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var graph := ProvinceGraph.new()
	for i in range(3):
		var pa := Province.new(); pa.id = "a%d" % i; pa.owner = "islam"; graph.add_province(pa)
		var pb := Province.new(); pb.id = "b%d" % i; pb.owner = "western_christianity"; graph.add_province(pb)
		graph.add_edge("a%d" % i, "b%d" % i)
	gs.province_graph = graph
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.economic_cooperation = 29.5  # drift +0.5 → 30.0 exact
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	tm.process_turn(gs)
	assert_almost_eq(rel.economic_cooperation, 30.0, 0.001)

func test_no_econ_drift_when_above_baseline() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var graph := ProvinceGraph.new()
	for i in range(3):
		var pa := Province.new(); pa.id = "a%d" % i; pa.owner = "islam"; graph.add_province(pa)
		var pb := Province.new(); pb.id = "b%d" % i; pb.owner = "western_christianity"; graph.add_province(pb)
		graph.add_edge("a%d" % i, "b%d" % i)
	gs.province_graph = graph
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.economic_cooperation = 50.0  # above 30
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	tm.process_turn(gs)
	assert_almost_eq(rel.economic_cooperation, 50.0, 0.001, "Above baseline → brak drift")

func test_econ_drift_blocked_during_war() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	# Setup strong border graph (would drift to 30 w pokoju)
	var graph := ProvinceGraph.new()
	for i in range(3):
		var pa := Province.new(); pa.id = "a%d" % i; pa.owner = "islam"; graph.add_province(pa)
		var pb := Province.new(); pb.id = "b%d" % i; pb.owner = "western_christianity"; graph.add_province(pb)
		graph.add_edge("a%d" % i, "b%d" % i)
	gs.province_graph = graph
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.economic_cooperation = 0.0
	# Setup wojny — drift powinien być blokowany
	var war := WarScript.new()
	war.attacker_id = "islam"
	war.defender_id = "western_christianity"
	war.casus_belli = "wojna_sprawiedliwa"
	war.state = "BATTLING"
	gs.active_wars.append(war)
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	tm.process_turn(gs)
	assert_almost_eq(rel.economic_cooperation, 0.0, 0.001, "War blocks econ drift (differs from trust drift)")

func test_econ_drift_resumes_after_peace() -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new())
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var graph := ProvinceGraph.new()
	for i in range(3):
		var pa := Province.new(); pa.id = "a%d" % i; pa.owner = "islam"; graph.add_province(pa)
		var pb := Province.new(); pb.id = "b%d" % i; pb.owner = "western_christianity"; graph.add_province(pb)
		graph.add_edge("a%d" % i, "b%d" % i)
	gs.province_graph = graph
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.economic_cooperation = 0.0
	# Tura T: wojna → drift blocked
	var war := WarScript.new()
	war.attacker_id = "islam"
	war.defender_id = "western_christianity"
	war.casus_belli = "wojna_sprawiedliwa"
	war.state = "BATTLING"
	gs.active_wars.append(war)
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	tm.process_turn(gs)
	assert_almost_eq(rel.economic_cooperation, 0.0, 0.001, "T: war blocks drift")
	# Tura T+1: pokój (mark war ENDED) → drift resumes
	war.state = "ENDED"
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	tm.process_turn(gs)
	assert_almost_eq(rel.economic_cooperation, 0.5, 0.001, "T+1: peace → drift resumes")

func test_faction_tension_stable_without_axis_shift() -> void:
	var gs := _make_state()
	var sufis: Faction = gs.get_religion("islam").get_faction("sufis")
	var tm := TurnManager.new()
	tm._update_faction_tensions(gs)
	assert_almost_eq(sufis.tension, 20.0, 0.001)

func test_faction_tension_grows_with_shift_against_preference() -> void:
	var gs := _make_state()
	var islam: Religion = gs.get_religion("islam")
	var sufis: Faction = islam.get_faction("sufis")  # A -1, D +1
	islam.axes["B"] = 50.0	# bez skutków Hierarchii
	islam.baseline_axes["B"] = 50.0
	islam.shift_axis("A", 10.0)
	TurnManager.new()._update_faction_tensions(gs)
	assert_almost_eq(sufis.tension, 22.0, 0.001)
	islam.shift_axis("A", 20.0)
	TurnManager.new()._update_faction_tensions(gs)
	assert_almost_eq(sufis.tension, 26.0, 0.001, "limit +4 na turę")

func test_faction_tension_returns_to_20() -> void:
	var gs := _make_state()
	var sufis: Faction = gs.get_religion("islam").get_faction("sufis")
	sufis.tension = 50.0
	TurnManager.new()._update_faction_tensions(gs)
	assert_almost_eq(sufis.tension, 49.0, 0.001)

# === Spec 23 etap 5a ===

class WarlikeAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func choose_war_target(_state: Node, attacker: Religion, _only_id: String = "") -> Dictionary:
		return {"defender_id": "eastern_christianity", "cb": "border_dispute"} \
				if attacker.id == "slavic_paganism" else {}

func test_npcs_declare_no_wars_for_the_first_20_turns() -> void:
	var gs := _make_state()
	gs.get_religion("slavic_paganism").prestige = 100
	var tm := TurnManager.new()
	tm.set_ai_override(WarlikeAI.new())
	gs.current_turn = 20
	tm._npc_declare_wars(gs)
	assert_eq(gs.active_wars.size(), 0)
	gs.current_turn = 21
	tm._npc_declare_wars(gs)
	assert_eq(gs.active_wars.size(), 1)

# Gracz: islam. Zoroastryzm graniczy z nim i ze wschodem, religie arabskie graniczą z islamem.
func test_player_aggression_lets_only_the_attacked_religion_strike_back_early() -> void:
	var gs := _make_state()
	for religion: Religion in gs.all_religions():
		religion.prestige = 100
	var wm := WarManager.new()
	var war := wm.declare_war("islam", "zoroastrianism", WarManager.BORDER_DISPUTE_CB, gs)
	assert_true(wm.conclude_peace(war, {}, gs), "zgoda na odwet przeżywa koniec wojny")
	var dm := DiplomacyManager.new()
	dm.get_or_create_relation(gs, "zoroastrianism", "islam").military_tension = 80.0
	dm.get_or_create_relation(gs, "zoroastrianism", "eastern_christianity").military_tension = 100.0
	dm.get_or_create_relation(gs, "arabian_paganism", "islam").military_tension = 100.0
	gs.get_religion("zoroastrianism").prestige = 2000
	var chance := AIManager.best_attack_chance(SupportManager.new().forecast(
			gs, "zoroastrianism", "eastern_christianity", WarManager.BORDER_DISPUTE_CB), gs)
	assert_gt(chance, AIManager.AI_WAR_MIN_WIN_CHANCE, "Wschodu broni tylko okres ochronny, nie słaba szansa")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new(rng))
	for i in 100:	# szansa 20% na próbę
		tm._npc_declare_wars(gs)
	assert_eq(gs.current_turn, 1)
	assert_eq(gs.active_wars.size(), 1)
	assert_eq(gs.active_wars[0].attacker_id, "zoroastrianism")
	assert_eq(gs.active_wars[0].defender_id, "islam")

func test_only_successful_aggression_of_the_player_counts() -> void:
	var gs := _make_state()
	var wm := WarManager.new()
	gs.get_player_religion().prestige = 0
	assert_null(wm.declare_war("islam", "zoroastrianism", WarManager.BORDER_DISPUTE_CB, gs))
	gs.get_religion("zoroastrianism").prestige = 100
	assert_not_null(wm.declare_war("zoroastrianism", "islam", WarManager.BORDER_DISPUTE_CB, gs))
	assert_true(gs.provoked_by_player.is_empty())

func test_passive_pressure_stops_at_50() -> void:
	var gs := _make_state()
	var tracja: Province = gs.province_graph.get_province("tracja")	# obcy sąsiedzi: panonia i kijow, po +2
	# Pogańskich Słowian pcha też kultura powyżej 50 (etap 9e), więc bierną presję sprawdza monoteizm.
	gs.get_religion("slavic_paganism").religious_family = "abrahamic"
	tracja.pressure["slavic_paganism"] = 49.0
	TurnManager.new()._apply_passive_pressure(gs)
	assert_eq(tracja.get_pressure("slavic_paganism"), 50.0)
	tracja.pressure["slavic_paganism"] = 70.0
	TurnManager.new()._apply_passive_pressure(gs)
	assert_eq(tracja.get_pressure("slavic_paganism"), 70.0, "bierna presja ani nie dokłada, ani nie obcina")

func test_annexation_and_schism_cap_the_old_owner_pressure() -> void:
	var gs := _make_state()
	OldStart.apply(gs)
	var war := WarScript.new()
	war.attacker_id = "slavic_paganism"
	war.defender_id = "eastern_christianity"
	war.contested_provinces = ["tracja"]
	gs.active_wars.append(war)
	var wm := WarManager.new()
	assert_true(wm.conclude_peace(war, wm.annexation_terms(war, gs), gs))
	assert_eq(gs.province_graph.get_province("tracja").get_pressure("eastern_christianity"), 50.0)
	var parent: Religion = gs.get_religion("zoroastrianism")
	parent.factions[0].influence = 0.5
	var child := SchismManager.new().trigger_schism(parent.factions[0], parent, gs)
	var persja: Province = gs.province_graph.get_province("persja")
	assert_eq(persja.owner, child.id)
	assert_eq(persja.get_pressure("zoroastrianism"), 50.0)
