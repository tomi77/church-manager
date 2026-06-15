extends GutTest

func test_loader_returns_12_religions() -> void:
	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
	assert_eq(religions.size(), 12)

func test_loader_islam_axes_correct() -> void:
	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
	var islam: Religion = null
	for r: Religion in religions:
		if r.id == "islam":
			islam = r
			break
	assert_not_null(islam)
	assert_eq(islam.get_axis("A"), 70.0)
	assert_eq(islam.get_axis("C"), 30.0)

func test_loader_islam_has_three_factions() -> void:
	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
	var islam: Religion = null
	for r: Religion in religions:
		if r.id == "islam":
			islam = r
			break
	assert_eq(islam.factions.size(), 3)

func test_loader_prestige_loaded_correctly() -> void:
	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
	var islam: Religion = null
	for r: Religion in religions:
		if r.id == "islam":
			islam = r
			break
	assert_eq(islam.prestige, 300)

# === Plan 21: religious_family fixture parsing ===

func test_religious_family_loaded_from_fixture() -> void:
	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
	var by_id := {}
	for r: Religion in religions:
		by_id[r.id] = r
	# Wszystkie 12 religii musi mieć religious_family po fixture parse
	assert_eq(by_id["islam"].religious_family, "abrahamic")
	assert_eq(by_id["western_christianity"].religious_family, "abrahamic")
	assert_eq(by_id["eastern_christianity"].religious_family, "abrahamic")
	assert_eq(by_id["judaism"].religious_family, "abrahamic")
	assert_eq(by_id["coptic_christianity"].religious_family, "abrahamic")
	assert_eq(by_id["zoroastrianism"].religious_family, "iranian")
	assert_eq(by_id["manichaeism"].religious_family, "iranian")
	assert_eq(by_id["hinduism"].religious_family, "dharmic")
	assert_eq(by_id["buddhism"].religious_family, "dharmic")
	assert_eq(by_id["arabian_paganism"].religious_family, "pagan")
	assert_eq(by_id["germanic_paganism"].religious_family, "pagan")
	assert_eq(by_id["slavic_paganism"].religious_family, "pagan")
