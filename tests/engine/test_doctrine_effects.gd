extends GutTest

# Spec 23 etap 9b: krańce doktryny. Każdy ma korzyść i koszt, a środek jest neutralny.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const COPTS := "coptic_christianity"
const ARABS := "arabian_paganism"
const SLAVS := "slavic_paganism"

# [wartość osi, kraniec]: progi włącznie, obok nich nic się nie dzieje.
const AT_VALUES: Array = [[50.0, 0], [64.0, 0], [36.0, 0], [65.0, 1], [35.0, -1], [100.0, 1], [0.0, -1]]

var effects := DoctrineEffects.new()

# NPC niczego nie robią, więc w turze działają same reguły.
class QuietAI extends AIManager:
	func should_feast() -> bool:
		return false
	func should_pray_grace() -> bool:
		return false
	func choose_own_action(_state: Node, _religion: Religion, _only_owner_id: String = "") -> Dictionary:
		return {}
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func should_preach(_religion: Religion) -> bool:
		return false
	func should_react() -> bool:
		return false
	func choose_province_reaction(_religion: Religion, _pressure: float) -> String:
		return ""
	func should_interdict() -> bool:
		return false
	func should_call_coalition() -> bool:
		return false
	func should_start_diplomacy() -> bool:
		return false
	func should_break_alliance() -> bool:
		return false

# Islam to gracz; wszystkie osie w środku, prestiż po 100.
func _state() -> Node:
	var gs: Node = autofree(GameStateScript.new())
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("islam", ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in gs.all_religions():
		religion.axes = {"A": 50.0, "B": 50.0, "C": 50.0, "D": 50.0}
		religion.prestige = 100
	return gs

func _turn(gs: Node) -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(QuietAI.new())
	tm.process_turn(gs)

func _religion(axis: String, value: float) -> Religion:
	var religion := Religion.new()
	religion.axes = {"A": 50.0, "B": 50.0, "C": 50.0, "D": 50.0}
	religion.axes[axis] = value
	return religion

# === Same mnożniki ===

func test_thresholds_are_inclusive() -> void:
	assert_eq([DoctrineEffects.HIGH, DoctrineEffects.LOW], [65.0, 35.0])
	for row: Array in AT_VALUES:
		assert_eq(DoctrineEffects.pole(row[0]), row[1], str(row))

func test_every_effect_is_mirrored_and_neutral_in_the_middle() -> void:
	# [oś, mnożnik, zmiana przy górnym krańcu]
	var rows: Array = [
		["A", effects.incoming_pressure_factor, -DoctrineEffects.PRESSURE],
		["A", effects.preacher_factor, -DoctrineEffects.PRESSURE],
		["B", effects.diplomacy_cost_factor, -DoctrineEffects.DIPLOMACY_COST],
		["B", effects.tension_growth_factor, DoctrineEffects.TENSION],
		["C", effects.trust_factor, DoctrineEffects.TRUST],
		["C", effects.army_factor, -DoctrineEffects.ARMY],
		["D", effects.weariness_factor, DoctrineEffects.WEARINESS],
	]
	for row: Array in rows:
		var factor: Callable = row[1]
		for at: Array in AT_VALUES:
			assert_almost_eq(factor.call(_religion(row[0], at[0])), 1.0 + row[2] * at[1], 0.000001,
				"%s %s %s" % [row[0], factor.get_method(), at[0]])
	for at: Array in AT_VALUES:
		assert_eq(effects.prestige_per_turn(_religion("D", at[0])), DoctrineEffects.PRESTIGE * at[1], str(at))

# Inne osie nie włączają cudzego skutku.
func test_an_effect_follows_only_its_own_axis() -> void:
	for axis: String in ["B", "C", "D"]:
		assert_eq(effects.incoming_pressure_factor(_religion(axis, 100.0)), 1.0, axis)
	for axis: String in ["A", "B", "D"]:
		assert_eq(effects.army_factor(_religion(axis, 100.0)), 1.0, axis)

# === Obca presja ===

# Abisynia (Koptowie, Pamięć Pustyni) sąsiaduje tylko z Jemenem; tu dostaje go islam, bo poganie
# nie wysyłają kaznodziejów (etap 9e).
func _pressure_after_a_turn(owner_axis: float, source_axis: float, with_preachers: bool) -> float:
	var gs := _state()
	gs.province_graph.get_province("jemen").owner = "islam"
	var abyssinia: Province = gs.province_graph.get_province("abisynia")
	abyssinia.terrain = "plains"
	abyssinia.pressure.clear()
	gs.get_religion(COPTS).axes["A"] = owner_axis
	gs.get_religion("islam").axes["A"] = source_axis
	if with_preachers:
		assert_true(PreacherManager.new().dispatch(gs, "islam", "abisynia"))
	_turn(gs)
	return abyssinia.get_pressure("islam")

func test_dogmatism_of_both_sides_changes_foreign_pressure_in_a_turn() -> void:
	var neighbor := 2.0 * (1.0 - TraitManager.DESERT_PRESSURE_CUT)	# równina i Pamięć Pustyni
	var preachers := PreacherManager.PRESSURE_PER_TURN * (1.0 - TraitManager.DESERT_PRESSURE_CUT)
	for owner: Array in [[50.0, 0], [65.0, 1], [35.0, -1]]:
		var resistance: float = 1.0 - DoctrineEffects.PRESSURE * owner[1]
		# Doktryna sąsiada nie zmienia biernej presji, tylko kaznodziejów.
		assert_almost_eq(_pressure_after_a_turn(owner[0], 65.0, false), neighbor * resistance, 0.0001, str(owner))
		for source: Array in [[50.0, 0], [65.0, 1], [35.0, -1]]:
			assert_almost_eq(_pressure_after_a_turn(owner[0], source[0], true),
				neighbor * resistance + preachers * resistance * (1.0 - DoctrineEffects.PRESSURE * source[1]),
				0.0001, "%s %s" % [owner, source])

# === Napięcie frakcji ===

# Napięcie pierwszej frakcji Bizancjum (Cezaropapizm) po turze. Z `opposed` doktryna poszła wbrew frakcji.
func _tension_after_a_turn(hierarchy: float, opposed: bool) -> Array[float]:
	var gs := _state()
	var east: Religion = gs.get_religion(EAST)
	var faction: Faction = east.factions[0]
	faction.axis_preferences = [{"axis": "A", "direction": 1}]
	faction.tension = 40.0
	east.axes["B"] = hierarchy
	east.baseline_axes = east.axes.duplicate()
	if opposed:
		east.baseline_axes["A"] = 60.0
	var shift := east.opposed_shift(faction)
	_turn(gs)
	return [faction.tension - 40.0, minf(TurnManager.TENSION_MAX_GROWTH, shift * TurnManager.TENSION_PER_OPPOSED_POINT)]

func test_hierarchy_speeds_up_tension_growth_together_with_caesaropapism() -> void:
	for row: Array in [[50.0, 0], [65.0, 1], [35.0, -1]]:
		var result := _tension_after_a_turn(row[0], true)
		assert_gt(result[1], 0.0, "frakcja jest przeciwna")
		assert_almost_eq(result[0], result[1] * (1.0 - TraitManager.CAESAROPAPISM_TENSION_CUT)
				* (1.0 + DoctrineEffects.TENSION * row[1]), 0.0001, str(row))

func test_tension_decay_ignores_the_doctrine() -> void:
	for hierarchy: float in [50.0, 65.0, 35.0]:
		assert_almost_eq(_tension_after_a_turn(hierarchy, false)[0], -TurnManager.TENSION_DECAY, 0.0001, str(hierarchy))

# Edykt przekracza próg Hierarchii, więc prognoza musi liczyć już nowe tempo.
func test_the_shift_forecast_uses_the_hierarchy_after_the_change() -> void:
	for row: Array in [[60.0, 10.0], [70.0, -10.0], [40.0, -10.0], [30.0, 10.0]]:
		var gs := _state()
		var east: Religion = gs.get_religion(EAST)
		var faction: Faction = east.factions[0]
		faction.axis_preferences = [{"axis": "A", "direction": 1}]
		faction.tension = 40.0
		east.axes["B"] = row[0]
		east.baseline_axes = east.axes.duplicate()
		east.baseline_axes["A"] = 60.0
		var preview: Dictionary = DoctrineManager.new().preview_shift(east, "B", row[1])[0]
		east.shift_axis("B", row[1])
		assert_almost_eq(preview["per_turn"], TurnManager.next_tension(east, faction) - 40.0, 0.0001, str(row))

# === Zaufanie i koszt dyplomacji ===

func _relation(gs: Node) -> RelationState:
	var rel := DiplomacyManager.new().get_or_create_relation(gs, "islam", EAST)
	rel.theological_trust = 50.0
	return rel

func test_syncretism_changes_the_trust_from_missionaries_and_councils() -> void:
	var dm := DiplomacyManager.new()
	for row: Array in [[50.0, 0], [64.0, 0], [65.0, 1], [36.0, 0], [35.0, -1]]:
		var factor: float = 1.0 + DoctrineEffects.TRUST * row[1]
		var gs := _state()
		var rel := _relation(gs)
		gs.get_religion("islam").axes["C"] = row[0]
		assert_true(dm.send_missionaries(gs, "islam", EAST), str(row))
		assert_almost_eq(rel.theological_trust, 50.0 + DiplomacyManager.MISSIONARIES_TRUST_GAIN * factor, 0.0001, str(row))
		gs = _state()
		rel = _relation(gs)
		gs.get_religion("islam").axes["C"] = row[0]
		gs.get_religion("islam").axes["A"] = 40.0
		gs.get_religion(EAST).axes["A"] = 60.0
		gs.get_religion(EAST).axes["C"] = row[0]
		gs.player_religion_id = EAST	# o zgodzie partnera-gracza nie decydują reguły NPC
		assert_true(dm.ecumenical_council(gs, "islam", EAST, "A"), str(row))
		assert_almost_eq(rel.theological_trust, 50.0 + DiplomacyManager.COUNCIL_TRUST_GAIN * factor, 0.0001, str(row))

func test_hierarchy_changes_the_cost_of_diplomacy() -> void:
	var dm := DiplomacyManager.new()
	for row: Array in [[50.0, 0], [64.0, 0], [65.0, 1], [36.0, 0], [35.0, -1]]:
		var gs := _state()
		_relation(gs)
		var source: Religion = gs.get_religion("islam")
		source.axes["B"] = row[0]
		var cost := dm.action_cost(gs, DiplomacyManager.MISSIONARIES_PRESTIGE_COST, "islam", EAST)
		assert_eq(cost, roundi(DiplomacyManager.MISSIONARIES_PRESTIGE_COST
				* (1.0 - DoctrineEffects.DIPLOMACY_COST * row[1])), str(row))
		assert_true(dm.send_missionaries(gs, "islam", EAST))
		assert_eq(source.prestige, 100 - cost, "koszt pobrany: %s" % str(row))

# === Armia ===

func test_syncretism_changes_army_strength() -> void:
	var wm := WarManager.new()
	var gs := _state()
	var war := War.new()
	war.attacker_id = "islam"
	war.defender_id = EAST
	var islam: Religion = gs.get_religion("islam")
	var neutral := wm.compute_army_strength(islam, null, war, gs)
	# Pozostałe osie nie zmieniają już siły.
	for row: Array in [["C", 50.0, 0], ["C", 64.0, 0], ["C", 65.0, 1], ["C", 36.0, 0], ["C", 35.0, -1],
			["A", 100.0, 0], ["B", 100.0, 0], ["D", 100.0, 0], ["D", 0.0, 0]]:
		islam.axes = {"A": 50.0, "B": 50.0, "C": 50.0, "D": 50.0}
		islam.axes[row[0]] = row[1]
		assert_almost_eq(wm.compute_army_strength(islam, null, war, gs),
				neutral * (1.0 - DoctrineEffects.ARMY * row[2]), 0.001, str(row))

# === Zmęczenie wojną ===

func test_transcendence_changes_the_weariness_of_both_sides_but_not_of_supporters() -> void:
	for row: Array in [[65.0, 1, 35.0, -1], [35.0, -1, 65.0, 1], [64.0, 0, 36.0, 0]]:
		var gs := _state()
		var war := War.new()
		war.attacker_id = WEST
		war.defender_id = EAST
		war.casus_belli = WarManager.BORDER_DISPUTE_CB
		gs.active_wars.append(war)
		SupportManager.new().add(gs, war, SLAVS, EAST, true)
		gs.get_religion(WEST).axes["D"] = row[0]
		gs.get_religion(EAST).axes["D"] = row[2]
		gs.get_religion(SLAVS).axes["D"] = 100.0
		_turn(gs)
		assert_almost_eq(gs.get_religion(WEST).war_weariness,
				WarManager.WEARINESS_PER_TURN * (1.0 + DoctrineEffects.WEARINESS * row[1]), 0.0001, str(row))
		assert_almost_eq(gs.get_religion(EAST).war_weariness,
				WarManager.WEARINESS_PER_TURN * (1.0 + DoctrineEffects.WEARINESS * row[3]), 0.0001, str(row))
		assert_almost_eq(gs.get_religion(SLAVS).war_weariness, SupportManager.WEARINESS_PER_TURN, 0.0001, str(row))

func test_the_exhaustion_block_uses_the_same_weariness_per_turn() -> void:
	var wm := WarManager.new()
	for value: float in [50.0, 65.0, 35.0]:
		var religion := _religion("D", value)
		var limit := WarManager.WEARINESS_FORCED_PEACE - wm.weariness_per_turn(religion) * (WarManager.MOBILIZATION_TURNS + 1)
		religion.war_weariness = limit
		assert_true(wm.is_exhausted(religion), str(value))
		religion.war_weariness = limit - 0.1
		assert_false(wm.is_exhausted(religion), str(value))

# === Prestiż ===

# O ile zmienia się prestiż w turze przy tej Transcendencji w porównaniu ze środkiem.
func _prestige_after_a_turn(value: float, start: int, defeated: bool = false) -> int:
	var gs := _state()
	var slavs: Religion = gs.get_religion(SLAVS)
	slavs.axes["D"] = value
	slavs.prestige = start
	if defeated:
		slavs.defeated_at_turn = 1
	# Bez świętych miejsc Słowianie nie mają w pierwszej turze innego dochodu.
	for province: Province in gs.province_graph.all_provinces():
		province.is_holy_site = false
	_turn(gs)
	return slavs.prestige

func test_transcendence_gives_or_takes_prestige_each_turn() -> void:
	var neutral := _prestige_after_a_turn(50.0, 100)
	for row: Array in [[64.0, 0], [65.0, 1], [36.0, 0], [35.0, -1]]:
		assert_eq(_prestige_after_a_turn(row[0], 100), neutral + DoctrineEffects.PRESTIGE * row[1], str(row))

func test_prestige_does_not_fall_below_zero() -> void:
	assert_eq(_prestige_after_a_turn(50.0, 0), 0, "nie ma innego dochodu")
	assert_eq(_prestige_after_a_turn(35.0, 1), 0)

func test_a_defeated_religion_gets_no_prestige_from_transcendence() -> void:
	assert_eq(_prestige_after_a_turn(65.0, 100, true), _prestige_after_a_turn(50.0, 100, true))

# === Bez zmian ===

func test_action_and_casus_belli_thresholds_stay_as_they_were() -> void:
	assert_eq(WarManager.CB_AXIS_REQUIREMENTS["dzihad"], [{"axis": "C", "max": 25.0}, {"axis": "D", "min": 70.0}])
	assert_eq(WarManager.CB_AXIS_REQUIREMENTS["wojna_sprawiedliwa"], [{"axis": "B", "min": 60.0}, {"axis": "D", "max": 50.0}])
	assert_eq(DoctrineManager.AXIS_THRESHOLDS["B"][0]["min"], 75.0)
	assert_eq(DoctrineManager.AXIS_THRESHOLDS["C"][1]["max"], 25.0)
