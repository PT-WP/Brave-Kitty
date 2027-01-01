class_name TouchJoystick
extends Node2D
## Floating multitouch joystick: touch anywhere in the left part of the screen.

const RADIUS := 90.0
const DEADZONE := 0.12

var output := Vector2.ZERO
var home := Vector2(190, 520)
var _finger := -1
var _origin := Vector2.ZERO
var _base: Sprite2D
var _knob: Sprite2D


func _ready() -> void:
	_base = Sprite2D.new()
	_base.texture = Art.tex("joy_base")
	add_child(_base)
	_knob = Sprite2D.new()
	_knob.texture = Art.tex("joy_knob")
	add_child(_knob)
	_reset()


func set_home(p: Vector2) -> void:
	home = p
	if _finger == -1:
		_reset()


func _reset() -> void:
	if _base == null:
		return
	_finger = -1
	output = Vector2.ZERO
	_origin = home
	_base.position = home
	_knob.position = home
	modulate.a = 0.45


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var vp := get_viewport().get_visible_rect().size
		if event.pressed and _finger == -1 and event.position.x < vp.x * 0.45 and event.position.y > 110:
			_finger = event.index
			_origin = event.position
			_base.position = _origin
			_knob.position = _origin
			modulate.a = 1.0
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _finger:
			_reset()
	elif event is InputEventScreenDrag and event.index == _finger:
		var d: Vector2 = event.position - _origin
		if d.length() > RADIUS * 1.6:  # drag the base along
			_origin = event.position - d.normalized() * RADIUS * 1.6
			_base.position = _origin
			d = event.position - _origin
		_knob.position = _origin + d.limit_length(RADIUS)
		var v := d / RADIUS
		output = v.limit_length(1.0) if v.length() > DEADZONE else Vector2.ZERO
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_reset()
