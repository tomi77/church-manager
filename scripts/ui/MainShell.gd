class_name MainShell
extends Control

const GameOverDialogScene := preload("res://scenes/ui/dialogs/GameOverDialog.tscn")
const WarDecisionDialogScene := preload("res://scenes/ui/dialogs/WarDecisionDialog.tscn")
const TurnSummaryDialogScene := preload("res://scenes/ui/dialogs/TurnSummaryDialog.tscn")
const GameMenuScene := preload("res://scenes/ui/dialogs/GameMenu.tscn")
const WelcomeDialogScene := preload("res://scenes/ui/dialogs/WelcomeDialog.tscn")
# Po decyzji pod kursorem ląduje następne okienko albo przycisk okna, a po turze
# okienko dostaje fokus, więc drugie kliknięcie ani drugi Enter nie mogą w nie trafić.
const DECISION_CLOSE_GUARD_SEC: float = 0.4
# Okno zajmuje około połowy ekranu; na szerokim nie rośnie bez końca, żeby wiersze dało się czytać.
const WINDOW_MIN_WIDTH: float = 620.0
const WINDOW_MAX_WIDTH: float = 720.0
const WINDOW_TITLES: Dictionary = {"faith": "Wiara", "world": "Świat", "factions": "Frakcje"}
const ALERT_MARGIN: float = 12.0
const MAP_CONTROLS_HEIGHT: float = 60.0	# przyciski mapy w lewym dolnym rogu (MapView/Controls)

@onready var _header: Header = %Header
@onready var _tab_bar: UITabBar = %TabBar
@onready var _alert_bar: AlertBar = %AlertBar
@onready var _top_bar: PanelContainer = %TopBar
@onready var _window: PanelContainer = %GameWindow
@onready var _window_title: Label = %WindowTitle
@onready var _window_close: Button = %WindowCloseButton
@onready var _map_tab: MapTab = %MapTab
@onready var _faith_tab: FaithTab = %FaithTab
@onready var _world_tab: WorldTab = %WorldTab
@onready var _factions_tab: FactionsTab = %FactionsTab
@onready var _first_steps: FirstSteps = %FirstSteps
@onready var _turn_banner: TurnBanner = %TurnBanner

var state: Node = null

# Flagi zapobiegające ponownemu pokazaniu modalu przy każdym refresh().
var _shown_outcome_modal: bool = false
var _shown_defeat_modal: bool = false
var _active_dialog: GameOverDialog = null
var _war_dialog: WarDecisionDialog = null
var _defeat_total: int = 0	# ile klęsk gracza było w obecnej serii; 0 = nie ma serii
var _summary_dialog: TurnSummaryDialog = null
var _menu: GameMenu = null
var _welcome: WelcomeDialog = null
var _focus_before_menu: Control = null
var _pending_summary: Dictionary = {}	# czeka, aż gracz rozstrzygnie decyzje wojenne
var _click_blocker: Control = null
# „Zakończ turę” miał fokus: oddać go po blokadzie za ostatnim okienkiem tury.
var _refocus_end_turn: bool = false
var _focus_after_guard: Control = null	# dokąd wraca fokus po przejściu do okna albo prowincji
var _focus_ring: bool = false	# przed przejściem ramka fokusu była widoczna, czyli gracz używa klawiatury
var _keyboard_used: bool = false	# ostatnio wciśnięto klawisz, a nie przycisk myszy
var _events_heard: int = 0	# tyle zdarzeń tury miało już szansę zabrzmieć
var _end_sounded: bool = false
var _save_queued: bool = false

func _ready() -> void:
	_tab_bar.tab_changed.connect(_on_tab_changed)
	_window_close.pressed.connect(_close_window)
	_alert_bar.tab_requested.connect(func(id: String) -> void: _go_to(set_current_tab.bind(id), _window_close))
	_alert_bar.religion_requested.connect(_on_navigate_to_diplomacy)
	_alert_bar.province_requested.connect(func(id: String) -> void:
		_go_to(_map_tab.open_province.bind(id), _alert_bar.get_node("%ThreatAlert")))
	_map_tab.province_opened.connect(_on_province_opened)
	_map_tab.province_closed.connect(_on_province_closed)
	_map_tab.religion_picked.connect(func(id: String) -> void: _world_tab.preselect_religion(id))
	_world_tab.confirm_closed.connect(_on_confirm_closed)
	_world_tab.religion_shown.connect(_on_religion_shown)
	_top_bar.resized.connect(_place)
	resized.connect(_place)
	_place()
	_map_tab.navigate_to_diplomacy.connect(_on_navigate_to_diplomacy)
	_map_tab.state_changed.connect(_on_world_state_changed)
	# Po reakcji przyciski przeskakują, a obok płatnych leży darmowe „Wycisz ostrzeżenie”.
	_map_tab.province_defended.connect(func() -> void: _block_input_to(_map_tab.close_button()))
	_header.turn_ended.connect(_on_turn_ended)
	_header.menu_requested.connect(_open_menu)
	_first_steps.task_chosen.connect(_on_task_chosen)
	_first_steps.progress_changed.connect(_queue_save)
	_first_steps.layout_changed.connect(func() -> void: _map_tab.set_covered_left(_first_steps.covered_width()))
	# Pod zamkniętą listą leży mapa.
	_first_steps.dismissed.connect(func() -> void: _block_input_to(_tab_bar.buttons()[0]))
	_faith_tab.state_changed.connect(_on_world_state_changed)
	# Pod kursorem ląduje następna idea, a decyzji nie da się cofnąć.
	_faith_tab.idea_decided.connect(func() -> void: _block_input_to(_faith_tab.page_button()))
	_faith_tab.tab_requested.connect(func(id: String) -> void:
		_go_to(set_current_tab.bind(id), _window_close if id != UITabBar.MAP else _tab_bar.get_node("%FaithButton")))
	_factions_tab.state_changed.connect(_on_world_state_changed)
	if _world_tab.has_signal("state_changed"):
		_world_tab.state_changed.connect(_on_world_state_changed)
	_on_tab_changed(_tab_bar.current_tab)
	_tab_bar.focus_tab(UITabBar.TABS[0])	# pierwszy Tab ma iść po pasku, a nie przez wszystkie miasta
	# Live mode: StartMenu inicjalizuje autoload GameState i zmienia scenę.
	# Sami podpinamy autoload, bo nikt inny nas nie spina. Testy nadpisują własnym state.
	if state == null and GameState.player_religion_id != "":
		bind_state(GameState)

func bind_state(s: Node) -> void:
	state = s
	_defeat_total = 0
	_events_heard = s.turn_events.size()
	_header.bind_state(s)
	_tab_bar.bind_state(s)
	_alert_bar.bind_state(s)
	_map_tab.bind_state(s)
	_faith_tab.bind_state(s)
	_factions_tab.bind_state(s)
	if _world_tab.has_method("bind_state"):
		_world_tab.bind_state(s)
	_first_steps.bind_state(s)
	_first_steps.closed = UserSettings.first_steps_hidden()	# zostaje w menu gry; postęp i tak się liczy
	var saved_steps: Variant = SaveSlots.restored_extras.get("first_steps")
	if saved_steps is Dictionary:
		_first_steps.restore(saved_steps)
	refresh()
	if _war_dialog != null:	# wczytana partia czeka na decyzję, a gracz mógł kliknąć „Kontynuuj” dwa razy
		_block_input_briefly()
	_welcome_new_game()

func refresh() -> void:
	_header.refresh()
	_tab_bar.refresh()
	_alert_bar.refresh()
	_place_alerts()
	if _map_tab.has_method("refresh"):
		_map_tab.refresh()
	_faith_tab.refresh()
	_factions_tab.refresh()
	if _world_tab.has_method("refresh"):
		_world_tab.refresh()
	_refresh_game_over_state()
	_refresh_war_decision()
	_refresh_first_steps()

func _refresh_game_over_state() -> void:
	if state == null:
		return
	# Koniec gry brzmi raz, także gdy przyszedł poza turą.
	var end := Sounds.end_sound(state)
	if end != "" and not _end_sounded:
		_end_sounded = true
		Sounds.play(end)
	# 1) Sprawdź game_outcome (wygrana / cap turowy)
	if state.game_outcome != null and not _shown_outcome_modal:
		_shown_outcome_modal = true
		_show_outcome_dialog(state.game_outcome)
		_header.set_end_turn_enabled(false)
		return
	# 2) Sprawdź czy gracz przegrał (defeated_at_turn != -1)
	if not _shown_defeat_modal:
		var player: Religion = state.get_player_religion()
		if player != null and player.defeated_at_turn != -1:
			_shown_defeat_modal = true
			_show_player_defeat_dialog(player)

# Jedna decyzja naraz, potem podsumowanie tury; End Turn wraca dopiero po nich (spec 23).
func _refresh_war_decision() -> void:
	if state == null:
		return
	var player: Religion = state.get_player_religion()
	# Po końcu gry i po klęsce gracz niczego już nie rozstrzyga, także w otwartym okienku.
	if _is_decided():
		_close_war_dialog()
		_close_summary_dialog()
		_close_welcome()
		_pending_summary = {}
	elif _war_dialog == null:
		_show_next_war_decision(player)
		if _war_dialog == null and not _pending_summary.is_empty():
			_open_summary_dialog()
	_header.set_end_turn_enabled(state.game_outcome == null and _war_dialog == null and _summary_dialog == null)
	_wire_keyboard()
	_update_keyboard_lock()

# Partia skończona albo religia gracza pokonana.
func _is_decided() -> bool:
	var player: Religion = state.get_player_religion()
	return state.game_outcome != null or player == null or player.defeated_at_turn != -1

# Przyciemnienie zatrzymuje tylko mysz, więc wszystko pod okienkiem traci też fokus.
# W czasie krótkiej blokady klawisze nie trafiają nigdzie, także w nowe okienko.
func _update_keyboard_lock() -> void:
	var modal: Control = _active_dialog if _active_dialog != null else _war_dialog
	if modal == null:
		modal = _summary_dialog if _summary_dialog != null else _menu
	if modal == null:
		modal = _welcome
	for child: Node in get_children():
		var control := child as Control
		if control == null or control == _click_blocker:
			continue
		var usable: bool = _click_blocker == null and (modal == null or control == modal)
		control.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED if usable \
				else Control.FOCUS_BEHAVIOR_DISABLED
	if modal == null or _click_blocker != null:
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null and modal.is_ancestor_of(focused):
		return
	if _active_dialog != null:
		_active_dialog.focus_default_button()
	elif _war_dialog != null:
		_war_dialog.focus_first_option()
	elif _summary_dialog != null:
		_summary_dialog.focus_close_button()
	elif _menu != null:
		_menu.focus_default_button()
	else:
		_welcome.focus_default_button()

func _show_next_war_decision(player: Religion) -> void:
	var defeats: Array = state.pending_defeat_events.filter(
		func(event: DefeatEvent) -> bool: return event.religion_id == player.id)
	if defeats.is_empty():
		_defeat_total = 0
	else:
		_defeat_total = maxi(_defeat_total, defeats.size())
		_open_war_dialog().show_defeat(defeats[0], _defeat_total - defeats.size() + 1, _defeat_total)
		return
	for offer: PeaceOffer in state.pending_peace_offers:
		if WarManager.new().is_offer_valid(offer, state):
			_open_war_dialog().show_peace_offer(offer)
			return
	for offer: Dictionary in state.pending_support_calls:
		if SupportManager.new().is_call_valid(state, offer):
			_open_war_dialog().show_support_call(offer)
			return
	for offer: Dictionary in state.pending_condemnations:
		if DiplomacyManager.new().can_join_condemnation(state, player.id, offer["from_id"], offer["target_id"]):
			_open_war_dialog().show_condemnation(offer)
			return
	for offer: Dictionary in state.pending_coalition_invites:
		if CoalitionManager.new().is_invite_valid(state, offer):
			_open_war_dialog().show_coalition_invite(offer)
			return
	for offer: Dictionary in state.pending_proposals:
		if ProposalManager.new().block_reason(state, offer) == "":
			_open_war_dialog().show_proposal(offer)
			return

func _open_war_dialog() -> WarDecisionDialog:
	_war_dialog = WarDecisionDialogScene.instantiate()
	add_child(_war_dialog)
	_war_dialog.bind_state(state)
	_war_dialog.resolved.connect(_on_war_decision_resolved)
	return _war_dialog

func _close_war_dialog() -> void:
	if _war_dialog != null:
		_war_dialog.queue_free()
		_war_dialog = null

func _on_war_decision_resolved() -> void:
	_close_war_dialog()
	_hear_war()
	refresh()
	# Po refresh(), żeby blokada leżała nad nowo otwartym okienkiem.
	_block_input_briefly()

func _open_summary_dialog() -> void:
	_summary_dialog = TurnSummaryDialogScene.instantiate()
	add_child(_summary_dialog)
	_summary_dialog.show_summary(_pending_summary, state.current_turn - 1)
	_summary_dialog.closed.connect(_on_summary_closed)
	_pending_summary = {}

func _close_summary_dialog() -> void:
	if _summary_dialog != null:
		_summary_dialog.queue_free()
		_summary_dialog = null

func _on_summary_closed() -> void:
	_close_summary_dialog()
	refresh()
	_block_input_briefly()

func _block_input_briefly() -> void:
	_remove_click_blocker()
	var blocker := Control.new()
	blocker.set_anchors_preset(Control.PRESET_FULL_RECT)
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = DECISION_CLOSE_GUARD_SEC
	timer.autostart = true
	timer.timeout.connect(_on_input_guard_timeout)
	blocker.add_child(timer)
	add_child(blocker)
	_click_blocker = blocker
	_update_keyboard_lock()

func _remove_click_blocker() -> void:
	if _click_blocker != null:
		_click_blocker.queue_free()
		_click_blocker = null

func _on_input_guard_timeout() -> void:
	_remove_click_blocker()
	_update_keyboard_lock()
	_restore_focus()

func _restore_focus() -> void:
	if _war_dialog != null or _summary_dialog != null or _welcome != null:
		return
	if _active_dialog == null:
		if _refocus_end_turn:
			_header.focus_end_turn()
		elif _focus_after_guard != null and _focus_after_guard.is_visible_in_tree():
			_focus_after_guard.grab_focus(not _focus_ring)
	_refocus_end_turn = false
	_focus_after_guard = null

func _show_outcome_dialog(outcome: GameOutcome) -> void:
	_close_game_over_dialog()
	_active_dialog = GameOverDialogScene.instantiate()
	add_child(_active_dialog)
	_active_dialog.bind_state(state)
	_active_dialog.show_outcome(outcome)
	_active_dialog.new_game_pressed.connect(_on_new_game_pressed)
	_active_dialog.closed.connect(_on_dialog_closed)

func _show_player_defeat_dialog(player: Religion) -> void:
	_close_game_over_dialog()
	_active_dialog = GameOverDialogScene.instantiate()
	add_child(_active_dialog)
	_active_dialog.bind_state(state)
	# Spec 12 I3: powód zapisany na Religion przez VictoryManager w momencie wykrycia przegranej.
	# Fallback "elimination" dla retrofitu — religie pokonane przed wprowadzeniem pola.
	var reason: String = player.defeated_reason if player.defeated_reason != "" else "elimination"
	_active_dialog.show_player_defeat(player.id, reason)
	_active_dialog.new_game_pressed.connect(_on_new_game_pressed)
	_active_dialog.closed.connect(_on_dialog_closed)

# ---------- zapis partii (spec 27) ----------

# Jeden zapis na klatkę, choć jeden ruch odświeża powłokę kilka razy.
func _queue_save() -> void:
	if _save_queued or state == null or SaveSlots.current == -1:
		return
	_save_queued = true
	_save.call_deferred()

# Rozstrzygnięta partia zwalnia miejsce.
func _save() -> void:
	_save_queued = false
	if state == null or SaveSlots.current == -1:
		return
	if _is_decided():
		SaveSlots.erase(SaveSlots.current)
		SaveSlots.leave()
		return
	var worked_before := SaveSlots.last_save_ok
	if SaveSlots.save_current(state, {"first_steps": _first_steps.progress()}) != worked_before:
		_alert_bar.refresh()
		_place_alerts()

# Ostatni zapis przed wyjściem. false = nie udał się, a gracz jeszcze nie zgodził się na stratę: menu pyta.
func _saved_or_accepted(signal_name: String) -> bool:
	_save()
	if _menu == null or _menu.needs_confirmation or _is_decided() or SaveSlots.is_safe():
		return true
	_menu.needs_confirmation = true
	_menu.ask(signal_name)
	return false

func _on_quit_chosen() -> void:
	if _saved_or_accepted("quit_chosen"):
		_quit_game()

func _on_new_game_pressed() -> void:
	if not _saved_or_accepted("end_game_chosen"):
		return
	SaveSlots.leave()	# przed reset(), żeby pusty stan nie zastąpił partii
	if state != null and state.has_method("reset"):
		state.reset()
	_open_start_screen()

func _open_start_screen() -> void:
	get_tree().change_scene_to_file("res://scenes/Main.tscn")

func _quit_game() -> void:
	get_tree().quit()

# ---------- menu gry (spec 26) ----------

func _open_menu() -> void:
	if state == null or _click_blocker != null or _active_dialog != null or _war_dialog != null \
			or _summary_dialog != null or _menu != null or _welcome != null:
		return
	_focus_before_menu = get_viewport().gui_get_focus_owner()
	_map_tab.release_press()	# Esc przy wciśniętym przycisku: puszczenie nie otworzy prowincji pod menu
	_menu = GameMenuScene.instantiate()
	_menu.needs_confirmation = not _is_decided() and not SaveSlots.is_safe()
	_menu.save_text = _save_text()
	_menu.first_steps_available = not _is_decided()
	add_child(_menu)
	_menu.resumed.connect(_close_menu)
	_menu.first_steps_chosen.connect(_on_first_steps_chosen)
	_menu.page_changed.connect(_block_input_briefly)
	_menu.end_game_chosen.connect(_on_new_game_pressed)
	_menu.quit_chosen.connect(_on_quit_chosen)
	_update_keyboard_lock()

func _save_text() -> String:
	if _is_decided():
		return ""
	return "Partia zapisuje się sama." if SaveSlots.is_safe() else "Ta partia nie jest zapisana."

func _close_menu() -> void:
	_menu.queue_free()
	_menu = null
	_block_input_to(_focus_before_menu)	# pod „Wróć do gry” leży mapa

# ---------- samouczek (spec 23, etap 9c-2) ----------

# Okno powitalne tylko w pierwszej turze nowej partii i dopóki gracz go nie wyłączy.
func _welcome_new_game() -> void:
	if not SaveSlots.restored_extras.is_empty():
		return
	if state == null or _welcome != null or state.get_player_religion() == null or state.current_turn != 1 \
			or _is_decided() or not UserSettings.load_settings().show_welcome:
		return
	_welcome = WelcomeDialogScene.instantiate()
	add_child(_welcome)
	_welcome.bind_state(state)
	_welcome.closed.connect(_on_welcome_closed)
	_block_input_briefly()	# drugi klik z ekranu wyboru religii nie może go zamknąć

func _close_welcome() -> void:
	if _welcome != null:
		_welcome.queue_free()
		_welcome = null

func _on_welcome_closed(hide_next: bool) -> void:
	if hide_next:
		var settings := UserSettings.load_settings()
		settings.show_welcome = false
		settings.save()
	_close_welcome()
	_block_input_to(_tab_bar.buttons()[0])	# pod oknem leży mapa

# Lista jest tylko na samej mapie: okno i panel prowincji ją chowają, a po rozstrzygnięciu znika.
func _refresh_first_steps() -> void:
	if state == null or state.get_player_religion() == null:
		return
	_first_steps.observe()
	_queue_save()	# każda zmiana stanu, okna i prowincji przechodzi tędy
	_first_steps.set_blocked(_window.visible or _map_tab.has_open_province() or _is_decided())

func _on_task_chosen(task: Dictionary) -> void:
	match task["target"]:
		"province":
			_go_to(_map_tab.open_province.bind(task["target_id"]), _map_tab.close_button())
			_map_tab.show_action(task["id"])
		"religion":
			_on_navigate_to_diplomacy(task["target_id"])
		"factions":
			_go_to(set_current_tab.bind("factions"), _window_close)
		"faith":
			_go_to(func() -> void:
				_faith_tab.show_page(FaithTab.Page.DOCTRINE)
				set_current_tab("faith"), _window_close)

func _on_first_steps_chosen() -> void:
	_menu.queue_free()
	_menu = null
	_update_keyboard_lock()
	set_current_tab(UITabBar.MAP)
	if _map_tab.has_open_province():
		_map_tab.close_panel()
	_first_steps.reopen()
	_refresh_first_steps()
	_block_input_to(_first_steps.default_button())

func _close_game_over_dialog() -> void:
	if _active_dialog != null:
		_active_dialog.queue_free()
		_active_dialog = null

func _on_dialog_closed() -> void:
	_close_game_over_dialog()
	_update_keyboard_lock()
	# Nie na przycisku akcji: kolejny Enter nie może niczego uruchomić (× tylko zamyka okno).
	if _window.visible:
		_window_close.grab_focus()
	else:
		_map_tab.focus_map()

# Test helpers — publiczne by testy mogły inspekcjonować stan modalu.

func get_active_game_over_dialog_count() -> int:
	var count: int = 0
	for child in get_children():
		if child is GameOverDialog and not child.is_queued_for_deletion():
			count += 1
	return count

func is_end_turn_disabled() -> bool:
	return _header.is_end_turn_disabled()

func _on_tab_changed(tab_id: String) -> void:
	var opened: bool = tab_id != UITabBar.MAP
	_faith_tab.visible = tab_id == "faith"
	_world_tab.visible = tab_id == "world"
	_factions_tab.visible = tab_id == "factions"
	_window.visible = opened
	_window_title.text = WINDOW_TITLES.get(tab_id, "")
	_wire_keyboard()
	_map_tab.show_religion(_world_tab.shown_religion() if _world_tab.visible else "")
	if opened and _map_tab.has_open_province():
		_map_tab.close_panel()
	_cover_map()
	if _world_tab.visible:
		_map_tab.reveal_religion(_world_tab.shown_religion())
	if state != null and state.get_player_religion() != null:
		_first_steps.note_window(tab_id)
	_refresh_first_steps()

func _on_religion_shown(religion_id: String) -> void:
	if _world_tab.visible:
		_map_tab.show_religion(religion_id)
		_map_tab.reveal_religion(religion_id)

# Wołane po każdej zmianie okna i stanu „Zakończ turę”.
func _wire_keyboard() -> void:
	var close: Button = _window_close if _window.visible else null
	if _map_tab.has_open_province():
		close = _map_tab.close_button()
	_header.wire_keyboard(_tab_bar.buttons(), close)

# ---------- układ: mapa pod spodem, pasek u góry, okno z prawej ----------

func _place() -> void:
	var top := _top_bar.size.y
	_map_tab.set_covered_top(top)
	_alert_bar.offset_top = top + ALERT_MARGIN
	_window.offset_top = top
	_window.offset_left = -clampf(size.x * 0.5, WINDOW_MIN_WIDTH, WINDOW_MAX_WIDTH)
	_cover_map()

func _cover_map() -> void:
	if not _map_tab.has_open_province():
		_map_tab.set_covered_right(-_window.offset_left if _window.visible else 0.0)
	_place_alerts()

# Ostrzeżenia zostają na odsłoniętej części mapy.
func _place_alerts() -> void:
	_alert_bar.fit_to(size.x - _map_tab.covered_right() - 2.0 * ALERT_MARGIN)
	_alert_bar.offset_right = -_map_tab.covered_right() - ALERT_MARGIN
	var height := _alert_bar.needed_height()
	_map_tab.set_alerts_height(height + 2.0 * ALERT_MARGIN if height > 0.0 else 0.0)
	var top := _alert_bar.offset_top + (height + ALERT_MARGIN if height > 0.0 else 0.0)
	_first_steps.fit(top, size.y - MAP_CONTROLS_HEIGHT)

func _close_window() -> void:
	var closed: String = _tab_bar.current_tab
	var focused := get_viewport().gui_get_focus_owner()
	var ring := focused != null and focused.has_focus(true)
	var focus_lost := focused != null and _window.is_ancestor_of(focused)	# fokus był na × albo w oknie
	set_current_tab(UITabBar.MAP)
	if closed != UITabBar.MAP and focus_lost:
		_tab_bar.focus_tab(closed, not ring)

# Tylko do ramki fokusu: przycisk, który był wciśnięty, zwykle już nie istnieje, gdy trzeba ją odtworzyć.
func _input(event: InputEvent) -> void:
	if (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed():
		_keyboard_used = event is InputEventKey

# Pod okienkiem i w czasie blokady fokus jest wyłączony; wtedy Esc nie należy do okna.
# Otwartą prowincję zamyka wcześniej MapTab, więc menu pokazuje się dopiero, gdy nic nie jest otwarte.
func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") \
			or _window_close.get_focus_mode_with_override() == Control.FOCUS_NONE:
		return
	if _window.visible:
		_close_window()
	else:
		_open_menu()
	get_viewport().set_input_as_handled()

func _on_turn_ended() -> void:
	# Przed refresh(): tekst opisuje samą turę, bez tego, co gracz zrobi potem.
	_pending_summary = TurnSummary.build(state)
	_refocus_end_turn = _header.end_turn_has_focus()
	_events_heard = state.turn_events.size()
	var ended_before := _end_sounded
	refresh()
	if ended_before or not _end_sounded:	# turę kończącą grę słychać tylko jako koniec gry
		Sounds.play(Sounds.turn_sound(state.turn_events, state.player_religion_id))
	_show_quiet_turn()
	# Także po cichej turze: drugi klik ani drugi Enter nie mogą zakończyć następnej.
	_block_input_briefly()

# Bez okienka po turze sam licznik na pasku łatwo przeoczyć.
func _show_quiet_turn() -> void:
	if _active_dialog != null or _war_dialog != null or _summary_dialog != null or _is_decided():
		_turn_banner.dismiss()
		return
	_turn_banner.show_turn(state.current_turn, _header.prestige_change, _header.faithful_change,
		size.x - _map_tab.covered_right())

func _on_world_state_changed() -> void:
	_hear_war()	# przed refresh(): koniec gry jest ważniejszy
	refresh()
	_keep_focus_in_window.call_deferred()	# po odświeżeniu samego okna, które może schować wciśnięty przycisk

# Wypowiedzenie wojny i dołączenie do cudzej brzmią od razu, którąkolwiek drogą gracz to zrobił.
func _hear_war() -> void:
	if state == null:
		return
	var events: Array = state.turn_events.slice(_events_heard)
	_events_heard = state.turn_events.size()
	if Sounds.started_war(events, state.player_religion_id):
		Sounds.play("war")

# Akcja schowała swój przycisk: klawiatura zostaje w oknie albo panelu prowincji, zamiast wrócić na mapę.
func _keep_focus_in_window() -> void:
	var close: Button = _map_tab.close_button() if _map_tab.has_open_province() else _window_close
	if _keyboard_used and close.is_visible_in_tree() and _click_blocker == null and _active_dialog == null \
			and get_viewport().gui_get_focus_owner() == null \
			and close.get_focus_mode_with_override() != Control.FOCUS_NONE:
		close.grab_focus()

func _on_confirm_closed(by_key: bool) -> void:
	_keyboard_used = by_key
	var focused := get_viewport().gui_get_focus_owner()	# może już należeć do okienka, które otworzyła sama akcja
	_block_input_to(focused if focused != null and _window.is_ancestor_of(focused) else _window_close)

func _on_navigate_to_diplomacy(religion_id: String) -> void:
	_go_to(func() -> void:
		_world_tab.preselect_religion(religion_id)	# przed otwarciem, bo ono przesuwa mapę na wybraną religię
		_tab_bar.set_current_tab("world"), _window_close)

# Nowa treść ląduje pod kursorem, więc drugi klik dwukliku nie może w nią trafić (akcje kosztują prestiż).
func _go_to(open: Callable, focus: Control) -> void:
	var focused := get_viewport().gui_get_focus_owner()
	_focus_ring = focused != null and focused.has_focus(true)
	open.call()
	_focus_after_guard = focus
	_block_input_briefly()

# Kliknięty przycisk właśnie zniknął albo zmienił treść, więc fokus wraca na bezpieczny przycisk obok.
func _block_input_to(focus: Control) -> void:
	_focus_ring = _keyboard_used
	_focus_after_guard = focus
	_block_input_briefly()

func _on_province_opened() -> void:
	set_current_tab(UITabBar.MAP)
	_wire_keyboard()
	if state != null:
		_first_steps.note_province_opened(_map_tab.open_province_id())
	_refresh_first_steps()

func _on_province_closed() -> void:
	_wire_keyboard()
	_place_alerts()
	_refresh_first_steps()

func set_current_tab(tab_id: String) -> void:
	_tab_bar.set_current_tab(tab_id)
