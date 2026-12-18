class_name Hud
extends CanvasLayer
## 3D 화면 위에 겹치는 화면(HUD): 상태 표시, "[E] ..." 안내, 작업 창, 가공 미니게임, 메뉴.
## 게임 규칙은 모두 Game(scripts/game.gd)에 있고, 여기서는 보여 주고 버튼만 연결합니다.

const PROCESS_STATIONS := ["압착", "정제", "건조·분쇄"]

var world: Node
var player: Node

var _theme: Theme
var _status_col: Control
var _root: Control
var _day_label: Label
var _gold_label: Label
var _sold_label: Label
var _stamina_bar: ProgressBar
var _stamina_label: Label
var _goal_label: Label
var _prompt_panel: PanelContainer
var _prompt_label: Label
var _work_panel: PanelContainer
var _work_label: Label
var _work_bar: ProgressBar
var _toasts: VBoxContainer
var _crosshair: Control

var _modal_wrap: CenterContainer
var _modal_title: Label
var _modal_sub: Label
var _modal_scroll: ScrollContainer
var _modal_list: VBoxContainer
var _modal_kind := ""
var _modal_arg := ""
var _opened_frame := -1

var _pause_wrap: CenterContainer

var _mini_wrap: CenterContainer
var _mini_title: Label
var _mini_hint: Label
var _mini_bar: Control
var _mini_active := false
var _mini_done := false
var _mini_t := 0.0
var _mini_speed := 0.8
var _mini_pos := 0.5
var _mini_recipe := ""

var _fade: ColorRect
var _banner: Label
var _sleeping := false
var _clock_t := 0.0


func _ready() -> void:
	add_to_group("hud")
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_theme = _make_theme()
	_root = Control.new()
	_root.theme = _theme
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_build_status()
	_build_bottom()
	_build_modal()
	_build_minigame()
	_build_pause()
	_build_fade()
	Game.changed.connect(_on_game_changed)
	Game.message.connect(toast)
	_refresh_status()
	_update_mouse()


# ================================================================ 모양(테마)

func _sb(bg: Color, radius: int = 12, margin: int = 12, border: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.content_margin_left = margin
	s.content_margin_right = margin
	s.content_margin_top = margin * 0.7
	s.content_margin_bottom = margin * 0.7
	if border.a > 0.0:
		s.border_color = border
		s.set_border_width_all(2)
	return s


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 18
	t.set_stylebox("panel", "PanelContainer", _sb(Color(0.14, 0.11, 0.17, 0.86), 14, 16, Color(1, 0.8, 0.88, 0.22)))
	t.set_stylebox("normal", "Button", _sb(Color(0.92, 0.5, 0.62), 10, 14))
	t.set_stylebox("hover", "Button", _sb(Color(0.98, 0.62, 0.72), 10, 14))
	t.set_stylebox("pressed", "Button", _sb(Color(0.78, 0.38, 0.5), 10, 14))
	t.set_stylebox("disabled", "Button", _sb(Color(0.4, 0.37, 0.42, 0.8), 10, 14))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", Color.WHITE)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.75, 0.72, 0.76))
	t.set_color("font_color", "Label", Color(0.97, 0.95, 0.98))
	t.set_stylebox("background", "ProgressBar", _sb(Color(0.05, 0.04, 0.06, 0.7), 6, 0))
	t.set_stylebox("fill", "ProgressBar", _sb(Color(0.55, 0.85, 0.5), 6, 0))
	return t


func _label(text: String, size: int = 18, color: Color = Color(0.97, 0.95, 0.98)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


# ================================================================ 상태 표시 (왼쪽 위)

func _build_status() -> void:
	var col := VBoxContainer.new()
	_status_col = col
	col.position = Vector2(16, 16)
	col.add_theme_constant_override("separation", 10)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(col)

	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	_day_label = _label("", 22, Color(1.0, 0.9, 0.6))
	v.add_child(_day_label)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	v.add_child(h)
	_gold_label = _label("", 19)
	h.add_child(_gold_label)
	_sold_label = _label("", 17, Color(0.85, 0.85, 0.92))
	h.add_child(_sold_label)
	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 8)
	v.add_child(sh)
	sh.add_child(_label("체력", 16, Color(0.85, 0.95, 0.85)))
	_stamina_bar = ProgressBar.new()
	_stamina_bar.custom_minimum_size = Vector2(200, 16)
	_stamina_bar.show_percentage = false
	_stamina_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sh.add_child(_stamina_bar)
	_stamina_label = _label("", 16)
	sh.add_child(_stamina_label)

	var goal := PanelContainer.new()
	goal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goal.add_theme_stylebox_override("panel", _sb(Color(0.2, 0.14, 0.22, 0.78), 12, 14, Color(1.0, 0.85, 0.5, 0.35)))
	col.add_child(goal)
	var gv := VBoxContainer.new()
	goal.add_child(gv)
	gv.add_child(_label("할 일", 15, Color(1.0, 0.85, 0.5)))
	_goal_label = _label("", 17)
	_goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal_label.custom_minimum_size = Vector2(340, 0)
	gv.add_child(_goal_label)


func _on_game_changed() -> void:
	_refresh_status()
	if _modal_wrap.visible and _modal_kind != "sleep":
		_rebuild_panel()


func _refresh_status() -> void:
	_day_label.text = "%d일차 · %s" % [Game.day, world.clock_text() if world else ""]
	_gold_label.text = "골드 %s G" % _fmt(Game.gold)
	_sold_label.text = "오늘 판매 %d / %d개" % [Game.sold_today, int(DB.c("flea_market_daily_units"))]
	_stamina_bar.max_value = Game.max_stamina()
	_stamina_bar.value = Game.stamina
	_stamina_label.text = "%d / %d" % [Game.stamina, Game.max_stamina()]
	var fill := _stamina_bar.get_theme_stylebox("fill") as StyleBoxFlat
	var ratio := Game.stamina / maxf(1.0, Game.max_stamina())
	var col := Color(0.55, 0.85, 0.5) if ratio > 0.35 else (Color(0.95, 0.75, 0.3) if ratio > 0.12 else Color(0.95, 0.4, 0.35))
	if fill.bg_color != col:
		_stamina_bar.add_theme_stylebox_override("fill", _sb(col, 6, 0))


func set_goal(text: String) -> void:
	_goal_label.text = text


static func _fmt(v: float) -> String:
	if v >= 10000:
		return "%.1f만" % (v / 10000.0)
	var s := "%d" % int(v)
	if s.length() > 3:
		s = s.substr(0, s.length() - 3) + "," + s.substr(s.length() - 3)
	return s


func _process(delta: float) -> void:
	_clock_t += delta
	if _clock_t > 0.25:
		_clock_t = 0.0
		if world:
			_day_label.text = "%d일차 · %s" % [Game.day, world.clock_text()]
	_status_col.visible = not (_modal_wrap.visible or _mini_active or _pause_wrap.visible)
	if _mini_active and not _mini_done:
		_mini_t += delta
		_mini_pos = pingpong(_mini_t * _mini_speed, 1.0)
		_mini_bar.queue_redraw()


# ================================================================ 아래쪽: 안내, 작업 막대, 알림

func _build_bottom() -> void:
	var bottom := VBoxContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.anchor_left = 0.0
	bottom.anchor_right = 1.0
	bottom.anchor_top = 1.0
	bottom.anchor_bottom = 1.0
	bottom.offset_top = -190
	bottom.offset_bottom = -70
	bottom.alignment = BoxContainer.ALIGNMENT_END
	_root.add_child(bottom)

	_work_panel = PanelContainer.new()
	_work_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_work_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_work_panel.visible = false
	bottom.add_child(_work_panel)
	var wv := VBoxContainer.new()
	_work_panel.add_child(wv)
	_work_label = _label("", 18)
	_work_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wv.add_child(_work_label)
	_work_bar = ProgressBar.new()
	_work_bar.custom_minimum_size = Vector2(280, 14)
	_work_bar.show_percentage = false
	_work_bar.max_value = 1.0
	_work_bar.add_theme_stylebox_override("fill", _sb(Color(1.0, 0.8, 0.4), 6, 0))
	wv.add_child(_work_bar)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.visible = false
	bottom.add_child(_prompt_panel)
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 12)
	_prompt_panel.add_child(ph)
	var key := PanelContainer.new()
	key.add_theme_stylebox_override("panel", _sb(Color(1.0, 0.88, 0.5), 6, 8))
	ph.add_child(key)
	key.add_child(_label("E", 18, Color(0.2, 0.12, 0.1)))
	_prompt_label = _label("", 19)
	ph.add_child(_prompt_label)

	_toasts = VBoxContainer.new()
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts.anchor_left = 1.0
	_toasts.anchor_right = 1.0
	_toasts.anchor_top = 1.0
	_toasts.anchor_bottom = 1.0
	_toasts.offset_left = -470
	_toasts.offset_right = -16
	_toasts.offset_top = -420
	_toasts.offset_bottom = -54
	_toasts.alignment = BoxContainer.ALIGNMENT_END
	_toasts.add_theme_constant_override("separation", 6)
	_root.add_child(_toasts)

	var help := _label("WASD 이동 · Shift 달리기 · Space 점프 · 마우스 시점 · 휠 거리 · E 사용 · Tab 가방 · V 1·3인칭 · Esc 메뉴 · F1 개발자", 14, Color(1, 1, 1, 0.75))
	help.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	help.add_theme_constant_override("outline_size", 4)
	help.anchor_top = 1.0
	help.anchor_bottom = 1.0
	help.offset_left = 16
	help.offset_top = -34
	help.offset_bottom = -10
	help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(help)

	_crosshair = Control.new()
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.visible = false
	_crosshair.draw.connect(func():
		_crosshair.draw_circle(Vector2.ZERO, 4.0, Color(0, 0, 0, 0.5))
		_crosshair.draw_circle(Vector2.ZERO, 2.5, Color(1, 1, 1, 0.9)))
	_root.add_child(_crosshair)


func set_prompt(it: Interactable) -> void:
	if it == null or is_blocking():
		_prompt_panel.visible = false
		return
	_prompt_panel.visible = true
	_prompt_label.text = it.prompt_text()
	_prompt_panel.modulate = Color(1, 1, 1, 1.0 if it.is_available() else 0.6)


func show_work(text: String, progress: float) -> void:
	_work_panel.visible = true
	if text != "":
		_work_label.text = text
	_work_bar.value = clampf(progress, 0.0, 1.0)


func hide_work() -> void:
	_work_panel.visible = false


func set_crosshair(on: bool) -> void:
	_crosshair.visible = on


func toast(text: String) -> void:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _sb(Color(0.12, 0.1, 0.15, 0.82), 10, 12))
	var l := _label(text, 16)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(420, 0)
	p.add_child(l)
	_toasts.add_child(p)
	while _toasts.get_child_count() > 6:
		var old := _toasts.get_child(0)
		_toasts.remove_child(old)
		old.queue_free()
	var tw := p.create_tween()
	tw.tween_interval(6.0)
	tw.tween_property(p, "modulate:a", 0.0, 0.8)
	tw.tween_callback(p.queue_free)


# ================================================================ 작업 창 (설비를 쓰면 열림)

func _build_modal() -> void:
	_modal_wrap = CenterContainer.new()
	_modal_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_wrap.visible = false
	_root.add_child(_modal_wrap)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(800, 540)
	_modal_wrap.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	_modal_title = _label("", 26, Color(1.0, 0.88, 0.6))
	_modal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_modal_title)
	var close := Button.new()
	close.text = "닫기 (E / Esc)"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(close_panel)
	head.add_child(close)
	_modal_sub = _label("", 16, Color(0.85, 0.83, 0.9))
	_modal_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_modal_sub)
	v.add_child(HSeparator.new())
	_modal_scroll = ScrollContainer.new()
	_modal_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_modal_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(_modal_scroll)
	_modal_list = VBoxContainer.new()
	_modal_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_list.add_theme_constant_override("separation", 6)
	_modal_scroll.add_child(_modal_list)


func open_panel(kind: String, arg: String = "") -> void:
	_modal_kind = kind
	_modal_arg = arg
	_opened_frame = Engine.get_process_frames()
	_modal_wrap.visible = true
	_modal_scroll.scroll_vertical = 0
	_rebuild_panel()
	set_prompt(null)
	_update_mouse()


func close_panel() -> void:
	_modal_wrap.visible = false
	_modal_kind = ""
	_update_mouse()


func panel_kind() -> String:
	return _modal_kind if _modal_wrap.visible else ""


func ask_sleep() -> void:
	open_panel("sleep")


func _rebuild_panel() -> void:
	var keep := _modal_scroll.scroll_vertical
	for c in _modal_list.get_children():
		_modal_list.remove_child(c)
		c.queue_free()
	match _modal_kind:
		"process": _panel_process(_modal_arg)
		"craft": _panel_craft()
		"test": _panel_test()
		"sell": _panel_sell()
		"merchant": _panel_merchant()
		"shop": _panel_shop()
		"storage", "inventory": _panel_inventory()
		"dev": _panel_dev()
		"sleep": _panel_sleep()
	_modal_scroll.set_deferred("scroll_vertical", keep)


func _section(text: String) -> void:
	var l := _label(text, 19, Color(1.0, 0.8, 0.55))
	_modal_list.add_child(l)


## 한 줄: 글 + 버튼들. buttons 원소는 [글자, 눌렀을 때 함수, 누를 수 있는지]
func _row(text: String, buttons: Array = [], dim: bool = false) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(Color(1, 1, 1, 0.06), 8, 10))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	var l := _label(text, 17, Color(0.97, 0.95, 0.98, 0.6 if dim else 1.0))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size = Vector2(300, 0)
	h.add_child(l)
	for b in buttons:
		var btn := Button.new()
		btn.text = b[0]
		btn.disabled = not b[2]
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.pressed.connect(b[1])
		h.add_child(btn)
	_modal_list.add_child(p)


func _stamina_text() -> String:
	return "체력 %d / %d · 골드 %s G" % [Game.stamina, Game.max_stamina(), _fmt(Game.gold)]


func _xp_text(process: String) -> String:
	var lv := Game.skill_level(process)
	var need := 10.0 * lv * (lv + 1)
	return "%s 숙련도 Lv %d (경험치 %d / %d)" % [process, lv, Game.skill_xp.get(process, 0.0), need]


func _panel_process(process: String) -> void:
	_modal_title.text = "%s · %d단계" % [Station.PROCESS_NAMES.get(process, process), Game.equip_level.get(process, 1)]
	_modal_sub.text = "%s · %s\n수율 = 기본 수율 × 숙련도 × 장비 × 재료 등급 × (1 + 미니게임 보너스). 바늘을 가운데에 맞추면 최대 +10%%, 크게 빗나가면 -20%%." % [_xp_text(process), _stamina_text()]
	var auto_bonus := 0.05 if Game.skill_level(process) >= 10 else 0.0
	var any := false
	for id in DB.recipes:
		var r: Dictionary = DB.recipes[id]
		if r["process"] != process:
			continue
		any = true
		var stacks := Game.stacks_of(r["input_id"])
		var g: int = stacks[0]["grade"] if not stacks.is_empty() else 1
		var y := Game.yield_rate(id, g)
		var have := Game.amount(r["input_id"])
		var ok: bool = have >= r["input_g"] and Game.stamina >= r["stamina"]
		var txt := "%s %dg → %s 약 %.1fg  (수율 %.1f%%)\n체력 %d · 보유 %s %dg%s" % [
			DB.item_name(r["input_id"]), r["input_g"], r["result_name"], r["input_g"] * y, y * 100.0,
			r["stamina"], DB.item_name(r["input_id"]), have, (" (%s)" % DB.GRADE_NAMES[g]) if have > 0 else ""]
		_row(txt, [
			["작업하기 (미니게임)", func(): start_minigame(id), ok],
			["바로 하기%s" % (" (+5%)" if auto_bonus > 0 else ""), func(): Game.process(id, auto_bonus), ok],
		], not ok)
	if not any:
		_row("이 설비로 하는 가공법이 아직 없어요.")
	_section("이 설비 다음 단계")
	_shop_rows(process)


func _panel_craft() -> void:
	_modal_title.text = "배합 작업대 · 할머니 노트"
	_modal_sub.text = "%s · %s\n할머니 노트의 기본 처방은 품질이 B등급까지 나와요. 물이 든 제품은 품질 시험을 통과해야 팔 수 있어요." % [_xp_text("배합"), _stamina_text()]
	for id in DB.products:
		var p: Dictionary = DB.products[id]
		var parts: Array = []
		for item_id in p["ingredients"]:
			var need: float = p["ingredients"][item_id]
			var have := Game.amount(item_id)
			parts.append("%s %s%d/%dg" % [DB.item_name(item_id), "" if have >= need else "부족 ", have, need])
		var cost: float = p["container_cost"] * p["units_per_batch"]
		var txt := "%s %d개 만들기   (기준가 %dG)\n%s · 용기 %dG · 체력 %d%s" % [p["name"], p["units_per_batch"], p["base_price"],
			", ".join(parts), cost, p["stamina"], "\n※ 판매 전 품질 시험 필요" if p["needs_test"] else ""]
		var ok: bool = Game.can_craft(id) and Game.stamina >= p["stamina"]
		_row(txt, [["만들기", func(): Game.craft(id), ok]], not ok)


func _panel_test() -> void:
	_modal_title.text = "품질 시험 의뢰함"
	_modal_sub.text = "외부 시험 기관이 안정성·미생물 시험을 해 줘요. 좋은 원료를 쓸수록 확인할 것이 많아 오래 걸려요.\n슬롯 %d / %d · %s" % [
		Game.tests.size(), int(DB.c("test_slots")), _stamina_text()]
	_section("맡길 수 있는 제품")
	var any := false
	for id in DB.products:
		var p: Dictionary = DB.products[id]
		if not p["needs_test"]:
			continue
		var stacks := Game.stacks_of("untested_" + id)
		if stacks.is_empty():
			continue
		any = true
		var s: Dictionary = stacks[0]
		var ok: bool = Game.gold >= Game.test_cost(id) and Game.tests.size() < int(DB.c("test_slots"))
		_row("%s %d개 (%s등급) — 비용 %dG, 기간 %d일" % [p["name"], s["qty"], Game.PRODUCT_GRADE[s["grade"]],
			Game.test_cost(id), Game.test_days_for(s["grade"])], [["시험 맡기기", func(): Game.send_to_test(id), ok]], not ok)
	if not any:
		_row("시험을 기다리는 제품이 없어요. 토너나 보습 크림을 만들면 여기로 가져오세요.", [], true)
	_section("진행 중")
	if Game.tests.is_empty():
		_row("없음", [], true)
	for t in Game.tests:
		_row("%s %d개 — %d일차 아침에 결과 (앞으로 %d일)" % [DB.products[t["product_id"]]["name"], t["units"], t["ready_day"], maxi(0, t["ready_day"] - Game.day)])


func _panel_sell() -> void:
	var cap := int(DB.c("flea_market_daily_units"))
	_modal_title.text = "벼룩시장 판매대"
	_modal_sub.text = "오늘 손님 %d명 남음 (하루 최대 %d개) · %s\n등급이 높을수록 비싸게 팔려요: D 0.6배 · C 0.8배 · B 1배 · A 1.3배 · S 1.8배" % [
		cap - Game.sold_today, cap, _stamina_text()]
	var any := false
	for id in DB.products:
		var stacks := Game.stacks_of(id)
		if stacks.is_empty():
			continue
		any = true
		var g: int = stacks[0]["grade"]
		var ok := Game.sold_today < cap
		_row("%s %s등급 — 개당 약 %dG · 보유 %d개" % [DB.products[id]["name"], Game.PRODUCT_GRADE[g], Game.sell_price(id, g), Game.amount(id)],
			[["1개 팔기", func(): Game.sell_product(id, 1), ok], ["모두 팔기", func(): Game.sell_product(id, 99), ok]], not ok)
	if not any:
		_row("팔 제품이 없어요. 배합 작업대에서 립밤부터 만들어 보세요.", [], true)
	var untested := false
	for id in DB.products:
		if Game.amount("untested_" + id) > 0:
			untested = true
	if untested:
		_row("품질 시험 전인 제품은 팔 수 없어요. 공방 앞 의뢰함에 맡기세요.", [], true)


func _panel_merchant() -> void:
	_modal_title.text = "원료 상인"
	_modal_sub.text = "남는 재료를 싸게 사 가요. 돈이 급할 때만 쓰세요. · %s" % _stamina_text()
	var any := false
	for id in DB.materials:
		var have := Game.amount(id)
		if have <= 0:
			continue
		any = true
		var price: float = DB.materials[id]["sell_price_per_100g"]
		_row("%s %dg — 100g당 %dG (모두 팔면 %dG)" % [DB.materials[id]["name"], have, price, price * have / 100.0],
			[["모두 팔기", func(): Game.sell_material(id), true]])
	if not any:
		_row("팔 재료가 없어요.", [], true)


func _shop_rows(target_filter: String = "") -> void:
	var shown := false
	for id in DB.equipment_order:
		var e: Dictionary = DB.equipment[id]
		if target_filter != "" and e["target"] != target_filter:
			continue
		shown = true
		if Game.owned_equipment.has(id):
			_row("✓ %s (보유)" % e["name"], [], true)
			continue
		var left: float = maxf(0.0, e["price"] - Game.gold)
		var need_prev: bool = Game.equip_level.get(e["target"], 1) != int(e["level"]) - 1
		var status := "이전 단계 먼저" if need_prev else ("살 수 있어요" if left == 0 else "%sG 더 필요" % _fmt(left))
		_row("%s — %sG   (%s)" % [e["name"], _fmt(e["price"]), status], [["구매", func(): Game.buy_equipment(id), Game.can_buy(id)]], not Game.can_buy(id))
	if not shown:
		_row("더 살 수 있는 설비가 없어요.", [], true)


func _panel_shop() -> void:
	_modal_title.text = "설비 카탈로그"
	_modal_sub.text = "장비 단계가 오르면 수율이 올라가요 (1단계 0.70 → 2단계 0.85 → 3단계 1.00). 이전 단계를 사야 다음 단계를 살 수 있어요. · %s" % _stamina_text()
	_shop_rows()


func _panel_inventory() -> void:
	_modal_title.text = "가방과 창고"
	_modal_sub.text = "%d일차 · %s · 오늘 번 돈 %dG, 쓴 돈 %dG" % [Game.day, _stamina_text(), Game.earned_today, Game.spent_today]
	var groups := {"재료": [], "원료 (가공품)": [], "제품": [], "시험 전 제품": []}
	var keys := Game.inventory.keys()
	keys.sort()
	for key in keys:
		var parts := String(key).split("@")
		var id := parts[0]
		var g := int(parts[1])
		var qty: float = Game.inventory[key]
		var base_id := id.trim_prefix("untested_")
		if id.begins_with("untested_"):
			groups["시험 전 제품"].append("%s %d개 (%s등급)" % [DB.item_name(base_id), qty, Game.PRODUCT_GRADE[g]])
		elif DB.products.has(id):
			groups["제품"].append("%s %d개 (%s등급)" % [DB.item_name(id), qty, Game.PRODUCT_GRADE[g]])
		elif DB.materials.has(id):
			groups["재료"].append("%s %dg (%s)" % [DB.item_name(id), qty, DB.GRADE_NAMES[g]])
		else:
			groups["원료 (가공품)"].append("%s %.1fg (%s)" % [DB.item_name(id), qty, DB.GRADE_NAMES[g]])
	for grp in groups:
		_section(grp)
		if groups[grp].is_empty():
			_row("없음", [], true)
		else:
			_row(" · ".join(groups[grp]))
	_section("숙련도")
	_row("\n".join(Game.PROCESSES.map(func(p): return _xp_text(p))))
	_section("설비 단계")
	var eq: Array = []
	for p in Game.PROCESSES:
		eq.append("%s %d단계" % [p, Game.equip_level.get(p, 1)])
	eq.append("공방 %s" % ("수리함 (체력 +20)" if Game.equip_level.get("공방", 1) >= 2 else "낡음"))
	_row(" · ".join(eq))


func _panel_sleep() -> void:
	_modal_title.text = "침대"
	_modal_sub.text = "하루를 마치면 체력이 다시 차고, 채집 지점이 다시 자라고, 품질 시험 결과가 도착해요. 진행은 자동 저장돼요."
	_row("오늘 번 돈 %dG · 쓴 돈 %dG · 판매 %d개" % [Game.earned_today, Game.spent_today, Game.sold_today])
	_row("하루를 마치고 잘까요?", [["잘래요", _do_sleep, true], ["아직이요", close_panel, true]])


func _panel_dev() -> void:
	_modal_title.text = "개발자 메뉴 (출시 빌드에서는 숨김)"
	_modal_sub.text = "플레이 로그 위치: " + ProjectSettings.globalize_path(Game.LOG_PATH)
	_row("골드 +1,000", [["실행", _dev_gold, true]])
	_row("체력 가득", [["실행", _dev_stamina, true]])
	_row("7일 건너뛰기", [["실행", _dev_skip, true]])
	_row("세이브·플레이 로그 지우고 처음부터", [["실행", _dev_reset, true]])
	_row("순간이동", [
		["공방", func(): world.teleport("workshop"), world != null],
		["뒷숲", func(): world.teleport("forest"), world != null],
		["벼룩시장", func(): world.teleport("market"), world != null]])


func _dev_gold() -> void:
	Game.gold += 1000
	Game.changed.emit()


func _dev_stamina() -> void:
	Game.stamina = Game.max_stamina()
	Game.changed.emit()


func _dev_skip() -> void:
	for i in 7:
		Game.end_day()
	if world:
		world.on_new_day()


func _dev_reset() -> void:
	Game.delete_save()
	Game.new_game()
	if world:
		world.reset_player()
	toast("처음부터 다시 시작해요.")


# ================================================================ 가공 미니게임

func _build_minigame() -> void:
	_mini_wrap = CenterContainer.new()
	_mini_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mini_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini_wrap.visible = false
	_root.add_child(_mini_wrap)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini_wrap.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	_mini_title = _label("", 22, Color(1.0, 0.88, 0.6))
	_mini_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_mini_title)
	_mini_bar = Control.new()
	_mini_bar.custom_minimum_size = Vector2(600, 46)
	_mini_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini_bar.draw.connect(_draw_minigame)
	v.add_child(_mini_bar)
	_mini_hint = _label("", 18)
	_mini_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_mini_hint)


func start_minigame(recipe_id: String) -> void:
	var r: Dictionary = DB.recipes[recipe_id]
	_mini_recipe = recipe_id
	_mini_speed = 0.55 + 0.2 * float(r["difficulty"])
	_mini_t = randf()
	_mini_done = false
	_mini_active = true
	_mini_title.text = "%s → %s  (온도·시간 맞추기)" % [DB.item_name(r["input_id"]), r["result_name"]]
	_mini_hint.text = "바늘이 가운데 초록색에 왔을 때 Space · E · 클릭!   (Esc 취소)"
	_modal_wrap.visible = false
	_mini_wrap.visible = true
	_update_mouse()


func _draw_minigame() -> void:
	var w := _mini_bar.size.x
	var h := _mini_bar.size.y
	_mini_bar.draw_rect(Rect2(0, 0, w, h), Color(0.78, 0.32, 0.35))
	_mini_bar.draw_rect(Rect2(w * 0.2, 0, w * 0.6, h), Color(0.95, 0.78, 0.35))
	_mini_bar.draw_rect(Rect2(w * 0.38, 0, w * 0.24, h), Color(0.5, 0.82, 0.45))
	_mini_bar.draw_rect(Rect2(w * 0.46, 0, w * 0.08, h), Color(0.35, 0.95, 0.6))
	_mini_bar.draw_rect(Rect2(0, 0, w, h), Color(1, 1, 1, 0.6), false, 2.0)
	var x := w * _mini_pos
	_mini_bar.draw_rect(Rect2(x - 3, -6, 6, h + 12), Color(1, 1, 1))
	_mini_bar.draw_rect(Rect2(x - 3, -6, 6, h + 12), Color(0.1, 0.1, 0.1), false, 1.5)


## 가운데에서 얼마나 떨어졌는지로 보너스 결정 (기획안 6장: 최대 +10%, 크게 틀리면 -20%)
static func minigame_bonus(pos: float) -> float:
	var d := absf(pos - 0.5)
	if d <= 0.04:
		return 0.10
	if d <= 0.12:
		return 0.05
	if d <= 0.30:
		return 0.0
	return -0.20


func _mini_hit() -> void:
	if _mini_done:
		return
	_mini_done = true
	var bonus := minigame_bonus(_mini_pos)
	var words := {0.10: "완벽해요! 수율 +10%", 0.05: "좋아요! 수율 +5%", 0.0: "무난해요. 보너스 없음", -0.20: "앗, 너무 뜨거웠어요... 수율 -20%"}
	_mini_hint.text = words.get(bonus, "")
	_mini_bar.queue_redraw()
	var recipe := _mini_recipe
	get_tree().create_timer(0.9).timeout.connect(func():
		_mini_active = false
		_mini_wrap.visible = false
		Game.process(recipe, bonus)
		open_panel("process", DB.recipes[recipe]["process"]))


func _cancel_minigame() -> void:
	_mini_active = false
	_mini_wrap.visible = false
	open_panel("process", DB.recipes[_mini_recipe]["process"])


# ================================================================ 일시 정지 메뉴

func _build_pause() -> void:
	_pause_wrap = CenterContainer.new()
	_pause_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_wrap.visible = false
	_root.add_child(_pause_wrap)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_wrap.add_child(dim)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	_pause_wrap.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	v.add_child(_label("일시 정지", 28, Color(1.0, 0.88, 0.6)))
	var help := _label("WASD 이동 · Shift 달리기 · Space 점프\n마우스 시점 · 휠 카메라 거리 · V 1인칭/3인칭\nE 채집·설비 사용 · Tab 가방 · F1 개발자 메뉴\n\n하루 흐름: 뒷숲에서 채집 → 공방에서 가공 → 배합 → (필요하면) 품질 시험 → 벼룩시장 판매 → 설비 구매 → 침대에서 하루 마치기(자동 저장)", 16)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(help)
	var sh := HBoxContainer.new()
	v.add_child(sh)
	sh.add_child(_label("마우스 감도", 16))
	var slider := HSlider.new()
	slider.min_value = 0.0008
	slider.max_value = 0.006
	slider.step = 0.0001
	slider.value = 0.0025
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.focus_mode = Control.FOCUS_NONE
	slider.value_changed.connect(func(val):
		if player: player.mouse_sensitivity = val)
	sh.add_child(slider)
	for b in [["계속하기", func(): _set_pause(false)],
			["1인칭 / 3인칭 바꾸기", func():
				if player: player.set_first_person(not player.first_person)],
			["게임 끄기 (오늘 진행은 저장 안 됨)", func(): get_tree().quit()]]:
		var btn := Button.new()
		btn.text = b[0]
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(b[1])
		v.add_child(btn)


func _set_pause(on: bool) -> void:
	_pause_wrap.visible = on
	get_tree().paused = on
	_update_mouse()


# ================================================================ 하루 마치기 (화면 어두워짐)

func _build_fade() -> void:
	_fade = ColorRect.new()
	_fade.color = Color(0.03, 0.02, 0.06, 0.0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_fade)
	_banner = _label("", 40, Color(1.0, 0.9, 0.65))
	_banner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.modulate.a = 0.0
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_banner)


func _do_sleep() -> void:
	close_panel()
	_sleeping = true
	_update_mouse()
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.7)
	tw.tween_callback(func():
		Game.end_day()
		if world: world.on_new_day()
		_banner.text = "%d일차 아침이 밝았어요" % Game.day)
	tw.tween_property(_banner, "modulate:a", 1.0, 0.4)
	tw.tween_interval(0.9)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.4)
	tw.parallel().tween_property(_fade, "color:a", 0.0, 0.7)
	tw.tween_callback(func():
		_sleeping = false
		_update_mouse())


# ================================================================ 입력 / 마우스

func is_blocking() -> bool:
	return _modal_wrap.visible or _pause_wrap.visible or _mini_active or _sleeping


func _update_mouse() -> void:
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if is_blocking() else Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	if _sleeping:
		return
	if event.is_action_pressed("pause"):
		if _mini_active:
			if not _mini_done:
				_cancel_minigame()
		elif _modal_wrap.visible:
			close_panel()
		else:
			_set_pause(not _pause_wrap.visible)
		get_viewport().set_input_as_handled()
		return
	if _pause_wrap.visible:
		return
	if _mini_active:
		var hit := event.is_action_pressed("interact") or event.is_action_pressed("jump")
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			hit = true
		if hit:
			_mini_hit()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("inventory"):
		if panel_kind() == "inventory":
			close_panel()
		else:
			open_panel("inventory")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("dev_menu"):
		if panel_kind() == "dev":
			close_panel()
		else:
			open_panel("dev")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and _modal_wrap.visible and Engine.get_process_frames() != _opened_frame:
		close_panel()
		get_viewport().set_input_as_handled()
