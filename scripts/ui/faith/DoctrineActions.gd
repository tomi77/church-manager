class_name DoctrineActions
extends VBoxContainer

signal doctrine_changed

const BLOCK_TEXTS: Dictionary = {
	"invalid": "Wybierz oś i kierunek.",
	"game_over": "Twoja rozgrywka jest już zakończona.",
	"used": "W tej turze doktryna była już zmieniana.",
	"axis_limit": "Oś jest już na skraju.",
	"prestige": "Za mało prestiżu.",
}
const AXES: Array[String] = ["A", "B", "C", "D"]

var state: Node = null
var _axis: String = ""
var _direction: int = 0

@onready var _up_btn: Button = %UpButton
@onready var _down_btn: Button = %DownButton
@onready var _edict_btn: Button = %EdictButton
@onready var _council_btn: Button = %CouncilButton
@onready var _imperial_btn: Button = %ImperialCouncilButton	# własna akcja, tylko Chrześcijaństwo Wschodnie
@onready var _preview_label: Label = %PreviewLabel

func _ready() -> void:
	for axis: String in AXES:
		var btn: Button = get_node("%%%sButton" % axis)
		btn.text = "%s / %s" % [UIConstants.AXIS_POLE_NAMES[axis][1], UIConstants.AXIS_POLE_NAMES[axis][-1]]
		btn.pressed.connect(_on_axis_pressed.bind(axis))
	_up_btn.pressed.connect(_on_direction_pressed.bind(1))
	_down_btn.pressed.connect(_on_direction_pressed.bind(-1))
	_edict_btn.pressed.connect(_on_action_pressed.bind(DoctrineManager.ACTION_EDICT))
	_council_btn.pressed.connect(_on_action_pressed.bind(DoctrineManager.ACTION_COUNCIL))
	_imperial_btn.pressed.connect(_on_action_pressed.bind(DoctrineManager.ACTION_IMPERIAL_COUNCIL))
	refresh()

func bind_state(s: Node) -> void:
	state = s
	if is_inside_tree():
		refresh()

func refresh() -> void:
	for axis: String in AXES:
		(get_node("%%%sButton" % axis) as Button).set_pressed_no_signal(axis == _axis)
	_up_btn.set_pressed_no_signal(_direction == 1)
	_down_btn.set_pressed_no_signal(_direction == -1)
	_up_btn.disabled = _axis == ""
	_down_btn.disabled = _axis == ""
	_up_btn.text = "—" if _axis == "" else UIConstants.AXIS_POLE_NAMES[_axis][1]
	_down_btn.text = "—" if _axis == "" else UIConstants.AXIS_POLE_NAMES[_axis][-1]
	if state == null or state.get_player_religion() == null:
		return
	var religion: Religion = state.get_player_religion()
	var dm := DoctrineManager.new()
	_refresh_action(dm, religion, _edict_btn, DoctrineManager.ACTION_EDICT, "Edykt")
	_refresh_action(dm, religion, _council_btn, DoctrineManager.ACTION_COUNCIL, "Sobór")
	_imperial_btn.visible = religion.action_id == OwnActionManager.IMPERIAL_COUNCIL
	_refresh_action(dm, religion, _imperial_btn, DoctrineManager.ACTION_IMPERIAL_COUNCIL, "Sobór cesarski")
	_preview_label.text = _preview_text(dm, religion)

func _refresh_action(dm: DoctrineManager, religion: Religion, btn: Button, kind: String, label: String) -> void:
	btn.text = "%s ±%d (%d⚑)" % [label, int(dm.action_delta(kind)), dm.action_cost(kind)]
	var reason := dm.block_reason(state, religion, kind, _axis, _direction)
	btn.disabled = reason != ""
	# Przerwa dotyczy tylko Soboru cesarskiego, a jej liczbę tur zna tekst własnej akcji.
	btn.tooltip_text = OwnActionTexts.block_text(state, religion, reason) if reason == "cooldown" else BLOCK_TEXTS.get(reason, "")

func _preview_text(dm: DoctrineManager, religion: Religion) -> String:
	# Próbne argumenty: "game_over" i "used" nie zależą od wyboru, więc widać je od razu.
	var blocked := dm.block_reason(state, religion, DoctrineManager.ACTION_EDICT, AXES[0], 1)
	if blocked == "game_over" or blocked == "used":
		return BLOCK_TEXTS[blocked]
	if _axis == "" or _direction == 0:
		return "Wybierz oś i kierunek, aby zobaczyć reakcję frakcji."
	var edict_reason := dm.block_reason(state, religion, DoctrineManager.ACTION_EDICT, _axis, _direction)
	var council_reason := dm.block_reason(state, religion, DoctrineManager.ACTION_COUNCIL, _axis, _direction)
	# Skraj osi dotyczy obu akcji, więc nie ma czego prognozować.
	if edict_reason == "axis_limit":
		return BLOCK_TEXTS[edict_reason]
	var edict := dm.preview(religion, DoctrineManager.ACTION_EDICT, _axis, _direction)
	var council := dm.preview(religion, DoctrineManager.ACTION_COUNCIL, _axis, _direction)
	var lines: Array[String] = []
	if edict_reason != "":
		lines.append("Edykt: %s" % BLOCK_TEXTS[edict_reason])
	if council_reason != "":
		lines.append("Sobór: %s" % BLOCK_TEXTS[council_reason])
	var imperial: Array[Dictionary] = []
	if _imperial_btn.visible:
		var imperial_reason := dm.block_reason(state, religion, DoctrineManager.ACTION_IMPERIAL_COUNCIL, _axis, _direction)
		if imperial_reason == "":
			imperial = dm.preview(religion, DoctrineManager.ACTION_IMPERIAL_COUNCIL, _axis, _direction)
		else:
			lines.append("Sobór cesarski: %s" % OwnActionTexts.block_text(state, religion, imperial_reason))
	lines.append("Napięcie frakcji:")
	for i in edict.size():
		var faction: Faction = edict[i]["faction"]
		lines.append("%s: edykt %+.1f/turę · sobór %d→%d, potem %+.1f/turę" % [
			faction.display_name, edict[i]["per_turn"],
			roundi(faction.tension), roundi(council[i]["tension_after"]), council[i]["per_turn"]])
		if not imperial.is_empty():
			lines[-1] += " · cesarski %d→%d" % [roundi(faction.tension), roundi(imperial[i]["tension_after"])]
	return "\n".join(lines)

func _on_axis_pressed(axis: String) -> void:
	_axis = axis
	refresh()

func _on_direction_pressed(direction: int) -> void:
	_direction = direction
	refresh()

func _on_action_pressed(kind: String) -> void:
	if state == null:
		return
	if DoctrineManager.new().perform(state, state.get_player_religion(), kind, _axis, _direction):
		refresh()
		emit_signal("doctrine_changed")
