class_name DisasterSection
extends VBoxContainer

# Kataklizm w panelu prowincji (spec 23, etap 9d-2): u siebie modlitwa o ratunek, u obcych pomoc (etap 9f).
# Po wysłuchanej modlitwie sekcja zostaje do końca tury z samym wynikiem.
signal prayed(province_id: String)
signal aid_sent(province_id: String)

var state: Node = null
var province_id: String = ""
var rng := RandomNumberGenerator.new()	# testy podstawiają własne ziarno
var _guard_until_msec: int = 0
var _result: String = ""
var _result_key: Array = []	# prowincja i tura, których dotyczy wynik

@onready var _info: Label = %InfoLabel
@onready var _button: Button = %PrayButton
@onready var _aid: Button = %AidButton
@onready var _chance: Label = %ChanceLabel
@onready var _effect: Label = %EffectLabel
@onready var _reason: Label = %ReasonLabel
@onready var _result_label: Label = %ResultLabel

func _ready() -> void:
	_button.pressed.connect(_on_pressed)
	_aid.pressed.connect(_on_aid_pressed)
	refresh()

func bind(s: Node, pid: String) -> void:
	state = s
	province_id = pid
	if is_inside_tree():
		refresh()

# Jak w TempleSection: drugi klik dwukliku, który otworzył panel, nie może nic kosztować.
func guard_clicks() -> void:
	_guard_until_msec = Time.get_ticks_msec() + ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC

func refresh() -> void:
	visible = false
	if state == null or province_id == "":
		return
	var province: Province = state.province_graph.get_province(province_id)
	if province == null:
		return
	var player: Religion = state.get_player_religion()
	var fresh := _result_key == [province_id, state.current_turn]
	var struck := province.disaster != ""
	var own := struck and province.owner == player.id
	visible = struck or fresh
	_info.visible = struck
	_button.visible = own
	_aid.visible = struck and not own
	_effect.visible = own
	_chance.visible = false
	_reason.visible = false
	_result_label.visible = fresh
	_result_label.text = _result if fresh else ""
	if not struck:
		return
	_info.text = _info_text(province, own)
	if not own:
		_refresh_aid(province, player)
		return
	var prayers := PrayerManager.new()
	var parts := prayers.chance_parts(state, player, province_id)
	_button.text = "Módl się do %s (%d⚑, szansa %s)" % [
		PrayerTexts.rescue_god(player), PrayerManager.COST, PrayerTexts.percent(parts["total"])]
	_chance.visible = parts["temple"] + parts["unheard"] > 0.0
	_chance.text = "Szansa: %s." % PrayerTexts.parts_text(parts, "świątynia")
	_effect.text = _effect_text(province, player)
	var reason := prayers.rescue_block_reason(state, player, province_id)
	_button.disabled = reason != ""
	_reason.text = PrayerTexts.block_text(state, player, reason)
	_reason.visible = reason != ""

func _refresh_aid(province: Province, player: Religion) -> void:
	var aid := AidManager.new()
	var reason := aid.block_reason(state, player, province_id)
	_aid.text = "Wyślij pomoc (%d wiernych)" % AidManager.PEOPLE
	_aid.disabled = reason != ""
	_reason.text = _aid_block_text(reason)
	_reason.visible = reason != ""
	_effect.visible = reason == ""
	if reason != "":
		return
	var change := aid.effect(state, player.id, province)
	var parts: Array[String] = []
	for row: Array in [["Twoja presja +%s", "pressure"], ["zaufanie +%s", "trust"], ["napięcie −%s", "tension"]]:
		if change[row[1]] > 0.0:
			parts.append(row[0] % UIConstants.format_number(change[row[1]]).replace(".", ","))
	_effect.text = "Wyruszą z miejsca: %s, i zostaną tu na stałe.%s" % [
		aid.source(state, player.id, province_id).display_name,
		"" if parts.is_empty() else " %s." % UIConstants.capitalized(", ".join(parts))]

func _aid_block_text(reason: String) -> String:
	match reason:
		"":
			return ""
		"game_over":
			return ProvinceActions.DEFEATED_TEXT if state.get_player_religion().defeated_at_turn != -1 \
					else ProvinceActions.GAME_OVER_TEXT
		"sent":
			return "Twoja pomoc już tu dotarła. Wysyła się ją raz na kataklizm."
		"war":
			return "Nie pomożesz religii, z którą prowadzisz wojnę."
		"people":
			return "Żadna Twoja prowincja nie może oddać tylu wiernych: musi w niej zostać połowa stanu z początku gry."
	return "Niedostępne."

# Zer nie wymieniamy.
func _info_text(province: Province, own: bool) -> String:
	var disasters := DisasterManager.new()
	var head := "Kataklizm: %s." % UIConstants.DISASTER_NAMES[province.disaster]
	var turns := UIConstants.turns_text(disasters.turns_left(state, province))
	if province.disaster == DisasterManager.EARTHQUAKE:
		if not own:
			return head
		var lost := " Straty wiernych: %d." % province.disaster_losses if province.disaster_losses > 0 else ""
		return "%s%s Modlić się można jeszcze przez %s." % [head, lost, turns]
	if not own:
		return "%s Potrwa jeszcze %s. Wierni nie przybywają." % [head, turns]
	var land := LandManager.new()
	var population := land.population_after_exodus(province.population,
		TurnManager.forecast_tensions(state, state.get_religion(province.owner)))
	var dead := disasters.turn_loss(province, population)
	var next := ", w najbliższej ubędzie wiernych: %d" % dead if dead > 0 else ""
	return "%s Potrwa jeszcze %s%s. Wierni nie przybywają." % [head, turns, next]

func _effect_text(province: Province, player: Religion) -> String:
	var prayers := PrayerManager.new()
	var restored := prayers.restorable(player, province)
	var restores := "" if restored == 0 else ", przywraca %s strat (wiernych: %d)" % [
		PrayerTexts.percent(prayers.restore_share(player, province.disaster)), restored]
	return "Wysłuchana modlitwa kończy kataklizm%s i daje +%d prestiżu." % [restores, prayers.glory(player)]

func _on_pressed() -> void:
	if Time.get_ticks_msec() < _guard_until_msec:
		return
	var player: Religion = state.get_player_religion()
	var result := PrayerManager.new().pray_rescue(state, player, province_id, rng)
	if not result["ok"]:
		return
	_result = PrayerTexts.result_text(player, result)
	_result_key = [province_id, state.current_turn]
	guard_clicks()
	refresh()
	emit_signal("prayed", province_id)

func _on_aid_pressed() -> void:
	if Time.get_ticks_msec() < _guard_until_msec:
		return
	if AidManager.new().send(state, state.get_player_religion(), province_id):
		guard_clicks()
		refresh()
		emit_signal("aid_sent", province_id)
