class_name MapGeometry
extends RefCounted

# Kształty mapy z data/map_geometry.json (generator: tools/map/generate_map_geometry.gd).
# Wczytywane raz i wspólne dla wszystkich widoków; nikt ich nie zmienia.

const PATH := "res://data/map_geometry.json"
const BAND_INSET := 1.6		# pas koloru wzdłuż granicy leży wewnątrz prowincji
const STRIPE_STEP := 9.0
const SLIVER := 3.0				# mniejsze wielokąty na styku prowincji to błąd zaokrągleń, nie ziemia

var size := Vector2.ZERO
var land: Array[PackedVector2Array] = []
var lakes: Array[PackedVector2Array] = []
var deserts: Array[PackedVector2Array] = []
var rivers: Array[PackedVector2Array] = []
var routes: Array = []			# pary sąsiadów bez wspólnej granicy
var symbols: Dictionary = {}	# zestaw → rodzaj → [x, y, skala, ...]

var _towns: Dictionary = {}
var _polygons: Dictionary = {}	# prowincja → Array[PackedVector2Array]
var _bounds: Dictionary = {}
var _insets: Dictionary = {}
var _stripes: Dictionary = {}

static var _shared: MapGeometry = null

static func shared() -> MapGeometry:
	if _shared == null:
		_shared = MapGeometry.new()
		_shared._load()
	return _shared

func province_ids() -> Array:
	return _polygons.keys()

func has_province(province_id: String) -> bool:
	return _polygons.has(province_id)

func town(province_id: String) -> Vector2:
	return _towns[province_id]

func polygons(province_id: String) -> Array[PackedVector2Array]:
	return _polygons[province_id]

# "" = morze albo ziemia poza grą.
func province_at(point: Vector2) -> String:
	for id: String in _polygons:
		if not _bounds[id].has_point(point):
			continue
		for polygon: PackedVector2Array in _polygons[id]:
			if Geometry2D.is_point_in_polygon(point, polygon):
				return id
	return ""

func bounds(province_id: String) -> Rect2:
	return _bounds[province_id]

# Obrys prowincji odsunięty do środka o by.
func inset(province_id: String, by: float = BAND_INSET) -> Array[PackedVector2Array]:
	var key := "%s %.2f" % [province_id, by]
	if not _insets.has(key):
		_insets[key] = shrink(polygons(province_id), by)
	return _insets[key]

# Pole wielokąta; ujemne dla dziury z merge_polygons.
static func signed_area(ring: PackedVector2Array) -> float:
	var sum := 0.0
	for i in ring.size():
		sum += ring[i - 1].cross(ring[i])
	return sum * 0.5

static func shrink(list: Array[PackedVector2Array], by: float) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for polygon in list:
		out.append_array(Geometry2D.offset_polygon(polygon, -by))
	return out

# Łączy stykające się wielokąty w większe, bez granic w środku. Na stykach zostają szczeliny i okruchy;
# pomija je razem z dziurami, bo na początku gry żadna religia nie otacza obcej ziemi.
static func join(list: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var waiting := list.duplicate()
	while not waiting.is_empty():
		var joined: PackedVector2Array = waiting.pop_back()
		var i := 0
		while i < waiting.size():
			var outer := Geometry2D.merge_polygons(joined, waiting[i]).filter(func(ring: PackedVector2Array) -> bool:
				return signed_area(ring) > SLIVER)
			if outer.size() == 1:
				joined = outer[0]
				waiting.remove_at(i)
				i = 0	# większy obszar może dotykać tych, które przedtem leżały osobno
			else:
				i += 1
		out.append(joined)
	return out

# Ukośne pasy okupacji przycięte do kształtu prowincji.
func stripes(province_id: String) -> Array[PackedVector2Array]:
	if not _stripes.has(province_id):
		var out: Array[PackedVector2Array] = []
		var box := bounds(province_id)
		var x := box.position.x - box.size.y
		while x < box.end.x:
			var line := PackedVector2Array([Vector2(x, box.end.y), Vector2(x + box.size.y, box.position.y)])
			for polygon in polygons(province_id):
				out.append_array(Geometry2D.intersect_polyline_with_polygon(line, polygon))
			x += STRIPE_STEP
		_stripes[province_id] = out
	return _stripes[province_id]

func _load() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	size = Vector2(data.size[0], data.size[1])
	land = _unpack(data.land)
	lakes = _unpack(data.lakes)
	deserts = _unpack(data.deserts)
	rivers = _unpack(data.rivers)
	routes = data.routes
	symbols = data.symbols
	for id: String in data.provinces:
		var entry: Dictionary = data.provinces[id]
		_towns[id] = Vector2(entry.town[0], entry.town[1])
		_polygons[id] = _unpack(entry.polygons)
		var box := Rect2(_polygons[id][0][0], Vector2.ZERO)
		for polygon: PackedVector2Array in _polygons[id]:
			for point in polygon:
				box = box.expand(point)
		_bounds[id] = box

func _unpack(list: Array) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for flat: Array in list:
		var points := PackedVector2Array()
		for i in range(0, flat.size(), 2):
			points.append(Vector2(flat[i], flat[i + 1]))
		out.append(points)
	return out
