extends Node
## 게임 데이터(CSV)를 읽어 두는 곳. 숫자를 바꾸려면 data/ 폴더의 CSV만 고치면 됩니다.

var materials: Dictionary = {}    # id -> {name, method, region, sell_price_per_100g, stamina}
var recipes: Dictionary = {}      # id -> {...}
var products: Dictionary = {}     # id -> {..., ingredients: {item_id: grams}}
var equipment: Dictionary = {}    # id -> {...}
var equipment_order: Array = []   # CSV 순서 유지
var coef: Dictionary = {}         # key -> float

const GRADE_NAMES := ["", "일반", "양호", "우수", "최상", "전설"]


func _ready() -> void:
	load_all()


func load_all() -> void:
	materials = _load_table("res://data/materials.csv")
	recipes = _load_table("res://data/recipes.csv")
	products = _load_table("res://data/products.csv")
	equipment = _load_table("res://data/equipment.csv")
	equipment_order = _load_ids("res://data/equipment.csv")
	for p in products.values():
		var parsed := {}
		for part in String(p["ingredients"]).split(";", false):
			var kv := part.split(":")
			parsed[kv[0]] = float(kv[1])
		p["ingredients"] = parsed
		p["needs_test"] = String(p["needs_test"]).to_lower() == "true"
	var raw := _load_table("res://data/coefficients.csv", "key")
	for k in raw.keys():
		coef[k] = float(raw[k]["value"])


func c(key: String) -> float:
	assert(coef.has(key), "coefficients.csv에 없는 키: " + key)
	return coef[key]


func item_name(item_id: String) -> String:
	if materials.has(item_id):
		return materials[item_id]["name"]
	for r in recipes.values():
		if r["result_id"] == item_id:
			return r["result_name"]
	if products.has(item_id):
		return products[item_id]["name"]
	return item_id


func _read_rows(path: String) -> Array:
	var f := FileAccess.open(path, FileAccess.READ)
	assert(f != null, "데이터 파일을 열 수 없음: " + path)
	var header: PackedStringArray = f.get_csv_line()
	var rows: Array = []
	while not f.eof_reached():
		var line: PackedStringArray = f.get_csv_line()
		if line.size() < header.size() or line[0].strip_edges() == "":
			continue
		var row := {}
		for i in header.size():
			var v: String = line[i].strip_edges()
			row[header[i]] = float(v) if v.is_valid_float() else v
		rows.append(row)
	return rows


func _load_table(path: String, key_col: String = "id") -> Dictionary:
	var out := {}
	for row in _read_rows(path):
		out[String(row[key_col])] = row
	return out


func _load_ids(path: String) -> Array:
	var ids: Array = []
	for row in _read_rows(path):
		ids.append(String(row["id"]))
	return ids
