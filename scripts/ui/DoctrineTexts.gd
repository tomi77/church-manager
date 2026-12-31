class_name DoctrineTexts
extends RefCounted

# Teksty o krańcach doktryny (spec 23, etap 9b). Liczby i progi są w DoctrineEffects.
# culture: religia pogańska, więc oś A mówi o jej kulturze, a nie o kaznodziejach.
# religion_id: czyja doktryna, bo od niej zależą nazwy czynności (ActionNames).
# Linia pod osią musi mieścić się w jednym wierszu okna „Wiara” przy 1280x720 (⚑ = koszt w prestiżu).

static func line(axis: String, value: float, culture: bool = false, religion_id: String = "") -> String:
	var pole := DoctrineEffects.pole(value)
	if pole == 0:
		return "Bez skutków. Działają od %d i do %d." % [DoctrineEffects.HIGH, DoctrineEffects.LOW]
	return _effects(axis, pole, culture, religion_id)

# after_edict i after_council: położenie osi po każdej z akcji. Sobór przesuwa dalej niż edykt,
# więc próg przekraczany edyktem przekracza też sobór.
static func change_line(axis: String, value: float, after_edict: float, after_council: float,
		culture: bool = false, religion_id: String = "") -> String:
	var now := DoctrineEffects.pole(value)
	var council := DoctrineEffects.pole(after_council)
	var name := ActionNames.word(religion_id, "council")
	var pair := "%s i %s" % [ActionNames.word(religion_id, "edict"), name.to_lower()]
	if council == now:
		return pair + " nie przekroczą progu."
	var both := DoctrineEffects.pole(after_edict) != now
	if council == 0:
		return "%s kraniec:\n✓ Znika: %s. ✗ Przepada: %s." % [
			pair + " opuszczą" if both else "Tylko %s opuści" % name.to_lower(),
			cost(axis, now, culture, religion_id), gain(axis, now, culture, religion_id)]
	return "%s próg %d:\n%s" % [pair + " przekroczą" if both else "Tylko %s przekroczy" % name.to_lower(),
		DoctrineEffects.HIGH if council == 1 else DoctrineEffects.LOW, _effects(axis, council, culture, religion_id)]

# Położenie osi z dokładnością do 0,1, zaokrąglone w stronę środka: „65” i „35” widać dopiero, gdy kraniec działa.
static func axis_value(value: float) -> String:
	return UIConstants.format_number(value if value >= 50.0 else ceilf(value * 10.0 - 1e-6) / 10.0)

# Oba krańce osi, do podpowiedzi paska.
static func limits(axis: String, culture: bool = false, religion_id: String = "") -> String:
	var lines: Array[String] = []
	for row: Array in [["Od", DoctrineEffects.HIGH, 1], ["Do", DoctrineEffects.LOW, -1]]:
		lines.append("%s %d (%s):\n  ✓ Zysk: %s.\n  ✗ Koszt: %s." % [row[0], row[1],
			UIConstants.AXIS_POLE_NAMES[axis][row[2]], gain(axis, row[2], culture, religion_id),
			cost(axis, row[2], culture, religion_id)])
	return "\n".join(lines)

static func _effects(axis: String, pole: int, culture: bool, religion_id: String) -> String:
	return "✓ Zysk: %s. ✗ Koszt: %s." % [gain(axis, pole, culture, religion_id), cost(axis, pole, culture, religion_id)]

static func gain(axis: String, pole: int, culture: bool = false, religion_id: String = "") -> String:
	var high := pole == 1
	match axis:
		"A":
			return "obca presja −%s" % _percent(DoctrineEffects.PRESSURE) if high \
					else ("Twoja kultura silniejsza o %s" if culture else "Twoi kaznodzieje silniejsi o %s") % _percent(DoctrineEffects.PRESSURE)
		"B":
			return "%s −%s⚑" % [_diplomacy(religion_id), _percent(DoctrineEffects.DIPLOMACY_COST)] if high \
					else "wzrost napięcia −%s" % _percent(DoctrineEffects.TENSION)
		"C":
			return "%s +%s" % [_trust(religion_id), _percent(DoctrineEffects.TRUST)] if high \
					else "siła armii +%s" % _percent(DoctrineEffects.ARMY)
		"D":
			return "+%d prestiżu na turę" % DoctrineEffects.PRESTIGE if high \
					else "zmęczenie w Twoich wojnach −%s" % _percent(DoctrineEffects.WEARINESS)
	return ""

static func cost(axis: String, pole: int, culture: bool = false, religion_id: String = "") -> String:
	var high := pole == 1
	match axis:
		"A":
			return ("Twoja kultura słabsza o %s" if culture else "Twoi kaznodzieje słabsi o %s") % _percent(DoctrineEffects.PRESSURE) if high \
					else "obca presja +%s" % _percent(DoctrineEffects.PRESSURE)
		"B":
			return "wzrost napięcia +%s" % _percent(DoctrineEffects.TENSION) if high \
					else "%s +%s⚑" % [_diplomacy(religion_id), _percent(DoctrineEffects.DIPLOMACY_COST)]
		"C":
			return "siła armii −%s" % _percent(DoctrineEffects.ARMY) if high \
					else "%s −%s" % [_trust(religion_id), _percent(DoctrineEffects.TRUST)]
		"D":
			return "zmęczenie w Twoich wojnach +%s" % _percent(DoctrineEffects.WEARINESS) if high \
					else "−%d prestiżu na turę" % DoctrineEffects.PRESTIGE
	return ""

static func _diplomacy(religion_id: String) -> String:
	return "sojusz, %s, %s" % [ActionNames.lower(religion_id, "exchange"), ActionNames.lower(religion_id, "joint")]

static func _trust(religion_id: String) -> String:
	return "zaufanie z %s i %s" % [
		ActionNames.word(religion_id, "exchange_trust"), ActionNames.word(religion_id, "joint_gen")]

static func _percent(share: float) -> String:
	return "%d%%" % roundi(share * 100.0)
