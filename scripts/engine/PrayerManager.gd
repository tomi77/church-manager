class_name PrayerManager
extends RefCounted

# Modlitwa (spec 23, etap 9d-2): o ratunek w dotkniętej prowincji albo o łaskę dla całej religii.
# Te same reguły dla gracza i NPC. Jedna modlitwa na turę w religii, wynik od razu.
# Łaska wyproszona w turze P trwa do tury P + czas (wyłącznie), więc działa w dokładnie tylu turach gracza
# i rozliczeniach, licząc bieżące.
const STRENGTH := "strength"
const HARVEST := "harvest"
const GRACES: Array[String] = [STRENGTH, HARVEST]

const COST := 15
const CHANCE_POLYTHEIST := 0.50
const CHANCE_MONOTHEIST := 0.25
const UNHEARD_BONUS := 0.15				# za każdą niewysłuchaną modlitwę, aż do wysłuchanej
const RESCUE_TEMPLE_BONUS := 0.20		# świątynia w dotkniętej prowincji
const GRACE_TEMPLE_BONUS := 0.05		# za każdą stojącą świątynię…
const GRACE_TEMPLE_BONUS_MAX := 0.20	# …najwyżej tyle
const GLORY_POLYTHEIST := 20			# prestiż za cud
const GLORY_MONOTHEIST := 35

const RESTORE_LASTING_POLYTHEIST := 0.0		# część strat przywracana po głodzie i zarazie
const RESTORE_LASTING_MONOTHEIST := 0.5
const RESTORE_QUAKE_POLYTHEIST := 0.25		# i po trzęsieniu ziemi
const RESTORE_QUAKE_MONOTHEIST := 0.5

const STRENGTH_BONUS_POLYTHEIST := 0.10
const STRENGTH_BONUS_MONOTHEIST := 0.20
const STRENGTH_TURNS := 5
const HARVEST_GROWTH_FACTOR := 2
const HARVEST_TURNS_POLYTHEIST := 5
const HARVEST_TURNS_MONOTHEIST := 10

const NPC_RESCUE_RESERVE := 20		# tyle prestiżu zostaje NPC po modlitwie o ratunek
const NPC_GRACE_CHANCE := 0.2		# na turę, gdy NPC może prosić o łaskę (zapas jak przy świątyniach)

# Kody powodów blokady; "prestige" i "grace" dostają liczbę w block_text.
const BLOCK_TEXTS: Dictionary = {
	"game_over": "Nie można się już modlić.",
	"invalid": "Niedostępne.",
	"not_owned": "To nie jest twoja prowincja.",
	"no_disaster": "Tu nie ma kataklizmu.",
	"prayed": "W tej turze już się modlono.",
	"prestige": "Za mało prestiżu (potrzeba %d).",
	"grace": "Poprzednia łaska jeszcze trwa (pozostałe tury: %d).",
}

# Zoroastryzm i każda inna rodzina poza pogańską liczy się jak monoteizm.
func is_monotheist(religion: Religion) -> bool:
	return religion.religious_family != "pagan"

# "" = można prosić; inaczej "game_over" | "invalid" | "not_owned" | "no_disaster" | "prayed" | "prestige".
func rescue_block_reason(state: Node, religion: Religion, province_id: String) -> String:
	var closed := _closed(state, religion)
	if closed != "":
		return closed
	var province: Province = state.province_graph.get_province(province_id)
	if province == null:
		return "invalid"
	if province.owner != religion.id:
		return "not_owned"
	if province.disaster == "":
		return "no_disaster"
	return _cannot_pray(state, religion)

# "" = można prosić; inaczej "game_over" | "invalid" | "prayed" | "prestige" | "grace" (poprzednia jeszcze trwa).
func grace_block_reason(state: Node, religion: Religion) -> String:
	var closed := _closed(state, religion)
	if closed != "":
		return closed
	var reason := _cannot_pray(state, religion)
	if reason != "":
		return reason
	return "grace" if active_grace(state, religion) != "" else ""

func block_text(state: Node, religion: Religion, reason: String) -> String:
	var text: String = BLOCK_TEXTS.get(reason, "Niedostępne.")
	match reason:
		"prestige": return text % COST
		"grace": return text % grace_turns_left(state, religion)
	return text

# Szansa wysłuchania: o ratunek w province_id, a bez prowincji o łaskę.
func chance(state: Node, religion: Religion, province_id: String = "") -> float:
	return chance_parts(state, religion, province_id)["total"]

# Składniki szansy: {base, temple, unheard, total}; total nie przekracza 1.
func chance_parts(state: Node, religion: Religion, province_id: String = "") -> Dictionary:
	var base := CHANCE_MONOTHEIST if is_monotheist(religion) else CHANCE_POLYTHEIST
	var temple := 0.0
	if province_id == "":
		temple = minf(GRACE_TEMPLE_BONUS_MAX, GRACE_TEMPLE_BONUS * LandManager.new().temple_count(state, religion.id))
	else:
		var province: Province = state.province_graph.get_province(province_id)
		if province != null and province.owner == religion.id and province.temple:
			temple = RESCUE_TEMPLE_BONUS
	var unheard := UNHEARD_BONUS * religion.unheard_prayers
	return {"base": base, "temple": temple, "unheard": unheard, "total": minf(1.0, base + temple + unheard)}

func glory(religion: Religion) -> int:
	return GLORY_MONOTHEIST if is_monotheist(religion) else GLORY_POLYTHEIST

# Jaka część strat wraca po wysłuchanej modlitwie przy tym rodzaju kataklizmu.
func restore_share(religion: Religion, kind: String) -> float:
	var mono := is_monotheist(religion)
	if kind == DisasterManager.EARTHQUAKE:
		return RESTORE_QUAKE_MONOTHEIST if mono else RESTORE_QUAKE_POLYTHEIST
	return RESTORE_LASTING_MONOTHEIST if mono else RESTORE_LASTING_POLYTHEIST

# Ilu wiernych wróci po wysłuchanej modlitwie: część strat, ale nie ponad limit prowincji.
# Ludzie z cudzej pomocy nie zabierają im miejsca.
func restorable(religion: Religion, province: Province) -> int:
	var share := roundi(province.disaster_losses * restore_share(religion, province.disaster))
	return mini(share, maxi(0,
		LandManager.new().population_cap(province) + AidManager.new().newcomers(province) - province.population))

func strength_bonus(religion: Religion) -> float:
	return STRENGTH_BONUS_MONOTHEIST if is_monotheist(religion) else STRENGTH_BONUS_POLYTHEIST

func grace_duration(religion: Religion, grace: String) -> int:
	if grace == STRENGTH:
		return STRENGTH_TURNS
	return HARVEST_TURNS_MONOTHEIST if is_monotheist(religion) else HARVEST_TURNS_POLYTHEIST

# Co da cud monoteiście: w wojnie, także gdy tylko w niej pomaga, siłę, w pokoju urodzaj.
func situational_grace(state: Node, religion: Religion) -> String:
	if _at_war(state, religion) or SupportManager.new().is_supporting(state, religion.id):
		return STRENGTH
	return HARVEST

# Trwająca łaska: STRENGTH, HARVEST albo "".
func active_grace(state: Node, religion: Religion) -> String:
	if state.current_turn < religion.strength_grace_until:
		return STRENGTH
	return HARVEST if state.current_turn < religion.harvest_grace_until else ""

# W ilu turach, razem z bieżącą, łaska jeszcze działa; 0 = żadna nie trwa.
func grace_turns_left(state: Node, religion: Religion) -> int:
	return maxi(0, maxi(religion.strength_grace_until, religion.harvest_grace_until) - state.current_turn)

# Mnożnik siły armii: w ataku, w obronie, przy wsparciu i w prognozach (WarManager.compute_army_strength).
func army_factor(state: Node, religion: Religion) -> float:
	return 1.0 + strength_bonus(religion) if state.current_turn < religion.strength_grace_until else 1.0

# Mnożnik przyrostu wiernych (LandManager); blokad i limitu nie omija.
func growth_factor(state: Node, religion: Religion) -> int:
	return HARVEST_GROWTH_FACTOR if religion != null and state.current_turn < religion.harvest_grace_until else 1

# Wynik modlitwy: {ok, error (powód blokady), heard, restored (wierni), prestige (za cud), grace, chance (następnej)}.
# Wysłuchana modlitwa o ratunek kończy kataklizm.
func pray_rescue(state: Node, religion: Religion, province_id: String, rng: RandomNumberGenerator) -> Dictionary:
	var error := rescue_block_reason(state, religion, province_id)
	if error != "":
		return _result(error)
	var province: Province = state.province_graph.get_province(province_id)
	var kind := province.disaster
	var result := _roll(state, religion, province_id, rng)
	if result["heard"]:
		var restored := restorable(religion, province)
		province.population += restored
		province.growth_blocked_turn = 0
		DisasterManager.new().end(province, state.current_turn)
		result["restored"] = restored
	_record(state, religion, result, province_id, kind)
	result["chance"] = chance(state, religion, province_id)
	return result

# Politeista podaje łaskę (GRACES), u monoteisty wynika z sytuacji i argument nie ma znaczenia.
func pray_grace(state: Node, religion: Religion, grace: String, rng: RandomNumberGenerator) -> Dictionary:
	var error := grace_block_reason(state, religion)
	if error == "" and is_monotheist(religion):
		grace = situational_grace(state, religion)
	if error == "" and not GRACES.has(grace):
		error = "invalid"
	if error != "":
		return _result(error)
	var result := _roll(state, religion, "", rng)
	result["grace"] = grace
	if result["heard"]:
		var until := int(state.current_turn) + grace_duration(religion, grace)
		if grace == STRENGTH:
			religion.strength_grace_until = until
		else:
			religion.harvest_grace_until = until
	_record(state, religion, result, "", grace)
	result["chance"] = chance(state, religion)
	return result

# Podsumowanie tury mówi tylko o modlitwach gracza. third_id: rodzaj kataklizmu albo łaska.
func _record(state: Node, religion: Religion, result: Dictionary, province_id: String, third_id: String) -> void:
	if religion.id == state.player_religion_id:
		state.record_event("prayer_heard" if result["heard"] else "prayer_unheard", religion.id, "", province_id,
			result["restored"], third_id)

func _closed(state: Node, religion: Religion) -> String:
	if state.is_game_over() or (religion != null and religion.defeated_at_turn != -1):
		return "game_over"
	return "invalid" if religion == null else ""

func _cannot_pray(state: Node, religion: Religion) -> String:
	if religion.last_prayer_turn == state.current_turn:
		return "prayed"
	return "prestige" if religion.prestige < COST else ""

func _at_war(state: Node, religion: Religion) -> bool:
	return state.active_wars.any(func(war: War) -> bool: return war.state != "ENDED" and war.has_side(religion.id))

func _result(error: String) -> Dictionary:
	return {"ok": error == "", "error": error, "heard": false, "restored": 0, "prestige": 0, "grace": "", "chance": 0.0}

# Koszt, rzut i licznik. Szansa liczy się przed zapłatą i przed zmianą licznika.
func _roll(state: Node, religion: Religion, province_id: String, rng: RandomNumberGenerator) -> Dictionary:
	var result := _result("")
	var odds := chance(state, religion, province_id)
	religion.add_prestige(-COST)
	religion.last_prayer_turn = state.current_turn
	result["heard"] = odds >= 1.0 or rng.randf() < odds
	if result["heard"]:
		religion.unheard_prayers = 0
		result["prestige"] = glory(religion)
		religion.add_prestige(result["prestige"])
	else:
		religion.unheard_prayers += 1
	return result
