class_name GameMenu
extends Control

# Menu gry: powrót, „Pierwsze kroki”, ekran startowy i wyjście (spec 26 i 27).
# Pyta w tym samym okienku tylko wtedy, gdy partia przepadnie, bo nie jest zapisana.

signal resumed
signal first_steps_chosen
signal page_changed	# pod kursorem leżą teraz inne przyciski
signal end_game_chosen
signal quit_chosen

# W przeglądarce quit() zatrzymuje grę, ale karta zostaje otwarta z martwym obrazem.
static var quit_available: bool = not OS.has_feature("web")

var needs_confirmation: bool = true	# rozstrzygnięta i zapisana partia nie ma czego stracić
var save_text: String = ""
var first_steps_available: bool = true	# po końcu gry i po klęsce nie ma listy

var _chosen: String = ""	# sygnał, który wyśle przycisk potwierdzenia
var _dragging: bool = false

@onready var _menu_page: Control = %MenuPage
@onready var _confirm_page: Control = %ConfirmPage
@onready var _confirm_title: Label = %ConfirmTitle
@onready var _confirm: Button = %ConfirmButton
@onready var _cancel: Button = %CancelButton
@onready var _resume: Button = %ResumeButton
@onready var _volume: HSlider = %VolumeSlider
@onready var _volume_label: Label = %VolumeLabel
@onready var _mute: CheckBox = %MuteCheck

func _ready() -> void:
	%VersionLabel.text = UIConstants.version_text(ProjectSettings.get_setting(UIConstants.VERSION_SETTING, ""))
	%SaveLabel.text = save_text
	%SaveLabel.visible = save_text != ""
	%BackgroundDim.color = UIConstants.COLOR_MODAL_DIM
	_resume.pressed.connect(func() -> void: emit_signal("resumed"))
	%FirstStepsButton.pressed.connect(func() -> void: emit_signal("first_steps_chosen"))
	%FirstStepsButton.visible = first_steps_available
	%EndGameButton.pressed.connect(ask.bind("end_game_chosen"))
	%QuitButton.pressed.connect(ask.bind("quit_chosen"))
	%QuitButton.visible = quit_available
	_confirm.pressed.connect(func() -> void: emit_signal(_chosen))
	_cancel.pressed.connect(_show_page.bind(_menu_page))
	_menu_page.visible = true
	_confirm_page.visible = false
	_wire_sound()

# Dźwięk działa i zapisuje się od razu; próbka gra po puszczeniu suwaka albo po zmianie klawiaturą.
func _wire_sound() -> void:
	_volume.min_value = UserSettings.MIN_VOLUME
	_volume.max_value = UserSettings.MAX_VOLUME
	_volume.set_value_no_signal(Sounds.volume)
	_mute.set_pressed_no_signal(Sounds.muted)
	_show_volume()
	_volume.value_changed.connect(func(value: float) -> void:
		Sounds.set_volume(int(value))
		_show_volume()
		if not _dragging:
			Sounds.play(Sounds.SAMPLE))
	_volume.drag_started.connect(func() -> void: _dragging = true)
	_volume.drag_ended.connect(func(_changed: bool) -> void:
		_dragging = false
		Sounds.play(Sounds.SAMPLE))
	_mute.toggled.connect(Sounds.set_muted)

func _show_volume() -> void:
	_volume_label.text = "%d%%" % int(_volume.value)

func focus_default_button() -> void:
	(_cancel if _confirm_page.visible else _resume).grab_focus()

func ask(signal_name: String) -> void:
	if not needs_confirmation:
		emit_signal(signal_name)
		return
	_chosen = signal_name
	var quitting := signal_name == "quit_chosen"
	_confirm_title.text = "Wyjść z gry?" if quitting else "Wrócić na ekran startowy?"
	_confirm.text = (%QuitButton if quitting else %EndGameButton).text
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
