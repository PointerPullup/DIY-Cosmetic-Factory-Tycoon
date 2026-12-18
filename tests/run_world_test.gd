extends SceneTree
## 3D 월드 자동 테스트: godot --headless --path . --script res://tests/run_world_test.gd
## 월드를 띄워서 걷기, 채집, 가공, 작업 창, 하루 마치기가 오류 없이 도는지 확인합니다.
## 테스트 내용은 world_test_runner.gd에 있습니다.


func _initialize() -> void:
	var runner: Node = load("res://tests/world_test_runner.gd").new()
	root.add_child.call_deferred(runner)
