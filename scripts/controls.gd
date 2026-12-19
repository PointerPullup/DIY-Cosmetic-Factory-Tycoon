extends Node
## 키 설정. 자판 배열(한글 입력기 포함)과 상관없이 자판 위치로 인식합니다.
## 키를 바꾸고 싶으면 아래 표만 고치면 됩니다.

const KEYS := {
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"sprint": [KEY_SHIFT],
	"jump": [KEY_SPACE],
	"interact": [KEY_E, KEY_F],
	"inventory": [KEY_TAB, KEY_I],
	"toggle_view": [KEY_V],
	"pause": [KEY_ESCAPE],
	"dev_menu": [KEY_F1],
}


func _enter_tree() -> void:
	register()


static func register() -> void:
	for action in KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k in KEYS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
