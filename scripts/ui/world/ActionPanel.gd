class_name ActionPanel
extends VBoxContainer

signal state_changed

const AxisDeltaPickerScene := preload("res://scenes/ui/world/AxisDeltaPicker.tscn")

var state: Node = null
var target_id: String = ""
var _pending_action: String = ""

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
@onready var _rewanz_btn: Button = %RewanzButton
@onready var _closed_label: Label = %ClosedLabel
@onready var _picker_container: VBoxContainer = %PickerContainer
@onready var _picker_label: Label = %PickerLabel
@onready var _confirm_dialog: ConfirmationDialog = %ConfirmDialog

var _picker: AxisDeltaPicker = null

func _ready() -> void:
	_picker = AxisDeltaPickerScene.instantiate()
	_picker_container.add_child(_picker)
	_picker.executed.connect(_on_picker_executed)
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
	_trust_label.text = "Zaufanie %.1f" % rel.theological_trust
	_econ_label.text = "Ekonomia %d" % int(rel.economic_cooperation)
	_tension_label.text = "Napięcie %d" % int(rel.military_tension)
	_subtitle_label.text = _build_subtitle(target, player)

	_refresh_grievance(player, target)
	_refresh_coalition(player)
	_refresh_buttons(player, target, rel)
	if closed != "":
		_disable_buttons(closed)

# "" = gracz może działać; inaczej powód blokady wszystkich akcji.
func _closed_text() -> String:
	var player: Religion = state.get_player_religion()
	if player != null and player.defeated_at_turn != -1:
		return ProvinceActions.DEFEATED_TEXT
	return ProvinceActions.GAME_OVER_TEXT if state.is_game_over() else ""

# Nie każda akcja silnika sprawdza klęskę i koniec gry, więc pilnuje tego każdy handler.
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
	_break_alliance_btn.disabled = false
	_break_alliance_btn.tooltip_text = "Wymaga potwierdzenia"
	_alliance_btn.disabled = not _alliance_available(player, target, rel)
	_alliance_btn.tooltip_text = _alliance_tooltip(player, target, rel)
	_interdict_btn.disabled = DiplomacyManager.new().interdict_block_reason(state, player.id, target.id) != ""
	_interdict_btn.tooltip_text = _interdict_tooltip(player, target)
	_missionaries_btn.disabled = not _missionaries_available(player, target, rel)
	_missionaries_btn.tooltip_text = _missionaries_tooltip(player, target, rel)
	_ecu_council_btn.disabled = not _ecu_council_available(player, target, rel)
	_ecu_council_btn.tooltip_text = _ecu_council_tooltip(player, target, rel)
	_vassal_patron_btn.visible = _can_show_vassal_patron(player, target)
	_vassal_patron_btn.disabled = not _vassal_patron_available(player, target, rel)
	_vassal_patron_btn.tooltip_text = _vassal_patron_tooltip(player, target, rel)
	_vassal_client_btn.visible = _can_show_vassal_client(player, target)
	_vassal_client_btn.disabled = not _vassal_client_available(player, target, rel)
	_vassal_client_btn.tooltip_text = _vassal_client_tooltip(player, target, rel)
	_vassal_council_btn.visible = target.suzerain_id == player.id
	_vassal_council_btn.disabled = not _vassal_council_available(player, rel)
	_vassal_council_btn.tooltip_text = _vassal_council_tooltip(player, rel)
	_renounce_btn.visible = player.suzerain_id == target.id
	_release_btn.visible = target.suzerain_id == player.id
	for button: Button in [_renounce_btn, _release_btn]:
		button.disabled = false
		button.tooltip_text = "Wymaga potwierdzenia"
	# Przyjęcie działa od razu po kliknięciu, więc brak premii musi być widać wcześniej.
	var wait := DiplomacyManager.new().suzerainty_bonus_wait(state, rel)
	_vassal_bonus_label.visible = wait > 0 and (_vassal_patron_btn.visible or _vassal_client_btn.visible)
	_vassal_bonus_label.text = "Wasalstwo z tą religią nie da teraz premii (+%d prestiżu patrona, +%d ekonomii). Premia odnowi się za %s." % [
		DiplomacyManager.SUZERAINTY_PATRON_PRESTIGE_GAIN, int(DiplomacyManager.SUZERAINTY_ECON_GAIN),
		UIConstants.turns_text(wait)]
	_rewanz_btn.visible = _grievance_active(player, target)
	_rewanz_btn.tooltip_text = _rewanz_block_text(player, target) if _rewanz_btn.visible else ""
	_rewanz_btn.disabled = _rewanz_btn.tooltip_text != ""

# === Warunki dostępności (per spec 09 sek.7) ===
# UWAGA: progi używają >= (allow at boundary) żeby match z engine (declare_alliance
# blokuje gdy `trust < 50 AND economy < 60` — przy trust=50.0 engine pozwala).
func _alliance_available(player: Religion, target: Religion, rel: RelationState) -> bool:
	if player.prestige < DiplomacyManager.ALLIANCE_PRESTIGE_COST: return false
	if _in_active_war(player.id, target.id): return false
	if rel.theological_trust < DiplomacyManager.ALLIANCE_TRUST_THRESHOLD and rel.economic_cooperation < DiplomacyManager.ALLIANCE_ECONOMIC_THRESHOLD: return false
	if player.get_axis("C") < DiplomacyManager.ALLIANCE_EXCLUSIVITY_BLOCK and target.get_axis("C") > DiplomacyManager.ALLIANCE_PARTNER_SYNKRETYZM_BLOCK: return false
	return true

func _alliance_tooltip(player: Religion, target: Religion, rel: RelationState) -> String:
	if player.prestige < DiplomacyManager.ALLIANCE_PRESTIGE_COST:
		return "Brak prestiżu (potrzeba 20)"
	if _in_active_war(player.id, target.id):
		return "Niedostępne podczas wojny"
	if rel.theological_trust < DiplomacyManager.ALLIANCE_TRUST_THRESHOLD and rel.economic_cooperation < DiplomacyManager.ALLIANCE_ECONOMIC_THRESHOLD:
		return "Wymaga zaufania ≥50 lub ekonomii ≥60"
	if player.get_axis("C") < DiplomacyManager.ALLIANCE_EXCLUSIVITY_BLOCK and target.get_axis("C") > DiplomacyManager.ALLIANCE_PARTNER_SYNKRETYZM_BLOCK:
		return "Zablokowane przez Ekskluzywizm gracza vs Synkretyzm partnera"
	return "Sojusz (20⚑)"

func _interdict_tooltip(player: Religion, target: Religion) -> String:
	match DiplomacyManager.new().interdict_block_reason(state, player.id, target.id):
		"": return "Interdykt (15⚑) — wymaga potwierdzenia"
		"prestige": return "Brak prestiżu (potrzeba 15)"
		"target_defeated": return "Ta religia już przegrała."
		"immune": return "Religia odporna na interdykt do tury %d" % (target.interdict_immunity_until - 1)
		"repeat": return "Tę religię możesz potępić ponownie od tury %d." % (
			int(player.last_interdicts[target.id]) + DiplomacyManager.INTERDICT_REPEAT_TURNS)
	return "Niedostępne."

func _missionaries_available(player: Religion, target: Religion, rel: RelationState) -> bool:
	if player.prestige < DiplomacyManager.MISSIONARIES_PRESTIGE_COST: return false
	if rel.theological_trust <= DiplomacyManager.MISSIONARIES_TRUST_THRESHOLD: return false
	if rel.military_tension > DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE: return false
	if player.get_axis("C") < DiplomacyManager.MISSIONARIES_EXCLUSIVITY_BLOCK: return false
	return true

func _missionaries_tooltip(player: Religion, target: Religion, rel: RelationState) -> String:
	if player.prestige < DiplomacyManager.MISSIONARIES_PRESTIGE_COST:
		return "Brak prestiżu (potrzeba 10)"
	if rel.theological_trust <= DiplomacyManager.MISSIONARIES_TRUST_THRESHOLD:
		return "Wymaga zaufania >30"
	if rel.military_tension > DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE:
		return "Napięcie za wysokie (>%d)" % int(DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE)
	if player.get_axis("C") < DiplomacyManager.MISSIONARIES_EXCLUSIVITY_BLOCK:
		return "Twój Ekskluzywizm blokuje (Synkretyzm <20)"
	return "Misjonarze (10⚑)"

func _ecu_council_available(player: Religion, target: Religion, rel: RelationState) -> bool:
	# Engine ecumenical_council używa: trust ≤60 → block, tension >85 → block, C ≤40 → block.
	# UI match: trust > 60, tension ≤ 85, C > 40. Koszt: COUNCIL_PRESTIGE_COST modyfikowany
	# _axis_cost_modifier (B>60 → ×0.8). UI używa nominalnego kosztu (30) — drobne
	# przeszacowanie 6⚑ gdy gracz ma B>60, ale safe (UI stricter).
	if player.prestige < DiplomacyManager.COUNCIL_PRESTIGE_COST: return false
	if rel.theological_trust <= DiplomacyManager.COUNCIL_TRUST_THRESHOLD: return false
	if rel.military_tension > DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE: return false
	if player.get_axis("C") <= DiplomacyManager.COUNCIL_SYNKRETYZM_THRESHOLD: return false
	return true

func _ecu_council_tooltip(player: Religion, target: Religion, rel: RelationState) -> String:
	if player.prestige < DiplomacyManager.COUNCIL_PRESTIGE_COST:
		return "Brak prestiżu (potrzeba 30)"
	if rel.theological_trust <= DiplomacyManager.COUNCIL_TRUST_THRESHOLD:
		return "Wymaga zaufania >60"
	if rel.military_tension > DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE:
		return "Napięcie za wysokie (>85)"
	if player.get_axis("C") <= DiplomacyManager.COUNCIL_SYNKRETYZM_THRESHOLD:
		return "Twój Synkretyzm za niski (potrzeba >40)"
	return "Sobór ekumeniczny (30⚑)"

func _can_show_vassal_patron(player: Religion, target: Religion) -> bool:
	if player.suzerain_id != "": return false
	if target.suzerain_id == player.id: return false
	return true

func _vassal_patron_available(player: Religion, target: Religion, rel: RelationState) -> bool:
	if not _can_show_vassal_patron(player, target): return false
	if target.suzerain_id != "": return false
	if target.get_axis("A") >= DiplomacyManager.SUZERAINTY_DOGMATYZM_BLOCK: return false
	if rel.theological_trust <= DiplomacyManager.SUZERAINTY_TRUST_THRESHOLD: return false
	if _in_active_war(player.id, target.id): return false
	return true

func _vassal_patron_tooltip(player: Religion, target: Religion, rel: RelationState) -> String:
	if target.suzerain_id != "":
		return "NPC ma już patrona"
	if target.get_axis("A") >= DiplomacyManager.SUZERAINTY_DOGMATYZM_BLOCK:
		return "Dogmatyzm NPC za wysoki (≥80)"
	if rel.theological_trust <= DiplomacyManager.SUZERAINTY_TRUST_THRESHOLD:
		return "Wymaga zaufania >40"
	return "Zaproponuj wasalstwo"

func _can_show_vassal_client(player: Religion, target: Religion) -> bool:
	if player.suzerain_id != "": return false
	if target.suzerain_id == player.id: return false
	return player.prestige < target.prestige * 1.5	# heurystyka UI: gracz słabszy

func _vassal_client_available(player: Religion, target: Religion, rel: RelationState) -> bool:
	if not _can_show_vassal_client(player, target): return false
	if player.get_axis("A") >= DiplomacyManager.SUZERAINTY_DOGMATYZM_BLOCK: return false
	if rel.theological_trust <= DiplomacyManager.SUZERAINTY_TRUST_THRESHOLD: return false
	if _in_active_war(player.id, target.id): return false
	return true

func _vassal_client_tooltip(player: Religion, target: Religion, rel: RelationState) -> String:
	if player.get_axis("A") >= DiplomacyManager.SUZERAINTY_DOGMATYZM_BLOCK:
		return "Twój Dogmatyzm za wysoki (≥80)"
	if rel.theological_trust <= DiplomacyManager.SUZERAINTY_TRUST_THRESHOLD:
		return "Wymaga zaufania >40"
	return "Wejdź pod patronat"

func _vassal_council_available(player: Religion, rel: RelationState) -> bool:
	if player.get_axis("B") <= DiplomacyManager.VASSAL_COUNCIL_HIERARCHIA_THRESHOLD: return false
	if state.current_turn <= rel.vassal_council_cooldown_until: return false
	if player.prestige < DiplomacyManager.VASSAL_COUNCIL_PRESTIGE_COST: return false
	return true

func _vassal_council_tooltip(player: Religion, rel: RelationState) -> String:
	if player.get_axis("B") <= DiplomacyManager.VASSAL_COUNCIL_HIERARCHIA_THRESHOLD:
		return "Wymaga Hierarchii >75"
	if state.current_turn <= rel.vassal_council_cooldown_until:
		return "Cooldown do tury %d" % rel.vassal_council_cooldown_until
	if player.prestige < DiplomacyManager.VASSAL_COUNCIL_PRESTIGE_COST:
		return "Brak prestiżu (potrzeba 30)"
	return "Sobór wasalski (30⚑)"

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
	_pending_action = kind
	_picker.reset()
	_picker_label.text = "Sobór ekumeniczny — wybór ustępstwa:" if kind == "sobor_ekum" else "Sobór wasalski — wybór ustępstwa:"
	_picker_container.visible = true

func _on_picker_executed(axis: String, delta: float) -> void:
	if _is_closed():
		return
	var dm := DiplomacyManager.new()
	if _pending_action == "sobor_ekum":
		var _ok := dm.ecumenical_council(state, state.player_religion_id, target_id, axis, delta)
	elif _pending_action == "sobor_wasalski":
		var _ok2 := dm.vassal_council(state, state.player_religion_id, target_id, axis, delta)
	_pending_action = ""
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
		_confirm_dialog.dialog_text = "Rzucić Interdykt na %s? Kosztuje 15 prestiżu i podnosi napięcie." % name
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
	_grievance_box.visible = false
	_coalition_box.visible = false
