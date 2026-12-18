class_name Guide
extends RefCounted
## 화면 왼쪽 위 "할 일" 안내. 저장할 필요 없이 지금 상태를 보고 다음에 할 일을 고릅니다.
## 돌려주는 값: {text, kind("gather"/"station"), id(재료 id 또는 설비 종류), process}


static func goal() -> Dictionary:
	if Game.stamina < 4.0:
		return {"text": "체력이 다 떨어졌어요. 공방 침대에서 하루를 마치세요.", "kind": "station", "id": "bed"}
	var units_left := int(DB.c("flea_market_daily_units")) - Game.sold_today
	for pid in DB.products:
		if Game.amount(pid) >= 1.0 and units_left > 0:
			return {"text": "%s이(가) 있어요. 남쪽 벼룩시장 판매대에서 팔아 보세요." % DB.products[pid]["name"], "kind": "station", "id": "sell"}
	for pid in DB.products:
		if Game.amount("untested_" + pid) >= 1.0 and Game.tests.size() < int(DB.c("test_slots")) and Game.gold >= Game.test_cost(pid):
			return {"text": "%s은(는) 품질 시험을 통과해야 팔 수 있어요. 공방 앞 의뢰함에 맡기세요." % DB.products[pid]["name"], "kind": "station", "id": "test"}
	for pid in DB.products:
		if Game.can_craft(pid):
			return {"text": "재료가 모였어요! 배합 작업대에서 %s을(를) 만드세요." % DB.products[pid]["name"], "kind": "station", "id": "craft"}
	if units_left <= 0:
		return {"text": "오늘 손님은 다 다녀갔어요. 재료를 모아 두고 침대에서 하루를 마치세요.", "kind": "station", "id": "bed"}
	var g := _chain("prd_lipbalm")
	if not g.is_empty():
		return g
	return {"text": "용기값이 부족해요. 남는 재료를 원료 상인에게 팔아 보세요.", "kind": "station", "id": "merchant"}


## 제품 하나를 만들기 위해 모자란 재료를 거꾸로 따라가며 다음 할 일을 찾음
static func _chain(product_id: String) -> Dictionary:
	var p: Dictionary = DB.products[product_id]
	for item_id in p["ingredients"]:
		var need: float = p["ingredients"][item_id]
		if Game.amount(item_id) >= need:
			continue
		if DB.materials.has(item_id):
			return _gather(item_id, "%s 만들 재료" % p["name"])
		for r in DB.recipes.values():
			if r["result_id"] != item_id:
				continue
			if Game.amount(r["input_id"]) >= r["input_g"]:
				return {"text": "%s에서 %s을(를) %s(으)로 가공하세요. (%s %.0f / %.0fg 필요)" % [
					Station.PROCESS_NAMES.get(r["process"], r["process"]), DB.item_name(r["input_id"]), r["result_name"],
					r["result_name"], Game.amount(item_id), need],
					"kind": "station", "id": "process", "process": r["process"]}
			return _gather(r["input_id"], "%s → %s" % [DB.item_name(r["input_id"]), r["result_name"]])
	return {}


static func _gather(material_id: String, why: String) -> Dictionary:
	return {"text": "북쪽 공방 뒷숲에서 %s을(를) 모으세요. (%s)" % [DB.materials[material_id]["name"], why],
		"kind": "gather", "id": material_id}
