class_name AxisSlider
extends HBoxContainer

# Jedna oś doktryny: nazwy obu końców, strzałki wyboru kierunku i pasek z położeniem.
# Na pasku: koło = teraz, kreska = na początku gry (od niej frakcje liczą niezadowolenie),
# kółko i romb = położenie po edykcie i po soborze w wybranym kierunku, szara kreska = środek osi.
signal direction_chosen(direction: int)	# 0 = wybór cofnięty

const DOT_RADIUS := 5.0

var _value: float = 50.0
var _baseline: float = 50.0
var _after: Array[float] = []
var _direction: int = 0

@onready var _left: Button = %LeftButton
@onready var _right: Button = %RightButton
@onready var _track: Control = %Track

func _ready() -> void:
	_left.pressed.connect(choose.bind(-1))
	_right.pressed.connect(choose.bind(1))
	_track.draw.connect(_draw_track)

func set_poles(low: String, high: String) -> void:
	(%LowLabel as Label).text = low
	(%HighLabel as Label).text = high
	_left.tooltip_text = "W stronę: " + low
	_right.tooltip_text = "W stronę: " + high
	_left.accessibility_name = _left.tooltip_text
	_right.accessibility_name = _right.tooltip_text

# Ponowne wskazanie tego samego kierunku cofa wybór.
func choose(direction: int) -> void:
	emit_signal("direction_chosen", 0 if direction == _direction else direction)

# after: położenia po edykcie i po soborze; puste, gdy na tej osi nic nie wybrano.
func show_axis(value: float, baseline: float, direction: int, after: Array[float]) -> void:
	_value = value
	_baseline = baseline
	_direction = direction
	_after = after
	_left.set_pressed_no_signal(direction == -1)
	_right.set_pressed_no_signal(direction == 1)
	(%ValueLabel as Label).text = str(roundi(value))
	_track.tooltip_text = "Teraz %d, na początku %d." % [roundi(value), roundi(baseline)]
	if not after.is_empty():
		_track.tooltip_text += " Po edykcie %d, po soborze %d." % [roundi(after[0]), roundi(after[1])]
	_track.queue_redraw()

# Gdy w tej turze niczego już nie da się zmienić, strzałki nie przyjmują wyboru.
func set_locked(locked: bool) -> void:
	_left.disabled = locked
	_right.disabled = locked

func _x(value: float) -> float:
	return DOT_RADIUS + (_track.size.x - 2.0 * DOT_RADIUS) * value / 100.0

func _draw_track() -> void:
	var y := _track.size.y * 0.5
	var ink := UIConstants.COLOR_INK
	_track.draw_line(Vector2(_x(0.0), y), Vector2(_x(100.0), y), UIConstants.COLOR_AXIS_LINE, 2.0)
	_track.draw_line(Vector2(_x(50.0), y - 5.0), Vector2(_x(50.0), y + 5.0), UIConstants.COLOR_AXIS_LINE, 2.0)
	_track.draw_line(Vector2(_x(_baseline), y - 11.0), Vector2(_x(_baseline), y + 11.0), ink, 2.0)
	for value: float in _after:
		_track.draw_line(Vector2(_x(_value), y), Vector2(_x(value), y), UIConstants.COLOR_AXIS_CHANGE, 3.0)
	if not _after.is_empty():
		var council := Vector2(_x(_after[1]), y)
		var diamond := PackedVector2Array([council + Vector2(0, -7), council + Vector2(7, 0), council + Vector2(0, 7), council + Vector2(-7, 0)])
		_track.draw_colored_polygon(diamond, UIConstants.COLOR_AXIS_CHANGE)
		_track.draw_circle(Vector2(_x(_after[0]), y), 4.0, UIConstants.COLOR_WINDOW)
		_track.draw_arc(Vector2(_x(_after[0]), y), 4.0, 0.0, TAU, 20, UIConstants.COLOR_AXIS_CHANGE, 2.0, true)
	_track.draw_circle(Vector2(_x(_value), y), DOT_RADIUS, ink, true, -1.0, true)
