class_name ConfirmPopup
extends Window

# Potwierdzenie akcji w stylu pozostałych okienek decyzji: przyciemnione tło i szerokie przyciski z nazwą akcji.
# To Window, więc samo zatrzymuje mysz i klawisze całej gry, gdziekolwiek w drzewie leży.
signal confirmed
signal canceled

var dialog_text: String:
	get: return _body.text
	set(value): _body.text = value

var hint: String:	# dymek nad treścią pytania
	get: return _body.tooltip_text
	set(value):
		_body.tooltip_text = value
		_body.mouse_filter = Control.MOUSE_FILTER_IGNORE if value == "" else Control.MOUSE_FILTER_PASS

var closed_by_key: bool = false	# okienko ma własne wejście, więc gra sama nie wie, czym je zamknięto

@onready var _body: Label = %BodyLabel
@onready var _ok: Button = %OkButton
@onready var _cancel: Button = %CancelButton

func _ready() -> void:
	%BackgroundDim.color = UIConstants.COLOR_MODAL_DIM
	_ok.pressed.connect(_close.bind("confirmed"))
	_cancel.pressed.connect(_close.bind("canceled"))
	get_parent().get_viewport().size_changed.connect(_fit)

func ask(action_name: String) -> void:
	_ok.text = action_name
	_fit()
	popup()

func get_ok_button() -> Button:
	return _ok

func get_cancel_button() -> Button:
	return _cancel

func _fit() -> void:
	position = Vector2i.ZERO
	size = Vector2i(get_parent().get_viewport().get_visible_rect().size.ceil())

func _close(result: String) -> void:
	hide()
	emit_signal(result)

func _input(event: InputEvent) -> void:
	if (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed():
		closed_by_key = event is InputEventKey
	if visible and event.is_action_pressed("ui_cancel"):
		set_input_as_handled()
		_close("canceled")
