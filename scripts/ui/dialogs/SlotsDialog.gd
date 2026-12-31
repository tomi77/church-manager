class_name SlotsDialog
extends Control

# „Twoje partie” na ekranie startowym (spec 27): kontynuacja, nowa gra w pustym miejscu i usuwanie z pytaniem.

signal continue_chosen(slot: int)
signal new_game_chosen(slot: int)
signal quit_chosen

# Po wejściu z gry, po pytaniu i po usunięciu pod kursorem leżą inne przyciski niż przed chwilą.
const GUARD_MSEC := 400

var _guard_until_msec: int = 0
var _to_erase: int = -1
var _errors: Dictionary = {}	# miejsce → powód nieudanego wczytania

@onready var _list_page: Control = %ListPage
@onready var _confirm_page: Control = %ConfirmPage
@onready var _rows: VBoxContainer = %Rows

func _ready() -> void:
	%BackgroundDim.color = UIConstants.COLOR_MODAL_DIM
	%QuitButton.visible = GameMenu.quit_available
	_press(%QuitButton, func() -> void: emit_signal("quit_chosen"))
	_press(%CancelButton, _show_list)
	_press(%EraseButton, _erase)
	_show_list()

func _press(button: Button, action: Callable) -> void:
	button.pressed.connect(func() -> void:
		if Time.get_ticks_msec() >= _guard_until_msec:
			action.call())

func show_error(slot: int, text: String) -> void:
	_errors[slot] = text
	_show_list()

func _show_list() -> void:
	_to_erase = -1
	_list_page.visible = true
	_confirm_page.visible = false
	for row: Node in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	for slot in SaveSlots.COUNT:
		_rows.add_child(_row(slot, SaveSlots.info(slot)))
	_guard()

func _row(slot: int, info: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.name = "Slot%d" % (slot + 1)
	row.custom_minimum_size.y = 56
	row.add_theme_constant_override("separation", 10)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 0)
	row.add_child(texts)
	var error: String = info.get("error", _errors.get(slot, "") if not info.is_empty() else "")
	var title := Label.new()
	title.text = info.get("religion", "Puste miejsce" if info.is_empty() else "Nieczytelna partia")
	texts.add_child(title)
	if not info.is_empty():
		var detail := Label.new()
		detail.add_theme_font_size_override("font_size", 13)
		detail.text = error if error != "" else "Tura %d, zapis: %s" % [info["turn"], date_text(info["saved_at"])]
		texts.add_child(detail)
		if error == "":
			_add_button(row, "ContinueButton", "Kontynuuj", func() -> void: emit_signal("continue_chosen", slot), true)
		_add_button(row, "EraseButton", "Usuń", _ask.bind(slot))
	else:
		_add_button(row, "NewGameButton", "Nowa gra", func() -> void: emit_signal("new_game_chosen", slot))
	return row

func _add_button(row: Control, name_: String, text: String, action: Callable, primary: bool = false) -> void:
	var button := Button.new()
	button.name = name_
	button.text = text
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if primary:
		button.theme_type_variation = &"PrimaryButton"
	_press(button, action)
	row.add_child(button)

static func date_text(unix_time: float) -> String:
	var local := int(unix_time) + int(Time.get_time_zone_from_system()["bias"]) * 60
	var date := Time.get_datetime_dict_from_unix_time(local)
	return "%d.%02d.%d, %d:%02d" % [date["day"], date["month"], date["year"], date["hour"], date["minute"]]

func button(slot: int, name_: String) -> Button:
	return _rows.get_child(slot).get_node_or_null(name_)

func _ask(slot: int) -> void:
	_to_erase = slot
	var info := SaveSlots.info(slot)
	%ConfirmBody.text = "Partii nie da się potem odzyskać." if info.has("error") \
			else "%s, tura %d. Partii nie da się potem odzyskać." % [info["religion"], info["turn"]]
	_list_page.visible = false
	_confirm_page.visible = true
	_guard()

func _erase() -> void:
	SaveSlots.erase(_to_erase)
	_errors.erase(_to_erase)
	_show_list()

func _guard() -> void:
	_guard_until_msec = Time.get_ticks_msec() + GUARD_MSEC
	focus_default_button()

# Najnowsza partia, a bez partii pierwsza „Nowa gra”.
func focus_default_button() -> void:
	if not is_inside_tree():
		return
	if _confirm_page.visible:
		%CancelButton.grab_focus()
		return
	var best: Button = null
	var newest := -1.0
	for slot in SaveSlots.COUNT:
		var continue_button := button(slot, "ContinueButton")
		if continue_button != null and SaveSlots.info(slot)["saved_at"] > newest:
			newest = SaveSlots.info(slot)["saved_at"]
			best = continue_button
		elif best == null and button(slot, "NewGameButton") != null:
			best = button(slot, "NewGameButton")
	if best != null:
		best.grab_focus()

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _confirm_page.visible and Time.get_ticks_msec() >= _guard_until_msec:
			_show_list()
