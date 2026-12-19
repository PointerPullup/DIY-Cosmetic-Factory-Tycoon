class_name Villager
extends Node3D
## 벼룩시장 주변을 걸어 다니는 마을 사람 (장식). 판매가 있는 날은 판매대 앞에 들르기도 합니다.

var area := Rect2(-9, 16, 18, 10)   # x, z 범위
var stall_point := Vector3(-4.5, 0, 18.6)
var speed := 1.3
var model: Node3D
var _target := Vector3.ZERO
var _wait := 0.0
var _phase := 0.0
var _rng := RandomNumberGenerator.new()


func setup(seed_value: int, shirt: Color, hair: Color) -> Villager:
	_rng.seed = seed_value
	model = Props.person(shirt, Color(0.3, 0.3, 0.35), Color(0.95, 0.8, 0.68).darkened(_rng.randf_range(0.0, 0.25)), hair, false)
	speed = _rng.randf_range(1.0, 1.5)
	return self


func _ready() -> void:
	add_child(model)
	_pick_target()


func _pick_target() -> void:
	if _rng.randf() < 0.3:
		_target = stall_point + Vector3(_rng.randf_range(-1.2, 1.2), 0, _rng.randf_range(-0.3, 0.6))
	else:
		_target = Vector3(_rng.randf_range(area.position.x, area.end.x), 0, _rng.randf_range(area.position.y, area.end.y))


func _process(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		Props.animate_person(model, _phase, 0.0)
		if _wait <= 0.0:
			_pick_target()
		return
	var to := _target - position
	to.y = 0.0
	if to.length() < 0.2:
		_wait = _rng.randf_range(1.5, 5.0)
		return
	var step := to.normalized() * speed * delta
	position += step
	rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), clampf(6.0 * delta, 0.0, 1.0))
	_phase += delta * 6.0
	Props.animate_person(model, _phase, 0.45)
