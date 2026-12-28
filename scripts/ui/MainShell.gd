class_name MainShell
extends Control

const GameOverDialogScene := preload("res://scenes/ui/dialogs/GameOverDialog.tscn")
const WarDecisionDialogScene := preload("res://scenes/ui/dialogs/WarDecisionDialog.tscn")
const TurnSummaryDialogScene := preload("res://scenes/ui/dialogs/TurnSummaryDialog.tscn")
# Po decyzji pod kursorem ląduje następne okienko albo przycisk zakładki, a po turze
# okienko dostaje fokus, więc drugie kliknięcie ani drugi Enter nie mogą w nie trafić.
const DECISION_CLOSE_GUARD_SEC: float = 0.4

@onready var _header: Header = %Header
@onready var _tab_bar: UITabBar = %TabBar
@onready var _content := %ContentArea
@onready var _map_tab: MapTab = %MapTab
@onready var _faith_tab: FaithTab = %FaithTab
@onready var _world_tab: Control = %WorldTab
@onready var _factions_tab: FactionsTab = %FactionsTab

var state: Node = null

# Flagi zapobiegające ponownemu pokazaniu modalu przy każdym refresh().
var _shown_outcome_modal: bool = false
var _shown_defeat_modal: bool = false
var _active_dialog: GameOverDialog = null
var _war_dialog: WarDecisionDialog = null
var _summary_dialog: TurnSummaryDialog = null
var _pending_summary: Dictionary = {}	# czeka, aż gracz rozstrzygnie decyzje wojenne
var _click_blocker: Control = null
# „Zakończ turę” miał fokus: oddać go po blokadzie za ostatnim okienkiem tury.
var _refocus_end_turn: bool = false

func _ready() -> void:
	_tab_bar.tab_changed.connect(_on_tab_changed)
	_map_tab.navigate_to_diplomacy.connect(_on_navigate_to_diplomacy)
	_map_tab.state_changed.connect(_on_world_state_changed)
	# Po reakcji przyciski przeskakują, a obok płatnych leży darmowe Ignoruj.
	_map_tab.province_defended.connect(_block_input_briefly)
	_header.turn_ended.connect(_on_turn_ended)
	_faith_tab.state_changed.connect(_on_world_state_changed)
	# Pod kursorem ląduje następna idea, a decyzji nie da się cofnąć.
	_faith_tab.idea_decided.connect(_block_input_briefly)
	_faith_tab.tab_requested.connect(set_current_tab)
	_factions_tab.state_changed.connect(_on_world_state_changed)
	if _world_tab.has_signal("state_changed"):
		_world_tab.state_changed.connect(_on_world_state_changed)
	_on_tab_changed(_tab_bar.current_tab)
	# Live mode: StartMenu inicjalizuje autoload GameState i zmienia scenę.
	# Sami podpinamy autoload, bo nikt inny nas nie spina. Testy nadpisują własnym state.
	if state == null and GameState.player_religion_id != "":
		bind_state(GameState)

func bind_state(s: Node) -> void:
	state = s
	_header.bind_state(s)
	_tab_bar.bind_state(s)
	_map_tab.bind_state(s)
	_faith_tab.bind_state(s)
	_factions_tab.bind_state(s)
	if _world_tab.has_method("bind_state"):
		_world_tab.bind_state(s)
	refresh()

func refresh() -> void:
	_header.refresh()
	_tab_bar.refresh()
	if _map_tab.has_method("refresh"):
		_map_tab.refresh()
	_faith_tab.refresh()
	_factions_tab.refresh()
	if _world_tab.has_method("refresh"):
		_world_tab.refresh()
	_refresh_game_over_state()
	_refresh_war_decision()

func _refresh_game_over_state() -> void:
	if state == null:
		return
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
	var closed: bool = state.game_outcome != null or player == null or player.defeated_at_turn != -1
	if closed:
		_close_war_dialog()
		_close_summary_dialog()
		_pending_summary = {}
	elif _war_dialog == null:
		_show_next_war_decision(player)
		if _war_dialog == null and not _pending_summary.is_empty():
			_open_summary_dialog()
	_header.set_end_turn_enabled(state.game_outcome == null and _war_dialog == null and _summary_dialog == null)
	_update_keyboard_lock()

# Przyciemnienie zatrzymuje tylko mysz, więc wszystko pod okienkiem traci też fokus.
# W czasie krótkiej blokady klawisze nie trafiają nigdzie, także w nowe okienko.
func _update_keyboard_lock() -> void:
	var modal: Control = _active_dialog if _active_dialog != null else _war_dialog
	if modal == null:
		modal = _summary_dialog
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
	else:
		_summary_dialog.focus_close_button()

func _show_next_war_decision(player: Religion) -> void:
	for event: DefeatEvent in state.pending_defeat_events:
		if event.religion_id == player.id:
			_open_war_dialog().show_defeat(event)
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
	if not _refocus_end_turn or _war_dialog != null or _summary_dialog != null:
		return
	_refocus_end_turn = false
	if _active_dialog == null:
		_header.focus_end_turn()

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

func _on_new_game_pressed() -> void:
	if state != null and state.has_method("reset"):
		state.reset()
	get_tree().change_scene_to_file("res://scenes/Main.tscn")

func _close_game_over_dialog() -> void:
	if _active_dialog != null:
		_active_dialog.queue_free()
		_active_dialog = null

func _on_dialog_closed() -> void:
	_close_game_over_dialog()
	_update_keyboard_lock()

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
	_map_tab.visible = tab_id == "map"
	_faith_tab.visible = tab_id == "faith"
	_world_tab.visible = tab_id == "world"
	_factions_tab.visible = tab_id == "factions"

func _on_turn_ended() -> void:
	# Przed refresh(): tekst opisuje samą turę, bez tego, co gracz zrobi potem.
	_pending_summary = TurnSummary.build(state)
	_refocus_end_turn = _header.end_turn_has_focus()
	refresh()
	# Także po cichej turze: drugi klik ani drugi Enter nie mogą zakończyć następnej.
	_block_input_briefly()

func _on_world_state_changed() -> void:
	refresh()

func _on_navigate_to_diplomacy(religion_id: String) -> void:
	_tab_bar.set_current_tab("world")
	if _world_tab.has_method("preselect_religion"):
		_world_tab.preselect_religion(religion_id)

func set_current_tab(tab_id: String) -> void:
	_tab_bar.set_current_tab(tab_id)
