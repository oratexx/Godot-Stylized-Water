extends Camera3D

@export var speed := 8.0
@export var sensitivity := 0.002

func _ready() -> void:
	make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotation.y -= event.relative.x * sensitivity
		rotation.x = clamp(rotation.x - event.relative.y * sensitivity, -1.55, 1.55)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			speed *= 1.2
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			speed /= 1.2
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_P:
		take_picture()

func _process(delta: float) -> void:
	var move := Vector3(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		0.0,
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	var up := float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q))
	var dir := (global_basis * move + Vector3.UP * up).limit_length(1.0)
	var boost := 3.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0
	global_position += dir * speed * boost * delta

func take_picture() -> void:
	await RenderingServer.frame_post_draw
	var path := "user://foto_%d.png" % Time.get_unix_time_from_system()
	get_viewport().get_texture().get_image().save_png(path)
	print("Disimpan: ", ProjectSettings.globalize_path(path))
