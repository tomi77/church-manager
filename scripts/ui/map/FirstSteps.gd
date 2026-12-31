class_name FirstSteps
extends PanelContainer

# Lista „Pierwsze kroki” nad mapą (spec 23, etap 9c-2). Postęp należy do jednej partii: bind_state
# zaczyna od zera, a zapis partii przechowuje go przez progress i restore. Zadania i teksty są w TutorialTexts.

signal task_chosen(task: Dictionary)
signal dismissed
signal progress_changed	# zwinięcie i zamknięcie, których powłoka inaczej nie zauważy
signal layout_changed	# zmieniło się to, ile mapy zasłania

const WIDTH: float = 340.0
const MARGIN: float = 12.0	# od lewej krawędzi ekranu

var state: Node = null
var done: Dictionary = {}	# id zadania → true; raz odhaczone zostaje
var closed: bool = false
var collapsed: bool = false
var _blocked: bool = false	# pod oknem, panelem prowincji i po rozstrzygnięciu listy nie ma
var _rows_by_id: Dictionary = {}	# id → {"box", "button", "why"}
var _top: float = 0.0
var _bottom: float = 0.0

@onready var _title: Label = %TitleLabel
@onready var _collapse: Button = %CollapseButton
@onready var _close: Button = %CloseButton
@onready var _scroll: ScrollContainer = %Scroll
@onready var _rows: VBoxContainer = %Rows

func _ready() -> void:
	visible = false
	_collapse.pressed.connect(_toggle)
	_close.pressed.connect(_on_close)
	_rows.minimum_size_changed.connect(_fit)

func bind_state(s: Node) -> void:
	state = s
	done = {}
	closed = false
	collapsed = false
	for row: Dictionary in _rows_by_id.values():
		_rows.remove_child(row["box"])
		row["box"].queue_free()
	_rows_by_id = {}
	if state != null and state.get_player_religion() != null:
		for id: String in TutorialTexts.task_ids(state):
			_add_row(id)

func _add_row(id: String) -> void:
	var box := VBoxContainer.new()
	box.name = id
	box.add_theme_constant_override("separation", 0)
	var button := Button.new()
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.clip_text = true
	button.pressed.connect(func() -> void: emit_signal("task_chosen", TutorialTexts.task(state, id)))
	var why := Label.new()
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	why.add_theme_font_size_override("font_size", 13)
	box.add_child(button)
	box.add_child(why)
	_rows.add_child(box)
	UIConstants.compact_button(button)
	_rows_by_id[id] = {"box": box, "button": button, "why": why}

func progress() -> Dictionary:
	return {"done": done.keys(), "closed": closed, "collapsed": collapsed}

# Dane z pliku zapisu; czego w nich nie ma, zostaje bez zmian.
func restore(saved: Dictionary) -> void:
	var ids: Variant = saved.get("done")
	if ids is Array:
		for id: Variant in ids:
			if _rows_by_id.has(id):
				done[id] = true
	closed = saved.get("closed", closed) == true
	collapsed = saved.get("collapsed", collapsed) == true

# Odhacza to, co widać w stanie gry. Po ostatnim zadaniu lista znika sama, ale tylko raz.
func observe() -> void:
	if state == null:
		return
	for id: String in _rows_by_id:
		if not done.has(id) and TutorialTexts.is_done(state, id):
			_mark(id)

func note_province_opened(province_id: String) -> void:
	if _rows_by_id.has(TutorialTexts.PROVINCE) and province_id in TutorialTexts.wanted_provinces(state):
		_mark(TutorialTexts.PROVINCE)

func note_window(tab_id: String) -> void:
	if tab_id == "factions" and _rows_by_id.has(TutorialTexts.FACTIONS):
		_mark(TutorialTexts.FACTIONS)

func _mark(id: String) -> void:
	if done.has(id):
		return
	done[id] = true
	if done.size() == _rows_by_id.size():
		closed = true

func set_blocked(blocked: bool) -> void:
	_blocked = blocked
	_render()

# „Pierwsze kroki” w menu gry.
func reopen() -> void:
	closed = false
	collapsed = false
	_render()

func row_button(id: String) -> Button:
	return _rows_by_id[id]["button"]

# Pierwsze zadanie do zrobienia, a gdy takiego nie ma, ×.
func default_button() -> Button:
	for row: Dictionary in _rows_by_id.values():
		if not row["button"].disabled:
			return row["button"]
	return _close

# Pas mapy od lewej krawędzi, którego nie widać spod rozwiniętej listy.
func covered_width() -> float:
	return MARGIN + size.x if visible and not collapsed else 0.0

# Miejsce pod ostrzeżeniami i nad przyciskami mapy.
func fit(top: float, bottom: float) -> void:
	_top = top
	_bottom = bottom
	_fit()

func _render() -> void:
	visible = state != null and not _rows_by_id.is_empty() and not closed and not _blocked
	if not visible:
		emit_signal("layout_changed")
		return
	_title.text = "Pierwsze kroki (%d/%d)" % [done.size(), _rows_by_id.size()]
	_collapse.text = "▸" if collapsed else "▾"
	_collapse.tooltip_text = "Rozwiń listę" if collapsed else "Zwiń listę"
	_scroll.visible = not collapsed
	for id: String in _rows_by_id:
		var row: Dictionary = _rows_by_id[id]
		var task := TutorialTexts.task(state, id)
		var finished: bool = done.has(id)
		var title: String = task["title"]
		if not finished and task["cost"] > 0:
			title += " · %d⚑" % task["cost"]
		row["button"].text = ("✓ " if finished else "") + title
		row["button"].disabled = finished or task["target"] == ""
		row["button"].tooltip_text = title
		row["why"].text = task["why"]
		row["why"].visible = not finished
	_fit()

# Kontener sam nie maleje, a przewijanie nie prosi o wysokość treści, więc liczymy ją tutaj.
func _fit() -> void:
	if not is_inside_tree():
		return
	var head: float = get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y
	var content: float = _rows.get_combined_minimum_size().y
	_scroll.custom_minimum_size.y = 0.0 if collapsed else clampf(_bottom - _top - head, 0.0, content)
	offset_left = MARGIN
	offset_top = _top
	offset_bottom = _top
	size = Vector2(WIDTH, 0.0)
	emit_signal("layout_changed")

func _toggle() -> void:
	collapsed = not collapsed
	_render()
	emit_signal("progress_changed")

func _on_close() -> void:
	closed = true
	_render()
	emit_signal("progress_changed")
	emit_signal("dismissed")
