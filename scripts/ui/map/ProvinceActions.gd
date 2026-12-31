class_name ProvinceActions
extends VBoxContainer

signal navigate_to_diplomacy(religion_id: String)
signal war_declared(defender_id: String, cb: String)
signal province_attacked(province_id: String)
signal missionaries_sent(target_id: String)
signal preachers_sent(province_id: String)
signal own_action_used(province_id: String)

# Po zamknięciu listy CB i po wysłaniu kaznodziejów panel zmienia wysokość i inne
# przyciski przeskakują pod kursor, więc drugie kliknięcie dwukliku nie może w nie trafić.
const LAYOUT_SHIFT_GUARD_MSEC: int = 400
const DEFEATED_TEXT: String = "Twoja religia przegrała: nie możesz już działać."
const GAME_OVER_TEXT: String = "Gra jest rozstrzygnięta."
const DECLARE_BLOCK_TEXTS: Dictionary = {
	"target_defeated": UIConstants.TARGET_DEFEATED_TEXT,
	"at_war": "Już prowadzicie ze sobą wojnę.",
	"prestige": "Za mało prestiżu, by wypowiedzieć wojnę.",
	"attacker_exhausted": "Twoja religia jest zbyt wyczerpana, by zacząć wojnę. Zmęczenie spada co turę, gdy nie prowadzisz żadnej wojny.",
	"defender_exhausted": "Przeciwnik jest zbyt wyczerpany wojną, żeby z nim walczyć.",
	"alliance": "Łączy Was sojusz: nie możesz wypowiedzieć wojny sojusznikowi.",
	"vassal": "Łączy Was zależność wasalna: wojna między patronem a wasalem jest niemożliwa.",
	"coalition": "Jesteście w tej samej koalicji: nie możesz wypowiedzieć wojny partnerowi.",
}
const ATTACK_BLOCK_TEXTS: Dictionary = {
	"used": "Twoje wojsko już uderzyło w tej wojnie. Kolejne uderzenie w następnej turze.",
	"occupied": "Prowincja jest już okupowana. Przejmiesz ją w traktacie pokojowym (okno Świat).",
	"not_adjacent": "Żadna Twoja prowincja nie sąsiaduje z tą prowincją.",
	"invalid_target": "Ta prowincja nie należy do przeciwnika.",
}
const PREACH_BLOCK_TEXTS: Dictionary = {
	"culture": "Twoja religia nie wysyła kaznodziejów: sąsiadów przyciąga jej kultura.",
	"not_adjacent": "Kaznodzieje dotrą tylko do prowincji sąsiadującej z Twoją.",
	"at_war": "Trwa wojna z właścicielem: kaznodzieje nie przejdą.",
	"alliance": "Łączy Was sojusz: nie możesz nawracać ziem sojusznika.",
	"last_province": "To ostatnia prowincja tej religii: nie da się jej nawrócić.",
	"prestige": "Za mało prestiżu: kaznodzieje kosztują %d." % PreacherManager.PRESTIGE_COST,
}
const AGGRESSION_WARNING: String = "⚠ Ten krok znosi ochronę początkową: ta religia będzie mogła już przed turą %d wysyłać do Ciebie kaznodziejów, %s i wypowiedzieć Ci wojnę."
# Pogańska religia nie ma kaznodziejów, więc nimi nie grozi.
const AGGRESSION_WARNING_CULTURE: String = "⚠ Ten krok znosi ochronę początkową: ta religia będzie mogła już przed turą %d nawracać Twoje ziemie kulturą, %s i wypowiedzieć Ci wojnę."

var state: Node = null
var province_id: String = ""
var _attack_result: String = ""
var _attack_result_war: War = null
var _guard_until_msec: int = 0

@onready var _war_btn: Button = %WarButton
@onready var _attack_btn: Button = %AttackButton
@onready var _war_reason: Label = %WarReasonLabel
@onready var _mission_btn: Button = %MissionButton
@onready var _mission_reason: Label = %MissionReasonLabel
@onready var _preach_btn: Button = %PreachButton
@onready var _preach_info: Label = %PreachInfoLabel
@onready var _own_btn: Button = %OwnActionButton	# Święty Ogień albo Ojciec Pustyni
@onready var _own_info: Label = %OwnActionInfoLabel
@onready var _diplomacy_btn: Button = %DiplomacyButton
@onready var _cb_picker: CBPicker = %CBPicker

func _ready() -> void:
	_war_btn.pressed.connect(_on_war_pressed)
	_mission_btn.pressed.connect(_on_mission_pressed)
	_preach_btn.pressed.connect(_on_preach_pressed)
	_own_btn.pressed.connect(_on_own_action_pressed)
	_diplomacy_btn.pressed.connect(_on_diplomacy_pressed)
	_attack_btn.pressed.connect(_on_attack_pressed)
	_cb_picker.cb_chosen.connect(_on_cb_chosen)
	_cb_picker.cancelled.connect(_on_cb_cancelled)
	if state != null and province_id != "":
		refresh()

func bind(s: Node, pid: String) -> void:
	state = s
	province_id = pid
	_attack_result = ""
	if is_inside_tree():
		refresh()

func refresh() -> void:
	_cb_picker.close()	# lista mogła dotyczyć innej prowincji albo nieaktualnego prestiżu i CB
	if state == null or province_id == "":
		return
	var prov: Province = state.province_graph.get_province(province_id)
	if prov == null:
		return
	var player: Religion = state.get_player_religion()
	var owner_id := prov.owner
	var is_player_owned := owner_id == player.id

	# Pogańska religia nie ma kaznodziejów: o jej kulturze mówi CultureSection.
	var preaches := not is_player_owned and not CultureManager.new().has_culture(player)
	_preach_btn.visible = preaches
	_preach_info.visible = preaches
	(%PreachRuleLabel as Label).visible = false	# pokazuje ją _refresh_preach_button
	_refresh_own_action(player, prov)
	_place_info(_own_info, _own_btn)
	if is_player_owned:
		_refresh_recapture(player, prov)
		_mission_btn.visible = false
		_mission_reason.visible = false
		_diplomacy_btn.visible = false
		return

	_mission_btn.visible = true
	_diplomacy_btn.visible = true

	var target: Religion = state.get_religion(owner_id)
	_refresh_war(player, target, prov)
	_refresh_mission_button(player, target)
	if preaches:
		_refresh_preach_button(player, target)
		_place_info(_preach_info, _preach_btn)
	_diplomacy_btn.disabled = false
	_diplomacy_btn.tooltip_text = "Otwórz panel dyplomacji dla religii %s" % target.display_name

# Opis nad przyciskiem kaznodziejów.
func preach_info() -> Control:
	return _preach_info

# Czy panel ma co pokazać pod nagłówkiem akcji; we własnej prowincji tylko przy okupacji, zaraz po jej odbiciu
# i gdy gracz ma Święty Ogień.
func has_content() -> bool:
	return _diplomacy_btn.visible or _attack_btn.visible or _own_btn.visible

# "" = gracz może działać; inaczej powód blokady wszystkich akcji na mapie.
func _closed_text(player: Religion) -> String:
	if player.defeated_at_turn != -1:
		return DEFEATED_TEXT
	return GAME_OVER_TEXT if state.is_game_over() else ""

func _refresh_war(player: Religion, target: Religion, prov: Province) -> void:
	var wm := WarManager.new()
	var war := wm.find_war(player.id, target.id, state)
	_war_btn.visible = war == null
	_attack_btn.visible = war != null
	var text := _closed_text(player)
	if war != null:
		text = _refresh_strike(wm, war, prov, "⚔ Atakuj" if war.attacker_id == player.id else "⚔ Kontratakuj")
	else:
		if text == "":
			text = _declare_block_text(wm, player, target, prov)
		_war_btn.disabled = text != ""
	_show_war_text([_fresh_result(), text])

# Własna prowincja: jedyną akcją wojenną jest odbicie. Po wygranej nieaktywny przycisk zostaje do końca tury
# obok wyniku, więc nic nie przeskakuje pod kursorem.
func _refresh_recapture(player: Religion, prov: Province) -> void:
	var wm := WarManager.new()
	var war := wm.recapture_war(player.id, prov.id, state)
	var result := _fresh_result()
	_war_btn.visible = false
	_attack_btn.visible = war != null or result != ""
	if war == null:
		_attack_btn.disabled = true
		_attack_btn.text = "⚔ Odbij"
		_show_war_text([result])
		return
	var block_text := _refresh_strike(wm, war, prov, "⚔ Odbij")
	# Przy dwóch okupantach wynik może być z innej wojny niż przycisk: bez „jeszcze” wyglądałoby,
	# że odparł nas ten, którego panel teraz wymienia.
	var holder := "Okupuje jeszcze: %s." if result != "" and war != _attack_result_war else "Okupuje: %s."
	_show_war_text([result, holder % state.get_religion(war.other_side(player.id)).display_name, block_text])

# Ustawia przycisk uderzenia i zwraca powód blokady ("" = można uderzyć).
func _refresh_strike(wm: WarManager, war: War, prov: Province, label: String) -> String:
	var player: Religion = state.get_player_religion()
	var text := _closed_text(player)
	if text == "":
		text = _attack_block_text(wm, war)
	_attack_btn.disabled = text != ""
	_attack_btn.text = label if text != "" \
			else "%s (szansa %d%%)" % [label, roundi(wm.win_chance(war, player.id, prov.id, state) * 100.0)]
	return text

# Wynik uderzenia tylko w tej samej turze i dopóki trwa ta sama wojna.
func _fresh_result() -> String:
	var war := _attack_result_war
	var fresh: bool = _attack_result != "" and war.state != "ENDED" \
			and war.last_strike_turn.get(state.player_religion_id, 0) == state.current_turn
	return _attack_result if fresh else ""

func _show_war_text(lines: Array[String]) -> void:
	_war_reason.text = "\n".join(lines.filter(func(line: String) -> bool: return line != ""))
	_war_reason.visible = _war_reason.text != ""

func _declare_block_text(wm: WarManager, player: Religion, target: Religion, prov: Province) -> String:
	# Pokonanemu nie pomoże sąsiedztwo, więc to sprawdzamy najpierw.
	if target.defeated_at_turn != -1:
		return UIConstants.TARGET_DEFEATED_TEXT
	if not wm.borders_province(player.id, prov.id, state):
		return "Brak sąsiedztwa: żadna Twoja prowincja nie sąsiaduje z tą prowincją."
	if not wm.declarable_casus_belli(player, target, state).is_empty():
		return ""
	# Sąsiad ma zawsze co najmniej spór graniczny, więc zostaje powód ogólny.
	return DECLARE_BLOCK_TEXTS.get(
		wm.declare_block_reason(player.id, target.id, WarManager.BORDER_DISPUTE_CB, state), "Niedostępne.")

func _attack_block_text(wm: WarManager, war: War) -> String:
	var player_id: String = state.player_religion_id
	var reason := wm.attack_block_reason(war, player_id, province_id, state)
	match reason:
		"":
			return ""
		"mobilizing":
			return "Mobilizacja. Tury do ataku: %d." % (WarManager.MOBILIZATION_TURNS - war.turns_in_state)
		"resting":
			return "Wojsko umacnia się po wygranej. Tury do kolejnego ataku: %d." % (
				war.resting_until[player_id] - state.current_turn)
		"own_land_first":
			return "Najpierw odbij własne prowincje: %s." % UIConstants.province_names(
				wm.provinces_occupied_by(war, war.other_side(player_id), state), state)
	return ATTACK_BLOCK_TEXTS.get(reason, "Niedostępne.")

func _refresh_mission_button(player: Religion, target: Religion) -> void:
	var text := _mission_block_text(player, target)
	_mission_btn.text = "📜 " + ActionNames.word(player.id, "exchange_send")
	_mission_btn.disabled = text != ""
	var cost := DiplomacyManager.new().missionaries_cost(state, player.id, target.id)
	# Szanse i koszt widać przed kliknięciem, bo niskie zaufanie to ryzyko.
	_mission_reason.text = text if text != "" else "Koszt %d⚑. %s" % [cost, DiplomacyTexts.missionaries_effect(state, player.id, target.id)]
	_mission_reason.visible = true
	_mission_btn.tooltip_text = ActionNames.tooltip(player.id, "exchange", text if text != "" \
			else "%s: %s (koszt %d prestiżu)" % [ActionNames.word(player.id, "exchange"), target.display_name, cost])

func _mission_block_text(player: Religion, target: Religion) -> String:
	var closed := _closed_text(player)
	if closed != "":
		return closed
	var text := DiplomacyTexts.missionaries(state, player.id, target.id)
	return "" if text == "" else "%s: %s" % [ActionNames.word(player.id, "exchange"), text.left(1).to_lower() + text.substr(1)]

# Wspólne z interdyktem w oknie Świat. "" = krok nic już nie zmienia: ochrona minęła albo gracz ją zdjął wcześniej.
static func aggression_warning(game: Node, religion_id: String) -> String:
	var protected: bool = game.current_turn <= TurnManager.NPC_GRACE_TURNS \
			and not game.provoked_by_player.has(religion_id)
	if not protected:
		return ""
	return aggression_text(game, religion_id)

# Treść ostrzeżenia; czynność nazywa się tak, jak u religii, która by ją wykonała.
static func aggression_text(game: Node, religion_id: String) -> String:
	var template := AGGRESSION_WARNING_CULTURE if CultureManager.new().has_culture(game.get_religion(religion_id)) \
			else AGGRESSION_WARNING
	return template % [TurnManager.NPC_GRACE_TURNS + 1, ActionNames.word(religion_id, "interdict_cast_many")]

# Skutek i ostrzeżenie stoją nad przyciskiem, żeby przeczytać je przed kliknięciem; powód blokady pod nim, jak u reszty.
func _place_info(info: Label, button: Button) -> void:
	var at := button.get_index() - (1 if info.get_index() < button.get_index() else 0)
	move_child(info, at + 1 if button.disabled else at)

func _refresh_preach_button(player: Religion, target: Religion) -> void:
	var pm := PreacherManager.new()
	var reason := pm.block_reason(state, player.id, province_id)
	_preach_btn.disabled = reason != ""
	# Przy zablokowanym przycisku powód mówi sam za siebie.
	(%PreachRuleLabel as Label).visible = reason == ""
	# Trwająca misja ma pierwszeństwo przed późniejszą blokadą (wojna, sojusz): bramka działa
	# tylko przy wysyłaniu. Po klęsce i końcu gry tury już nie biegną.
	var mission := pm.mission_of(state, player.id, province_id)
	if mission != null and reason != "game_over":
		_preach_info.text = "Twoi kaznodzieje działają tu jeszcze przez %s." % UIConstants.turns_text(
			mission.turns_remaining)
		return
	match reason:
		"":
			_preach_info.text = "Koszt %d prestiżu. Presja +%s na turę przez %s, napięcie z właścicielem +%d. Prowincja przejdzie do Ciebie po %d turach z presją powyżej %d." % [
				PreacherManager.PRESTIGE_COST,
				UIConstants.format_number(pm.pressure_per_turn(state, player.id, state.province_graph.get_province(province_id))),
				UIConstants.turns_text(PreacherManager.MISSION_TURNS), int(PreacherManager.SEND_TENSION),
				PreacherManager.CONVERSION_TURNS, int(PreacherManager.CONVERSION_PRESSURE)]
			_preach_info.text += OwnActionTexts.protection_delay(state.province_graph.get_province(province_id), state)
			# Ostrzeżenie na początku opisu, który stoi nad przyciskiem.
			_preach_info.text = (aggression_warning(state, target.id) + "\n" + _preach_info.text).strip_edges()
		"game_over":
			_preach_info.text = _closed_text(player)
		"limit":
			_preach_info.text = "Masz już %d misje w drodze." % pm.mission_limit(state, player.id)
		_:
			_preach_info.text = PREACH_BLOCK_TEXTS.get(reason, "Niedostępne.")

# Własna akcja z celem na mapie: Święty Ogień u siebie, Ojciec Pustyni u obcych.
func _refresh_own_action(player: Religion, prov: Province) -> void:
	var at_home := prov.owner == player.id
	_own_btn.visible = player.action_id == (OwnActionManager.SACRED_FIRE if at_home else OwnActionManager.DESERT_FATHER)
	_own_info.visible = _own_btn.visible
	if not _own_btn.visible:
		return
	var actions := OwnActionManager.new()
	var reason := actions.block_reason(state, player, prov.id)
	_own_btn.disabled = reason != ""
	_own_btn.text = "%s %s (%d⚑)" % ["🔥" if at_home else "🏜", OwnActionTexts.action_name(player), actions.cost(player)]
	var pause := "Następny raz za %s." % UIConstants.turns_text(OwnActionManager.COOLDOWNS[player.action_id])
	if reason != "":
		_own_info.text = "%s: %s" % [OwnActionTexts.action_name(player), OwnActionTexts.block_text(state, player, reason)]
	elif at_home:
		_own_info.text = "Usuwa całą obcą presję i przez %s nie dopuszcza nowej. %s" % [
			UIConstants.turns_text(OwnActionManager.FIRE_TURNS), pause]
	else:
		_own_info.text = "%s\nPresja +%s na turę przez %s, napięcie z właścicielem +%d. %s" % [
			aggression_warning(state, prov.owner),
			UIConstants.format_number(PreacherManager.new().pressure_per_turn(state, player.id, prov)),
			UIConstants.turns_text(PreacherManager.MISSION_TURNS), int(PreacherManager.SEND_TENSION), pause]
		_own_info.text = (_own_info.text + OwnActionTexts.protection_delay(prov, state)).strip_edges()

func _on_war_pressed() -> void:
	var prov: Province = state.province_graph.get_province(province_id)
	var player: Religion = state.get_player_religion()
	var target: Religion = state.get_religion(prov.owner)
	if _is_guarded() or _closed_text(player) != "":
		return
	# Lista także przy jednym CB: pokazuje koszt przed wypowiedzeniem.
	var wm := WarManager.new()
	_cb_picker.open(wm.available_casus_belli(player, target, state), target.id, player.prestige,
		DiplomacyTexts.war_forecast(state, target.id, wm.declarable_casus_belli(player, target, state), province_id),
		aggression_warning(state, target.id), DiplomacyTexts.army_breakdown(state, target.id))
	await get_tree().process_frame
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_scroll_to_picker()

func _scroll_to_picker() -> void:
	var node := get_parent()
	while node != null and not node is ScrollContainer:
		node = node.get_parent()
	if node != null and _cb_picker.visible:
		(node as ScrollContainer).ensure_control_visible(_cb_picker)

# Prowincję mogą okupować dwaj wrogowie naraz: bez blokady dwuklik uderzyłby od razu w obu wojnach.
func _on_attack_pressed() -> void:
	if _is_guarded():
		return
	var wm := WarManager.new()
	var prov: Province = state.province_graph.get_province(province_id)
	var player_id: String = state.player_religion_id
	var is_own := prov.owner == player_id
	var war := wm.recapture_war(player_id, province_id, state) if is_own else wm.find_war(player_id, prov.owner, state)
	if war == null:
		return
	var result := wm.attack_province(war, player_id, province_id, state)
	if result["error"] == "":
		var won_text := "Zwycięstwo! Odbita prowincja: %s." if is_own else "Zwycięstwo! Okupujesz: %s."
		var lost_text: String = "Atak odparty. Obrona: %s." % state.get_religion(war.other_side(player_id)).display_name
		_attack_result = won_text % prov.display_name if result["victory"] else lost_text
		Sounds.play("battle_won" if result["victory"] else "battle_lost")
		_attack_result_war = war
		_guard_next_click()
		emit_signal("province_attacked", province_id)
	refresh()
	if result["error"] == "":
		_guard_next_click()

# Panel otwiera się nad mapą, więc drugie kliknięcie dwukliku w prowincję mogłoby trafić w przycisk.
func guard_clicks() -> void:
	_guard_next_click()

# Przed sygnałem, bo blokada ma działać już podczas odświeżania, i po nim, bo dopiero wtedy są nowe przyciski.
func _guard_next_click() -> void:
	_guard_until_msec = Time.get_ticks_msec() + LAYOUT_SHIFT_GUARD_MSEC

func _is_guarded() -> bool:
	return Time.get_ticks_msec() < _guard_until_msec

func _on_cb_chosen(cb: String, defender_id: String) -> void:
	_guard_next_click()
	_execute_war(defender_id, cb)
	_guard_next_click()

func _on_cb_cancelled() -> void:
	if state != null and province_id != "":
		refresh()
	# Lista zniknęła razem z fokusem: wraca na przycisk, który ją otworzył.
	if _cb_picker.cancelled_with_focus:
		_war_btn.grab_focus(not _cb_picker.cancelled_with_ring)
	_guard_next_click()

func _execute_war(defender_id: String, cb: String) -> void:
	var wm := WarManager.new()
	var war := wm.declare_war(state.get_player_religion().id, defender_id, cb, state)
	if war != null:
		emit_signal("war_declared", defender_id, cb)
		refresh()

func _on_mission_pressed() -> void:
	if _is_guarded():
		return
	var prov: Province = state.province_graph.get_province(province_id)
	var dm := DiplomacyManager.new()
	if dm.send_missionaries(state, state.get_player_religion().id, prov.owner):
		emit_signal("missionaries_sent", prov.owner)
		refresh()

func _on_preach_pressed() -> void:
	if _is_guarded():
		return
	if PreacherManager.new().dispatch(state, state.player_religion_id, province_id):
		_guard_next_click()
		emit_signal("preachers_sent", province_id)
		refresh()
		_guard_next_click()

func _on_own_action_pressed() -> void:
	if _is_guarded():
		return
	if OwnActionManager.new().use(state, state.get_player_religion(), province_id):
		_guard_next_click()
		emit_signal("own_action_used", province_id)
		refresh()
		_guard_next_click()

func _on_diplomacy_pressed() -> void:
	if _is_guarded():
		return
	var prov: Province = state.province_graph.get_province(province_id)
	if prov != null:
		emit_signal("navigate_to_diplomacy", prov.owner)
