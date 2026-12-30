class_name CampusView
extends Control

const BACKGROUND = preload("res://assets/art/campus_empty_v1.png")
const SKIN := Color("f6c59b")
const INK := Color("171d26")
const SHIRTS := [Color("2e64cb"), Color("e34f43"), Color("f1a63c"), Color("568bce"), Color("7654a2")]
const HAIR := [Color("30221f"), Color("54382a"), Color("171d26"), Color("714a33")]
const LANES := [
	[Vector2(0.43, 0.78), Vector2(0.56, 0.72)],
	[Vector2(0.62, 0.83), Vector2(0.74, 0.76)],
	[Vector2(0.78, 0.63), Vector2(0.88, 0.67)],
	[Vector2(0.27, 0.76), Vector2(0.36, 0.72)],
	[Vector2(0.48, 0.61), Vector2(0.58, 0.57)],
	[Vector2(0.67, 0.64), Vector2(0.77, 0.59)],
]
var elapsed := 0.0
var actors: Array = []
var current_mode := "normal"

func _ready() -> void:
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_club(members: Array, week: int, min_gpa: float) -> void:
	actors.clear()
	current_mode = "holiday" if (week >= 21 and week <= 24) or week >= 41 else "exam" if week in [20, 40] else "match" if week in [6, 10, 12, 16] else "normal"
	for i in range(mini(members.size(), LANES.size())):
		var member: Dictionary = members[i]
		var action := str(member.get("plan", "学习"))
		if current_mode == "holiday":
			action = "休息"
		elif current_mode == "exam" or float(member.get("gpa", 3.0)) < min_gpa:
			action = "学习"
		elif current_mode == "match":
			action = "休息" if member.get("role", "") == "管理" else "比赛"
		var seed_value: int = int(member.get("avatar_seed", absi(hash(str(member.get("name", "")) + str(member.get("role", ""))))))
		actors.append({"action": action, "shirt": SHIRTS[(seed_value / 19) % SHIRTS.size()], "hair": HAIR[seed_value % HAIR.size()], "lane": i})
	queue_redraw()

func _process(delta: float) -> void:
	elapsed += delta
	queue_redraw()

func _draw() -> void:
	var image_size := BACKGROUND.get_size()
	var scale_factor := minf(size.x / image_size.x, size.y / image_size.y)
	var draw_size := image_size * scale_factor
	var origin := (size - draw_size) / 2.0
	draw_texture_rect(BACKGROUND, Rect2(origin, draw_size), false)
	for actor in actors:
		_draw_character(actor, origin, draw_size)

func _draw_character(actor: Dictionary, origin: Vector2, draw_size: Vector2) -> void:
	var lane: int = actor.lane
	var action: String = actor.action
	var speed := 1.8 if action == "比赛" else 1.2 if action.contains("训练") else 0.35
	var phase := float(lane) * 1.7
	var progress := (sin(elapsed * speed + phase) + 1.0) * 0.5
	var start: Vector2 = LANES[lane][0]
	var end: Vector2 = LANES[lane][1]
	if action == "学习" or action == "休息":
		progress = 0.5
	var pos: Vector2 = origin + start.lerp(end, progress) * draw_size
	var pixel := maxf(1.0, draw_size.y / 115.0)
	pos = Vector2(roundf(pos.x / pixel) * pixel, roundf(pos.y / pixel) * pixel)
	var is_training := action.contains("训练") or action in ["社团组织", "财务学习", "外联练习", "后勤准备", "学业辅导练习"]
	var moving := is_training or action in ["比赛", "宣传"]
	var step := int(elapsed * 5.0 + phase) % 2 if moving else 0
	_pixel_rect(pos, pixel, Rect2(-4, -13, 8, 6), INK)
	_pixel_rect(pos, pixel, Rect2(-3, -12, 6, 4), actor.hair)
	_pixel_rect(pos, pixel, Rect2(-3, -9, 6, 3), SKIN)
	_pixel_rect(pos, pixel, Rect2(-2, -9, 1, 1), INK)
	_pixel_rect(pos, pixel, Rect2(1, -9, 1, 1), INK)
	_pixel_rect(pos, pixel, Rect2(-1, -7, 2, 1), INK)
	_pixel_rect(pos, pixel, Rect2(-4, -6, 8, 5), INK)
	_pixel_rect(pos, pixel, Rect2(-3, -5, 6, 3), actor.shirt)
	_pixel_rect(pos, pixel, Rect2(-5, -5, 1, 3), SKIN)
	_pixel_rect(pos, pixel, Rect2(4, -5, 1, 3), SKIN)
	_pixel_rect(pos, pixel, Rect2(-5, -2, 2, 2), Color("f6cf42"))
	_pixel_rect(pos, pixel, Rect2(3, -2, 2, 2), Color("f6cf42"))
	_pixel_rect(pos, pixel, Rect2(-3, -1, 3, 3 + step), INK)
	_pixel_rect(pos, pixel, Rect2(1, -1, 3, 4 - step), INK)
	_pixel_rect(pos, pixel, Rect2(-2, -1, 2, 2), Color("f7f0dc"))
	_pixel_rect(pos, pixel, Rect2(1, -1, 2, 2), Color("f7f0dc"))
	# Small pixel symbols indicate the planned activity without tiny text.
	if action == "学习":
		_pixel_rect(pos, pixel, Rect2(5, -7, 4, 4), Color("f5df9e"))
		_pixel_rect(pos, pixel, Rect2(6, -6, 2, 1), Color("536a88"))
	elif is_training or action == "比赛":
		var bounce := int(elapsed * 4.0 + phase) % 2
		_pixel_rect(pos, pixel, Rect2(5, -5 - bounce, 3, 2), Color("864523"))
	elif action == "宣传":
		_pixel_rect(pos, pixel, Rect2(5, -9, 4, 3), Color("f9d45a"))

func _pixel_rect(origin: Vector2, pixel: float, rect: Rect2, color: Color) -> void:
	draw_rect(Rect2(origin + rect.position * pixel, rect.size * pixel), color)
