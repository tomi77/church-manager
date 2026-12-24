class_name Header
extends HBoxContainer

signal turn_ended

@onready var _icon: Label = %IconLabel
@onready var _name: Label = %NameLabel
@onready var _turn: Label = %TurnLabel
@onready var _prestige: Label = %PrestigeLabel
@onready var _resources: Label = %ResourcesLabel
@onready var _food: Label = %FoodLabel
@onready var _wars: Label = %WarsLabel
@onready var _faction_alert: Label = %FactionAlertLabel
@onready var _hegemony: Label = %HegemonyLabel
@onready var _end_turn_btn: Button = %EndTurnButton
@onready var _spacer: Control = %Spacer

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
	_turn.text = "Tura %d" % state.current_turn
	_prestige.text = "⚑ %d" % player.prestige

	var income := _compute_income(player)
	_resources.text = "📦 %+d/turę" % income
	_food.text = "🌾 %+d/turę" % _compute_food(player)

	var active_wars := _count_active_wars(player.id)
	_wars.text = "⚔ " + _wars_label(active_wars)
	_wars.modulate = UIConstants.COLOR_WARS_ACTIVE if active_wars > 0 else UIConstants.COLOR_WARS_IDLE

	var splitting := SchismManager.new().faction_about_to_split(state, player)
	var worst := player.most_tense_faction()
	if splitting != null:
		_faction_alert.text = "⚠ %s: schizma w następnej turze!" % splitting.display_name
		_faction_alert.visible = true
	elif worst != null and worst.tension > UIConstants.TENSION_ALERT_THRESHOLD:
		_faction_alert.text = "⚠ Frakcja %s: napięcie %d" % [worst.display_name, int(worst.tension)]
		_faction_alert.visible = true
	else:
		_faction_alert.visible = false
	_faction_alert.tooltip_text = _faction_alert.text
	_refresh_hegemony(player)
	# Widoczne ostrzeżenie samo wypełnia wolne miejsce zamiast odstępu.
	_spacer.visible = not (_faction_alert.visible or _hegemony.visible)

# Spec 23: postęp zwycięstwa przez hegemonię prestiżu, zanim gra się skończy.
func _refresh_hegemony(player: Religion) -> void:
	var leader: Religion = null
	var turns := 0
	for r: Religion in state.all_religions():
		if r.defeated_at_turn != -1:
			continue
		var streak: int = state.victory_progress.get(r.id, {}).get("prestige_hegemony_turns", 0)
		if streak > turns:
			leader = r
			turns = streak
	# Po końcu gry z innego powodu niedokończony licznik wprowadzałby w błąd.
	var outcome: GameOutcome = state.game_outcome
	_hegemony.visible = leader != null and (outcome == null or outcome.reason == "prestige_hegemony")
	if not _hegemony.visible:
		return
	var required := VictoryManager.PRESTIGE_HEGEMONY_TURNS_REQUIRED
	if leader == player:
		_hegemony.text = "👑 Twoja hegemonia: %d/%d" % [turns, required]
		_hegemony.theme_type_variation = &""
	else:
		_hegemony.text = "👑 Hegemonia: %s %d/%d" % [leader.display_name, turns, required]
		_hegemony.theme_type_variation = &"Warning"
	_hegemony.tooltip_text = "%s\nZwycięstwo: prestiż co najmniej %s× wyższy niż u drugiej religii w rankingu, przez %d tur z rzędu.\nPrzerwanie tej przewagi zeruje licznik." % [
		_hegemony.text, String.num(VictoryManager.PRESTIGE_HEGEMONY_RATIO).trim_suffix(".0"), required]

func _compute_income(player: Religion) -> int:
	var income := DiplomacyManager.PASSIVE_INCOME_PER_TURN
	if player.suzerain_id != "":
		income -= DiplomacyManager.TRIBUTE_PER_TURN
	for r: Religion in state.all_religions():
		if r.suzerain_id == player.id:
			income += DiplomacyManager.TRIBUTE_PER_TURN
	return income

func _compute_food(player: Religion) -> int:
	var total := 0
	for prov: Province in state.province_graph.provinces_with_owner(player.id):
		total += int(prov.resources.get("food", 0))
	return total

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

func set_end_turn_enabled(enabled: bool) -> void:
	if is_inside_tree():
		_end_turn_btn.disabled = not enabled

func is_end_turn_disabled() -> bool:
	return _end_turn_btn.disabled if is_inside_tree() else false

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
