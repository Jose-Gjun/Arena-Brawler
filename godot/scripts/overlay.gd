extends Node2D
## Top overlay layer: death recap + boss HP bar, always above world FX
## (lava shader, embers, GPU bursts). Drawing lives in main.gd.
var game: Node

func _draw() -> void:
	if game:
		game.draw_overlay(self)
