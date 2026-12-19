class_name Player
extends CharacterBody3D
## 플레이어: WASD 이동, Shift 달리기, Space 점프, 마우스로 시점, V로 1·3인칭 전환, E로 상호작용.

const WALK_SPEED := 4.3
const RUN_SPEED := 7.2
const JUMP_SPEED := 4.6
const ACCEL := 12.0
const START_POS := Vector3(0, 0.1, 8.5)

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var mouse_sensitivity := 0.0025
var first_person := false
var hud: Node

var model: Node3D
var cam_yaw: Node3D
var cam_pitch: Node3D
var spring: SpringArm3D
var camera: Camera3D
var focused: Interactable = null

var working := false
var _work_t := 0.0
var _work_total := 0.0
var _work_cb: Callable
var _work_blend := 0.0
var _walk_phase := 0.0
var _zoom := 4.6


func _ready() -> void:
	add_to_group("player")
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.7
	cs.shape = cap
	cs.position.y = 0.85
	add_child(cs)
	floor_snap_length = 0.3

	model = Props.person(Color(0.62, 0.52, 0.86), Color(0.28, 0.3, 0.42), Color(0.98, 0.84, 0.72), Color(0.35, 0.22, 0.16))
	add_child(model)

	cam_yaw = Node3D.new()
	cam_yaw.position = Vector3(0, 1.55, 0)
	add_child(cam_yaw)
	cam_pitch = Node3D.new()
	cam_pitch.rotation.x = -0.32
	cam_yaw.add_child(cam_pitch)
	spring = SpringArm3D.new()
	spring.spring_length = _zoom
	spring.margin = 0.25
	var probe := SphereShape3D.new()
	probe.radius = 0.25
	spring.shape = probe
	spring.collision_mask = 1 | 2   # 벽(1) + 카메라 전용 막이(2)
	spring.add_excluded_object(get_rid())
	cam_pitch.add_child(spring)
	camera = Camera3D.new()
	camera.fov = 70.0
	camera.near = 0.05
	camera.far = 400.0
	camera.current = true
	spring.add_child(camera)


func can_control() -> bool:
	return not working and (hud == null or not hud.is_blocking())


# ---------------------------------------------------------------- 입력

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam_yaw.rotate_y(-event.relative.x * mouse_sensitivity)
		var lo := -1.35 if first_person else -1.2
		var hi := 1.35 if first_person else 0.55
		cam_pitch.rotation.x = clampf(cam_pitch.rotation.x - event.relative.y * mouse_sensitivity, lo, hi)
		return
	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and (hud == null or not hud.is_blocking()):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
			return
		if not first_person:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_zoom = clampf(_zoom - 0.4, 2.0, 8.0)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_zoom = clampf(_zoom + 0.4, 2.0, 8.0)
			spring.spring_length = _zoom
		return
	if not can_control():
		return
	if event.is_action_pressed("toggle_view"):
		set_first_person(not first_person)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact"):
		if focused != null:
			focused.interact(self)
		get_viewport().set_input_as_handled()


func set_first_person(on: bool) -> void:
	first_person = on
	spring.spring_length = 0.0 if on else _zoom
	cam_yaw.position.y = 1.62 if on else 1.55
	model.visible = not on
	if not on:
		cam_pitch.rotation.x = clampf(cam_pitch.rotation.x, -1.2, 0.55)
	if hud:
		hud.set_crosshair(on)


# ---------------------------------------------------------------- 움직임

func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if can_control():
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var basis_yaw := cam_yaw.global_transform.basis
	var dir := basis_yaw.x * input.x + basis_yaw.z * input.y
	dir.y = 0.0
	if dir.length() > 1.0:
		dir = dir.normalized()
	var running := Input.is_action_pressed("sprint") and can_control()
	var speed := RUN_SPEED if running else WALK_SPEED
	var target := dir * speed
	velocity.x = lerpf(velocity.x, target.x, clampf(ACCEL * delta, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, target.z, clampf(ACCEL * delta, 0.0, 1.0))
	if is_on_floor():
		if can_control() and Input.is_action_just_pressed("jump"):
			velocity.y = JUMP_SPEED
	else:
		velocity.y -= gravity * delta
	move_and_slide()

	if global_position.y < -10.0:
		respawn(START_POS)

	# 몸 방향과 걷기 동작
	var flat := Vector2(velocity.x, velocity.z)
	if first_person:
		model.rotation.y = cam_yaw.rotation.y
	elif flat.length() > 0.3:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-velocity.x, -velocity.z), clampf(12.0 * delta, 0.0, 1.0))
	elif working and focused:
		var to := focused.global_position - global_position
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-to.x, -to.z), clampf(10.0 * delta, 0.0, 1.0))
	var amount := clampf(flat.length() / RUN_SPEED, 0.0, 1.0) * (1.4 if running else 1.0)
	_walk_phase += delta * (4.0 + flat.length() * 1.6) if (flat.length() > 0.2 or working) else 0.0
	_work_blend = move_toward(_work_blend, 1.0 if working else 0.0, delta * 6.0)
	Props.animate_person(model, _walk_phase, amount if is_on_floor() else 0.3, _work_blend)

	_update_work(delta)
	if not working:
		_update_focus()


func respawn(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO


## 앞쪽(카메라가 보는 방향)에 있는 가장 가까운 물건을 고름
func _update_focus() -> void:
	var fwd := -cam_yaw.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var best: Interactable = null
	var best_score := INF
	var nodes := get_tree().get_nodes_in_group("interactable")
	for n in nodes:
		var it := n as Interactable
		var to := it.global_position - global_position
		to.y = 0.0
		var d := to.length()
		if d > it.reach:
			continue
		var dot := fwd.dot(to / maxf(d, 0.001))
		if d > 1.3 and dot < 0.15:
			continue
		var score := d - dot * 1.5
		if score < best_score:
			best_score = score
			best = it
	focused = best
	for n in nodes:
		(n as Interactable).update_label(global_position, n == best)
	if hud:
		hud.set_prompt(best)


# ---------------------------------------------------------------- 작업(채집 등) 진행

func start_work(seconds: float, text: String, on_done: Callable) -> void:
	working = true
	_work_t = 0.0
	_work_total = seconds
	_work_cb = on_done
	velocity.x = 0.0
	velocity.z = 0.0
	if hud:
		hud.set_prompt(null)
		hud.show_work(text, 0.0)


func _update_work(delta: float) -> void:
	if not working:
		return
	_work_t += delta
	if hud:
		hud.show_work("", _work_t / _work_total)
	if _work_t >= _work_total:
		working = false
		if hud:
			hud.hide_work()
		if _work_cb.is_valid():
			_work_cb.call()
