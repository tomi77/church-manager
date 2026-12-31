class_name AxisSlider
extends VBoxContainer

# Jedna oś doktryny: nazwy obu końców, strzałki wyboru kierunku i pasek z położeniem, a pod nimi
# linia o skutkach krańców. Na pasku nawiasy [ ] to progi, od których i do których działają.
# Na pasku: koło = teraz, kreska = na początku gry (od niej frakcje liczą niezadowolenie),
# kółko i romb = położenie po edykcie i po soborze w wybranym kierunku, szara kreska = środek osi.
signal direction_chosen(direction: int)	# 0 = wybór cofnięty

const DOT_RADIUS := 5.0
const THRESHOLD_HALF := 8.0
const THRESHOLD_CAP := 4.0

var _value: float = 50.0
var _baseline: float = 50.0
var _after: Array[float] = []
var _direction: int = 0
var _religion_id: String = ""
var _limits: String = ""	# skutki obu krańców, do podpowiedzi paska

@onready var _left: Button = %LeftButton
@onready var _right: Button = %RightButton
@onready var _track: Control = %Track

func _ready() -> void:
	_left.pressed.connect(choose.bind(-1))
	_right.pressed.connect(choose.bind(1))
	_track.draw.connect(_draw_track)
	# Niższe strzałki, żeby linie o skutkach zmieściły się w oknie 1280x720.
	UIConstants.compact_button(_left)
	UIConstants.compact_button(_right)

func set_poles(low: String, high: String) -> void:
	(%LowLabel as Label).text = low
	(%HighLabel as Label).text = high
	_left.tooltip_text = "W stronę: " + low
	_right.tooltip_text = "W stronę: " + high
	_left.accessibility_name = _left.tooltip_text
	_right.accessibility_name = _right.tooltip_text

# Religia gracza: od niej zależą nazwy edyktu i soboru w podpowiedzi.
func set_action_names(religion_id: String) -> void:
	_religion_id = religion_id

func set_limits(text: String) -> void:
	_limits = text

func show_effects(text: String) -> void:
	(%EffectsLabel as Label).text = text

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
	(%ValueLabel as Label).text = DoctrineTexts.axis_value(value)
	_track.tooltip_text = "Teraz %s, na początku %s." % [DoctrineTexts.axis_value(value), DoctrineTexts.axis_value(baseline)]
	if not after.is_empty():
		_track.tooltip_text += " Po %s %s, po %s %s." % [
			ActionNames.word(_religion_id, "edict_loc"), DoctrineTexts.axis_value(after[0]),
			ActionNames.word(_religion_id, "council_loc"), DoctrineTexts.axis_value(after[1])]
	if _limits != "":
		_track.tooltip_text += "\n" + _limits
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
	_draw_threshold(DoctrineEffects.LOW, -1.0)
	_draw_threshold(DoctrineEffects.HIGH, 1.0)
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

# Nawias otwarty w stronę krańca: „]” przy dolnym progu, „[” przy górnym.
func _draw_threshold(value: float, toward: float) -> void:
	var x := _x(value)
	var y := _track.size.y * 0.5
	var cap := Vector2(toward * THRESHOLD_CAP, 0.0)
	_track.draw_polyline(PackedVector2Array([Vector2(x, y - THRESHOLD_HALF) + cap, Vector2(x, y - THRESHOLD_HALF),
		Vector2(x, y + THRESHOLD_HALF), Vector2(x, y + THRESHOLD_HALF) + cap]), UIConstants.COLOR_INK, 1.0)
