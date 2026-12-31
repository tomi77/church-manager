class_name FactionsTab
extends Control

signal state_changed

const FactionCardScene := preload("res://scenes/ui/factions/FactionCard.tscn")

@onready var _cards_container: VBoxContainer = %CardsContainer
@onready var _info: Label = %InfoLabel

var state: Node = null
var _cards: Dictionary = {}	# id frakcji → FactionCard

func bind_state(s: Node) -> void:
	state = s
	if is_inside_tree():
		refresh()

func _ready() -> void:
	if state != null:
		refresh()

func refresh() -> void:
	if not is_inside_tree():
		return
	var religion: Religion = null if state == null else state.get_player_religion()
	var factions: Array = [] if religion == null else _sort_factions_stable(religion.factions)
	_sync_cards(factions)
	_refresh_info(religion)
	for i in factions.size():
		var faction: Faction = factions[i]
		var card: FactionCard = _cards[faction.id]
		card.set_religion(religion.id)
		card.bind_faction(faction, faction == religion.dominant_faction())
		card.set_response_state(_can_player_respond(religion, faction), religion.prestige)
		card.set_provoked(TurnManager.raises_tension(religion.opposed_shift(faction)))
		card.set_schism_warning(SchismManager.new().will_split_next_turn(state, religion, faction))

# Karta należy do frakcji, a nie do miejsca: po odpowiedzi kolejność się zmienia, a fokus zostaje na tej samej frakcji.
func _sync_cards(factions: Array) -> void:
	var ids := factions.map(func(faction: Faction) -> String: return faction.id)
	for id: String in _cards.keys():
		if id not in ids:
			_cards_container.remove_child(_cards[id])
			_cards[id].queue_free()
			_cards.erase(id)
	for i in ids.size():
		if not _cards.has(ids[i]):
			var card: FactionCard = FactionCardScene.instantiate()
			_cards_container.add_child(card)
			card.response_chosen.connect(_on_response_chosen)
			_cards[ids[i]] = card
		_cards_container.move_child(_cards[ids[i]], i)

# Skutki odpowiedzi stoją raz nad kartami, bo podpowiedzi przycisków nie widać z klawiatury.
func _refresh_info(religion: Religion) -> void:
	var tense: Array = [] if religion == null else religion.factions.filter(
		func(faction: Faction) -> bool: return SchismManager.new().get_phase(faction) >= 1)
	_info.visible = religion != null
	if religion == null:
		return
	if state.is_game_over() or religion.defeated_at_turn != -1:
		_info.text = "Twoja rozgrywka jest już zakończona."
	elif tense.is_empty():
		_info.text = "Odpowiedzieć możesz frakcji o napięciu od %d. Teraz panuje spokój." % int(SchismManager.PHASE1_THRESHOLD)
	elif not _can_player_respond(religion, tense[0]):
		_info.text = "W tej turze była już odpowiedź na żądania frakcji."
	else:
		_info.text = "Raz na turę, frakcji o napięciu od %d: Stłum (napięcie −%d, wpływ −%d%%), Dialoguj (napięcie −%d, doktryna o %d ku frakcji) albo Koncesja (napięcie −%d)." % [
			int(SchismManager.PHASE1_THRESHOLD),
			int(SchismManager.TENSION_REDUCE_STLUM), int(SchismManager.INFLUENCE_REDUCE_STLUM * 100.0),
			int(SchismManager.TENSION_REDUCE_DIALOGUJ), int(SchismManager.AXIS_CONCESSION_DIALOGUJ),
			int(SchismManager.TENSION_REDUCE_KONCESJA)]
		if religion.prestige < SchismManager.KONCESJA_PRESTIGE_COST:
			_info.text += " Na wyszarzone brakuje prestiżu."

# Po zakończeniu gry lub przegranej gracz nie reaguje już na frakcje.
func _can_player_respond(religion: Religion, faction: Faction) -> bool:
	if state.is_game_over() or religion.defeated_at_turn != -1:
		return false
	return SchismManager.new().can_respond(state, religion, faction)

func _on_response_chosen(faction_id: String, action: String) -> void:
	var religion: Religion = state.get_player_religion()
	var faction: Faction = religion.get_faction(faction_id)
	if faction == null or not _can_player_respond(religion, faction):
		return
	if SchismManager.new().respond(state, religion, faction, action):
		refresh()
		emit_signal("state_changed")

func _sort_factions_stable(factions: Array) -> Array:
	# Stable sort: influence DESC, tie-break = original index ASC (zachowuje JSON order).
	# Godot Array.sort_custom nie gwarantuje stabilnosci, wiec sortujemy po tuple.
	var indexed: Array = []
	for i in range(factions.size()):
		indexed.append({"faction": factions[i], "original_index": i})
	indexed.sort_custom(func(a, b):
		if a.faction.influence != b.faction.influence:
			return a.faction.influence > b.faction.influence
		return a.original_index < b.original_index
	)
	var result: Array = []
	for entry: Dictionary in indexed:
		result.append(entry.faction)
	return result
