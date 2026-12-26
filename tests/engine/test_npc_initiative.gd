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
	rel.theological_trust = 30.0
	assert_eq(_action(gs, EAST), {})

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
