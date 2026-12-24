class_name ManuscriptBackdrop
extends Control

@export var parchment: bool = false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	var ground := UIConstants.COLOR_PARCHMENT if parchment else UIConstants.COLOR_INK
	var ink := UIConstants.COLOR_ORNAMENT
	ink.a = 0.24 if parchment else 0.18
	draw_rect(Rect2(Vector2.ZERO, size), ground)
	for inset in [8.0, 13.0]:
		draw_rect(Rect2(Vector2.ONE * inset, size - Vector2.ONE * inset * 2.0), ink, false, 1.0)
	# Linie rysunku kartograficznego pozostają dyskretne pod treścią.
	for i in range(9):
		var points := PackedVector2Array()
		for j in range(65):
			var x := size.x * float(j) / 64.0
			var y := size.y * float(i + 1) / 10.0 + sin(x * 0.009 + i) * 12.0
			points.append(Vector2(x, y))
		draw_polyline(points, Color(ink, ink.a * 0.25), 1.0, true)
	var center := Vector2(size.x - 100, size.y - 100)
	draw_arc(center, 46, 0, TAU, 64, ink, 1.0, true)
	for i in range(8):
		var direction := Vector2.UP.rotated(i * PI / 4.0)
		draw_line(center - direction * 12, center + direction * 58, ink, 1.0, true)
