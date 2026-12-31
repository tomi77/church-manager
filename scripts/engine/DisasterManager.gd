class_name DisasterManager
extends RefCounted

# Kataklizmy (spec 23, etap 9d-2). Losy w AIManager, tu tylko skutki.
# disaster_end_turn to rozliczenie, w którym kataklizm się kończy: głód i zaraza mają wtedy ostatni ubytek,
# więc po wybuchu w rozliczeniu T są ubytki w T…T+3, a gracz widzi kataklizm w turach T+1…T+3.
# Trzęsienie widać w turach T+1…T+5 i kończy się w rozliczeniu T+5.
const EARTHQUAKE := "earthquake"
const FAMINE := "famine"
const PLAGUE := "plague"
const KINDS: Array[String] = [EARTHQUAKE, FAMINE, PLAGUE]

const CHANCE := 0.25					# na turę, najwyżej jeden w całym świecie…
const QUIET_TURNS := 10					# …a w tylu pierwszych turach żadnego
const EARTHQUAKE_LOSS_RATE := 0.10		# wierni ginący od razu
const EARTHQUAKE_TEMPLE_CHANCE := 0.25
const EARTHQUAKE_PRAYER_TURNS := 5		# tyle tur gracza można się po nim modlić
const LASTING_TURNS := 4				# tyle ubytków ma głód i zaraza
const LOSS_RATES: Dictionary = {FAMINE: 0.02, PLAGUE: 0.04}	# na turę
const PLAGUE_SPREAD_CHANCE := 0.15		# na turę i zarażoną prowincję
const PLAGUE_IMMUNITY_TURNS := 20

# Krok rozliczenia: ubytki, zakończenia, zaraza idzie dalej, potem najwyżej jeden nowy kataklizm.
# Kolejność tych pętli sprawia, że prowincja zarażona w tym rozliczeniu nie zaraża w nim dalej.
func process(state: Node, ai: AIManager) -> void:
	var ongoing: Array = state.province_graph.all_provinces().filter(
		func(p: Province) -> bool: return p.disaster != "")
	for province: Province in ongoing:
		if LOSS_RATES.has(province.disaster):
			var dead := _kill(province, turn_loss(province, province.population))
			province.growth_blocked_turn = state.current_turn
			if dead > 0:
				state.record_event("disaster_losses", province.owner, "", province.id, dead, province.disaster)
	var plagued: Array = ongoing.filter(func(p: Province) -> bool: return p.disaster == PLAGUE)
	for province: Province in ongoing:
		if state.current_turn >= province.disaster_end_turn:
			state.record_event("disaster_ended", province.owner, "", province.id, 0, province.disaster)
			end(province, state.current_turn + 1)
	for province: Province in plagued:
		_spread(state, province, ai)
	if state.current_turn > QUIET_TURNS and ai.should_strike_disaster():
		var target := ai.choose_disaster_province(state.province_graph.all_provinces())
		if target != null:
			start(state, target, ai.choose_disaster_kind(), ai)

# Prowincja bez wiernych ze startu gry albo dziś, z trwającym kataklizmem lub odporna (tylko na zarazę): nie.
func can_strike(state: Node, province: Province, kind: String) -> bool:
	return province.disaster == "" and province.base_population > 0 and province.population > 0 \
			and (kind != PLAGUE or state.current_turn >= province.plague_immune_until)

# Wybuch w rozliczeniu bieżącej tury, razem z pierwszym ubytkiem. false = ta prowincja go nie dostanie.
func start(state: Node, province: Province, kind: String, ai: AIManager) -> bool:
	if not can_strike(state, province, kind):
		return false
	var dead := _begin(state, province, kind)
	state.record_event("disaster_started", province.owner, "", province.id, dead, kind)
	if kind == EARTHQUAKE and province.temple and ai.should_destroy_temple():
		province.temple = false
		province.temple_cost = 0
		LandManager.new().record_temple_lost(state, province.owner, province.id, EARTHQUAKE)
	return true

# Koniec kataklizmu, sam albo po modlitwie. first_free_turn: pierwsze rozliczenie już bez niego,
# od którego liczy się odporność na zarazę.
func end(province: Province, first_free_turn: int) -> void:
	if province.disaster == PLAGUE:
		province.plague_immune_until = first_free_turn + PLAGUE_IMMUNITY_TURNS
	province.disaster = ""
	province.disaster_end_turn = 0
	province.disaster_losses = 0
	province.aided_by = {}

# Ilu zginie od trwającego głodu albo zarazy przy takiej liczbie wiernych; poniżej połowy stanu ze startu nikt.
func turn_loss(province: Province, population: int) -> int:
	return _limited(province, population, LOSS_RATES.get(province.disaster, 0.0))

# Ile razy trzeba zakończyć turę, żeby kataklizm minął (przy głodzie i zarazie tyle jest jeszcze ubytków); 0 = brak.
func turns_left(state: Node, province: Province) -> int:
	return maxi(0, province.disaster_end_turn - state.current_turn + 1) if province.disaster != "" else 0

func _begin(state: Node, province: Province, kind: String) -> int:
	province.disaster = kind
	province.disaster_losses = 0
	province.aided_by = {}
	province.disaster_end_turn = state.current_turn \
			+ (EARTHQUAKE_PRAYER_TURNS if kind == EARTHQUAKE else LASTING_TURNS - 1)
	if kind == EARTHQUAKE:
		return _kill(province, _limited(province, province.population, EARTHQUAKE_LOSS_RATE))
	province.growth_blocked_turn = state.current_turn
	return _kill(province, turn_loss(province, province.population))

func _limited(province: Province, population: int, rate: float) -> int:
	@warning_ignore("integer_division")
	var least := (province.base_population + 1) / 2
	return clampi(roundi(population * rate), 0, maxi(0, population - least))

func _kill(province: Province, dead: int) -> int:
	province.population -= dead
	province.disaster_losses += dead
	return dead

# Do jednej sąsiedniej prowincji, także cudzej.
func _spread(state: Node, source: Province, ai: AIManager) -> void:
	if not ai.should_spread_plague():
		return
	var targets: Array = []
	for id: String in state.province_graph.get_neighbors(source.id):
		var neighbor: Province = state.province_graph.get_province(id)
		if neighbor != null and can_strike(state, neighbor, PLAGUE):
			targets.append(neighbor)
	if targets.is_empty():
		return
	var target := ai.choose_spread_target(targets)
	var dead := _begin(state, target, PLAGUE)
	state.record_event("plague_spread", target.owner, source.owner, target.id, dead, source.id)
