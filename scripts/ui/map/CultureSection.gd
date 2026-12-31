class_name CultureSection
extends VBoxContainer

# Kultura pogan w panelu prowincji (spec 23, etap 9e): u obcych postęp i z czego wynika, u siebie święto.
signal started(province_id: String)

var state: Node = null
var province_id: String = ""
var _guard_until_msec: int = 0

@onready var _head: Label = %HeadLabel
@onready var _info: Label = %InfoLabel
@onready var _button: Button = %FeastButton
@onready var _reason: Label = %ReasonLabel

func _ready() -> void:
	_button.pressed.connect(_on_pressed)
	refresh()

func bind(s: Node, pid: String) -> void:
	state = s
	province_id = pid
	if is_inside_tree():
		refresh()

# Otwarcie panelu podsuwa przycisk pod kursor nad mapą, więc drugi klik dwukliku nie może nic kosztować.
func guard_clicks() -> void:
	_guard_until_msec = Time.get_ticks_msec() + ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC

func refresh() -> void:
	visible = false
	if state == null or province_id == "":
		return
	var province: Province = state.province_graph.get_province(province_id)
	var player: Religion = state.get_player_religion()
	if province == null or not CultureManager.new().has_culture(player):
		return
	if province.owner == player.id:
		_refresh_feast(player, province)
	else:
		_refresh_progress(player, province)

# ---------- obca prowincja ----------

func _refresh_progress(player: Religion, province: Province) -> void:
	var culture := CultureManager.new()
	var borders: bool = state.province_graph.get_neighbors(province_id).any(func(id: String) -> bool:
		return state.province_graph.get_province(id).owner == player.id)
	var value := province.get_pressure(player.id)
	if not borders and value <= 0.0:
		return
	visible = true
	_button.visible = false
	_reason.visible = false
	var closed: bool = state.is_game_over() or player.defeated_at_turn != -1
	var gain := 0.0 if closed else culture.gain_per_turn(state, player.id, province)
	var last := PreacherManager.new().is_last_province(state, province)
	var threshold := int(PreacherManager.CONVERSION_PRESSURE)
	_head.visible = true
	_head.text = "Twoja kultura: %s z %d, %s" % [CultureTexts.pressure(value), threshold, CultureTexts.rate(gain)]
	if last:
		_head.text += ", ale ostatnia prowincja nie zmieni wiary" if gain > 0.0 \
				else ". Ostatnia prowincja nie zmieni wiary."
	var lines: Array[String] = []
	if closed:
		lines.append(ProvinceActions.DEFEATED_TEXT if player.defeated_at_turn != -1 else ProvinceActions.GAME_OVER_TEXT)
	else:
		var stop := CultureTexts.stop_text(state, player.id, province)
		if stop != "":
			lines.append(stop)
		elif value + gain > Province.PASSIVE_PRESSURE_CAP and gain > 0.0:
			lines.append("Powyżej %d tempo %d%%." % [int(Province.PASSIVE_PRESSURE_CAP),
				roundi(CultureManager.OVER_CAP_RATE * 100.0)])
		var pm := PreacherManager.new()
		var threat := pm.top_threat(state, province)
		if threat != "" and province.get_pressure(threat) > maxf(value, PreacherManager.CONVERSION_PRESSURE):
			lines.append("Silniejszą presję ma: %s." % state.get_religion(threat).display_name)
		if not last and value > PreacherManager.CONVERSION_PRESSURE and threat == player.id:
			lines.append("Przejdzie do Ciebie za %s, jeśli presja zostanie powyżej %d." % [
				UIConstants.turns_text(pm.turns_to_conversion(province, player.id)), threshold])
		if province.last_reaction_target == player.id:
			lines.append("W turze %d właściciel %s Twoje wpływy (−%d)." % [province.last_reaction_turn,
				"stłumił" if province.last_reaction == "suppress" else "osłabił dialogiem",
				int(PreacherManager.SUPPRESS_PRESSURE if province.last_reaction == "suppress" else PreacherManager.DIALOG_PRESSURE)])
		if value > Province.PASSIVE_PRESSURE_CAP and threat == player.id:
			lines.append("Od %d właściciel może je stłumić (−%d): co turę %d%% szans." % [int(AIManager.AI_DEFEND_PRESSURE),
				int(PreacherManager.SUPPRESS_PRESSURE), roundi(AIManager.AI_REACT_CHANCE * 100.0)])
		if borders:
			lines.append_array(CultureTexts.factor_lines(state, player.id, province))
	_info.text = "\n".join(lines)
	_info.visible = not lines.is_empty()

# ---------- święto ----------

func _refresh_feast(player: Religion, province: Province) -> void:
	var culture := CultureManager.new()
	var effects := culture.feast_effect(state, province_id)
	if effects.is_empty():
		return
	visible = true
	_head.visible = false
	var feast := UIConstants.feast_name(player.id)
	var left := culture.festival_turns_left(state, province)
	var lines: Array[String] = []
	if left > 0:
		lines.append("%s %s jeszcze %s: kultura tej prowincji %s." % [feast, UIConstants.feast_verb(player.id),
			UIConstants.turns_text(left), CultureTexts.factor(CultureManager.FEAST_FACTOR)])
		lines.append("Przyrost na turę u sąsiadów:")
	else:
		lines.append("Przez %s przy ogniskach kultura tej prowincji %s. Przyrost na turę u sąsiadów:" % [
			UIConstants.turns_text(CultureManager.FEAST_TURNS), CultureTexts.factor(CultureManager.FEAST_FACTOR)])
	var pm := PreacherManager.new()
	for effect: Dictionary in effects:
		var target: Province = state.province_graph.get_province(effect["province_id"])
		# W trakcie święta „przed” i „po” są równe: to bieżący przyrost.
		var change := CultureTexts.gain(effect["after"])
		if left == 0:
			change = "%s → %s" % [CultureTexts.gain(effect["before"]), change] if effect["after"] > effect["before"] \
					else "bez zmian (%s)" % CultureTexts.unchanged_reason(state, player.id, province, target)
		var note := " (ostatnia, nie zmieni wiary)" if pm.is_last_province(state, target) else ""
		lines.append("%s: %s%s" % [target.display_name, change, note])
	_info.visible = true
	_info.text = "\n".join(lines)
	_button.visible = true
	_button.text = "🔥 %s (%d⚑)" % [feast, CultureManager.FEAST_COST]
	var reason := culture.feast_block_reason(state, player.id, province_id)
	_button.disabled = reason != ""
	_reason.text = "" if left > 0 else _reason_text(reason, player)
	_reason.visible = _reason.text != ""

func _reason_text(reason: String, player: Religion) -> String:
	match reason:
		"":
			return ""
		"game_over":
			return ProvinceActions.DEFEATED_TEXT if player.defeated_at_turn != -1 else ProvinceActions.GAME_OVER_TEXT
		"festival":
			return "Trwa już święto w prowincji %s, a naraz może być tylko jedno." % \
					CultureManager.new().festival_province(state, player.id).display_name
		"no_target":
			return "Żadnemu sąsiadowi święto teraz nic nie doda."
		"prestige":
			return "Za mało prestiżu: święto kosztuje %d." % CultureManager.FEAST_COST
	return "Niedostępne."

func _on_pressed() -> void:
	if Time.get_ticks_msec() < _guard_until_msec:
		return
	if CultureManager.new().start_feast(state, state.player_religion_id, province_id):
		guard_clicks()
		refresh()
		emit_signal("started", province_id)
