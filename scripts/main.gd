extends Node3D

var car: Node3D
var camera: Camera3D
var speed := 0.0
var steering := 0.0
var camera_inside := false
var speed_label: Label
var message_label: Label
var money_label: Label
var interact_button: Button
var mission_marker: MeshInstance3D
var money := 0
var passenger_onboard := false
var pickup_position := Vector3(0, 0, -18)
var destination_position := Vector3(0, 0, -72)

const MAX_SPEED := 24.0
const ACCELERATION := 10.0
const BRAKING := 20.0

func _ready() -> void:
	_setup_input()
	_build_world()
	_build_car()
	_build_camera()
	_build_ui()
	_build_mission()

func _setup_input() -> void:
	var bindings := {
		"accelerate": KEY_W,
		"brake": KEY_S,
		"steer_left": KEY_A,
		"steer_right": KEY_D,
		"interact": KEY_E
	}
	for action in bindings:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var event := InputEventKey.new()
		event.physical_keycode = bindings[action]
		InputMap.action_add_event(action, event)

func _process(delta: float) -> void:
	var throttle := Input.get_action_strength("accelerate")
	var brake := Input.get_action_strength("brake")
	var steer := Input.get_action_strength("steer_right") - Input.get_action_strength("steer_left")
	if throttle > 0.0:
		speed = move_toward(speed, MAX_SPEED, ACCELERATION * delta)
	elif brake > 0.0:
		speed = move_toward(speed, -8.0, BRAKING * delta)
	else:
		speed = move_toward(speed, 0.0, 2.5 * delta)
	steering = move_toward(steering, steer, 4.0 * delta)
	if car:
		car.rotate_y(-steering * delta * clamp(abs(speed) / 8.0, 0.15, 1.0))
		car.translate(Vector3.FORWARD * speed * delta)
	_update_camera(delta)
	_update_mission()
	if money_label:
		money_label.text = "БАЛАНС: %d ₽" % money
	if speed_label:
		speed_label.text = "СКОРОСТЬ  %03d км/ч" % int(abs(speed) * 3.6)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		_interact_with_passenger()

func _build_world() -> void:
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.72, 0.78, 0.86)
	environment.ambient_light_energy = 0.8
	env.environment = environment
	add_child(env)

	_add_box("Ground", Vector3(0, -0.35, 0), Vector3(180, 0.5, 180), Color(0.20, 0.38, 0.22))
	_add_box("Road", Vector3(0, -0.07, 0), Vector3(12, 0.12, 180), Color(0.12, 0.13, 0.15))
	for z in range(-85, 90, 12):
		_add_box("RoadMark", Vector3(0, 0.005, z), Vector3(0.18, 0.025, 5), Color(0.95, 0.88, 0.55))
	for side in [-1, 1]:
		for i in range(8):
			var z := float(i * 22 - 75)
			var width := 10.0 + float((i % 3) * 3)
			var height := 9.0 + float((i % 4) * 3)
			_add_box("Building", Vector3(side * 13.0, height / 2.0, z), Vector3(width, height, 15), Color(0.55 + i * 0.025, 0.48, 0.39))
			for floor_i in range(2, int(height), 3):
				_add_box("WindowBand", Vector3(side * 13.0, float(floor_i), z - 7.56), Vector3(width * 0.72, 1.0, 0.08), Color(0.22, 0.48, 0.62))

func _build_car() -> void:
	car = Node3D.new()
	car.position = Vector3(0, 0.65, 12)
	add_child(car)
	_add_car_box("Body", Vector3(0, 0.15, 0), Vector3(2.0, 0.65, 4.0), Color(0.95, 0.78, 0.08))
	_add_car_box("Cabin", Vector3(0, 0.72, -0.25), Vector3(1.65, 0.75, 2.0), Color(0.12, 0.20, 0.24))
	_add_car_box("Roof", Vector3(0, 1.13, -0.25), Vector3(1.2, 0.08, 1.2), Color(0.95, 0.78, 0.08))
	for x in [-0.95, 0.95]:
		for z in [-1.25, 1.25]:
			var wheel := MeshInstance3D.new()
			var mesh := CylinderMesh.new()
			mesh.top_radius = 0.36
			mesh.bottom_radius = 0.36
			mesh.height = 0.22
			wheel.mesh = mesh
			wheel.position = Vector3(x, -0.05, z)
			wheel.rotation.z = PI / 2.0
			wheel.material_override = _material(Color(0.035, 0.035, 0.04))
			car.add_child(wheel)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.position = Vector3(0, 5, 9)
	camera.look_at(car.global_position)
	add_child(camera)
	camera.current = true

func _update_camera(delta: float) -> void:
	var target: Vector3
	if camera_inside:
		target = car.global_position + car.global_transform.basis * Vector3(0, 2.0, 0.3)
		camera.global_position = camera.global_position.lerp(target, 5.0 * delta)
		camera.look_at(car.global_position + car.global_transform.basis * Vector3(0, 1.5, -12))
	else:
		target = car.global_position + car.global_transform.basis * Vector3(0, 5.0, 9.0)
		camera.global_position = camera.global_position.lerp(target, 4.0 * delta)
		camera.look_at(car.global_position + Vector3(0, 0.7, 0))

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 18)
	panel.custom_minimum_size = Vector2(270, 54)
	layer.add_child(panel)
	speed_label = Label.new()
	speed_label.text = "СКОРОСТЬ  000 км/ч"
	speed_label.add_theme_font_size_override("font_size", 22)
	panel.add_child(speed_label)

	message_label = Label.new()
	message_label.text = "ТВЕРЬ • ТЕСТОВЫЙ ЗАЕЗД"
	message_label.position = Vector2(18, 82)
	message_label.add_theme_font_size_override("font_size", 18)
	layer.add_child(message_label)
	money_label = Label.new()
	money_label.text = "БАЛАНС: 0 ₽"
	money_label.position = Vector2(18, 125)
	money_label.add_theme_font_size_override("font_size", 18)
	layer.add_child(money_label)
	interact_button = Button.new()
	interact_button.text = "ЗАБРАТЬ ПАССАЖИРА"
	interact_button.size = Vector2(190, 58)
	interact_button.position = Vector2(-205, -195)
	interact_button.anchor_left = 1.0
	interact_button.anchor_right = 1.0
	interact_button.anchor_top = 1.0
	interact_button.anchor_bottom = 1.0
	interact_button.disabled = true
	interact_button.pressed.connect(_interact_with_passenger)
	layer.add_child(interact_button)

	_add_touch_button(layer, "◀", Vector2(25, -115), "steer_left")
	_add_touch_button(layer, "▶", Vector2(115, -115), "steer_right")
	_add_touch_button(layer, "ГАЗ", Vector2(-190, -115), "accelerate")
	_add_touch_button(layer, "ТОРМОЗ", Vector2(-95, -115), "brake")
	var cam_button := Button.new()
	cam_button.text = "КАМЕРА"
	cam_button.position = Vector2(-155, 20)
	cam_button.size = Vector2(130, 48)
	cam_button.anchor_left = 1.0
	cam_button.anchor_right = 1.0
	cam_button.pressed.connect(func():
		camera_inside = not camera_inside
	)
	layer.add_child(cam_button)

func _add_touch_button(layer: CanvasLayer, caption: String, offset: Vector2, action: String) -> void:
	var button := Button.new()
	button.text = caption
	button.size = Vector2(82, 82)
	button.anchor_top = 1.0
	button.anchor_bottom = 1.0
	if offset.x < 0:
		button.anchor_left = 1.0
		button.anchor_right = 1.0
	button.position = offset
	button.button_down.connect(func(): Input.action_press(action))
	button.button_up.connect(func(): Input.action_release(action))
	layer.add_child(button)

func _add_box(label: String, pos: Vector3, size: Vector3, color: Color) -> void:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.position = pos
	instance.material_override = _material(color)
	instance.name = label
	add_child(instance)

func _add_car_box(label: String, pos: Vector3, size: Vector3, color: Color) -> void:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.position = pos
	instance.material_override = _material(color)
	instance.name = label
	car.add_child(instance)

func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	return material

func _build_mission() -> void:
	mission_marker = MeshInstance3D.new()
	var marker_mesh := CylinderMesh.new()
	marker_mesh.top_radius = 1.0
	marker_mesh.bottom_radius = 1.0
	marker_mesh.height = 0.25
	mission_marker.mesh = marker_mesh
	mission_marker.material_override = _material(Color(0.1, 0.9, 0.25))
	add_child(mission_marker)
	mission_marker.position = pickup_position + Vector3(0, 0.5, 0)
	message_label.text = "ЗАКАЗ: НАЙДИ ПАССАЖИРА"

func _update_mission() -> void:
	if not car or not mission_marker:
		return
	var target := destination_position if passenger_onboard else pickup_position
	var distance := Vector2(car.global_position.x - target.x, car.global_position.z - target.z).length()
	var stopped := abs(speed) < 2.0
	interact_button.disabled = not (distance < 6.0 and stopped)
	if passenger_onboard:
		message_label.text = "ДОСТАВЬ КЛИЕНТА • ОСТАНОВИСЬ У ЖЁЛТОЙ МЕТКИ"
		mission_marker.material_override = _material(Color(1.0, 0.75, 0.05))
	else:
		message_label.text = "ЗАБЕРИ ПАССАЖИРА • ОСТАНОВИСЬ У ЗЕЛЁНОЙ МЕТКИ"
		mission_marker.material_override = _material(Color(0.1, 0.9, 0.25))
	if distance < 6.0 and stopped:
		interact_button.text = "ВЫСАДИТЬ КЛИЕНТА" if passenger_onboard else "ЗАБРАТЬ ПАССАЖИРА"

func _interact_with_passenger() -> void:
	if abs(speed) >= 2.0:
		return
	var target := destination_position if passenger_onboard else pickup_position
	var distance := Vector2(car.global_position.x - target.x, car.global_position.z - target.z).length()
	if distance >= 6.0:
		return
	if not passenger_onboard:
		passenger_onboard = true
		mission_marker.position = destination_position + Vector3(0, 0.5, 0)
		interact_button.text = "ВЫСАДИТЬ КЛИЕНТА"
	else:
		passenger_onboard = false
		money += 450
		pickup_position = Vector3(0, 0, 55 if money % 900 == 450 else -18)
		destination_position = Vector3(0, 0, -18 if money % 900 == 450 else -72)
		mission_marker.position = pickup_position + Vector3(0, 0.5, 0)
		interact_button.text = "ЗАБРАТЬ ПАССАЖИРА"
