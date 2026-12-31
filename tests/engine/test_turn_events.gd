extends GutTest

# Spec 23 etap 5a: zdarzenia, z których UI składa podsumowanie tury.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const SLAVS := "slavic_paganism"

class QuietAI extends AIManager:
	func should_feast() -> bool:
		return false
	func should_pray_grace() -> bool:
		return false
	func should_use_own_action() -> bool:
		return false
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func choose_province_reaction(_religion: Religion, _pressure: float) -> String:
		return ""

func _state(player_id: String) -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	return gs

func _events(gs: Node) -> Array:
	return gs.turn_events.map(func(e: Dictionary) -> Array:
		return [e["kind"], e["from_id"], e["to_id"], e["province_id"]])

func test_wars_provinces_and_schisms_are_recorded() -> void:
	var gs := _state("islam")
	var wm := WarManager.new()
	var war := wm.declare_war(SLAVS, EAST, WarManager.BORDER_DISPUTE_CB, gs)
	war.contested_provinces = ["tracja"]
	wm.conclude_peace(war, wm.annexation_terms(war, gs), gs)
	var parent: Religion = gs.get_religion("zoroastrianism")
	parent.factions[0].influence = 0.5
	var child := SchismManager.new().trigger_schism(parent.factions[0], parent, gs)
	var karthago: Province = gs.province_graph.get_province("karthago")
	karthago.pressure[WEST] = 100.0
	karthago.conversion_turns[WEST] = PreacherManager.CONVERSION_TURNS - 1
	PreacherManager.new().process(gs, QuietAI.new())
	assert_eq(_events(gs), [
		["war_declared", SLAVS, EAST, ""],
		["annexed", EAST, SLAVS, "tracja"],
		["war_ended", SLAVS, EAST, ""],
		["war_prestige", SLAVS, EAST, ""],
		["war_prestige", EAST, SLAVS, ""],
		["schism", "zoroastrianism", child.id, ""],
		["converted", EAST, WEST, "karthago"]])

func test_events_addressed_to_the_player_are_recorded() -> void:
	var gs := _state(EAST)
	var war := War.new()
	war.attacker_id = SLAVS
	war.defender_id = EAST
	war.state = "BATTLING"
	gs.active_wars.append(war)
	assert_true(WarManager.new().propose_peace(war, SLAVS, {}, gs))
	var tm := TurnManager.new()
	tm.set_ai_override(QuietAI.new())
	for target_id: String in ["islam", EAST]:	# do samego siebie: brak różnicy, więc powrót bez idei
		gs.scholar_missions.append({"from_religion_id": EAST, "to_religion_id": target_id, "turns_remaining": 1})
	# Uczeni NPC wracający od gracza nie trafiają do podsumowania.
	gs.scholar_missions.append({"from_religion_id": "islam", "to_religion_id": EAST, "turns_remaining": 1})
	tm._process_scholar_missions(gs)
	var client: Religion = gs.get_religion("islam")
	client.suzerain_id = EAST
	client.dominant_faction().tension = 90.0
	tm._process_vassal_revolts(gs)
	var pm := PreacherManager.new()
	assert_true(pm.dispatch(gs, WEST, "karthago"))
	gs.province_graph.get_province("karthago").pressure[WEST] = 60.0
	assert_true(pm.react(gs, "karthago", "suppress"))
	# Bez misji w drodze nie ma kogo wypędzić, ale presja spada, więc też trzeba o tym powiedzieć.
	gs.province_graph.get_province("tracja").pressure[WEST] = 60.0
	assert_true(pm.react(gs, "tracja", "suppress"))
	assert_eq(_events(gs), [
		["peace_offer", SLAVS, EAST, ""],
		["scholar_returned", "islam", EAST, ""],
		["scholar_fruitless", EAST, EAST, ""],
		["vassal_revolt", "islam", EAST, ""],
		["preachers_sent", WEST, EAST, "karthago"],
		["preachers_suppressed", EAST, WEST, "karthago"],
		["influence_suppressed", EAST, WEST, "tracja"]])

func test_each_turn_starts_with_an_empty_list() -> void:
	var gs := _state("islam")
	gs.record_event("war_declared", "islam", EAST)
	var tm := TurnManager.new()
	tm.set_ai_override(QuietAI.new())
	tm.process_turn(gs)
	assert_eq(_events(gs), [], "wojna wypowiedziana przez gracza przed rozliczeniem nie trafia do podsumowania")

# Spec 23 etap 6b: każda zmiana więzi zostawia zdarzenie, kto by jej nie dokonał; odmowa niczego nie zapisuje.
func test_diplomacy_is_recorded() -> void:
	var gs := _state("islam")
	var dm := DiplomacyManager.new()
	for id: String in [EAST, WEST, SLAVS]:
		var religion: Religion = gs.get_religion(id)
		religion.prestige = 1000
		religion.axes = {"A": 50.0, "B": 50.0, "C": 50.0, "D": 50.0}
		religion.factions.clear()
	gs.get_religion(WEST).axes["A"] = 70.0
	dm.get_or_create_relation(gs, EAST, WEST).theological_trust = 80.0
	dm.get_or_create_relation(gs, WEST, SLAVS).military_tension = 80.0	# zagrożenie, więc Zachód szuka patrona
	assert_false(dm.declare_alliance(gs, EAST, SLAVS))
	assert_true(dm.declare_alliance(gs, EAST, WEST))
	assert_true(dm.ecumenical_council(gs, WEST, EAST, "A"))
	assert_true(dm.send_missionaries(gs, EAST, WEST))
	assert_true(dm.break_alliance(gs, WEST, EAST))
	assert_true(dm.recognize_suzerainty(gs, WEST, EAST))
	assert_true(dm.renounce_suzerainty(gs, WEST))
	assert_false(dm.renounce_suzerainty(gs, WEST))
	gs.get_religion(SLAVS).suzerain_id = EAST
	assert_true(dm.release_vassal(gs, EAST, SLAVS))
	assert_eq(_events(gs), [
		["alliance_made", EAST, WEST, ""],
		["council_held", WEST, EAST, ""],
		["missionaries_sent", EAST, WEST, ""],
		["alliance_broken", WEST, EAST, ""],
		["vassalage_accepted", WEST, EAST, ""],
		["vassalage_renounced", WEST, EAST, ""],
		["vassal_released", EAST, SLAVS, ""]])

# Dyplomacja z tury gracza trafia do najbliższego podsumowania, a potem znika.
func test_the_players_own_diplomacy_waits_for_the_next_summary() -> void:
	var gs := _state("islam")
	var tm := TurnManager.new()
	tm.set_ai_override(QuietAI.new())
	for kind: String in ["alliance_made", "council_held", "alliance_broken", "vassalage_accepted",
			"vassalage_renounced", "vassal_released", "support_given", "support_refused",
			"coalition_formed", "coalition_joined", "coalition_left", "coalition_dissolved"]:
		gs.turn_events.clear()
		gs.record_event(kind, "islam", EAST)
		gs.record_event("missionaries_sent", "islam", EAST)
		tm._clear_turn_events(gs)
		assert_eq(_events(gs), [[kind, "islam", EAST, ""]], "bez własnych misjonarzy: " + kind)
		gs.advance_turn()
		tm._clear_turn_events(gs)
		assert_eq(_events(gs), [], kind)
