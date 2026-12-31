extends Node3D
## Câmera compartilhada: mouse/teclado no PC e gestos no Android (escala 1.68 x 1.68 km).

signal ground_tapped(screen_position: Vector2)

var terrain
var focus := Vector3(0.0, 0.0, 0.0)
var yaw := -0.76
var pitch := 0.68
var distance := 116.0
var camera: Camera3D

var _mouse_button := 0
var _mouse_moved := 0.0
var _mouse_start := Vector2.ZERO
var _touches: Dictionary = {}
var _touch_start := Vector2.ZERO
var _touch_moved := 0.0


func _ready() -> void:
	camera = Camera3D.new()
	camera.name = "CityCamera"
	camera.current = true
	camera.fov = 55.0
	camera.near = 0.85
	camera.far = 2500.0
	add_child(camera)
	_update_camera()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom(-maxf(7.0, distance * 0.11))
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom(maxf(7.0, distance * 0.11))
		elif mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			if mb.pressed:
				_mouse_button = mb.button_index
				_mouse_start = mb.position
				_mouse_moved = 0.0
			elif mb.button_index == _mouse_button:
				if _mouse_button == MOUSE_BUTTON_LEFT and _mouse_moved < 7.0:
					ground_tapped.emit(mb.position)
				_mouse_button = 0
	elif event is InputEventMouseMotion and _mouse_button != 0:
		var motion := event as InputEventMouseMotion
		_mouse_moved += motion.relative.length()
		if _mouse_button == MOUSE_BUTTON_LEFT:
			pan(motion.relative)
		else:
			orbit(motion.relative)
	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _touches.is_empty():
				_touch_start = touch.position
				_touch_moved = 0.0
			_touches[touch.index] = touch.position
		else:
			if _touches.size() == 1 and _touch_moved < 9.0:
				ground_tapped.emit(touch.position)
			_touches.erase(touch.index)
			if _touches.size() > 0:
				_touch_moved = 100.0
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if not _touches.has(drag.index):
			return
		var previous: Vector2 = _touches[drag.index]
		if _touches.size() == 1:
			pan(drag.position - previous)
			_touch_moved += (drag.position - previous).length()
		else:
			var indices := _touches.keys()
			if indices.size() >= 2:
				var other_index: int = indices[0] if indices[0] != drag.index else indices[1]
				var other: Vector2 = _touches[other_index]
				var old_distance: float = previous.distance_to(other)
				var new_distance: float = drag.position.distance_to(other)
				zoom((old_distance - new_distance) * 0.55)
				_touch_moved = 100.0
		_touches[drag.index] = drag.position


func _process(delta: float) -> void:
	var move := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move.y += 1.0
	if move.length_squared() > 0.0:
		move_keyboard(move, delta)


func move_keyboard(axis: Vector2, delta: float) -> void:
	if axis.length_squared() <= 0.0 or delta <= 0.0:
		return
	pan(-axis.normalized() * delta * 260.0)


func pan(motion: Vector2) -> void:
	var limit: float = (float(terrain.HALF_SIZE) - 24.0) if terrain != null else 104.0
	var scale: float = distance * 0.0015
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var forward := Vector3(sin(yaw), 0.0, cos(yaw))
	focus -= right * motion.x * scale
	focus -= forward * motion.y * scale
	focus.x = clampf(focus.x, -limit, limit)
	focus.z = clampf(focus.z, -limit, limit)
	_update_camera()


func orbit(motion: Vector2) -> void:
	yaw -= motion.x * 0.006
	pitch = clampf(pitch + motion.y * 0.005, 0.28, 1.32)
	_update_camera()


func zoom(amount: float) -> void:
	distance = clampf(distance + amount, 24.0, 920.0)
	_update_camera()


func focus_on(target: Vector3, target_distance: float = -1.0) -> void:
	var limit: float = (float(terrain.HALF_SIZE) - 24.0) if terrain != null else 104.0
	focus.x = clampf(target.x, -limit, limit)
	focus.z = clampf(target.z, -limit, limit)
	if target_distance > 0.0:
		distance = clampf(target_distance, 24.0, 920.0)
	_update_camera()


func _update_camera() -> void:
	if camera == null:
		return
	var horizontal: float = distance * cos(pitch)
	camera.position = focus + Vector3(sin(yaw) * horizontal, sin(pitch) * distance, cos(yaw) * horizontal)
	camera.look_at(focus, Vector3.UP)


func pick_ground(screen_position: Vector2) -> Dictionary:
	var origin: Vector3 = camera.project_ray_origin(screen_position)
	var direction: Vector3 = camera.project_ray_normal(screen_position)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 4000.0)
	return get_world_3d().direct_space_state.intersect_ray(query)