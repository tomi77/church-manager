class_name DoctrineActions
extends VBoxContainer

signal doctrine_changed

const BLOCK_TEXTS: Dictionary = {
	"invalid": "Strzałką przy osi wybierz kierunek zmiany.",
	"game_over": "Twoja rozgrywka jest już zakończona.",
	"used": "W tej turze doktryna była już zmieniana.",
	"axis_limit": "Oś jest już na skraju.",
	"prestige": "Za mało prestiżu.",
}
const AXES: Array[String] = ["A", "B", "C", "D"]

var state: Node = null
var _axis: String = ""
var _direction: int = 0

@onready var _edict_btn: Button = %EdictButton
@onready var _council_btn: Button = %CouncilButton
@onready var _imperial_btn: Button = %ImperialCouncilButton	# własna akcja, tylko Chrześcijaństwo Wschodnie
@onready var _preview_label: Label = %PreviewLabel	# powody i podpowiedzi; sama prognoza jest w tabeli
@onready var _forecast: GridContainer = %Forecast

func _ready() -> void:
	for axis: String in AXES:
		var slider := _slider(axis)
		slider.set_poles(UIConstants.AXIS_POLE_NAMES[axis][-1], UIConstants.AXIS_POLE_NAMES[axis][1])
		slider.direction_chosen.connect(_on_direction_chosen.bind(axis))
	_edict_btn.pressed.connect(_on_action_pressed.bind(DoctrineManager.ACTION_EDICT))
	_council_btn.pressed.connect(_on_action_pressed.bind(DoctrineManager.ACTION_COUNCIL))
	_imperial_btn.pressed.connect(_on_action_pressed.bind(DoctrineManager.ACTION_IMPERIAL_COUNCIL))
	for button: Button in [_edict_btn, _council_btn, _imperial_btn]:
		UIConstants.compact_button(button)
	refresh()

func bind_state(s: Node) -> void:
	state = s
	if is_inside_tree():
		refresh()

func refresh() -> void:
	if state == null or state.get_player_religion() == null:
		return
	var religion: Religion = state.get_player_religion()
	var dm := DoctrineManager.new()
	for axis: String in AXES:
		_refresh_slider(dm, religion, axis)
	_refresh_action(dm, religion, _edict_btn, DoctrineManager.ACTION_EDICT, ActionNames.word(religion.id, "edict"))
	_refresh_action(dm, religion, _council_btn, DoctrineManager.ACTION_COUNCIL, ActionNames.word(religion.id, "council"))
	_edict_btn.tooltip_text = ActionNames.tooltip(religion.id, "edict", _edict_btn.tooltip_text)
	_council_btn.tooltip_text = ActionNames.tooltip(religion.id, "council", _council_btn.tooltip_text)
	(%LegendLabel as Label).text = "●  teraz     |  na początku gry     ○  po %s     ◆  po %s     [ ]  progi %d i %d" % [
		ActionNames.word(religion.id, "edict_loc"), ActionNames.word(religion.id, "council_loc"),
		DoctrineEffects.LOW, DoctrineEffects.HIGH]
	_imperial_btn.visible = religion.action_id == OwnActionManager.IMPERIAL_COUNCIL
	_refresh_action(dm, religion, _imperial_btn, DoctrineManager.ACTION_IMPERIAL_COUNCIL, "Sobór cesarski")
	_clear_forecast()
	_preview_label.text = _preview_text(dm, religion)
	_preview_label.visible = _preview_label.text != ""

func _slider(axis: String) -> AxisSlider:
	return get_node("%%%sSlider" % axis)

func _refresh_slider(dm: DoctrineManager, religion: Religion, axis: String) -> void:
	var value := religion.get_axis(axis)
	var direction := _direction if axis == _axis and _closed_reason(dm, religion) == "" else 0
	var after: Array[float] = []
	if direction != 0 and _after(dm, value, DoctrineManager.ACTION_EDICT) != value:
		for kind: String in [DoctrineManager.ACTION_EDICT, DoctrineManager.ACTION_COUNCIL]:
			after.append(_after(dm, value, kind))
	var culture := CultureManager.new().has_culture(religion)
	_slider(axis).set_action_names(religion.id)
	_slider(axis).set_limits(DoctrineTexts.limits(axis, culture, religion.id))
	_slider(axis).set_locked(_closed_reason(dm, religion) != "")
	_slider(axis).show_axis(value, religion.baseline_axes.get(axis, value), direction, after)
	_slider(axis).show_effects(DoctrineTexts.line(axis, value, culture, religion.id) if after.is_empty() \
			else DoctrineTexts.change_line(axis, value, after[0], after[1], culture, religion.id))

func _after(dm: DoctrineManager, value: float, kind: String) -> float:
	return clampf(value + dm.action_delta(kind) * _direction, 0.0, 100.0)

func _refresh_action(dm: DoctrineManager, religion: Religion, btn: Button, kind: String, label: String) -> void:
	var change := "±%d" % int(dm.action_delta(kind))
	if _axis != "" and _closed_reason(dm, religion) == "":
		var value := religion.get_axis(_axis)
		if _after(dm, value, kind) != value:	# na skraju osi nie ma dokąd iść
			change = "%s→%s" % [DoctrineTexts.axis_value(value), DoctrineTexts.axis_value(_after(dm, value, kind))]
	btn.text = "%s %s (%d⚑)" % [label, change, dm.action_cost(kind)]
	var reason := dm.block_reason(state, religion, kind, _axis, _direction)
	btn.disabled = reason != ""
	# Przerwa dotyczy tylko Soboru cesarskiego, a jej liczbę tur zna tekst własnej akcji.
	btn.tooltip_text = OwnActionTexts.block_text(state, religion, reason) if reason == "cooldown" else BLOCK_TEXTS.get(reason, "")

# Powód, przez który w tej turze nie da się już zmienić żadnej osi. Próbne argumenty, bo nie zależy od wyboru.
func _closed_reason(dm: DoctrineManager, religion: Religion) -> String:
	var reason := dm.block_reason(state, religion, DoctrineManager.ACTION_EDICT, AXES[0], 1)
	return reason if reason in ["game_over", "used"] else ""

func _preview_text(dm: DoctrineManager, religion: Religion) -> String:
	var closed := _closed_reason(dm, religion)
	if closed != "":
		return BLOCK_TEXTS[closed]
	if _direction == 0:
		return "Strzałką przy osi wybierz kierunek zmiany, a zobaczysz reakcję frakcji."
	var edict_reason := dm.block_reason(state, religion, DoctrineManager.ACTION_EDICT, _axis, _direction)
	var council_reason := dm.block_reason(state, religion, DoctrineManager.ACTION_COUNCIL, _axis, _direction)
	# Skraj osi dotyczy obu akcji, więc nie ma czego prognozować.
	if edict_reason == "axis_limit":
		return BLOCK_TEXTS[edict_reason]
	var edict := dm.preview(religion, DoctrineManager.ACTION_EDICT, _axis, _direction)
	var council := dm.preview(religion, DoctrineManager.ACTION_COUNCIL, _axis, _direction)
	var lines: Array[String] = []
	if edict_reason != "":
		lines.append("%s: %s" % [ActionNames.word(religion.id, "edict"), BLOCK_TEXTS[edict_reason]])
	if council_reason != "":
		lines.append("%s: %s" % [ActionNames.word(religion.id, "council"), BLOCK_TEXTS[council_reason]])
	var imperial: Array[Dictionary] = []
	if _imperial_btn.visible:
		var imperial_reason := dm.block_reason(state, religion, DoctrineManager.ACTION_IMPERIAL_COUNCIL, _axis, _direction)
		if imperial_reason == "":
			imperial = dm.preview(religion, DoctrineManager.ACTION_IMPERIAL_COUNCIL, _axis, _direction)
		else:
			lines.append("Sobór cesarski: %s" % OwnActionTexts.block_text(state, religion, imperial_reason))
	_fill_forecast(edict, council, imperial)
	return " ".join(lines)

func _clear_forecast() -> void:
	for cell: Node in _forecast.get_children():
		_forecast.remove_child(cell)
		cell.queue_free()

# Wiersz na frakcję, kolumna na akcję: edykt zmienia tylko tempo, sobór także od razu dodaje napięcia.
func _fill_forecast(edict: Array[Dictionary], council: Array[Dictionary], imperial: Array[Dictionary]) -> void:
	var religion_id: String = state.player_religion_id
	var titles: Array[String] = ["Napięcie frakcji", ActionNames.word(religion_id, "edict"),
		ActionNames.word(religion_id, "council")]
	if not imperial.is_empty():
		titles.append("Sobór cesarski")
	_forecast.columns = titles.size()
	for title: String in titles:
		_add_cell(title, 0.0)
	for i in edict.size():
		var faction: Faction = edict[i]["faction"]
		_add_cell(faction.display_name, 0.0)
		_add_cell(_pace(edict[i]["per_turn"]), edict[i]["per_turn"])
		for preview: Array[Dictionary] in [council, imperial]:
			if not preview.is_empty():
				_add_cell("%d→%d, potem %s" % [roundi(faction.tension), roundi(preview[i]["tension_after"]), _pace(preview[i]["per_turn"])], preview[i]["per_turn"])

func _pace(per_turn: float) -> String:
	return "bez zmian" if absf(per_turn) < 0.05 else "%+.1f/turę" % per_turn

# Czerwień: napięcie będzie rosło, zieleń: będzie spadało.
func _add_cell(text: String, per_turn: float) -> void:
	var cell := Label.new()
	cell.theme_type_variation = &"Caption"
	cell.text = text
	if absf(per_turn) >= 0.05:
		cell.add_theme_color_override("font_color", UIConstants.COLOR_AXIS_CHANGE if per_turn > 0.0 else UIConstants.COLOR_CALMER)
	_forecast.add_child(cell)

func _on_direction_chosen(direction: int, axis: String) -> void:
	_axis = axis if direction != 0 else ""
	_direction = direction
	refresh()

func _on_action_pressed(kind: String) -> void:
	if state == null:
		return
	if DoctrineManager.new().perform(state, state.get_player_religion(), kind, _axis, _direction):
		refresh()
		emit_signal("doctrine_changed")
