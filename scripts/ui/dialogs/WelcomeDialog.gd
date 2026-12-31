class_name WelcomeDialog
extends Control

# Okno powitalne nowej partii (spec 23, etap 9c-2): kim jesteś, jak wygrasz i co Ci zagraża.

signal closed(hide_next: bool)

@onready var _start: Button = %StartButton
@onready var _hide: CheckBox = %HideCheck

func _ready() -> void:
	%BackgroundDim.color = UIConstants.COLOR_MODAL_DIM
	_start.pressed.connect(_close)

func bind_state(state: Node) -> void:
	var texts := TutorialTexts.welcome(state)
	%IdentityLabel.text = texts["identity"]
	%TraitLabel.text = texts["trait"]
	%GoalLabel.text = texts["goal"]
	%MissingLabel.text = texts["missing"]
	%ThreatsLabel.text = texts["threats"]

func focus_default_button() -> void:
	_start.grab_focus()

func _close() -> void:
	emit_signal("closed", _hide.button_pressed)

# W czasie blokady kliknięć MainShell wyłącza fokus; wtedy Esc też nie działa.
func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or _start.get_focus_mode_with_override() == Control.FOCUS_NONE:
		return
	get_viewport().set_input_as_handled()
	_close()
