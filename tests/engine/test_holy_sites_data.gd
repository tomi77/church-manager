extends GutTest

# Święte miejsce religii musi być oznaczone na mapie, inaczej nie daje prestiżu.
func test_every_holy_site_is_flagged_on_its_province() -> void:
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	for religion: Religion in ReligionLoader.load_from_file("res://data/religions_historical.json"):
		for site_id: String in religion.holy_sites:
			var province: Province = graph.get_province(site_id)
			if province != null:
				assert_true(province.is_holy_site, "%s: %s" % [religion.id, site_id])
