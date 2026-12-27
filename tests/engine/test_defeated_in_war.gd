extends GutTest

# Spec 23 etap 7b: religia, która już przegrała, zawiera tylko biały pokój i nie dostaje ziemi.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const SLAVS := "slavic_paganism"
const EAST := "eastern_christianity"

var wm := WarManager.new()

class QuietAI extends AIManager:
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func should_attack_in_war(_striker: Religion, _war: War) -> bool:
		return false
	func choose_war_target(_state: Node, _attacker: Religion, _only_id: String = "") -> Dictionary:
		return {}

func _state(player_id: String = "islam") -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in gs.all_religions():
		religion.prestige = 100
	return gs

# Pokonani Słowianie okupują Trację Bizancjum, raz jako napastnik, raz jako obrońca.
func _war(gs: Node, slavs_attack: bool) -> War:
	var war := War.new()
	war.attacker_id = SLAVS if slavs_attack else EAST
	war.defender_id = EAST if slavs_attack else SLAVS
	war.state = "BATTLING"
	war.battles_won = 1
	war.taken_by(SLAVS).append("tracja")
	gs.active_wars.append(war)
	gs.get_religion(SLAVS).defeated_at_turn = 1
	return war

func _owner(gs: Node, province_id: String) -> String:
	return gs.province_graph.get_province(province_id).owner

func _peace(gs: Node, who: AIManager = QuietAI.new()) -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(who)
	tm._npc_offer_peace(gs)

func test_the_defeated_occupier_can_only_make_white_peace() -> void:
	for slavs_attack: bool in [true, false]:
		var gs := _state()
		var war := _war(gs, slavs_attack)
		var demand := {"annexation": {"provinces": ["tracja"], "policy": "nawracaj"}}
		assert_eq(wm.occupier_id(war, gs), SLAVS, "okupacja trwa")
		assert_eq(wm.annexation_terms(war, gs)["annexation"]["provinces"], [] as Array[String])
		gs.get_religion(EAST).war_weariness = WarManager.ACCEPT_ANNEXATION_WEARINESS + 5.0
		assert_eq(wm.peace_block_reason(war, SLAVS, demand, gs), "no_occupation")
		assert_eq(wm.peace_block_reason(war, SLAVS, {}, gs), "")
		assert_eq(wm.peace_prestige_change(war, demand, SLAVS, gs), 0 if slavs_attack else WarManager.DEFENSE_PRESTIGE,
			"bez nagrody zdobywcy")
		# Nawet warunki podane wprost niczego nie zabierają.
		assert_true(wm.conclude_peace(war, demand, gs))
		assert_eq(_owner(gs, "tracja"), EAST)
		assert_eq(war.outcome, "DRAW")

func test_the_defeated_get_no_land_when_the_opponent_falls_from_exhaustion() -> void:
	for slavs_attack: bool in [true, false]:
		var gs := _state()
		wm.force_loss(_war(gs, slavs_attack), EAST, gs)
		assert_eq(_owner(gs, "tracja"), EAST)
		assert_eq(gs.pending_defeat_events[0].lost_provinces, [] as Array[String])
		assert_eq(gs.get_religion(EAST).prestige, 100, "nic nie straciło")

func test_a_defeated_npc_demands_nothing_and_asks_for_white_peace_when_tired() -> void:
	for slavs_attack: bool in [true, false]:
		var gs := _state()
		var war := _war(gs, slavs_attack)
		gs.get_religion(EAST).war_weariness = WarManager.ACCEPT_ANNEXATION_WEARINESS + 5.0
		_peace(gs)
		assert_eq(war.state, "BATTLING", "żywy okupant wziąłby już Trację")
		gs.get_religion(SLAVS).war_weariness = AIManager.AI_PEACE_ATTACKER_WEARINESS_GIVE_UP + 5.0
		_peace(gs)
		assert_eq(war.state, "ENDED")
		assert_eq(_owner(gs, "tracja"), EAST)

# Klęskę ustala koniec tury, w której NPC zdążył już wysłać żądanie.
func test_a_demand_is_void_once_the_occupier_is_defeated() -> void:
	var gs := _state(EAST)
	var war := _war(gs, true)
	gs.get_religion(SLAVS).defeated_at_turn = -1
	assert_true(wm.propose_peace(war, SLAVS, wm.annexation_terms(war, gs), gs))
	var offer: PeaceOffer = gs.pending_peace_offers[0]
	assert_true(wm.is_offer_valid(offer, gs))
	gs.get_religion(SLAVS).defeated_at_turn = 1
	assert_false(wm.is_offer_valid(offer, gs))
	assert_false(wm.answer_peace_offer(offer, true, gs))
	assert_eq(_owner(gs, "tracja"), EAST)

func test_the_defeated_players_religion_follows_the_same_rule() -> void:
	var gs := _state(SLAVS)
	var war := _war(gs, true)
	gs.get_religion(EAST).war_weariness = WarManager.ACCEPT_ANNEXATION_WEARINESS + 5.0
	_peace(gs)
	assert_eq(_owner(gs, "tracja"), EAST)
	assert_eq(war.state, "BATTLING")
	wm.force_loss(war, EAST, gs)
	assert_eq(_owner(gs, "tracja"), EAST)
