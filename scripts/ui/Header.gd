class_name Header
extends HBoxContainer

signal turn_ended
signal menu_requested

const NAME_MIN_WIDTH := 120.0	# tyle nazwy zostaje zawsze; reszta według miejsca (spec 23, etap 9d-1)
const FAITHFUL_HINT := "Wierni Twojej religii we wszystkich prowincjach i przewidywana zmiana w najbliższej turze (odpływ i wzrost, bez bitew i nawróceń)."

@onready var _icon: Label = %IconLabel
@onready var _name: Label = %NameLabel
@onready var _name_box: Control = %NameBox
@onready var _turn: Label = %TurnLabel
@onready var _prestige: Label = %PrestigeLabel
@onready var _wars: Label = %WarsLabel
@onready var _faithful: Label = %FaithfulLabel
@onready var _end_turn_btn: Button = %EndTurnButton
@onready var _menu_btn: Button = %GameMenuButton

var state: Node = null
var prestige_change: int = 0	# ile dała ostatnia tura
var faithful_change: int = 0

func _ready() -> void:
	_end_turn_btn.pressed.connect(_on_end_turn_pressed)
	_menu_btn.pressed.connect(func() -> void: emit_signal("menu_requested"))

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
	# Nazwa bierze to, co zostaje po liczbach, najwyżej tyle, ile potrzebuje; reszta jest przycinana.
	var width := UIConstants.text_width(_name)
	# Pudełko, a nie sam napis: kontrolka bez kontenera nie przenosi szerokości tekstu na pasek.
	_name_box.custom_minimum_size = Vector2(minf(width, NAME_MIN_WIDTH), _name.get_minimum_size().y)
	_name_box.custom_maximum_size.x = width
	_turn.text = "Tura %d" % state.current_turn
	_prestige.text = "⚑ %d" % player.prestige
	_refresh_faithful(player)

	var active_wars := _count_active_wars(player.id)
	_wars.text = "⚔ " + _wars_label(active_wars)
	_wars.modulate = UIConstants.COLOR_WARS_ACTIVE if active_wars > 0 else UIConstants.COLOR_WARS_IDLE

func _refresh_faithful(player: Religion) -> void:
	var land := LandManager.new()
	var change := 0
	var causes: Array[String] = []
	for province: Province in state.province_graph.provinces_with_owner(player.id):
		change += land.forecast_change(state, province)
		for cause: String in ProvinceDetailHeader.decline_causes(state, province):
			if not cause in causes:
				causes.append(cause)
	causes.sort_custom(func(a: String, _b: String) -> bool: return a.begins_with("odpływ"))
	_faithful.text = "🙏 %d (%+d)" % [land.total_population(state, player.id), change]
	_faithful.tooltip_text = FAITHFUL_HINT + (" Ubywa: %s." % " i ".join(causes) if change < 0 else "")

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
	var player: Religion = state.get_player_religion()
	var land := LandManager.new()
	var prestige_before := player.prestige if player != null else 0
	var faithful_before := land.total_population(state, state.player_religion_id)
	var tm := TurnManager.new()
	tm.process_turn(state)
	prestige_change = player.prestige - prestige_before if player != null else 0
	faithful_change = land.total_population(state, state.player_religion_id) - faithful_before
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

# Klawiatura na pasku (spec 25). Strzałki chodzą po przyciskach okien, „Zakończ turę” i „☰”, a nie na mapę.
# Przy otwartym oknie Tab z „☰” prowadzi prosto do niego, a nie przez wszystkie miasta mapy;
# nieaktywny „Zakończ turę” wypada z drogi. window_close == null: żadne okno nie jest otwarte.
func wire_keyboard(tab_buttons: Array[Button], window_close: Control) -> void:
	var row := tab_buttons.duplicate()
	if not _end_turn_btn.disabled:
		row.append(_end_turn_btn)
	row.append(_menu_btn)
	for i in row.size():
		var button: Button = row[i]
		var next: Button = row[mini(i + 1, row.size() - 1)]
		button.focus_neighbor_left = button.get_path_to(row[maxi(i - 1, 0)])
		button.focus_neighbor_right = button.get_path_to(next)
		button.focus_next = button.get_path_to(next) if next != button else NodePath()
	_menu_btn.focus_previous = _menu_btn.get_path_to(row[-2])
	if _end_turn_btn.disabled:	# fokus mógł na nim zostać
		_end_turn_btn.focus_neighbor_left = _end_turn_btn.get_path_to(tab_buttons[-1])
		_end_turn_btn.focus_neighbor_right = _end_turn_btn.get_path_to(_menu_btn)
		_end_turn_btn.focus_next = _end_turn_btn.get_path_to(_menu_btn)
	if window_close == null:
		return
	_menu_btn.focus_next = _menu_btn.get_path_to(window_close)
	window_close.focus_previous = window_close.get_path_to(_menu_btn)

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
