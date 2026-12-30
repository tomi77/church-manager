extends RefCounted

# Układ startowy sprzed etapu 9b-2 (spec 23): islam w Mezopotamii, Arabia Północna pogańska.
# Dla testów, których scenariusz go potrzebuje; woła się go na świeżym stanie, przed zmianami testu.
static func apply(state: Node) -> void:
	var mesopotamia: Province = state.province_graph.get_province("mezopotamia")
	mesopotamia.owner = "islam"
	mesopotamia.pressure = {"islam": 55.0, "zoroastrianism": 20.0}
	var north_arabia: Province = state.province_graph.get_province("arabia_polnocna")
	north_arabia.owner = "arabian_paganism"
	north_arabia.pressure = {"arabian_paganism": 70.0, "islam": 10.0}
