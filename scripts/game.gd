extends Node
## 게임 상태와 규칙. 화면(main.gd)과 분리해 두어 자동 테스트로도 돌릴 수 있습니다.

signal changed
signal message(text: String)
## 새 날이 시작될 때 (새 게임, 하루 마치기, 불러오기). 3D 월드의 채집 지점이 다시 자람.
signal day_started(day: int)

const SAVE_VERSION := 1
const SAVE_PATH := "user://save.json"
const LOG_PATH := "user://playlog.csv"
const PROCESSES := ["채집", "압착", "정제", "건조·분쇄", "배합"]

var day: int = 1
var gold: float = 0.0
var stamina: float = 0.0
var inventory: Dictionary = {}      # "item_id@grade" -> 수량(재료·원료는 g, 제품은 개)
var skill_xp: Dictionary = {}       # 공정 -> 누적 경험치
var equip_level: Dictionary = {}    # 공정 -> 장비 단계
var owned_equipment: Array = []
var tests: Array = []               # [{product_id, grade, units, ready_day}]
var sold_today: int = 0
var earned_today: float = 0.0
var spent_today: float = 0.0
var bought_today: Array = []
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	if not load_game():
		new_game()


func new_game(seed_value: int = 0) -> void:
	day = 1
	gold = 100.0
	inventory = {}
	tests = []
	owned_equipment = []
	skill_xp = {}
	equip_level = {}
	for p in PROCESSES:
		skill_xp[p] = 0.0
		equip_level[p] = 1
	equip_level["공방"] = 1
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	_start_day()
	day_started.emit(day)
	changed.emit()


# ---------- 공용 계산 ----------

func max_stamina() -> float:
	return DB.c("daily_stamina") + (20.0 if equip_level.get("공방", 1) >= 2 else 0.0)


func skill_level(process: String) -> int:
	# 레벨 L에 필요한 누적 경험치 = 10 * L * (L+1) / 2 * 2  (레벨이 오를수록 조금씩 더 필요)
	var xp: float = skill_xp.get(process, 0.0)
	var lv := 1
	while lv < int(DB.c("skill_max_level")) and xp >= 10.0 * lv * (lv + 1):
		lv += 1
	return lv


func f_skill(process: String) -> float:
	return DB.c("skill_base") + DB.c("skill_slope") * (float(skill_level(process)) / DB.c("skill_max_level"))


func f_equip(process: String) -> float:
	return DB.c("equip_%d" % equip_level.get(process, 1))


func f_grade(grade: int) -> float:
	return DB.c("grade_%d" % grade)


## 기획안 6장 수율 공식: min(B * f_S * f_E * f_Q * (1+m), 상한)
func yield_rate(recipe_id: String, grade: int, minigame_bonus: float = 0.0) -> float:
	var r: Dictionary = DB.recipes[recipe_id]
	var y: float = r["base_yield"] * f_skill(r["process"]) * f_equip(r["process"]) * f_grade(grade) * (1.0 + minigame_bonus)
	return min(y, DB.c("yield_cap"))


## 기획안 6장 품질 공식을 단순화: 재료 평균 등급 점수*0.6 + 숙련도(최대 20) + 장비(최대 20)
func quality_score(avg_grade: float, process: String) -> float:
	var grade_score := 20.0 + avg_grade * 16.0     # 일반 36 … 전설 100
	var skill_bonus: float = min(20.0, skill_level(process) * 0.4)
	var equip_bonus: float = (equip_level.get(process, 1) - 1) * 5.0
	return clamp(grade_score * 0.6 + skill_bonus + equip_bonus + 15.0, 0.0, 100.0)


func score_to_grade(score: float) -> int:
	if score >= 90: return 5
	if score >= 75: return 4
	if score >= 60: return 3
	if score >= 45: return 2
	return 1


const PRODUCT_GRADE := ["", "D", "C", "B", "A", "S"]
const PRODUCT_PRICE_MULT := [0.0, 0.6, 0.8, 1.0, 1.3, 1.8]


func amount(item_id: String) -> float:
	var total := 0.0
	for key in inventory.keys():
		if String(key).begins_with(item_id + "@"):
			total += inventory[key]
	return total


func stacks_of(item_id: String) -> Array:
	# 높은 등급부터
	var out: Array = []
	for g in range(5, 0, -1):
		var key := "%s@%d" % [item_id, g]
		if inventory.get(key, 0.0) > 0.0001:
			out.append({"grade": g, "qty": inventory[key]})
	return out


func _add(item_id: String, grade: int, qty: float) -> void:
	var key := "%s@%d" % [item_id, grade]
	inventory[key] = inventory.get(key, 0.0) + qty


## 높은 등급부터 qty만큼 꺼내고, 꺼낸 것의 평균 등급을 돌려줌
func _take(item_id: String, qty: float) -> float:
	var left := qty
	var weighted := 0.0
	for s in stacks_of(item_id):
		var use: float = min(left, s["qty"])
		var key := "%s@%d" % [item_id, s["grade"]]
		inventory[key] -= use
		if inventory[key] <= 0.0001:
			inventory.erase(key)
		weighted += use * s["grade"]
		left -= use
		if left <= 0.0001:
			break
	return weighted / qty


func _gain_xp(process: String, difficulty: float) -> void:
	var lv := skill_level(process)
	var gain: float = 8.0 * (1.0 + max(0.0, difficulty * 3.0 - lv) * 0.2)
	if lv > difficulty * 3.0 + 10.0:
		gain *= 0.3   # 너무 쉬운 작업은 경험치가 적음
	skill_xp[process] = skill_xp.get(process, 0.0) + gain


func _use_stamina(cost: float) -> bool:
	if stamina < cost:
		message.emit("체력이 부족해요. 하루를 마치세요.")
		return false
	stamina -= cost
	return true


# ---------- 플레이어 행동 ----------

func gather(material_id: String) -> bool:
	var m: Dictionary = DB.materials[material_id]
	if not _use_stamina(m["stamina"]):
		return false
	var tool_lv: int = equip_level.get("채집", 1)
	var weights: Array = [[70, 25, 5], [40, 45, 15], [15, 50, 35]][clamp(tool_lv, 1, 3) - 1]
	var roll := rng.randi_range(1, 100) + skill_level("채집")
	var grade := 1
	if roll > weights[0] + weights[1]:
		grade = 3
	elif roll > weights[0]:
		grade = 2
	var qty := 100.0
	_add(material_id, grade, qty)
	_gain_xp("채집", 1)
	message.emit("%s %dg 채집 (%s)" % [m["name"], qty, DB.GRADE_NAMES[grade]])
	changed.emit()
	return true


func process(recipe_id: String, minigame_bonus: float = 0.0) -> bool:
	var r: Dictionary = DB.recipes[recipe_id]
	var input_id: String = r["input_id"]
	var need: float = r["input_g"]
	if amount(input_id) < need:
		message.emit("%s이(가) %dg 필요해요." % [DB.item_name(input_id), need])
		return false
	if not _use_stamina(r["stamina"]):
		return false
	var avg := _take(input_id, need)
	var grade_in := int(round(avg))
	var y := yield_rate(recipe_id, grade_in, minigame_bonus)
	var out_qty := need * y
	var q := score_to_grade(quality_score(avg, r["process"]))
	_add(r["result_id"], q, out_qty)
	_gain_xp(r["process"], r["difficulty"])
	message.emit("%s %.1fg 생산 (수율 %.1f%%, %s)" % [r["result_name"], out_qty, y * 100.0, DB.GRADE_NAMES[q]])
	changed.emit()
	return true


func can_craft(product_id: String) -> bool:
	var p: Dictionary = DB.products[product_id]
	for item_id in p["ingredients"].keys():
		if amount(item_id) < p["ingredients"][item_id]:
			return false
	return gold >= p["container_cost"] * p["units_per_batch"]


## 할머니 노트의 기본 처방으로 한 배치 생산
func craft(product_id: String) -> bool:
	var p: Dictionary = DB.products[product_id]
	if not can_craft(product_id):
		message.emit("%s 재료나 용기값이 부족해요." % p["name"])
		return false
	if not _use_stamina(p["stamina"]):
		return false
	var total := 0.0
	var weighted := 0.0
	for item_id in p["ingredients"].keys():
		var g: float = p["ingredients"][item_id]
		weighted += _take(item_id, g) * g
		total += g
	var container: float = p["container_cost"] * p["units_per_batch"]
	gold -= container
	spent_today += container
	var score := quality_score(weighted / total, "배합")
	var grade: int = min(score_to_grade(score), 3)   # 기본 처방은 B가 상한 (기획안 7장)
	var units: int = int(p["units_per_batch"])
	_gain_xp("배합", 1)
	if p["needs_test"]:
		_add("untested_" + product_id, grade, units)
		message.emit("%s %d개 완성 (%s등급). 판매하려면 품질 시험이 필요해요." % [p["name"], units, PRODUCT_GRADE[grade]])
	else:
		_add(product_id, grade, units)
		message.emit("%s %d개 완성 (%s등급)" % [p["name"], units, PRODUCT_GRADE[grade]])
	changed.emit()
	return true


func test_days_for(avg_grade: int) -> int:
	return int(DB.c("test_days_%d" % clamp(avg_grade, 1, 5)))


func test_cost(product_id: String) -> float:
	return DB.products[product_id]["base_price"] * DB.c("test_cost_mult")


func send_to_test(product_id: String) -> bool:
	var key_id := "untested_" + product_id
	var stacks := stacks_of(key_id)
	if stacks.is_empty():
		return false
	if tests.size() >= int(DB.c("test_slots")):
		message.emit("시험 슬롯이 모두 차 있어요.")
		return false
	var cost := test_cost(product_id)
	if gold < cost:
		message.emit("시험 비용 %dG가 부족해요." % cost)
		return false
	var s: Dictionary = stacks[0]
	inventory.erase("%s@%d" % [key_id, s["grade"]])
	gold -= cost
	spent_today += cost
	# 기획안 8장: 원료 평균 등급이 높을수록 오래 걸림. 프로토타입은 제품 등급으로 대신 계산.
	var days := test_days_for(s["grade"])
	tests.append({"product_id": product_id, "grade": s["grade"], "units": s["qty"], "ready_day": day + days})
	message.emit("%s 품질 시험 의뢰 (%dG, %d일 뒤 결과)" % [DB.products[product_id]["name"], cost, days])
	changed.emit()
	return true


func sell_price(product_id: String, grade: int) -> float:
	return DB.products[product_id]["base_price"] * PRODUCT_PRICE_MULT[grade]


func sell_product(product_id: String, count: int = 1) -> int:
	var sold := 0
	for i in count:
		if sold_today >= int(DB.c("flea_market_daily_units")):
			message.emit("오늘 벼룩시장 손님이 모두 다녀갔어요.")
			break
		var stacks := stacks_of(product_id)
		if stacks.is_empty():
			break
		var g: int = stacks[0]["grade"]
		_take(product_id, 1)
		var price := sell_price(product_id, g) * rng.randf_range(0.9, 1.1)
		gold += price
		earned_today += price
		sold_today += 1
		sold += 1
	if sold > 0:
		message.emit("%s %d개 판매" % [DB.products[product_id]["name"], sold])
		changed.emit()
	return sold


func sell_material(material_id: String) -> float:
	var qty := amount(material_id)
	if qty <= 0:
		return 0.0
	_take(material_id, qty)
	var price: float = DB.materials[material_id]["sell_price_per_100g"] * qty / 100.0
	gold += price
	earned_today += price
	message.emit("%s %dg 상인에게 판매 (+%dG)" % [DB.materials[material_id]["name"], qty, price])
	changed.emit()
	return price


func can_buy(eq_id: String) -> bool:
	var e: Dictionary = DB.equipment[eq_id]
	if owned_equipment.has(eq_id):
		return false
	if equip_level.get(e["target"], 1) != int(e["level"]) - 1:
		return false   # 이전 단계를 먼저 사야 함
	return gold >= e["price"]


func buy_equipment(eq_id: String) -> bool:
	if not can_buy(eq_id):
		message.emit("살 수 없어요 (돈 부족 또는 이전 단계 필요).")
		return false
	var e: Dictionary = DB.equipment[eq_id]
	gold -= e["price"]
	spent_today += e["price"]
	owned_equipment.append(eq_id)
	equip_level[e["target"]] = int(e["level"])
	bought_today.append(e["name"])
	message.emit("%s 구매!" % e["name"])
	changed.emit()
	return true


func end_day() -> void:
	_write_play_log()
	day += 1
	var still: Array = []
	for t in tests:
		if t["ready_day"] <= day:
			_add(t["product_id"], t["grade"], t["units"])
			message.emit("품질 시험 통과: %s %d개 판매 가능" % [DB.products[t["product_id"]]["name"], t["units"]])
		else:
			still.append(t)
	tests = still
	_start_day()
	save_game()
	day_started.emit(day)
	changed.emit()


func _start_day() -> void:
	stamina = max_stamina()
	sold_today = 0
	earned_today = 0.0
	spent_today = 0.0
	bought_today = []


# ---------- 저장·기록 ----------

func save_game() -> void:
	var data := {
		"version": SAVE_VERSION, "day": day, "gold": gold, "inventory": inventory,
		"skill_xp": skill_xp, "equip_level": equip_level, "owned_equipment": owned_equipment,
		"tests": tests,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "\t"))


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(parsed) != TYPE_DICTIONARY or int(parsed.get("version", 0)) != SAVE_VERSION:
		return false
	day = int(parsed["day"])
	gold = float(parsed["gold"])
	inventory = parsed["inventory"]
	skill_xp = parsed["skill_xp"]
	equip_level = {}
	for k in parsed["equip_level"].keys():
		equip_level[k] = int(parsed["equip_level"][k])
	owned_equipment = parsed["owned_equipment"]
	tests = []
	for t in parsed["tests"]:
		tests.append({"product_id": t["product_id"], "grade": int(t["grade"]), "units": float(t["units"]), "ready_day": int(t["ready_day"])})
	rng.randomize()
	_start_day()
	return true


func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	if FileAccess.file_exists(LOG_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LOG_PATH))


## 하루가 끝날 때 한 줄씩 기록. 밸런스 시트와 비교하는 데 씀 (파이프라인 문서 '6개월 진행 밸런스 검증')
func _write_play_log() -> void:
	var is_new := not FileAccess.file_exists(LOG_PATH)
	var f: FileAccess
	if is_new:
		f = FileAccess.open(LOG_PATH, FileAccess.WRITE)
		f.store_line("day,gold_end,earned,spent,bought,press_lv,refine_lv,dry_lv,blend_lv")
	else:
		f = FileAccess.open(LOG_PATH, FileAccess.READ_WRITE)
		f.seek_end()
	f.store_line("%d,%.0f,%.0f,%.0f,%s,%d,%d,%d,%d" % [day, gold, earned_today, spent_today,
		"|".join(bought_today), skill_level("압착"), skill_level("정제"), skill_level("건조·분쇄"), skill_level("배합")])
