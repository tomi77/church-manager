class_name ActionPanel
extends VBoxContainer

signal state_changed

const AxisDeltaPickerScene := preload("res://scenes/ui/world/AxisDeltaPicker.tscn")
const CouncilAxisPickerScene := preload("res://scenes/ui/world/CouncilAxisPicker.tscn")

var state: Node = null
var target_id: String = ""
var _pending_action: String = ""	# akcja czekająca na potwierdzenie; otwarty wybór soboru od niej nie zależy

@onready var _name_label: Label = %TargetNameLabel
@onready var _subtitle_label: Label = %SubtitleLabel
@onready var _trust_label: Label = %TrustLabel
@onready var _econ_label: Label = %EconLabel
@onready var _tension_label: Label = %TensionLabel
@onready var _grievance_box: PanelContainer = %GrievanceBox
@onready var _grievance_label: Label = %GrievanceLabel
@onready var _coalition_box: PanelContainer = %CoalitionBox
@onready var _coalition_label: Label = %CoalitionLabel
@onready var _alliance_btn: Button = %AllianceButton
@onready var _break_alliance_btn: Button = %BreakAllianceButton
@onready var _interdict_btn: Button = %InterdictButton
@onready var _missionaries_btn: Button = %MissionariesButton
@onready var _ecu_council_btn: Button = %EcuCouncilButton
@onready var _vassal_patron_btn: Button = %VassalPatronButton
@onready var _vassal_client_btn: Button = %VassalClientButton
@onready var _vassal_council_btn: Button = %VassalCouncilButton
@onready var _renounce_btn: Button = %RenounceButton
@onready var _release_btn: Button = %ReleaseButton
@onready var _vassal_bonus_label: Label = %VassalBonusLabel
@onready var _terms_label: Label = %TermsLabel
@onready var _rewanz_btn: Button = %RewanzButton
@onready var _closed_label: Label = %ClosedLabel
@onready var _picker_container: VBoxContainer = %PickerContainer
@onready var _picker_label: Label = %PickerLabel
@onready var _confirm_dialog: ConfirmationDialog = %ConfirmDialog

var _picker: AxisDeltaPicker = null			# sobór wasalski: oś i wielkość
var _council_picker: CouncilAxisPicker = null	# sobór ekumeniczny: sama oś

func _ready() -> void:
	_picker = AxisDeltaPickerScene.instantiate()
	_picker_container.add_child(_picker)
	_picker.executed.connect(_on_picker_executed)
	_council_picker = CouncilAxisPickerScene.instantiate()
	_picker_container.add_child(_council_picker)
	_council_picker.axis_chosen.connect(_on_council_axis_chosen)
	_picker_container.visible = false

	_alliance_btn.pressed.connect(_invoke_alliance)
	_break_alliance_btn.pressed.connect(_request_confirm.bind("break_alliance"))
	_interdict_btn.pressed.connect(_request_confirm.bind("interdykt"))
	_missionaries_btn.pressed.connect(_invoke_missionaries)
	_ecu_council_btn.pressed.connect(_show_picker.bind("sobor_ekum"))
	_vassal_patron_btn.pressed.connect(_invoke_vassal_patron)
	_vassal_client_btn.pressed.connect(_invoke_vassal_client)
	_vassal_council_btn.pressed.connect(_show_picker.bind("sobor_wasalski"))
	_renounce_btn.pressed.connect(_request_confirm.bind("renounce"))
	_release_btn.pressed.connect(_request_confirm.bind("release"))
	_rewanz_btn.pressed.connect(_request_confirm.bind("rewanz"))
	_confirm_dialog.confirmed.connect(_on_confirmed)
	_confirm_dialog.canceled.connect(_on_confirm_canceled)

func bind_state(s: Node) -> void:
	state = s

func set_target(id: String) -> void:
	target_id = id
	_picker_container.visible = false
	refresh()

func refresh() -> void:
	if state == null:
		_hide_all()
		return
	var closed := _closed_text()
	_closed_label.text = closed
	_closed_label.visible = closed != ""
	# Otwarte okienka znikają razem z prawem do działania.
	if closed != "":
		_cancel_pending()
	var target: Religion = state.get_religion(target_id)
	var player: Religion = state.get_player_religion()
	if target == null or player == null:
		_hide_all()
		return

	_name_label.text = "%s %s" % [target.icon, target.display_name]
	var rel := _get_rel()
	_trust_label.text = "Zaufanie %s" % UIConstants.format_number(rel.theological_trust)
	_econ_label.text = "Ekonomia %d" % int(rel.economic_cooperation)
	_tension_label.text = "Napięcie %d" % int(rel.military_tension)
	_subtitle_label.text = _build_subtitle(target, player)

	_refresh_grievance(player, target)
	_refresh_coalition(player)
	_refresh_buttons(player, target, rel)
	if closed != "":
		_disable_buttons(closed)
	_refresh_open_picker()

# "" = gracz może działać; inaczej powód blokady wszystkich akcji.
func _closed_text() -> String:
	var player: Religion = state.get_player_religion()
	if player != null and player.defeated_at_turn != -1:
		return ProvinceActions.DEFEATED_TEXT
	return ProvinceActions.GAME_OVER_TEXT if state.is_game_over() else ""

# Silnik i tak odmówi po klęsce i końcu gry; handlery sprawdzają to wcześniej, żeby nie otwierać okienek ani nie wysyłać state_changed.
func _is_closed() -> bool:
	return state == null or _closed_text() != ""

func _cancel_pending() -> void:
	_pending_action = ""
	_picker_container.visible = false
	_confirm_dialog.hide()

func _disable_buttons(reason: String) -> void:
	for button: Button in [_alliance_btn, _break_alliance_btn, _interdict_btn, _missionaries_btn, _ecu_council_btn,
			_vassal_patron_btn, _vassal_client_btn, _vassal_council_btn, _renounce_btn, _release_btn, _rewanz_btn]:
		button.disabled = true
		button.tooltip_text = reason

func _build_subtitle(target: Religion, player: Religion) -> String:
	var parts: Array[String] = []
	if target.suzerain_id == player.id:
		parts.append("nasz klient")
	elif player.suzerain_id == target.id:
		parts.append("nasz patron")
	var rel := _get_rel()
	if rel.alliance_active:
		parts.append("sojusz")
	if _in_active_war(player.id, target.id):
		parts.append("wojna")
	if parts.is_empty():
		parts.append("pokój")
	return " · ".join(parts)

func _grievance_active(player: Religion, target: Religion) -> bool:
	return player.interdict_grievance_from_id == target.id and player.interdict_grievance_until > state.current_turn

func _refresh_grievance(player: Religion, target: Religion) -> void:
	_grievance_box.visible = _grievance_active(player, target)
	if not _grievance_box.visible:
		return
	var last_turn: int = player.interdict_grievance_until - 1	# granica jest wyłączna
	var blocked := _rewanz_block_text(player, target)
	var status := "Casus belli Rewanż dostępne do tury %d (jeszcze przez %s)." % [
		last_turn, UIConstants.turns_text(player.interdict_grievance_until - state.current_turn)]
	var reason := _rewanz_block_reason(player, target)
	if reason == "target_defeated":
		status = blocked	# to się już nie zmieni, więc termin nie ma znaczenia
	# Przy wyczerpaniu termin jest już w powodzie.
	elif reason in ["attacker_exhausted", "defender_exhausted"]:
		status = "Casus belli Rewanż jest teraz zablokowane: %s" % blocked
	elif blocked != "":
		status = "Casus belli Rewanż przepada po turze %d, a teraz jest zablokowane: %s" % [last_turn, blocked]
	_grievance_label.text = "⚠ Interdykt przeciw Tobie, autor: %s.\n%s" % [target.display_name, status]

func _rewanz_block_reason(player: Religion, target: Religion) -> String:
	return WarManager.new().declare_block_reason(player.id, target.id, "rewanz", state)

# "" = można wypowiedzieć wojnę; teksty wspólne z panelem prowincji.
func _rewanz_block_text(player: Religion, target: Religion) -> String:
	var reason := _rewanz_block_reason(player, target)
	match reason:
		"":
			return ""
		"game_over":
			return _closed_text()
		"attacker_exhausted", "defender_exhausted":
			return "%s Rewanż i tak wygaśnie po turze %d." % [
				ProvinceActions.DECLARE_BLOCK_TEXTS[reason], player.interdict_grievance_until - 1]
	return ProvinceActions.DECLARE_BLOCK_TEXTS.get(reason, "Niedostępne.")

func _refresh_coalition(player: Religion) -> void:
	var c: Coalition = null
	for coalition: Coalition in state.active_coalitions:
		if coalition.target_id == player.id:
			c = coalition
			break
	_coalition_box.visible = c != null
	if c != null:
		var member_names: Array[String] = []
		for m_id: String in c.members:
			var r: Religion = state.get_religion(m_id)
			if r != null:
				member_names.append(r.display_name)
		_coalition_label.text = "🔻 Koalicja przeciw nam\nCzłonkowie (%d): %s" % [c.members.size(), ", ".join(member_names)]

func _refresh_buttons(player: Religion, target: Religion, rel: RelationState) -> void:
	_alliance_btn.visible = not rel.alliance_active
	_break_alliance_btn.visible = rel.alliance_active
	_break_alliance_btn.text = "💔 Zerwij sojusz (−%d⚑)" % DiplomacyManager.BREAK_ALLIANCE_PRESTIGE_LOSS
	_renounce_btn.text = "⛓ Wypowiedz zwierzchnictwo (−%d⚑)" % DiplomacyManager.RENOUNCE_PRESTIGE_LOSS
	_break_alliance_btn.disabled = false
	_break_alliance_btn.tooltip_text = "Wymaga potwierdzenia"
	var dm := DiplomacyManager.new()
	var terms: Array[String] = []
	_refresh_action(_alliance_btn, "🔗 Sojusz", "Sojusz", DiplomacyTexts.alliance(state, player.id, target.id), terms,
		dm.action_cost(state, DiplomacyManager.ALLIANCE_PRESTIGE_COST, player.id, target.id))
	_refresh_action(_ecu_council_btn, "⚖ Sobór ekum.", "Sobór", DiplomacyTexts.council(state, player.id, target.id), terms,
		dm.action_cost(state, DiplomacyManager.COUNCIL_PRESTIGE_COST, player.id, target.id))
	_refresh_action(_missionaries_btn, "📜 Misjonarze", "Misjonarze", DiplomacyTexts.missionaries(state, player.id, target.id), terms,
		dm.action_cost(state, DiplomacyManager.MISSIONARIES_PRESTIGE_COST, player.id, target.id))
	_refresh_action(_interdict_btn, "⛔ Interdykt", "Interdykt", DiplomacyTexts.interdict(state, player.id, target.id), terms,
		DiplomacyManager.INTERDICT_PRESTIGE_COST)
	# O zostaniu wasalem decyduje sam gracz, więc jego przewaga nie chowa przycisku.
	var can_bond := player.suzerain_id == "" and target.suzerain_id != player.id
	_vassal_patron_btn.visible = can_bond
	_refresh_action(_vassal_patron_btn, "👑 Wasal: patron", "Ty jako patron", DiplomacyTexts.suzerainty(state, target.id, player.id), terms)
	_vassal_client_btn.visible = can_bond
	_refresh_action(_vassal_client_btn, "⛰ Wasal: klient", "Ty jako wasal", DiplomacyTexts.suzerainty(state, player.id, target.id), terms)
	_vassal_council_btn.visible = target.suzerain_id == player.id
	_refresh_action(_vassal_council_btn, "⚖↓ Sobór wasalski", "Sobór wasalski", DiplomacyTexts.vassal_council(state, player.id, target.id), terms,
		DiplomacyManager.VASSAL_COUNCIL_PRESTIGE_COST)
	if not dm.has_contact(state, player.id, target.id):
		var pricier := "sobór i misjonarze" if rel.alliance_active else "sojusz, sobór i misjonarze"
		terms.append("Brak kontaktu: %s kosztują więcej (×%.1f)." % [pricier, DiplomacyManager.NO_CONTACT_COST_MULTIPLIER])
	_terms_label.text = "\n".join(terms)
	_terms_label.visible = _closed_text() == ""
	_renounce_btn.visible = player.suzerain_id == target.id
	_release_btn.visible = target.suzerain_id == player.id
	for button: Button in [_renounce_btn, _release_btn]:
		button.disabled = false
		button.tooltip_text = "Wymaga potwierdzenia"
	# Przyjęcie działa od razu po kliknięciu, więc brak premii musi być widać wcześniej.
	var wait := dm.suzerainty_bonus_wait(state, rel)
	_vassal_bonus_label.visible = wait > 0 and (_vassal_patron_btn.visible or _vassal_client_btn.visible)
	_vassal_bonus_label.text = "Wasalstwo z tą religią nie da teraz premii (+%d prestiżu patrona, +%d ekonomii). Premia odnowi się za %s." % [
		DiplomacyManager.SUZERAINTY_PATRON_PRESTIGE_GAIN, int(DiplomacyManager.SUZERAINTY_ECON_GAIN),
		UIConstants.turns_text(wait)]
	_rewanz_btn.visible = _grievance_active(player, target)
	_rewanz_btn.tooltip_text = _rewanz_block_text(player, target) if _rewanz_btn.visible else ""
	_rewanz_btn.disabled = _rewanz_btn.tooltip_text != ""

# Akcja, której warunki widać przed kliknięciem: koszt na przycisku, odpowiedź NPC albo powód odmowy pod przyciskami.
func _refresh_action(button: Button, caption: String, term: String, blocked: String, terms: Array[String], cost: int = 0) -> void:
	button.text = caption if cost == 0 else "%s (%d⚑)" % [caption, cost]
	button.disabled = blocked != ""
	button.tooltip_text = blocked
	if button.visible:
		terms.append("%s: %s" % [term, blocked if blocked != "" else "możliwe."])

# === Akcje ===
func _invoke_alliance() -> void:
	if _is_closed():
		return
	var dm := DiplomacyManager.new()
	var _ok := dm.declare_alliance(state, state.player_religion_id, target_id)
	emit_signal("state_changed")
	refresh()

func _invoke_missionaries() -> void:
	if _is_closed():
		return
	var dm := DiplomacyManager.new()
	var _ok := dm.send_missionaries(state, state.player_religion_id, target_id)
	emit_signal("state_changed")
	refresh()

func _invoke_vassal_patron() -> void:
	if _is_closed():
		return
	var dm := DiplomacyManager.new()
	var _ok := dm.recognize_suzerainty(state, target_id, state.player_religion_id)
	emit_signal("state_changed")
	refresh()

func _invoke_vassal_client() -> void:
	if _is_closed():
		return
	var dm := DiplomacyManager.new()
	var _ok := dm.recognize_suzerainty(state, state.player_religion_id, target_id)
	emit_signal("state_changed")
	refresh()

func _show_picker(kind: String) -> void:
	if _is_closed():
		return
	var ecumenical := kind == "sobor_ekum"
	_picker.visible = not ecumenical
	_council_picker.visible = ecumenical
	if ecumenical:
		_refresh_council_picker()
	else:
		_picker.reset()
		_picker_label.text = "Sobór wasalski — wybór ustępstwa:"
	_picker_container.visible = true

func _refresh_council_picker() -> void:
	_council_picker.show_axes(state, state.player_religion_id, target_id)
	_picker_label.text = "Sobór ekumeniczny: wybierz oś, na której obie religie zbliżą się do siebie. Płacisz %d prestiżu, potem obie strony zyskują po %d." % [
		DiplomacyManager.new().action_cost(state, DiplomacyManager.COUNCIL_PRESTIGE_COST, state.player_religion_id, target_id),
		DiplomacyManager.COUNCIL_PRESTIGE_GAIN]

# Stan mógł się zmienić przy otwartym wyborze (np. interdykt albo zwolnienie wasala z tego samego panelu).
func _refresh_open_picker() -> void:
	if not _picker_container.visible:
		return
	var button := _ecu_council_btn if _council_picker.visible else _vassal_council_btn
	if button.disabled or not button.visible:
		_picker_container.visible = false
	elif _council_picker.visible:
		_refresh_council_picker()

func _on_council_axis_chosen(axis: String) -> void:
	if _is_closed():
		return
	var _ok := DiplomacyManager.new().ecumenical_council(state, state.player_religion_id, target_id, axis)
	_picker_container.visible = false
	emit_signal("state_changed")
	refresh()

func _on_picker_executed(axis: String, delta: float) -> void:
	if _is_closed():
		return
	var _ok := DiplomacyManager.new().vassal_council(state, state.player_religion_id, target_id, axis, delta)
	_picker_container.visible = false
	emit_signal("state_changed")
	refresh()

func _request_confirm(kind: String) -> void:
	if _is_closed():
		return
	_pending_action = kind
	var target: Religion = state.get_religion(target_id)
	var name: String = target.display_name if target != null else target_id
	if kind == "interdykt":
		_confirm_dialog.dialog_text = "Rzucić Interdykt na %s? Kosztuje %d prestiżu i podnosi napięcie." % [
			name, DiplomacyManager.INTERDICT_PRESTIGE_COST]
		var joiners := DiplomacyManager.new().condemnation_joiners(state, state.player_religion_id, target_id).map(
			func(id: String) -> String: return state.get_religion(id).display_name)
		if not joiners.is_empty():
			_confirm_dialog.dialog_text += "\nDo potępienia dołączą: %s." % ", ".join(joiners)
		var warning := ProvinceActions.aggression_warning(state, target_id)
		if warning != "":
			_confirm_dialog.dialog_text += "\n" + warning
	elif kind == "rewanz":
		_confirm_dialog.dialog_text = "Wypowiedzieć wojnę %s z CB Rewanż? Akcja jednorazowa." % name
		if not WarManager.new().shares_border(state.player_religion_id, target_id, state):
			_confirm_dialog.dialog_text += "\nUwaga: nie macie wspólnej granicy, więc nie zaatakujesz żadnej prowincji."
	elif kind == "break_alliance":
		_confirm_dialog.dialog_text = "Zerwać sojusz? Sojusznik: %s.\nTracisz %d prestiżu, a napięcie rośnie o %d." % [
			name, DiplomacyManager.BREAK_ALLIANCE_PRESTIGE_LOSS, int(DiplomacyManager.BREAK_ALLIANCE_TENSION_INCREASE)]
	elif kind == "renounce":
		_confirm_dialog.dialog_text = "Wypowiedzieć zwierzchnictwo? Patron: %s.\nTracisz %d prestiżu, a napięcie rośnie o %d." % [
			name, DiplomacyManager.RENOUNCE_PRESTIGE_LOSS, int(DiplomacyManager.RENOUNCE_TENSION_INCREASE)]
	elif kind == "release":
		var wait := DiplomacyManager.new().release_relief_wait(state, _get_rel())
		var relief := "napięcie spada o %d" % int(DiplomacyManager.RELEASE_TENSION_DROP)
		if wait > 0:
			relief = "napięcie nie spadnie (spadek odnowi się za %s)" % UIConstants.turns_text(wait)
		_confirm_dialog.dialog_text = "Zwolnić wasala: %s?\nBez kosztu, %s." % [name, relief]
	_confirm_dialog.reset_size()
	_confirm_dialog.popup_centered()

func _on_confirmed() -> void:
	if _is_closed():
		return
	var action: String = _pending_action
	_pending_action = ""  # clear pierwszy, żeby przypadkowy double-fire był no-op
	if action == "interdykt":
		var dm := DiplomacyManager.new()
		var _ok := dm.proclaim_interdict(state, state.player_religion_id, target_id)
	elif action == "rewanz":
		var wm := WarManager.new()
		var _war := wm.declare_war(state.player_religion_id, target_id, "rewanz", state)
	elif action == "break_alliance":
		DiplomacyManager.new().break_alliance(state, state.player_religion_id, target_id)
	elif action == "renounce":
		DiplomacyManager.new().renounce_suzerainty(state, state.player_religion_id)
	elif action == "release":
		DiplomacyManager.new().release_vassal(state, state.player_religion_id, target_id)
	emit_signal("state_changed")
	refresh()

func _on_confirm_canceled() -> void:
	_pending_action = ""

# === Helpers ===
func _get_rel() -> RelationState:
	var dm := DiplomacyManager.new()
	return dm.get_or_create_relation(state, state.player_religion_id, target_id)

func _in_active_war(a: String, b: String) -> bool:
	for war: War in state.active_wars:
		if war.state == "ENDED":
			continue
		if (war.attacker_id == a and war.defender_id == b) or (war.attacker_id == b and war.defender_id == a):
			return true
	return false

func _hide_all() -> void:
	_name_label.text = ""
	_terms_label.visible = false
	_grievance_box.visible = false
	_coalition_box.visible = false
