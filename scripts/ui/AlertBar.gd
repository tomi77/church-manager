class_name AlertBar
extends HFlowContainer

# Ostrzeżenia pod górnym paskiem (spec 25): widać tylko te, o których jest co powiedzieć.
# Kliknięcie prowadzi tam, gdzie można coś z tym zrobić.

signal tab_requested(tab_id: String)
signal religion_requested(religion_id: String)
signal province_requested(province_id: String)

var state: Node = null
var _rival_id: String = ""
var _threatened: Array[Province] = []
var _room: float = INF	# ile miejsca zostawia otwarte okno
var _shown_province: String = ""	# następne kliknięcie pokazuje kolejną zagrożoną prowincję
var _patron_id: String = ""

@onready var _defeat_alert: Label = %DefeatAlert
@onready var _vassalage_alert: Button = %VassalageAlert
@onready var _limit_alert: Label = %LimitAlert
@onready var _faction_alert: Button = %FactionAlert
@onready var _threat_alert: Button = %ThreatAlert
@onready var _rival_victory: Button = %RivalVictory
@onready var _own_victory: Label = %OwnVictory

func _ready() -> void:
	_faction_alert.pressed.connect(func() -> void: emit_signal("tab_requested", "factions"))
	_rival_victory.pressed.connect(func() -> void: emit_signal("religion_requested", _rival_id))
	_threat_alert.pressed.connect(_on_threat_pressed)
	_vassalage_alert.pressed.connect(func() -> void: emit_signal("religion_requested", _patron_id))

func bind_state(s: Node) -> void:
	state = s
	refresh()

func refresh() -> void:
	if state == null:
		return
	var player: Religion = state.get_player_religion()
	if player == null:
		return
	%SaveAlert.visible = SaveSlots.current != -1 and not SaveSlots.last_save_ok
	_refresh_defeat(player)
	_refresh_limit(player)
	_refresh_faction(player)
	_refresh_threats(player)
	_refresh_victory_progress(player)
	_fit()

# Porażka przez brak prowincji albo wasalstwo (spec 23, etap 9c-1); liczby i warunki z VictoryManager.
func _refresh_defeat(player: Religion) -> void:
	_defeat_alert.visible = false
	_vassalage_alert.visible = false
	_patron_id = player.suzerain_id
	for warning: Dictionary in VictoryManager.new().defeat_countdowns(state, player):
		var turns := UIConstants.turns_text(warning["turns_left"])
		match warning["reason"]:
			"elimination":
				_defeat_alert.visible = true
				_defeat_alert.text = "⚠ Porażka za %s: nie masz prowincji" % turns
				_defeat_alert.tooltip_text = "Kto przez %d kolejnych tur nie ma prowincji, przegrywa. Zdobycie choć jednej zeruje licznik." \
						% VictoryManager.ELIMINATION_TURNS_REQUIRED
			"long_vassalage":
				_vassalage_alert.visible = true
				_vassalage_alert.text = "⚠ Porażka za %s: za długie wasalstwo" % turns
				_vassalage_alert.tooltip_text = "Kto przez %d kolejnych tur ma patrona, przegrywa. Twój patron: %s." % [
					VictoryManager.VASSAL_DEFEAT_TURNS_REQUIRED, state.get_religion(_patron_id).display_name]

func _refresh_limit(player: Religion) -> void:
	var vm := VictoryManager.new()
	var left := vm.turns_to_limit(state)
	_limit_alert.visible = left <= VictoryManager.TURN_LIMIT_WARNING_TURNS \
			and not state.is_game_over() and player.defeated_at_turn == -1
	if not _limit_alert.visible:
		return
	_limit_alert.text = "⌛ Koniec za %s, wygra najwyższy prestiż (Ty: %d. z %d)" % [
		UIConstants.turns_text(left), vm.rank_of(state, player.id), vm.compute_ranking(state).size()]
	_limit_alert.tooltip_text = "Gra kończy się po turze %d. Jeśli nikt wcześniej nie wygra, zwycięża religia z najwyższym prestiżem." \
			% (VictoryManager.TURN_LIMIT - 1)

func _refresh_faction(player: Religion) -> void:
	var splitting := SchismManager.new().faction_about_to_split(state, player)
	var worst := player.most_tense_faction()
	_faction_alert.visible = true
	if splitting != null:
		_faction_alert.text = "⚠ %s: %s w następnej turze!" % [splitting.display_name, ActionNames.lower(player.id, "schism")]
	elif worst != null and worst.tension > UIConstants.TENSION_ALERT_THRESHOLD:
		_faction_alert.text = "⚠ Frakcja %s: napięcie %d" % [worst.display_name, int(worst.tension)]
	else:
		_faction_alert.visible = false
	_faction_alert.tooltip_text = _faction_alert.text

func _refresh_threats(player: Religion) -> void:
	_threatened = PreacherManager.new().warnings(state, player)
	_threat_alert.visible = not _threatened.is_empty()
	_threat_alert.text = "⚠ Zagrożone prowincje: %d" % _threatened.size()
	_threat_alert.tooltip_text = "Obca religia może nawrócić: %s." % ", ".join(
		_threatened.map(func(province: Province) -> String: return province.display_name))

func _on_threat_pressed() -> void:
	var ids := _threatened.map(func(province: Province) -> String: return province.id)
	_shown_province = ids[(ids.find(_shown_province) + 1) % ids.size()]
	emit_signal("province_requested", _shown_province)

# Szerokość podaje MainShell: z własnej nie da się jej odczytać, bo za długi napis sam by ją rozepchnął.
func fit_to(width: float) -> void:
	_room = width
	_fit()

# Napis zajmuje tyle, ile potrzebuje, ale nigdy więcej niż cały wiersz; wtedy jest przycinany.
func _fit() -> void:
	for control: Control in _chips():
		var margins := control.get_theme_stylebox("normal").get_minimum_size().x
		control.custom_minimum_size.x = minf(UIConstants.text_width(control) + margins, _room)

# W kolejności ze sceny, bo tak układa je kontener.
func _chips() -> Array:
	return get_children()

# Wysokość wierszy w obecnym miejscu; 0 = brak ostrzeżeń. Liczona od razu, bo kontener układa się dopiero po klatce.
func needed_height() -> float:
	var gap := get_theme_constant("h_separation")
	var row_gap := get_theme_constant("v_separation")
	var total := 0.0
	var row := 0.0
	var x := 0.0
	for control: Control in _chips():
		if not control.visible:
			continue
		var needed := control.get_combined_minimum_size()
		if x > 0.0 and x + gap + needed.x > _room:
			total += row + row_gap
			row = 0.0
			x = 0.0
		x += needed.x + (gap if x > 0.0 else 0)
		row = maxf(row, needed.y)
	return total + row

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
		_own_victory.text = "👑 %s za %s" % ["Wygrasz" if own["condition_met"] else "Możesz wygrać", UIConstants.turns_text(own["turns_left"])]
	var tooltip := _victory_tooltip(entries, player)
	_rival_victory.tooltip_text = tooltip
	_own_victory.tooltip_text = tooltip
	_rival_id = rival.get("religion_id", "")

# „Może” oznacza warunek teraz niespełniony; krótko, bo dłuższy napis przycina nazwę rywala.
func _countdown_prefix(entry: Dictionary) -> String:
	return "Za" if entry["condition_met"] else "Może za"

func _victory_tooltip(entries: Array[Dictionary], player: Religion) -> String:
	var lines: Array[String] = ["Kto wygra, jeśli utrzyma warunek:"]
	for entry: Dictionary in entries:
		var who: String = "Ty" if entry["religion_id"] == player.id \
				else state.get_religion(entry["religion_id"]).display_name
		var grace: String = " (do tego czasu nie może wygrać: okres ochronny po %s)" \
				% ActionNames.word(entry["religion_id"], "schism_loc") if entry["in_grace"] else ""
		lines.append("• %s: %s %d/%d, za %s%s" % [who, GameOverDialog.reason_name(entry["reason"]),
			entry["turns"], entry["required"], UIConstants.turns_text(entry["turns_left"]), grace])
		var vassals: String = " Liczą się też ziemie wasali." if entry["reason"] in VictoryManager.UNIQUE_VICTORIES.values() else ""
		lines.append("   Warunek: %s.%s" % [entry["rule"], vassals])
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
