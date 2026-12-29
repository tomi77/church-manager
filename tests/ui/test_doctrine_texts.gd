extends GutTest

# Teksty o krańcach doktryny (spec 23, etap 9b). Liczby biorą się ze stałych DoctrineEffects.

const HIGH := DoctrineEffects.HIGH
const LOW := DoctrineEffects.LOW
const EDICT := DoctrineManager.EDICT_MAX_DELTA
const COUNCIL := DoctrineManager.COUNCIL_MAX_DELTA

func _percent(value: float) -> String:
	return "%d%%" % roundi(value * 100.0)

# Oś → fragmenty, które musi zawierać opis każdego z jej krańców.
func _numbers() -> Dictionary:
	return {
		"A": [_percent(DoctrineEffects.PRESSURE)],
		"B": [_percent(DoctrineEffects.DIPLOMACY_COST), _percent(DoctrineEffects.TENSION)],
		"C": [_percent(DoctrineEffects.TRUST), _percent(DoctrineEffects.ARMY)],
		"D": ["%d prestiżu" % DoctrineEffects.PRESTIGE, _percent(DoctrineEffects.WEARINESS)],
	}

func _change(value: float, direction: int, axis: String) -> String:
	return DoctrineTexts.change_line(axis, value,
		clampf(value + EDICT * direction, 0.0, 100.0), clampf(value + COUNCIL * direction, 0.0, 100.0))

func test_each_pole_names_its_gain_and_cost_with_the_constants() -> void:
	for axis: String in DoctrineActions.AXES:
		for value: float in [HIGH, LOW]:
			var line := DoctrineTexts.line(axis, value)
			assert_string_contains(line, "✓ Zysk: ")
			assert_string_contains(line, "✗ Koszt: ")
			for number: String in _numbers()[axis]:
				assert_string_contains(line, number)
				assert_string_contains(DoctrineTexts.limits(axis), number)

func test_each_pole_has_the_sign_of_the_engine() -> void:
	for row: Array in [["C", HIGH, "siła armii −%s" % _percent(DoctrineEffects.ARMY)],
			["C", LOW, "siła armii +%s" % _percent(DoctrineEffects.ARMY)],
			["D", HIGH, "+%d prestiżu" % DoctrineEffects.PRESTIGE],
			["D", LOW, "−%d prestiżu" % DoctrineEffects.PRESTIGE],
			["A", HIGH, "obca presja −"], ["A", LOW, "obca presja +"], ["A", HIGH, "słabsi"], ["A", LOW, "silniejsi"],
			["B", HIGH, "wzrost napięcia +"], ["B", LOW, "wzrost napięcia −"],
			["D", HIGH, "zmęczenie w Twoich wojnach +"], ["D", LOW, "zmęczenie w Twoich wojnach −"]]:
		assert_string_contains(DoctrineTexts.line(row[0], row[1]), row[2])

func test_the_middle_says_where_the_effects_start() -> void:
	for value: float in [HIGH - 1.0, 50.0, LOW + 1.0]:
		assert_eq(DoctrineTexts.line("A", value), "Bez skutków. Działają od %d i do %d." % [HIGH, LOW])

func test_limits_name_both_thresholds_and_poles() -> void:
	var limits := DoctrineTexts.limits("B")
	assert_string_contains(limits, "Od %d (Hierarchia)" % HIGH)
	assert_string_contains(limits, "Do %d (Równouprawnienie)" % LOW)

func test_edict_crossing_a_threshold() -> void:
	for row: Array in [[HIGH - 1.0, 1, HIGH], [LOW + 1.0, -1, LOW]]:
		var text := _change(row[0], row[1], "B")
		assert_string_starts_with(text, "Edykt i sobór przekroczą próg %d" % row[2])
		assert_string_contains(text, DoctrineTexts.line("B", row[2]))

func test_only_the_council_crosses_a_threshold() -> void:
	for row: Array in [[HIGH - EDICT - 1.0, 1, HIGH], [LOW + EDICT + 1.0, -1, LOW]]:
		var text := _change(row[0], row[1], "C")
		assert_string_starts_with(text, "Tylko sobór przekroczy próg %d" % row[2])
		assert_string_contains(text, DoctrineTexts.line("C", row[2]))

func test_neither_action_crosses_a_threshold() -> void:
	for row: Array in [[HIGH - COUNCIL - 1.0, 1], [LOW + COUNCIL + 1.0, -1], [HIGH, 1], [LOW, -1], [HIGH + COUNCIL, -1]]:
		assert_eq(_change(row[0], row[1], "A"), "Edykt i sobór nie przekroczą progu.", str(row))

func test_leaving_a_pole_names_what_is_lost_and_what_goes_away() -> void:
	for row: Array in [[HIGH, -1, "Edykt i sobór opuszczą"], [HIGH + EDICT, -1, "Tylko sobór opuści"],
			[LOW, 1, "Edykt i sobór opuszczą"], [LOW - EDICT, 1, "Tylko sobór opuści"]]:
		var pole := DoctrineEffects.pole(row[0])
		var text := _change(row[0], row[1], "D")
		assert_string_starts_with(text, row[2])
		assert_string_contains(text, "✗ Przepada: %s." % DoctrineTexts.gain("D", pole))
		assert_string_contains(text, "✓ Znika: %s." % DoctrineTexts.cost("D", pole))

func test_axis_value_shows_a_threshold_only_when_the_pole_works() -> void:
	for value: float in [34.96, 35.0, 35.04, 35.4, 64.5, 64.96, 65.0, 65.04]:
		var shown := float(DoctrineTexts.axis_value(value))
		assert_eq(DoctrineEffects.pole(shown), DoctrineEffects.pole(value), str(value))
	assert_eq(DoctrineTexts.axis_value(70.0), "70")
	assert_eq(DoctrineTexts.axis_value(35.4), "35.4")
