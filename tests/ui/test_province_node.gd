extends GutTest

const ProvinceNodeScene := preload("res://scenes/ui/map/ProvinceNode.tscn")

func _instance_node(owner: String = "islam") -> ProvinceNode:
	var p := Province.new()
	p.id = "mekka"
	p.owner = owner
	p.display_name = "Mekka"
	var pn: ProvinceNode = ProvinceNodeScene.instantiate()
	add_child_autofree(pn)
	pn.set_province(p)
	await get_tree().process_frame
	return pn

func test_node_renders_display_name() -> void:
	assert_eq((await _instance_node()).get_node("%NameLabel").text, "Mekka")

func test_the_button_emits_pressed() -> void:
	var pn := await _instance_node()
	watch_signals(pn)
	pn.get_node("%ClickArea").emit_signal("pressed")
	assert_signal_emitted_with_parameters(pn, "pressed", ["mekka"])

func test_place_keeps_the_town_in_place_and_its_size_on_screen() -> void:
	var pn := await _instance_node()
	for zoom: float in [0.5, 1.0, 3.0]:
		pn.place(Vector2(700, 300), zoom)
		assert_almost_eq(pn.position + ProvinceNode.ICON_CENTER * pn.scale, Vector2(700, 300), Vector2.ONE * 0.01)
		assert_almost_eq(pn.scale.x * zoom, 1.0, 0.001)

func test_every_religion_and_a_schism_can_be_drawn() -> void:
	for religion: String in UIConstants.MAP_COLORS.keys() + ["islam_sunni_schizma", "unknown"]:
		var pn := await _instance_node(religion)
		assert_true(pn.is_inside_tree(), religion)

func test_a_schism_differs_from_its_parent_on_the_map() -> void:
	assert_eq(UIConstants.map_color("islam"), UIConstants.MAP_COLORS["islam"])
	assert_ne(UIConstants.map_color("islam_sunni_schizma"), UIConstants.map_color("islam"))
	assert_eq(UIConstants.base_religion("islam_sunni_schizma"), "islam")
