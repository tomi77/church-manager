extends GutTest

const GameOverDialogScene := preload("res://scenes/ui/dialogs/GameOverDialog.tscn")

func _make_outcome(winner_id: String = "islam", reason: String = "domination") -> GameOutcome:
	var o := GameOutcome.new()
	o.winner_id = winner_id
	o.reason = reason
	o.end_turn = 87
	o.ranking = [
		{"religion_id": "islam", "prestige": 540, "provinces": 6},
		{"religion_id": "western_christianity", "prestige": 510, "provinces": 3},
		{"religion_id": "eastern_christianity", "prestige": 480, "provinces": 2},
	]
	return o

func _instantiate() -> Control:
	var dialog: Control = GameOverDialogScene.instantiate()
	add_child_autofree(dialog)
	return dialog

func test_dialog_shows_winner_display_name_in_outcome_mode():
	var dialog := _instantiate()
	var outcome := _make_outcome("islam", "domination")
	dialog.show_outcome(outcome)
	# Powinien zawierać nazwę religii (display_name z fixture: "☪ Islam") gdzieś w tekście
	var title_text: String = dialog.get_title_text()
	assert_true(title_text.contains("Islam") or title_text.contains("☪"),
		"Tytuł powinien zawierać nazwę zwycięzcy, miał: " + title_text)

func test_dialog_shows_reason_label_in_polish():
	var dialog := _instantiate()
	var outcome := _make_outcome("islam", "domination")
	dialog.show_outcome(outcome)
	assert_true(dialog.get_reason_text().contains("Dominacja"),
		"Powinno być polskie etykieta dla 'domination', miał: " + dialog.get_reason_text())

func test_dialog_maps_all_reasons_to_non_empty_polish_labels():
	var dialog := _instantiate()
	var reasons := ["domination", "prestige_hegemony", "holy_land",
		"manichaeism_illumination", "judaism_return", "zoroastrianism_renaissance",
		"east_christianity_pentarchy", "islam_caliphate", "germanic_ragnarok",
		"turn_limit", "elimination", "long_vassalage",
		# Plan 13:
		"total_schism", "western_reformation", "hindu_dharma", "buddhism_middle_way",
		# Plan 14:
		"coptic_citadel",
		# Plan 16:
		"arabian_submission",
		# Plan 17:
		"slavic_sacred_groves"]
	for r: String in reasons:
		var outcome := _make_outcome("islam", r)
		dialog.show_outcome(outcome)
		var text: String = dialog.get_reason_text()
		assert_ne(text, "", "Reason " + r + " powinien mieć etykietę")

func test_dialog_maps_plan13_reasons_to_polish_labels():
	# Plan 13: weryfikacja polskich etykiet dla 4 nowych reasonów
	var dialog := _instantiate()
	var expected_labels := {
		"total_schism": "Totalna Schizma",
		"western_reformation": "Reformacja Apostolska",
		"hindu_dharma": "Dharmiczna Trwałość",
		"buddhism_middle_way": "Środkowa Droga Globalna",
	}
	for reason: String in expected_labels:
		var outcome := _make_outcome("islam", reason)
		dialog.show_outcome(outcome)
		var text: String = dialog.get_reason_text()
		assert_true(text.contains(expected_labels[reason]),
			"Reason " + reason + " powinien zawierać '" + expected_labels[reason] + "', miał: " + text)

func test_dialog_shows_end_turn():
	var dialog := _instantiate()
	var outcome := _make_outcome()
	outcome.end_turn = 87
	dialog.show_outcome(outcome)
	assert_true(dialog.get_turn_text().contains("87"))

func test_dialog_shows_ranking_with_3_entries():
	var dialog := _instantiate()
	var outcome := _make_outcome()
	dialog.show_outcome(outcome)
	assert_eq(dialog.get_ranking_row_count(), 3)

func test_dialog_emits_new_game_pressed():
	var dialog := _instantiate()
	dialog.show_outcome(_make_outcome())
	watch_signals(dialog)
	dialog.press_new_game()  # helper do testowego pressed
	assert_signal_emitted(dialog, "new_game_pressed")

func test_dialog_emits_closed_when_close_pressed():
	var dialog := _instantiate()
	dialog.show_outcome(_make_outcome())
	watch_signals(dialog)
	dialog.press_close()
	assert_signal_emitted(dialog, "closed")

func test_dialog_player_defeat_mode_shows_defeat_message():
	var dialog := _instantiate()
	dialog.show_player_defeat("islam", "elimination")
	var text: String = dialog.get_title_text()
	assert_true(text.contains("Przegrałeś") or text.contains("Pokonany"))

func _assert_ranking_visible(dialog: Control, expected: bool, label: String) -> void:
	assert_eq(dialog.get_node("%RankingHeaderLabel").visible, expected, label + ": nagłówek")
	assert_eq(dialog.get_node("%RankingScroll").visible, expected, label + ": lista")

func test_ranking_is_hidden_on_player_defeat_and_visible_at_the_end_of_the_game():
	var dialog := _instantiate()
	for reason: String in ["domination", "turn_limit"]:
		dialog.show_outcome(_make_outcome("islam", reason))
		_assert_ranking_visible(dialog, true, reason)
	dialog.show_player_defeat("islam", "elimination")
	_assert_ranking_visible(dialog, false, "klęska gracza")
	dialog.show_outcome(_make_outcome())
	_assert_ranking_visible(dialog, true, "wynik po klęsce")

func test_dialog_player_defeat_mode_emits_close_signal():
	var dialog := _instantiate()
	dialog.show_player_defeat("islam", "elimination")
	watch_signals(dialog)
	dialog.press_close()
	assert_signal_emitted(dialog, "closed")

func test_coptic_citadel_label_contains_polish_religion_name() -> void:
	var label: String = GameOverDialog.REASON_LABELS.get("coptic_citadel", "")
	assert_ne(label, "", "coptic_citadel ma etykietę")
	assert_true(label.findn("koptyjski") != -1 or label.findn("coptic") != -1,
		"etykieta zawiera 'Koptyjski' lub 'Coptic'")

func test_arabian_submission_label_contains_polish_religion_name() -> void:
	var label: String = GameOverDialog.REASON_LABELS.get("arabian_submission", "")
	assert_ne(label, "", "arabian_submission ma etykietę")
	assert_true(label.findn("arabskie") != -1 or label.findn("arabian") != -1,
		"etykieta zawiera 'Arabskie' lub 'Arabian'")
	assert_true(label.findn("islam") != -1, "etykieta zawiera 'Islam' (Przyjęcie Islamu)")

func test_slavic_sacred_groves_label_contains_polish_religion_name() -> void:
	var label: String = GameOverDialog.REASON_LABELS.get("slavic_sacred_groves", "")
	assert_ne(label, "", "slavic_sacred_groves ma etykietę")
	assert_true(label.findn("słowiańskie") != -1 or label.findn("slavic") != -1,
		"etykieta zawiera 'Słowiańskie' lub 'Slavic'")
	assert_true(label.findn("gaj") != -1, "etykieta zawiera 'Gaj' (Ziemia Świętych Gajów)")

func test_the_frame_is_as_high_as_its_content() -> void:
	for outcome: bool in [false, true]:
		var dialog := _instantiate()
		if outcome:
			dialog.show_outcome(_make_outcome())
		else:
			dialog.show_player_defeat("islam", "elimination")
		await get_tree().process_frame
		await get_tree().process_frame
		var frame: Control = dialog.get_node("%PanelContainer")
		assert_almost_eq(frame.size.y, frame.get_combined_minimum_size().y, 1.0)
		assert_eq(frame.size.y < 320.0, not outcome, "wysoka tylko z rankingiem")
		assert_true(dialog.get_viewport_rect().encloses(frame.get_global_rect()))
