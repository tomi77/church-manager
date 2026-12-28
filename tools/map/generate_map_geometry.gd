extends SceneTree

# Generator data/map_geometry.json (spec 24a). Uruchamiany ręcznie, gra go nie używa:
#   godot --headless --path . -s res://tools/map/generate_map_geometry.gd -- KATALOG_Z_GEOJSON
# Dane: Natural Earth (domena publiczna), pliki z NAMES jako .geojson.

const OUT_PATH := "res://data/map_geometry.json"
const LAND := "ne_50m_land"
const LAKES := "ne_50m_lakes"
const RIVERS := "ne_50m_rivers_lake_centerlines"
const REGIONS := "ne_10m_geography_regions_polys"

const WEST := -38.0
const EAST := 86.0
const NORTH := 60.5
const SOUTH := 10.0
const UNITS_PER_DEGREE := 20.0
const LATITUDE_STRETCH := 1.18

const MAX_REACH := 6.2 * UNITS_PER_DEGREE	# promień prowincji wokół punktu
const WARP := 0.8 * UNITS_PER_DEGREE			# większe falowanie zawija granice i prowincje nachodzą na siebie
const SEA_LAKE_AREA := 5000.0				# takie jezioro (Morze Kaspijskie) nie należy do prowincji
const TOUCH_GROW := 0.8
const TOUCH_MIN_AREA := 6.0

# Punkty prowincji [długość, szerokość]; pierwszy to miasto. Wyspa bez punktu nie należy do nikogo.
const SEEDS := {
	"mekka": [[40.2, 21.8], [39.2, 24.6], [43.0, 23.0]],
	"lewant": [[37.0, 35.2], [36.4, 33.6], [39.6, 35.4], [33.1, 35.0]],
	"jerozolima": [[35.4, 31.6], [35.2, 30.4], [34.0, 29.4], [33.3, 30.3]],
	"egipt": [[31.8, 26.5], [33.0, 24.0], [30.0, 27.6], [31.9, 29.9]],
	"anatolia": [[33.0, 39.0], [35.6, 39.4], [31.6, 37.6]],
	"konstantynopol": [[28.5, 41.25], [28.4, 38.4], [27.6, 41.6], [24.9, 35.2]],
	"persja": [[50.5, 35.0], [48.6, 35.6], [54.0, 36.0]],
	"persepolis": [[53.5, 29.8], [56.0, 29.4]],
	"mezopotamia": [[44.2, 33.0], [43.0, 35.6], [46.4, 31.2], [47.8, 30.2]],
	"arabia_polnocna": [[41.5, 27.8], [44.5, 27.6], [39.0, 28.8], [45.8, 28.6]],
	"rzym": [[13.2, 41.6], [15.8, 40.4], [14.2, 37.5], [9.1, 40.1]],
	"armenia": [[43.0, 39.8], [40.4, 39.8], [46.0, 40.0], [44.0, 41.6]],
	"aleksandria": [[29.8, 30.6], [31.7, 31.0], [27.6, 30.4]],
	"abisynia": [[38.6, 13.6], [38.0, 11.0]],
	"libia": [[20.5, 30.0], [23.0, 31.0], [16.5, 29.6]],
	"karthago": [[9.8, 35.4], [8.0, 34.6], [11.6, 32.4]],
	"jemen": [[45.0, 15.6], [48.0, 16.2], [43.6, 17.4]],
	"italia_polnocna": [[10.4, 45.2], [8.0, 45.0], [11.6, 44.0], [12.6, 46.0]],
	"tracja": [[24.6, 42.2], [22.6, 41.0], [22.4, 38.8], [25.6, 43.6]],
	"arkona": [[13.2, 53.4], [11.4, 53.0], [13.4, 54.5]],
	"gnieszno": [[18.4, 52.6], [20.6, 52.8], [17.0, 53.6]],
	"morawy": [[16.8, 49.0], [14.6, 49.8]],
	"panonia": [[20.6, 46.6], [18.4, 46.4], [23.6, 46.6]],
	"gardariki": [[27.5, 53.8], [31.0, 54.4], [25.0, 52.4], [24.4, 55.6]],
	"nowogrod": [[31.2, 58.3], [34.0, 58.0], [28.4, 58.0]],
	"kijow": [[31.4, 49.8], [34.6, 50.0], [28.6, 49.4], [33.0, 47.6]],
}

# Symbole: [odstęp, skala]. Rzadszy zestaw widać z daleka, gęstszy po przybliżeniu.
const SYMBOL_SETS := {"far": [15.0, 0.62], "near": [9.5, 0.34]}
const TERRAIN_KIND := {"mountains": "mountain", "desert": "dune", "fertile": "field", "plains": "tree", "coast": "boat"}

var _source := ""
var _land: Array[PackedVector2Array] = []
var _lakes: Array[PackedVector2Array] = []
var _mountains: Array[PackedVector2Array] = []
var _deserts: Array[PackedVector2Array] = []
var _graph: ProvinceGraph
var _shapes := {}	# id -> Array[PackedVector2Array]
var _rng := RandomNumberGenerator.new()
var _warp := FastNoiseLite.new()
var _failed := false	# po błędzie plik zostaje taki, jaki był

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		push_error("Podaj katalog z plikami GeoJSON")
		quit(1)
		return
	_source = args[0]
	_rng.seed = 7
	_warp.seed = 3
	_warp.frequency = 0.32
	_warp.fractal_octaves = 2
	_graph = ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	_load_terrain()
	_build_shapes()
	var routes := _routes()
	var data := {
		"size": [_world_size().x, _world_size().y],
		"land": _pack_all(_drawable(_land)), "lakes": _pack_all(_drawable(_lakes)), "deserts": _pack_all(_drawable(_desert_land())),
		"rivers": _pack_all(_load_lines()),
		"provinces": {}, "routes": routes, "symbols": _symbols(),
	}
	for id: String in _shapes:
		var town := _town(id)
		data.provinces[id] = {"town": [_round(town.x), _round(town.y)], "polygons": _pack_all(_drawable(_shapes[id]))}
	if _failed:
		quit(1)
		return
	var file := FileAccess.open(OUT_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Nie da się zapisać %s: %s" % [OUT_PATH, error_string(FileAccess.get_open_error())])
		quit(1)
		return
	file.store_string(JSON.stringify(data, "", false))
	file.close()
	print("zapisano ", OUT_PATH, " szlaki=", routes)
	quit()

func _world_size() -> Vector2:
	return _project(EAST, SOUTH)

func _project(lon: float, lat: float) -> Vector2:
	return Vector2(lon - WEST, (NORTH - lat) * LATITUDE_STRETCH) * UNITS_PER_DEGREE

func _town(id: String) -> Vector2:
	return _project(SEEDS[id][0][0], SEEDS[id][0][1])

# ---------- dane źródłowe ----------

func _features(file_name: String) -> Array:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(_source.path_join(file_name + ".geojson")))
	if data is Dictionary and data.get("features") is Array:
		return data.features
	push_error("Nie da się wczytać %s.geojson" % file_name)
	_failed = true
	return []

func _points(ring: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for c: Array in ring:
		var v := _project(c[0], c[1])
		if out.is_empty() or out[-1].distance_to(v) > 1.0:
			out.append(v)
	return out

func _frame() -> PackedVector2Array:
	var s := _world_size()
	const M := 20.0
	return PackedVector2Array([Vector2(-M, -M), Vector2(s.x + M, -M), s + Vector2(M, M), Vector2(-M, s.y + M)])

# Zwraca [zewnętrzne, dziury].
func _load_polygons(file_name: String, feature_class := "") -> Array:
	var outer: Array[PackedVector2Array] = []
	var holes: Array[PackedVector2Array] = []
	for f: Dictionary in _features(file_name):
		var kind := str(f.properties.get("FEATURECLA", f.properties.get("featurecla", ""))).to_lower()
		if f.geometry == null or (feature_class != "" and kind != feature_class):
			continue
		var groups: Array = [f.geometry.coordinates] if f.geometry.type == "Polygon" else f.geometry.coordinates
		for rings: Array in groups:
			for i in rings.size():
				var ring := _points(rings[i])
				if ring.size() < 4:
					continue
				for c in Geometry2D.intersect_polygons(ring, _frame()):
					if _area(c) > 3.0:
						(outer if i == 0 else holes).append(c)
	return [outer, holes]

func _load_terrain() -> void:
	var land := _load_polygons(LAND)
	_land.assign(land[0])
	_lakes.assign(land[1])	# Morze Kaspijskie jest dziurą w lądzie
	_lakes.append_array(_load_polygons(LAKES)[0])
	_mountains.assign(_load_polygons(REGIONS, "range/mtn")[0])
	_deserts.assign(_load_polygons(REGIONS, "desert")[0])

func _desert_land() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for d in _deserts:
		for l in _land:
			out.append_array(_solid(Geometry2D.intersect_polygons(d, l)))
	return out

func _load_lines() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for f: Dictionary in _features(RIVERS):
		if f.geometry == null:
			continue
		var groups: Array = [f.geometry.coordinates] if f.geometry.type == "LineString" else f.geometry.coordinates
		for line: Array in groups:
			for c in Geometry2D.intersect_polyline_with_polygon(_points(line), _frame()):
				if c.size() > 1:
					out.append(c)
	return out

# ---------- prowincje ----------

func _build_shapes() -> void:
	var seeds: Array = []	# [id, punkt]
	for id: String in SEEDS:
		for s: Array in SEEDS[id]:
			seeds.append([id, _project(s[0], s[1])])
	var scraps: Array[PackedVector2Array] = []
	for id: String in SEEDS:
		var parts: Array[PackedVector2Array] = []
		for s: Array in seeds:
			if s[0] == id:
				parts.append(_warped(_cell(s[1], id, seeds)))
		var merged := _merge(parts)
		var shapes: Array[PackedVector2Array] = []
		for m in merged:
			for l in _land:
				for c in _dry(_solid(_clip_to_world(Geometry2D.intersect_polygons(m, l))), id):
					if seeds.any(func(s: Array) -> bool: return s[0] == id and Geometry2D.is_point_in_polygon(s[1], c)):
						shapes.append(c)
					else:
						scraps.append(c)
		_shapes[id] = shapes
	for scrap in scraps:
		_give_to_neighbor(scrap)

# Bez dużych jezior i bez ziem, które zajęły już wcześniejsze prowincje: nic nie nachodzi na siebie.
func _dry(polygons: Array[PackedVector2Array], id: String) -> Array[PackedVector2Array]:
	var cutters := _lakes.filter(func(l: PackedVector2Array) -> bool: return _area(l) > SEA_LAKE_AREA)
	for other: String in _shapes:
		if other != id:
			cutters.append_array(_shapes[other])
	var out := polygons
	for cutter: PackedVector2Array in cutters:
		var rest: Array[PackedVector2Array] = []
		for p in out:
			rest.append_array(_solid(Geometry2D.clip_polygons(p, cutter)))
		out = rest
	return out

# Skrawek lądu odcięty od punktów swojej prowincji dostaje ten, z kim ma najdłuższą granicę. Wyspy zostają niczyje.
func _give_to_neighbor(scrap: PackedVector2Array) -> void:
	var best := ""
	var best_shared := TOUCH_MIN_AREA
	for id: String in _shapes:
		var shared := _shared_area([scrap], _shapes[id], TOUCH_GROW)
		if shared > best_shared:
			best = id
			best_shared = shared
	if best != "":
		var parts: Array[PackedVector2Array] = _shapes[best].duplicate()
		parts.append(scrap)
		_shapes[best] = _merge(parts)

# Komórka Woronoja punktu względem punktów innych prowincji.
func _cell(at: Vector2, id: String, seeds: Array) -> PackedVector2Array:
	var poly := PackedVector2Array()
	for i in 48:
		poly.append(at + Vector2.from_angle(TAU * i / 48.0) * MAX_REACH)
	const FAR := 4000.0
	for s: Array in seeds:
		if s[0] == id:
			continue
		var mid: Vector2 = (at + s[1]) * 0.5
		var d: Vector2 = (s[1] - at).normalized()
		var n := d.orthogonal()
		var half := PackedVector2Array([mid + n * FAR, mid - n * FAR, mid - n * FAR - d * FAR, mid + n * FAR - d * FAR])
		var cut := Geometry2D.intersect_polygons(poly, half)
		if not cut.is_empty():
			poly = cut[0]
	return poly

# Falowanie zależy tylko od miejsca, więc wspólna granica obu prowincji wygina się tak samo.
func _warped(poly: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var steps := maxi(1, int(a.distance_to(b) / 4.0))
		for k in steps:
			var v := a.lerp(b, float(k) / steps)
			var q := v / UNITS_PER_DEGREE
			out.append(v + Vector2(_warp.get_noise_2d(q.x, q.y), _warp.get_noise_2d(q.x + 50, q.y - 90)) * WARP)
	return out

func _merge(parts: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	const JOIN := 0.4	# zakładka, żeby sklejone komórki nie zostawiły szpar
	var pieces: Array[PackedVector2Array] = []	# pofalowana komórka może przecinać samą siebie i dać kilka kawałków
	for p in parts:
		pieces.append_array(_solid(Geometry2D.offset_polygon(p, JOIN)))
	var out: Array[PackedVector2Array] = []
	for piece in pieces:
		var current := piece
		var rest: Array[PackedVector2Array] = []
		for o in out:
			var m := _solid(Geometry2D.merge_polygons(current, o))
			if m.size() == 1:
				current = m[0]
			else:
				rest.append(o)
		rest.append(current)
		out = rest
	var shrunk: Array[PackedVector2Array] = []
	for o in out:
		shrunk.append_array(_solid(Geometry2D.offset_polygon(o, -JOIN)))
	return shrunk

# Sąsiedzi bez wspólnej granicy dostają szlak. Styk bez sąsiedztwa w zasadach to błąd danych albo punktów.
func _routes() -> Array:
	var routes: Array = []
	var ids: Array = _shapes.keys()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var touching := _near(_shapes[ids[i]], _shapes[ids[j]], TOUCH_GROW)
			var neighbors := _graph.are_neighbors(ids[i], ids[j])
			if neighbors and not touching:
				routes.append([ids[i], ids[j]])
			elif touching and not neighbors:
				push_error("%s i %s stykają się na mapie, ale nie sąsiadują w zasadach" % [ids[i], ids[j]])
				_failed = true
	return routes

func _near(a: Array, b: Array, grow: float) -> bool:
	return _shared_area(a, b, grow) > TOUCH_MIN_AREA

func _shared_area(a: Array, b: Array, grow: float) -> float:
	var shared := 0.0
	for p: PackedVector2Array in a:
		for g in Geometry2D.offset_polygon(p, grow):
			for q: PackedVector2Array in b:
				for c in Geometry2D.intersect_polygons(g, q):
					shared += _area(c)
	return shared

# ---------- symbole ----------

func _symbols() -> Dictionary:
	var out := {}
	for set_name: String in SYMBOL_SETS:
		var step: float = SYMBOL_SETS[set_name][0]
		var scale: float = SYMBOL_SETS[set_name][1]
		var kinds := {}
		var y := 0.0
		while y < _world_size().y:
			var x := 0.0
			while x < _world_size().x:
				var at := Vector2(x, y) + Vector2(_rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.4, 0.4)) * step
				x += step
				var kind := _symbol_at(at, set_name)
				if kind != "":
					_put(kinds, kind, at, scale * _rng.randf_range(0.8, 1.2) * (1.25 if kind.begins_with("mountain") else 1.0))
			y += step * 0.72
		for id: String in SEEDS:
			_put_terrain_near_town(kinds, id, scale)
		for kind: String in kinds:	# bliższe (niższe) zasłaniają dalsze
			kinds[kind].sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
			var flat: Array = []
			for s: Array in kinds[kind]:
				flat.append_array(s)
			kinds[kind] = flat
		out[set_name] = kinds
	return out

func _put(kinds: Dictionary, kind: String, at: Vector2, scale: float) -> void:
	kinds.get_or_add(kind, []).append([_round(at.x), _round(at.y), snappedf(scale, 0.01)])

func _symbol_at(at: Vector2, set_name: String) -> String:
	for id: String in SEEDS:
		var d := (at - _town(id)).abs()
		if d.x < 17.0 and d.y < 12.0:
			return ""
	if set_name == "near" and not _is_near_provinces(at):
		return ""
	if not _inside(_land, at) or _inside(_lakes, at):
		return ""
	var lat := NORTH - at.y / (UNITS_PER_DEGREE * LATITUDE_STRETCH)
	var roll := _rng.randf()
	if _inside(_mountains, at):
		return "mountain_snow" if lat > 36.5 else "mountain"
	if _inside(_deserts, at) or (lat < 31.0 and lat > 16.0):
		return "dune" if roll < 0.42 else ("palm" if roll < 0.46 else "")
	if lat > 45.5:
		if roll > 0.8:
			return ""
		return "pine" if lat > 52.0 or roll < 0.24 else "tree"
	if lat > 34.0:
		return "cypress" if roll < 0.13 else ("tree" if roll < 0.32 else "")
	return "palm" if roll < 0.25 else ""

# Gęsty zestaw tylko tam, gdzie gracz przybliża mapę.
func _is_near_provinces(at: Vector2) -> bool:
	for id: String in SEEDS:
		for s: Array in SEEDS[id]:
			if at.distance_to(_project(s[0], s[1])) < MAX_REACH * 1.35:
				return true
	return false

func _put_terrain_near_town(kinds: Dictionary, id: String, scale: float) -> void:
	var kind: String = TERRAIN_KIND[_graph.get_province(id).terrain]
	var town := _town(id)
	var placed := 0
	for ring in [19.0, 24.0, 30.0, 38.0, 48.0]:
		for i in 14:
			var at := town + Vector2.from_angle(TAU * i / 14.0 + 0.2) * Vector2(ring, ring * 0.72)
			var on_land := _inside(_land, at) and not _inside(_lakes, at)
			if placed < (2 if kind == "boat" else 5) and on_land == (kind != "boat"):
				_put(kinds, kind, at, scale * (1.3 if kind == "mountain" else 1.1))
				placed += 1

# ---------- geometria ----------

func _inside(list: Array[PackedVector2Array], at: Vector2) -> bool:
	for p in list:
		if Geometry2D.is_point_in_polygon(at, p):
			return true
	return false

func _clip_to_world(polygons: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	var s := _world_size()
	var world := PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)])
	var out: Array[PackedVector2Array] = []
	for p in polygons:
		if not Geometry2D.is_polygon_clockwise(p):
			out.append_array(Geometry2D.intersect_polygons(p, world))
	return out

func _solid(polygons: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	return polygons.filter(func(p: PackedVector2Array) -> bool:
		return not Geometry2D.is_polygon_clockwise(p) and _area(p) > 3.0)

func _area(p: PackedVector2Array) -> float:
	var sum := 0.0
	for i in p.size():
		sum += p[i].cross(p[(i + 1) % p.size()])
	return absf(sum) * 0.5

func _round(v: float) -> float:
	return snappedf(v, 0.1)

# Obrys, który dotyka sam siebie, nie da się wypełnić kolorem. Zwężenie i rozszerzenie rozcina go w tym miejscu.
func _drawable(polygons: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for p in polygons:
		var pieces: Array[PackedVector2Array] = [p]
		for by: float in [0.3, 0.6, 1.0]:
			if pieces.all(_can_fill):
				break
			pieces = []
			for inner in Geometry2D.offset_polygon(p, -by):
				pieces.append_array(_solid(Geometry2D.offset_polygon(inner, by)))
		if not pieces.all(_can_fill):
			push_error("Kształtu przy %s nie da się wypełnić" % p[0])
			_failed = true
		out.append_array(pieces)
	return out

func _can_fill(polygon: PackedVector2Array) -> bool:
	var rounded := PackedVector2Array()
	for v in polygon:
		rounded.append(Vector2(_round(v.x), _round(v.y)))
	return not Geometry2D.triangulate_polygon(rounded).is_empty()

func _pack_all(list: Array) -> Array:
	return list.map(func(p: PackedVector2Array) -> Array:
		var flat: Array = []
		for v in p:
			flat.append(_round(v.x))
			flat.append(_round(v.y))
		return flat)
