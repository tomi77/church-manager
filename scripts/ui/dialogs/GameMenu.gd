class_name GameMenu
extends Control

# Menu gry: powrót, „Pierwsze kroki”, zakończenie partii i wyjście (spec 26). Pyta w tym samym okienku, bo partii nie da się odzyskać.

signal resumed
signal first_steps_chosen
signal page_changed	# pod kursorem leżą teraz inne przyciski
signal end_game_chosen
signal quit_chosen

# W przeglądarce quit() zatrzymuje grę, ale karta zostaje otwarta z martwym obrazem.
static var quit_available: bool = not OS.has_feature("web")

var needs_confirmation: bool = true	# rozstrzygnięta partia nie ma czego stracić
var first_steps_available: bool = true	# po końcu gry i po klęsce nie ma listy

var _chosen: String = ""	# sygnał, który wyśle przycisk potwierdzenia

@onready var _menu_page: Control = %MenuPage
@onready var _confirm_page: Control = %ConfirmPage
@onready var _confirm_title: Label = %ConfirmTitle
@onready var _confirm: Button = %ConfirmButton
@onready var _cancel: Button = %CancelButton
@onready var _resume: Button = %ResumeButton

func _ready() -> void:
	%BackgroundDim.color = UIConstants.COLOR_MODAL_DIM
	_resume.pressed.connect(func() -> void: emit_signal("resumed"))
	%FirstStepsButton.pressed.connect(func() -> void: emit_signal("first_steps_chosen"))
	%FirstStepsButton.visible = first_steps_available
	%EndGameButton.pressed.connect(_choose.bind("end_game_chosen", "Zakończyć partię?", %EndGameButton.text))
	%QuitButton.pressed.connect(_choose.bind("quit_chosen", "Wyjść z gry?", %QuitButton.text))
	%QuitButton.visible = quit_available
	_confirm.pressed.connect(func() -> void: emit_signal(_chosen))
	_cancel.pressed.connect(_show_page.bind(_menu_page))
	_menu_page.visible = true
	_confirm_page.visible = false

func focus_default_button() -> void:
	(_cancel if _confirm_page.visible else _resume).grab_focus()

func _choose(signal_name: String, question: String, action_name: String) -> void:
	if not needs_confirmation:
		emit_signal(signal_name)
		return
	_chosen = signal_name
	_confirm_title.text = question
	_confirm.text = action_name
	_show_page(_confirm_page)

func _show_page(page: Control) -> void:
	_menu_page.visible = page == _menu_page
	_confirm_page.visible = page == _confirm_page
	emit_signal("page_changed")

# W czasie blokady kliknięć MainShell wyłącza fokus; wtedy Esc też nie działa.
func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or _resume.get_focus_mode_with_override() == Control.FOCUS_NONE:
		return
	get_viewport().set_input_as_handled()
	if _confirm_page.visible:
		_show_page(_menu_page)
	else:
		emit_signal("resumed")
