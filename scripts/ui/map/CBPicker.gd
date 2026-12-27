class_name CBPicker
extends PanelContainer

signal cb_chosen(cb: String, defender_id: String)
signal cancelled

var _defender_id: String = ""

@onready var _list: VBoxContainer = %CBList
@onready var _forecast: Label = %ForecastLabel
@onready var _warning: Label = %WarningLabel
@onready var _cancel: Button = %CancelButton

func _ready() -> void:
	visible = false
	_cancel.pressed.connect(_on_cancel)

func open(cbs: Array[String], defender_id: String, prestige: int, forecast: String, warning: String = "") -> void:
	_defender_id = defender_id
	_forecast.text = forecast
	_warning.text = warning
	_warning.visible = warning != ""
	for c in _list.get_children():
		c.queue_free()
	for cb: String in cbs:
		var btn := Button.new()
		var cost := WarManager.new().declare_cost(cb)
		btn.text = "⚔ %s (%d⚑)" % [UIConstants.casus_belli_label(cb), cost]
		btn.disabled = cost > prestige
		if btn.disabled:
			btn.text += " — za mało prestiżu"
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART	# długa odmowa nie poszerza panelu
		btn.pressed.connect(_on_cb_pressed.bind(cb))
		_list.add_child(btn)
	visible = true

func close() -> void:
	visible = false

func _on_cb_pressed(cb: String) -> void:
	close()
	emit_signal("cb_chosen", cb, _defender_id)

func _on_cancel() -> void:
	close()
	emit_signal("cancelled")
