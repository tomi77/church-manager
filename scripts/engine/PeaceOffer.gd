class_name PeaceOffer
extends Resource

# Propozycja pokoju od NPC czekająca na decyzję gracza (spec 23).
@export var war: War = null
@export var from_id: String = ""
@export var terms: Dictionary = {}	 # {} = biały pokój; {"annexation": {...}} = aneksja okupacji
