class_name WorldTab
extends Control

signal state_changed
signal confirm_closed(by_key: bool)
signal religion_shown(religion_id: String)

var state: Node = null

@onready var _scroll: ScrollContainer = %Scroll
@onready var _conflict: ConflictSection = %ConflictSection
@onready var _list: RelationList = %RelationList
@onready var _action_panel: ActionPanel = %ActionPanel

func _ready() -> void:
	_list.religion_selected.connect(_on_religion_selected)
	_action_panel.state_changed.connect(_on_state_changed)
	_action_panel.confirm_closed.connect(func(by_key: bool) -> void: emit_signal("confirm_closed", by_key))
	_conflict.state_changed.connect(_on_state_changed)

func bind_state(s: Node) -> void:
	state = s
	_conflict.bind_state(s)
	_list.bind_state(s)
	_action_panel.bind_state(s)
	_auto_select_first()

func refresh() -> void:
	if state == null:
		return
	_conflict.refresh()
	_list.refresh()
	if _action_panel.target_id == "" or state.get_religion(_action_panel.target_id) == null:
		_auto_select_first()
	else:
		_action_panel.refresh()

func _auto_select_first() -> void:
	var player_id: String = state.player_religion_id
	for r: Religion in state.all_religions():
		if r.id != player_id:
			_on_religion_selected(r.id)
			return

func _on_religion_selected(id: String) -> void:
	_list.set_selected(id)
	_action_panel.set_target(id)
	emit_signal("religion_shown", id)

func shown_religion() -> String:
	return _action_panel.target_id

func preselect_religion(religion_id: String) -> void:
	if state == null:
		return
	if state.get_religion(religion_id) == null:
		return
	_on_religion_selected(religion_id)
	_show_selected.call_deferred()

# Wybór spoza okna (mapa, ostrzeżenie): jej nazwa i paski mają być widoczne, choćby okno było przewinięte.
func _show_selected() -> void:
	var view := _scroll.get_global_rect()
	for path: String in ["%TargetNameLabel", "%Bars"]:
		if not view.encloses((_action_panel.get_node(path) as Control).get_global_rect()):
			_scroll.scroll_vertical = int(_list.position.y)
			return

func _on_state_changed() -> void:
	refresh()
	emit_signal("state_changed")
