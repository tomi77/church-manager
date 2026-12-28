class_name MapSymbols
extends RefCounted

# Rysunki terenu jako siatki: każdy rodzaj powstaje raz, a mapa powiela go przez MultiMesh.
# Jednostka to piksel przy skali 1; środek symbolu leży w (0, 0), a podstawa około y = 6.

const INK := Color("3b2c1c")

static var _multimeshes: Dictionary = {}	# "zestaw/rodzaj" → MultiMesh

static func multimesh(set_name: String, kind: String) -> MultiMesh:
	var key := set_name + "/" + kind
	if not _multimeshes.has(key):
		var flat: Array = MapGeometry.shared().symbols[set_name][kind]
		var mm := MultiMesh.new()
		mm.mesh = _mesh(kind)
		mm.instance_count = flat.size() / 3
		for i in mm.instance_count:
			var s: float = flat[i * 3 + 2]
			mm.set_instance_transform_2d(i, Transform2D(0.0, Vector2(s, s), 0.0, Vector2(flat[i * 3], flat[i * 3 + 1])))
		_multimeshes[key] = mm
	return _multimeshes[key]

static func _mesh(kind: String) -> ArrayMesh:
	var p := Pen.new()
	match kind:
		"mountain", "mountain_snow":
			p.shape([-13, 6, -6, -5, -2, -13, 3, -7, 13, 6], Color("cdb98c"))
			p.fill([-2, -13, 3, -7, 13, 6, 2, 6, 0, -3], Color("94805a"))
			if kind == "mountain_snow":
				p.shape([-5, -7, -2, -13, 2.4, -7.6, 0, -6, -2, -8], Color("f6f1e2"), 0.7)
			p.line([-13, 6, -6, -5, -2, -13, 3, -7, 13, 6], INK, 1.1)
		"tree":
			p.line([0, 6, 0, -1], INK, 1.3)
			p.disc(Vector2(0, -5), 5.2, Color("7f9150"))
			p.fill_disc(Vector2(1.6, -3.6), 3.0, Color("627440"))
		"pine":
			p.line([0, 6, 0, 0], INK, 1.3)
			p.shape([-5, 2, 0, -13, 5, 2], Color("5f7a4a"))
		"cypress":
			p.line([0, 6, 0, 1], INK, 1.3)
			p.shape([-2.6, 2, -2, -6, 0, -12, 2, -6, 2.6, 2], Color("64784a"))
		"palm":
			p.line([0, 6, 1, -6], Color("7a5a34"), 1.7)
			for tip: Vector2 in [Vector2(-7, -5), Vector2(-5, -11), Vector2(1, -13), Vector2(7, -11), Vector2(8, -5)]:
				p.line([1, -7, tip.x, tip.y], Color("5f7a3c"), 1.8)
		"dune":
			p.arc(Vector2.ZERO, 9.0, PI * 1.12, PI * 1.75, Color("a37c45"), 1.4)
			p.arc(Vector2(9, 2), 7.0, PI * 1.15, PI * 1.85, Color("a37c45"), 1.2)
		"field":
			for i in 3:
				p.line([-10, -1 + i * 3.4, 10, -1 + i * 3.4], Color("a37c45"), 1.2)
				for k in 5:
					p.line([-9 + k * 4.4, -1 + i * 3.4, -8 + k * 4.4, -5 + i * 3.4], Color("c79a34"), 1.3)
		"boat":
			p.shape([-11, 0, 11, 0, 7, 5, -7, 5], Color("8a6236"))
			p.line([0, 0, 0, -15], INK, 1.2)
			p.shape([1, -14, 10, -7, 1, -3], Color("f0e4c4"))
	return p.finish()

# Zbiera trójkąty z kolorami wierzchołków. Korzysta z niej też MapFigures.
class Pen:
	var _points := PackedVector2Array()
	var _colors := PackedColorArray()

	func shape(flat: Array, color: Color, width := 1.1) -> void:
		fill(flat, color)
		line(flat + [flat[0], flat[1]], MapSymbols.INK, width)

	func fill(flat: Array, color: Color) -> void:
		var points := _unpack(flat)
		for i in Geometry2D.triangulate_polygon(points):
			_add(points[i], color)

	func line(flat: Array, color: Color, width: float) -> void:
		var points := _unpack(flat)
		for i in points.size() - 1:
			var side := (points[i + 1] - points[i]).normalized().orthogonal() * width * 0.5
			for v: Vector2 in [points[i] + side, points[i] - side, points[i + 1] + side,
					points[i + 1] + side, points[i] - side, points[i + 1] - side]:
				_add(v, color)

	func arc(center: Vector2, radius: float, from: float, to: float, color: Color, width: float) -> void:
		var flat: Array = []
		for i in 9:
			var v := center + Vector2.from_angle(lerpf(from, to, i / 8.0)) * radius
			flat.append_array([v.x, v.y])
		line(flat, color, width)

	func disc(center: Vector2, radius: float, color: Color) -> void:
		fill_disc(center, radius + 0.8, MapSymbols.INK)
		fill_disc(center, radius, color)

	func fill_disc(center: Vector2, radius: float, color: Color) -> void:
		ellipse(center, Vector2(radius, radius), color)

	func ellipse(center: Vector2, radii: Vector2, color: Color) -> void:
		for i in 12:
			_add(center, color)
			_add(center + Vector2.from_angle(TAU * i / 12.0) * radii, color)
			_add(center + Vector2.from_angle(TAU * (i + 1) / 12.0) * radii, color)

	func finish() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _points
		arrays[Mesh.ARRAY_COLOR] = _colors
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
		return mesh

	func _add(v: Vector2, color: Color) -> void:
		_points.append(v)
		_colors.append(color)

	func _unpack(flat: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in range(0, flat.size(), 2):
			out.append(Vector2(flat[i], flat[i + 1]))
		return out
