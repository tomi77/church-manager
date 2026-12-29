extends GutTest

func test_trait_info_has_entries_for_all_religions_in_the_game():
	var religions := ReligionLoader.with_provinces(ReligionLoader.load_from_file("res://data/religions_historical.json"),
		ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json"))
	assert_eq(religions.size(), UIConstants.TRAIT_INFO.size())
	for r: Religion in religions:
		assert_true(UIConstants.TRAIT_INFO.has(r.trait_id),
			"TRAIT_INFO missing entry for trait_id: " + r.trait_id)
		var info: Dictionary = UIConstants.TRAIT_INFO[r.trait_id]
		assert_ne(info.get("name", ""), "", r.trait_id + ": missing name")
		assert_ne(info.get("description", ""), "", r.trait_id + ": missing description")

func test_religion_colors_cover_all_historical_religions():
	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
	for r: Religion in religions:
		assert_true(UIConstants.RELIGION_COLORS.has(r.id),
			"RELIGION_COLORS missing entry for religion_id: " + r.id)

# Parity: hex w JSON (Religion.color) musi zgadzać się z Color w UIConstants.
# Dryf między JSON a stałą = artyści zmieniają w jednym miejscu, render w drugim.
func test_religion_colors_match_json_hex():
	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
	for r: Religion in religions:
		var json_hex: String = r.color.to_lower().trim_prefix("#")
		var const_hex: String = UIConstants.RELIGION_COLORS[r.id].to_html(false).to_lower()
		assert_eq(const_hex, json_hex, r.id + ": RELIGION_COLORS vs JSON color mismatch")
