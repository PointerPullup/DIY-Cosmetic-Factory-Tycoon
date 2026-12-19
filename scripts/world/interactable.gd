class_name Interactable
extends Node3D
## 플레이어가 다가가서 E로 쓰는 모든 것(채집 지점, 설비, 침대 등)의 공통 부분.

var title: String = ""
## 이 거리(m) 안에 들어와야 쓸 수 있음
var reach: float = 2.4
var label_height: float = 2.0
var _label: Label3D


func _ready() -> void:
	add_to_group("interactable")
	_label = Shapes.label(self, title, Vector3(0, label_height, 0), 40)
	_label.visible = false


func set_title(t: String) -> void:
	title = t
	if _label:
		_label.text = t


## 화면 아래 "[E] ..." 안내에 나오는 글
func prompt_text() -> String:
	return title


## false면 안내가 흐리게 나오고, 눌러도 이유만 알려 줌
func is_available() -> bool:
	return true


func interact(_player: Node) -> void:
	pass


## 매 프레임 플레이어가 부름: 가까우면 이름표를 보여 주고, 지금 고른 것은 강조
func update_label(player_pos: Vector3, focused: bool) -> void:
	if _label == null:
		return
	var d := global_position.distance_to(player_pos)
	_label.visible = d < 11.0
	if focused:
		_label.modulate = Color(1.0, 0.88, 0.45)
		_label.font_size = 52
	else:
		_label.modulate = Color(1, 1, 1, 0.95 if is_available() else 0.6)
		_label.font_size = 40


func hud() -> Node:
	return get_tree().get_first_node_in_group("hud")
