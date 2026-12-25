class_name RelationLoader
extends RefCounted

const FIELDS: Array[String] = ["military_tension", "theological_trust", "economic_cooperation"]

# Relacje startowe (spec 05 §4): każda para religii w grze dostaje wartości domyślne, a pary z pliku swoje.
static func apply_from_file(state: Node, path: String) -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		push_error("RelationLoader: cannot read " + path)
		return
	var religions: Array[Religion] = state.all_religions()
	for i in religions.size():
		for j in range(i + 1, religions.size()):
			_apply(state, religions[i].id, religions[j].id, data["default"])
	for pair: Dictionary in data["pairs"]:
		if state.get_religion(pair["a"]) != null and state.get_religion(pair["b"]) != null:
			_apply(state, pair["a"], pair["b"], pair)

static func _apply(state: Node, a: String, b: String, values: Dictionary) -> void:
	var rel := DiplomacyManager.new().get_or_create_relation(state, a, b)
	for field: String in FIELDS:
		if values.has(field):
			rel.set(field, float(values[field]))
