extends Control
@onready var gunter : AnimationPlayer = $"../AnimationPlayer"
@onready var optionen : Control = $"../Optionen"
@onready var levelselect : Control = $"../Level Select"

func _ready() -> void:
	gunter.play("RESET")
	show()

func _on_play_pressed() -> void:
	hide()
	gunter.play("slide lvlselect")
	await get_tree().create_timer(0.5).timeout
	
	levelselect.show()
	
	
	

func _on_options_pressed() -> void:
	hide()
	gunter.play("menuSlide")
	await get_tree().create_timer(1).timeout
	optionen.show()


func _on_quit_pressed() -> void:
	get_tree().quit()
