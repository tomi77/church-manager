class_name Idea
extends Resource

@export var recipient_id: String = ""		# kogo idea przesuwa i kto o niej decyduje
@export var from_religion_id: String = ""	# źródło, w którego stronę przesuwa się odbiorca
@export var axis: String = ""
@export var delta: float = 0.0
@export var expires_turn: int = 0			# ostatnia tura na decyzję (włącznie)
