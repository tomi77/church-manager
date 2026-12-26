class_name CouncilAxisPicker
extends VBoxContainer

# Oś soboru ekumenicznego. Przesunięcie wynika z reguł, więc gracz widzi je przed kliknięciem i wybiera tylko oś.
signal axis_chosen(axis: String)

const AXES: Array[String] = ["A", "B", "C", "D"]

func _ready() -> void:
	for axis: String in AXES:
		_button(axis).pressed.connect(_on_axis_pressed.bind(axis))

func show_axes(state: Node, player_id: String, target_id: String) -> void:
	var player: Religion = state.get_religion(player_id)
	var target: Religion = state.get_religion(target_id)
	var dm := DiplomacyManager.new()
	for axis: String in AXES:
		var blocked := DiplomacyTexts.council_axis(state, player_id, target_id, axis)
		var button := _button(axis)
		button.disabled = blocked != ""
		# Jak w zakładce Wiara: pierwszy biegun wysoki, bo liczba rośnie w jego stronę.
		var poles := "%s / %s" % [UIConstants.AXIS_POLE_NAMES[axis][1], UIConstants.AXIS_POLE_NAMES[axis][-1]]
		if blocked != "":
			button.text = "%s: %s" % [poles, blocked]
			continue
		var shift := dm.council_shift(state, player_id, target_id, axis)
		var values: Array = [player.get_axis(axis), player.get_axis(axis) + shift,
			target.get_axis(axis), target.get_axis(axis) - shift].map(UIConstants.format_number)
		button.text = "%s: Ty %s → %s, druga strona %s → %s" % ([poles] + values)

func _button(axis: String) -> Button:
	return get_node("%%%sButton" % axis)

func _on_axis_pressed(axis: String) -> void:
	emit_signal("axis_chosen", axis)
