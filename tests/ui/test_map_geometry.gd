extends GutTest

# Mapa i zasady mówią to samo: prowincje stykają się wtedy i tylko wtedy, gdy sąsiadują, poza szlakami morskimi.

const TOUCH_GROW := 0.8
const TOUCH_MIN_AREA := 5.0		# generator wymaga 6; różnica to zaokrąglenie współrzędnych w pliku

var _graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")

func _area(polygon: PackedVector2Array) -> float:
	var sum := 0.0
	for i in polygon.size():
		sum += polygon[i].cross(polygon[(i + 1) % polygon.size()]) * 0.5
	return absf(sum)

func _touch(a: String, b: String) -> bool:
	var geometry := MapGeometry.shared()
	if not geometry.bounds(a).grow(2.0).intersects(geometry.bounds(b)):
		return false
	var shared := 0.0
	for p in geometry.polygons(a):
		for grown in Geometry2D.offset_polygon(p, TOUCH_GROW):
			for q in geometry.polygons(b):
				for common in Geometry2D.intersect_polygons(grown, q):
					shared += _area(common)
	return shared > TOUCH_MIN_AREA

func test_every_province_has_a_shape_with_its_town_inside() -> void:
	var geometry := MapGeometry.shared()
	assert_eq(geometry.province_ids().size(), _graph.province_count())
	for p: Province in _graph.all_provinces():
		assert_true(geometry.has_province(p.id), p.id)
		assert_eq(geometry.province_at(geometry.town(p.id)), p.id)
		assert_true(Rect2(Vector2.ZERO, geometry.size).encloses(geometry.bounds(p.id)), p.id)

func test_provinces_touch_only_when_they_are_neighbors() -> void:
	var routes := MapGeometry.shared().routes
	var ids: Array = MapGeometry.shared().province_ids()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a: String = ids[i]
			var b: String = ids[j]
			var by_sea: bool = routes.has([a, b]) or routes.has([b, a])
			assert_eq(_touch(a, b) or by_sea, _graph.are_neighbors(a, b), "%s – %s" % [a, b])
			assert_false(_touch(a, b) and by_sea, "%s – %s: szlak zamiast granicy" % [a, b])

func test_only_two_pairs_are_joined_by_sea() -> void:
	assert_eq(MapGeometry.shared().routes, [["rzym", "karthago"], ["abisynia", "jemen"]])

func test_open_sea_and_foreign_land_belong_to_nobody() -> void:
	assert_eq(MapGeometry.shared().province_at(Vector2(200, 600)), "", "Atlantyk")
	assert_eq(MapGeometry.shared().province_at(Vector2(700, 480)), "", "Hiszpania")
	for at: Vector2 in [Vector2(1770, 448), Vector2(1760, 496), Vector2(1780, 519)]:
		assert_eq(MapGeometry.shared().province_at(at), "", "Morze Kaspijskie %s" % at)

func test_every_shape_can_be_filled_with_colour() -> void:
	var geometry := MapGeometry.shared()
	var all := {"land": geometry.land, "lakes": geometry.lakes, "deserts": geometry.deserts}
	for id: String in geometry.province_ids():
		all[id] = geometry.polygons(id)
	for key: String in all:
		for polygon: PackedVector2Array in all[key]:
			assert_false(Geometry2D.triangulate_polygon(polygon).is_empty(), "%s przy %s" % [key, polygon[0]])

func test_provinces_do_not_overlap() -> void:
	var geometry := MapGeometry.shared()
	var ids: Array = geometry.province_ids()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var common := 0.0
			for p in geometry.polygons(ids[i]):
				for q in geometry.polygons(ids[j]):
					for c in Geometry2D.intersect_polygons(p, q):
						common += _area(c)
			assert_lt(common, 20.0, "%s – %s" % [ids[i], ids[j]])

func test_terrain_symbols_exist_for_every_kind() -> void:
	for set_name: String in ["far", "near"]:
		for kind: String in MapGeometry.shared().symbols[set_name]:
			var multimesh := MapSymbols.multimesh(set_name, kind)
			assert_gt(multimesh.instance_count, 0, kind)
			assert_eq(multimesh.instance_count * 3, MapGeometry.shared().symbols[set_name][kind].size(), kind)
			assert_gt(multimesh.mesh.get_surface_count(), 0, kind)

func test_coast_foam_is_round_at_sharp_capes() -> void:
	var cape := PackedVector2Array([Vector2(0, 0), Vector2(100, 4), Vector2(0, 8)])
	for polygon: PackedVector2Array in [cape, PackedVector2Array([cape[2], cape[1], cape[0]])]:
		var foam := MapTerrainLayer.foam_triangles(polygon, 7.5)
		var reach := 0.0
		for point in foam:
			var nearest := INF
			for corner in cape:
				nearest = minf(nearest, point.distance_to(corner))
			assert_lt(nearest, 7.51, "promień przy %s" % point)
			reach = maxf(reach, point.x)
		assert_almost_eq(reach, 107.5, 0.3, "poświata okrąża przylądek")

func test_stripes_and_insets_stay_inside_the_province() -> void:
	var geometry := MapGeometry.shared()
	for id: String in geometry.province_ids():
		assert_gt(geometry.stripes(id).size(), 3, "%s: liczba pasów" % id)
		for line in geometry.stripes(id):
			if line[0].distance_to(line[-1]) > 1.0:
				assert_eq(geometry.province_at((line[0] + line[-1]) * 0.5), id, "%s: pas" % id)
		assert_gt(geometry.inset(id).size(), 0, "%s: brak wcięcia" % id)
		for ring in geometry.inset(id):
			for point in ring:
				assert_eq(geometry.province_at(point), id, "%s: wcięcie" % id)
