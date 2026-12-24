class_name FactionsTab
extends Control

signal state_changed

const FactionCardScene := preload("res://scenes/ui/factions/FactionCard.tscn")

@onready var _cards_container: HBoxContainer = %CardsContainer

var state: Node = null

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
	# Niszczymy stare karty i odbudowujemy. Wzorzec analogiczny do DoctrineList
	# (Plan 10) — obsluguje 0/1/2/3/4+ frakcji bez zalozen, schizmy usuwajace
	# frakcje, oraz przyszle trait'y mogace tworzyc nowe frakcje (tribal_pluralism).
	for child in _cards_container.get_children():
		child.queue_free()
	if state == null:
		return
	var religion: Religion = state.get_player_religion()
	if religion == null:
		return
	var dominant: Faction = religion.dominant_faction()
	var sorted_factions: Array = _sort_factions_stable(religion.factions)
	for f: Faction in sorted_factions:
		var card: FactionCard = FactionCardScene.instantiate()
		_cards_container.add_child(card)
		card.bind_faction(f, f == dominant)
		card.set_response_state(_can_player_respond(religion, f), religion.prestige)
		card.set_schism_warning(not state.is_game_over() \
				and SchismManager.new().is_schism_imminent(state, religion, f))
		card.response_chosen.connect(_on_response_chosen)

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
