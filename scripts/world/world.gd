extends Node3D
## 3D 월드: 가운데 공방, 북쪽 "공방 뒷숲"(채집), 남쪽 "벼룩시장"(판매).
## 모든 모형은 기본 도형으로 코드에서 만듭니다 (외부 에셋 없음).
## 하루의 시간은 체력과 연결됩니다: 체력을 다 쓰면 해가 지고, 침대에서 자면 다음 날 아침.

const WORKSHOP_RECT := Rect2(-6.2, -5.2, 12.4, 10.4)   # x, z (지붕을 숨길 실내 범위)
const BED_WAKE_POS := Vector3(2.8, 0.1, 2.6)
const PLACES := {
	"workshop": Vector3(0, 0.1, 8.5),
	"forest": Vector3(0, 0.1, -12),
	"market": Vector3(0, 0.1, 17),
}

## 채집 지점: [재료 id, 위치, 하루 채집 횟수]
const GATHER_SPOTS := [
	["mat_lavender", Vector3(-14, 0, -14), 3], ["mat_lavender", Vector3(-17.5, 0, -17), 3], ["mat_lavender", Vector3(-12.5, 0, -19), 3],
	["mat_chamomile", Vector3(-6, 0, -15), 3], ["mat_chamomile", Vector3(-8.5, 0, -19.5), 3], ["mat_chamomile", Vector3(-4, 0, -21), 3],
	["mat_camellia_seed", Vector3(8, 0, -14), 3], ["mat_camellia_seed", Vector3(13, 0, -16.5), 3], ["mat_camellia_seed", Vector3(9, 0, -20), 3],
	["mat_honeycomb", Vector3(19, 0, -22), 3], ["mat_honeycomb", Vector3(22, 0, -25.5), 3],
	["mat_clay", Vector3(-24, 0, -28), 3], ["mat_clay", Vector3(-20, 0, -31.5), 3],
	["mat_aloe", Vector3(5, 0, -27), 3], ["mat_aloe", Vector3(8.5, 0, -30), 3],
	["mat_sunflower_seed", Vector3(-3, 0, -30), 3], ["mat_sunflower_seed", Vector3(-7, 0, -33), 3],
	["mat_spring_water", Vector3(17, 0, -35), 6],
]

var player: Player
var hud: Hud
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var roof: Node3D
var marker: Node3D
var night_lights: Array = []
var _shown_hour := 6.0
var _goal_t := 0.0
var _goal: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 20261218
	_build_environment()
	_build_ground()
	_build_workshop()
	_build_forest()
	_build_market()
	_build_boundary()
	_build_marker()

	hud = Hud.new()
	hud.world = self
	add_child(hud)
	player = Player.new()
	player.hud = hud
	hud.player = player
	add_child(player)
	player.respawn(PLACES["workshop"])
	_shown_hour = hour()
	_apply_time(_shown_hour)
	hud.toast("뷰티 랩 공방에 오신 걸 환영해요! 북쪽 뒷숲에서 동백 씨앗과 벌집을 모아 립밤부터 만들어 보세요.")
	hud.toast("마우스로 둘러보고, WASD로 걷고, 물건 가까이에서 E를 누르세요. Esc는 메뉴예요.")
	_update_goal()


func _process(delta: float) -> void:
	_shown_hour = move_toward(_shown_hour, hour(), delta * 3.0)
	_apply_time(_shown_hour)
	# 실내에서는 3인칭 카메라가 보이도록 지붕을 숨김
	var p := player.global_position
	var inside := WORKSHOP_RECT.has_point(Vector2(p.x, p.z))
	roof.visible = player.first_person or not inside
	_goal_t -= delta
	if _goal_t <= 0.0:
		_goal_t = 0.3
		_update_goal()
	if marker.visible:
		marker.rotate_y(delta * 2.0)
		marker.position.y = marker.get_meta("base_y", 3.0) + sin(Time.get_ticks_msec() * 0.004) * 0.15


# ================================================================ 시간 (체력과 연결)

## 체력을 쓸수록 시간이 흐름: 체력 가득 = 오전 6시, 체력 0 = 밤 10시
func hour() -> float:
	var used := 1.0 - clampf(Game.stamina / maxf(1.0, Game.max_stamina()), 0.0, 1.0)
	return 6.0 + used * 16.0


func clock_text() -> String:
	var h := _shown_hour
	var hh := int(h)
	var mm := int((h - hh) * 6.0) * 10
	var ampm := "오전" if hh < 12 else "오후"
	var h12 := hh % 12
	if h12 == 0:
		h12 = 12
	return "%s %d:%02d" % [ampm, h12, mm]


func _apply_time(h: float) -> void:
	var t := clampf((h - 6.0) / 16.0, 0.0, 1.0)
	var day_curve := sin(t * PI)                      # 아침·저녁 0, 한낮 1
	var night := smoothstep(0.78, 1.0, t)             # 저녁 늦게부터 밤
	var elevation := lerpf(10.0, 62.0, day_curve)
	sun.rotation_degrees = Vector3(-elevation, lerpf(-110.0, 110.0, t), 0.0)
	var warm := Color(1.0, 0.72, 0.5)
	var noon := Color(1.0, 0.97, 0.92)
	sun.light_color = warm.lerp(noon, clampf(day_curve * 1.6, 0.0, 1.0))
	var top_day := Color(0.36, 0.6, 0.92)
	var top_eve := Color(0.38, 0.4, 0.68)
	var top_night := Color(0.05, 0.06, 0.16)
	var hor_day := Color(0.78, 0.87, 0.95)
	var hor_eve := Color(1.0, 0.68, 0.5)
	var hor_night := Color(0.12, 0.1, 0.22)
	var eve := clampf(1.0 - day_curve * 1.3, 0.0, 1.0)
	sun.light_energy = lerpf(0.75, 0.1, night) * lerpf(1.0, 0.85, eve)
	sky_mat.sky_top_color = top_day.lerp(top_eve, eve).lerp(top_night, night)
	sky_mat.sky_horizon_color = hor_day.lerp(hor_eve, eve).lerp(hor_night, night)
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	env.ambient_light_energy = lerpf(0.42, 0.12, night)
	env.background_energy_multiplier = lerpf(1.0, 0.3, night)
	for l in night_lights:
		(l as OmniLight3D).light_energy = lerpf(0.25, 1.6, maxf(night, eve * 0.5))


# ================================================================ 할 일 표시와 목표 화살표

func _update_goal() -> void:
	_goal = Guide.goal()
	hud.set_goal(_goal.get("text", "자유롭게 공방을 꾸려 보세요."))
	var target := _find_goal_target(_goal)
	if target == null or target.global_position.distance_to(player.global_position) < 3.0:
		marker.visible = false
		return
	marker.visible = true
	var top := target.global_position + Vector3(0, target.label_height + 0.8, 0)
	marker.position.x = top.x
	marker.position.z = top.z
	marker.set_meta("base_y", top.y)


func _find_goal_target(g: Dictionary) -> Interactable:
	if g.is_empty():
		return null
	var best: Interactable = null
	var best_d := INF
	for n in get_tree().get_nodes_in_group("interactable"):
		var ok := false
		if g["kind"] == "gather" and n is GatherNode:
			ok = n.material_id == g["id"] and n.charges > 0
		elif g["kind"] == "station" and n is Station:
			ok = n.kind == g["id"] and (g["id"] != "process" or n.process_name == g.get("process", ""))
		if not ok:
			continue
		var d: float = n.global_position.distance_to(player.global_position)
		if d < best_d:
			best_d = d
			best = n
	return best


func _build_marker() -> void:
	marker = Node3D.new()
	add_child(marker)
	var gold := Shapes.mat(Color(1.0, 0.8, 0.3), 0.3, 0.2, 1.2)
	var top := Shapes.cone(marker, 0.28, 0.4, Vector3(0, 0.2, 0), Color(1.0, 0.8, 0.3))
	top.material_override = gold
	var bottom := Shapes.cone(marker, 0.28, 0.55, Vector3(0, -0.27, 0), Color(1.0, 0.8, 0.3), Vector3(180, 0, 0))
	bottom.material_override = gold
	for m in [top, bottom]:
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ================================================================ 하루·이동

func on_new_day() -> void:
	player.respawn(BED_WAKE_POS)
	player.cam_yaw.rotation.y = PI * 0.5
	_shown_hour = hour()


func reset_player() -> void:
	player.respawn(PLACES["workshop"])
	player.cam_yaw.rotation.y = 0.0
	_shown_hour = hour()


func teleport(place: String) -> void:
	player.respawn(PLACES.get(place, PLACES["workshop"]))
	hud.close_panel()


# ================================================================ 하늘·빛

func _build_environment() -> void:
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.ground_bottom_color = Color(0.25, 0.3, 0.22)
	sky_mat.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.85
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED   # 만화풍: 하늘 반사로 바닥이 하얗게 뜨지 않게
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.9
	env.glow_enabled = true
	env.glow_intensity = 0.25
	env.fog_enabled = true
	env.fog_light_color = Color(0.75, 0.82, 0.9)
	env.fog_density = 0.004
	env.fog_sky_affect = 0.3
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	sun.shadow_blur = 1.5
	add_child(sun)


# ================================================================ 땅·길

func _build_ground() -> void:
	var ground := Node3D.new()
	ground.name = "Ground"
	add_child(ground)
	Shapes.solid(ground, Vector3(160, 2, 160), Vector3(0, -1, 0))
	var g := Shapes.plane(ground, Vector2(160, 160), Vector3(0, 0, 0), Color(0.48, 0.7, 0.36))
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 숲 바닥
	Shapes.plane(ground, Vector2(84, 40), Vector3(0, 0.01, -28), Color(0.36, 0.56, 0.3))
	# 길 (공방 문 → 시장, 공방 옆 → 숲)
	var path_col := Color(0.74, 0.62, 0.44)
	Shapes.plane(ground, Vector2(2.6, 15), Vector3(0, 0.02, 12.5), path_col)
	Shapes.plane(ground, Vector2(10, 2.4), Vector3(4.2, 0.021, 7.0), path_col)
	Shapes.plane(ground, Vector2(2.4, 22), Vector3(8.0, 0.022, -3.0), path_col)
	Shapes.plane(ground, Vector2(28, 2.2), Vector3(-4.0, 0.023, -12.5), path_col)
	Shapes.plane(ground, Vector2(2.2, 22), Vector3(0.5, 0.024, -24), path_col)
	Shapes.plane(ground, Vector2(14, 2.0), Vector3(12.0, 0.025, -24), path_col)
	# 풀과 꽃 (MultiMesh로 가볍게)
	var grass: Array = []
	var flowers: Array = [[], [], []]
	for i in 900:
		var p := Vector3(_rng.randf_range(-60, 60), 0, _rng.randf_range(-55, 45))
		if _blocked(p):
			continue
		var s := _rng.randf_range(0.6, 1.3)
		var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.8, 1.5), s))
		grass.append(Transform3D(b, p + Vector3(0, 0.12 * s, 0)))
		if i % 4 == 0:
			var fp := p + Vector3(_rng.randf_range(-1, 1), 0.18, _rng.randf_range(-1, 1))
			flowers[i % 3].append(Transform3D(Basis.IDENTITY, fp))
	Shapes.scatter(ground, Shapes.cyl_mesh(0.12, 0.3, 0.0, 5), Color(0.4, 0.66, 0.3), grass, false)
	var fcols := [Color(1.0, 0.95, 0.95), Color(1.0, 0.8, 0.3), Color(0.95, 0.6, 0.75)]
	for k in 3:
		Shapes.scatter(ground, Shapes.sphere_mesh(0.07, 6), fcols[k], flowers[k], false)
	# 바위
	for i in 26:
		var p := Vector3(_rng.randf_range(-40, 40), 0, _rng.randf_range(-45, 35))
		if _blocked(p):
			continue
		var s := _rng.randf_range(0.3, 0.8)
		Shapes.sphere(ground, s, p, Color(0.6, 0.6, 0.58), Vector3(1.3, 0.7, 1.0))
	# 먼 언덕
	for i in 14:
		var a := TAU * i / 14.0
		var p := Vector3(cos(a) * 75, -6, sin(a) * 75)
		Shapes.sphere(ground, _rng.randf_range(14, 22), p, Color(0.4, 0.6, 0.35).darkened(_rng.randf() * 0.15), Vector3(1.6, 0.7, 1.0))


## 풀·나무를 심으면 안 되는 곳 (공방, 길, 시장, 채집 지점)
func _blocked(p: Vector3) -> bool:
	if Rect2(-8, -7, 16, 16).has_point(Vector2(p.x, p.z)):
		return true
	if Rect2(-12, 13, 24, 16).has_point(Vector2(p.x, p.z)):
		return true
	if absf(p.x) < 1.8 and p.z > 0 and p.z < 20:
		return true
	if absf(p.x - 8.0) < 1.6 and p.z > -14 and p.z < 8:
		return true
	for s in GATHER_SPOTS:
		if (s[1] as Vector3).distance_to(Vector3(p.x, 0, p.z)) < 3.2:
			return true
	return false


# ================================================================ 공방

func _build_workshop() -> void:
	var ws := Node3D.new()
	ws.name = "Workshop"
	add_child(ws)
	var plaster := Color(0.96, 0.91, 0.82)
	var beam := Color(0.45, 0.3, 0.2)
	# 바닥
	Shapes.box(ws, Vector3(12, 0.04, 10), Vector3(0, 0.02, 0), Color(0.72, 0.55, 0.38))
	for i in 9:
		Shapes.box(ws, Vector3(12, 0.045, 0.03), Vector3(0, 0.022, -4.5 + i * 1.12), Color(0.6, 0.45, 0.3))
	Shapes.box(ws, Vector3(4, 0.05, 3), Vector3(0, 0.03, 0.5), Color(0.9, 0.62, 0.7))
	# 벽 (문은 남쪽 가운데)
	Shapes.wall(ws, Vector3(12.5, 3.2, 0.25), Vector3(0, 1.6, -5), plaster)
	Shapes.wall(ws, Vector3(0.25, 3.2, 10), Vector3(-6.1, 1.6, 0), plaster)
	Shapes.wall(ws, Vector3(0.25, 3.2, 10), Vector3(6.1, 1.6, 0), plaster)
	Shapes.wall(ws, Vector3(5.1, 3.2, 0.25), Vector3(-3.65, 1.6, 5), plaster)
	Shapes.wall(ws, Vector3(5.1, 3.2, 0.25), Vector3(3.65, 1.6, 5), plaster)
	Shapes.box(ws, Vector3(2.2, 0.8, 0.25), Vector3(0, 2.8, 5), plaster)
	# 기둥과 문틀
	for x in [-6.1, 6.1]:
		for z in [-5.0, 5.0]:
			Shapes.box(ws, Vector3(0.4, 3.3, 0.4), Vector3(x, 1.65, z), beam)
	for x in [-1.15, 1.15]:
		Shapes.box(ws, Vector3(0.15, 2.45, 0.35), Vector3(x, 1.2, 5), beam)
	Shapes.box(ws, Vector3(2.45, 0.15, 0.35), Vector3(0, 2.45, 5), beam)
	Shapes.box(ws, Vector3(12.6, 0.2, 0.3), Vector3(0, 3.2, 5), beam)
	Shapes.box(ws, Vector3(12.6, 0.2, 0.3), Vector3(0, 3.2, -5), beam)
	# 창문 (양옆 벽과 앞벽)
	for z in [-2.2, 2.2]:
		for x in [-6.1, 6.1]:
			Shapes.box(ws, Vector3(0.32, 1.1, 1.5), Vector3(x, 1.75, z), Color(0.62, 0.78, 0.9))
			Shapes.box(ws, Vector3(0.36, 0.1, 1.7), Vector3(x, 1.15, z), beam)
	for x in [-3.6, 3.6]:
		Shapes.box(ws, Vector3(1.5, 1.1, 0.32), Vector3(x, 1.75, 5), Color(0.75, 0.9, 1.0))
		Shapes.box(ws, Vector3(1.7, 0.1, 0.4), Vector3(x, 1.15, 5.05), beam)
		# 창가 화분
		Shapes.box(ws, Vector3(1.3, 0.22, 0.3), Vector3(x, 1.0, 5.3), Color(0.75, 0.45, 0.35))
		for k in 4:
			Shapes.sphere(ws, 0.12, Vector3(x - 0.45 + k * 0.3, 1.16, 5.3), [Color(0.95, 0.5, 0.65), Color(1, 0.85, 0.3)][k % 2])
	# 간판
	Shapes.box(ws, Vector3(3.4, 0.7, 0.12), Vector3(0, 3.75, 5.2), Color(0.55, 0.3, 0.38))
	var shop_sign := Shapes.label(ws, "뷰티 랩 공방", Vector3(0, 3.75, 5.28), 72, false)
	shop_sign.modulate = Color(1.0, 0.93, 0.8)
	shop_sign.pixel_size = 0.005
	# 실내 장식: 선반과 말린 허브
	for x in [-1.8, 1.8]:
		Shapes.box(ws, Vector3(1.6, 0.06, 0.35), Vector3(x, 2.1, -4.7), beam)
		for k in 4:
			Shapes.cyl(ws, 0.08, 0.2, Vector3(x - 0.55 + k * 0.36, 2.23, -4.7), [Color(0.95, 0.6, 0.7), Color(0.7, 0.85, 1.0), Color(1.0, 0.9, 0.6), Color(0.8, 0.95, 0.75)][k])
	# 북쪽 벽에 매단 말린 허브
	Shapes.box(ws, Vector3(10.0, 0.06, 0.06), Vector3(0, 2.95, -4.75), beam)
	for k in 9:
		Shapes.capsule(ws, 0.06, 0.3, Vector3(-4.6 + k * 1.15, 2.72, -4.75), [Color(0.6, 0.45, 0.85), Color(0.4, 0.62, 0.35), Color(0.95, 0.92, 0.8)][k % 3])

	# 설비
	_station(ws, "process", "압착", Vector3(-3.6, 0, -4.15), 0)
	_station(ws, "process", "정제", Vector3(0, 0, -4.25), 0)
	_station(ws, "process", "건조·분쇄", Vector3(3.6, 0, -4.25), 0)
	_station(ws, "craft", "", Vector3(-5.35, 0, -0.4), 90)
	_station(ws, "shop", "", Vector3(-5.45, 0, 3.0), 90)
	_station(ws, "bed", "", Vector3(4.95, 0, 2.6), 0)
	_station(ws, "storage", "", Vector3(5.45, 0, -1.4), -90)
	_station(self, "test", "", Vector3(2.6, 0, 6.6), 0)

	# 실내 벽등 (양옆 벽)
	for x in [-5.85, 5.85]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(x * 0.9, 2.4, 0.3)
		lamp.light_color = Color(1.0, 0.8, 0.55)
		lamp.omni_range = 7.5
		ws.add_child(lamp)
		night_lights.append(lamp)
		Shapes.box(ws, Vector3(0.12, 0.3, 0.2), Vector3(x, 2.4, 0.3), beam)
		Shapes.sphere(ws, 0.09, Vector3(x * 0.98, 2.55, 0.3), Color(1.0, 0.85, 0.6)).material_override = Shapes.mat(Color(1.0, 0.85, 0.6), 0.5, 0.0, 1.5)
	# 카메라가 천장·지붕 속으로 들어가지 않게 (플레이어와는 안 부딪힘)
	Shapes.camera_blocker(ws, Shapes.box_shape(Vector3(12.4, 0.3, 10.4)), Vector3(0, 3.35, 0))
	Shapes.camera_blocker(ws, Shapes.box_shape(Vector3(13.4, 0.6, 6.25)), Vector3(0, 4.42, 2.8), Vector3(25, 0, 0))
	Shapes.camera_blocker(ws, Shapes.box_shape(Vector3(13.4, 0.6, 6.25)), Vector3(0, 4.42, -2.8), Vector3(-25, 0, 0))

	# 지붕 (실내에서는 숨김)
	roof = Node3D.new()
	roof.name = "Roof"
	ws.add_child(roof)
	var roof_col := Color(0.72, 0.36, 0.33)
	Shapes.box(roof, Vector3(13.4, 0.25, 6.25), Vector3(0, 4.42, 2.8), roof_col, Vector3(25, 0, 0))
	Shapes.box(roof, Vector3(13.4, 0.25, 6.25), Vector3(0, 4.42, -2.8), roof_col, Vector3(-25, 0, 0))
	for x in [-6.1, 6.1]:
		var gable := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(10.0, 2.45, 0.25)
		gable.mesh = pm
		gable.material_override = Shapes.mat(plaster)
		gable.position = Vector3(x, 3.2 + 1.225, 0)
		gable.rotation_degrees.y = 90
		roof.add_child(gable)
	Shapes.box(roof, Vector3(0.7, 1.6, 0.7), Vector3(3.5, 5.2, -2.2), Color(0.6, 0.5, 0.48))


func _station(parent: Node, kind: String, process: String, pos: Vector3, rot_y: float) -> Station:
	var s := Station.new().setup(kind, process)
	s.position = pos
	s.rotation_degrees.y = rot_y
	parent.add_child(s)
	return s


# ================================================================ 공방 뒷숲

func _build_forest() -> void:
	var forest := Node3D.new()
	forest.name = "Forest"
	add_child(forest)
	var i := 0
	for spot in GATHER_SPOTS:
		var g := GatherNode.new().setup(spot[0], spot[2], 100 + i)
		g.position = spot[1]
		g.rotation_degrees.y = _rng.randf_range(0, 360)
		forest.add_child(g)
		i += 1
	# 나무
	var trees: Array = []
	var tries := 0
	while trees.size() < 95 and tries < 2000:
		tries += 1
		var p := Vector3(_rng.randf_range(-42, 42), 0, _rng.randf_range(-46, 34))
		var in_forest := p.z < -9
		var at_edge := absf(p.x) > 16 and p.z < 30
		if not (in_forest or at_edge):
			continue
		if _blocked(p) or absf(p.x) > 41:
			continue
		# 숲 안쪽 길은 비워 둠
		if absf(p.z + 12.5) < 2.5 and p.x > -19 and p.x < 11:
			continue
		if absf(p.x - 0.5) < 2.5 and p.z < -12 and p.z > -36:
			continue
		var close := false
		for t in trees:
			if (t as Vector3).distance_to(p) < 3.0:
				close = true
				break
		if not close:
			trees.append(p)
	Props.forest(forest, trees, 77)
	# 표지판
	_sign(Vector3(9.4, 0, 6.0), "↑ 공방 뒷숲 (채집)", 0)
	_sign(Vector3(-2.6, 0, 12.5), "↓ 벼룩시장", 0)
	_sign(Vector3(-15, 0, -11), "라벤더 · 카모마일", 0)
	_sign(Vector3(14, 0, -11), "동백 · 벌통", 0)
	_sign(Vector3(2.5, 0, -25), "알로에 · 해바라기 · 샘물", 0)
	_sign(Vector3(-22, 0, -25), "점토 채굴장", 0)


func _sign(pos: Vector3, text: String, rot_y: float) -> void:
	var s := Node3D.new()
	s.position = pos
	s.rotation_degrees.y = rot_y
	add_child(s)
	Shapes.box(s, Vector3(0.1, 1.5, 0.1), Vector3(0, 0.75, 0), Props.WOOD_DARK)
	Shapes.box(s, Vector3(1.9, 0.45, 0.08), Vector3(0, 1.4, 0), Props.WOOD_LIGHT)
	var l := Shapes.label(s, text, Vector3(0, 1.4, 0.06), 36, false)
	l.modulate = Color(0.25, 0.15, 0.1)
	l.outline_size = 0
	var l2 := Shapes.label(s, text, Vector3(0, 1.4, -0.06), 36, false)
	l2.rotation_degrees.y = 180
	l2.modulate = Color(0.25, 0.15, 0.1)
	l2.outline_size = 0


# ================================================================ 벼룩시장

func _build_market() -> void:
	var market := Node3D.new()
	market.name = "Market"
	add_child(market)
	Shapes.plane(market, Vector2(22, 14), Vector3(0, 0.03, 21), Color(0.66, 0.62, 0.58))
	for i in 10:
		Shapes.plane(market, Vector2(22, 0.06), Vector3(0, 0.032, 14.5 + i * 1.4), Color(0.58, 0.54, 0.5))
	_station(market, "sell", "", Vector3(-4.5, 0, 24), 180)
	_station(market, "merchant", "", Vector3(4.5, 0, 24), 180)
	# 우물
	Shapes.cyl(market, 1.0, 0.8, Vector3(0, 0.4, 21.5), Color(0.6, 0.6, 0.62), -1.0, Vector3.ZERO, 16)
	Shapes.cyl(market, 0.8, 0.05, Vector3(0, 0.8, 21.5), Color(0.3, 0.5, 0.7), -1.0, Vector3.ZERO, 16)
	Shapes.solid_cyl(market, 1.0, 1.6, Vector3(0, 0.8, 21.5))
	for x in [-0.8, 0.8]:
		Shapes.box(market, Vector3(0.12, 1.6, 0.12), Vector3(x, 1.4, 21.5), Props.WOOD_DARK)
	Shapes.box(market, Vector3(2.0, 0.35, 1.3), Vector3(0, 2.3, 21.5), Color(0.72, 0.36, 0.33), Vector3(0, 0, 0))
	# 집들
	_house(Vector3(-14, 0, 24), Color(0.95, 0.88, 0.78), Color(0.4, 0.55, 0.75), 90)
	_house(Vector3(14, 0, 25), Color(0.9, 0.93, 0.85), Color(0.75, 0.45, 0.4), -90)
	_house(Vector3(-5, 0, 32), Color(0.98, 0.9, 0.92), Color(0.55, 0.45, 0.7), 180)
	_house(Vector3(6, 0, 32), Color(0.92, 0.9, 0.82), Color(0.45, 0.6, 0.45), 180)
	# 가로등
	for p in [Vector3(-9, 0, 16), Vector3(9, 0, 16), Vector3(-9, 0, 27), Vector3(9, 0, 27), Vector3(-4.6, 0, 6.8)]:
		Shapes.cyl(market, 0.07, 2.8, p + Vector3(0, 1.4, 0), Color(0.25, 0.25, 0.28))
		Shapes.sphere(market, 0.2, p + Vector3(0, 2.9, 0), Color(1.0, 0.85, 0.55)).material_override = Shapes.mat(Color(1.0, 0.85, 0.55), 0.5, 0.0, 2.5)
		var l := OmniLight3D.new()
		l.position = p + Vector3(0, 2.8, 0)
		l.light_color = Color(1.0, 0.8, 0.55)
		l.omni_range = 8.0
		market.add_child(l)
		night_lights.append(l)
	# 마을 사람
	var shirts := [Color(0.9, 0.6, 0.4), Color(0.45, 0.6, 0.85), Color(0.85, 0.75, 0.4), Color(0.6, 0.8, 0.6), Color(0.85, 0.5, 0.7)]
	var hairs := [Color(0.15, 0.12, 0.1), Color(0.5, 0.35, 0.2), Color(0.85, 0.75, 0.5), Color(0.3, 0.2, 0.15), Color(0.6, 0.6, 0.62)]
	for i in 5:
		var v := Villager.new().setup(300 + i, shirts[i], hairs[i])
		v.position = Vector3(_rng.randf_range(-8, 8), 0, _rng.randf_range(15, 21))
		v.area = Rect2(-10, 14, 20, 7)
		v.stall_point = Vector3(-4.5, 0, 22.3)
		market.add_child(v)


func _house(pos: Vector3, wall_col: Color, roof_col: Color, rot_y: float) -> void:
	var h := Node3D.new()
	h.position = pos
	h.rotation_degrees.y = rot_y
	add_child(h)
	Shapes.wall(h, Vector3(5, 3, 4.5), Vector3(0, 1.5, 0), wall_col)
	Shapes.box(h, Vector3(1.0, 2.0, 0.1), Vector3(0, 1.0, 2.27), Props.WOOD_DARK)
	for x in [-1.6, 1.6]:
		Shapes.box(h, Vector3(0.9, 0.8, 0.1), Vector3(x, 1.7, 2.27), Color(0.75, 0.9, 1.0))
	var pm := PrismMesh.new()
	pm.size = Vector3(5.6, 1.8, 5.0)
	var r := MeshInstance3D.new()
	r.mesh = pm
	r.material_override = Shapes.mat(roof_col)
	r.position = Vector3(0, 3.9, 0)
	h.add_child(r)


# ================================================================ 울타리 (맵 끝)

func _build_boundary() -> void:
	var b := Node3D.new()
	b.name = "Boundary"
	add_child(b)
	var x0 := -44.0
	var x1 := 44.0
	var z0 := -48.0
	var z1 := 38.0
	Shapes.solid(b, Vector3(x1 - x0, 6, 1), Vector3(0, 3, z0))
	Shapes.solid(b, Vector3(x1 - x0, 6, 1), Vector3(0, 3, z1))
	Shapes.solid(b, Vector3(1, 6, z1 - z0), Vector3(x0, 3, (z0 + z1) * 0.5))
	Shapes.solid(b, Vector3(1, 6, z1 - z0), Vector3(x1, 3, (z0 + z1) * 0.5))
	var posts: Array = []
	var x := x0
	while x <= x1:
		posts.append(Transform3D(Basis.IDENTITY, Vector3(x, 0.5, z0)))
		posts.append(Transform3D(Basis.IDENTITY, Vector3(x, 0.5, z1)))
		x += 3.0
	var z := z0
	while z <= z1:
		posts.append(Transform3D(Basis.IDENTITY, Vector3(x0, 0.5, z)))
		posts.append(Transform3D(Basis.IDENTITY, Vector3(x1, 0.5, z)))
		z += 3.0
	Shapes.scatter(b, Shapes.box_mesh(Vector3(0.18, 1.0, 0.18)), Props.WOOD, posts)
	for hgt in [0.45, 0.85]:
		Shapes.box(b, Vector3(x1 - x0, 0.08, 0.06), Vector3(0, hgt, z0), Props.WOOD_LIGHT)
		Shapes.box(b, Vector3(x1 - x0, 0.08, 0.06), Vector3(0, hgt, z1), Props.WOOD_LIGHT)
		Shapes.box(b, Vector3(0.06, 0.08, z1 - z0), Vector3(x0, hgt, (z0 + z1) * 0.5), Props.WOOD_LIGHT)
		Shapes.box(b, Vector3(0.06, 0.08, z1 - z0), Vector3(x1, hgt, (z0 + z1) * 0.5), Props.WOOD_LIGHT)
