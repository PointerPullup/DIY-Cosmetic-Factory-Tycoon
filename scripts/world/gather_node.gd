class_name GatherNode
extends Interactable
## 공방 뒷숲의 채집 지점. 하루에 캘 수 있는 횟수가 정해져 있고, 다음 날 아침에 다시 자랍니다.

const WORK_SECONDS := 0.9

var material_id: String = ""
var max_charges: int = 3
var charges: int = 3
var look: Node3D
var _yield: Node3D
var _bees: Node3D
var _seed: int = 1


func setup(id: String, charges_per_day: int = 3, seed_value: int = 1) -> GatherNode:
	material_id = id
	max_charges = charges_per_day
	charges = charges_per_day
	_seed = seed_value
	title = DB.materials[id]["name"]
	reach = Props.reach_for_material(id)
	label_height = Props.label_height_for_material(id)
	return self


func _ready() -> void:
	look = Props.material_look(material_id, _seed)
	add_child(look)
	_yield = look.get_node_or_null("Yield")
	_bees = look.get_node_or_null("Bees")
	super._ready()
	Game.day_started.connect(_on_day_started)
	_refresh_look()


func _process(delta: float) -> void:
	if _bees:
		_bees.rotate_y(delta * 1.7)
		_bees.position.y = 1.1 + sin(Time.get_ticks_msec() * 0.003) * 0.08


func _on_day_started(_day: int) -> void:
	charges = max_charges
	_refresh_look()


func _refresh_look() -> void:
	if _yield == null:
		return
	_yield.visible = charges > 0
	_yield.scale = Vector3.ONE * lerpf(0.45, 1.0, float(charges) / float(max_charges))


func verb() -> String:
	if material_id == "mat_spring_water":
		return "물 뜨기"
	return String(DB.materials[material_id]["method"])


func stamina_cost() -> float:
	return float(DB.materials[material_id]["stamina"])


func is_available() -> bool:
	return charges > 0 and Game.stamina >= stamina_cost()


func prompt_text() -> String:
	if charges <= 0:
		return "%s — 오늘은 다 캤어요. 내일 다시 자라요" % title
	return "%s %s  ·  100g  ·  체력 %d  ·  오늘 %d번 남음" % [title, verb(), stamina_cost(), charges]


func interact(player: Node) -> void:
	if charges <= 0:
		hud().toast("%s은(는) 내일 아침에 다시 자라요." % title)
		return
	if Game.stamina < stamina_cost():
		hud().toast("체력이 부족해요. 공방 침대에서 하루를 마치세요.")
		return
	player.start_work(WORK_SECONDS, "%s %s 중..." % [title, verb()], _finish)


func _finish() -> void:
	if charges > 0 and Game.gather(material_id):
		charges -= 1
		_refresh_look()
