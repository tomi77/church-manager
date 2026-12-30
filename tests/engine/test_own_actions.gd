extends GutTest

const GameStateScript := preload("res://scripts/engine/GameState.gd")
const ISLAM := "islam"
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const ZORO := "zoroastrianism"
const COPTS := "coptic_christianity"
const ARABS := "arabian_paganism"
const SLAVS := "slavic_paganism"
const OldStart := preload("res://tests/old_start.gd")

var actions := OwnActionManager.new()
var dm := DiplomacyManager.new()
var pm := PreacherManager.new()

func _state(player_id: String = ISLAM) -> Node:
	var gs: Node = autofree(GameStateScript.new())
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in gs.all_religions():
		religion.prestige = 200
	return gs

func _province(gs: Node, id: String) -> Province:
	return gs.province_graph.get_province(id)

func _war(gs: Node, attacker_id: String, defender_id: String) -> War:
	var war := War.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	war.state = "BATTLING"
	gs.active_wars.append(war)
	return war

# === Wspólne ===

func test_every_playable_religion_has_its_own_action() -> void:
	var gs := _state()
	var seen: Array[String] = []
	for id: String in VictoryManager.UNIQUE_VICTORIES:
		var action_id: String = gs.get_religion(id).action_id
		assert_true(OwnActionManager.COSTS.has(action_id) and OwnActionManager.COOLDOWNS.has(action_id), id)
		assert_false(seen.has(action_id), id)
		seen.append(action_id)
	assert_eq(seen.size(), OwnActionManager.COSTS.size())

func test_schism_religion_has_no_action() -> void:
	var gs := _state()
	var east: Religion = gs.get_religion(EAST)
	var born := SchismManager.new().trigger_schism(east.dominant_faction(), east, gs)
	assert_eq(actions.block_reason(gs, born), "no_action")
	assert_false(actions.use(gs, born))

func test_action_costs_prestige_and_comes_back_after_the_break() -> void:
	var gs := _state()
	gs.current_turn = 10
	var slavs: Religion = gs.get_religion(SLAVS)
	assert_true(actions.use(gs, slavs))
	assert_eq(slavs.prestige, 200 - OwnActionManager.COSTS[slavs.action_id])
	var pause: int = OwnActionManager.COOLDOWNS[slavs.action_id]
	assert_eq(actions.cooldown_left(gs, slavs), pause)
	gs.current_turn = 10 + pause - 1
	assert_eq(actions.block_reason(gs, slavs), "cooldown")
	assert_false(actions.use(gs, slavs))
	gs.current_turn = 10 + pause
	assert_eq(actions.block_reason(gs, slavs), "")

func test_common_blocks() -> void:
	var gs := _state()
	var slavs: Religion = gs.get_religion(SLAVS)
	slavs.prestige = actions.cost(slavs) - 1
	assert_eq(actions.block_reason(gs, slavs), "prestige")
	slavs.prestige = 200
	slavs.defeated_at_turn = 3
	assert_eq(actions.block_reason(gs, slavs), "game_over")
	slavs.defeated_at_turn = -1
	gs.game_outcome = GameOutcome.new()
	assert_eq(actions.block_reason(gs, slavs), "game_over")

# === Islam ===

func test_umma_call_strengthens_the_army_for_a_few_turns() -> void:
	var gs := _state()
	var islam: Religion = gs.get_religion(ISLAM)
	var war := _war(gs, ISLAM, ZORO)
	var wm := WarManager.new()
	var chance := wm.win_chance(war, ISLAM, "persepolis", gs)
	var target := _province(gs, "persepolis")
	islam.prestige = 50
	var before := wm.compute_army_strength(islam, target, war, gs)
	assert_true(actions.use(gs, islam))
	assert_almost_eq(wm.compute_army_strength(islam, target, war, gs) / before, 1.0 + OwnActionManager.UMMA_ARMY_BONUS, 0.001,
		"koszt nie osłabia armii, także przy małym prestiżu")
	islam.prestige = 200 - OwnActionManager.COSTS[OwnActionManager.UMMA_CALL]
	var strong := wm.compute_army_strength(islam, target, war, gs)
	assert_gt(wm.win_chance(war, ISLAM, "persepolis", gs), chance)
	gs.current_turn += OwnActionManager.UMMA_TURNS - 1
	assert_eq(wm.compute_army_strength(islam, target, war, gs), strong, "ostatnia tura premii")
	gs.current_turn += 1
	islam.prestige = 200
	assert_almost_eq(strong / wm.compute_army_strength(islam, target, war, gs), 1.0 + OwnActionManager.UMMA_ARMY_BONUS, 0.001)

func test_umma_call_is_reported_to_every_opponent() -> void:
	var gs := _state()
	_war(gs, ISLAM, ZORO)
	_war(gs, EAST, ISLAM)
	_war(gs, EAST, ZORO)
	actions.use(gs, gs.get_religion(ISLAM))
	assert_eq(gs.turn_events.map(func(e: Dictionary) -> Array: return [e["kind"], e["from_id"], e["to_id"]]),
		[["umma_call", ISLAM, ZORO], ["umma_call", ISLAM, EAST]])

func test_umma_call_is_reported_to_the_enemy_of_a_supported_side() -> void:
	var gs := _state()
	var war := _war(gs, EAST, ZORO)
	war.coalition_supporters[ISLAM] = ZORO
	actions.use(gs, gs.get_religion(ISLAM))
	assert_eq(gs.turn_events.map(func(e: Dictionary) -> String: return e["to_id"]), [EAST])

# === Chrześcijaństwo Wschodnie ===

func _imperial(gs: Node, axis: String, direction: int) -> bool:
	return DoctrineManager.new().perform(gs, gs.get_religion(EAST), DoctrineManager.ACTION_IMPERIAL_COUNCIL, axis, direction)

func test_imperial_council_is_free_and_angers_the_losers_twice_as_much() -> void:
	var gs := _state()
	var east: Religion = gs.get_religion(EAST)
	var pref: Dictionary = east.dominant_faction().axis_preferences[0]
	var axis: String = pref["axis"]
	var before := east.get_axis(axis)
	for faction: Faction in east.factions:
		faction.tension = 20.0
	var preview := DoctrineManager.new().preview(east, DoctrineManager.ACTION_IMPERIAL_COUNCIL, axis, -pref["direction"])
	assert_true(_imperial(gs, axis, -pref["direction"]))
	assert_eq(east.prestige, 200)
	assert_eq(east.get_axis(axis), before - DoctrineManager.COUNCIL_MAX_DELTA * pref["direction"])
	var losers := 0
	for entry: Dictionary in preview:
		var faction: Faction = entry["faction"]
		assert_eq(faction.tension, entry["tension_after"], "prognoza = skutek")
		assert_eq(faction.tension, 20.0 + (DoctrineManager.IMPERIAL_ANGERED_TENSION if entry["angered"] \
				else DoctrineManager.FACTION_TENSION_FROM_SOBOR))
		losers += int(entry["angered"])
	assert_between(losers, 1, east.factions.size() - 1)

func test_imperial_council_takes_the_doctrine_action_of_the_turn() -> void:
	var gs := _state()
	var east: Religion = gs.get_religion(EAST)
	var doctrine := DoctrineManager.new()
	assert_true(_imperial(gs, "A", -1))
	assert_eq(doctrine.block_reason(gs, east, DoctrineManager.ACTION_EDICT, "B", -1), "used")
	gs.current_turn += 1
	assert_eq(doctrine.block_reason(gs, east, DoctrineManager.ACTION_IMPERIAL_COUNCIL, "B", -1), "cooldown")
	assert_eq(doctrine.block_reason(gs, east, DoctrineManager.ACTION_COUNCIL, "B", -1), "")
	gs.current_turn = 1 + OwnActionManager.COOLDOWNS[OwnActionManager.IMPERIAL_COUNCIL]
	assert_eq(doctrine.block_reason(gs, east, DoctrineManager.ACTION_IMPERIAL_COUNCIL, "B", -1), "")

func test_only_the_east_holds_an_imperial_council() -> void:
	var gs := _state()
	assert_eq(DoctrineManager.new().block_reason(gs, gs.get_religion(WEST), DoctrineManager.ACTION_IMPERIAL_COUNCIL, "A", 1), "no_action")
	assert_false(actions.use(gs, gs.get_religion(EAST)), "bez osi się nie da")
	assert_eq(gs.get_religion(EAST).action_ready_turn, 0)

# === Chrześcijaństwo Zachodnie ===

func test_legate_raises_trust() -> void:
	var gs := _state()
	var west: Religion = gs.get_religion(WEST)
	var rel := dm.get_or_create_relation(gs, WEST, COPTS)
	rel.theological_trust = 30.0
	assert_true(actions.use(gs, west, COPTS))
	assert_eq(rel.theological_trust, 30.0 + OwnActionManager.LEGATE_TRUST)
	assert_eq(gs.turn_events[-1]["kind"], "legate_sent")
	assert_eq(gs.turn_events[-1]["amount"], int(OwnActionManager.LEGATE_TRUST))

func test_legate_blocks() -> void:
	var gs := _state()
	var west: Religion = gs.get_religion(WEST)
	assert_eq(actions.block_reason(gs, west), "invalid")
	assert_eq(actions.block_reason(gs, west, WEST), "invalid")
	var rel := dm.get_or_create_relation(gs, WEST, COPTS)
	rel.theological_trust = 95.0
	assert_eq(actions.legate_trust(gs, west, COPTS), 100.0)
	rel.theological_trust = 100.0
	assert_eq(actions.block_reason(gs, west, COPTS), "full")
	_war(gs, COPTS, WEST)
	assert_eq(actions.block_reason(gs, west, COPTS), "at_war")
	gs.get_religion(EAST).defeated_at_turn = 2
	assert_eq(actions.block_reason(gs, west, EAST), "target_defeated")

# === Zoroastryzm ===

func test_sacred_fire_clears_foreign_pressure_and_keeps_it_out() -> void:
	var gs := _state(COPTS)
	OldStart.apply(gs)
	var province := _province(gs, "persepolis")
	province.pressure = {ZORO: 60.0, ISLAM: 90.0, "judaism": 10.0}
	province.conversion_turns = {ISLAM: 2}
	province.ignored_threats = {ISLAM: true}
	var mission := PreacherMission.new()
	mission.source_id = ISLAM
	mission.province_id = "persepolis"
	mission.turns_remaining = 20
	gs.preacher_missions.append(mission)
	assert_true(actions.use(gs, gs.get_religion(ZORO), "persepolis"))
	assert_eq(province.pressure, {ZORO: 60.0, ISLAM: 0.0, "judaism": 0.0})
	assert_true(province.conversion_turns.is_empty())
	assert_true(province.ignored_threats.is_empty())
	assert_eq(gs.turn_events.size(), 1, "tylko religie w grze")
	assert_eq(gs.turn_events[0]["to_id"], ISLAM)
	var tm := TurnManager.new()
	var ai := AIManager.new()
	for i in OwnActionManager.FIRE_TURNS:
		tm._apply_passive_pressure(gs)
		pm.process(gs, ai)
		assert_eq(province.get_pressure(ISLAM), 0.0, "tura %d" % (i + 1))
		gs.advance_turn()
	assert_true(gs.preacher_missions.has(mission), "kaznodzieje zostają")
	tm._apply_passive_pressure(gs)
	pm.process(gs, ai)
	assert_gt(province.get_pressure(ISLAM), PreacherManager.PRESSURE_PER_TURN - 1.0)

func test_sacred_fire_burns_only_at_home_and_dies_with_a_new_owner() -> void:
	var gs := _state()
	var zoro: Religion = gs.get_religion(ZORO)
	for id: String in ["", "mekka"]:
		assert_eq(actions.block_reason(gs, zoro, id), "not_own")
	actions.use(gs, zoro, "persepolis")
	assert_true(_province(gs, "persepolis").is_protected(gs.current_turn))
	_province(gs, "persepolis").change_owner(ISLAM)
	assert_false(_province(gs, "persepolis").is_protected(gs.current_turn))

# === Koptyjski Kościół ===

func test_distance_in_steps() -> void:
	var gs := _state()
	var graph: ProvinceGraph = gs.province_graph
	for province: Province in graph.all_provinces():
		assert_eq(graph.is_within(COPTS, province.id, 0), province.owner == COPTS, province.id)
		assert_eq(graph.is_within(COPTS, province.id, 1),
			province.owner == COPTS or WarManager.new().borders_province(COPTS, province.id, gs), province.id)
	assert_false(graph.is_within(COPTS, "nowogrod", OwnActionManager.FATHER_RANGE))

func test_desert_father_reaches_beyond_the_border_and_the_mission_limit() -> void:
	var gs := _state(COPTS)
	var copts: Religion = gs.get_religion(COPTS)
	var graph: ProvinceGraph = gs.province_graph
	var far := ""
	for province: Province in graph.all_provinces():
		if graph.is_within(COPTS, province.id, 3) and not graph.is_within(COPTS, province.id, 2) \
				and not pm.is_last_province(gs, province):
			far = province.id
	assert_ne(far, "")
	assert_eq(pm.block_reason(gs, COPTS, far), "not_adjacent")
	var near: Array = graph.all_provinces().filter(func(p: Province) -> bool: return pm.block_reason(gs, COPTS, p.id) == "")
	for i in PreacherManager.MAX_PLAYER_MISSIONS:
		assert_true(pm.dispatch(gs, COPTS, near[i].id))
	copts.prestige = 200
	var rel := dm.get_or_create_relation(gs, COPTS, _province(gs, far).owner)
	var tension := rel.military_tension
	assert_true(actions.use(gs, copts, far))
	assert_eq(copts.prestige, 200 - OwnActionManager.COSTS[OwnActionManager.DESERT_FATHER], "bez kosztu zwykłej misji")
	var mission := pm.mission_of(gs, COPTS, far)
	assert_eq(mission.turns_remaining, PreacherManager.MISSION_TURNS)
	assert_eq(gs.turn_events[-1]["kind"], "preachers_sent")
	assert_true(gs.provoked_by_player.has(_province(gs, far).owner))
	assert_eq(rel.military_tension, tension + PreacherManager.SEND_TENSION)

func test_desert_father_does_not_use_up_the_mission_limit() -> void:
	var gs := _state(ISLAM)
	assert_eq(pm.mission_limit(gs, COPTS), 1)
	assert_true(actions.use(gs, gs.get_religion(COPTS), "jerozolima"))
	assert_true(pm.dispatch(gs, COPTS, "libia"), "mnich nie zajmuje miejsca w limicie")
	assert_eq(pm.block_reason(gs, COPTS, "jemen"), "limit", "zwykła misja nadal je zajmuje")

func test_desert_father_obeys_preacher_bans() -> void:
	var gs := _state(COPTS)
	var copts: Religion = gs.get_religion(COPTS)
	assert_eq(actions.block_reason(gs, copts, "nowogrod"), "too_far")
	assert_eq(actions.block_reason(gs, copts, "aleksandria"), "own")
	assert_eq(actions.block_reason(gs, copts, ""), "invalid")
	var owner := _province(gs, "jerozolima").owner
	var rel := dm.get_or_create_relation(gs, COPTS, owner)
	rel.alliance_active = true
	assert_eq(actions.block_reason(gs, copts, "jerozolima"), "alliance")
	rel.alliance_active = false
	var war := _war(gs, COPTS, owner)
	assert_eq(actions.block_reason(gs, copts, "jerozolima"), "at_war")
	gs.active_wars.erase(war)
	assert_true(pm.dispatch(gs, COPTS, "jerozolima"))
	assert_eq(actions.block_reason(gs, copts, "jerozolima"), "in_transit")

# === Religie Arabskie ===

func test_mecca_fair_helps_all_peaceful_neighbours() -> void:
	var gs := _state()
	var arabs: Religion = gs.get_religion(ARABS)
	var partners := actions.fair_partners(gs, arabs)
	assert_gt(partners.size(), 1)
	assert_false(partners.has(SLAVS))
	_war(gs, partners[0], ARABS)
	assert_true(actions.use(gs, arabs))
	for id: String in partners:
		var expected := 0.0 if id == partners[0] else OwnActionManager.FAIR_ECONOMY
		assert_eq(dm.get_or_create_relation(gs, ARABS, id).economic_cooperation, expected, id)
	assert_eq(gs.turn_events.map(func(e: Dictionary) -> Array: return [e["kind"], e["to_id"]]),
		partners.slice(1).map(func(id: String) -> Array: return ["mecca_fair", id]))

func test_mecca_fair_needs_mecca_and_partners() -> void:
	var gs := _state()
	var arabs: Religion = gs.get_religion(ARABS)
	var partners := actions.fair_partners(gs, arabs)
	for id: String in partners:
		dm.get_or_create_relation(gs, ARABS, id).economic_cooperation = 100.0
	assert_eq(actions.block_reason(gs, arabs), "no_partners", "współpraca nie może wzrosnąć")
	for id: String in partners:
		dm.get_or_create_relation(gs, ARABS, id).economic_cooperation = 0.0
		gs.get_religion(id).defeated_at_turn = 1
	assert_eq(actions.block_reason(gs, arabs), "no_partners")
	_province(gs, "mekka").owner = ISLAM
	assert_eq(actions.block_reason(gs, arabs), "no_mecca")

func test_reading_fair_partners_creates_no_relations() -> void:
	var gs := _state()
	var before: int = gs.relations.size()
	var partners := actions.fair_partners(gs, gs.get_religion(ARABS))
	assert_gt(partners.size(), 1)
	assert_null(dm.find_relation(gs, ARABS, partners[0]), "partner bez relacji też się liczy")
	assert_eq(gs.relations.size(), before)

# === Religie Słowiańskie ===

func test_kupala_feast_calms_every_faction() -> void:
	var gs := _state()
	var slavs: Religion = gs.get_religion(SLAVS)
	var start: Array[float] = [50.0, 30.0, 4.0]
	for i in 3:
		slavs.factions[i].tension = start[i]
	assert_true(actions.use(gs, slavs))
	for i in 3:
		assert_eq(slavs.factions[i].tension, maxf(0.0, start[i] - OwnActionManager.KUPALA_RELIEF))

func test_kupala_feast_needs_any_tension() -> void:
	var gs := _state()
	var slavs: Religion = gs.get_religion(SLAVS)
	for faction: Faction in slavs.factions:
		faction.tension = 0.0
	assert_eq(actions.block_reason(gs, slavs), "calm")

# === NPC ===

class EagerAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	var eager := true
	func should_use_own_action() -> bool:
		return eager

func _npc_turn(gs: Node, eager: bool = true) -> void:
	var tm := TurnManager.new()
	var ai := EagerAI.new()
	ai.eager = eager
	tm.set_ai_override(ai)
	tm._npc_use_own_actions(gs)

func _choice(gs: Node, id: String) -> Dictionary:
	return AIManager.new().choose_own_action(gs, gs.get_religion(id))

func test_npc_needs_a_reason_prestige_and_luck() -> void:
	var gs := _state()
	var slavs: Religion = gs.get_religion(SLAVS)
	slavs.factions[0].tension = AIManager.AI_FEAST_TENSION
	assert_eq(_choice(gs, SLAVS), {})
	slavs.factions[0].tension += 1.0
	assert_ne(_choice(gs, SLAVS), {})
	slavs.prestige = AIManager.AI_OWN_ACTION_MIN_PRESTIGE - 1
	assert_eq(_choice(gs, SLAVS), {})
	slavs.prestige = AIManager.AI_OWN_ACTION_MIN_PRESTIGE
	_npc_turn(gs, false)
	assert_eq(slavs.action_ready_turn, 0)
	_npc_turn(gs)
	assert_eq(slavs.action_ready_turn, 1 + OwnActionManager.COOLDOWNS[OwnActionManager.KUPALA_FEAST])
	assert_eq(_choice(gs, SLAVS), {}, "przerwa")

func test_npc_never_acts_for_the_player_or_a_defeated_religion() -> void:
	var gs := _state(SLAVS)
	gs.get_religion(SLAVS).factions[0].tension = 60.0
	_war(gs, ISLAM, ZORO)
	gs.get_religion(ISLAM).defeated_at_turn = 1
	_npc_turn(gs)
	assert_eq(gs.get_religion(SLAVS).action_ready_turn, 0)
	assert_eq(gs.get_religion(ISLAM).action_ready_turn, 0)

func test_npc_islam_calls_the_umma_once_it_can_fight() -> void:
	var gs := _state(WEST)
	assert_eq(_choice(gs, ISLAM), {})
	var war := _war(gs, ZORO, ISLAM)
	war.state = "MOBILIZING"
	assert_eq(_choice(gs, ISLAM), {})
	war.state = "BATTLING"
	_npc_turn(gs)
	assert_gt(gs.get_religion(ISLAM).army_bonus_until, gs.current_turn)

func test_npc_east_brings_a_drifted_axis_back() -> void:
	var gs := _state(WEST)
	var east: Religion = gs.get_religion(EAST)
	assert_eq(_choice(gs, EAST), {})
	var pref: Dictionary = east.dominant_faction().axis_preferences[0]
	var axis: String = pref["axis"]
	var start: float = east.baseline_axes[axis]
	east.axes[axis] = start - (AIManager.AI_COUNCIL_MIN_DRIFT - 1.0) * pref["direction"]
	assert_eq(_choice(gs, EAST), {}, "za małe odejście")
	east.axes[axis] = start - AIManager.AI_COUNCIL_MIN_DRIFT * pref["direction"]
	east.factions[0].tension = SchismManager.NPC_RESPONSE_TENSION
	assert_eq(_choice(gs, EAST), {}, "sobór zbliżyłby schizmę")
	east.factions[0].tension = 20.0
	east.prestige = 0
	_npc_turn(gs)
	assert_eq(east.get_axis(axis), start, "darmowy, więc bez progu prestiżu")

func test_npc_east_picks_the_axis_that_drifted_most() -> void:
	var gs := _state(WEST)
	var east: Religion = gs.get_religion(EAST)
	for order: Array in [["A", "B"], ["B", "A"]]:
		for i in 2:
			var axis: String = order[i]
			var toward: int = 0
			for faction: Faction in east.factions:
				for pref: Dictionary in faction.axis_preferences:
					if pref["axis"] == axis:
						toward = pref["direction"]
			east.axes[axis] = east.baseline_axes[axis] - (15.0 - 5.0 * i) * toward
		assert_eq(_choice(gs, EAST).get("axis", ""), order[0])

func test_npc_east_holds_no_council_when_no_faction_wants_the_axis_back() -> void:
	var gs := _state(WEST)
	var east: Religion = gs.get_religion(EAST)
	var pref: Dictionary = east.dominant_faction().axis_preferences[0]
	var axis: String = pref["axis"]
	east.axes[axis] = east.baseline_axes[axis] - AIManager.AI_COUNCIL_MIN_DRIFT * pref["direction"]
	assert_eq(_choice(gs, EAST).get("axis", ""), axis)
	# po schizmie odchodzą frakcje, które chcą cofnięcia osi
	for faction: Faction in east.factions.duplicate():
		if faction.axis_preferences.any(func(p: Dictionary) -> bool:
				return p["axis"] == axis and p["direction"] == pref["direction"]):
			east.factions.erase(faction)
	assert_false(east.factions.is_empty())
	assert_eq(_choice(gs, EAST), {})

func test_npc_preachers_skip_a_protected_province() -> void:
	var gs := _state(WEST)
	var ai := AIManager.new()
	for province: Province in gs.province_graph.all_provinces():
		province.protected_until = gs.current_turn + 1
	assert_eq(ai.choose_preach_target(gs, gs.get_religion(COPTS)), "")
	assert_eq(_choice(gs, COPTS), {})
	_province(gs, "jerozolima").protected_until = 0
	assert_eq(ai.choose_preach_target(gs, gs.get_religion(COPTS)), "jerozolima")
	assert_eq(_choice(gs, COPTS)["target_id"], "jerozolima")

func test_npc_west_sends_a_legate_where_it_opens_a_treaty() -> void:
	var gs := _state(ISLAM)
	for other: Religion in gs.all_religions():
		if other.id != WEST:
			dm.get_or_create_relation(gs, WEST, other.id).theological_trust = 10.0
	assert_eq(_choice(gs, WEST), {}, "10 + 15 nie przekracza progu")
	var rel := dm.get_or_create_relation(gs, WEST, COPTS)
	for row: Array in [[26.0, true], [25.0, false], [42.0, true], [34.0, true], [60.0, false]]:
		rel.theological_trust = row[0]
		assert_eq(_choice(gs, WEST).get("target_id", "") == COPTS, row[1], str(row[0]))
	rel.theological_trust = 30.0
	rel.military_tension = AIManager.AI_DIPLOMACY_TENSION
	assert_eq(_choice(gs, WEST), {}, "wrogość")

func test_npc_zoroastrians_guard_the_most_endangered_province() -> void:
	var gs := _state(WEST)
	OldStart.apply(gs)
	assert_eq(gs.province_graph.provinces_with_owner(ZORO).size(), 2)
	for province: Province in gs.province_graph.provinces_with_owner(ZORO):
		province.pressure = {ISLAM: AIManager.AI_FIRE_PRESSURE}
	assert_eq(_choice(gs, ZORO), {})
	_province(gs, "persepolis").pressure[ISLAM] = AIManager.AI_FIRE_PRESSURE + 5.0
	assert_eq(_choice(gs, ZORO)["target_id"], "persepolis")
	for province: Province in gs.province_graph.provinces_with_owner(ZORO):
		if province.id != "persepolis":
			province.owner = ISLAM
	assert_eq(_choice(gs, ZORO), {}, "ostatniej prowincji nie da się nawrócić")

func test_npc_copts_send_a_monk_after_the_grace_period() -> void:
	var gs := _state(WEST)
	_province(gs, "jerozolima").pressure[COPTS] = 40.0
	gs.current_turn = TurnManager.NPC_GRACE_TURNS	# ostatnia tura wstrzymania
	_npc_turn(gs)
	assert_true(gs.preacher_missions.is_empty())
	gs.current_turn = TurnManager.NPC_GRACE_TURNS + 1
	_npc_turn(gs)
	assert_not_null(pm.mission_of(gs, COPTS, "jerozolima"))

func test_provoked_copts_send_a_monk_only_to_the_player() -> void:
	var gs := _state(EAST)
	_province(gs, "mekka").pressure[COPTS] = 45.0	# lepszy cel, ale nie gracza
	gs.provoked_by_player[COPTS] = true
	_npc_turn(gs)
	assert_eq(gs.preacher_missions.size(), 1)
	assert_eq(_province(gs, gs.preacher_missions[0].province_id).owner, EAST)

func test_npc_arabs_hold_the_fair_until_everyone_is_an_ally() -> void:
	var gs := _state(WEST)
	assert_ne(_choice(gs, ARABS), {})
	for id: String in actions.fair_partners(gs, gs.get_religion(ARABS)):
		dm.get_or_create_relation(gs, ARABS, id).alliance_active = true
	assert_eq(_choice(gs, ARABS), {})

func test_npc_acts_before_the_rest_of_the_turn() -> void:
	var gs := _state(WEST)
	var province := _province(gs, "persepolis")
	province.pressure = {ISLAM: 95.0}
	province.conversion_turns = {ISLAM: PreacherManager.CONVERSION_TURNS - 1}
	var tm := TurnManager.new()
	tm.set_ai_override(EagerAI.new())
	tm.process_turn(gs)
	assert_eq(province.owner, ZORO, "ogień zdążył przed nawróceniem")
	assert_eq(province.get_pressure(ISLAM), 0.0)
