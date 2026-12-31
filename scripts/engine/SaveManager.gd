class_name SaveManager
extends RefCounted

# Zamienia stan gry na zwykłe słowniki i z powrotem (spec 27). Zapisuje wszystkie pola skryptów, więc nowe pole
# trafia do zapisu samo, a brakujące w starszym zapisie zostaje z wartością domyślną. Nową klasę stanu trzeba
# dopisać do CLASSES.

const GameStateScript := preload("res://scripts/engine/GameState.gd")
const CLASS_KEY := "@class"
const ID_KEY := "@id"
const REF_KEY := "@ref"	# ten sam obiekt drugi raz, np. wojna w propozycji pokoju
const FIELDS_KEY := "fields"
const FAILED := "@failed"
static var CLASSES: Dictionary = {	# klasa nie jest wyrażeniem stałym
	"Coalition": Coalition, "DefeatEvent": DefeatEvent, "Faction": Faction, "GameOutcome": GameOutcome, "Idea": Idea,
	"MissionaryMission": MissionaryMission, "PeaceOffer": PeaceOffer, "PreacherMission": PreacherMission,
	"Province": Province, "ProvinceGraph": ProvinceGraph, "RelationState": RelationState, "Religion": Religion, "War": War,
}

# {} = stan ma obiekt klasy spoza CLASSES, więc zapisu nie dałoby się wczytać.
func to_data(state: Node) -> Dictionary:
	var seen := {}
	var data := _encode_fields(state, seen)
	return {} if seen.has(FAILED) else data

# Nowy stan z zapisu albo null, gdy dane do niczego się nie nadają. Węzeł zwalnia wołający.
func from_data(data: Dictionary) -> Node:
	var state: Node = GameStateScript.new()
	var made := {}
	if _make_objects(data, made) and _fill(state, data, made) and _is_playable(state):
		return state
	state.free()
	return null

func copy_into(target: Node, source: Node) -> void:
	target.reset()
	for field: String in _fields(source):
		target.set(field, source.get(field))

func _is_playable(state: Node) -> bool:
	return state.current_turn >= 1 and state.province_graph != null and state.province_graph.province_count() > 0 \
			and state.get_player_religion() != null

func _fields(object: Object) -> Array[String]:
	var result: Array[String] = []
	for property: Dictionary in object.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			result.append(property["name"])
	return result

func _encode_fields(object: Object, seen: Dictionary) -> Dictionary:
	var result := {}
	for field: String in _fields(object):
		result[field] = _encode(object.get(field), seen)
	return result

func _encode(value: Variant, seen: Dictionary) -> Variant:
	if value is Array:
		var items := []
		for item: Variant in value:
			items.append(_encode(item, seen))
		return items
	if value is Dictionary:
		var result := {}
		for key: Variant in value:
			result[key] = _encode(value[key], seen)
		return result
	if not value is Object:
		return value
	if seen.has(value):
		return {REF_KEY: seen[value]}
	var id := seen.size()
	seen[value] = id
	var name_: String = value.get_script().get_global_name()
	if not CLASSES.has(name_):
		push_error("SaveManager: klasa %s nie jest w CLASSES" % name_)
		seen[FAILED] = true
	return {CLASS_KEY: name_, ID_KEY: id, FIELDS_KEY: _encode_fields(value, seen)}

# Najpierw wszystkie obiekty, także z pól, których już nie ma: kolejność pól w skryptach może być inna niż w zapisie.
func _make_objects(data: Variant, made: Dictionary) -> bool:
	var fields := {}
	_collect(data, made, fields)
	return fields.keys().all(func(id: Variant) -> bool: return _fill(made[id], fields[id], made))

func _collect(value: Variant, made: Dictionary, fields: Dictionary) -> void:
	if value is Array:
		for item: Variant in value:
			_collect(item, made, fields)
	elif value is Dictionary:
		if value.has(CLASS_KEY) and CLASSES.has(value[CLASS_KEY]) and value.get(FIELDS_KEY) is Dictionary:
			made[value.get(ID_KEY)] = CLASSES[value[CLASS_KEY]].new()
			fields[value.get(ID_KEY)] = value[FIELDS_KEY]
		for item: Variant in value.values():
			_collect(item, made, fields)

# Zapis pochodzi z pliku, więc zły typ to nie błąd gry, tylko nieczytelny zapis.
func _fill(object: Object, data: Dictionary, made: Dictionary) -> bool:
	for field: String in _fields(object):
		if not data.has(field):
			continue
		var decoded := _decode(data[field], made)
		if not decoded[0]:
			return false
		var value: Variant = decoded[1]
		var current: Variant = object.get(field)
		if current is Array:
			if not value is Array or not _fits(value, current):
				return false
			current.assign(value)
		elif current is Object or current == null or value == null:
			object.set(field, value)
			if object.get(field) != value:
				return false
		elif typeof(value) == typeof(current) or (current is float and value is int):
			object.set(field, value)
		else:
			return false
	return true

func _fits(value: Array, typed: Array) -> bool:
	if not typed.is_typed():
		return true
	return value.all(func(item: Variant) -> bool:
		if typeof(item) != typed.get_typed_builtin():
			return false
		return not item is Object or item.get_script() == typed.get_typed_script())

# [czy się udało, wartość]
func _decode(value: Variant, made: Dictionary) -> Array:
	if value is Array:
		var items := []
		for item: Variant in value:
			var decoded := _decode(item, made)
			if not decoded[0]:
				return decoded
			items.append(decoded[1])
		return [true, items]
	if not value is Dictionary:
		return [not value is Object, value]
	if value.has(REF_KEY) or value.has(CLASS_KEY):
		var id: Variant = value.get(REF_KEY, value.get(ID_KEY))
		return [made.has(id), made.get(id)]
	var result := {}
	for key: Variant in value:
		var decoded := _decode(value[key], made)
		if not decoded[0]:
			return decoded
		result[key] = decoded[1]
	return [true, result]
