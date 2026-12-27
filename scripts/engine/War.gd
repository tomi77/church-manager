class_name War
extends Resource

@export var attacker_id: String = ""
@export var defender_id: String = ""
@export var casus_belli: String = ""		# krucjata | dzihad | wojna_sprawiedliwa | nawrocenie_mieczem | stlumienie_herezji | rewanz | border_dispute
@export var state: String = "MOBILIZING"	# MOBILIZING | BATTLING | ENDED
@export var turns_in_state: int = 0
@export var contested_provinces: Array[String] = []	# zajęte przez napastnika
@export var counter_provinces: Array[String] = []	# zajęte przez obrońcę
@export var battles_won: int = 0			# wygrane przez napastnika, także gdy odparł uderzenie
@export var battles_lost: int = 0			# wygrane przez obrońcę, także gdy odparł uderzenie
@export var last_strike_turn: Dictionary = {}	# strona → tura ostatniego uderzenia; najwyżej jedno na turę (spec 23)
@export var resting_until: Dictionary = {}	# strona → tura, od której znowu może uderzyć po wygranej
@export var next_peace_offer_turn: int = 0	# NPC nie ponawia propozycji graczowi wcześniej
@export var ally_supporters: Array[String] = []	# sojusznicy, którzy pomagają obrońcy (spec 23, etap 7b)
@export var coalition_supporters: Dictionary = {}	# członek koalicji → wspierana strona wojny
@export var withdrawn: Array[String] = []	# wspierali, ale wyczerpali się; w tej wojnie już nie wracają
@export var tension_raised: Array[String] = []	# "wspierający>przeciwnik": pomoc podnosi napięcie raz na wojnę
@export var unpaid_prestige: int = 0		# tylko w prognozie: koszt wypowiedzenia, którego napastnik jeszcze nie zapłacił
@export var outcome: String = ""			# "" | WIN | LOSS | DRAW (po ENDED)

func has_side(religion_id: String) -> bool:
	return religion_id in [attacker_id, defender_id]

# Tylko dla strony wojny (has_side).
func other_side(religion_id: String) -> String:
	return defender_id if religion_id == attacker_id else attacker_id

func is_supported_by(religion_id: String) -> bool:
	return ally_supporters.has(religion_id) or coalition_supporters.has(religion_id)

func drop_supporter(religion_id: String) -> void:
	ally_supporters.erase(religion_id)
	coalition_supporters.erase(religion_id)

# Lista prowincji zajętych przez tę stronę, do odczytu i zmiany. Może zawierać już nieaktualne;
# okupację sprawdza WarManager.provinces_occupied_by. Tylko dla strony wojny (has_side).
func taken_by(religion_id: String) -> Array[String]:
	return contested_provinces if religion_id == attacker_id else counter_provinces
