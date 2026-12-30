class_name Religion
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export var icon: String = ""
@export var axes: Dictionary = {"A": 50.0, "B": 50.0, "C": 50.0, "D": 50.0}
@export var prestige: int = 0
@export var holy_sites: Array[String] = []
@export var factions: Array[Faction] = []
@export var trait_id: String = ""
@export var action_id: String = ""	# własna akcja; stałe w OwnActionManager
@export var action_ready_turn: int = 0	# od tej tury własna akcja jest znowu dostępna
@export var army_bonus_until: int = 0	# tura, do której (wyłącznie) działa Wezwanie Ummy
@export var last_prayer_turn: int = 0		# jedna modlitwa na turę (spec 23, etap 9d-2)
@export var unheard_prayers: int = 0		# niewysłuchane od ostatniego cudu
@export var strength_grace_until: int = 0	# tura, do której (wyłącznie) działa łaska siły
@export var harvest_grace_until: int = 0	# i łaska urodzaju
@export var religious_family: String = ""
@export var color: String = "#ffffff"
@export var accent_color: String = "#ffffff"
@export var war_weariness: float = 0.0
@export var parent_religion_id: String = ""
@export var resources: int = 0					 # waluta trybutu i soborów
@export var suzerain_id: String = ""			 # "" = wolna; nie-"" = id patrona
@export var interdict_immunity_until: int = 0	 # turn numer do którego Interdykt jest blokowany
@export var interdict_grievance_from_id: String = ""	# ostatnia religia która rzuciła na nas Interdykt (Plan 07)
@export var interdict_grievance_until: int = 0			# tura do której (wyłącznie) CB Rewanż jest dostępny
@export var condemned_until: int = 0		# tura, do której (wyłącznie) religia jest potępiona interdyktem
@export var last_interdicts: Dictionary = {}	# potępiona religia → tura naszego ostatniego interdyktu
@export var offensive_annexation_turn: int = -1	# ostatnia aneksja w wojnie, którą sama wypowiedziała; -1 = nigdy (spec 23)
@export var defeated_at_turn: int = -1					 # -1 = w grze, inaczej numer tury przegranej
@export var defeated_reason: String = ""				 # spec 12 §5: zapisany reason gdy defeated_at_turn ustawiony (elimination/long_vassalage)
@export var birth_turn: int = 0							 # 0 = od startu gry, inaczej numer tury narodzin ze schizmy
@export var starting_provinces_snapshot: Array[String] = []	 # snapshot owner-prowincji w turze init
@export var ever_owned_province: bool = false			 # trwała flaga: religia kontrolowała ≥1 prowincję w jakimś momencie
@export var ragnarok_triggered: bool = false			 # trwała flaga: religia utraciła >50% snapshot (germanic_paganism)
@export var absorbed_idea_sources: Array[String] = []	 # unikalna lista from_religion_id zaabsorbowanych idei
@export var baseline_axes: Dictionary = {}			 # osie z chwili narodzin; {} = brak przesunięcia
@export var last_faction_response_turn: int = 0		 # religia: max jedna reakcja na frakcje w turze
@export var last_doctrine_action_turn: int = 0		 # max jeden edykt albo sobór w turze

func get_axis(axis: String) -> float:
	return axes.get(axis, 50.0)

func shift_axis(axis: String, delta: float) -> void:
	if not axes.has(axis):
		return
	axes[axis] = clampf(get_axis(axis) + delta, 0.0, 100.0)

func get_faction(faction_id: String) -> Faction:
	for f: Faction in factions:
		if f.id == faction_id:
			return f
	return null

func dominant_faction() -> Faction:
	var best: Faction = null
	for f: Faction in factions:
		if best == null or f.influence > best.influence:
			best = f
	return best

func most_tense_faction() -> Faction:
	var worst: Faction = null
	for f: Faction in factions:
		if worst == null or f.tension > worst.tension:
			worst = f
	return worst

# at_axes pozwala policzyć przesunięcie dla hipotetycznych osi (prognoza w UI).
func opposed_shift(faction: Faction, at_axes: Dictionary = {}) -> float:
	var current: Dictionary = axes if at_axes.is_empty() else at_axes
	var total := 0.0
	for pref: Dictionary in faction.axis_preferences:
		var axis: String = pref.get("axis", "")
		if not baseline_axes.has(axis):
			continue
		var direction: int = pref.get("direction", 0)
		total += maxf(0.0, (float(baseline_axes[axis]) - float(current.get(axis, 50.0))) * direction)
	return total

func add_prestige(delta: int) -> void:
	prestige = maxi(0, prestige + delta)
