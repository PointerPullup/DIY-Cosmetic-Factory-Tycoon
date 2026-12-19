extends SceneTree
## 머리 없는(headless) 자동 테스트: godot --headless --script res://tests/run_tests.gd
## 단순한 "봇"이 15일 동안 정해진 순서로 플레이하고, 규칙이 기대대로 동작하는지 확인합니다.

var failures := 0


func check(cond: bool, what: String) -> void:
	if cond:
		print("  통과: ", what)
	else:
		failures += 1
		push_error("  실패: " + what)
		print("  실패: ", what)


func _initialize() -> void:
	# 오토로드가 준비된 뒤 실행
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var DB = root.get_node("DB")
	var Game = root.get_node("Game")
	Game.delete_save()
	Game.new_game(12345)

	print("1) 데이터 읽기")
	check(DB.materials.size() == 8, "재료 8종")
	check(DB.recipes.size() == 6, "가공 레시피 6종")
	check(DB.products.size() == 3, "제품 3종")
	check(DB.equipment.size() >= 6, "설비 목록")

	print("2) 수율 공식이 기획안 6장 예시와 같은지")
	Game.skill_xp["압착"] = 10.0 * 4 * 5   # Lv 5
	check(Game.skill_level("압착") == 5, "숙련도 Lv5")
	var y: float = Game.yield_rate("rcp_camellia_oil", 1)
	check(abs(y - 0.14336) < 0.0005, "시작 직후 동백유 수율 약 14%% (%.2f%%)" % (y * 100))
	Game.skill_xp["압착"] = 10.0 * 24 * 25
	Game.equip_level["압착"] = 3
	y = Game.yield_rate("rcp_camellia_oil", 3, 0.05)
	check(abs(y - 0.336) < 0.0005, "중반 동백유 수율 약 34%% (%.2f%%)" % (y * 100))
	Game.new_game(12345)

	print("3) 15일 자동 플레이 (봇)")
	var log_lines: Array = []
	for d in 15:
		_bot_day(Game)
		log_lines.append("  %2d일: 골드 %6.0f  압착 Lv%d  장비 %s" % [Game.day, Game.gold, Game.skill_level("압착"), str(Game.owned_equipment)])
		Game.end_day()
	for l in log_lines:
		print(l)
	check(Game.day == 16, "16일차 도달")
	check(Game.owned_equipment.size() >= 1, "15일 안에 설비 1개 이상 구매")
	check(Game.skill_level("압착") > 1, "압착 숙련도 상승")

	print("4) 저장·불러오기")
	var gold_before: float = Game.gold
	var day_before: int = Game.day
	Game.save_game()
	Game.gold = 0
	check(Game.load_game(), "세이브 파일 읽기")
	check(abs(Game.gold - gold_before) < 0.01 and Game.day == day_before, "골드·날짜 복원")
	check(FileAccess.file_exists(Game.LOG_PATH), "플레이 로그 파일 생성")

	print("5) 품질 시험 흐름")
	Game.gold = 5000
	Game.inventory["ing_chamomile_water@2"] = 200.0
	Game.inventory["ing_honey_extract@2"] = 50.0
	Game.inventory["mat_spring_water@1"] = 300.0
	Game.stamina = 100
	check(Game.craft("prd_toner"), "토너 만들기")
	check(Game.amount("prd_toner") == 0 and Game.amount("untested_prd_toner") == 4, "시험 전에는 판매 불가")
	check(Game.send_to_test("prd_toner"), "시험 의뢰")
	var waited := 0
	while Game.amount("prd_toner") == 0 and waited < 10:
		Game.end_day()
		waited += 1
	check(Game.amount("prd_toner") == 4, "시험 통과 후 판매 가능 (%d일 대기)" % waited)

	Game.delete_save()
	print("\n결과: ", "모두 통과" if failures == 0 else "%d개 실패" % failures)
	quit(1 if failures > 0 else 0)


## 단순 봇: 립밤 재료를 모아 만들고 팔고, 살 수 있는 설비는 산다.
func _bot_day(Game) -> void:
	var guard := 0
	while Game.stamina >= 6 and guard < 40:
		guard += 1
		if Game.can_craft("prd_lipbalm"):
			if Game.stamina < 8: break
			Game.craft("prd_lipbalm")
		elif Game.amount("ing_camellia_oil") < 30 and Game.amount("mat_camellia_seed") >= 100:
			Game.process("rcp_camellia_oil")
		elif Game.amount("ing_beeswax") < 10 and Game.amount("mat_honeycomb") >= 100:
			Game.process("rcp_beeswax")
		elif Game.amount("ing_beeswax") < 10:
			if Game.stamina < 12: break
			Game.gather("mat_honeycomb")
		else:
			if Game.stamina < 10: break
			Game.gather("mat_camellia_seed")
	Game.sell_product("prd_lipbalm", 99)
	for id in DB_ids(Game):
		if Game.can_buy(id):
			Game.buy_equipment(id)


func DB_ids(_g) -> Array:
	return root.get_node("DB").equipment_order
