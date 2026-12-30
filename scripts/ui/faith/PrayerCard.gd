class_name PrayerCard
extends VBoxContainer

# Modlitwa o łaskę (spec 23, etap 9d-2). Politeista ma przycisk na każde bóstwo, monoteista jeden:
# co da cud, wynika z sytuacji.
signal prayed

# Dopisek przy łasce, która teraz się nie przyda; silnik pozwala ją mimo to wymodlić.
const USELESS_NOW: Dictionary = {
	PrayerManager.STRENGTH: " Przyda się tylko w wojnie.",
	PrayerManager.HARVEST: " Teraz nic nie da: w czasie wojny wierni nie przybywają.",
}

var state: Node = null
var rng := RandomNumberGenerator.new()	# testy podstawiają własne ziarno
var _result: String = ""
var _result_turn: int = -1

@onready var _intro: Label = %IntroLabel
@onready var _status: Label = %StatusLabel
@onready var _chance: Label = %ChanceLabel
@onready var _buttons: Array[Button] = [%FirstButton, %SecondButton]
@onready var _labels: Array[Label] = [%FirstLabel, %SecondLabel]
@onready var _result_label: Label = %ResultLabel
@onready var _reason: Label = %ReasonLabel

func _ready() -> void:
	for i in _buttons.size():
		_buttons[i].pressed.connect(_on_pressed.bind(PrayerManager.GRACES[i]))
	refresh()

func bind_state(s: Node) -> void:
	state = s
	_result_turn = -1
	if is_inside_tree():
		refresh()

func refresh() -> void:
	var religion: Religion = null if state == null else state.get_player_religion()
	visible = religion != null
	if not visible:
		return
	var prayers := PrayerManager.new()
	var mono := prayers.is_monotheist(religion)
	_intro.text = ("Jedna modlitwa na turę, o łaskę albo o ratunek. O ratunek w prowincji dotkniętej kataklizmem " \
			+ "modlisz się na mapie (do %s). Wysłuchana modlitwa daje +%d prestiżu.") % [
		PrayerTexts.rescue_god(religion), prayers.glory(religion)]
	var active := prayers.active_grace(state, religion)
	_status.visible = active != ""
	if active != "":
		_status.text = "Trwa łaska: %s, jeszcze przez %s." % [
			PrayerTexts.GRACE_NAMES[active], UIConstants.turns_text(prayers.grace_turns_left(state, religion))]
	var parts := prayers.chance_parts(state, religion)
	var total := PrayerTexts.percent(parts["total"])
	_chance.text = "Szansa %s: %s." % [total, PrayerTexts.parts_text(parts, "świątynie")] \
			if parts["temple"] + parts["unheard"] > 0.0 else "Szansa: %s." % total
	var reason := prayers.grace_block_reason(state, religion)
	var due := prayers.situational_grace(state, religion)	# co by się teraz przydało
	for i in _buttons.size():
		var grace: String = PrayerManager.GRACES[i]
		_buttons[i].visible = i == 0 or not mono
		_labels[i].visible = _buttons[i].visible
		_buttons[i].text = "Módl się do %s (%d⚑)" % [PrayerTexts.grace_god(religion, grace), PrayerManager.COST]
		_buttons[i].disabled = reason != ""
		if not mono:
			_labels[i].text = "%s: %s%s" % [UIConstants.capitalized(PrayerTexts.GRACE_NAMES[grace]),
				PrayerTexts.grace_effect(religion, grace), "" if grace == due else USELESS_NOW[grace]]
	if mono:
		_labels[0].text = "Teraz, %s, cud da %s: %s" % [
			"w wojnie" if due == PrayerManager.STRENGTH else "w pokoju",
			"siłę w bitwie" if due == PrayerManager.STRENGTH else "urodzaj", PrayerTexts.grace_effect(religion, due)]
	_reason.text = PrayerTexts.block_text(state, religion, reason)
	_reason.visible = reason != ""
	_result_label.visible = _result_turn == state.current_turn
	_result_label.text = _result if _result_label.visible else ""

# Drugie kliknięcie trafia już w zablokowany przycisk: w turze jest jedna modlitwa.
func _on_pressed(grace: String) -> void:
	var religion: Religion = state.get_player_religion()
	var result := PrayerManager.new().pray_grace(state, religion, grace, rng)
	if not result["ok"]:
		return
	_result = PrayerTexts.result_text(religion, result)
	_result_turn = state.current_turn
	refresh()
	emit_signal("prayed")
