extends GutTest

# Miejsca dla ludzików: leżą tam, gdzie powinny, i nie zasłaniają miast.

func _town_box(id: String) -> Rect2:
	return Rect2(MapSpots.TOWN_ROOM.position + MapGeometry.shared().town(id), MapSpots.TOWN_ROOM.size)

func test_every_province_has_room_for_people_on_its_own_land() -> void:
	for id: String in MapGeometry.shared().province_ids():
		var spots := MapSpots.land(id)
		assert_between(spots.size(), MapSpots.MIN_SPOTS, MapSpots.MAX_SPOTS, id)
		for spot in spots:
			assert_eq(MapGeometry.shared().province_at(spot), id)
			assert_true(MapSpots.is_land(spot), "%s: %s to jezioro" % [id, spot])

func test_spots_keep_clear_of_towns_and_of_each_other() -> void:
	for id: String in MapGeometry.shared().province_ids():
		var spots := MapSpots.land(id)
		for i in spots.size():
			for town: String in MapGeometry.shared().province_ids():
				assert_false(_town_box(town).has_point(spots[i]), "%s zasłania %s" % [id, town])
			for j in i:
				assert_gte(spots[i].distance_to(spots[j]), MapSpots.SPOT_GAPS[-1], id)

func test_every_coastal_province_has_room_for_a_boat_at_sea() -> void:
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	for province: Province in graph.all_provinces():
		if province.terrain != "coast" or province.id == "nowogrod":	# Nowogród leży daleko od morza
			continue
		var at := MapSpots.sea(province.id)
		assert_ne(at, Vector2.INF, province.id)
		for side: float in [-1.0, 0.0, 1.0]:	# także na końcach trasy łodzi
			assert_false(MapSpots.is_land(at + Vector2(side * MapSpots.BOAT_RANGE, 0)), province.id)

func test_only_neighbors_on_land_share_a_border() -> void:
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	var routes := MapGeometry.shared().routes
	var ids: Array = MapGeometry.shared().province_ids()
	for a: String in ids:
		for b: String in ids:
			if a >= b:
				continue
			var by_sea: bool = routes.has([a, b]) or routes.has([b, a])
			assert_eq(not MapSpots.border(a, b).is_empty(), graph.are_neighbors(a, b) and not by_sea, "%s – %s" % [a, b])
	assert_eq(MapSpots.border("lewant", "mezopotamia"), MapSpots.border("mezopotamia", "lewant"))

func test_the_front_lies_on_the_border_away_from_towns() -> void:
	var at := MapSpots.front("mezopotamia", "lewant")
	assert_true(MapSpots.border("mezopotamia", "lewant").has(at))
	assert_false(_town_box("lewant").has_point(at) or _town_box("mezopotamia").has_point(at))
	assert_eq(MapSpots.front("rzym", "karthago"), Vector2.INF)
	for a: String in MapGeometry.shared().province_ids():
		for b: String in MapGeometry.shared().province_ids():
			if a < b and not MapSpots.border(a, b).is_empty():
				assert_true(MapSpots.is_land(MapSpots.front(a, b)), "%s – %s: bitwa na wodzie" % [a, b])

func test_no_battle_covers_a_town() -> void:
	var ids: Array = MapGeometry.shared().province_ids()
	for a: String in ids:
		for b: String in ids:
			if a >= b or MapSpots.border(a, b).is_empty():
				continue
			var at := MapSpots.front(a, b)
			for town: String in ids:
				assert_false(_town_box(town).has_point(at), "%s – %s: bitwa zasłania %s" % [a, b, town])

func test_the_front_does_not_depend_on_the_order_of_provinces() -> void:
	var battles: Array[Vector2] = [MapSpots.front("armenia", "lewant")]
	for a: String in MapGeometry.shared().province_ids():
		for b: String in MapGeometry.shared().province_ids():
			if a < b:
				assert_eq(MapSpots.front(a, b), MapSpots.front(b, a), "%s – %s" % [a, b])
				assert_eq(MapSpots.front(a, b, battles), MapSpots.front(b, a, battles), "%s – %s obok bitwy" % [a, b])

func test_the_front_moves_away_from_another_battle() -> void:
	var first := MapSpots.front("armenia", "lewant")
	var second := MapSpots.front("anatolia", "lewant", [first] as Array[Vector2])
	assert_true(MapSpots.border("anatolia", "lewant").has(second))
	assert_gt(second.distance_to(first), MapSpots.FRONT_TOWN_CAP)
