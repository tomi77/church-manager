class_name MapFigures
extends RefCounted

# Rysunki ludzików, zwierząt i sprzętów jako siatki. Każda powstaje raz dla danego koloru.
# Jednostka jak w MapSymbols: człowiek ma około 22 wysokości, stopy leżą w y = 9. Wszyscy patrzą w prawo.

const SKIN := Color("e2b88a")
const WOOD := Color("6b4b2c")
const STEEL := Color("d5d6d0")
const CLOTH := Color("f2ead6")

static var _meshes: Dictionary = {}

static func hat_for(religion_id: String, armed: bool) -> String:
	if UIConstants.base_religion(religion_id) in ["islam", "arabian_paganism"]:
		return "turban"
	return "helm" if armed else ""

static func person(color: Color, hat := "", stride := false) -> ArrayMesh:
	return _cached("person %s %s %s" % [color.to_html(), hat, stride], _draw_person.bind(color, hat, stride))

static func _draw_person(p: MapSymbols.Pen, color: Color, hat: String, stride: bool) -> void:
	p.ellipse(Vector2(0, 9), Vector2(6, 1.8), Color(MapSymbols.INK, 0.22))
	var feet: Array = [-4.2, 3.6] if stride else [-2.0, 2.0]
	p.line([-1.4, 5, feet[0], 9], MapSymbols.INK, 1.6)
	p.line([1.4, 5, feet[1], 9], MapSymbols.INK, 1.6)
	p.shape([-2.4, -4, 2.4, -4, 4.2, 6, -4.2, 6], color)
	p.line([-3.2, 1.5, 3.2, 1.5], MapSymbols.INK, 1.0)
	p.disc(Vector2(0, -7), 3.2, SKIN)
	p.fill_disc(Vector2(0.2, -7), 0.5, MapSymbols.INK)
	p.fill_disc(Vector2(2.0, -7), 0.5, MapSymbols.INK)
	match hat:
		"helm":
			p.shape([-3.4, -8, -2, -11, 0, -13.2, 2, -11, 3.4, -8], Color("a9aba6"))
		"hood":
			p.shape([-3.6, -5, -3, -10, 0, -12, 3, -10, 3.4, -8.4, -1.6, -8.6, -2, -5], color.darkened(0.25))
		"straw":
			p.shape([-5, -8, 0, -12, 5, -8], Color("dcb95e"))
		"turban":
			p.disc(Vector2(0, -10), 2.9, CLOTH)

# Przedmioty trzymane w ręce mają uchwyt w (0, 0), żeby obracały się wokół dłoni.
static func prop(kind: String, color := Color.WHITE) -> ArrayMesh:
	return _cached("%s %s" % [kind, color.to_html()], _draw_prop.bind(kind, color))

static func _draw_prop(p: MapSymbols.Pen, kind: String, color: Color) -> void:
	match kind:
		"spear":
			p.line([-8, 0, 12, 0], WOOD, 1.5)
			p.shape([12, -1.8, 17, 0, 12, 1.8], STEEL, 0.8)
		"sword":
			p.line([0, 0, 11, 0], MapSymbols.INK, 3.0)
			p.line([1.5, 0, 10.5, 0], STEEL, 1.8)
			p.line([2, -2.4, 2, 2.4], MapSymbols.INK, 1.3)
		"shield":
			p.disc(Vector2.ZERO, 3.7, color.lightened(0.25))
			p.fill_disc(Vector2.ZERO, 1.1, MapSymbols.INK)
		"spark":
			for i in 7:
				var ray := Vector2.from_angle(TAU * i / 7.0 - 0.4)
				p.line([ray.x * 2.0, ray.y * 2.0, ray.x * 5.6, ray.y * 5.6], Color("c8412a"), 1.5)
		"dust":
			p.ellipse(Vector2.ZERO, Vector2(36, 9), Color(0.62, 0.44, 0.24, 0.30))
		"light":
			for radius: float in [17.0, 13.0, 9.0]:
				p.fill_disc(Vector2.ZERO, radius, Color(1.0, 0.90, 0.55, 0.22))
		"fire":
			p.line([-6, 4, 6, 1], WOOD, 2.2)
			p.line([-6, 1, 6, 4], WOOD, 2.2)
			p.shape([-5, 2, -3, -5, -1.5, -2, 0.5, -11, 3, -3, 5, -6, 5, 2], Color("c8412a"), 0.9)
			p.fill([-2.5, 2, -0.5, -5, 1, -1.5, 2.5, -3, 3, 2], Color("f2b134"))
		"staff":
			p.line([0, 9, 0, -12], WOOD, 1.5)
		"cross":
			p.line([0, 9, 0, -17], WOOD, 1.5)
			p.line([-3, -13, 3, -13], WOOD, 1.5)
		"standard":
			p.line([0, 9, 0, -12], WOOD, 1.5)
			p.disc(Vector2(0, -13), 2.6, Color("e8b84a"))
		"arm":
			p.line([0, 0, 6, -6], MapSymbols.INK, 2.8)
			p.line([0.4, -0.4, 5.6, -5.6], SKIN, 1.6)
		"gift":
			p.shape([-5, -3, 5, -3, 5, 4, -5, 4], Color("a8743c"))
			p.shape([-5.6, -3, -4, -6, 4, -6, 5.6, -3], Color("c08a4a"))
			p.line([0, -6, 0, 4], Color("e8b84a"), 1.8)
			p.line([-5, 0.5, 5, 0.5], Color("e8b84a"), 1.4)
		"hoe":
			p.line([-2, 0, 11, 0], WOOD, 1.5)
			p.line([11, -0.5, 10, 4], MapSymbols.INK, 1.8)
		"crops":
			for i in 3:
				p.line([0, i * 3.2, 20, i * 3.2], Color("8f6a38"), 1.3)
				for k in 4:
					p.line([2 + k * 5, i * 3.2, 3 + k * 5, i * 3.2 - 4.4], Color("c79a34"), 1.4)
		"sheep":
			p.ellipse(Vector2(0, 5.4), Vector2(5.4, 1.4), Color(MapSymbols.INK, 0.2))
			for x: float in [-2.4, 2.4]:
				p.line([x, 2, x, 5.4], MapSymbols.INK, 1.2)
			p.ellipse(Vector2.ZERO, Vector2(5.8, 4.2), MapSymbols.INK)
			p.ellipse(Vector2.ZERO, Vector2(5.0, 3.4), Color("f4eedd"))
			p.disc(Vector2(5, -1.4), 1.9, Color("5d4a38"))
		"camel":
			p.ellipse(Vector2(2, 9), Vector2(11, 1.8), Color(MapSymbols.INK, 0.2))
			for x: float in [-6.0, -3.0, 4.0, 7.0]:
				p.line([x, 1, x, 9], Color("8a6236"), 1.4)
			p.shape([-9, 2, -7, -4, -3, -5, 0, -11, 3, -5, 8, -4, 11, -11, 16, -11, 16, -8, 13, -8, 9, 2], Color("c79a62"))
			p.shape([-5, -4, 5, -4, 4, 1, -4, 1], color.darkened(0.1))
		"boat":
			p.shape([-12, 0, 12, 0, 8, 5, -8, 5], Color("8a6236"))
			p.line([0, 0, 0, -16], MapSymbols.INK, 1.3)
			p.shape([1, -15, 10, -7, 1, -3], color.lightened(0.45))
		"tent":
			p.ellipse(Vector2(0, 9), Vector2(16, 2.4), Color(MapSymbols.INK, 0.2))
			p.shape([-14, 9, 0, -9, 14, 9], CLOTH.darkened(0.06))
			p.fill([-14, 9, 0, -9, -5, 9], color)
			p.fill([5, 9, 0, -9, 14, 9], color)
			p.shape([-3.4, 9, 0, -1, 3.4, 9], WOOD, 0.8)
			p.line([-14, 9, 0, -9, 14, 9], MapSymbols.INK, 1.1)
		"pole":
			p.line([0, 9, 0, -21], WOOD, 1.7)
		"flag":
			p.shape([0, 0, 13, 1.5, 9.5, 4.5, 13, 8, 0, 8], color)

static func _cached(key: String, paint: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var pen := MapSymbols.Pen.new()
		paint.call(pen)
		_meshes[key] = pen.finish()
	return _meshes[key]
