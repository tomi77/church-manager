class_name UITabBar
extends HBoxContainer

signal tab_changed(tab_id: String)

const TABS := ["map", "faith", "world", "factions"]
const LABELS := {"map": "🗺 Mapa", "faith": "🕌 Wiara", "world": "🌍 Świat", "factions": "👥 Frakcje"}

var current_tab: String = "world"
var state: Node = null

@onready var _buttons := {
	"map": %MapButton,
	"faith": %FaithButton,
	"world": %WorldButton,
	"factions": %FactionsButton,
}
@onready var _dots := {
	"map": %MapDot,
	"faith": %FaithDot,
	"world": %WorldDot,
	"factions": %FactionsDot,
}

func _ready() -> void:
	for tab_id: String in TABS:
		var btn: Button = _buttons[tab_id]
		btn.text = LABELS[tab_id]
		btn.toggle_mode = true
		btn.custom_minimum_size = Vector2(132, 42)
		btn.pressed.connect(_on_tab_pressed.bind(tab_id))
		_dots[tab_id].color = UIConstants.COLOR_DANGER
		_dots[tab_id].size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_refresh_active()

func bind_state(s: Node) -> void:
	state = s
	refresh()

func set_current_tab(tab_id: String) -> void:
	if not tab_id in TABS:
		return
	current_tab = tab_id
	_refresh_active()
	emit_signal("tab_changed", tab_id)

func refresh() -> void:
	_refresh_active()
	_refresh_dots()
	_show_count("faith", _waiting_ideas())
	_show_count("map", _threatened_provinces())

func _show_count(tab_id: String, count: int) -> void:
	_buttons[tab_id].text = LABELS[tab_id] + (" (%d)" % count if count > 0 else "")

func _refresh_active() -> void:
	for tab_id: String in TABS:
		var btn: Button = _buttons[tab_id]
		btn.set_pressed_no_signal(tab_id == current_tab)
		btn.modulate = UIConstants.COLOR_TAB_ACTIVE if tab_id == current_tab else UIConstants.COLOR_TAB_INACTIVE

func _refresh_dots() -> void:
	for tab_id: String in TABS:
		_dots[tab_id].visible = _should_alert(tab_id)

func _should_alert(tab_id: String) -> bool:
	if state == null:
		return false
	var player: Religion = state.get_player_religion()
	if player == null:
		return false
	if tab_id == "faith":
		return _waiting_ideas() > 0
	elif tab_id == "map":
		return _threatened_provinces() > 0
	elif tab_id == "world":
		# Alert gdy koalicja przeciw graczowi LUB grievance window aktywne
		for c: Coalition in state.active_coalitions:
			if c.target_id == player.id:
				return true
		if player.interdict_grievance_until > state.current_turn and player.interdict_grievance_from_id != "":
			return true
	elif tab_id == "factions":
		var worst: Faction = player.most_tense_faction()
		if SchismManager.new().faction_about_to_split(state, player) != null:
			return true
		if worst != null and worst.tension > UIConstants.TENSION_ALERT_THRESHOLD:
			return true
	return false

func _waiting_ideas() -> int:
	return 0 if state == null else DoctrineManager.new().inbox_count(state, state.get_player_religion())

func _threatened_provinces() -> int:
	return 0 if state == null else PreacherManager.new().warnings(state, state.get_player_religion()).size()

func _on_tab_pressed(tab_id: String) -> void:
	set_current_tab(tab_id)
