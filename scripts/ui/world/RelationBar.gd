class_name RelationBar
extends HBoxContainer

# Jedna miara relacji (zaufanie, gospodarka, napięcie): nazwa, pasek z kreską najbliższego progu, liczba i opis progu.

@export var title: String = ""
@export var fill_color: Color = Color.WHITE

var _mark: float = -1.0

@onready var _bar: ProgressBar = %Bar

func _ready() -> void:
	(%TitleLabel as Label).text = title
	var fill := _bar.get_theme_stylebox("fill").duplicate() as StyleBoxFlat
	fill.bg_color = fill_color
	_bar.add_theme_stylebox_override("fill", fill)
	_bar.draw.connect(_draw_mark)

# mark: {"at": próg, "text": opis}, z DiplomacyTexts.
func show_value(value: float, mark: Dictionary) -> void:
	_bar.value = value
	(%ValueLabel as Label).text = UIConstants.format_number(value)
	(%MarkLabel as Label).text = mark["text"]
	_mark = mark["at"]
	_bar.queue_redraw()

func _draw_mark() -> void:
	var x := _bar.size.x * _mark / 100.0
	_bar.draw_line(Vector2(x, -3.0), Vector2(x, _bar.size.y + 3.0), UIConstants.COLOR_INK, 2.0)
