class_name CouncilAxisPicker
extends VBoxContainer

# Oś soboru ekumenicznego. Przesunięcie wynika z reguł, więc gracz widzi je przed kliknięciem i wybiera tylko oś.
signal axis_chosen(axis: String)

const AXES: Array[String] = ["A", "B", "C", "D"]

func _ready() -> void:
	for axis: String in AXES:
		_button(axis).pressed.connect(_on_axis_pressed.bind(axis))

func show_axes(state: Node, player_id: String, target_id: String) -> void:
	for axis: String in AXES:
		var blocked := DiplomacyTexts.council_axis(state, player_id, target_id, axis)
		var button := _button(axis)
		button.disabled = blocked != ""
		button.text = DiplomacyTexts.council_forecast(state, player_id, target_id, axis) if blocked == "" \
				else "%s: %s" % [DiplomacyTexts.axis_poles(axis), blocked]

func _button(axis: String) -> Button:
	return get_node("%%%sButton" % axis)

func _on_axis_pressed(axis: String) -> void:
	emit_signal("axis_chosen", axis)
