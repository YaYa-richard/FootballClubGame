extends Control

var seed_value: int = 0
var role: String = ""
const HAIR := [Color("302727"), Color("533a2b"), Color("182a32"), Color("8b5234")]
const SKINS := [Color("f5c49a"), Color("e6ab7d"), Color("c98a5e"), Color("f5d5b0")]
const SHIRTS := [Color("4487b7"), Color("df7652"), Color("4c9b76"), Color("c19242"), Color("7c77a4")]

func set_member(member: Dictionary) -> void:
	seed_value = int(member.get("avatar_seed", absi(hash(str(member.get("name", "")) + str(member.get("role", ""))))))
	role = str(member.get("role", ""))
	queue_redraw()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _draw() -> void:
	var pixel := minf(size.x, size.y) / 16.0
	var origin := (size - Vector2.ONE * pixel * 16.0) / 2.0
	var hair: Color = HAIR[seed_value % HAIR.size()]
	var skin: Color = SKINS[(seed_value / 5) % SKINS.size()]
	var shirt: Color = SHIRTS[(seed_value / 19) % SHIRTS.size()]
	var ink := Color("463b35")
	_rect(origin, pixel, Rect2(0, 0, 16, 16), Color("d8ead0"))
	_rect(origin, pixel, Rect2(2, 13, 12, 3), ink)
	_rect(origin, pixel, Rect2(3, 12, 10, 4), shirt)
	_rect(origin, pixel, Rect2(3, 3, 10, 9), ink)
	_rect(origin, pixel, Rect2(4, 4, 8, 7), skin)
	_rect(origin, pixel, Rect2(3, 3, 10, 3), hair)
	_rect(origin, pixel, Rect2(3, 4, 2, 3), hair)
	if seed_value % 2 == 0:
		_rect(origin, pixel, Rect2(9, 4, 4, 2), hair)
	else:
		_rect(origin, pixel, Rect2(10, 5, 3, 3), hair)
	_rect(origin, pixel, Rect2(5, 7, 1, 1), ink)
	_rect(origin, pixel, Rect2(10, 7, 1, 1), ink)
	_rect(origin, pixel, Rect2(7, 9, 2, 1), Color("9e5045"))
	if role == "管理":
		_rect(origin, pixel, Rect2(7, 12, 2, 3), Color("f4dd8e"))

func _rect(origin: Vector2, pixel: float, rect: Rect2, color: Color) -> void:
	draw_rect(Rect2(origin + rect.position * pixel, rect.size * pixel), color)
