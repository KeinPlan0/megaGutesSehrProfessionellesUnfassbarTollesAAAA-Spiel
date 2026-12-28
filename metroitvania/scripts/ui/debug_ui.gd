extends Control

@export var player: CharacterBody3D

@onready var speed_label: RichTextLabel = $speed


func _process(_delta: float) -> void:
	if player == null:
		# Player is spawned by a PlayerSpawn marker; adopt once it exists.
		player = get_tree().get_first_node_in_group("player") as CharacterBody3D
		if player == null:
			return
	speed_label.text = "Speed: %.1f" % absf(player.velocity.x)
