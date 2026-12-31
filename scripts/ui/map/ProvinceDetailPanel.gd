class_name ProvinceDetailPanel
extends PanelContainer

signal navigate_to_diplomacy(religion_id: String)
signal war_declared(defender_id: String, cb: String)
signal province_attacked(province_id: String)
signal missionaries_sent(target_id: String)
signal preachers_sent(province_id: String)
signal province_defended(province_id: String)
signal own_action_used(province_id: String)
signal temple_ordered(province_id: String)
signal prayed(province_id: String)
signal aid_sent(province_id: String)
signal feast_started(province_id: String)

var state: Node = null
var current_province_id: String = ""

@onready var _title: Label = %TitleLabel
@onready var _header: ProvinceDetailHeader = %Header
@onready var _pressure: PressureBars = %Pressure
@onready var _protection: Label = %ProtectionLabel
@onready var _actions: ProvinceActions = %Actions
@onready var _defense: DefenseActions = %Defense
@onready var _temple: TempleSection = %Temple
@onready var _disaster: DisasterSection = %Disaster
@onready var _culture: CultureSection = %Culture
@onready var _scroll: ScrollContainer = %Scroll
@onready var _actions_separator: HSeparator = %ActionsSeparator
@onready var _actions_title: Label = %ActionsTitle

func _ready() -> void:
	visible = false
	_actions.navigate_to_diplomacy.connect(_on_navigate)
	_actions.war_declared.connect(_on_war)
	_actions.province_attacked.connect(_on_attack)
	_actions.missionaries_sent.connect(_on_missionaries)
	_actions.preachers_sent.connect(_on_preachers)
	_actions.own_action_used.connect(_on_own_action)
	_defense.reacted.connect(_on_defended)
	_temple.ordered.connect(_on_temple)
	_disaster.prayed.connect(_on_disaster_action.bind("prayed"))
	_disaster.aid_sent.connect(_on_disaster_action.bind("aid_sent"))
	_culture.started.connect(_on_feast)

func bind_state(s: Node) -> void:
	state = s

func set_province(province_id: String) -> void:
	current_province_id = province_id
	if state == null:
		return
	var province: Province = state.province_graph.get_province(province_id)
	_title.text = "" if province == null else province.display_name
	_header.bind(state, province_id)
	_pressure.bind(state, province_id)
	_actions.bind(state, province_id)
	_defense.bind(state, province_id)
	_temple.bind(state, province_id)
	_disaster.bind(state, province_id)
	_culture.bind(state, province_id)
	_refresh_cards()
	_refresh_actions_heading()
	_refresh_protection()
	# Przewinięcie z poprzedniej prowincji mogłoby ukryć ostrzeżenie.
	_scroll.scroll_vertical = 0
	if not visible:
		_defense.guard_clicks()
		_temple.guard_clicks()
		_disaster.guard_clicks()
		_culture.guard_clicks()
		_actions.guard_clicks()
	visible = true

# Zadanie z „Pierwszych kroków” prowadzi do przycisku, który w długim panelu leży poniżej krawędzi okna.
func show_action(task_id: String) -> void:
	var place: Control = {TutorialTexts.PREACHERS: _actions.preach_card(), TutorialTexts.TEMPLE: %TempleCard,
			TutorialTexts.FEAST: %CultureCard}.get(task_id)
	if place == null:
		return
	for i in 2:	# zawijane opisy znają swoją wysokość dopiero po ułożeniu panelu
		await get_tree().process_frame
		if not is_inside_tree():
			return
	_scroll.scroll_vertical += int(place.global_position.y - _scroll.global_position.y)

func clear() -> void:
	current_province_id = ""
	visible = false

func refresh() -> void:
	if current_province_id != "" and state != null:
		_header.refresh()
		_pressure.refresh()
		_actions.refresh()
		_defense.refresh()
		_temple.refresh()
		_disaster.refresh()
		_culture.refresh()
		_refresh_cards()
		_refresh_actions_heading()
		_refresh_protection()

# Pusta sekcja nie zostawia pustej ramki.
func _refresh_cards() -> void:
	%DefenseCard.visible = _defense.visible
	%DisasterCard.visible = _disaster.visible
	%CultureCard.visible = _culture.visible
	%TempleCard.visible = _temple.visible

# Dotyczy też obcej prowincji: kaznodzieje i kultura nic tam teraz nie dodadzą.
func _refresh_protection() -> void:
	var province: Province = state.province_graph.get_province(current_province_id)
	_protection.text = "" if province == null else OwnActionTexts.protection(province, state)
	_protection.visible = _protection.text != ""

# We własnej prowincji ProvinceActions pokazuje najwyżej odbicie spod okupacji i Święty Ogień.
func _refresh_actions_heading() -> void:
	var province: Province = state.province_graph.get_province(current_province_id)
	var has_actions: bool = province != null and _actions.has_content()
	_actions_separator.visible = has_actions
	_actions_title.visible = has_actions

func _on_navigate(religion_id: String) -> void:
	emit_signal("navigate_to_diplomacy", religion_id)

func _on_war(defender_id: String, cb: String) -> void:
	emit_signal("war_declared", defender_id, cb)
	refresh()

func _on_attack(province_id: String) -> void:
	emit_signal("province_attacked", province_id)
	refresh()

func _on_missionaries(target_id: String) -> void:
	emit_signal("missionaries_sent", target_id)
	refresh()

func _on_preachers(province_id: String) -> void:
	emit_signal("preachers_sent", province_id)
	refresh()

func _on_own_action(province_id: String) -> void:
	emit_signal("own_action_used", province_id)
	refresh()

# Powód pod przyciskiem budowy zsuwa to, co pod nim, więc drugi klik dwukliku nie może tam w nic trafić.
func _on_temple(province_id: String) -> void:
	_actions.guard_clicks()
	emit_signal("temple_ordered", province_id)
	refresh()
	_actions.guard_clicks()

# Trwające święto zmienia opis i powód, więc przesuwa to, co pod nimi.
func _on_feast(province_id: String) -> void:
	_temple.guard_clicks()
	_actions.guard_clicks()
	emit_signal("feast_started", province_id)
	refresh()
	_temple.guard_clicks()
	_actions.guard_clicks()

# Wynik modlitwy i pomocy przesuwa to, co pod nim: święto, świątynię i akcje.
func _on_disaster_action(province_id: String, signal_name: String) -> void:
	_culture.guard_clicks()
	_temple.guard_clicks()
	_actions.guard_clicks()
	emit_signal(signal_name, province_id)
	refresh()
	_culture.guard_clicks()
	_temple.guard_clicks()
	_actions.guard_clicks()

func _on_defended(province_id: String) -> void:
	emit_signal("province_defended", province_id)
	refresh()
