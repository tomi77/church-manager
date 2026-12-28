class_name MapSpots
extends RefCounted

# Miejsca dla ludzików wyliczone z kształtów mapy: wolne pola w prowincji, morze przy brzegu, odcinek granicy.
# Kształty się nie zmieniają, więc każde miejsce powstaje raz i zawsze jest takie samo.

const MAX_SPOTS := 5
const MIN_SPOTS := 3
const GRID := 13.0
const TOWN_ROOM := Rect2(-38, -22, 76, 50)	# miasto z nazwą w chwili, gdy pojawiają się scenki
const TOWN_CAP := 45.0					# dalej od miasta nie jest już lepiej
const FRONT_TOWN_CAP := 60.0
const FRONT_TOWN_ROOM := 25.0				# tyle od miasta wystarczy, żeby bitwa go nie zasłaniała
const FRONT_BATTLE_ROOM := 130.0			# a tyle od innej bitwy, żeby się z nią nie zlewała
const FOOTING: Array[float] = [5.0, 10.0, 16.0, 23.0]	# jak daleko od środka bitwy stoją walczący, z bliska i z daleka
const FEET := 5.0							# ich stopy są poniżej punktu bitwy
const SPOT_GAPS: Array[float] = [40.0, 28.0]	# odstęp scenek; mniejszy dopiero w małej prowincji
const EDGE_ROOMS: Array[float] = [14.0, 9.0, 5.0]	# od granicy i brzegu; mniej dopiero w wąskiej prowincji
const SEA_ROOM := 13.0
const BOAT_RANGE := 10.0					# ile łódź pływa w każdą stronę
const BORDER_REACH := 2.0
const BORDER_STEP := 4.0
const BORDER_MIN := 3						# mniej punktów to róg, nie granica (Jerozolima – Mekka)

static var _spots: Dictionary = {}
static var _all: Dictionary = {}
static var _sea: Dictionary = {}
static var _borders: Dictionary = {}
static var _dry: Dictionary = {}
static var _boxes: Dictionary = {}	# "land" | "lakes" → prostokąty kształtów, żeby nie sprawdzać odległych

# Wolne miejsca w prowincji, od najlepszego. Mała prowincja ma ich mniej.
static func land(province_id: String) -> Array[Vector2]:
	if not _spots.has(province_id):
		_spots[province_id] = _find_land(province_id)
	return _spots[province_id]

# Zapas, gdy zabraknie wolnych miejsc: punkt prowincji poza miastami, najdalej od zajętych.
static func spare(province_id: String, taken: Array[Vector2]) -> Vector2:
	if not _all.has(province_id):
		_all[province_id] = _candidates(province_id, EDGE_ROOMS[-1])
	var best := Vector2.INF
	var best_room := -1.0
	for candidate: Array in _all[province_id]:
		var room := INF
		for other in taken:
			room = minf(room, other.distance_to(candidate[1]))
		if room > best_room:
			best = candidate[1]
			best_room = room
	return best

# Miejsce na łódź najbliżej miasta; Vector2.INF, gdy w pobliżu nie ma morza.
static func sea(province_id: String) -> Vector2:
	if not _sea.has(province_id):
		_sea[province_id] = _find_sea(province_id)
	return _sea[province_id]

# Punkty wspólnej granicy lądowej; pusto dla prowincji, które się nie stykają (także dla szlaków morskich).
static func border(a: String, b: String) -> PackedVector2Array:
	var key := "%s %s" % ([a, b] if a < b else [b, a])
	if not _borders.has(key):
		_borders[key] = _find_border(a, b) if a < b else _find_border(b, a)
	return _borders[key]

# Punkt granicy, który nie zasłania miast ani innych bitew, a walczący mają na nim jak najwięcej własnej ziemi.
# Kolejność prowincji nie zmienia wyniku.
static func front(a: String, b: String, battles: Array[Vector2] = []) -> Vector2:
	var best := Vector2.INF
	var best_score: Array = []
	var towns := _towns_near(MapGeometry.shared().bounds(a).merge(MapGeometry.shared().bounds(b)))
	for place: Array in _dry_border(a, b):
		var point: Vector2 = place[0]
		var town_room := _town_distance(point, towns)
		# 1 = nic nie jest zasłonięte, −1 = punkt leży na mieście.
		# Zaokrąglone, żeby punkt odrobinę dalej od miasta nie wygrywał z lepszym oparciem.
		var clear := snappedf(minf(town_room / FRONT_TOWN_ROOM, 1.0), 0.5) if town_room > 0.0 else -1.0
		var room := minf(town_room, FRONT_TOWN_CAP)
		# Ten sam limit co dla miast: druga bitwa przestaje przeszkadzać dopiero dwa limity dalej.
		for battle in battles:
			clear = minf(clear, point.distance_to(battle) / FRONT_BATTLE_ROOM)
			room = minf(room, point.distance_to(battle) - FRONT_TOWN_CAP)
		var score := [clear, place[1], room]
		if best_score.is_empty() or score > best_score:
			best = point
			best_score = score
	return best

# Ile miejsc walczących leży na ziemi swojej strony, gdy strona left stoi po lewej. Woda i cudza ziemia się nie liczą.
static func footing(at: Vector2, left: String, right: String) -> int:
	var geometry := MapGeometry.shared()
	var count := 0
	for x in FOOTING:
		for foot: Array in [[Vector2(-x, FEET), left], [Vector2(x, FEET), right]]:
			var point: Vector2 = at + foot[0]
			if geometry.bounds(foot[1]).has_point(point) and _in_any(point, geometry.polygons(foot[1])) and not _in_shapes(point, "lakes"):
				count += 1
	return count

static func is_land(point: Vector2) -> bool:
	return _in_shapes(point, "land") and not _in_shapes(point, "lakes")

# [punkt granicy na lądzie, oparcie w lepszym ustawieniu stron]; zapamiętane, bo szukanie w kształtach jest wolne.
static func _dry_border(a: String, b: String) -> Array:
	var key := "%s %s" % ([a, b] if a < b else [b, a])
	if not _dry.has(key):
		var out: Array = []
		for point in border(a, b):
			if is_land(point):
				out.append([point, maxi(footing(point, a, b), footing(point, b, a))])
		_dry[key] = out
	return _dry[key]

static func _find_land(province_id: String) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for gap in SPOT_GAPS:
		for edge in EDGE_ROOMS:
			out = _spread(_candidates(province_id, edge), gap)
			if out.size() >= MIN_SPOTS:
				return out
	return out

# [ocena, punkt]: najlepiej daleko od miast i tam, gdzie jest mało gór i drzew.
static func _candidates(province_id: String, edge: float) -> Array:
	var geometry := MapGeometry.shared()
	var box := geometry.bounds(province_id)
	var rooms: Array[PackedVector2Array] = []
	for polygon in geometry.polygons(province_id):
		for inner in Geometry2D.offset_polygon(polygon, -edge):
			if not Geometry2D.is_polygon_clockwise(inner):
				rooms.append(inner)
	var towns := _towns_near(box)
	var symbols := _symbols_in(box.grow(20.0))
	var out: Array = []
	var y := box.position.y
	while y < box.end.y:
		var x := box.position.x
		while x < box.end.x:
			var point := Vector2(x, y)
			x += GRID
			if not _in_any(point, rooms):
				continue
			var room := _town_distance(point, towns)
			if room > 0.0 and not _in_shapes(point, "lakes"):
				out.append([minf(room, TOWN_CAP) - 8.0 * _crowd(point, symbols), point])
		y += GRID
	out.sort_custom(func(p: Array, q: Array) -> bool: return p[0] > q[0] if p[0] != q[0] else p[1] < q[1])
	return out

static func _spread(candidates: Array, gap: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for candidate: Array in candidates:
		var point: Vector2 = candidate[1]
		if out.all(func(other: Vector2) -> bool: return other.distance_to(point) >= gap):
			out.append(point)
			if out.size() == MAX_SPOTS:
				break
	return out

static func _find_sea(province_id: String) -> Vector2:
	var town := MapGeometry.shared().town(province_id)
	var world := Rect2(Vector2.ZERO, MapGeometry.shared().size).grow(-SEA_ROOM * 2.0)
	var towns := _towns_near(Rect2(town, Vector2.ZERO).grow(150.0))
	for ring in range(3, 16):
		for i in 24:
			var point := town + Vector2.from_angle(TAU * i / 24.0) * ring * 10.0
			if not world.has_point(point) or _town_distance(point, towns) == 0.0 or is_land(point):
				continue
			var free := true
			for k in 8:	# łódź pływa w poziomie, więc na boki potrzebuje więcej miejsca
				free = free and not is_land(point + Vector2.from_angle(TAU * k / 8.0) * Vector2(SEA_ROOM * 2.0, SEA_ROOM))
			if free:
				return point
	return Vector2.INF

static func _find_border(a: String, b: String) -> PackedVector2Array:
	var geometry := MapGeometry.shared()
	var out := PackedVector2Array()
	if not geometry.bounds(a).grow(BORDER_REACH).intersects(geometry.bounds(b)):
		return out
	var near: Array[PackedVector2Array] = []
	for polygon in geometry.polygons(b):
		near.append_array(Geometry2D.offset_polygon(polygon, BORDER_REACH))
	for polygon in geometry.polygons(a):
		for i in polygon.size():
			var from := polygon[i]
			var to := polygon[(i + 1) % polygon.size()]
			var steps := maxi(1, roundi(from.distance_to(to) / BORDER_STEP))
			for k in steps:
				var point := from.lerp(to, float(k) / steps)
				if _in_any(point, near):
					out.append(point)
	return out if out.size() >= BORDER_MIN else PackedVector2Array()

static func _symbols_in(box: Rect2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for flat: Array in MapGeometry.shared().symbols["near"].values():
		for i in range(0, flat.size(), 3):
			var at := Vector2(flat[i], flat[i + 1])
			if box.has_point(at):
				out.append(at)
	return out

static func _crowd(point: Vector2, symbols: PackedVector2Array) -> int:
	var count := 0
	for symbol in symbols:
		if absf(symbol.x - point.x) < 20.0 and absf(symbol.y - point.y) < 13.0:
			count += 1
	return count

static func _towns_near(box: Rect2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for id: String in MapGeometry.shared().province_ids():
		if box.grow(TOWN_CAP * 2.0).has_point(MapGeometry.shared().town(id)):
			out.append(MapGeometry.shared().town(id))
	return out

# Odległość od najbliższego miasta razem z nazwą; 0 = punkt na nim leży.
static func _town_distance(point: Vector2, towns: PackedVector2Array) -> float:
	var best := INF
	for town in towns:
		var away := point - town
		best = minf(best, away.distance_to(away.clamp(TOWN_ROOM.position, TOWN_ROOM.end)))
	return best

static func _in_shapes(point: Vector2, what: String) -> bool:
	var shapes: Array[PackedVector2Array] = MapGeometry.shared().get(what)
	if not _boxes.has(what):
		_boxes[what] = shapes.map(func(shape: PackedVector2Array) -> Rect2:
			var box := Rect2(shape[0], Vector2.ZERO)
			for corner in shape:
				box = box.expand(corner)
			return box)
	for i in shapes.size():
		if _boxes[what][i].has_point(point) and Geometry2D.is_point_in_polygon(point, shapes[i]):
			return true
	return false

static func _in_any(point: Vector2, polygons: Array[PackedVector2Array]) -> bool:
	for polygon in polygons:
		if Geometry2D.is_point_in_polygon(point, polygon):
			return true
	return false
