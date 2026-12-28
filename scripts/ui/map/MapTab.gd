class_name MapTab
extends Control

signal navigate_to_diplomacy(religion_id: String)
signal state_changed
signal province_defended

var state: Node = null

@onready var _map_view: MapView = %MapView
@onready var _detail_panel: ProvinceDetailPanel = %DetailPanel
@onready var _close_button: Button = %CloseButton

func _ready() -> void:
	_map_view.province_selected.connect(_on_province_selected)
	_map_view.selection_cleared.connect(close_panel)
	_close_button.pressed.connect(close_panel)
	_detail_panel.navigate_to_diplomacy.connect(_on_navigate)
	_detail_panel.war_declared.connect(func(_defender_id: String, _cb: String): emit_signal("state_changed"))
	_detail_panel.province_attacked.connect(func(_province_id: String): emit_signal("state_changed"))
	_detail_panel.missionaries_sent.connect(func(_target_id: String): emit_signal("state_changed"))
	_detail_panel.preachers_sent.connect(func(_province_id: String): emit_signal("state_changed"))
	_detail_panel.own_action_used.connect(func(_province_id: String): emit_signal("state_changed"))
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

func _on_province_selected(province_id: String) -> void:
	_detail_panel.set_province(province_id)
	_close_button.visible = true
	_map_view.covered_right = _detail_panel.size.x
	_map_view.reveal(province_id)

func close_panel() -> void:
	_detail_panel.clear()
	_close_button.visible = false
	_map_view.covered_right = 0.0
	_map_view.set_selected_id("")
	if _map_view.get_focus_mode_with_override() != Control.FOCUS_NONE:
		_map_view.grab_focus()	# fokus był na × albo w panelu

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

