class_name DoctrineEffects
extends RefCounted

# Co daje i ile kosztuje kraniec każdej osi doktryny (spec 23, etap 9b). Skutki są lustrzane, środek jest neutralny.
# Reguły w innych managerach biorą stąd mnożniki, a UI opisy, więc liczby w tekstach zgadzają się z zasadami.
const HIGH := 65.0	# od tej wartości działa górny kraniec
const LOW := 35.0	# do tej wartości działa dolny

const PRESSURE := 0.25		# A: obca presja i siła własnych kaznodziejów
const DIPLOMACY_COST := 0.20	# B
const TENSION := 0.25		# B
const TRUST := 0.20			# C
const ARMY := 0.15			# C
const PRESTIGE := 2			# D: na turę
const WEARINESS := 0.25		# D

# 1 = górny kraniec, -1 = dolny, 0 = środek.
static func pole(value: float) -> int:
	return 1 if value >= HIGH else (-1 if value <= LOW else 0)

func incoming_pressure_factor(religion: Religion) -> float:
	return _factor(religion.get_axis("A"), -PRESSURE)

# Siła kaznodziejów, których wysyła ta religia.
func preacher_factor(religion: Religion) -> float:
	return _factor(religion.get_axis("A"), -PRESSURE)

func diplomacy_cost_factor(religion: Religion) -> float:
	return _factor(religion.get_axis("B"), -DIPLOMACY_COST)

# `axes` to osie do sprawdzenia zamiast obecnych (prognoza zmiany doktryny).
func tension_growth_factor(religion: Religion, axes: Dictionary = {}) -> float:
	return _factor(axes.get("B", religion.get_axis("B")), TENSION)

func trust_factor(religion: Religion) -> float:
	return _factor(religion.get_axis("C"), TRUST)

func army_factor(religion: Religion) -> float:
	return _factor(religion.get_axis("C"), -ARMY)

func weariness_factor(religion: Religion) -> float:
	return _factor(religion.get_axis("D"), WEARINESS)

func prestige_per_turn(religion: Religion) -> int:
	return PRESTIGE * pole(religion.get_axis("D"))

# `change` działa przy górnym krańcu, przy dolnym z przeciwnym znakiem.
func _factor(value: float, change: float) -> float:
	return 1.0 + change * pole(value)
