class_name ActionPanel
extends VBoxContainer

signal state_changed
signal confirm_closed(by_key: bool)	# okienko zniknęło; pod kursorem może być dowolna część gry

const AxisDeltaPickerScene := preload("res://scenes/ui/world/AxisDeltaPicker.tscn")
const CouncilAxisPickerScene := preload("res://scenes/ui/world/CouncilAxisPicker.tscn")

# Przycisk potwierdzenia nazywa akcję, zamiast mówić „OK”.
const CONFIRM_NAMES: Dictionary = {
	"interdykt": ActionNames.CHRISTIAN["interdict_cast"],	# u innych religii inna nazwa z ActionNames
	"rewanz": "Wypowiedz wojnę",
	"break_alliance": "Zerwij sojusz",
	"convene": "Zwołaj koalicję",
	"leave_coalition": "Wystąp z koalicji",
	"renounce": "Wypowiedz zwierzchnictwo",
	"release": "Zwolnij wasala",
	"vassal_client": "Zostań wasalem",
}
const PATRON_VICTORY_NOTE := "Dopóki masz patrona, nie naliczasz własnego zwycięstwa."

var state: Node = null
var target_id: String = ""
var _pending_action: String = ""	# akcja czekająca na potwierdzenie; otwarty wybór soboru od niej nie zależy
var _guard_until_msec: int = 0

@onready var _name_label: Label = %TargetNameLabel
@onready var _trait_label: Label = %TraitLabel
@onready var _bars: VBoxContainer = %Bars
@onready var _rows: VBoxContainer = %Rows
@onready var _available_label: Label = %AvailableLabel
@onready var _blocked_label: Label = %BlockedLabel
@onready var _grievance_box: PanelContainer = %GrievanceBox
@onready var _grievance_label: Label = %GrievanceLabel
@onready var _coalition_box: PanelContainer = %CoalitionBox
@onready var _coalition_label: Label = %CoalitionLabel
@onready var _alliance_btn: Button = %AllianceButton
@onready var _break_alliance_btn: Button = %BreakAllianceButton
@onready var _interdict_btn: Button = %InterdictButton
@onready var _missionaries_btn: Button = %MissionariesButton
@onready var _ecu_council_btn: Button = %EcuCouncilButton
@onready var _legate_btn: Button = %LegateButton	# własna akcja, tylko Chrześcijaństwo Zachodnie
@onready var _convene_btn: Button = %ConveneButton
@onready var _leave_coalition_btn: Button = %LeaveCoalitionButton
@onready var _vassal_patron_btn: Button = %VassalPatronButton
@onready var _vassal_client_btn: Button = %VassalClientButton
@onready var _vassal_council_btn: Button = %VassalCouncilButton
@onready var _renounce_btn: Button = %RenounceButton
@onready var _release_btn: Button = %ReleaseButton
@onready var _terms_label: Label = %TermsLabel
@onready var _rewanz_btn: Button = %RewanzButton
@onready var _closed_label: Label = %ClosedLabel
@onready var _picker_container: VBoxContainer = %PickerContainer
@onready var _picker_label: Label = %PickerLabel
@onready var _confirm_dialog: ConfirmPopup = %ConfirmDialog

var _picker: AxisDeltaPicker = null			# sobór wasalski: oś i wielkość
var _council_picker: CouncilAxisPicker = null	# sobór ekumeniczny: sama oś
var _order: Dictionary = {}		# wiersz → miejsce ze sceny; wiersze wędrują między grupami
var _ok_guard: Timer = null	# do końca OK okienka potwierdzenia jest nieaktywne

func _ready() -> void:
	(%ComradeLabel as Label).text = "Wspólny wróg w wojnie: zaufanie +%s na turę, do %d." % [
		UIConstants.format_number(LandManager.COMRADE_TRUST_PER_TURN), int(DiplomacyManager.ALLIANCE_TRUST_THRESHOLD)]
	for row: Node in _rows.get_children():
		_order[row] = _order.size()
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
	_legate_btn.pressed.connect(_invoke_legate)
	_convene_btn.pressed.connect(_request_confirm.bind("convene"))
	_leave_coalition_btn.pressed.connect(_request_confirm.bind("leave_coalition"))
	_vassal_patron_btn.pressed.connect(_invoke_vassal_patron)
	_vassal_client_btn.pressed.connect(_invoke_vassal_client)
	_vassal_council_btn.pressed.connect(_show_picker.bind("sobor_wasalski"))
	_renounce_btn.pressed.connect(_request_confirm.bind("renounce"))
	_release_btn.pressed.connect(_request_confirm.bind("release"))
	_rewanz_btn.pressed.connect(_request_confirm.bind("rewanz"))
	_confirm_dialog.confirmed.connect(_on_confirmed)
	_confirm_dialog.canceled.connect(_on_confirm_canceled)
	_ok_guard = Timer.new()
	_ok_guard.one_shot = true
	_ok_guard.timeout.connect(_on_ok_guard_timeout)
	add_child(_ok_guard)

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

	_bars.visible = true
	_rows.visible = true
	_name_label.text = "%s %s · %s" % [target.icon, target.display_name, _build_subtitle(target, player)]
	var rel := _get_rel()
	(%StrengthLabel as Label).text = DiplomacyTexts.army_strength(state, target_id)
	(%StrengthLabel as Label).tooltip_text = DiplomacyTexts.army_breakdown(state, target_id)
	var trust_change := DiplomacyTexts.trust_change(state, rel)
	(%TrustChangeLabel as Label).text = trust_change
	(%TrustChangeLabel as Label).visible = trust_change != ""
	(%TrustBar as RelationBar).show_value(rel.theological_trust, DiplomacyTexts.trust_mark(rel.theological_trust, player.id))
	(%EconomyBar as RelationBar).show_value(rel.economic_cooperation, DiplomacyTexts.economy_mark())
	(%TensionBar as RelationBar).show_value(rel.military_tension, DiplomacyTexts.tension_mark(rel.military_tension))
	_trait_label.text = TraitTexts.line(target)
	_trait_label.visible = _trait_label.text != ""

	_refresh_grievance(player, target)
	_refresh_coalition(player, target)
	_refresh_buttons(player, target, rel)
	if closed != "":
		_disable_buttons(closed)
	_sort_rows()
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

func _is_blocked() -> bool:
	return Time.get_ticks_msec() < _guard_until_msec or _is_closed()

# Drugie kliknięcie podwójnego kliknięcia w okienko nie trafia w przycisk pod nim.
func _guard_next_click() -> void:
	_guard_until_msec = Time.get_ticks_msec() + ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC

# Okienko otwiera się nad przyciskami, więc drugie kliknięcie w przycisk nie może trafić w jego potwierdzenie.
func _open_confirm(action_name: String) -> void:
	_confirm_dialog.ask(action_name)
	_confirm_dialog.get_ok_button().disabled = true
	_ok_guard.start(ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC / 1000.0)

func _on_ok_guard_timeout() -> void:
	var ok := _confirm_dialog.get_ok_button()
	ok.disabled = false
	if _confirm_dialog.visible and _confirm_dialog.gui_get_focus_owner() == null:
		ok.grab_focus()

func _cancel_pending() -> void:
	_pending_action = ""
	_picker_container.visible = false
	_confirm_dialog.hide()

func _disable_buttons(reason: String) -> void:
	for row: Node in _rows.get_children():
		if row is HBoxContainer:
			_set_row(row.get_child(0), reason, "")
			row.get_child(1).text = ""	# powód jest już raz nad przyciskami

# Wiersz akcji: przycisk, a obok niego skutek albo powód blokady.
func _set_row(button: Button, blocked: String, effect: String) -> void:
	button.disabled = blocked != ""
	button.tooltip_text = blocked
	(button.get_parent().get_child(1) as Label).text = blocked if blocked != "" else effect

# Najpierw to, co można zrobić. Przestawienie wiersza nie zabiera fokusu przyciskowi.
func _sort_rows() -> void:
	var groups: Array = [[], []]
	for row: Node in _rows.get_children():
		if row is HBoxContainer:
			var button: Button = row.get_child(0)
			row.visible = button.visible
			if button.visible:
				groups[1 if button.disabled else 0].append(row)
	var at := 0
	for i in 2:
		var heading: Label = [_available_label, _blocked_label][i]
		heading.visible = not groups[i].is_empty()
		for node: Node in [heading] + _in_order(groups[i]):
			_rows.move_child(node, at)
			at += 1

func _in_order(rows: Array) -> Array:
	rows.sort_custom(func(a: Node, b: Node) -> bool: return _order[a] < _order[b])
	return rows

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
	_grievance_label.text = "⚠ %s przeciw Tobie, autor: %s.\n%s" % [
		ActionNames.word(target.id, "interdict"), target.display_name, status]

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

# Koalicję przeciw graczowi widać przy każdej religii, a cudzą tylko przy jej celu.
func _refresh_coalition(player: Religion, target: Religion) -> void:
	var lines: Array[String] = []
	for row: Array in [[player.id, " nam"], [target.id, ": " + target.display_name]]:
		var c := CoalitionManager.new().find_against(state, row[0])
		if c == null:
			continue
		lines.append("🔻 Koalicja przeciw%s\nCzłonkowie (%d): %s" % [
			row[1], c.members.size(), DiplomacyTexts.names(state, c.members)])
		# Licznik zeruje dopiero rozliczenie tury, a nowy powód mógł już powstać.
		if c.turns_without_reason > 0 and CoalitionManager.new().reason(state, c.target_id) == "":
			lines.append("Cel nie daje już powodu. Rozpadnie się za %s." % UIConstants.turns_text(
				CoalitionManager.DISSOLUTION_TURNS - c.turns_without_reason))
	_coalition_box.visible = not lines.is_empty()
	_coalition_label.text = "\n".join(lines)

func _refresh_buttons(player: Religion, target: Religion, rel: RelationState) -> void:
	var dm := DiplomacyManager.new()
	var notes: Array[String] = []
	_alliance_btn.visible = not rel.alliance_active
	_refresh_action(_alliance_btn, "🔗 Sojusz", DiplomacyTexts.alliance(state, player.id, target.id),
		"Zgodzi się. Napięcie spada o %d." % int(DiplomacyManager.ALLIANCE_TENSION_DROP),
		dm.action_cost(state, DiplomacyManager.ALLIANCE_PRESTIGE_COST, player.id, target.id))
	_refresh_action(_ecu_council_btn, "⚖ " + ActionNames.word(player.id, "joint_short"), DiplomacyTexts.council(state, player.id, target.id),
		"Zgodzi się. Zbliżacie się na wybranej osi, a zaufanie rośnie.",
		dm.action_cost(state, DiplomacyManager.COUNCIL_PRESTIGE_COST, player.id, target.id))
	_refresh_action(_missionaries_btn, "📜 " + ActionNames.word(player.id, "exchange"), DiplomacyTexts.missionaries(state, player.id, target.id),
		"Zaufanie rośnie od razu, a za %s mogą przyjść idee." % UIConstants.turns_text(DiplomacyManager.MISSIONARIES_TURNS),
		dm.action_cost(state, DiplomacyManager.MISSIONARIES_PRESTIGE_COST, player.id, target.id))
	_refresh_action(_interdict_btn, "⛔ " + ActionNames.word(player.id, "interdict"), DiplomacyTexts.interdict(state, player.id, target.id),
		"Zaufanie spada o %d, a napięcie rośnie o %d." % [
			int(DiplomacyManager.INTERDICT_TRUST_DECREASE), int(DiplomacyManager.INTERDICT_TENSION_INCREASE)],
		DiplomacyManager.INTERDICT_PRESTIGE_COST)
	_legate_btn.visible = player.action_id == OwnActionManager.PAPAL_LEGATE
	if _legate_btn.visible:
		_refresh_legate(player, target, rel)
	var coalition := CoalitionManager.new().find_against(state, target.id)
	var is_member := coalition != null and player.id in coalition.members
	_convene_btn.visible = not is_member
	_refresh_action(_convene_btn, "🔻 Zwołaj koalicję", DiplomacyTexts.coalition(state, player.id, target.id),
		_sentence(DiplomacyTexts.coalition_call(state, player.id, target.id)), CoalitionManager.PRESTIGE_COST)
	# O zostaniu wasalem decyduje sam gracz, więc jego przewaga nie chowa przycisku.
	var can_bond := player.suzerain_id == "" and target.suzerain_id != player.id
	_vassal_patron_btn.visible = can_bond
	_refresh_action(_vassal_patron_btn, "👑 Przyjmij wasala", DiplomacyTexts.suzerainty(state, target.id, player.id),
		"Zgodzi się. Zostaje Twoim wasalem, a Ty zyskujesz %d prestiżu." % TraitManager.new().vassal_prestige(player))
	_vassal_client_btn.visible = can_bond
	_refresh_action(_vassal_client_btn, "⛰ Zostań wasalem", DiplomacyTexts.suzerainty(state, player.id, target.id),
		"Ta religia zostaje Twoim patronem i dostaje od Ciebie trybut. " + PATRON_VICTORY_NOTE)
	if not _vassal_client_btn.disabled:
		_vassal_client_btn.tooltip_text = PATRON_VICTORY_NOTE
	_vassal_council_btn.visible = target.suzerain_id == player.id
	_refresh_action(_vassal_council_btn, "⚖↓ " + ActionNames.word(player.id, "vassal"), DiplomacyTexts.vassal_council(state, player.id, target.id),
		"Przesuwasz wybraną oś wasala.", DiplomacyManager.VASSAL_COUNCIL_PRESTIGE_COST)

	for row: Array in [[_ecu_council_btn, "joint"], [_missionaries_btn, "exchange"], [_interdict_btn, "interdict"],
			[_vassal_council_btn, "vassal"]]:
		row[0].tooltip_text = ActionNames.tooltip(player.id, row[1], row[0].tooltip_text)

	# Wyjścia z więzi zawsze można użyć; skutki rozwija okienko potwierdzenia.
	_break_alliance_btn.visible = rel.alliance_active
	_refresh_action(_break_alliance_btn, "💔 Zerwij sojusz (−%d⚑)" % DiplomacyManager.BREAK_ALLIANCE_PRESTIGE_LOSS, "",
		"Napięcie rośnie o %d." % int(DiplomacyManager.BREAK_ALLIANCE_TENSION_INCREASE))
	_leave_coalition_btn.visible = is_member
	_refresh_action(_leave_coalition_btn, "🔻 Wystąp z koalicji (−%d⚑)" % CoalitionManager.LEAVE_PRESTIGE_LOSS, "",
		"Kończy się Twoja pomoc w wojnach koalicji.")
	_renounce_btn.visible = player.suzerain_id == target.id
	_refresh_action(_renounce_btn, "⛓ Wypowiedz zwierzchnictwo (−%d⚑)" % DiplomacyManager.RENOUNCE_PRESTIGE_LOSS, "",
		"Napięcie rośnie o %d." % int(DiplomacyManager.RENOUNCE_TENSION_INCREASE))
	_release_btn.visible = target.suzerain_id == player.id
	_refresh_action(_release_btn, "🔓 Zwolnij wasala", "",
		"Bez kosztu. Napięcie spada o %d." % int(DiplomacyManager.RELEASE_TENSION_DROP))
	_rewanz_btn.visible = _grievance_active(player, target)
	_refresh_action(_rewanz_btn, "⚔ Rewanż", _rewanz_block_text(player, target) if _rewanz_btn.visible else "",
		"Wypowiadasz wojnę.", WarManager.new().declare_cost("rewanz"))

	if rel.alliance_active:
		notes.append(DiplomacyTexts.ally_help(state, player.id, target.id))
	if not dm.has_contact(state, player.id, target.id):
		var pricier := "%s i %s" % [ActionNames.word(player.id, "joint_brief"), ActionNames.lower(player.id, "exchange")]
		if not rel.alliance_active:
			pricier = "sojusz, " + pricier
		notes.append("Brak kontaktu: %s kosztują więcej (×%.1f)." % [pricier, DiplomacyManager.NO_CONTACT_COST_MULTIPLIER])
	_terms_label.text = "\n".join(notes)
	_terms_label.visible = _closed_text() == "" and not notes.is_empty()

func _sentence(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)

func _refresh_legate(player: Religion, target: Religion, rel: RelationState) -> void:
	var actions := OwnActionManager.new()
	_refresh_action(_legate_btn, "🕊 Legat papieski",
		OwnActionTexts.block_text(state, player, actions.block_reason(state, player, target.id)),
		"Zaufanie %s → %s, następny za %s." % [UIConstants.format_number(rel.theological_trust),
			UIConstants.format_number(actions.legate_trust(state, player, target.id)),
			UIConstants.turns_text(OwnActionManager.COOLDOWNS[OwnActionManager.PAPAL_LEGATE])], actions.cost(player))

func _refresh_action(button: Button, caption: String, blocked: String, effect: String, cost: int = 0) -> void:
	button.text = caption if cost == 0 else "%s (%d⚑)" % [caption, cost]
	_set_row(button, blocked, effect)

# === Akcje ===
func _invoke_alliance() -> void:
	if not _is_blocked():
		_finish(DiplomacyManager.new().declare_alliance(state, state.player_religion_id, target_id))

func _invoke_missionaries() -> void:
	if not _is_blocked():
		_finish(DiplomacyManager.new().send_missionaries(state, state.player_religion_id, target_id))

func _invoke_legate() -> void:
	if not _is_blocked():
		_finish(OwnActionManager.new().use(state, state.get_player_religion(), target_id))

func _invoke_vassal_patron() -> void:
	if not _is_blocked():
		_finish(DiplomacyManager.new().recognize_suzerainty(state, target_id, state.player_religion_id))

# Bez rozpoczętego odliczania nie ma czego tracić, więc nie pytamy.
func _invoke_vassal_client() -> void:
	if _is_blocked():
		return
	if VictoryManager.new().own_victory_countdown(state.get_player_religion(), state).is_empty():
		_finish(DiplomacyManager.new().recognize_suzerainty(state, state.player_religion_id, target_id))
	else:
		_request_confirm("vassal_client")

# Wiersze przechodzą między grupami, więc drugi klik dwukliku trafiłby w inną akcję.
# Blokada działa już podczas sygnału, a czas liczy się od końca odświeżenia.
func _finish(ok: bool) -> void:
	if ok:
		_guard_next_click()
		emit_signal("state_changed")
	refresh()
	if ok:
		_guard_next_click()

func _show_picker(kind: String) -> void:
	if _is_blocked():
		return
	var ecumenical := kind == "sobor_ekum"
	_picker.visible = not ecumenical
	_council_picker.visible = ecumenical
	if ecumenical:
		_refresh_council_picker()
	else:
		_picker.reset()
		_picker_label.text = "%s — wybór ustępstwa:" % ActionNames.word(state.player_religion_id, "vassal")
	_picker_container.visible = true
	_reveal_picker()

# Wybór otwiera się pod przyciskami, zwykle poza widokiem okna. Przewinięcie podkłada pod kursor inną treść.
func _reveal_picker() -> void:
	_guard_next_click()
	for i in 2:	# układ potrzebuje dwóch klatek
		await get_tree().process_frame
		if not is_inside_tree():
			return
	var node := get_parent()
	while node != null and not node is ScrollContainer:
		node = node.get_parent()
	if node != null and _picker_container.is_visible_in_tree():
		(node as ScrollContainer).ensure_control_visible(_picker_container)
		_guard_next_click()

func _refresh_council_picker() -> void:
	_council_picker.show_axes(state, state.player_religion_id, target_id)
	_picker_label.text = "%s: wybierz oś, na której obie religie zbliżą się do siebie. Płacisz %d prestiżu, potem obie strony zyskują po %d." % [
		ActionNames.word(state.player_religion_id, "joint"),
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
	if _is_blocked():
		return
	var ok := DiplomacyManager.new().ecumenical_council(state, state.player_religion_id, target_id, axis)
	_picker_container.visible = false
	_finish(ok)

func _on_picker_executed(axis: String, delta: float) -> void:
	if _is_blocked():
		return
	var ok := DiplomacyManager.new().vassal_council(state, state.player_religion_id, target_id, axis, delta)
	_picker_container.visible = false
	_finish(ok)

func _request_confirm(kind: String) -> void:
	if _is_blocked():
		return
	_pending_action = kind
	var target: Religion = state.get_religion(target_id)
	var name: String = target.display_name if target != null else target_id
	_confirm_dialog.hint = DiplomacyTexts.army_breakdown(state, target_id) if kind == "rewanz" else ""
	if kind == "interdykt":
		_confirm_dialog.dialog_text = "%s? Cel: %s. Koszt %d prestiżu, a napięcie wzrośnie." % [
			ActionNames.word(state.player_religion_id, "interdict_ask"), name, DiplomacyManager.INTERDICT_PRESTIGE_COST]
		var joiners := DiplomacyManager.new().condemnation_joiners(state, state.player_religion_id, target_id).map(
			func(id: String) -> String: return state.get_religion(id).display_name)
		if not joiners.is_empty():
			_confirm_dialog.dialog_text += "\nDo %s dołączą: %s." % [
				ActionNames.word(state.player_religion_id, "interdict_joined_gen"), ", ".join(joiners)]
		var warning := ProvinceActions.aggression_warning(state, target_id)
		if warning != "":
			_confirm_dialog.dialog_text += "\n" + warning
	elif kind == "rewanz":
		_confirm_dialog.dialog_text = "Wypowiedzieć wojnę? Przeciwnik: %s. Powód: Rewanż, koszt %d prestiżu. Prawo do Rewanżu jest jednorazowe." % [
			name, WarManager.new().declare_cost("rewanz")]
		_confirm_dialog.dialog_text += "\n" + DiplomacyTexts.war_forecast(state, target_id, ["rewanz"])
		if not WarManager.new().shares_border(state.player_religion_id, target_id, state):
			_confirm_dialog.dialog_text += "\nUwaga: nie macie wspólnej granicy, więc nie zaatakujesz żadnej prowincji."
	elif kind == "break_alliance":
		_confirm_dialog.dialog_text = "Zerwać sojusz? Sojusznik: %s.\n%s" % [
			name, DiplomacyTexts.alliance_break(state, state.player_religion_id, target_id)]
	elif kind == "convene":
		_confirm_dialog.dialog_text = "Zwołać koalicję przeciw: %s? Kosztuje %d prestiżu.\nPowód: %s" % [
			name, CoalitionManager.PRESTIGE_COST, DiplomacyTexts.coalition_call(state, state.player_religion_id, target_id)]
		var members: Array[String] = [state.player_religion_id]
		members.append_array(CoalitionManager.new().willing(state, state.player_religion_id, target_id))
		_confirm_dialog.dialog_text += DiplomacyTexts.coalition_starts_now(state, target_id, members)
	elif kind == "leave_coalition":
		_confirm_dialog.dialog_text = "Wystąpić z koalicji przeciw: %s?\n%s" % [
			name, DiplomacyTexts.coalition_leave(state, state.player_religion_id, target_id)]
	elif kind == "renounce":
		_confirm_dialog.dialog_text = "Wypowiedzieć zwierzchnictwo? Patron: %s.\nTracisz %d prestiżu, a napięcie rośnie o %d.\n%s" % [
			name, DiplomacyManager.RENOUNCE_PRESTIGE_LOSS, int(DiplomacyManager.RENOUNCE_TENSION_INCREASE), _patronage_break_text()]
	elif kind == "release":
		_confirm_dialog.dialog_text = "Zwolnić wasala: %s?\nBez kosztu, napięcie spada o %d.\n%s" % [
			name, int(DiplomacyManager.RELEASE_TENSION_DROP), _patronage_break_text()]
		if VictoryManager.UNIQUE_VICTORIES.has(state.player_religion_id):
			_confirm_dialog.dialog_text += "\nZiemie tego wasala przestaną się liczyć do Twojego własnego zwycięstwa."
	elif kind == "vassal_client":
		var countdown := VictoryManager.new().own_victory_countdown(state.get_player_religion(), state)
		_confirm_dialog.dialog_text = "Zostać wasalem? Patron: %s.\nOdliczanie do własnego zwycięstwa (%s, %d/%d) przepadnie.\n%s" % [
			name, GameOverDialog.reason_name(countdown["reason"]), countdown["turns"], countdown["required"], PATRON_VICTORY_NOTE]
	_open_confirm(ActionNames.word(state.player_religion_id, "interdict_cast") if kind == "interdykt" else CONFIRM_NAMES[kind])

func _patronage_break_text() -> String:
	return "Do patronatu możecie wrócić od tury %d." % (state.current_turn + DiplomacyManager.VASSALAGE_REPEAT_TURNS)

func _on_confirmed() -> void:
	_execute_pending()
	emit_signal("confirm_closed", _confirm_dialog.closed_by_key)

func _execute_pending() -> void:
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
	elif action == "convene":
		CoalitionManager.new().convene(state, state.player_religion_id, target_id)
	elif action == "leave_coalition":
		CoalitionManager.new().leave(state, state.player_religion_id, target_id)
	elif action == "renounce":
		DiplomacyManager.new().renounce_suzerainty(state, state.player_religion_id)
	elif action == "release":
		DiplomacyManager.new().release_vassal(state, state.player_religion_id, target_id)
	elif action == "vassal_client":
		DiplomacyManager.new().recognize_suzerainty(state, state.player_religion_id, target_id)
	_finish(true)

func _on_confirm_canceled() -> void:
	_pending_action = ""
	_guard_next_click()
	emit_signal("confirm_closed", _confirm_dialog.closed_by_key)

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
	_trait_label.visible = false
	_terms_label.visible = false
	_bars.visible = false
	_rows.visible = false
	_grievance_box.visible = false
	_coalition_box.visible = false
