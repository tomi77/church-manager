class_name DefenseActions
extends VBoxContainer

# Własna prowincja: obcy kaznodzieje, zagrożenie nawróceniem i reakcje (spec 23, etap 5a).
# Drugie kliknięcie po reakcji blokuje MainShell, bo dotyczy też okien i klawiatury.
signal reacted(province_id: String)

const NAMES: Dictionary = {"suppress": "Stłum", "dialog": "Dialoguj"}

var state: Node = null
var province_id: String = ""
var _guard_until_msec: int = 0

@onready var _info: Label = %InfoLabel
@onready var _reason: Label = %ReasonLabel
@onready var _buttons := {"suppress": %SuppressButton, "dialog": %DialogButton, "ignore": %IgnoreButton}

func _ready() -> void:
	# Krótko: dłuższy tekst poszerzyłby panel i przeskalował mapę.
	_buttons["suppress"].text = "Stłum: presja −%d (%d⚑)" % [
		int(PreacherManager.SUPPRESS_PRESSURE), PreacherManager.REACTION_COSTS["suppress"]]
	_buttons["dialog"].text = "Dialoguj: presja −%d (%d⚑)" % [
		int(PreacherManager.DIALOG_PRESSURE), PreacherManager.REACTION_COSTS["dialog"]]
	for reaction: String in _buttons:
		_buttons[reaction].pressed.connect(_on_pressed.bind(reaction))
	refresh()

func bind(s: Node, pid: String) -> void:
	state = s
	province_id = pid
	if is_inside_tree():
		refresh()

# Otwarcie panelu podsuwa przyciski pod kursor nad mapą, więc drugi klik dwukliku nie może
# nic kosztować ani zgasić ostrzeżenia.
func guard_clicks() -> void:
	_guard_until_msec = Time.get_ticks_msec() + ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC

func refresh() -> void:
	visible = false
	if state == null or province_id == "":
		return
	var province: Province = state.province_graph.get_province(province_id)
	if province == null or province.owner != state.player_religion_id:
		return
	var pm := PreacherManager.new()
	var threat := pm.top_threat(state, province)
	var lines: Array[String] = []
	for mission: PreacherMission in state.preacher_missions:
		# Własna misja może trwać w prowincji świeżo zdobytej traktatem.
		if mission.province_id == province_id and mission.source_id != state.player_religion_id:
			lines.append("Obcy kaznodzieje: %s, jeszcze przez %s." % [
				state.get_religion(mission.source_id).display_name, UIConstants.turns_text(mission.turns_remaining)])
	if threat != "":
		lines.append_array(_threat_lines(pm, province, threat))
	_info.text = "\n".join(lines)
	visible = not lines.is_empty()
	_refresh_buttons(pm, threat != "")

func _threat_lines(pm: PreacherManager, province: Province, threat: String) -> Array[String]:
	var pressure := province.get_pressure(threat)
	var religion: Religion = state.get_religion(threat)
	var culture := CultureManager.new()
	var by_culture := culture.has_culture(religion)
	var head := "⚠ Kultura: %s, presja %d." if by_culture else "⚠ %s: presja %d."
	var lines: Array[String] = [head % [religion.display_name, roundi(pressure)]]
	if by_culture:
		var gain := culture.gain_per_turn(state, threat, province)
		if gain > 0.0:
			lines.append("Przyciąga Twoich wiernych: %s." % CultureTexts.rate(gain))
		var stop := CultureTexts.stop_text(state, threat, province)
		if stop != "":
			lines.append(stop)
	if pm.is_last_province(state, province):
		lines.append("To Twoja ostatnia prowincja: nie da się jej nawrócić.")
	elif pressure > PreacherManager.CONVERSION_PRESSURE:
		lines.append("Nawrócenie za %s, jeśli presja zostanie powyżej %d." % [
			UIConstants.turns_text(pm.turns_to_conversion(province, threat)), int(PreacherManager.CONVERSION_PRESSURE)])
	# Misję przerywa tylko stłumienie religii, na którą odpowiada reakcja.
	var suppress := "Stłum przerywa misję, a napięcie militarne rośnie o %d." \
			if pm.mission_of(state, threat, province.id) != null else "Stłum: napięcie militarne rośnie o %d."
	lines.append(suppress % int(PreacherManager.SUPPRESS_TENSION))
	lines.append("Dialoguj: %s. %s" % [UIConstants.axis_shift_text("C", PreacherManager.DIALOG_AXIS_C),
		UIConstants.angered_text(DoctrineManager.new().preview_shift(
			state.get_player_religion(), "C", PreacherManager.DIALOG_AXIS_C))])
	return lines

func _refresh_buttons(pm: PreacherManager, threatened: bool) -> void:
	var reasons: Array[String] = []
	for reaction: String in _buttons:
		var blocked := pm.react_block_reason(state, province_id, reaction)
		_buttons[reaction].visible = threatened and (reaction != "ignore" or blocked == "")
		_buttons[reaction].disabled = blocked != ""
		var text := _reason_text(blocked, reaction)
		if reaction != "ignore" and text != "" and not reasons.has(text):
			reasons.append(text)
	_reason.text = "\n".join(reasons)
	_reason.visible = threatened and not reasons.is_empty()

func _reason_text(blocked: String, reaction: String) -> String:
	match blocked:
		"used":
			return "W tej turze już reagowano w tej prowincji."
		"prestige":
			return "Za mało prestiżu na: %s." % NAMES[reaction]
		"game_over":
			return ProvinceActions.DEFEATED_TEXT if state.get_player_religion().defeated_at_turn != -1 \
					else ProvinceActions.GAME_OVER_TEXT
	return ""

func _on_pressed(reaction: String) -> void:
	if Time.get_ticks_msec() < _guard_until_msec:
		return
	if PreacherManager.new().react(state, province_id, reaction):
		emit_signal("reacted", province_id)
		refresh()
