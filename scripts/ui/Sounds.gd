extends Node

# Efekty dźwiękowe (spec 23, etap 9c-2). Autoload „Sounds”, więc bez class_name: dźwięk trwa przez zmianę sceny.
# Z jednej klatki słychać jeden dźwięk: zwykłe kliknięcie ustępuje każdemu innemu, a z innych wygrywa ostatni.
# W testach i narzędziach nic nie gra, zostaje tylko last_played i play_count.

const DIR := "res://assets/audio/"
const CLICK := "click"
const SAMPLE := "turn_end"	# próbka po zmianie głośności
const NAMES: Array[String] = ["click", "turn_end", "war", "battle_won", "battle_lost", "conversion", "disaster",
	"victory", "defeat"]

var volume: int = UserSettings.DEFAULT_VOLUME
var muted: bool = false
var last_played: String = ""
var play_count: int = 0

var _silent: bool = false
var _queued: String = ""
# Osobne odtwarzacze, żeby następne kliknięcie nie urwało dźwięku zdarzenia.
var _click_player := AudioStreamPlayer.new()
var _effect_player := AudioStreamPlayer.new()

# Scena główna wchodzi do drzewa zaraz po autoloadach, jeszcze przed ich _ready: nasłuch musi ruszyć już tutaj,
# a przyciski, które są w drzewie wcześniej, trzeba przejść osobno.
func _enter_tree() -> void:
	get_tree().node_added.connect(_on_node_added)
	for node: Node in get_tree().root.find_children("*", "BaseButton", true, false):
		_on_node_added(node)

func _ready() -> void:
	_silent = UserSettings.tool_run()
	add_child(_click_player)
	add_child(_effect_player)
	reload()

func reload() -> void:
	var settings := UserSettings.load_settings()
	volume = settings.volume
	muted = settings.muted
	_apply()

func set_volume(value: int) -> void:
	volume = clampi(value, UserSettings.MIN_VOLUME, UserSettings.MAX_VOLUME)
	_apply()
	_store()

func set_muted(value: bool) -> void:
	muted = value
	_apply()
	_store()

func play(sound: String) -> void:
	if _queued == "":
		_flush.call_deferred()
	elif sound == CLICK:
		return
	_queued = sound

func channel(sound: String) -> AudioStreamPlayer:
	return _click_player if sound == CLICK else _effect_player

# Najważniejsze dla gracza zdarzenie tury; w ciszy zwykły koniec tury.
func turn_sound(events: Array, player_id: String) -> String:
	if events.any(func(e: Dictionary) -> bool: return e["kind"] == "war_declared" and e["to_id"] == player_id):
		return "war"
	if events.any(func(e: Dictionary) -> bool:
			return e["kind"] in ["disaster_started", "plague_spread"] and e["from_id"] == player_id):
		return "disaster"
	if events.any(func(e: Dictionary) -> bool:
			return e["kind"] == "converted" and player_id in [e["from_id"], e["to_id"]]):
		return "conversion"
	return "turn_end"

# "" dopóki gra trwa i religia gracza nie przegrała.
func end_sound(state: Node) -> String:
	if state.game_outcome != null:
		return "victory" if state.game_outcome.winner_id == state.player_religion_id else "defeat"
	var player: Religion = state.get_player_religion()
	return "defeat" if player != null and player.defeated_at_turn != -1 else ""

# Czy gracz sam wszedł do wojny: wypowiedział ją albo dołączył do cudzej.
func started_war(events: Array, player_id: String) -> bool:
	return events.any(func(e: Dictionary) -> bool:
		return e["kind"] in ["war_declared", "support_given"] and e["from_id"] == player_id)

func _silenced() -> bool:
	return muted or volume <= UserSettings.MIN_VOLUME

func _apply() -> void:
	for player: AudioStreamPlayer in [_click_player, _effect_player]:
		if _silenced():
			player.stop()
		else:
			player.volume_db = linear_to_db(float(volume) / UserSettings.MAX_VOLUME)

func _store() -> void:
	var settings := UserSettings.load_settings()
	settings.volume = volume
	settings.muted = muted
	settings.save()

func _flush() -> void:
	var sound := _queued
	_queued = ""
	if sound == "" or _silenced():
		return
	last_played = sound
	play_count += 1
	if _silent:
		return
	var player := channel(sound)
	player.stream = load(DIR + sound + ".wav")
	player.play()

# Każdy przycisk gry, także dodany później. Nieaktywny nie wysyła „pressed”, więc milczy.
func _on_node_added(node: Node) -> void:
	var button := node as BaseButton
	if button != null and not button.pressed.is_connected(_on_button_pressed):
		button.pressed.connect(_on_button_pressed)

func _on_button_pressed() -> void:
	play(CLICK)
