class_name RelationListItem
extends Button

signal chosen(religion_id: String)

const MARKER_TEXTS: Dictionary = {
	"⚔": "wojna z Tobą",
	"●": "w koalicji przeciw Tobie",
	"🔗": "sojusz",
	"↑👑": "Twój wasal",
	"⛰": "Twój patron",
	"⚠": "%s przeciw Tobie",	# nazwa interdyktu tej religii
}

var religion: Religion = null
var marker: String = ""
var is_selected: bool = false

func _ready() -> void:
	pressed.connect(_on_pressed)

# Podpowiedź ma też miary relacji, żeby porównać religie bez otwierania każdej.
func set_data(r: Religion, marker_text: String, rel: RelationState = null) -> void:
	religion = r
	marker = marker_text
	text = "%s %s %s" % [r.icon, UIConstants.short_name(r), marker]
	text = text.strip_edges()
	tooltip_text = r.display_name
	if marker != "":
		var described: String = MARKER_TEXTS[marker]
		if marker == "⚠":
			described = described % ActionNames.lower(r.id, "interdict")
		tooltip_text += ": " + described
	if rel != null:
		tooltip_text += "\nZaufanie %s, gospodarka %s, napięcie %s" % [rel.theological_trust, rel.economic_cooperation, rel.military_tension].map(UIConstants.format_number)

func set_selected(sel: bool) -> void:
	is_selected = sel
	set_pressed_no_signal(sel)

func _on_pressed() -> void:
	set_pressed_no_signal(is_selected)	# ponowne kliknięcie nie odznacza wybranej religii
	emit_signal("chosen", religion.id if religion != null else "")
