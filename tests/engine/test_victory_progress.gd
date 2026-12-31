extends GutTest

# Spec 23 etap 3c: odliczanie do zwycięstwa musi zgadzać się z faktyczną turą wygranej.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const EAST := "eastern_christianity"
const WEST := "western_christianity"

# Bez uczonych i nowych wojen: warunek trwa, dopóki test sam go nie złamie.
class QuietAI extends AIManager:
	func should_feast() -> bool:
		return false
	func should_pray_grace() -> bool:
		return false
	func should_strike_disaster() -> bool:
		return false
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func should_declare_war(_attacker: Religion, _defender: Religion, _state: Node) -> bool:
		return false
	func should_preach(_religion: Religion) -> bool:
		return false

func _game(player_id: String = "islam") -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	_level_prestige(gs)
	# Kultura pogan (etap 9e) nawraca też bez AI i zabierałaby ziemie dające warunek.
	for province: Province in gs.province_graph.all_provinces():
		province.protected_until = 1000
	return gs

# Równy, wysoki prestiż: hegemonia nie wyprzedzi badanego warunku.
func _level_prestige(gs: Node) -> void:
	for religion: Religion in gs.all_religions():
		religion.prestige = 1000

func _process_turn(gs: Node) -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(QuietAI.new())
	tm.process_turn(gs)

func _own(gs: Node, religion_id: String, province_id: String) -> void:
	gs.province_graph.get_province(province_id).owner = religion_id

func _own_half_of_the_map(gs: Node, religion_id: String) -> void:
	var provinces: Array = gs.province_graph.all_provinces()
	var needed := ceili(provinces.size() * VictoryManager.DOMINATION_PROVINCE_SHARE)
	for province: Province in provinces:
		if gs.province_graph.provinces_with_owner(religion_id).size() >= needed:
			return
		province.owner = religion_id

# Daje religii wymienione prowincje, a potem inne (bez świętych miejsc), aż ma ich `total`.
func _grant(gs: Node, religion_id: String, ids: Array, total: int) -> void:
	for id: String in ids:
		_own(gs, religion_id, id)
	for province: Province in gs.province_graph.all_provinces():
		if gs.province_graph.provinces_with_owner(religion_id).size() >= total:
			return
		if not province.is_holy_site and not province.id in VictoryManager.SLAVIC_SACRED_GROVES_IDS \
				and province.owner != religion_id:
			province.owner = religion_id

# baseline_axes idzie za osiami, żeby nowe osie nie podnosiły napięcia frakcji.
func _set_axes(religion: Religion, axes: Dictionary) -> void:
	religion.axes.merge(axes, true)
	religion.baseline_axes = religion.axes.duplicate()

func _entries(gs: Node) -> Array[Dictionary]:
	return VictoryManager.new().victory_progress_list(gs)

func _entry(gs: Node, religion_id: String, reason: String) -> Dictionary:
	for entry: Dictionary in _entries(gs):
		if entry["religion_id"] == religion_id and entry["reason"] == reason:
			return entry
	return {}

func _keys(entries: Array[Dictionary]) -> Array:
	return entries.map(func(entry: Dictionary) -> String:
		return "%s/%s/%d" % [entry["religion_id"], entry["reason"], entry["turns_left"]])

func test_every_counter_is_in_the_table() -> void:
	var gs := _game()
	VictoryManager.new().update_counters(gs)
	var in_state: Array = gs.victory_progress["islam"].keys()
	var in_table: Array = VictoryManager.VICTORY_COUNTERS.map(
		func(entry: Dictionary) -> String: return entry["counter"])
	in_state.sort()
	in_table.sort()
	assert_eq(in_table, in_state)

# Pełna lista 12 religii, bo tabela obejmuje też Hinduizm.
func test_table_matches_the_evaluators() -> void:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	gs.initialize("islam", ReligionLoader.load_from_file("res://data/religions_historical.json"),
		ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json"))
	var vm := VictoryManager.new()
	for entry: Dictionary in VictoryManager.VICTORY_COUNTERS:
		var reason: String = entry["reason"]
		var id: String = entry["religion_id"] if entry["religion_id"] != "" else WEST
		var religion: Religion = gs.get_religion(id)
		gs.victory_progress[id] = {entry["counter"]: entry["required"] - 1}
		assert_eq(vm.evaluate_unique_victory(religion, gs) + vm.evaluate_universal_victory(religion, gs), "", reason)
		gs.victory_progress[id] = {entry["counter"]: entry["required"]}
		assert_eq(vm.evaluate_unique_victory(religion, gs) + vm.evaluate_universal_victory(religion, gs), reason)
		gs.victory_progress.erase(id)
		assert_ne(vm.victory_rule(reason, gs), "", reason + ": opis warunku")

# Dosłowne teksty: pilnują liczb, znaków ≥/≤ i kolejności argumentów; zgodne z _condition_met.
func test_victory_rules_read_exactly() -> void:
	var gs := _game()
	var expected := {
		"domination": "co najmniej 50% wszystkich prowincji",
		"prestige_hegemony": "co najmniej 2-krotność prestiżu drugiej religii w rankingu (obu religiom dolicza się koszt ich świątyń)",
		"holy_land": "wszystkie własne święte miejsca i co najmniej %d cudze" % VictoryManager.HOLY_LAND_FOREIGN_SITES_REQUIRED,
		"zoroastrianism_renaissance": "Persepolis; razem co najmniej %d prowincji" % VictoryManager.ZOROASTRIANISM_PROVINCES_REQUIRED,
		"hindu_dharma": "liczba prowincji co najmniej %d" % VictoryManager.HINDU_PROVINCES_REQUIRED,
		"coptic_citadel": ("Aleksandria, Egipt, Abisynia; razem co najmniej %d prowincji; Transcendencja ≥%d; "
			+ "komplet frakcji, każda z napięciem <%d") % [VictoryManager.COPTIC_PROVINCES_REQUIRED,
			VictoryManager.COPTIC_AXIS_D_REQUIRED, VictoryManager.COPTIC_FACTION_TENSION_MAX],
		"arabian_submission": ("Mekka; Dogmatyzm ≥%d, Hierarchia ≥%d, Synkretyzm ≤%d, Transcendencja ≥%d; "
			+ "liczba frakcji co najmniej %d") % [VictoryManager.ARABIAN_AXIS_A_REQUIRED,
			VictoryManager.ARABIAN_AXIS_B_REQUIRED, VictoryManager.ARABIAN_AXIS_C_MAX,
			VictoryManager.ARABIAN_AXIS_D_REQUIRED, VictoryManager.ARABIAN_ACTIVE_FACTIONS_REQUIRED],
		"slavic_sacred_groves": ("Arkona, Gniezno, Morawy, Panonia, Gardariki, Nowogród, Kijów; razem co najmniej %d prowincji; "
			+ "Dogmatyzm ≤%d, Hierarchia ≤%d") % [VictoryManager.SLAVIC_PROVINCES_REQUIRED,
			VictoryManager.SLAVIC_AXIS_A_MAX, VictoryManager.SLAVIC_AXIS_B_MAX],
		# Przy czterech prowincjach inna końcówka: „4 prowincje”.
		"islam_caliphate": "Mekka, Jerozolima; razem co najmniej %d prowincje" % VictoryManager.ISLAM_PROVINCES_REQUIRED,
		"western_reformation": "Rzym; razem co najmniej %d prowincji; prestiż ≥%d" % [
			VictoryManager.WESTERN_PROVINCES_REQUIRED, VictoryManager.WESTERN_PRESTIGE_REQUIRED],
		"east_christianity_pentarchy": "Konstantynopol, Lewant, Jerozolima, Aleksandria, Rzym",
	}
	assert_eq(expected.size(), VictoryManager.VICTORY_COUNTERS.size())
	for counter: Dictionary in VictoryManager.VICTORY_COUNTERS:
		var reason: String = counter["reason"]
		assert_eq(VictoryManager.new().victory_rule(reason, gs), expected.get(reason, ""), reason)

# Karta religii na ekranie wyboru (spec 24c) obiecuje dokładnie to zwycięstwo, które sprawdza silnik.
func test_every_playable_religion_has_its_own_victory_with_a_rule() -> void:
	var gs := _game()
	var vm := VictoryManager.new()
	var playable := 0
	for religion: Religion in gs.all_religions():
		if religion.starting_provinces_snapshot.is_empty():
			continue
		playable += 1
		var reason: String = VictoryManager.UNIQUE_VICTORIES[religion.id]
		assert_eq(vm.victory_turns_required(reason), VictoryManager.UNIQUE_VICTORY_TURNS_REQUIRED, reason)
		for counter: Dictionary in VictoryManager.VICTORY_COUNTERS:
			if counter["reason"] == reason:
				gs.victory_progress[religion.id] = {counter["counter"]: counter["required"]}
		assert_eq(vm.evaluate_unique_victory(religion, gs), reason, religion.id)
		assert_ne(vm.victory_rule(reason, gs), "", religion.id)
	assert_eq(playable, VictoryManager.UNIQUE_VICTORIES.size())

func _prepare(gs: Node, reason: String) -> String:
	match reason:
		"domination":
			_own_half_of_the_map(gs, WEST)
			return WEST
		"prestige_hegemony":
			gs.get_religion(EAST).prestige = 100000
			return EAST
		"holy_land":
			# Zoroastryzm: za mało prowincji na własne zwycięstwo, więc nie wyprzedzi świętych miejsc.
			for id: String in ["mekka", "jerozolima", "konstantynopol"].slice(0, VictoryManager.HOLY_LAND_FOREIGN_SITES_REQUIRED):
				_own(gs, "zoroastrianism", id)
			return "zoroastrianism"
		"zoroastrianism_renaissance":
			_grant(gs, "zoroastrianism", [VictoryManager.ZOROASTRIANISM_PERSEPOLIS_ID],
				VictoryManager.ZOROASTRIANISM_PROVINCES_REQUIRED)
			return "zoroastrianism"
		"islam_caliphate":
			_grant(gs, "islam", [VictoryManager.ISLAM_MEKKA_ID, VictoryManager.ISLAM_JERUSALEM_ID],
				VictoryManager.ISLAM_PROVINCES_REQUIRED)
			return "islam"
		"western_reformation":
			_grant(gs, WEST, [VictoryManager.WESTERN_ROME_ID], VictoryManager.WESTERN_PROVINCES_REQUIRED)
			return WEST
		"east_christianity_pentarchy":
			_grant(gs, EAST, VictoryManager.EAST_CHRISTIANITY_IDS, VictoryManager.EAST_CHRISTIANITY_IDS.size())
			return EAST
		"coptic_citadel":
			var copts: Religion = gs.get_religion("coptic_christianity")
			_grant(gs, copts.id, VictoryManager.COPTIC_CITADEL_IDS, VictoryManager.COPTIC_PROVINCES_REQUIRED)
			_set_axes(copts, {"D": VictoryManager.COPTIC_AXIS_D_REQUIRED})
			return copts.id
		"arabian_submission":
			var arabs: Religion = gs.get_religion("arabian_paganism")
			_set_axes(arabs, {
				"A": VictoryManager.ARABIAN_AXIS_A_REQUIRED, "B": VictoryManager.ARABIAN_AXIS_B_REQUIRED,
				"C": VictoryManager.ARABIAN_AXIS_C_MAX, "D": VictoryManager.ARABIAN_AXIS_D_REQUIRED})
			return arabs.id
		"slavic_sacred_groves":
			_grant(gs, "slavic_paganism", VictoryManager.SLAVIC_SACRED_GROVES_IDS, VictoryManager.SLAVIC_PROVINCES_REQUIRED)
			return "slavic_paganism"
	return ""

# Pełne tury dla każdego licznika religii obecnych w grze.
func test_countdown_matches_the_real_winning_turn() -> void:
	for counter: Dictionary in VictoryManager.VICTORY_COUNTERS:
		var reason: String = counter["reason"]
		if reason == "hindu_dharma":
			continue	# Hinduizmu nie ma w grze
		var gs := _game()
		var id := _prepare(gs, reason)
		_process_turn(gs)
		var entry := _entry(gs, id, reason)
		assert_eq(entry.get("turns", -1), 1, reason)
		var left: int = entry.get("turns_left", 0)
		assert_eq(left, counter["required"] - 1, reason)
		var predicted: int = gs.current_turn + left
		for i in range(1, left):
			_process_turn(gs)
			assert_null(gs.game_outcome, "%s: za wcześnie, tura %d" % [reason, gs.current_turn])
			assert_eq(_entry(gs, id, reason).get("turns_left", -1), left - i, reason)
		_process_turn(gs)
		assert_not_null(gs.game_outcome, reason)
		if gs.game_outcome != null:
			assert_eq(gs.game_outcome.winner_id, id, reason)
			assert_eq(gs.game_outcome.reason, reason)
			assert_eq(gs.game_outcome.end_turn, predicted, reason)

func test_many_counters_are_sorted_like_the_real_winner() -> void:
	var gs := _game()
	# Warunki muszą być spełnione naprawdę, bo niespełnione lista stawia na końcu.
	var slav_lands: Array = VictoryManager.SLAVIC_SACRED_GROVES_IDS + ["armenia", "anatolia", "tracja", "lewant"]
	for province: Province in gs.province_graph.all_provinces():
		province.owner = "slavic_paganism" if province.id in slav_lands else "islam"
	_own(gs, "arabian_paganism", VictoryManager.ARABIAN_MEKKA_ID)
	_set_axes(gs.get_religion("arabian_paganism"), {
		"A": VictoryManager.ARABIAN_AXIS_A_REQUIRED, "B": VictoryManager.ARABIAN_AXIS_B_REQUIRED,
		"C": VictoryManager.ARABIAN_AXIS_C_MAX, "D": VictoryManager.ARABIAN_AXIS_D_REQUIRED})
	gs.get_religion(EAST).prestige = 100000
	gs.victory_progress = {
		"arabian_paganism": {"arabian_submission_turns": VictoryManager.UNIQUE_VICTORY_TURNS_REQUIRED - 5},
		EAST: {"prestige_hegemony_turns": VictoryManager.PRESTIGE_HEGEMONY_TURNS_REQUIRED - 3, "holy_land_turns": 0},
		"slavic_paganism": {"slavic_sacred_groves_turns": VictoryManager.UNIQUE_VICTORY_TURNS_REQUIRED - 2},
		"islam": {"domination_turns": VictoryManager.DOMINATION_TURNS_REQUIRED - 2},
	}
	assert_eq(_keys(_entries(gs)), ["islam/domination/2", "slavic_paganism/slavic_sacred_groves/2",
		EAST + "/prestige_hegemony/3", "arabian_paganism/arabian_submission/5"])
	for province: Province in gs.province_graph.all_provinces():
		province.owner = "zoroastrianism"
	gs.get_religion(EAST).prestige = 1000
	gs.get_religion("zoroastrianism").prestige = 100000
	gs.victory_progress = {"zoroastrianism": {
		"holy_land_turns": VictoryManager.HOLY_LAND_TURNS_REQUIRED - 1,
		"prestige_hegemony_turns": VictoryManager.PRESTIGE_HEGEMONY_TURNS_REQUIRED - 1,
		"domination_turns": VictoryManager.DOMINATION_TURNS_REQUIRED - 1,
		"zoroastrianism_renaissance_turns": VictoryManager.UNIQUE_VICTORY_TURNS_REQUIRED - 1}}
	assert_eq(_keys(_entries(gs)), ["zoroastrianism/zoroastrianism_renaissance/1", "zoroastrianism/domination/1",
		"zoroastrianism/prestige_hegemony/1", "zoroastrianism/holy_land/1"])
	# Prawdziwa tura potwierdza, że wygrywa pierwszy z listy.
	_process_turn(gs)
	assert_not_null(gs.game_outcome)
	if gs.game_outcome != null:
		assert_eq(gs.game_outcome.winner_id, "zoroastrianism")
		assert_eq(gs.game_outcome.reason, "zoroastrianism_renaissance")

func test_losing_the_condition_removes_the_entry() -> void:
	var gs := _game()
	var id := _prepare(gs, "holy_land")
	_process_turn(gs)
	_process_turn(gs)
	assert_eq(_entry(gs, id, "holy_land").get("turns", -1), 2)
	_break(gs, id, "holy_land")
	_process_turn(gs)
	assert_eq(_entry(gs, id, "holy_land"), {})

# Łamie warunek ustawiony w _prepare; osie z zapasem na dryf w process_turn.
func _break(gs: Node, id: String, reason: String) -> void:
	var religion: Religion = gs.get_religion(id)
	match reason:
		"domination":
			_own(gs, EAST, "rzym")
		"prestige_hegemony":
			religion.prestige = 1000
		"holy_land":
			_own(gs, EAST, "mekka")
		"zoroastrianism_renaissance":
			_own(gs, "islam", VictoryManager.ZOROASTRIANISM_PERSEPOLIS_ID)
		"islam_caliphate":
			_own(gs, EAST, VictoryManager.ISLAM_MEKKA_ID)
		"western_reformation":
			_own(gs, EAST, VictoryManager.WESTERN_ROME_ID)
		"east_christianity_pentarchy":
			_own(gs, "islam", "lewant")
		"coptic_citadel":
			_set_axes(religion, {"D": VictoryManager.COPTIC_AXIS_D_REQUIRED - 5.0})
		"arabian_submission":
			_set_axes(religion, {"A": VictoryManager.ARABIAN_AXIS_A_REQUIRED - 5.0})
		"slavic_sacred_groves":
			_set_axes(religion, {"A": VictoryManager.SLAVIC_AXIS_A_MAX + 5.0})

# Nagłówek odświeża się po akcjach gracza, a licznik zmienia dopiero process_turn.
func test_condition_broken_during_the_turn_marks_the_entry_at_once() -> void:
	for counter: Dictionary in VictoryManager.VICTORY_COUNTERS:
		var reason: String = counter["reason"]
		if reason == "hindu_dharma":
			continue
		var gs := _game()
		var id := _prepare(gs, reason)
		_process_turn(gs)
		assert_eq(_entry(gs, id, reason).get("turns", -1), 1, reason)
		assert_true(_entry(gs, id, reason).get("condition_met", false), reason)
		var left: int = _entry(gs, id, reason).get("turns_left", -1)
		_break(gs, id, reason)
		var entry := _entry(gs, id, reason)
		assert_false(entry.get("condition_met", true), reason)
		assert_eq(entry.get("turns_left", -1), left, reason + ": liczba tur przy odzyskaniu warunku")
		assert_eq(gs.victory_progress[id][counter["counter"]], 1, reason + ": lista nie rusza licznika")
		_process_turn(gs)
		assert_eq(gs.victory_progress[id][counter["counter"]], 0, reason)
		assert_eq(_entry(gs, id, reason), {}, reason)

# Warunek złamany tłumieniem frakcji wraca dzięki świętym miejscom przed sprawdzeniem zwycięstw.
func test_condition_restored_by_the_turn_wins_from_an_unmet_entry() -> void:
	var gs := _game(EAST)
	for religion: Religion in gs.all_religions():
		religion.prestige = 0
	var east: Religion = gs.get_religion(EAST)
	east.prestige = 605
	gs.get_religion("islam").prestige = 300
	gs.get_religion("islam").axes["D"] = 50.0	# Transcendencja też daje prestiż
	# Islam bez świętych miejsc: jego prestiż, a więc i próg 600, zostaje w miejscu.
	for province: Province in gs.province_graph.provinces_with_owner("islam"):
		if province.is_holy_site:
			province.owner = "zoroastrianism"
	gs.victory_progress = {EAST: {"prestige_hegemony_turns": VictoryManager.PRESTIGE_HEGEMONY_TURNS_REQUIRED - 1}}
	assert_true(_entry(gs, EAST, "prestige_hegemony").get("condition_met", false))
	assert_true(SchismManager.new().respond_stlumienie(east.factions[0], east))
	var entry := _entry(gs, EAST, "prestige_hegemony")
	assert_false(entry.get("condition_met", true))
	assert_eq(entry.get("turns_left", -1), 1)
	_process_turn(gs)
	assert_not_null(gs.game_outcome)
	if gs.game_outcome != null:
		assert_eq(gs.game_outcome.winner_id, EAST)
		assert_eq(gs.game_outcome.reason, "prestige_hegemony")

func test_met_entries_come_before_unmet_ones() -> void:
	var gs := _hegemon(5)
	gs.victory_progress[WEST] = {"holy_land_turns": VictoryManager.HOLY_LAND_TURNS_REQUIRED - 1}
	assert_eq(_keys(_entries(gs)), [EAST + "/prestige_hegemony/5", WEST + "/holy_land/1"])
	assert_false(_entries(gs)[-1].get("condition_met", true))

func test_list_is_read_only() -> void:
	var gs := _game()
	var id := _prepare(gs, "slavic_sacred_groves")
	gs.victory_progress = {id: {"slavic_sacred_groves_turns": 5}}
	var victory_before: Dictionary = gs.victory_progress.duplicate(true)
	var defeat_before: Dictionary = gs.defeat_progress.duplicate(true)
	assert_eq(_entry(gs, id, "slavic_sacred_groves").get("turns", -1), 5)
	assert_eq(gs.victory_progress, victory_before)
	assert_eq(gs.defeat_progress, defeat_before)

func _hegemon(left: int, player_id: String = "islam") -> Node:
	var gs := _game(player_id)
	gs.get_religion(EAST).prestige = 100000
	gs.victory_progress = {EAST: {"prestige_hegemony_turns": VictoryManager.PRESTIGE_HEGEMONY_TURNS_REQUIRED - left}}
	return gs

# Przy równości wygrana jest sprawdzana przed porażką.
func test_religion_defeated_before_winning_is_skipped() -> void:
	for left: int in [3, 4]:
		var gs := _hegemon(left)
		for province: Province in gs.province_graph.provinces_with_owner(EAST):
			province.owner = "islam"
		gs.defeat_progress = {EAST: {"zero_provinces_turns": VictoryManager.ELIMINATION_TURNS_REQUIRED - 3}}
		assert_eq(_entry(gs, EAST, "prestige_hegemony").is_empty(), left == 4)
		for i in 3:
			_process_turn(gs)
		if left == 3:
			assert_not_null(gs.game_outcome)
			if gs.game_outcome != null:
				assert_eq(gs.game_outcome.winner_id, EAST)
		else:
			assert_null(gs.game_outcome)
			assert_eq(gs.get_religion(EAST).defeated_reason, "elimination")

	# Wasalstwo grozi tylko graczowi: NPC wychodzi z niego wcześniej.
	var vassal := _hegemon(4, EAST)
	vassal.get_religion(EAST).suzerain_id = WEST
	vassal.defeat_progress = {EAST: {"vassalage_turns": VictoryManager.VASSAL_DEFEAT_TURNS_REQUIRED - 3}}
	assert_eq(_entries(vassal).size(), 0, "wasalstwo")

	var split := _hegemon(4)
	for faction: Faction in split.get_religion(EAST).factions:
		faction.tension = SchismManager.PHASE3_THRESHOLD
	assert_eq(_entries(split).size(), 1, "schizma totalna zwykle się rozładowuje, wpis zostaje")

	# Stary licznik porażki bez spełnionego warunku nie ukrywa wygranej.
	var safe := _hegemon(4)
	safe.defeat_progress = {EAST: {"zero_provinces_turns": VictoryManager.ELIMINATION_TURNS_REQUIRED - 1}}
	assert_eq(_entries(safe).size(), 1, "odzyskana prowincja")

# Liczniki pokonanej religii zamierają zamiast się wyzerować.
func test_defeated_religion_is_skipped() -> void:
	var gs := _game()
	gs.get_religion(EAST).prestige = 100000
	gs.victory_progress = {EAST: {"prestige_hegemony_turns": 7}}
	assert_eq(_entries(gs).size(), 1)
	gs.get_religion(EAST).defeated_at_turn = 1
	assert_eq(_entries(gs).size(), 0)

# Dominacja trwa 3 tury, ale religia ze schizmy nie wygra przed końcem okresu łaski.
func test_schism_grace_delays_the_countdown() -> void:
	var gs := _game()
	var east: Religion = gs.get_religion(EAST)
	var faction: Faction = east.get_faction("cesarze_teologowie")
	faction.influence = 0.4
	var child := SchismManager.new().trigger_schism(faction, east, gs)
	_level_prestige(gs)
	_own_half_of_the_map(gs, child.id)
	var win_turn: int = child.birth_turn + VictoryManager.SCHISM_GRACE_TURNS
	while gs.current_turn < win_turn - 1:
		_process_turn(gs)
		assert_null(gs.game_outcome, "tura %d" % gs.current_turn)
		var entry := _entry(gs, child.id, "domination")
		assert_eq(entry.get("turns_left", -1), win_turn - gs.current_turn)
		assert_lte(entry.get("turns", 99), VictoryManager.DOMINATION_TURNS_REQUIRED, "nie pokazujemy 9/3")
	assert_true(_entry(gs, child.id, "domination").get("in_grace", false))
	_process_turn(gs)
	assert_not_null(gs.game_outcome)
	if gs.game_outcome != null:
		assert_eq(gs.game_outcome.winner_id, child.id)
		assert_eq(gs.game_outcome.end_turn, win_turn)

func test_countdown_past_the_turn_limit_is_not_shown() -> void:
	var gs := _game()
	gs.current_turn = VictoryManager.TURN_LIMIT - 5
	gs.get_religion(EAST).prestige = 100000
	gs.victory_progress = {EAST: {"prestige_hegemony_turns": VictoryManager.PRESTIGE_HEGEMONY_TURNS_REQUIRED - 5}}
	assert_eq(_keys(_entries(gs)), [EAST + "/prestige_hegemony/5"])
	gs.victory_progress = {EAST: {"prestige_hegemony_turns": VictoryManager.PRESTIGE_HEGEMONY_TURNS_REQUIRED - 6}}
	assert_eq(_entries(gs).size(), 0)

# Wygrana dokładnie w ostatniej turze wyprzedza limit tur.
func test_countdown_ending_on_the_turn_limit_is_won_by_hegemony() -> void:
	var gs := _hegemon(3)
	gs.current_turn = VictoryManager.TURN_LIMIT - 3
	assert_eq(_keys(_entries(gs)), [EAST + "/prestige_hegemony/3"])
	for i in 2:
		_process_turn(gs)
		assert_null(gs.game_outcome, "tura %d" % gs.current_turn)
	_process_turn(gs)
	assert_not_null(gs.game_outcome)
	if gs.game_outcome != null:
		assert_eq(gs.game_outcome.winner_id, EAST)
		assert_eq(gs.game_outcome.reason, "prestige_hegemony")
		assert_eq(gs.game_outcome.end_turn, VictoryManager.TURN_LIMIT)

# Licznik trwa dłużej niż okres łaski, więc łaska niczego nie opóźnia.
func test_grace_shorter_than_the_counter_is_not_reported() -> void:
	var gs := _game()
	var east: Religion = gs.get_religion(EAST)
	var faction: Faction = east.get_faction("cesarze_teologowie")
	faction.influence = 0.4
	var child := SchismManager.new().trigger_schism(faction, east, gs)
	_level_prestige(gs)
	child.prestige = 100000
	gs.current_turn = child.birth_turn + 5
	var grace_left: int = child.birth_turn + VictoryManager.SCHISM_GRACE_TURNS - gs.current_turn
	gs.victory_progress = {child.id: {"prestige_hegemony_turns": 1}}
	var entry := _entry(gs, child.id, "prestige_hegemony")
	var left := VictoryManager.PRESTIGE_HEGEMONY_TURNS_REQUIRED - 1
	assert_gt(grace_left, 0, "religia wciąż w okresie łaski")
	assert_gt(left, grace_left, "licznik trwa dłużej niż łaska")
	assert_eq(entry.get("turns_left", -1), left)
	assert_false(entry.get("in_grace", true))

# Wygrana i porażka przez wasalstwo w tej samej turze: wpis zostaje.
func test_vassal_tie_keeps_the_entry() -> void:
	var gs := _hegemon(3, EAST)
	gs.get_religion(EAST).suzerain_id = WEST
	gs.defeat_progress = {EAST: {"vassalage_turns": VictoryManager.VASSAL_DEFEAT_TURNS_REQUIRED - 3}}
	assert_eq(_keys(_entries(gs)), [EAST + "/prestige_hegemony/3"])

# NPC wypowiada zwierzchnictwo przed porażką, więc jego późniejsza wygrana jest prawdziwym zagrożeniem.
func test_vassalage_hides_a_later_win_only_for_the_player() -> void:
	for player_id: String in ["islam", "slavic_paganism"]:
		var gs := _game(player_id)
		var id := "slavic_paganism"
		gs.get_religion(id).suzerain_id = EAST
		gs.victory_progress = {id: {"holy_land_turns": 1}}
		gs.defeat_progress = {id: {"vassalage_turns": 4}}
		assert_eq(_entry(gs, id, "holy_land").is_empty(), player_id == id, "gracz %s" % player_id)

func test_nothing_is_listed_after_the_game_ends() -> void:
	var gs := _game()
	gs.get_religion(EAST).prestige = 100000
	gs.victory_progress = {EAST: {"prestige_hegemony_turns": 7}}
	assert_eq(_entries(gs).size(), 1)
	gs.game_outcome = GameOutcome.new()
	assert_eq(_entries(gs).size(), 0)
