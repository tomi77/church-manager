class_name TurnBanner
extends PanelContainer

# Krótki napis na mapie po turze, po której nie otwiera się żadne okienko. Nie zatrzymuje myszy ani klawiatury.

const SHOW_SECONDS := 2.2
const FADE_SECONDS := 0.6
const HEIGHT_PART := 0.4	# środek napisu na tej części wysokości ekranu

@onready var _title: Label = %BannerTitle
@onready var _text: Label = %BannerText

var _tween: Tween = null

# room: szerokość odsłoniętej mapy od lewej krawędzi.
func show_turn(turn: int, prestige: int, faithful: int, room: float) -> void:
	show_text("Tura %d" % turn, "Spokojna tura. Prestiż %+d, wierni %+d." % [prestige, faithful], room)

func show_text(title: String, text: String, room: float) -> void:
	_title.text = title
	_text.text = text
	modulate.a = 1.0
	show()
	reset_size()
	position = Vector2((room - size.x) * 0.5, get_parent_control().size.y * HEIGHT_PART - size.y * 0.5).max(Vector2.ZERO)
	_stop()
	_tween = create_tween()
	_tween.tween_interval(SHOW_SECONDS)
	_tween.tween_property(self, "modulate:a", 0.0, FADE_SECONDS)
	_tween.tween_callback(hide)

func dismiss() -> void:
	_stop()
	hide()

func _stop() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
