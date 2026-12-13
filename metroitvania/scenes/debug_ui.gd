extends Control

@export var player: CharacterBody3D

@onready var speed_label: RichTextLabel = $speed

func _process(_delta: float) -> void:
	if player:
		speed_label.text = "Speed: %.1f" % absf(player.velocity.x)
