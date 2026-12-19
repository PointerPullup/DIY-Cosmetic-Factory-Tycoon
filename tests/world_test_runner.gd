extends Node
## run_world_test.gd가 띄우는 실제 테스트 내용. (--script로 바로 실행하면 자동 로드(DB, Game)가
## 준비되기 전에 컴파일되어서, 이렇게 한 번 감싸서 불러옵니다.)

var failures := 0
var world


func check(cond: bool, what: String) -> void:
	if cond:
		print("  통과: ", what)
	else:
		failures += 1
		push_error("  실패: " + what)
		print("  실패: ", what)


func _ready() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _run() -> void:
	var Game = get_node("/root/Game")
	var DB = get_node("/root/DB")
	Game.delete_save()
	Game.new_game(4242)
	world = load("res://scenes/world.tscn").instantiate()
	get_tree().root.add_child(world)
	await _frames(10)
	var player = world.player
	var hud = world.hud

	print("1) 월드 구성")
	var gathers := 0
	var stations := {}
	for n in get_tree().get_nodes_in_group("interactable"):
		if n is GatherNode:
			gathers += 1
		elif n is Station:
			stations[n.kind + n.process_name] = true
	check(gathers >= 8, "채집 지점 %d곳" % gathers)
	var materials_in_world := {}
	for n in get_tree().get_nodes_in_group("interactable"):
		if n is GatherNode:
			materials_in_world[n.material_id] = true
	check(materials_in_world.size() == DB.materials.size(), "재료 %d종 모두 월드에 있음" % materials_in_world.size())
	for k in ["process압착", "process정제", "process건조·분쇄", "craft", "test", "sell", "merchant", "shop", "bed", "storage"]:
		check(stations.has(k), "설비 있음: " + k)

	print("2) 걷기")
	player.respawn(Vector3(0, 0.1, 10))
	await _frames(5)
	var start: Vector3 = player.global_position
	Input.action_press("move_forward")
	await _frames(40)
	Input.action_release("move_forward")
	check(player.global_position.z < start.z - 1.0, "W로 앞으로 걸어감 (%.1fm)" % (start.z - player.global_position.z))
	check(player.is_on_floor(), "땅 위에 서 있음")

	print("3) 채집")
	var node: GatherNode = null
	for n in get_tree().get_nodes_in_group("interactable"):
		if n is GatherNode and n.material_id == "mat_camellia_seed":
			node = n
			break
	player.respawn(node.global_position + Vector3(0, 0.1, 1.6))
	player.cam_yaw.rotation.y = 0.0
	await _frames(5)
	check(player.focused == node, "동백나무 앞에서 동백 씨앗이 선택됨")
	var before: float = Game.amount("mat_camellia_seed")
	var st: float = Game.stamina
	node.interact(player)
	check(player.working, "채집 동작 시작")
	await _frames(70)
	check(not player.working, "채집 동작 끝")
	check(Game.amount("mat_camellia_seed") == before + 100.0, "동백 씨앗 100g 얻음")
	check(Game.stamina < st, "체력 소모")
	check(node.charges == node.max_charges - 1, "채집 횟수 1 줄어듦")
	for i in node.max_charges:
		node.interact(player)
		await _frames(70)
	check(node.charges == 0, "다 캐면 0")
	check(not node.is_available(), "다 캔 지점은 사용 불가")

	print("4) 작업 창 (오류 없이 열리는지)")
	for kind in ["craft", "test", "sell", "merchant", "shop", "storage", "inventory", "dev", "sleep"]:
		hud.open_panel(kind)
		await _frames(2)
		check(hud.panel_kind() == kind and hud._modal_list.get_child_count() > 0, "창 열림: " + kind)
		hud.close_panel()
	for p in ["압착", "정제", "건조·분쇄"]:
		hud.open_panel("process", p)
		await _frames(2)
		check(hud._modal_list.get_child_count() > 0, "가공 창 열림: " + p)
		hud.close_panel()
	check(not hud.is_blocking(), "창을 닫으면 다시 움직일 수 있음")

	print("5) 가공 미니게임")
	check(Hud.minigame_bonus(0.5) == 0.10, "가운데 = +10%")
	check(Hud.minigame_bonus(0.6) == 0.05, "초록 = +5%")
	check(Hud.minigame_bonus(0.75) == 0.0, "노랑 = 0%")
	check(Hud.minigame_bonus(0.95) == -0.20, "빨강 = -20%")
	var oil_before: float = Game.amount("ing_camellia_oil")
	hud.start_minigame("rcp_camellia_oil")
	check(hud.is_blocking(), "미니게임 중에는 못 움직임")
	hud._mini_pos = 0.5
	hud._mini_hit()
	await get_tree().create_timer(1.2).timeout
	check(Game.amount("ing_camellia_oil") > oil_before, "동백유 생산 (%.1fg)" % (Game.amount("ing_camellia_oil") - oil_before))
	check(hud.panel_kind() == "process", "가공이 끝나면 설비 창이 다시 열림")
	hud.close_panel()

	print("6) 할 일 안내")
	var g: Dictionary = Guide.goal()
	check(g.has("text") and String(g["text"]) != "", "할 일: " + String(g.get("text", "")))
	await _frames(25)
	check(world.marker.visible or g.get("kind", "") == "", "목표 화살표 표시")

	print("7) 하루 마치기")
	var day: int = Game.day
	hud._do_sleep()
	check(hud.is_blocking(), "자는 동안 조작 막힘")
	await get_tree().create_timer(3.5).timeout
	check(Game.day == day + 1, "%d일차가 됨" % Game.day)
	check(node.charges == node.max_charges, "채집 지점이 다시 자람")
	check(Game.stamina == Game.max_stamina(), "체력 회복")
	check(not hud.is_blocking(), "아침에 다시 조작 가능")

	print("8) 시간과 체력")
	Game.stamina = Game.max_stamina()
	check(abs(world.hour() - 6.0) < 0.01, "체력 가득 = 오전 6시")
	Game.stamina = 0
	check(abs(world.hour() - 22.0) < 0.01, "체력 0 = 밤 10시")
	Game.stamina = Game.max_stamina()

	Game.delete_save()
	print("\n결과: ", "모두 통과" if failures == 0 else "%d개 실패" % failures)
	get_tree().quit(1 if failures > 0 else 0)
