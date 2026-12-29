class_name RelationListItem
extends Button

signal chosen(religion_id: String)

const MARKER_TEXTS: Dictionary = {
	"⚔": "wojna z Tobą",
	"●": "w koalicji przeciw Tobie",
	"🔗": "sojusz",
	"↑👑": "Twój wasal",
	"⛰": "Twój patron",
	"⚠": "potępiła Cię interdyktem",
}

var religion: Religion = null
var marker: String = ""
var is_selected: bool = false

func _ready() -> void:
	pressed.connect(_on_pressed)

func set_data(r: Religion, marker_text: String) -> void:
	religion = r
	marker = marker_text
	text = "%s %s %s" % [r.icon, UIConstants.short_name(r), marker]
	text = text.strip_edges()
	tooltip_text = r.display_name
	if marker != "":
		tooltip_text += ": " + MARKER_TEXTS[marker]

func set_selected(sel: bool) -> void:
	is_selected = sel
	set_pressed_no_signal(sel)

func _on_pressed() -> void:
	set_pressed_no_signal(is_selected)	# ponowne kliknięcie nie odznacza wybranej religii
	emit_signal("chosen", religion.id if religion != null else "")
