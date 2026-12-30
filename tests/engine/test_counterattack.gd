extends GutTest

# Spec 23 etap 7a: w wojnie uderzają obie strony, według tych samych reguł.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const SLAVS := "slavic_paganism"
const EAST := "eastern_christianity"

var wm := WarManager.new()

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

func _state(player_id: String = SLAVS) -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	autofree(gs)
	return gs

# Słowianie napadli na Bizancjum; graniczą przez Trację (Bizancjum) oraz Panonię i Kijów (Słowianie).
func _war(gs: Node, attacker_id: String = SLAVS, defender_id: String = EAST) -> War:
	var war := War.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	war.state = "BATTLING"
	gs.active_wars.append(war)
	return war

# Uderzenie o znanym wyniku: na czas bitwy jedna ze stron ma przygniatającą przewagę.
func _strike(war: War, striker_id: String, province_id: String, gs: Node, wins: bool = true) -> Dictionary:
	var strong: Religion = gs.get_religion(striker_id if wins else war.other_side(striker_id))
	var prestige := strong.prestige
	strong.prestige = 100000000
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var result := wm.attack_province(war, striker_id, province_id, gs, rng)
	strong.prestige = prestige
	return result

func _rest(gs: Node) -> void:
	for i in WarManager.OCCUPATION_TURNS:
		gs.advance_turn()

func test_the_defender_strikes_across_the_border() -> void:
	var gs := _state()
	var war := _war(gs)
	assert_eq(wm.attackable_provinces(war, EAST, gs), ["panonia", "kijow"] as Array[String])
	assert_eq(wm.attack_block_reason(war, EAST, "arkona", gs), "not_adjacent")
	assert_eq(wm.attack_block_reason(war, EAST, "tracja", gs), "invalid_target", "własna, ale nie okupowana")
	assert_true(_strike(war, EAST, "panonia", gs)["victory"])
	assert_eq(gs.province_graph.get_province("panonia").owner, SLAVS, "okupacja nie zmienia właściciela")
	assert_eq(wm.occupier_id(war, gs), EAST)
	assert_eq(wm.occupied_provinces(war, gs), ["panonia"] as Array[String])

func test_a_religion_outside_the_war_cannot_strike() -> void:
	var gs := _state()
	assert_eq(wm.attack_block_reason(_war(gs), "islam", "tracja", gs), "invalid_target")

func test_each_side_has_its_own_strike_in_a_turn() -> void:
	var gs := _state()
	var war := _war(gs)
	assert_eq(_strike(war, SLAVS, "tracja", gs, false)["error"], "")
	assert_eq(wm.attack_block_reason(war, SLAVS, "tracja", gs), "used")
	assert_eq(_strike(war, EAST, "panonia", gs, false)["error"], "")
	assert_eq(wm.attack_block_reason(war, EAST, "panonia", gs), "used")
	gs.advance_turn()
	assert_eq(wm.attack_block_reason(war, SLAVS, "tracja", gs), "")
	assert_eq(wm.attack_block_reason(war, EAST, "panonia", gs), "")

func test_battles_are_counted_for_the_side_that_won_them() -> void:
	var gs := _state()
	var war := _war(gs)
	_strike(war, SLAVS, "tracja", gs, false)
	_strike(war, EAST, "panonia", gs, false)
	assert_eq([war.battles_won, war.battles_lost], [1, 1], "odparcie uderzenia to wygrana bitwa")
	gs.advance_turn()
	_strike(war, EAST, "panonia", gs)
	assert_eq([war.battles_won, war.battles_lost], [1, 2])

func test_the_winner_rests_while_the_other_side_may_strike() -> void:
	var gs := _state()
	var war := _war(gs)
	_strike(war, SLAVS, "tracja", gs)
	assert_eq(wm.attack_block_reason(war, EAST, "tracja", gs), "", "druga strona nie czeka")
	for i in WarManager.OCCUPATION_TURNS:
		assert_eq(wm.attack_block_reason(war, SLAVS, "tracja", gs), "resting", "tura %d" % i)
		gs.advance_turn()
	assert_ne(wm.attack_block_reason(war, SLAVS, "tracja", gs), "resting")

func test_a_repelled_strike_rests_nobody() -> void:
	var gs := _state()
	var war := _war(gs)
	_strike(war, SLAVS, "tracja", gs, false)
	assert_eq(war.resting_until, {})

func test_own_land_comes_first() -> void:
	var gs := _state()
	var war := _war(gs)
	_strike(war, SLAVS, "tracja", gs)
	assert_eq(wm.attack_block_reason(war, EAST, "panonia", gs), "own_land_first")
	assert_eq(wm.attackable_provinces(war, EAST, gs), ["tracja"] as Array[String])
	assert_true(_strike(war, EAST, "tracja", gs)["victory"])
	assert_eq(wm.occupier_id(war, gs), "")
	assert_eq(wm.attack_block_reason(war, EAST, "tracja", gs), "resting", "odbicie to też wygrana")
	_rest(gs)
	assert_eq(wm.attackable_provinces(war, EAST, gs), ["panonia", "kijow"] as Array[String])

func test_the_attacker_also_recaptures_first() -> void:
	var gs := _state()
	var war := _war(gs)
	_strike(war, EAST, "panonia", gs)
	assert_eq(wm.attack_block_reason(war, SLAVS, "tracja", gs), "own_land_first")
	assert_eq(wm.attackable_provinces(war, SLAVS, gs), ["panonia"] as Array[String])

func test_a_recapture_needs_no_border() -> void:
	var gs := _state()
	var war := _war(gs)
	war.contested_provinces = ["konstantynopol"]
	gs.province_graph.get_province("tracja").owner = "islam"
	assert_false(wm.shares_border(SLAVS, EAST, gs))
	assert_eq(wm.attackable_provinces(war, EAST, gs), ["konstantynopol"] as Array[String])

func test_own_land_occupied_in_another_war_does_not_matter() -> void:
	var gs := _state()
	var war := _war(gs)
	var other := _war(gs, "islam", EAST)
	other.contested_provinces = ["lewant"]
	assert_eq(wm.attack_block_reason(war, EAST, "panonia", gs), "")
	assert_eq(wm.attack_block_reason(war, EAST, "lewant", gs), "invalid_target", "odbija się w tej wojnie, w której zajęto")
	assert_eq(wm.recapture_war(EAST, "lewant", gs), other)
	assert_null(wm.recapture_war(EAST, "tracja", gs))
	assert_null(wm.recapture_war("islam", "lewant", gs), "okupant nie odbija")

func test_recapture_picks_the_war_where_a_strike_is_possible() -> void:
	var gs := _state()
	var first := _war(gs)
	var second := _war(gs, "islam", EAST)
	first.contested_provinces = ["tracja"]
	second.contested_provinces = ["tracja"]
	assert_eq(wm.recapture_war(EAST, "tracja", gs), first)
	first.last_strike_turn[EAST] = gs.current_turn
	assert_eq(wm.recapture_war(EAST, "tracja", gs), second)
	second.last_strike_turn[EAST] = gs.current_turn
	assert_eq(wm.recapture_war(EAST, "tracja", gs), first, "powód blokady z pierwszej wojny")

# Prowincja może zmienić właściciela w trakcie wojny; stara okupacja nie może wtedy wrócić obok nowej.
func test_at_most_one_side_occupies_after_a_province_changes_hands() -> void:
	for way: String in ["schism", "conversion", "other_war"]:
		var gs := _state()
		var war := _war(gs)
		_strike(war, SLAVS, "tracja", gs)
		var tracja: Province = gs.province_graph.get_province("tracja")
		match way:
			"schism":
				var east: Religion = gs.get_religion(EAST)
				tracja.change_owner(SchismManager.new().trigger_schism(east.get_faction("patriarchowie"), east, gs).id)
			"conversion":
				tracja.change_owner(SLAVS)
			"other_war":
				var other := _war(gs, "islam", EAST)
				other.contested_provinces = ["tracja"]
				wm.conclude_peace(other, wm.annexation_terms(other, gs), gs)
				assert_eq(tracja.owner, "islam")
		gs.province_graph.get_province("gardariki").owner = EAST	# granica także bez Tracji
		assert_eq(wm.occupier_id(war, gs), "", way)
		assert_eq(wm.attack_block_reason(war, EAST, "panonia", gs), "", way + ": nie ma czego odbijać")
		assert_true(_strike(war, EAST, "panonia", gs)["victory"], way)
		tracja.change_owner(EAST)
		assert_eq(wm.provinces_occupied_by(war, SLAVS, gs), [] as Array[String], way + ": stara okupacja nie wraca")
		assert_eq(wm.occupier_id(war, gs), EAST, way)
		var panonia: Province = gs.province_graph.get_province("panonia")
		panonia.change_owner("islam")
		wm.drop_lost_occupations(war, gs)
		panonia.change_owner(SLAVS)
		assert_eq(wm.provinces_occupied_by(war, EAST, gs), [] as Array[String], way + ": zdobycz obrońcy nie wraca")

func test_at_most_one_side_occupies_in_a_long_war() -> void:
	var occupiers := {}
	for seed_value in range(1, 11):
		var gs := _state()
		var war := _war(gs)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		for turn in 300:
			for side_id: String in [SLAVS, EAST]:
				var targets := wm.attackable_provinces(war, side_id, gs)
				if not targets.is_empty():
					wm.attack_province(war, side_id, targets[rng.randi_range(0, targets.size() - 1)], gs, rng)
				assert_true(war.contested_provinces.is_empty() or war.counter_provinces.is_empty(),
					"ziarno %d, tura %d" % [seed_value, turn])
				occupiers[wm.occupier_id(war, gs)] = true
			gs.advance_turn()
	assert_eq(occupiers.size(), 3, "okupowała każda ze stron i był czas bez okupacji")

# Premia terenu jest po stronie, która trzyma prowincję, niezależnie od tego, kto zaczął wojnę.
func test_terrain_helps_whoever_holds_the_province() -> void:
	var gs := _state()
	gs.province_graph.get_province("panonia").terrain = "mountains"
	gs.province_graph.get_province("tracja").terrain = "desert"
	var war := _war(gs)
	var panonia: Province = gs.province_graph.get_province("panonia")
	var tracja: Province = gs.province_graph.get_province("tracja")
	var east: Religion = gs.get_religion(EAST)
	var slavs: Religion = gs.get_religion(SLAVS)
	var east_base := wm.compute_army_strength(east, null, war, gs)
	var slavs_base := wm.compute_army_strength(slavs, null, war, gs)
	# [prowincja, okupujący napastnik, premia Słowian, premia Bizancjum]
	for row: Array in [[panonia, false, 1.15, 1.0], [tracja, false, 1.0, 1.10], [tracja, true, 1.10, 1.0]]:
		war.contested_provinces.assign(["tracja"] if row[1] else [])
		assert_almost_eq(wm.compute_army_strength(slavs, row[0], war, gs), slavs_base * row[2], 0.01, str(row))
		assert_almost_eq(wm.compute_army_strength(east, row[0], war, gs), east_base * row[3], 0.01, str(row))
	war.contested_provinces.clear()
	war.counter_provinces = ["panonia"]
	assert_almost_eq(wm.compute_army_strength(east, panonia, war, gs), east_base * 1.15, 0.01, "obrońca jako okupant")
	assert_almost_eq(wm.compute_army_strength(slavs, panonia, war, gs), slavs_base, 0.01, "właściciel odbija bez premii")

# Straty w bitwach (etap 9d-1) zapisuje każde uderzenie; tu chodzi o zmiany okupacji.
func _occupation_events(gs: Node) -> Array:
	return gs.turn_events.filter(func(e: Dictionary) -> bool: return e["kind"] != "battle_losses")

# from_id to strona, która straciła, to_id ta, która zyskała, także przy odbiciu.
func test_won_strikes_are_recorded_for_the_turn_summary() -> void:
	var gs := _state()
	var war := _war(gs)
	_strike(war, SLAVS, "tracja", gs, false)
	assert_eq(_occupation_events(gs), [], "odparte uderzenie niczego nie zmienia")
	gs.advance_turn()
	_strike(war, SLAVS, "tracja", gs)
	_strike(war, EAST, "tracja", gs)
	var seen: Array = _occupation_events(gs).map(func(e: Dictionary) -> Array:
		return [e["kind"], e["from_id"], e["to_id"], e["province_id"]])
	assert_eq(seen, [["occupied", EAST, SLAVS, "tracja"], ["recaptured", SLAVS, EAST, "tracja"]])
	# Wynik uderzenia w swojej turze gracz widzi od razu; podsumowanie dotyczy rozliczenia, a Bizancjum się w nim umacnia.
	_calm_turns().process_turn(gs)
	var kinds: Array = gs.turn_events.map(func(e: Dictionary) -> String: return e["kind"])
	assert_does_not_have(kinds, "occupied", "uderzenie z tury gracza")
	assert_does_not_have(kinds, "recaptured", "odbicie z tury gracza")
