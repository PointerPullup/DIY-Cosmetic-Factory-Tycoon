class_name Station
extends Interactable
## 공방 설비와 마을 시설. E를 누르면 해당 작업 창이 열립니다.
## kind: process(가공), craft(배합), test(품질 시험), sell(판매대), merchant(원료 상인),
##       shop(설비 카탈로그), bed(침대), storage(창고)

const PROCESS_NAMES := {"압착": "압착기", "정제": "정제 도구", "건조·분쇄": "건조대·절구"}

var kind: String = ""
var process_name: String = ""
var look: Node3D


func setup(k: String, process: String = "") -> Station:
	kind = k
	process_name = process
	label_height = Props.label_height_for_station(k)
	reach = 2.6 if k in ["sell", "merchant", "craft"] else 2.3
	return self


func _ready() -> void:
	look = Props.station_look(kind, process_name)
	add_child(look)
	super._ready()
	Game.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	match kind:
		"process":
			var lv: int = Game.equip_level.get(process_name, 1)
			set_title("%s · %d단계" % [PROCESS_NAMES.get(process_name, process_name), lv])
			for m in look.get_meta("accents", []):
				(m as MeshInstance3D).material_override = Shapes.mat(Props.LEVEL_COLORS[clampi(lv, 1, 3) - 1], 0.5, 0.0 if lv == 1 else 0.6)
		"craft":
			var lv: int = Game.equip_level.get("배합", 1)
			set_title("배합 작업대 · %d단계" % lv)
			for m in look.get_meta("accents", []):
				(m as MeshInstance3D).material_override = Shapes.mat(Props.LEVEL_COLORS[clampi(lv, 1, 3) - 1], 0.5, 0.0 if lv == 1 else 0.6)
		"test":
			set_title("품질 시험 의뢰함 (%d/%d)" % [Game.tests.size(), int(DB.c("test_slots"))])
		"sell":
			set_title("벼룩시장 판매대 (오늘 %d/%d개)" % [Game.sold_today, int(DB.c("flea_market_daily_units"))])
		"merchant":
			set_title("원료 상인")
		"shop":
			set_title("설비 카탈로그")
		"bed":
			set_title("침대")
		"storage":
			set_title("창고")


func prompt_text() -> String:
	match kind:
		"process": return "%s 사용하기" % PROCESS_NAMES.get(process_name, process_name)
		"craft": return "할머니 노트를 펴고 배합하기"
		"test": return "품질 시험 맡기기 / 결과 보기"
		"sell": return "손님에게 제품 팔기"
		"merchant": return "남는 재료 팔기"
		"shop": return "설비 카탈로그 보기"
		"bed": return "잠자기 (하루 마치기 · 자동 저장)"
		"storage": return "창고 열기"
	return title


func interact(_player: Node) -> void:
	var h := hud()
	if h == null:
		return
	if kind == "bed":
		h.ask_sleep()
	else:
		h.open_panel(kind, process_name)
