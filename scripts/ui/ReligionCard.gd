class_name ReligionCard
extends PanelContainer

# Karta religii na ekranie wyboru: czym się gra i jak ta religia wygrywa na swój sposób.

signal start_pressed

var religion_id: String = ""
var _guard_until_msec: int = 0

@onready var _start: Button = %StartButton

func _ready() -> void:
	_start.pressed.connect(_on_start_pressed)

func show_religion(religion: Religion, state: Node) -> void:
	religion_id = religion.id
	%IconLabel.text = religion.icon
	%IconLabel.add_theme_color_override("font_color", UIConstants.religion_accent_color(religion.id).lightened(0.25))
	%NameLabel.text = religion.display_name
	var names: Array[String] = []
	for province: Province in state.province_graph.provinces_with_owner(religion.id):
		names.append(province.display_name)
	%ProvincesLabel.text = "Prowincje: %d" % names.size()
	%ProvinceNamesLabel.text = ", ".join(names)
	%TraitLabel.text = TraitTexts.line(religion)
	%ActionLabel.text = OwnActionTexts.line(religion)
	var reason: String = VictoryManager.UNIQUE_VICTORIES[religion.id]
	%VictoryNameLabel.text = GameOverDialog.reason_name(reason)
	%VictoryRuleLabel.text = _rule_text(religion, reason, state)
	if not visible:	# drugie z szybkich kliknięć w mapę nie może rozpocząć gry
		_guard_start()
	visible = true

func clear() -> void:
	religion_id = ""
	visible = false

func focus_start() -> void:
	_guard_start()	# to samo z drugim z szybkich naciśnięć Enter
	_start.grab_focus()

func _guard_start() -> void:
	_guard_until_msec = Time.get_ticks_msec() + ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC

func _rule_text(religion: Religion, reason: String, state: Node) -> String:
	var vm := VictoryManager.new()
	var rule := vm.victory_rule(reason, state)
	var lines: Array[String] = [rule.left(1).to_upper() + rule.substr(1) + "."]
	var turns := vm.victory_turns_required(reason)
	if turns > 0:
		lines.append("Utrzymaj to przez %d kolejnych tur." % turns)
	if vm.needs_homeland_secured(religion):
		lines.append("Tury liczą się dopiero po wygranej wojnie albo zdobyciu prowincji.")
	return "\n".join(lines)

func _on_start_pressed() -> void:
	if Time.get_ticks_msec() >= _guard_until_msec:
		emit_signal("start_pressed")
