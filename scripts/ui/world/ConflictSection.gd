class_name ConflictSection
extends VBoxContainer

signal state_changed

const WAR_STATE_TEXTS: Dictionary = {
	"MOBILIZING": "mobilizacja",
	"BATTLING": "walki",
}
# Mieści prawie trzy zwykłe wiersze albo prawie dwa najwyższe; reszta się przewija, żeby relacje zostały na ekranie 720p.
const LIST_MAX_HEIGHT: float = 330.0

var state: Node = null
var _guard_until_msec: int = 0

@onready var _header_label: Label = %HeaderLabel
@onready var _list_scroll: ScrollContainer = %ListScroll
@onready var _list_vbox: VBoxContainer = %ListVBox

func _ready() -> void:
	_list_vbox.minimum_size_changed.connect(_fit_list_height)

# ScrollContainer sam nie rośnie z treścią, więc wysokość ustawiamy do limitu.
func _fit_list_height() -> void:
	_list_scroll.custom_minimum_size.y = minf(_list_vbox.get_combined_minimum_size().y, LIST_MAX_HEIGHT)

func bind_state(s: Node) -> void:
	state = s
	refresh()

func refresh() -> void:
	if state == null:
		return
	for child in _list_vbox.get_children():
		_list_vbox.remove_child(child)	# od razu, żeby okno wiedziało, że wciśnięty przycisk oddał fokus
		child.queue_free()

	var player_id: String = state.player_religion_id
	var wars := _player_wars(player_id)

	var supported: Array[War] = state.active_wars.filter(func(war: War) -> bool: return war.is_supported_by(player_id))
	visible = wars.size() + supported.size() > 0
	_header_label.text = "⚔ Aktywne konflikty" + (" (%d)" % wars.size() if not wars.is_empty() else "")

	for war: War in wars:
		var row := _build_row(war, player_id)
		_list_vbox.add_child(row)
	for war: War in supported:
		_list_vbox.add_child(_build_support_label(war, player_id))

func _player_wars(player_id: String) -> Array[War]:
	var wars: Array[War] = []
	for war: War in state.active_wars:
		if war.state == "ENDED":
			continue
		if war.attacker_id == player_id or war.defender_id == player_id:
			wars.append(war)
	return wars

# Cudza wojna, w której gracz pomaga: kosztuje zmęczenie, więc ma być widoczna.
func _build_support_label(war: War, player_id: String) -> Label:
	var side_id := war.defender_id if player_id in SupportManager.new().supporters(war, war.defender_id) else war.attacker_id
	var label := Label.new()
	label.text = "Wspierasz w wojnie: %s (przeciwnik: %s)%s. +%d zmęczenia na turę, koniec przy %d (teraz %d)." % [
		state.get_religion(side_id).display_name, state.get_religion(war.other_side(side_id)).display_name,
		"" if war.coalition_supporters.has(player_id) else ", tylko w walce o ziemie zaatakowanego",
		int(SupportManager.WEARINESS_PER_TURN), int(SupportManager.WEARINESS_LIMIT), int(state.get_player_religion().war_weariness)]
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

# Powód, dla którego gracz nie może już użyć żadnego przycisku; "" = może.
func _closed_text() -> String:
	if state.get_player_religion().defeated_at_turn != -1:
		return "Twoja religia została pokonana: o wojnie i pokoju nie decydujesz już Ty."
	if state.is_game_over():
		return "Gra jest rozstrzygnięta."
	return ""

func _build_row(war: War, player_id: String) -> VBoxContainer:
	var row := VBoxContainer.new()
	var buttons := HBoxContainer.new()
	var is_attacker := war.attacker_id == player_id
	var other_id := war.other_side(player_id)
	var other: Religion = state.get_religion(other_id)
	var player: Religion = state.get_player_religion()
	var wm := WarManager.new()

	var info := VBoxContainer.new()
	row.add_child(info)
	row.add_child(buttons)
	var title := Label.new()
	title.text = "%s %s · %s · %s · %s" % [
		other.icon, other.display_name,
		"atakujesz" if is_attacker else "bronisz się",
		UIConstants.casus_belli_label(war.casus_belli),
		WAR_STATE_TEXTS.get(war.state, war.state),
	]
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.tooltip_text = title.text
	info.add_child(title)

	var closed := _closed_text()
	var council_cost := DiplomacyManager.PEACE_COUNCIL_PRESTIGE_COST
	var council := _add_button(buttons, "%s (%d⚑)" % [ActionNames.word(state.player_religion_id, "peace"), council_cost],
		_on_peace_council_pressed.bind(war))
	council.disabled = closed != "" or player.prestige < council_cost
	council.tooltip_text = ActionNames.hint(player_id, "peace")

	var lines: Array[String] = ["Bitwy wygrane: Ty %d, oni %d · zmęczenie: Ty %d, oni %d" % [
		war.battles_won if is_attacker else war.battles_lost, war.battles_lost if is_attacker else war.battles_won,
		int(player.war_weariness), int(other.war_weariness)]]
	var gained := wm.provinces_occupied_by(war, player_id, state)
	if not gained.is_empty():
		lines.append("Okupujesz: " + UIConstants.province_names(gained, state))
	var lost := wm.provinces_occupied_by(war, other_id, state)
	if not lost.is_empty():
		lines.append("Okupują Twoje: %s.%s" % [UIConstants.province_names(lost, state),
			" Dopóki trwa okupacja, możesz je odbijać z mapy." if closed == "" else ""])
	for row_texts: Array in [[player_id, "Wspierają Cię", "Twoje"], [other_id, "Wspierają przeciwnika", "jego"]]:
		var helpers: Array[String] = []
		for id: String in SupportManager.new().supporters(war, row_texts[0]):
			# Sam sojusznik pomaga tylko obrońcy: bronić i odbijać jego ziemie; koalicja w każdej walce.
			helpers.append(state.get_religion(id).display_name + ("" if war.coalition_supporters.get(id, "") == row_texts[0]
				else " (tylko w walce o %s ziemie)" % row_texts[2]))
		if not helpers.is_empty():
			lines.append("%s: %s." % [row_texts[1], ", ".join(helpers)])
	for side_and_text: Array in [[player_id, "Umacniasz się"], [other_id, "Oni się umacniają"]]:
		var rest: int = war.resting_until.get(side_and_text[0], 0) - state.current_turn
		if rest > 0 and closed == "":
			lines.append("%s po wygranej jeszcze przez %s." % [side_and_text[1], UIConstants.turns_text(rest)])
	if closed != "":
		lines.append(closed)
	elif council.disabled:
		lines.append("%s: potrzeba %d prestiżu, masz %d." % [ActionNames.word(player.id, "peace"), council_cost, player.prestige])
	_add_peace_button(buttons, wm, war, "Biały pokój", {}, lines, closed != "")
	_add_peace_button(buttons, wm, war, "Pokój z aneksją", wm.annexation_terms(war, state), lines, closed != "")

	var details := Label.new()
	details.name = "Details"
	details.text = "\n".join(lines)
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.theme_type_variation = &"Caption"
	info.add_child(details)
	return row

func _add_button(buttons: HBoxContainer, text: String, action: Callable) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.pressed.connect(action)
	buttons.add_child(btn)
	return btn

# Powód odmowy trafia do widocznych szczegółów wojny, nie tylko do podpowiedzi.
func _add_peace_button(buttons: HBoxContainer, wm: WarManager, war: War, text: String, terms: Dictionary, lines: Array[String], closed: bool) -> void:
	var btn := _add_button(buttons, text, _on_peace_pressed.bind(war, terms))
	var reason := wm.peace_block_reason(war, state.player_religion_id, terms, state)
	btn.disabled = closed or reason != ""
	if btn.disabled and not closed:	# po klęsce lub końcu gry jeden wspólny powód zamiast osobnych
		lines.append("%s: %s" % [text, _peace_block_text(reason, war, terms)])

func _peace_block_text(reason: String, war: War, terms: Dictionary) -> String:
	match reason:
		"refused":
			return "odmówią, dopóki ich zmęczenie nie przekroczy %d." % int(
				WarManager.ACCEPT_ANNEXATION_WEARINESS if terms.has("annexation") else WarManager.ACCEPT_WHITE_PEACE_WEARINESS)
		"no_occupation":
			if WarManager.new().occupier_id(war, state) != "":
				return "najpierw odbij własne prowincje."
			return "najpierw zdobądź prowincję (mapa → %s)." % (
				"Atakuj" if war.attacker_id == state.player_religion_id else "Kontratakuj")
	return "niedostępne."

# Silnik nie sprawdza klęski proponującego pokój, a przy soborze także końca gry.
func _is_blocked() -> bool:
	return Time.get_ticks_msec() < _guard_until_msec or _closed_text() != ""

# Po udanej akcji wiersze przebudowują się i przesuwają pod kursorem, więc drugie
# kliknięcie dwukliku nie może zakończyć kolejnej wojny ani zwołać drugiego soboru.
func _guard_next_click() -> void:
	_guard_until_msec = Time.get_ticks_msec() + ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC

# Blokada działa już podczas sygnału, a czas liczy się od końca odświeżenia, bo dopiero wtedy są nowe przyciski.
func _finish_action(ok: bool) -> void:
	if ok:
		_guard_next_click()
		emit_signal("state_changed")
	refresh()
	if ok:
		_guard_next_click()

func _on_peace_pressed(war: War, terms: Dictionary) -> void:
	if _is_blocked():
		return
	_finish_action(WarManager.new().propose_peace(war, state.player_religion_id, terms, state))

func _on_peace_council_pressed(_war: War) -> void:
	if _is_blocked():
		return
	_finish_action(DiplomacyManager.new().peace_council(state, state.player_religion_id))
