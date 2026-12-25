class_name TurnSummaryDialog
extends Control

signal closed

@onready var _title: Label = %TitleLabel
@onready var _own: Label = %OwnLabel
@onready var _world_box: VBoxContainer = %WorldBox
@onready var _world: Label = %WorldLabel
@onready var _close_btn: Button = %CloseButton

func _ready() -> void:
	%BackgroundDim.color = UIConstants.COLOR_MODAL_DIM
	_close_btn.pressed.connect(func() -> void: emit_signal("closed"))

# Po dodaniu do drzewa; summary z TurnSummary.build, turn = tura, która się skończyła.
func show_summary(summary: Dictionary, turn: int) -> void:
	_title.text = "Podsumowanie tury %d" % turn
	_own.text = "\n".join(summary["own"])
	_own.visible = not summary["own"].is_empty()
	_world.text = "\n".join(summary["world"])
	_world_box.visible = not summary["world"].is_empty()

func focus_close_button() -> void:
	_close_btn.grab_focus()
