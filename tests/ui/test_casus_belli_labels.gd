extends GutTest

func test_every_casus_belli_has_a_polish_label() -> void:
	var labelled: Array = UIConstants.CASUS_BELLI_LABELS.keys()
	var known: Array = WarManager.CB_BONUS.keys()
	labelled.sort()
	known.sort()
	assert_eq(labelled, known)
