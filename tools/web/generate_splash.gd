extends SceneTree

# Obraz startowy gry: przyciemniona mapa wyboru religii i tytuł.
# godot --path . -s res://tools/web/generate_splash.gd (w oknie, bez --headless)
const SIZE := Vector2i(1280, 720)
const PATH := "res://assets/ui/splash.png"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var viewport := SubViewport.new()
	viewport.size = SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var start: Control = load("res://scenes/ui/StartMenu.tscn").instantiate()
	viewport.add_child(start)
	start.get_node("%VersionLabel").hide()
	for button: Node in start.find_children("*", "Button", true, false):
		button.hide()
	var box: Control = start.get_node("VBox")
	for node: Node in box.get_children():
		if node is Label:
			node.hide()
	box.set_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(UIConstants.COLOR_INK, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	viewport.add_child(dim)
	_label(viewport, "Religion Manager", &"Title", 92, 230.0)
	_label(viewport, "Poprowadź swoją religię przez VII wiek", &"", 26, 360.0)
	for i in 30:
		await process_frame
	viewport.get_texture().get_image().save_png(ProjectSettings.globalize_path(PATH))
	quit()

func _label(parent: Node, text: String, variation: StringName, font_size: int, top: float) -> void:
	var label := Label.new()
	label.theme = load("res://assets/ui/leather_theme.tres")
	label.theme_type_variation = variation
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.position = Vector2(0, top)
	label.size = Vector2(SIZE.x, 0)
	parent.add_child(label)
