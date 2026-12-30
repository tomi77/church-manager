class_name ProvinceDetailHeader
extends VBoxContainer

const TERRAIN_LABELS: Dictionary = {
	"plains": "równina",
	"mountains": "góry",
	"desert": "pustynia",
	"coast": "wybrzeże",
	"fertile": "żyzne ziemie",
}

const NO_GROWTH_TEXTS: Dictionary = {"war": "wojna", "support": "pomoc w wojnie", "full": "pełno", "disaster": "kataklizm"}

var state: Node = null
var province_id: String = ""

@onready var _owner: Label = %OwnerLabel
@onready var _terrain: Label = %TerrainLabel
@onready var _holy_site: Label = %HolySiteLabel
@onready var _population: Label = %PopulationLabel

func bind(s: Node, pid: String) -> void:
	state = s
	province_id = pid
	if is_inside_tree():
		refresh()

func refresh() -> void:
	if state == null or province_id == "":
		return
	var prov: Province = state.province_graph.get_province(province_id)
	if prov == null:
		return
	var owner: Religion = state.get_religion(prov.owner)
	if owner != null:
		_owner.text = "%s %s" % [owner.icon, owner.display_name]
	else:
		_owner.text = prov.owner
	_terrain.text = "Teren: %s" % TERRAIN_LABELS.get(prov.terrain, prov.terrain)
	_holy_site.visible = prov.is_holy_site
	_holy_site.text = "★ Święte Miasto"
	_population.text = _population_text(prov)

# Co w najbliższym rozliczeniu zabierze wiernych: odpływ, kataklizm albo oba.
static func decline_causes(game: Node, province: Province) -> Array[String]:
	var causes: Array[String] = []
	var population := province.population
	var religion: Religion = game.get_religion(province.owner)
	if religion != null:
		population = LandManager.new().population_after_exodus(population, TurnManager.forecast_tensions(game, religion))
	if population < province.population:
		causes.append("odpływ wiernych")
	if DisasterManager.new().turn_loss(province, population) > 0:
		causes.append("kataklizm")
	return causes

func _population_text(prov: Province) -> String:
	if prov.base_population == 0:	# prowincje z testów: nie rosną i nie mają limitu
		return "Wierni: %d" % prov.population
	var land := LandManager.new()
	var reason := land.growth_block_reason(state, prov)
	var change := land.forecast_change(state, prov)
	var trend := "%+d na turę" % change
	if change < 0:
		trend += ": " + " i ".join(decline_causes(state, prov))
	elif change == 0 and reason != "":
		trend = "nie przybywa: %s" % NO_GROWTH_TEXTS[reason]
	return "Wierni: %d z %d, %s" % [prov.population, land.population_cap(prov), trend]
