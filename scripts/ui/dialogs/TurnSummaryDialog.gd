class_name TurnSummaryDialog
extends Control

signal closed

const KEY_SCROLL_STEP: int = 40

@onready var _title: Label = %TitleLabel
@onready var _scroll: ScrollContainer = %Scroll
@onready var _own: Label = %OwnLabel
@onready var _world_box: VBoxContainer = %WorldBox
@onready var _world: Label = %WorldLabel
@onready var _close_btn: Button = %CloseButton

func _ready() -> void:
	%BackgroundDim.color = UIConstants.COLOR_MODAL_DIM
	_close_btn.pressed.connect(func() -> void: emit_signal("closed"))
	_scroll.gui_input.connect(_on_scroll_input)

# ScrollContainer sam nie reaguje na strzałki. Na końcu listy strzałka przenosi fokus dalej.
func _on_scroll_input(event: InputEvent) -> void:
	var direction := 0
	if event.is_action_pressed("ui_down", true):
		direction = 1
	elif event.is_action_pressed("ui_up", true):
		direction = -1
	if direction == 0:
		return
	var before := _scroll.scroll_vertical
	_scroll.scroll_vertical += direction * KEY_SCROLL_STEP
	if _scroll.scroll_vertical != before:
		_scroll.accept_event()

# Po dodaniu do drzewa; summary z TurnSummary.build, turn = tura, która się skończyła.
func show_summary(summary: Dictionary, turn: int) -> void:
	_title.text = "Podsumowanie tury %d" % turn
	_own.text = "\n".join(summary["own"])
	_own.visible = not summary["own"].is_empty()
	_world.text = "\n".join(summary["world"])
	_world_box.visible = not summary["world"].is_empty()

func focus_close_button() -> void:
	_close_btn.grab_focus()
