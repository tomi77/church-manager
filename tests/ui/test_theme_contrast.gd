extends GutTest

# Spec 25: napisy muszą być czytelne na swoim tle w obu motywach (pergamin i skóra).

const THEMES := {
	"pergamin": preload("res://assets/ui/manuscript_theme.tres"),
	"skóra": preload("res://assets/ui/leather_theme.tres"),
}
const TEXT := 4.5
const LARGE := 3.0	# duże nagłówki i nieaktywne przyciski

func _luminance(color: Color) -> float:
	var c := color.srgb_to_linear()
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b

func _ratio(a: Color, b: Color) -> float:
	var x := _luminance(a)
	var y := _luminance(b)
	return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)

func _check(theme_name: String, what: String, ink: Color, ground: Color, required: float) -> void:
	assert_gte(_ratio(ink, ground), required, "%s, %s: %.2f" % [theme_name, what, _ratio(ink, ground)])

func test_labels_are_readable_on_every_panel() -> void:
	for theme_name: String in THEMES:
		var theme: Theme = THEMES[theme_name]
		for box: Array in [["panel", "PanelContainer"], ["panel", "SelectedPanel"], ["panel", "ListItem"], ["panel", "ListSelected"],
				["panel", "MapPanel"], ["panel", "TopBar"], ["panel", "AcceptDialog"]]:
			var ground: Color = theme.get_stylebox(box[0], box[1]).bg_color
			for type: String in ["Label", "Caption", "Warning", "Heading", "Title", "Metric"]:
				var large: bool = type in ["Heading", "Title", "Metric"]
				_check(theme_name, "%s na %s" % [type, box[1]], theme.get_color("font_color", type), ground, LARGE if large else TEXT)
		_check(theme_name, "podpowiedź", theme.get_color("font_color", "TooltipLabel"), theme.get_stylebox("panel", "TooltipPanel").bg_color, TEXT)

func test_button_labels_are_readable_in_every_state() -> void:
	for theme_name: String in THEMES:
		var theme: Theme = THEMES[theme_name]
		for type: String in ["Button", "PrimaryButton", "AlertButton"]:
			for row: Array in [["font_color", "normal"], ["font_hover_color", "hover"], ["font_pressed_color", "pressed"],
					["font_hover_pressed_color", "pressed"],
					["font_focus_color", "normal"], ["font_disabled_color", "disabled"]]:
				assert_true(theme.has_color(row[0], "Button"), "%s: brak %s, silnik weźmie biel" % [theme_name, row[0]])
				var ink_type := type if theme.has_color(row[0], type) else "Button"
				var box_type := type if theme.has_stylebox(row[1], type) else "Button"
				_check(theme_name, "%s %s" % [type, row[1]], theme.get_color(row[0], ink_type),
					theme.get_stylebox(row[1], box_type).bg_color, LARGE if row[1] == "disabled" else TEXT)

func test_war_count_is_readable_on_the_top_bar() -> void:
	var ground: Color = THEMES["skóra"].get_stylebox("panel", "TopBar").bg_color
	for color: Color in [UIConstants.COLOR_WARS_ACTIVE, UIConstants.COLOR_WARS_IDLE]:
		_check("skóra", "liczba wojen", color, ground, TEXT)

func test_labels_over_the_map_do_not_let_it_through() -> void:
	for type: String in ["AlertButton", "AlertLabel"]:
		assert_eq(THEMES["pergamin"].get_stylebox("normal", type).bg_color.a, 1.0, type)

func test_forecast_colors_are_readable_in_the_window() -> void:
	for color: Color in [UIConstants.COLOR_AXIS_CHANGE, UIConstants.COLOR_CALMER]:
		_check("pergamin", "prognoza", color, UIConstants.COLOR_WINDOW, TEXT)
	assert_gte(_ratio(UIConstants.COLOR_AXIS_LINE, UIConstants.COLOR_WINDOW), LARGE, "oś")

func test_tension_bars_stand_out_from_their_track() -> void:
	var track: Color = THEMES["pergamin"].get_stylebox("background", "ProgressBar").bg_color
	for phase: int in UIConstants.FACTION_PHASE_COLORS:
		assert_gt(_ratio(UIConstants.FACTION_PHASE_COLORS[phase], track), LARGE, "faza %d" % phase)

func _sorted(names: PackedStringArray) -> Array:
	var list := Array(names)
	list.sort()
	return list

func test_both_themes_define_the_same_items() -> void:
	var light: Theme = THEMES["pergamin"]
	var dark: Theme = THEMES["skóra"]
	var types := _sorted(light.get_type_list())
	assert_eq(_sorted(dark.get_type_list()), types, "lista typów")
	for type: String in types:
		assert_eq(dark.get_type_variation_base(type), light.get_type_variation_base(type), "%s: baza odmiany" % type)
		for kind: String in ["color", "stylebox", "font_size", "font", "constant"]:
			var method := "get_%s_list" % kind
			assert_eq(_sorted(dark.call(method, type)), _sorted(light.call(method, type)), "%s: %s" % [type, kind])
