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
@onready var _rival_victory: Label = %RivalVictoryLabel
@onready var _own_victory: Label = %OwnVictoryLabel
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
	_refresh_victory_progress(player)
	# Ostrzeżenie frakcji i rywal same wypełniają wolne miejsce zamiast odstępu.
	_spacer.visible = not (_faction_alert.visible or _rival_victory.visible)

# Spec 23 etap 3c: najbliższe zwycięstwo rywala i gracza, spełnione przed niespełnionymi;
# reszta w podpowiedzi.
# Warunki i liczby pochodzą z VictoryManager.
func _refresh_victory_progress(player: Religion) -> void:
	var entries := VictoryManager.new().victory_progress_list(state)
	var rival: Dictionary = {}
	var own: Dictionary = {}
	for entry: Dictionary in entries:	# pierwszy wpis każdej strony ma pierwszeństwo
		if entry["religion_id"] == player.id:
			if own.is_empty():
				own = entry
		elif rival.is_empty():
			rival = entry
	# W tej samej turze wygra tylko pierwszy z listy; nie zapowiadaj wygranej obu. Dotyczy to tylko
	# dwóch spełnionych: inaczej nie wiadomo, kto odzyska warunek, więc zostają oba.
	if not own.is_empty() and not rival.is_empty() and own["turns_left"] == rival["turns_left"] \
			and own["condition_met"] and rival["condition_met"]:
		if entries.find(own) < entries.find(rival):
			rival = {}
		else:
			own = {}
	_rival_victory.visible = not rival.is_empty()
	if not rival.is_empty():
		# Liczba na początku, bo długa nazwa jest przycinana od końca.
		_rival_victory.text = "👑 %s %s wygra: %s" % [_countdown_prefix(rival),
			UIConstants.turns_text(rival["turns_left"]), state.get_religion(rival["religion_id"]).display_name]
	_own_victory.visible = not own.is_empty()
	if not own.is_empty():
		_own_victory.text = "👑 %s %s wygrasz" % [_countdown_prefix(own), UIConstants.turns_text(own["turns_left"])]
	var tooltip := _victory_tooltip(entries, player)
	_rival_victory.tooltip_text = tooltip
	_own_victory.tooltip_text = tooltip

# „Może” oznacza warunek teraz niespełniony; krótko, bo dłuższy napis przycina nazwę rywala.
func _countdown_prefix(entry: Dictionary) -> String:
	return "Za" if entry["condition_met"] else "Może za"

func _victory_tooltip(entries: Array[Dictionary], player: Religion) -> String:
	var lines: Array[String] = ["Kto wygra, jeśli utrzyma warunek:"]
	for entry: Dictionary in entries:
		var who: String = "Ty" if entry["religion_id"] == player.id \
				else state.get_religion(entry["religion_id"]).display_name
		var grace: String = " (do tego czasu nie może wygrać: okres ochronny po schizmie)" if entry["in_grace"] else ""
		lines.append("• %s: %s %d/%d, za %s%s" % [who, GameOverDialog.reason_name(entry["reason"]),
			entry["turns"], entry["required"], UIConstants.turns_text(entry["turns_left"]), grace])
		lines.append("   Warunek: %s." % entry["rule"])
		if not entry["condition_met"]:
			lines.append("   Uwaga: warunek teraz niespełniony; licznik wyzeruje się na koniec tury, jeśli go nie %s."
					% ("odzyskasz" if entry["religion_id"] == player.id else "odzyska"))
	for entry: Dictionary in entries:
		# Kolejność listy rozstrzyga remis tylko między spełnionymi.
		if entry["turns_left"] == entries[0]["turns_left"] and entry["religion_id"] != entries[0]["religion_id"] \
				and entry["condition_met"] and entries[0]["condition_met"]:
			lines.append("Przy tej samej liczbie tur wygra pierwszy z listy.")
			break
	lines.append("Gra kończy się przy pierwszej wygranej.")
	lines.append("Utrata warunku zeruje licznik.")
	return "\n".join(lines)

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
