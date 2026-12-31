class_name MapTab
extends Control

signal navigate_to_diplomacy(religion_id: String)
signal state_changed
signal province_defended
signal province_opened
signal province_closed
signal religion_picked(religion_id: String)

var state: Node = null

@onready var _map_view: MapView = %MapView
@onready var _detail_panel: ProvinceDetailPanel = %DetailPanel
@onready var _close_button: Button = %CloseButton

func _ready() -> void:
	_map_view.province_selected.connect(_on_province_selected)
	_map_view.selection_cleared.connect(close_panel)
	_map_view.religion_picked.connect(func(id: String) -> void: emit_signal("religion_picked", id))
	_close_button.pressed.connect(close_panel)
	_detail_panel.navigate_to_diplomacy.connect(_on_navigate)
	_detail_panel.war_declared.connect(func(_defender_id: String, _cb: String): emit_signal("state_changed"))
	_detail_panel.province_attacked.connect(func(_province_id: String): emit_signal("state_changed"))
	_detail_panel.missionaries_sent.connect(func(_target_id: String): emit_signal("state_changed"))
	_detail_panel.preachers_sent.connect(func(_province_id: String): emit_signal("state_changed"))
	_detail_panel.own_action_used.connect(func(_province_id: String): emit_signal("state_changed"))
	_detail_panel.feast_started.connect(func(_province_id: String): emit_signal("state_changed"))
	_detail_panel.temple_ordered.connect(func(_province_id: String): emit_signal("state_changed"))
	_detail_panel.prayed.connect(func(_province_id: String): emit_signal("state_changed"))
	_detail_panel.aid_sent.connect(func(_province_id: String): emit_signal("state_changed"))
	_detail_panel.province_defended.connect(_on_province_defended)

func bind_state(s: Node) -> void:
	state = s
	_map_view.bind_state(s)
	_detail_panel.bind_state(s)

func refresh() -> void:
	if state == null:
		return
	_map_view.refresh()
	if _detail_panel.current_province_id != "":
		_detail_panel.refresh()

# Pasek na górze gry leży nad mapą i nad panelem prowincji.
func set_covered_top(height: float) -> void:
	_map_view.covered_top = height
	_detail_panel.offset_top = height

# Szerokość okna MainShell nad mapą; panel prowincji ustawia ją sam.
func set_covered_right(width: float) -> void:
	_map_view.covered_right = width

# Lista „Pierwsze kroki” nad lewym brzegiem mapy.
func set_covered_left(width: float) -> void:
	_map_view.covered_left = width

# Religia wybrana w oknie Świat; "" = okno zamknięte.
func show_religion(religion_id: String) -> void:
	_map_view.show_religion(religion_id)

func reveal_religion(religion_id: String) -> void:
	_map_view.reveal_religion(religion_id)

func set_alerts_height(height: float) -> void:
	_map_view.alerts_height = height

func covered_right() -> float:
	return _map_view.covered_right

func close_button() -> Button:
	return _close_button

func release_press() -> void:
	_map_view.release_press()

func focus_map() -> void:
	_map_view.grab_focus()

func has_open_province() -> bool:
	return _detail_panel.visible

func open_province_id() -> String:
	return _detail_panel.current_province_id

func open_province(province_id: String) -> void:
	_map_view.set_selected_id(province_id)
	_on_province_selected(province_id)

func show_action(task_id: String) -> void:
	_detail_panel.show_action(task_id)

func _on_province_selected(province_id: String) -> void:
	_detail_panel.set_province(province_id)
	_map_view.covered_right = _detail_panel.size.x
	emit_signal("province_opened")	# MainShell układa ostrzeżenia, zanim mapa pokaże miasto
	_map_view.reveal(province_id)

func close_panel() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	var focus_lost := focused != null and _detail_panel.is_ancestor_of(focused)	# fokus był na × albo w panelu
	_detail_panel.clear()
	_map_view.covered_right = 0.0
	_map_view.set_selected_id("")
	if focus_lost and _map_view.get_focus_mode_with_override() != Control.FOCUS_NONE:
		_map_view.grab_focus()
	emit_signal("province_closed")

# Okienka MainShell wyłączają fokus pod sobą; wtedy Esc nie należy do mapy.
func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and is_visible_in_tree() and _detail_panel.visible \
			and _map_view.get_focus_mode_with_override() != Control.FOCUS_NONE:
		close_panel()
		get_viewport().set_input_as_handled()

# Najpierw odświeżenie, żeby blokada wejścia z MainShell leżała nad nowym układem.
func _on_province_defended(_province_id: String) -> void:
	emit_signal("state_changed")
	emit_signal("province_defended")

func _on_navigate(religion_id: String) -> void:
	emit_signal("navigate_to_diplomacy", religion_id)

