extends GutTest

# Spec 23 etap 6b: NPC sami prowadzą dyplomację.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const ISLAM := "islam"
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const COPTS := "coptic_christianity"
const ARABS := "arabian_paganism"
const ZORO := "zoroastrianism"
const SLAVS := "slavic_paganism"

var ai := AIManager.new()
var dm := DiplomacyManager.new()

# Osie wszędzie 50, bez frakcji, 1000 prestiżu i bez relacji: te ustawia test. Gracz to islam.
func _state(player_id: String = ISLAM) -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in gs.all_religions():
		religion.prestige = 1000
		religion.axes = {"A": 50.0, "B": 50.0, "C": 50.0, "D": 50.0}
		religion.factions.clear()
	return gs

func _rel(gs: Node, a: String, b: String, trust: float, tension: float = 0.0) -> RelationState:
	var rel := dm.get_or_create_relation(gs, a, b)
	rel.theological_trust = trust
	rel.military_tension = tension
	return rel

func _add_war(gs: Node, attacker_id: String, defender_id: String) -> War:
	var war := War.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	gs.active_wars.append(war)
	return war

func _faction(religion: Religion, axis: String, direction: int, influence: float = 1.0) -> void:
	var faction := Faction.new()
	faction.influence = influence
	faction.axis_preferences = [{"axis": axis, "direction": direction}]
	religion.factions.append(faction)

func _partners(gs: Node, id: String) -> Array[String]:
	return ai.diplomatic_partners(gs, gs.get_religion(id))

func _action(gs: Node, id: String) -> Dictionary:
	return ai.choose_diplomatic_action(gs, gs.get_religion(id))

# === Partner ===

func test_partners_go_from_a_common_enemy_through_the_highest_trust() -> void:
	var gs := _state()
	_rel(gs, EAST, WEST, 10.0)
	_rel(gs, EAST, COPTS, 60.0)
	_rel(gs, EAST, SLAVS, 30.0)
	_rel(gs, EAST, ARABS, 0.0, 50.0)
	assert_eq(_partners(gs, EAST), [COPTS, SLAVS, WEST] as Array[String])
	_rel(gs, WEST, ARABS, 0.0, 50.0)
	assert_eq(_partners(gs, EAST), [WEST, COPTS, SLAVS] as Array[String], "wspólny wróg przed zaufaniem")

func test_allies_enemies_and_the_defeated_are_not_partners() -> void:
	var gs := _state()
	_rel(gs, EAST, WEST, 60.0).alliance_active = true
	_rel(gs, EAST, SLAVS, 60.0, 50.0)
	_rel(gs, EAST, ARABS, 60.0, 49.9)
	_rel(gs, EAST, COPTS, 60.0)
	_rel(gs, EAST, ZORO, 60.0)
	_add_war(gs, COPTS, EAST)
	gs.get_religion(ZORO).defeated_at_turn = 1
	assert_eq(_partners(gs, EAST), [ARABS] as Array[String])

func test_looking_for_a_partner_creates_no_relations() -> void:
	var gs := _state()
	_rel(gs, EAST, WEST, 0.0)
	assert_eq(_action(gs, EAST), {})
	assert_eq(_action(gs, SLAVS), {})
	assert_eq(gs.relations.size(), 1)

# === Krok ===

func test_the_first_available_step_is_alliance_then_council_then_missionaries() -> void:
	var gs := _state()
	var rel := _rel(gs, EAST, WEST, 50.0)
	gs.get_religion(WEST).axes["B"] = 70.0
	assert_eq(_action(gs, EAST), {"kind": "alliance", "to_id": WEST, "axis": ""})
	rel.theological_trust = 45.0
	assert_eq(_action(gs, EAST), {"kind": "council", "to_id": WEST, "axis": "B"})
	rel.council_turn = gs.current_turn
	assert_eq(_action(gs, EAST), {"kind": "missionaries", "to_id": WEST, "axis": ""})
	rel.theological_trust = AIManager.AI_ENVOY_MIN_TRUST + 0.1
	assert_eq(_action(gs, EAST)["kind"], "missionaries")
	rel.theological_trust = AIManager.AI_ENVOY_MIN_TRUST
	assert_eq(_action(gs, EAST), {}, "przy małym zaufaniu NPC nie ryzykuje odmowy")

func test_the_next_partner_gets_a_chance_when_the_first_has_no_step() -> void:
	var gs := _state()
	_rel(gs, EAST, WEST, 5.0)
	_rel(gs, EAST, ARABS, 0.0, 60.0)
	_rel(gs, WEST, ARABS, 0.0, 60.0)
	_rel(gs, EAST, COPTS, 35.0)
	assert_eq(_partners(gs, EAST), [WEST, COPTS] as Array[String])
	assert_eq(_action(gs, EAST), {"kind": "missionaries", "to_id": COPTS, "axis": ""})

func test_an_npc_below_50_prestige_starts_nothing() -> void:
	var gs := _state()
	_rel(gs, EAST, WEST, 80.0)
	gs.get_religion(EAST).prestige = 49
	assert_eq(_action(gs, EAST), {})
	gs.get_religion(EAST).prestige = 50
	assert_eq(_action(gs, EAST)["kind"], "alliance")

# Limit propozycji zamyka drogę do gracza, ale misjonarze nie wymagają jego zgody.
func test_with_a_closed_queue_the_player_gets_only_missionaries() -> void:
	var gs := _state(WEST)
	_rel(gs, EAST, WEST, 80.0)
	assert_eq(_action(gs, EAST)["kind"], "alliance")
	gs.next_proposal_turn = gs.current_turn + 1
	assert_eq(_action(gs, EAST), {"kind": "missionaries", "to_id": WEST, "axis": ""})

# === Oś soboru ===

func test_the_council_axis_suits_the_factions_of_the_convener() -> void:
	var gs := _state()
	var east: Religion = gs.get_religion(EAST)
	gs.get_religion(WEST).axes = {"A": 80.0, "B": 60.0, "C": 50.0, "D": 20.0}
	_rel(gs, EAST, WEST, 45.0)
	assert_eq(ai.choose_council_axis(gs, EAST, WEST), "A", "bez frakcji: największe przesunięcie, przy remisie pierwsza oś")
	_faction(east, "A", -1)
	assert_eq(ai.choose_council_axis(gs, EAST, WEST), "D", "oś wbrew frakcjom odpada")
	_faction(east, "B", 1, 0.5)
	assert_eq(ai.choose_council_axis(gs, EAST, WEST), "B", "poparcie przed wielkością przesunięcia")
	_faction(gs.get_religion(WEST), "B", 1)
	assert_eq(ai.choose_council_axis(gs, EAST, WEST), "D", "partner NPC też ma swoje frakcje")
	_faction(east, "D", 1)
	assert_eq(ai.choose_council_axis(gs, EAST, WEST), "", "C się nie różni")
	assert_eq(_action(gs, EAST)["kind"], "missionaries")

# === Patronat ===

# Koptowie (3 prowincje) boją się Religii Arabskich; Bizancjum ma 8 prowincji, Słowianie 7, islam 1.
func _threatened_copts(player_id: String = ISLAM) -> Node:
	var gs := _state(player_id)
	_rel(gs, COPTS, ARABS, 0.0, 70.0)
	_rel(gs, COPTS, EAST, 45.0)
	_rel(gs, COPTS, SLAVS, 45.0)
	return gs

func test_a_threatened_npc_asks_the_strongest_eligible_patron_first() -> void:
	for player_id: String in [ISLAM, EAST]:
		var gs := _threatened_copts(player_id)
		gs.get_religion(COPTS).prestige = 0
		assert_eq(_action(gs, COPTS), {"kind": "patronage", "to_id": EAST, "axis": ""}, "gracz %s; prośba jest darmowa" % player_id)
		_rel(gs, COPTS, EAST, 40.0)
		assert_eq(_action(gs, COPTS), {"kind": "patronage", "to_id": SLAVS, "axis": ""}, "za małe zaufanie do Bizancjum")
	# Remis po 7 prowincji (nadal ponad dwa razy więcej niż Koptowie): wygrywa prestiż, choć Słowianie stoją dalej.
	var tied := _threatened_copts()
	tied.province_graph.provinces_with_owner(EAST)[0].change_owner(ISLAM)
	assert_eq(tied.province_graph.provinces_with_owner(EAST).size(), tied.province_graph.provinces_with_owner(SLAVS).size())
	var ids: Array = tied.all_religions().map(func(r: Religion) -> String: return r.id)
	assert_gt(ids.find(SLAVS), ids.find(EAST))
	tied.get_religion(SLAVS).prestige = 1001
	assert_eq(ai.choose_patron(tied, tied.get_religion(COPTS)), SLAVS, "przy remisie prowincji decyduje prestiż")

func test_without_a_threat_or_with_a_patron_nobody_is_asked() -> void:
	var gs := _threatened_copts()
	_rel(gs, COPTS, ARABS, 0.0, 69.9)
	assert_eq(_action(gs, COPTS)["kind"], "missionaries")
	_rel(gs, COPTS, ARABS, 0.0, 70.0)
	gs.get_religion(COPTS).suzerain_id = SLAVS
	assert_eq(_action(gs, COPTS)["kind"], "missionaries")

func test_the_next_patron_is_asked_when_the_player_has_a_closed_queue() -> void:
	var gs := _threatened_copts(EAST)
	gs.next_proposal_turn = gs.current_turn + 1
	assert_eq(_action(gs, COPTS)["to_id"], SLAVS)

# === Wyjście z więzi ===

func test_a_vassal_leaves_when_the_threat_is_over_or_defeat_is_five_turns_away() -> void:
	var gs := _threatened_copts()
	var copts: Religion = gs.get_religion(COPTS)
	assert_false(ai.should_renounce_suzerainty(gs, copts), "bez patrona")
	copts.suzerain_id = EAST
	assert_false(ai.should_renounce_suzerainty(gs, copts))
	for row: Array in [[14, false], [15, true]]:
		gs.defeat_progress[COPTS] = {"vassalage_turns": row[0]}
		assert_eq(ai.should_renounce_suzerainty(gs, copts), row[1], "%d tur wasalstwa" % row[0])
	gs.defeat_progress.clear()
	_rel(gs, COPTS, ARABS, 0.0, 69.9)
	assert_true(ai.should_renounce_suzerainty(gs, copts))
	_rel(gs, COPTS, EAST, 45.0, 90.0)
	assert_true(ai.should_renounce_suzerainty(gs, copts), "patron nie chroni przed samym sobą")

func test_hostile_allies_are_listed_from_tension_50() -> void:
	var gs := _state()
	_rel(gs, EAST, WEST, 0.0, 50.0).alliance_active = true
	_rel(gs, EAST, SLAVS, 0.0, 49.9).alliance_active = true
	_rel(gs, EAST, COPTS, 0.0, 90.0)
	assert_eq(ai.hostile_allies(gs, gs.get_religion(EAST)), [WEST] as Array[String])
	assert_eq(ai.hostile_allies(gs, gs.get_religion(WEST)), [EAST] as Array[String])

func test_both_chances_are_20_percent() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var reference := RandomNumberGenerator.new()
	reference.seed = 1
	var seeded := AIManager.new(rng)
	var hits := 0
	for i in 100:
		var expected := reference.randf() < 0.2
		assert_eq(seeded.should_start_diplomacy(), expected)
		hits += int(expected)
		assert_eq(seeded.should_break_alliance(), reference.randf() < 0.2)
	assert_between(hits, 1, 99, "próba obejmuje oba wyniki")

# === Tura ===

# Zawsze próbuje i zawsze zrywa; uczeni nie zabierają prestiżu, a wojen i interdyktów w pierwszych turach nie ma.
class EagerDiplomatAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func should_start_diplomacy() -> bool:
		return true
	func should_break_alliance() -> bool:
		return true
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false

class IdleDiplomatAI extends EagerDiplomatAI:
	func should_start_diplomacy() -> bool:
		return false

func _turns(diplomat: AIManager = EagerDiplomatAI.new()) -> TurnManager:
	var tm := TurnManager.new()
	tm.set_ai_override(diplomat)
	return tm

# Tylko podana religia ma prestiż na inicjatywę.
func _only(gs: Node, id: String) -> void:
	for religion: Religion in gs.all_religions():
		religion.prestige = 1000 if religion.id == id else 0

func _kinds(gs: Node) -> Array:
	return gs.turn_events.map(func(e: Dictionary) -> Array: return [e["kind"], e["from_id"], e["to_id"]])

func test_npcs_make_deals_from_the_first_turn() -> void:
	var gs := _state()
	assert_eq(gs.current_turn, 1)
	_rel(gs, EAST, WEST, 60.0)
	_only(gs, EAST)
	_turns().process_turn(gs)
	assert_true(dm.find_relation(gs, EAST, WEST).alliance_active)
	assert_has(_kinds(gs), ["alliance_made", EAST, WEST])

func test_an_npc_does_one_thing_per_turn() -> void:
	var gs := _state()
	_rel(gs, EAST, WEST, 60.0)
	_rel(gs, EAST, COPTS, 60.0)
	_only(gs, EAST)
	_turns()._npc_diplomacy(gs)
	assert_eq(_kinds(gs), [["alliance_made", EAST, COPTS]])

func test_without_a_lucky_roll_nothing_starts() -> void:
	var gs := _state()
	_rel(gs, EAST, WEST, 60.0)
	_turns(IdleDiplomatAI.new())._npc_diplomacy(gs)
	assert_eq(_kinds(gs), [])

func test_the_player_and_the_defeated_start_nothing() -> void:
	var gs := _state(EAST)
	_rel(gs, EAST, WEST, 60.0)
	gs.get_religion(WEST).defeated_at_turn = 1
	_rel(gs, EAST, SLAVS, 0.0, 60.0).alliance_active = true
	_only(gs, EAST)
	gs.get_religion(SLAVS).defeated_at_turn = 1
	_turns()._npc_diplomacy(gs)
	assert_eq(_kinds(gs), [])
	assert_true(dm.find_relation(gs, EAST, SLAVS).alliance_active, "sojusze gracza zrywa tylko gracz")

func test_missionaries_reach_the_player_without_a_question() -> void:
	var gs := _state()
	_rel(gs, EAST, ISLAM, 35.0)
	_only(gs, EAST)
	_turns()._npc_diplomacy(gs)
	assert_eq(_kinds(gs).size(), 1)
	assert_string_starts_with(_kinds(gs)[0][0], "missionaries_")	# wynik zależy od losu
	assert_eq(_kinds(gs)[0].slice(1), [EAST, ISLAM])
	assert_eq(gs.pending_proposals.size(), 0)

func test_an_alliance_with_the_player_waits_for_the_answer() -> void:
	var gs := _state()
	_rel(gs, EAST, ISLAM, 60.0)
	_only(gs, EAST)
	_turns().process_turn(gs)
	assert_eq(gs.pending_proposals.size(), 1, "propozycja z tej tury czeka na gracza")
	assert_eq(gs.pending_proposals[0]["kind"], "alliance")
	assert_false(dm.find_relation(gs, EAST, ISLAM).alliance_active)

func test_a_threatened_npc_becomes_a_vassal() -> void:
	var gs := _threatened_copts()
	_only(gs, COPTS)
	gs.get_religion(COPTS).prestige = 0
	_turns()._npc_diplomacy(gs)
	assert_eq(gs.get_religion(COPTS).suzerain_id, EAST)
	assert_eq(_kinds(gs), [["vassalage_accepted", COPTS, EAST]])

func test_a_vassal_leaves_without_a_roll_and_waits_ten_turns() -> void:
	var gs := _threatened_copts()
	var copts: Religion = gs.get_religion(COPTS)
	copts.suzerain_id = EAST
	gs.defeat_progress[COPTS] = {"vassalage_turns": 15}
	_turns(IdleDiplomatAI.new())._npc_diplomacy(gs)
	assert_eq(_kinds(gs), [["vassalage_renounced", COPTS, EAST]])
	assert_eq(ai.choose_patron(gs, copts), SLAVS, "przerwa dotyczy tylko dawnego patrona")
	# Z zapalonym AI wyjście z więzi idzie przed nową akcją, więc w tej samej turze jest już nowy patron.
	var eager := _threatened_copts()
	eager.get_religion(COPTS).suzerain_id = EAST
	eager.defeat_progress[COPTS] = {"vassalage_turns": 15}
	_only(eager, COPTS)
	_turns()._npc_diplomacy(eager)
	assert_eq(_kinds(eager), [["vassalage_renounced", COPTS, EAST], ["vassalage_accepted", COPTS, SLAVS]])

func test_a_leaving_vassal_does_not_court_the_old_patron_in_the_same_turn() -> void:
	var gs := _state(EAST)
	_rel(gs, COPTS, EAST, 45.0)
	gs.get_religion(COPTS).suzerain_id = EAST
	_only(gs, COPTS)
	_turns()._npc_diplomacy(gs)
	assert_eq(_kinds(gs), [["vassalage_renounced", COPTS, EAST]])

func test_a_hostile_alliance_is_broken_also_with_the_player() -> void:
	# Zrywa pierwsza strona, która nie jest graczem; druga nie ma już czego zrywać.
	for row: Array in [[ISLAM, WEST, EAST], [WEST, EAST, WEST]]:
		var gs := _state(row[0])
		_rel(gs, EAST, WEST, 0.0, 50.0).alliance_active = true
		_turns(IdleDiplomatAI.new())._npc_diplomacy(gs)
		assert_false(dm.find_relation(gs, EAST, WEST).alliance_active)
		assert_eq(_kinds(gs), [["alliance_broken", row[1], row[2]]])

# Bramka nie pyta o napięcie z graczem w roli patrona, bo o swoją stronę dba on sam; pilnuje tego wybór NPC.
func test_an_npc_does_not_ask_a_hostile_ally_for_patronage() -> void:
	var gs := _threatened_copts(EAST)
	_rel(gs, COPTS, EAST, 60.0, 50.0).alliance_active = true
	_only(gs, COPTS)
	_turns()._npc_diplomacy(gs)
	assert_eq(gs.pending_proposals, [])
	assert_eq(_kinds(gs), [["alliance_broken", COPTS, EAST], ["vassalage_accepted", COPTS, SLAVS]])

func test_a_former_ally_proposes_nothing_until_the_next_turn() -> void:
	var gs := _state(EAST)
	_rel(gs, COPTS, EAST, 60.0).alliance_active = true
	_only(gs, COPTS)
	assert_true(dm.break_alliance(gs, EAST, COPTS))
	_turns()._npc_diplomacy(gs)
	assert_eq(_kinds(gs), [["alliance_broken", EAST, COPTS]], "także bez misjonarzy")
	assert_eq(gs.pending_proposals, [])
	gs.advance_turn()
	_turns()._npc_diplomacy(gs)
	assert_eq(gs.pending_proposals.map(func(p: Dictionary) -> String: return p["kind"]), ["alliance"])
	# Zagrożony były sojusznik też czeka; o patronat prosi kogoś innego.
	var threatened := _threatened_copts(EAST)
	_rel(threatened, COPTS, EAST, 60.0).alliance_active = true
	assert_true(dm.break_alliance(threatened, EAST, COPTS))
	assert_eq(_action(threatened, COPTS), {"kind": "patronage", "to_id": SLAVS, "axis": ""})
	threatened.advance_turn()
	assert_eq(_action(threatened, COPTS), {"kind": "patronage", "to_id": EAST, "axis": ""})

func test_a_schism_religion_without_relations_does_nothing() -> void:
	var gs := _state()
	_faction(gs.get_religion(EAST), "A", 1, 0.5)
	var child: Religion = SchismManager.new().trigger_schism(gs.get_religion(EAST).factions[0], gs.get_religion(EAST), gs)
	_only(gs, child.id)
	gs.turn_events.clear()
	_turns()._npc_diplomacy(gs)
	assert_eq(_kinds(gs), [])
	assert_eq(gs.relations.size(), 0, "samo rozejrzenie się nie zakłada relacji")
