class_name Header
extends HBoxContainer

signal turn_ended

const NAME_MAX_WIDTH := 300.0	# dłuższa nazwa jest przycinana, żeby zmieściły się przyciski okien

@onready var _icon: Label = %IconLabel
@onready var _name: Label = %NameLabel
@onready var _turn: Label = %TurnLabel
@onready var _prestige: Label = %PrestigeLabel
@onready var _wars: Label = %WarsLabel
@onready var _end_turn_btn: Button = %EndTurnButton

var state: Node = null

func _ready() -> void:
	_end_turn_btn.pressed.connect(_on_end_turn_pressed)

func bind_state(s: Node) -> void:
	state = s
	refresh()

func refresh() -> void:
	if state == null:
		return
	var player: Religion = state.get_player_religion()
	if player == null:
		return
	_icon.text = player.icon
	_name.text = player.display_name
	_name.tooltip_text = player.display_name
	_name.custom_minimum_size.x = minf(UIConstants.text_width(_name), NAME_MAX_WIDTH)
	_turn.text = "Tura %d" % state.current_turn
	_prestige.text = "⚑ %d" % player.prestige

	var active_wars := _count_active_wars(player.id)
	_wars.text = "⚔ " + _wars_label(active_wars)
	_wars.modulate = UIConstants.COLOR_WARS_ACTIVE if active_wars > 0 else UIConstants.COLOR_WARS_IDLE

func _count_active_wars(player_id: String) -> int:
	var n := 0
	for war: War in state.active_wars:
		if war.state == "ENDED":
			continue
		if war.attacker_id == player_id or war.defender_id == player_id:
			n += 1
	return n

func _on_end_turn_pressed() -> void:
	if state == null:
		return
	var tm := TurnManager.new()
	tm.process_turn(state)
	refresh()
	emit_signal("turn_ended")

func end_turn_has_focus() -> bool:
	return _end_turn_btn.has_focus()

func focus_end_turn() -> void:
	if not _end_turn_btn.disabled:
		_end_turn_btn.grab_focus()

func set_end_turn_enabled(enabled: bool) -> void:
	if is_inside_tree():
		_end_turn_btn.disabled = not enabled

func is_end_turn_disabled() -> bool:
	return _end_turn_btn.disabled if is_inside_tree() else false

# Klawiatura na pasku (spec 25). Strzałki chodzą po przyciskach okien i „Zakończ turę”, a nie na mapę.
# Przy otwartym oknie Tab z końca paska prowadzi prosto do niego, a nie przez wszystkie miasta mapy;
# nieaktywny „Zakończ turę” wypada z tej drogi. window_close == null: żadne okno nie jest otwarte.
func wire_keyboard(tab_buttons: Array[Button], window_close: Control) -> void:
	var row := tab_buttons.duplicate()
	row.append(_end_turn_btn)
	var last: Button = tab_buttons[-1] if _end_turn_btn.disabled else _end_turn_btn
	var end := row.find(last)
	for i in row.size():
		var button: Button = row[i]
		button.focus_neighbor_left = button.get_path_to(row[maxi(i - 1, 0)])
		button.focus_neighbor_right = button.get_path_to(row[i + 1] if i < end else button)
		button.focus_next = NodePath()
	if window_close == null:
		return
	last.focus_next = last.get_path_to(window_close)
	_end_turn_btn.focus_next = _end_turn_btn.get_path_to(window_close)	# fokus mógł na nim zostać
	window_close.focus_previous = window_close.get_path_to(last)

# Polish plural: 0 → brak, 1 → wojna, 2-4 (except 12-14) → wojny, else → wojen.
func _wars_label(n: int) -> String:
	if n == 0:
		return "brak wojen"
	if n == 1:
		return "1 wojna"
	var last_two: int = n % 100
	var last: int = n % 10
	if last_two >= 12 and last_two <= 14:
		return "%d wojen" % n
	if last >= 2 and last <= 4:
		return "%d wojny" % n
	return "%d wojen" % n
