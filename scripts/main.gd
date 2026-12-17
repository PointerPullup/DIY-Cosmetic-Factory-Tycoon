extends Control
## 회색 박스 화면: 그림 없이 버튼과 글자만으로 루프 한 바퀴를 확인하는 용도.

var top_label: Label
var tabs: TabContainer
var inv_label: RichTextLabel
var log_box: RichTextLabel
var tab_pages: Dictionary = {}
const TAB_NAMES := ["채집", "가공", "배합", "품질 시험", "판매", "설비 상점", "개발자"]


func _ready() -> void:
	_build_layout()
	Game.changed.connect(_refresh)
	Game.message.connect(_log)
	_log("공방에 오신 걸 환영해요. 동백 씨앗과 벌집을 모아 립밤부터 만들어 보세요.")
	_refresh()


func _build_layout() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	var bar := HBoxContainer.new()
	root.add_child(bar)
	top_label = Label.new()
	top_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_label.add_theme_font_size_override("font_size", 20)
	bar.add_child(top_label)
	var end_btn := Button.new()
	end_btn.text = "  하루 마치기 (자동 저장)  "
	end_btn.pressed.connect(func(): Game.end_day())
	bar.add_child(end_btn)

	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(split)

	tabs = TabContainer.new()
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.size_flags_stretch_ratio = 2.0
	split.add_child(tabs)
	for n in TAB_NAMES:
		var scroll := ScrollContainer.new()
		scroll.name = n
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(box)
		tabs.add_child(scroll)
		tab_pages[n] = box

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	inv_label = RichTextLabel.new()
	inv_label.bbcode_enabled = true
	inv_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(inv_label)
	log_box = RichTextLabel.new()
	log_box.scroll_following = true
	log_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(log_box)


func _log(text: String) -> void:
	log_box.append_text("[%d일] %s\n" % [Game.day, text])


func _clear(box: VBoxContainer) -> void:
	for ch in box.get_children():
		ch.queue_free()


func _row(box: VBoxContainer, text: String, btn_text: String = "", cb: Callable = Callable(), enabled: bool = true) -> void:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(l)
	if btn_text != "":
		var b := Button.new()
		b.text = btn_text
		b.disabled = not enabled
		b.pressed.connect(cb)
		h.add_child(b)
	box.add_child(h)


func _title(box: VBoxContainer, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 18)
	box.add_child(l)


func _refresh() -> void:
	top_label.text = "%d일차   골드 %s G   체력 %d / %d   오늘 판매 %d / %d개" % [
		Game.day, _fmt(Game.gold), Game.stamina, Game.max_stamina(),
		Game.sold_today, int(DB.c("flea_market_daily_units"))]
	_refresh_gather()
	_refresh_process()
	_refresh_craft()
	_refresh_test()
	_refresh_sell()
	_refresh_shop()
	_refresh_dev()
	_refresh_inventory()


func _fmt(v: float) -> String:
	if v >= 10000:
		return "%.1f만" % (v / 10000.0)
	return "%d" % v


func _refresh_gather() -> void:
	var box: VBoxContainer = tab_pages["채집"]
	_clear(box)
	_title(box, "공방 뒷숲   (채집 도구 %d단계, 채집 숙련도 Lv %d)" % [Game.equip_level["채집"], Game.skill_level("채집")])
	for id in DB.materials.keys():
		var m: Dictionary = DB.materials[id]
		_row(box, "%s  — 한 번에 100g, 체력 %d" % [m["name"], m["stamina"]], "채집", func(): Game.gather(id), Game.stamina >= m["stamina"])


func _refresh_process() -> void:
	var box: VBoxContainer = tab_pages["가공"]
	_clear(box)
	_title(box, "가공 (수율 = 기본 수율 × 숙련도 × 장비 × 재료 등급)")
	for id in DB.recipes.keys():
		var r: Dictionary = DB.recipes[id]
		var stacks := Game.stacks_of(r["input_id"])
		var g: int = stacks[0]["grade"] if not stacks.is_empty() else 1
		var y := Game.yield_rate(id, g)
		var txt := "%s %dg → %s 약 %.1fg  (수율 %.1f%%)   [%s Lv %d, 장비 %d단계]   보유 %dg" % [
			DB.item_name(r["input_id"]), r["input_g"], r["result_name"], r["input_g"] * y, y * 100.0,
			r["process"], Game.skill_level(r["process"]), Game.equip_level[r["process"]], Game.amount(r["input_id"])]
		_row(box, txt, "가공", func(): Game.process(id), Game.amount(r["input_id"]) >= r["input_g"])


func _refresh_craft() -> void:
	var box: VBoxContainer = tab_pages["배합"]
	_clear(box)
	_title(box, "할머니 노트의 기본 처방 (품질 B 상한, 항상 시험 통과)")
	for id in DB.products.keys():
		var p: Dictionary = DB.products[id]
		var parts: Array = []
		for item_id in p["ingredients"].keys():
			parts.append("%s %d/%dg" % [DB.item_name(item_id), Game.amount(item_id), p["ingredients"][item_id]])
		var txt := "%s %d개  ←  %s   + 용기 %dG%s" % [p["name"], p["units_per_batch"], ", ".join(parts),
			p["container_cost"] * p["units_per_batch"], "   (품질 시험 필요)" if p["needs_test"] else ""]
		_row(box, txt, "만들기", func(): Game.craft(id), Game.can_craft(id))


func _refresh_test() -> void:
	var box: VBoxContainer = tab_pages["품질 시험"]
	_clear(box)
	_title(box, "외부 기관 품질 시험 (슬롯 %d/%d)" % [Game.tests.size(), int(DB.c("test_slots"))])
	for id in DB.products.keys():
		var p: Dictionary = DB.products[id]
		if not p["needs_test"]:
			continue
		var stacks := Game.stacks_of("untested_" + id)
		if stacks.is_empty():
			continue
		var s: Dictionary = stacks[0]
		_row(box, "%s %d개 (%s등급) — 비용 %dG, 기간 %d일" % [p["name"], s["qty"], Game.PRODUCT_GRADE[s["grade"]],
			Game.test_cost(id), Game.test_days_for(s["grade"])], "시험 맡기기", func(): Game.send_to_test(id),
			Game.gold >= Game.test_cost(id) and Game.tests.size() < int(DB.c("test_slots")))
	_title(box, "진행 중")
	if Game.tests.is_empty():
		_row(box, "없음")
	for t in Game.tests:
		_row(box, "%s %d개 — %d일차에 결과" % [DB.products[t["product_id"]]["name"], t["units"], t["ready_day"]])


func _refresh_sell() -> void:
	var box: VBoxContainer = tab_pages["판매"]
	_clear(box)
	_title(box, "벼룩시장 노점")
	var any := false
	for id in DB.products.keys():
		var stacks := Game.stacks_of(id)
		if stacks.is_empty():
			continue
		any = true
		var g: int = stacks[0]["grade"]
		_row(box, "%s %s등급 — 개당 약 %dG, 보유 %d개" % [DB.products[id]["name"], Game.PRODUCT_GRADE[g],
			Game.sell_price(id, g), Game.amount(id)], "모두 팔기", func(): Game.sell_product(id, 99))
	if not any:
		_row(box, "팔 제품이 없어요.")
	_title(box, "원료 상인 (남는 재료를 싸게 처분)")
	for id in DB.materials.keys():
		if Game.amount(id) > 0:
			_row(box, "%s %dg — 100g당 %dG" % [DB.materials[id]["name"], Game.amount(id), DB.materials[id]["sell_price_per_100g"]],
				"모두 팔기", func(): Game.sell_material(id))


func _refresh_shop() -> void:
	var box: VBoxContainer = tab_pages["설비 상점"]
	_clear(box)
	_title(box, "설비 상점 (목표 금액까지 남은 돈을 보여 줌)")
	for id in DB.equipment_order:
		var e: Dictionary = DB.equipment[id]
		if Game.owned_equipment.has(id):
			_row(box, "✔ %s (보유)" % e["name"])
			continue
		var left: float = max(0.0, e["price"] - Game.gold)
		var need_prev: bool = Game.equip_level.get(e["target"], 1) != int(e["level"]) - 1
		var txt := "%s — %sG   %s" % [e["name"], _fmt(e["price"]),
			"(이전 단계 먼저)" if need_prev else ("구매 가능" if left == 0 else "%sG 더 필요" % _fmt(left))]
		_row(box, txt, "구매", func(): Game.buy_equipment(id), Game.can_buy(id))


func _refresh_dev() -> void:
	var box: VBoxContainer = tab_pages["개발자"]
	_clear(box)
	_title(box, "테스트용 메뉴 (출시 빌드에서는 숨김)")
	_row(box, "골드 +1,000", "실행", func(): Game.gold += 1000; Game.changed.emit())
	_row(box, "체력 가득", "실행", func(): Game.stamina = Game.max_stamina(); Game.changed.emit())
	_row(box, "7일 건너뛰기", "실행", func():
		for i in 7: Game.end_day())
	_row(box, "세이브·플레이 로그 지우고 처음부터", "실행", func(): Game.delete_save(); Game.new_game(); log_box.clear())
	_row(box, "플레이 로그 위치: " + ProjectSettings.globalize_path(Game.LOG_PATH))


func _refresh_inventory() -> void:
	var lines: Array = ["[b]창고[/b]"]
	var keys := Game.inventory.keys()
	keys.sort()
	for key in keys:
		var parts := String(key).split("@")
		var id := parts[0]
		var g := int(parts[1])
		var untested := id.begins_with("untested_")
		var base_id := id.trim_prefix("untested_")
		var is_product := DB.products.has(base_id)
		var grade_txt: String = Game.PRODUCT_GRADE[g] + "등급" if is_product else DB.GRADE_NAMES[g]
		var unit := "개" if is_product else "g"
		lines.append("%s%s (%s) %.1f%s" % [DB.item_name(base_id), " [시험 전]" if untested else "", grade_txt, Game.inventory[key], unit])
	lines.append("")
	lines.append("[b]숙련도[/b]  " + "  ".join(Game.PROCESSES.map(func(p): return "%s Lv%d" % [p, Game.skill_level(p)])))
	inv_label.text = "\n".join(lines)
