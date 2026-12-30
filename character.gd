extends CharacterBody3D

@export var walk_speed := 4.0
@export var sprint_speed := 9.0
@export var crouch_speed := 1.8
@export var acceleration := 12.0
@export var mouse_sensitivity := 0.002
@export var double_tap_time := 0.3
@export var crouch_drop := 0.5
@export var jump_velocity := 4.5

@onready var camera: Camera3D = $Camera3D
@onready var stand_y: float = camera.position.y

var sprinting := false
var last_tap := -10.0

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		camera.rotation.x = clamp(camera.rotation.x - event.relative.y * mouse_sensitivity, -1.4, 1.4)

	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if event.is_action_pressed("forward"):
		var now := Time.get_ticks_msec() / 1000.0
		if now - last_tap <= double_tap_time:
			sprinting = true
		last_tap = now

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = jump_velocity
		
	var crouching := Input.is_action_pressed("crouch")
	if crouching or not Input.is_action_pressed("forward"):
		sprinting = false

	var speed := walk_speed
	if crouching:
		speed = crouch_speed
	elif sprinting:
		speed = sprint_speed

	var input := Input.get_vector("left", "right", "forward", "backward")
	var dir := global_basis * Vector3(input.x, 0.0, input.y)
	var step := acceleration * speed * delta
	velocity.x = move_toward(velocity.x, dir.x * speed, step)
	velocity.z = move_toward(velocity.z, dir.z * speed, step)

	var target_y := stand_y - (crouch_drop if crouching else 0.0)
	camera.position.y = lerp(camera.position.y, target_y, 1.0 - exp(-12.0 * delta))

	move_and_slide()
