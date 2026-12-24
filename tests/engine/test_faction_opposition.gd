extends GutTest

# Spec 23 etap 2b: w religiach z prowincjami nie ma darmowego kierunku zmiany doktryny.
func _playable() -> Array[Religion]:
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	return ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph)

func test_every_axis_direction_is_opposed_by_some_faction() -> void:
	for religion: Religion in _playable():
		for axis: String in ["A", "B", "C", "D"]:
			for direction: int in [1, -1]:
				var opposed := false
				for faction: Faction in religion.factions:
					if faction.get_preference_for_axis(axis) == -direction:
						opposed = true
				assert_true(opposed, "%s: nikt nie sprzeciwia się %s%+d" % [religion.id, axis, direction])

func test_no_faction_wants_both_directions_of_an_axis() -> void:
	for religion: Religion in _playable():
		for faction: Faction in religion.factions:
			var seen: Array[String] = []
			for pref: Dictionary in faction.axis_preferences:
				assert_false(seen.has(pref["axis"]), "%s/%s: oś %s dwa razy" % [religion.id, faction.id, pref["axis"]])
				seen.append(pref["axis"])
