extends Control

var time: float = 0.0
var minutes: int = 0
var seconds: int = 0
var msec: int = 0

func _process(delta: float) -> void:
	time += delta
	msec = fmod(time, 1) * 100
	seconds = fmod(time, 60)
	minutes = fmod(time, 3600) / 60
	
	$Panel/Minutes.text = "%02d:" % minutes
	$Panel/Seconds.text = "%02d:" % seconds
	$Panel/Msec.text = "%02d" % msec
