extends GutTest

# Spec 23 etap 9d-2: modlitwa.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const ISLAM := "islam"					# monoteista
const SLAVS := "slavic_paganism"		# politeista
const ZORO := "zoroastrianism"
const WEST := "western_christianity"
const EAST := "eastern_christianity"
const QUAKE := DisasterManager.EARTHQUAKE
const FAMINE := DisasterManager.FAMINE
const PLAGUE := DisasterManager.PLAGUE
const STRENGTH := PrayerManager.STRENGTH
const HARVEST := PrayerManager.HARVEST

var pm := PrayerManager.new()
var dm := DisasterManager.new()
var lm := LandManager.new()

# Bez nowych kataklizmów i reszty decyzji NPC; modlitwy zostają.
class PrayingAI extends AIManager:
	var grace := true
	func should_pray_grace() -> bool:
		return grace
	func should_strike_disaster() -> bool:
		return false
	func should_use_own_action() -> bool:
		return false
	func should_react() -> bool:
		return false
	func should_build_temple() -> bool:
		return false
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func should_start_diplomacy() -> bool:
		return false

# Prestiż po 300. Gracz to islam, chyba że test chce inaczej.
func _state(player_id: String = ISLAM) -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	gs.current_turn = DisasterManager.QUIET_TURNS + 1
	for province: Province in graph.all_provinces():
		province.population = 1000
		province.base_population = 1000
	for religion: Religion in gs.all_religions():
		religion.prestige = 300
	return gs

func _religion(gs: Node, id: String) -> Religion:
	return gs.get_religion(id)

func _own(gs: Node, religion_id: String) -> Province:
	return gs.province_graph.provinces_with_owner(religion_id)[0]

# Ziarno, przy którym pierwszy rzut wypada poniżej (wysłuchana) albo powyżej każdej szansy.
func _rng(heard: bool) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	for candidate in 1000:
		rng.seed = candidate
		var roll := rng.randf()
		if (roll < 0.05) if heard else (roll > 0.95):
			rng.seed = candidate
			return rng
	fail_test("brak ziarna")
	return rng

# Kataklizm po pełnym wybuchu: gracz widzi go w następnej turze.
func _strike(gs: Node, province: Province, kind: String) -> void:
	assert_true(dm.start(gs, province, kind, PrayingAI.new()))
	gs.advance_turn()

func _war(gs: Node, attacker_id: String, defender_id: String) -> War:
	var war := War.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	war.casus_belli = WarManager.BORDER_DISPUTE_CB
	war.state = "BATTLING"
	gs.active_wars.append(war)
	return war

# --- Bramki ---

func test_rescue_block_reasons() -> void:
	var gs := _state()
	var religion := _religion(gs, ISLAM)
	var province := _own(gs, ISLAM)
	var reason := func(id: String) -> String: return pm.rescue_block_reason(gs, religion, id)
	assert_eq(pm.rescue_block_reason(gs, null, province.id), "invalid")
	assert_eq(reason.call("nigdzie"), "invalid")
	assert_eq(reason.call(_own(gs, SLAVS).id), "not_owned")
	assert_eq(reason.call(province.id), "no_disaster")
	_strike(gs, province, FAMINE)
	assert_eq(reason.call(province.id), "")
	religion.prestige = PrayerManager.COST - 1
	assert_eq(reason.call(province.id), "prestige")
	religion.prestige = PrayerManager.COST
	assert_eq(reason.call(province.id), "")
	religion.last_prayer_turn = gs.current_turn
	assert_eq(reason.call(province.id), "prayed")
	religion.defeated_at_turn = 3
	assert_eq(reason.call(province.id), "game_over")
	religion.defeated_at_turn = -1
	gs.game_outcome = GameOutcome.new()
	assert_eq(reason.call(province.id), "game_over")

func test_grace_block_reasons() -> void:
	var gs := _state()
	var religion := _religion(gs, ISLAM)
	assert_eq(pm.grace_block_reason(gs, null), "invalid")
	assert_eq(pm.grace_block_reason(gs, religion), "")
	religion.prestige = PrayerManager.COST - 1
	assert_eq(pm.grace_block_reason(gs, religion), "prestige")
	religion.prestige = 300
	religion.last_prayer_turn = gs.current_turn
	assert_eq(pm.grace_block_reason(gs, religion), "prayed")
	religion.last_prayer_turn = 0
	religion.strength_grace_until = gs.current_turn + 1
	assert_eq(pm.grace_block_reason(gs, religion), "grace")
	religion.strength_grace_until = 0
	religion.harvest_grace_until = gs.current_turn + 1
	assert_eq(pm.grace_block_reason(gs, religion), "grace")
	religion.harvest_grace_until = gs.current_turn
	assert_eq(pm.grace_block_reason(gs, religion), "")
	religion.defeated_at_turn = 3
	assert_eq(pm.grace_block_reason(gs, religion), "game_over")

func test_every_block_reason_has_a_text() -> void:
	var gs := _state()
	var religion := _religion(gs, ISLAM)
	religion.harvest_grace_until = gs.current_turn + 3
	for reason: String in ["game_over", "invalid", "not_owned", "no_disaster", "prayed", "prestige", "grace"]:
		assert_ne(pm.block_text(gs, religion, reason), "Niedostępne." if reason != "invalid" else "", reason)
	assert_string_contains(pm.block_text(gs, religion, "prestige"), str(PrayerManager.COST))
	assert_string_contains(pm.block_text(gs, religion, "grace"), "3")

func test_a_blocked_prayer_changes_nothing() -> void:
	var gs := _state()
	var religion := _religion(gs, ISLAM)
	var result := pm.pray_rescue(gs, religion, _own(gs, ISLAM).id, _rng(true))
	assert_eq([result["ok"], result["error"], result["heard"]], [false, "no_disaster", false])
	assert_eq(religion.prestige, 300)
	assert_eq(religion.last_prayer_turn, 0)

func test_one_prayer_a_turn_covers_rescue_and_grace() -> void:
	var gs := _state()
	var religion := _religion(gs, ISLAM)
	var province := _own(gs, ISLAM)
	_strike(gs, province, FAMINE)
	assert_true(pm.pray_rescue(gs, religion, province.id, _rng(false))["ok"])
	assert_eq(pm.pray_grace(gs, religion, "", _rng(true))["error"], "prayed")
	gs.advance_turn()
	assert_true(pm.pray_grace(gs, religion, "", _rng(false))["ok"])
	assert_eq(pm.rescue_block_reason(gs, religion, province.id), "prayed")

# --- Szansa ---

func test_base_chance_depends_on_the_number_of_gods() -> void:
	var gs := _state()
	assert_almost_eq(pm.chance(gs, _religion(gs, SLAVS)), PrayerManager.CHANCE_POLYTHEIST, 0.001)
	assert_almost_eq(pm.chance(gs, _religion(gs, ISLAM)), PrayerManager.CHANCE_MONOTHEIST, 0.001)
	assert_true(pm.is_monotheist(_religion(gs, ZORO)))
	assert_false(pm.is_monotheist(_religion(gs, "arabian_paganism")))

func test_rescue_chance_counts_the_temple_of_that_province() -> void:
	var gs := _state()
	var religion := _religion(gs, SLAVS)
	var own: Array = gs.province_graph.provinces_with_owner(SLAVS)
	own[1].temple = true
	assert_almost_eq(pm.chance(gs, religion, own[0].id), PrayerManager.CHANCE_POLYTHEIST, 0.001, "cudza świątynia")
	assert_almost_eq(pm.chance(gs, religion, own[1].id),
		PrayerManager.CHANCE_POLYTHEIST + PrayerManager.RESCUE_TEMPLE_BONUS, 0.001)

func test_grace_chance_counts_temples_up_to_a_limit() -> void:
	var gs := _state()
	var religion := _religion(gs, SLAVS)
	var own: Array = gs.province_graph.provinces_with_owner(SLAVS)
	own[0].temple = true
	assert_almost_eq(pm.chance(gs, religion),
		PrayerManager.CHANCE_POLYTHEIST + PrayerManager.GRACE_TEMPLE_BONUS, 0.001)
	for province: Province in own:
		province.temple = true
	assert_gt(own.size() * PrayerManager.GRACE_TEMPLE_BONUS, PrayerManager.GRACE_TEMPLE_BONUS_MAX)
	assert_almost_eq(pm.chance(gs, religion),
		PrayerManager.CHANCE_POLYTHEIST + PrayerManager.GRACE_TEMPLE_BONUS_MAX, 0.001)

func test_unheard_prayers_raise_the_chance_up_to_certainty() -> void:
	var gs := _state()
	var religion := _religion(gs, ISLAM)
	religion.unheard_prayers = 2
	var parts := pm.chance_parts(gs, religion)
	assert_almost_eq(float(parts["base"]), PrayerManager.CHANCE_MONOTHEIST, 0.001)
	assert_almost_eq(float(parts["temple"]), 0.0, 0.001)
	assert_almost_eq(float(parts["unheard"]), 2 * PrayerManager.UNHEARD_BONUS, 0.001)
	assert_almost_eq(float(parts["total"]), PrayerManager.CHANCE_MONOTHEIST + 2 * PrayerManager.UNHEARD_BONUS, 0.001)
	religion.unheard_prayers = 100
	assert_almost_eq(pm.chance(gs, religion), 1.0, 0.001)

func test_the_counter_grows_and_resets() -> void:
	var gs := _state()
	var religion := _religion(gs, ISLAM)
	var result := pm.pray_grace(gs, religion, "", _rng(false))
	assert_eq([result["ok"], result["heard"], result["prestige"]], [true, false, 0])
	assert_eq(religion.unheard_prayers, 1)
	assert_eq(religion.prestige, 300 - PrayerManager.COST)
	assert_almost_eq(float(result["chance"]), PrayerManager.CHANCE_MONOTHEIST + PrayerManager.UNHEARD_BONUS, 0.001)
	assert_eq(pm.active_grace(gs, religion), "")
	gs.advance_turn()
	assert_true(pm.pray_grace(gs, religion, "", _rng(true))["heard"])
	assert_eq(religion.unheard_prayers, 0)

func test_a_miracle_brings_prestige() -> void:
	for id: String in [ISLAM, SLAVS]:
		var gs := _state()
		var religion := _religion(gs, id)
		var glory: int = PrayerManager.GLORY_MONOTHEIST if id == ISLAM else PrayerManager.GLORY_POLYTHEIST
		assert_eq(pm.glory(religion), glory)
		var result := pm.pray_grace(gs, religion, "" if id == ISLAM else STRENGTH, _rng(true))
		assert_eq(result["prestige"], glory, id)
		assert_eq(religion.prestige, 300 - PrayerManager.COST + glory, id)

# --- Ratunek ---

# Zwraca [zabici przed modlitwą, przywróceni].
func _rescue(religion_id: String, kind: String) -> Array:
	var gs := _state()
	var province := _own(gs, religion_id)
	_strike(gs, province, kind)
	var lost := province.disaster_losses
	var population := province.population
	var result := pm.pray_rescue(gs, _religion(gs, religion_id), province.id, _rng(true))
	assert_true(result["heard"])
	assert_eq(province.disaster, "", "%s %s" % [religion_id, kind])
	assert_eq(province.disaster_losses, 0)
	assert_eq(province.population - population, result["restored"])
	return [lost, result["restored"]]

func test_rescue_ends_the_disaster_and_brings_part_of_the_faithful_back() -> void:
	for kind: String in [FAMINE, PLAGUE]:
		var mono := _rescue(ISLAM, kind)
		assert_eq(mono[1], roundi(mono[0] * PrayerManager.RESTORE_LASTING_MONOTHEIST), kind)
		assert_gt(mono[1], 0)
		assert_eq(_rescue(SLAVS, kind)[1], 0, "politeista tylko kończy " + kind)
	var mono_quake := _rescue(ISLAM, QUAKE)
	assert_eq(mono_quake[1], roundi(mono_quake[0] * PrayerManager.RESTORE_QUAKE_MONOTHEIST))
	var poly_quake := _rescue(SLAVS, QUAKE)
	assert_eq(poly_quake[1], roundi(poly_quake[0] * PrayerManager.RESTORE_QUAKE_POLYTHEIST))
	assert_gt(poly_quake[1], 0)

func test_an_unheard_rescue_leaves_the_disaster() -> void:
	var gs := _state()
	var province := _own(gs, ISLAM)
	_strike(gs, province, PLAGUE)
	var population := province.population
	var result := pm.pray_rescue(gs, _religion(gs, ISLAM), province.id, _rng(false))
	assert_eq([result["ok"], result["heard"], result["restored"]], [true, false, 0])
	assert_eq(province.disaster, PLAGUE)
	assert_eq(province.population, population)

func test_a_stopped_plague_leaves_immunity() -> void:
	var gs := _state()
	var province := _own(gs, ISLAM)
	_strike(gs, province, PLAGUE)
	var prayed_at: int = gs.current_turn
	pm.pray_rescue(gs, _religion(gs, ISLAM), province.id, _rng(true))
	assert_eq(province.plague_immune_until, prayed_at + DisasterManager.PLAGUE_IMMUNITY_TURNS)

func test_growth_returns_right_after_the_rescue() -> void:
	var gs := _state()
	var province := _own(gs, ISLAM)
	_strike(gs, province, FAMINE)
	pm.pray_rescue(gs, _religion(gs, ISLAM), province.id, _rng(true))
	assert_eq(lm.growth_block_reason(gs, province), "")

# --- Łaska ---

func test_a_polytheist_chooses_the_grace() -> void:
	var gs := _state()
	var religion := _religion(gs, SLAVS)
	assert_eq(pm.pray_grace(gs, religion, "", _rng(true))["error"], "invalid")
	var result := pm.pray_grace(gs, religion, HARVEST, _rng(true))
	assert_eq(result["grace"], HARVEST)
	assert_eq(pm.active_grace(gs, religion), HARVEST)

func test_a_monotheist_gets_the_grace_that_fits() -> void:
	var gs := _state()
	var religion := _religion(gs, ISLAM)
	assert_eq(pm.situational_grace(gs, religion), HARVEST)
	var war := _war(gs, WEST, EAST)
	assert_eq(pm.situational_grace(gs, religion), HARVEST, "cudza wojna")
	war.ally_supporters.append(ISLAM)
	assert_eq(pm.situational_grace(gs, religion), STRENGTH, "pomaga")
	war.ally_supporters.clear()
	_war(gs, ISLAM, ZORO).state = "MOBILIZING"
	assert_eq(pm.situational_grace(gs, religion), STRENGTH)
	var result := pm.pray_grace(gs, religion, HARVEST, _rng(true))
	assert_eq(result["grace"], STRENGTH, "monoteista nie wybiera")

# Łaska z modlitwy w turze P działa w turach i rozliczeniach P…P+n-1.
func test_strength_lasts_exactly_its_turns() -> void:
	var wm := WarManager.new()
	for id: String in [SLAVS, ISLAM]:
		var gs := _state()
		var religion := _religion(gs, id)
		var war := _war(gs, id, ZORO)
		var bonus: float = PrayerManager.STRENGTH_BONUS_MONOTHEIST if id == ISLAM \
				else PrayerManager.STRENGTH_BONUS_POLYTHEIST
		var base := wm.compute_army_strength(religion, null, war, gs)
		assert_true(pm.pray_grace(gs, religion, STRENGTH, _rng(true))["heard"])
		religion.prestige = 300	# siła zależy od prestiżu
		for i in PrayerManager.STRENGTH_TURNS:
			assert_eq(pm.grace_turns_left(gs, religion), PrayerManager.STRENGTH_TURNS - i)
			assert_almost_eq(wm.compute_army_strength(religion, null, war, gs), base * (1.0 + bonus), 0.01, "%s %d" % [id, i])
			gs.advance_turn()
		assert_almost_eq(wm.compute_army_strength(religion, null, war, gs), base, 0.01)
		assert_eq(pm.grace_turns_left(gs, religion), 0)
		assert_eq(pm.grace_block_reason(gs, religion), "")

func test_strength_adds_to_the_umma_call_and_to_the_odds_of_a_supporter() -> void:
	var wm := WarManager.new()
	var gs := _state()
	var islam := _religion(gs, ISLAM)
	var war := _war(gs, WEST, EAST)
	war.ally_supporters.append(ISLAM)
	var target := _own(gs, EAST)
	var odds := wm.win_chance(war, WEST, target.id, gs)
	var base := wm.compute_army_strength(islam, null, war, gs)
	islam.army_bonus_until = gs.current_turn + 3
	islam.strength_grace_until = gs.current_turn + 3
	var bonus := (1.0 + OwnActionManager.UMMA_ARMY_BONUS) * (1.0 + PrayerManager.STRENGTH_BONUS_MONOTHEIST)
	assert_gt(wm.compute_army_strength(islam, null, war, gs), base * bonus - 0.01)
	assert_lt(wm.win_chance(war, WEST, target.id, gs), odds, "silniejszy pomocnik obrońcy")

func test_harvest_doubles_growth_for_its_turns() -> void:
	for id: String in [SLAVS, ISLAM]:
		var gs := _state()
		var religion := _religion(gs, id)
		var province := _own(gs, id)
		var normal := lm.growth_per_turn(gs, province)
		assert_true(pm.pray_grace(gs, religion, HARVEST, _rng(true))["heard"])
		var turns: int = PrayerManager.HARVEST_TURNS_MONOTHEIST if id == ISLAM else PrayerManager.HARVEST_TURNS_POLYTHEIST
		for i in turns:
			assert_eq(pm.grace_turns_left(gs, religion), turns - i)
			assert_eq(lm.growth_per_turn(gs, province), normal * PrayerManager.HARVEST_GROWTH_FACTOR, "%s %d" % [id, i])
			assert_eq(lm.forecast_change(gs, province), normal * PrayerManager.HARVEST_GROWTH_FACTOR)
			gs.advance_turn()
		assert_eq(lm.growth_per_turn(gs, province), normal)

func test_harvest_does_not_pass_the_limit_or_blocks() -> void:
	var gs := _state()
	var religion := _religion(gs, ISLAM)
	var province := _own(gs, ISLAM)
	religion.harvest_grace_until = gs.current_turn + 5
	province.population = lm.population_cap(province) - 3
	assert_eq(lm.growth_per_turn(gs, province), 3)
	province.population = 1000
	_war(gs, ISLAM, ZORO)
	assert_eq(lm.growth_per_turn(gs, province), 0)

func test_a_schism_child_prays_like_the_parent_but_starts_clean() -> void:
	var gs := _state()
	var parent := _religion(gs, SLAVS)
	parent.unheard_prayers = 3
	parent.strength_grace_until = 100
	parent.harvest_grace_until = 100
	parent.last_prayer_turn = gs.current_turn
	var child := SchismManager.new().trigger_schism(parent.factions[0], parent, gs)
	assert_not_null(child)
	assert_false(pm.is_monotheist(child))
	assert_eq([child.unheard_prayers, child.strength_grace_until, child.harvest_grace_until, child.last_prayer_turn],
		[0, 0, 0, 0])

# --- NPC ---

func _turn(gs: Node, ai: PrayingAI) -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(ai)
	tm.process_turn(gs)

func test_npc_rescues_its_most_populous_affected_province() -> void:
	var gs := _state()
	var religion := _religion(gs, SLAVS)
	var own: Array = gs.province_graph.provinces_with_owner(SLAVS)
	own[1].population = 1200
	_strike(gs, own[0], FAMINE)
	_strike(gs, own[1], FAMINE)
	own[2].population = 2000
	var ai := PrayingAI.new()
	assert_eq(ai.choose_rescue_province(gs, religion), own[1].id)
	religion.prestige = PrayerManager.COST + PrayerManager.NPC_RESCUE_RESERVE - 1
	assert_eq(ai.choose_rescue_province(gs, religion), "")
	religion.prestige += 1
	assert_eq(ai.choose_rescue_province(gs, religion), own[1].id)

func test_npc_prays_for_grace_only_with_a_reserve() -> void:
	var gs := _state()
	var ai := PrayingAI.new()
	for row: Array in [[SLAVS, LandManager.NPC_TEMPLE_RESERVE], [WEST, VictoryManager.WESTERN_PRESTIGE_REQUIRED]]:
		var religion := _religion(gs, row[0])
		religion.prestige = row[1] + PrayerManager.COST - 1
		assert_eq(ai.choose_grace(gs, religion), "", row[0])
		religion.prestige += 1
		assert_eq(ai.choose_grace(gs, religion), HARVEST, row[0])

func test_npc_asks_for_strength_in_its_own_war_and_nothing_when_only_helping() -> void:
	var gs := _state()
	var ai := PrayingAI.new()
	var war := _war(gs, SLAVS, EAST)
	war.ally_supporters.append(ZORO)
	assert_eq(ai.choose_grace(gs, _religion(gs, SLAVS)), STRENGTH)
	assert_eq(ai.choose_grace(gs, _religion(gs, EAST)), STRENGTH)
	assert_eq(ai.choose_grace(gs, _religion(gs, ZORO)), "")

func test_the_grace_roll_has_its_chance() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var ai := AIManager.new(rng)
	var yes := 0
	for i in 2000:
		if ai.should_pray_grace():
			yes += 1
	assert_almost_eq(yes / 2000.0, PrayerManager.NPC_GRACE_CHANCE, 0.03)

func test_npcs_pray_in_a_turn_but_not_for_the_player() -> void:
	var gs := _state()
	var ai := PrayingAI.new()
	_turn(gs, ai)
	assert_eq(_religion(gs, SLAVS).last_prayer_turn, gs.current_turn - 1)
	assert_eq(_religion(gs, ISLAM).last_prayer_turn, 0)

func test_npcs_follow_the_grace_roll() -> void:
	var gs := _state()
	var ai := PrayingAI.new()
	ai.grace = false
	_turn(gs, ai)
	assert_eq(_religion(gs, SLAVS).last_prayer_turn, 0)

# Siła przeciwnika w wojnie gracza jest widoczna; modlitwy w cudzych wojnach nie.
func test_the_player_hears_only_about_the_strength_of_the_enemy() -> void:
	var gs := _state()
	_war(gs, ISLAM, SLAVS)
	_war(gs, WEST, EAST)
	for id: String in [SLAVS, WEST, EAST]:
		_religion(gs, id).unheard_prayers = 100	# szansa 100%
	_religion(gs, WEST).prestige = VictoryManager.WESTERN_PRESTIGE_REQUIRED + 100
	_turn(gs, PrayingAI.new())
	assert_eq(pm.active_grace(gs, _religion(gs, WEST)), STRENGTH)
	var events: Array = gs.turn_events.filter(func(e: Dictionary) -> bool: return e["kind"] == "grace_granted")
	assert_eq(events.size(), 1)
	assert_eq([events[0]["from_id"], events[0]["to_id"], events[0]["third_id"]], [SLAVS, ISLAM, STRENGTH])

# Wynik modlitwy gracza trafia do podsumowania tury; modlitwy NPC nie.
func test_only_the_players_prayers_are_recorded() -> void:
	var gs := _state()
	var province := _own(gs, ISLAM)
	_strike(gs, province, FAMINE)
	var lost := province.disaster_losses
	var recorded := func() -> Array:
		return gs.turn_events.filter(func(e: Dictionary) -> bool: return e["kind"].begins_with("prayer_"))
	pm.pray_grace(gs, _religion(gs, SLAVS), HARVEST, _rng(true))
	assert_eq(recorded.call(), [])
	assert_true(pm.pray_rescue(gs, _religion(gs, ISLAM), province.id, _rng(true))["heard"])
	gs.advance_turn()
	pm.pray_grace(gs, _religion(gs, ISLAM), "", _rng(false))
	assert_eq(recorded.call().map(func(e: Dictionary) -> Array:
		return [e["kind"], e["from_id"], e["province_id"], e["amount"], e["third_id"]]), [
		["prayer_heard", ISLAM, province.id, roundi(lost * PrayerManager.RESTORE_LASTING_MONOTHEIST), FAMINE],
		["prayer_unheard", ISLAM, "", 0, HARVEST]])
	for kind: String in ["prayer_heard", "prayer_unheard"]:
		assert_has(TurnManager.PLAYER_TURN_KINDS, kind)

func test_the_rescued_do_not_pass_the_cap() -> void:
	var gs := _state()
	var religion := _religion(gs, ISLAM)
	var province := _own(gs, ISLAM)
	_strike(gs, province, FAMINE)
	var full := roundi(province.disaster_losses * PrayerManager.RESTORE_LASTING_MONOTHEIST)
	assert_eq(pm.restorable(religion, province), full)
	province.population = lm.population_cap(province) + 10
	assert_eq(pm.restorable(religion, province), 0)
	province.population = lm.population_cap(province) - 3
	assert_eq(pm.restorable(religion, province), 3)
	var result := pm.pray_rescue(gs, religion, province.id, _rng(true))
	assert_eq([result["restored"], province.population], [3, lm.population_cap(province)])

# Stałe ziarno: częstość wysłuchanych modlitw zgadza się z pokazaną szansą.
func test_prayers_are_heard_as_often_as_the_shown_chance() -> void:
	var gs := _state()
	var religion := _religion(gs, SLAVS)
	_own(gs, SLAVS).temple = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var heard := 0
	var shown := 0.0
	for i in 2000:
		religion.prestige = 300
		religion.last_prayer_turn = 0
		religion.harvest_grace_until = 0
		religion.unheard_prayers = 1
		shown = pm.chance(gs, religion)
		if pm.pray_grace(gs, religion, HARVEST, rng)["heard"]:
			heard += 1
	assert_between(shown, 0.6, 0.8)
	assert_almost_eq(heard / 2000.0, shown, 0.04)

func test_an_npc_rescue_happens_in_the_turn() -> void:
	var gs := _state()
	var religion := _religion(gs, SLAVS)
	var province := _own(gs, SLAVS)
	_strike(gs, province, PLAGUE)
	religion.unheard_prayers = 100	# szansa 100%
	_turn(gs, PrayingAI.new())
	assert_eq(province.disaster, "")
	assert_eq(religion.last_prayer_turn, gs.current_turn - 1)
