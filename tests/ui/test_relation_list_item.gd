extends GutTest

const ItemScene := preload("res://scenes/ui/world/RelationListItem.tscn")

func _religion(id: String, display_name: String, icon: String) -> Religion:
	var r := Religion.new()
	r.id = id
	r.display_name = display_name
	r.icon = icon
	return r

func _instance() -> RelationListItem:
	var item: RelationListItem = ItemScene.instantiate()
	add_child_autofree(item)
	return item

func test_shows_a_short_name_with_the_full_one_in_the_tooltip() -> void:
	var item := _instance()
	item.set_data(_religion("western_christianity", "Chrześcijaństwo Zachodnie", "✝"), "⚔")
	assert_eq(item.text, "✝ Zachód ⚔")
	assert_eq(item.tooltip_text, "Chrześcijaństwo Zachodnie: wojna z Tobą")
	item.set_data(_religion("schism_1", "Sufici (Schizma)", "☪"), "")
	assert_eq(item.text, "☪ Sufici (Schizma)")
	assert_eq(item.tooltip_text, "Sufici (Schizma)")
	var rel := RelationState.new()
	rel.theological_trust = 15.5
	rel.economic_cooperation = 20.0
	rel.military_tension = 85.0
	item.set_data(_religion("schism_1", "Sufici (Schizma)", "☪"), "", rel)
	assert_string_ends_with(item.tooltip_text, "\nZaufanie 15.5, gospodarka 20, napięcie 85")

func test_click_reports_the_religion_and_never_unselects() -> void:
	var item := _instance()
	item.set_data(_religion("zoro", "Zoroastryzm", "🔥"), "")
	watch_signals(item)
	for selected: bool in [false, true]:
		item.set_selected(selected)
		item.button_pressed = not selected	# tak zmienia go kliknięcie
		item.pressed.emit()
		assert_eq(item.button_pressed, selected)
	assert_signal_emit_count(item, "chosen", 2)
	assert_signal_emitted_with_parameters(item, "chosen", ["zoro"])
