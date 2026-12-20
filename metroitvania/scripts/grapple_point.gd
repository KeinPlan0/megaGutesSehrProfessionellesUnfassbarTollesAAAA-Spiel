extends Node3D

# Telegraph for the grapple release window. The player must let go of grapple
# while the light is bright gold (the actual window); dim gold is an early
# "get ready" cue, and a fumble flashes red before fading back to idle.

const IDLE_COLOR := Color("00f4d5ff")
const CUE_COLOR := Color(0.299, 0.946, 0.151, 1.0)
const FAIL_COLOR := Color(1.0, 0.1, 0.1)
const CUE_ENERGY := 4.0
const WINDOW_ENERGY := 7.0
const FAIL_ENERGY := 8.0
const FAIL_FADE_TIME := 0.25

@onready var light: OmniLight3D = $OmniLight3D

var _idle_energy := 0.0
var _in_cue := false
var _in_window := false
var _fail_tween: Tween


func _ready() -> void:
	_idle_energy = light.light_energy


func set_window_state(cue: bool, window: bool) -> void:
	if _in_cue == cue and _in_window == window:
		return
	_in_cue = cue
	_in_window = window
	_stop_fail_flash()
	if window:
		_set_light(CUE_COLOR, WINDOW_ENERGY)
	elif cue:
		_set_light(CUE_COLOR, CUE_ENERGY)
	else:
		_set_light(IDLE_COLOR, _idle_energy)


func flash_fail() -> void:
	_in_cue = false
	_in_window = false
	_stop_fail_flash()
	light.light_color = FAIL_COLOR
	light.light_energy = FAIL_ENERGY
	_fail_tween = create_tween()
	_fail_tween.set_parallel(true)
	_fail_tween.tween_property(light, "light_color", IDLE_COLOR, FAIL_FADE_TIME)
	_fail_tween.tween_property(light, "light_energy", _idle_energy, FAIL_FADE_TIME)


func _stop_fail_flash() -> void:
	if _fail_tween != null and _fail_tween.is_valid():
		_fail_tween.kill()
	_fail_tween = null


func _set_light(color: Color, energy: float) -> void:
	light.light_color = color
	light.light_energy = energy
