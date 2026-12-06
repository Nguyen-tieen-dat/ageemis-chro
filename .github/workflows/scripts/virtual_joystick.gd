class_name VirtualJoystick
extends Control

var max_radius: float = 72.0
var output_vector: Vector2 = Vector2.ZERO

var _touch_index: int = -1
var _active: bool = false
var _origin: Vector2 = Vector2.ZERO
var _knob_pos: Vector2 = Vector2.ZERO
var _mouse_active: bool = false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_reset_state()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		if touch.pressed and _touch_index == -1:
			_touch_index = touch.index
			_activate_at(touch.position)
			accept_event()
		elif not touch.pressed and touch.index == _touch_index:
			_reset_state()
			accept_event()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event
		if _active and drag.index == _touch_index:
			_update_knob(drag.position)
			accept_event()
	elif not OS.has_feature("mobile"):
		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_mouse_active = true
					_activate_at(mb.position)
				else:
					_reset_state()
				accept_event()
		elif event is InputEventMouseMotion and _mouse_active:
			_update_knob(event.position)
			accept_event()

func _activate_at(pos: Vector2) -> void:
	_active = true
	_origin = pos
	_knob_pos = pos
	output_vector = Vector2.ZERO
	queue_redraw()

func _update_knob(pos: Vector2) -> void:
	var delta: Vector2 = pos - _origin
	if delta.length() > max_radius:
		delta = delta.normalized() * max_radius
	_knob_pos = _origin + delta
	output_vector = delta / max_radius
	if output_vector.length() < 0.08:
		output_vector = Vector2.ZERO
	queue_redraw()

func _reset_state() -> void:
	_touch_index = -1
	_mouse_active = false
	_active = false
	output_vector = Vector2.ZERO
	_origin = Vector2(130.0, size.y - 120.0)
	_knob_pos = _origin
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and not _active:
		_origin = Vector2(130.0, maxf(100.0, size.y - 120.0))
		_knob_pos = _origin
		queue_redraw()

func _draw() -> void:
	var base_alpha: float = 0.35 if _active else 0.16
	var knob_alpha: float = 0.78 if _active else 0.30
	draw_circle(_origin, max_radius, Color(0.85, 0.92, 1.0, base_alpha * 0.45))
	draw_arc(_origin, max_radius, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, base_alpha), 3.0)
	draw_circle(_knob_pos, 28.0, Color(1.0, 0.85, 0.35, knob_alpha))
