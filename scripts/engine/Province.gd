class_name Province
extends Resource

const PASSIVE_PRESSURE_CAP := 50.0	# wyżej podnoszą presję tylko kaznodzieje i kultura pogan (spec 23)

@export var id: String = ""
@export var display_name: String = ""
@export var owner: String = ""
@export var pressure: Dictionary = {}
@export var population: int = 0
@export var base_population: int = 0	# wierni ze startu gry; 0 = prowincja nie rośnie (spec 23, etap 9d-1)
@export var resources: Dictionary = {"food": 0, "gold": 0}
@export var terrain: String = "plains"
@export var neighbors: Array[String] = []
@export var is_holy_site: bool = false
@export var temple: bool = false			# stojąca świątynia (spec 23, etap 9d-1)
@export var temple_done_turn: int = 0	# trwająca budowa: od tej tury świątynia stoi; 0 = nic się nie buduje
@export var temple_cost: int = 0		# zapłacony prestiż, liczony do hegemonii
@export var disaster: String = ""		# trwający kataklizm (DisasterManager.KINDS); "" = brak (spec 23, etap 9d-2)
@export var disaster_end_turn: int = 0	# rozliczenie, w którym się kończy
@export var disaster_losses: int = 0	# zabici przez trwający kataklizm; część wraca po modlitwie
@export var aided_by: Dictionary = {}	# trwający kataklizm: religia, która pomogła → skąd przyszli jej ludzie (etap 9f)
@export var growth_blocked_turn: int = 0	# tura z ubytkiem od głodu albo zarazy: wtedy bez wzrostu
@export var plague_immune_until: int = 0	# tura, do której (wyłącznie) zaraza tu nie wybuchnie
@export var position: Vector2 = Vector2.ZERO
@export var conversion_turns: Dictionary = {}	# religia → kolejne tury z presją powyżej progu nawrócenia
@export var ignored_threats: Dictionary = {}	# religia → true: gracz zamknął ostrzeżenie
@export var last_reaction_turn: int = 0		# jedna reakcja obronna na turę
@export var last_reaction: String = ""		# "suppress" | "dialog"
@export var last_reaction_target: String = ""	# czyją presję obniżyła
@export var protected_until: int = 0	# tura, do której (wyłącznie) Święty Ogień nie dopuszcza obcej presji
@export var festival_until: int = 0	# tura, do której (wyłącznie) trwa święto (spec 23, etap 9e)

func get_pressure(religion_id: String) -> float:
	return pressure.get(religion_id, 0.0)

func is_protected(turn: int) -> bool:
	return turn < protected_until

func add_pressure(religion_id: String, delta: float) -> void:
	var current := get_pressure(religion_id)
	pressure[religion_id] = clampf(current + delta, 0.0, 100.0)
	if pressure[religion_id] <= PASSIVE_PRESSURE_CAP:
		ignored_threats.erase(religion_id)	# następne przekroczenie 50 ostrzega od nowa

func dominant_pressure_religion() -> String:
	var best_id := owner
	var best_val := get_pressure(owner)
	for rid: String in pressure:
		if pressure[rid] > best_val:
			best_val = pressure[rid]
			best_id = rid
	return best_id

# Jedyna droga zmiany właściciela w trakcie gry. Presja byłego właściciela spada do limitu biernej,
# żeby prowincja nie wróciła do niego sama. Świątynia i budowa przepadają bez zwrotu; true = było co stracić,
# a wołający zapisuje to przez LandManager.record_temple_lost.
func change_owner(new_owner: String) -> bool:
	var lost_temple := temple or temple_done_turn > 0
	temple = false
	temple_done_turn = 0
	temple_cost = 0
	pressure[owner] = minf(get_pressure(owner), PASSIVE_PRESSURE_CAP)
	owner = new_owner
	conversion_turns.clear()
	ignored_threats.clear()
	last_reaction_turn = 0
	last_reaction = ""
	last_reaction_target = ""
	protected_until = 0
	festival_until = 0
	return lost_temple
