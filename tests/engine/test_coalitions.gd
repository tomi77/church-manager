extends GutTest

# Spec 23 etap 7b: powód, zwołanie, wyjście i rozpad koalicji.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const SLAVS := "slavic_paganism"
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const COPTS := "coptic_christianity"
const ZORO := "zoroastrianism"
const ARABS := "arabian_paganism"
const ISLAM := "islam"

var wm := WarManager.new()
var dm := DiplomacyManager.new()
var cm := CoalitionManager.new()

# Cel to islam, potępiony interdyktem; napięcie 60 mają z nim Bizancjum i Koptowie. Gracz to Zachód.
func _state(player_id: String = WEST) -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	gs.current_turn = 30
	for religion: Religion in gs.all_religions():
		religion.prestige = 100
	gs.get_religion(ISLAM).condemned_until = 100
	_tense(gs, EAST, 60.0)
	_tense(gs, COPTS, 60.0)
	return gs

func _tense(gs: Node, id: String, tension: float) -> RelationState:
	var rel := dm.get_or_create_relation(gs, id, ISLAM)
	rel.military_tension = tension
	return rel

func _war(gs: Node, attacker_id: String, defender_id: String) -> War:
	var war := War.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	war.casus_belli = "border_dispute"
	war.state = "BATTLING"
	gs.active_wars.append(war)
	return war

func _events(gs: Node) -> Array:
	return gs.turn_events.map(func(e: Dictionary) -> Array: return [e["kind"], e["from_id"], e["to_id"]])

# === Powód ===

func test_only_an_offensive_war_is_a_reason() -> void:
	var gs := _state()
	gs.get_religion(ISLAM).condemned_until = 0
	assert_eq(cm.reason(gs, ISLAM), "")
	var war := _war(gs, EAST, ISLAM)
	assert_eq(cm.reason(gs, ISLAM), "", "napadnięty nie daje powodu")
	war.attacker_id = ISLAM
	war.defender_id = EAST
	assert_eq(cm.reason(gs, ISLAM), "offensive_war")

func test_annexation_counts_only_in_a_war_the_target_declared() -> void:
	for islam_attacks: bool in [true, false]:
		var gs := _state()
		var islam: Religion = gs.get_religion(ISLAM)
		islam.condemned_until = 0
		var war := _war(gs, ISLAM if islam_attacks else ZORO, ZORO if islam_attacks else ISLAM)
		var target: Province = gs.province_graph.provinces_with_owner(ZORO)[0]
		war.taken_by(ISLAM).append(target.id)
		wm.force_loss(war, ZORO, gs)
		assert_eq(target.owner, ISLAM)
		assert_eq(cm.reason(gs, ISLAM), "annexation" if islam_attacks else "")
		if islam_attacks:
			gs.current_turn += CoalitionManager.ANNEXATION_MEMORY_TURNS - 1	# ostatnia z 20 tur, razem z turą aneksji
			assert_eq(cm.reason(gs, ISLAM), "annexation")
			gs.current_turn += 1
			assert_eq(cm.reason(gs, ISLAM), "")

func test_condemnation_is_a_reason_until_its_last_turn() -> void:
	var gs := _state()
	gs.get_religion(ISLAM).condemned_until = 40
	gs.current_turn = 39
	assert_eq(cm.reason(gs, ISLAM), "condemned")
	gs.current_turn = 40
	assert_eq(cm.reason(gs, ISLAM), "")

func test_winning_without_annexation_is_no_reason() -> void:
	var gs := _state()
	gs.get_religion(ISLAM).condemned_until = 0
	wm.force_loss(_war(gs, ISLAM, ZORO), ZORO, gs)
	assert_eq(cm.reason(gs, ISLAM), "")

# === Zwołanie ===

func test_convening_costs_prestige_and_gathers_the_willing() -> void:
	var gs := _state()
	_tense(gs, ZORO, CoalitionManager.MIN_TENSION)
	_tense(gs, ARABS, CoalitionManager.MIN_TENSION - 0.5)
	assert_eq(cm.block_reason(gs, EAST, ISLAM), "")
	assert_true(cm.convene(gs, EAST, ISLAM))
	var coalition := cm.find_against(gs, ISLAM)
	var members := coalition.members.duplicate()
	members.sort()
	assert_eq(members, [COPTS, EAST, ZORO] as Array[String])
	assert_eq(coalition.convener_id, EAST)
	assert_eq(gs.get_religion(EAST).prestige, 100 - CoalitionManager.PRESTIGE_COST)
	assert_eq(gs.get_religion(COPTS).prestige, 100, "płaci tylko zwołujący")
	assert_eq(_events(gs), [["coalition_formed", EAST, ISLAM]])

func test_block_reasons() -> void:
	for code: String in ["invalid", "game_over", "target_defeated", "bond", "partner", "exists", "tension", "no_reason",
			"tired", "prestige", "nobody"]:
		var gs := _state()
		var target_id := ISLAM
		match code:
			"invalid": target_id = EAST
			"game_over": gs.get_religion(EAST).defeated_at_turn = 1
			"target_defeated": gs.get_religion(ISLAM).defeated_at_turn = 1
			"bond": dm.get_or_create_relation(gs, EAST, ISLAM).alliance_active = true
			"partner": _coalition(gs, ZORO, [EAST, ISLAM])
			"exists": _coalition(gs, ISLAM, [COPTS, ZORO])
			"tension": _tense(gs, EAST, CoalitionManager.MIN_TENSION - 1.0)
			"no_reason": gs.get_religion(ISLAM).condemned_until = 0
			"tired": gs.get_religion(EAST).war_weariness = SupportManager.WEARINESS_LIMIT
			"prestige": gs.get_religion(EAST).prestige = CoalitionManager.PRESTIGE_COST - 1
			"nobody": _tense(gs, COPTS, 0.0)
		var coalitions: int = gs.active_coalitions.size()
		var prestige: int = gs.get_religion(EAST).prestige
		assert_eq(cm.block_reason(gs, EAST, target_id), code)
		assert_false(cm.convene(gs, EAST, target_id), code)
		assert_eq(gs.active_coalitions.size(), coalitions, code)
		assert_eq(gs.get_religion(EAST).prestige, prestige, "bez koalicji nikt nie płaci: " + code)

func test_a_tired_religion_convenes_only_against_its_own_enemy() -> void:
	for attacker_id: String in [EAST, ISLAM]:
		var gs := _state()
		gs.get_religion(EAST).war_weariness = SupportManager.WEARINESS_LIMIT
		assert_false(cm.convene(gs, EAST, ISLAM))
		_war(gs, attacker_id, ISLAM if attacker_id == EAST else EAST)
		assert_eq(cm.block_reason(gs, EAST, ISLAM), "")
		assert_true(cm.convene(gs, EAST, ISLAM))

func _coalition(gs: Node, target_id: String, members: Array[String]) -> Coalition:
	var coalition := Coalition.new()
	coalition.target_id = target_id
	coalition.convener_id = members[0]
	coalition.members = members
	gs.active_coalitions.append(coalition)
	return coalition

func test_who_is_not_invited() -> void:
	for why: String in ["ally", "patron", "vassal", "tired", "defeated", "war_with_member", "against_member", "partner"]:
		var gs := _state()
		_tense(gs, ZORO, 60.0)
		var copts: Religion = gs.get_religion(COPTS)
		match why:
			"ally": dm.get_or_create_relation(gs, COPTS, ISLAM).alliance_active = true
			"patron": gs.get_religion(ISLAM).suzerain_id = COPTS
			"vassal": copts.suzerain_id = ISLAM
			"tired": copts.war_weariness = SupportManager.WEARINESS_LIMIT
			"defeated": copts.defeated_at_turn = 1
			"war_with_member": _war(gs, COPTS, EAST)
			"against_member": _coalition(gs, EAST, [COPTS, SLAVS])
			"partner": _coalition(gs, SLAVS, [COPTS, ISLAM])
		assert_eq(cm.willing(gs, EAST, ISLAM), [ZORO] as Array[String], why)

func test_checking_does_not_create_relations() -> void:
	var gs := _state()
	_tense(gs, ZORO, 60.0)
	var before: int = gs.relations.size()
	cm.block_reason(gs, ARABS, SLAVS)
	cm.willing(gs, EAST, ISLAM)
	assert_eq(gs.relations.size(), before)

func test_partners_cannot_declare_war_on_each_other() -> void:
	var gs := _state()
	assert_true(cm.convene(gs, EAST, ISLAM))
	assert_eq(wm.declare_block_reason(EAST, COPTS, "border_dispute", gs), "coalition")
	assert_ne(wm.declare_block_reason(EAST, ISLAM, "border_dispute", gs), "coalition")

# === Wyjście i rozpad ===

func test_leaving_costs_prestige_and_two_members_are_the_minimum() -> void:
	var gs := _state()
	_tense(gs, ZORO, 60.0)
	assert_true(cm.convene(gs, EAST, ISLAM))
	assert_true(cm.leave(gs, EAST, ISLAM))
	assert_eq(gs.get_religion(EAST).prestige, 100 - CoalitionManager.PRESTIGE_COST - CoalitionManager.LEAVE_PRESTIGE_LOSS)
	assert_not_null(cm.find_against(gs, ISLAM), "bez zwołującego działa dalej")
	assert_false(cm.leave(gs, EAST, ISLAM), "drugi raz nic")
	assert_true(cm.leave(gs, ZORO, ISLAM))
	assert_null(cm.find_against(gs, ISLAM))
	assert_eq(_events(gs).slice(1), [["coalition_left", EAST, ISLAM], ["coalition_left", ZORO, ISLAM],
		["coalition_dissolved", EAST, ISLAM]])

func test_after_a_defeat_or_the_end_of_the_game_nobody_convenes_or_leaves() -> void:
	for how: String in ["defeat", "game_over"]:
		var gs := _state()
		var coalition := _coalition(gs, ISLAM, [EAST, COPTS, ZORO])
		if how == "defeat":
			gs.get_religion(EAST).defeated_at_turn = 1
		else:
			gs.game_outcome = GameOutcome.new()
		assert_false(cm.leave(gs, EAST, ISLAM), how)
		assert_has(coalition.members, EAST, how)
		gs.active_coalitions.clear()
		assert_eq(cm.block_reason(gs, EAST, ISLAM), "game_over", how)
		assert_false(cm.convene(gs, EAST, ISLAM), how)
		assert_eq(gs.get_religion(EAST).prestige, 100, how)

# Wyjście innego członka z koalicji gracza to jego sprawa, a z cudzej koalicji to wiadomość ze świata.
func test_a_partner_leaving_is_the_players_news() -> void:
	for player_id: String in [COPTS, WEST]:
		var gs := _state(player_id)
		_coalition(gs, ISLAM, [EAST, COPTS, ZORO])
		assert_true(cm.leave(gs, ZORO, ISLAM))
		var summary := TurnSummary.build(gs)
		var zoro: String = gs.get_religion(ZORO).display_name
		var islam: String = gs.get_religion(ISLAM).display_name
		if player_id == COPTS:
			assert_eq(summary, {"own": ["Z Twojej koalicji przeciw: %s występuje: %s." % [islam, zoro]] as Array[String],
				"world": [] as Array[String]})
		else:
			assert_eq(summary, {"own": [] as Array[String],
				"world": ["Z koalicji występuje: %s, cel koalicji: %s." % [zoro, islam]] as Array[String]})

# Zwołało ją Bizancjum, a gracz (Koptowie) jest tylko członkiem.
func test_the_end_of_a_coalition_the_player_only_joined_is_the_players_news() -> void:
	var gs := _state(COPTS)
	_coalition(gs, ISLAM, [EAST, COPTS]).turns_without_reason = CoalitionManager.DISSOLUTION_TURNS - 1
	gs.get_religion(ISLAM).condemned_until = 0
	cm.process(gs)
	assert_eq(TurnSummary.build(gs), {
		"own": ["Rozpada się Twoja koalicja przeciw: %s." % gs.get_religion(ISLAM).display_name] as Array[String],
		"world": [] as Array[String]})

func test_breaking_an_alliance_does_not_remove_from_the_coalition() -> void:
	var gs := _state()
	dm.get_or_create_relation(gs, EAST, COPTS).alliance_active = true
	assert_true(cm.convene(gs, EAST, ISLAM))
	assert_true(dm.break_alliance(gs, EAST, COPTS))
	assert_eq(cm.find_against(gs, ISLAM).members.size(), 2)

func test_the_coalition_dissolves_after_five_turns_without_a_reason() -> void:
	var gs := _state()
	assert_true(cm.convene(gs, EAST, ISLAM))
	var islam: Religion = gs.get_religion(ISLAM)
	islam.condemned_until = 0
	for i in CoalitionManager.DISSOLUTION_TURNS - 1:
		cm.process(gs)
	islam.condemned_until = 100
	cm.process(gs)	# nowy powód zeruje licznik
	islam.condemned_until = 0
	for i in CoalitionManager.DISSOLUTION_TURNS - 1:
		cm.process(gs)
	assert_not_null(cm.find_against(gs, ISLAM))
	cm.process(gs)
	assert_null(cm.find_against(gs, ISLAM))

func test_the_turn_counts_down_the_coalition() -> void:
	var gs := _state()
	assert_true(cm.convene(gs, EAST, ISLAM))
	gs.get_religion(ISLAM).condemned_until = 0
	TurnManager.new()._process_diplomacy(gs)
	assert_eq(cm.find_against(gs, ISLAM).turns_without_reason, 1)

func test_defeat_removes_a_member_without_a_penalty_and_ends_a_coalition_against_the_defeated() -> void:
	for loser_id: String in [COPTS, ISLAM]:
		var gs := _state()
		_tense(gs, ZORO, 60.0)
		assert_true(cm.convene(gs, EAST, ISLAM))
		gs.defeat_progress[loser_id] = {"zero_provinces_turns": VictoryManager.ELIMINATION_TURNS_REQUIRED}
		for province: Province in gs.province_graph.provinces_with_owner(loser_id):
			province.change_owner(SLAVS)
		VictoryManager.new().check(gs)
		assert_ne(gs.get_religion(loser_id).defeated_at_turn, -1)
		assert_eq(gs.get_religion(COPTS).prestige, 100)
		var coalition := cm.find_against(gs, ISLAM)
		if loser_id == ISLAM:
			assert_null(coalition)
		else:
			assert_eq(coalition.members, [EAST, ZORO] as Array[String])

class IdleAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func should_strike_disaster() -> bool:
		return false
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func should_preach(_religion: Religion) -> bool:
		return false
	func choose_war_target(_state: Node, _attacker: Religion, _only_id: String = "") -> Dictionary:
		return {}
	func should_interdict() -> bool:
		return false
	func should_call_coalition() -> bool:
		return false
	func should_start_diplomacy() -> bool:
		return false

# Klęskę ogłasza koniec tury, po zwiększeniu jej numeru, ale rozpad koalicji należy do tury zakończonej.
func test_a_dissolution_after_a_defeat_is_in_one_summary_only() -> void:
	for loser_id: String in [COPTS, ISLAM]:
		var gs := _state()
		assert_true(cm.convene(gs, EAST, ISLAM))
		gs.turn_events.clear()
		gs.defeat_progress[loser_id] = {"zero_provinces_turns": VictoryManager.ELIMINATION_TURNS_REQUIRED}
		gs.get_religion(loser_id).ever_owned_province = true
		for province: Province in gs.province_graph.provinces_with_owner(loser_id):
			province.change_owner(SLAVS)
		var tm := TurnManager.new()
		tm.set_ai_override(IdleAI.new())
		tm.process_turn(gs)
		assert_ne(gs.get_religion(loser_id).defeated_at_turn, -1)
		assert_has(_events(gs), ["coalition_dissolved", EAST, ISLAM], loser_id)
		tm.process_turn(gs)
		assert_does_not_have(_events(gs), ["coalition_dissolved", EAST, ISLAM], loser_id)
