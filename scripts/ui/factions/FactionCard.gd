class_name FactionCard
extends PanelContainer

signal response_chosen(faction_id: String, action: String)

@onready var _name_label: Label = %NameLabel
@onready var _dominant_label: Label = %DominantLabel
@onready var _phase_label: Label = %PhaseLabel
@onready var _schism_warning: Label = %SchismWarningLabel
@onready var _influence_value: Label = %InfluenceValue
@onready var _tension_bar: ProgressBar = %TensionBar
@onready var _tension_value: Label = %TensionValue
@onready var _preferences_list: Label = %PreferencesList
@onready var _mood_label: Label = %MoodLabel
@onready var _responses: VBoxContainer = %Responses
@onready var _suppress_btn: Button = %SuppressButton
@onready var _dialog_btn: Button = %DialogButton
@onready var _concession_btn: Button = %ConcessionButton

var _faction: Faction = null
var _religion_id: String = ""	# od niej zależą nazwy rozłamu
var _is_dominant: bool = false
var _can_respond: bool = false
var _prestige: int = 0
var _schism_imminent: bool = false
var _provoked: bool = false	# obecna doktryna podnosi napięcie tej frakcji

func bind_faction(faction: Faction, is_dominant: bool) -> void:
	_faction = faction
	_is_dominant = is_dominant
	if is_inside_tree():
		refresh()

func set_response_state(can_respond: bool, prestige: int) -> void:
	_can_respond = can_respond
	_prestige = prestige
	if is_inside_tree():
		refresh()

func set_religion(religion_id: String) -> void:
	_religion_id = religion_id
	if is_inside_tree():
		refresh()

func set_schism_warning(imminent: bool) -> void:
	_schism_imminent = imminent
	if is_inside_tree():
		refresh()

func set_provoked(provoked: bool) -> void:
	_provoked = provoked
	if is_inside_tree():
		refresh()

func _ready() -> void:
	_suppress_btn.pressed.connect(_emit_response.bind("suppress"))
	_dialog_btn.pressed.connect(_emit_response.bind("dialog"))
	_concession_btn.pressed.connect(_emit_response.bind("concession"))
	if _faction != null:
		refresh()

func _emit_response(action: String) -> void:
	if _faction != null:
		emit_signal("response_chosen", _faction.id, action)

func refresh() -> void:
	if _faction == null:
		_apply_responses()
		return
	_name_label.text = _faction.display_name
	_influence_value.text = "%d%%" % clampi(int(round(_faction.influence * 100.0)), 0, 100)
	_tension_bar.value = _faction.tension
	_tension_value.text = str(roundi(_faction.tension))
	_apply_phase()
	_schism_warning.visible = _schism_imminent
	_schism_warning.text = "%s w następnej turze!" % ActionNames.word(_religion_id, "schism")
	_apply_preferences()
	_apply_style()
	_apply_responses()

func _apply_responses() -> void:
	if _faction == null:
		_responses.visible = false
		return
	_responses.visible = SchismManager.new().get_phase(_faction) >= 1
	_suppress_btn.disabled = not _can_respond or _prestige < SchismManager.SUPPRESS_PRESTIGE_COST
	_dialog_btn.disabled = not _can_respond
	_concession_btn.disabled = not _can_respond or _prestige < SchismManager.KONCESJA_PRESTIGE_COST
	_suppress_btn.text = "Stłum (%d⚑)" % SchismManager.SUPPRESS_PRESTIGE_COST
	_concession_btn.text = "Koncesja (%d⚑)" % SchismManager.KONCESJA_PRESTIGE_COST
	_suppress_btn.tooltip_text = "Napięcie −%d, wpływ frakcji −%d%%, koszt %d prestiżu" % [
		int(SchismManager.TENSION_REDUCE_STLUM), int(SchismManager.INFLUENCE_REDUCE_STLUM * 100.0),
		SchismManager.SUPPRESS_PRESTIGE_COST]
	_dialog_btn.tooltip_text = "Napięcie −%d, a doktryna przesuwa się ku frakcji o %d" % [
		int(SchismManager.TENSION_REDUCE_DIALOGUJ), int(SchismManager.AXIS_CONCESSION_DIALOGUJ)]
	_concession_btn.tooltip_text = "Napięcie −%d, koszt %d prestiżu" % [
		int(SchismManager.TENSION_REDUCE_KONCESJA), SchismManager.KONCESJA_PRESTIGE_COST]

func _apply_phase() -> void:
	var sm := SchismManager.new()
	var phase: int = sm.get_phase(_faction)
	_phase_label.text = ActionNames.word(_religion_id, "schism_phase") if phase == 3 \
			else UIConstants.FACTION_PHASE_LABELS.get(phase, "")
	_phase_label.theme_type_variation = &"Warning" if phase >= 2 else &"Caption"
	_tension_bar.add_theme_stylebox_override("fill", UIConstants.tension_style(phase))

# direction=+1 → więcej tego, co nazywa oś, -1 → mniej.
func _apply_preferences() -> void:
	var parts: Array[String] = []
	for pref: Dictionary in _faction.axis_preferences:
		var axis: String = pref.get("axis", "")
		var direction: int = pref.get("direction", 0)
		if direction == 0 or not UIConstants.AXIS_NAMES_GENITIVE.has(axis):
			continue
		parts.append("%s %s" % ["więcej" if direction > 0 else "mniej", UIConstants.AXIS_NAMES_GENITIVE[axis]])
	_preferences_list.text = "" if parts.is_empty() else "Zadowoli ich: %s" % ", ".join(parts)
	_mood_label.text = "Doktryna ich drażni: napięcie rośnie." if _provoked \
			else "Doktryna ich nie drażni."
	_mood_label.theme_type_variation = &"Warning" if _provoked else &"Caption"

func _apply_style() -> void:
	_dominant_label.visible = _is_dominant
	theme_type_variation = &"SelectedPanel" if _is_dominant else &"PanelContainer"
