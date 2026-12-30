extends Control

const SAVE_PATH := "user://club_save.json"
const CONFIG_DIR := "user://config/"
const MONTHS := ["九月", "十月", "十一月", "十二月", "一月", "二月", "三月", "四月", "五月", "六月", "七月", "八月"]
const WEEK_NAMES := ["第一周", "第二周", "第三周", "第四周"]
var config: Dictionary = {}
var state: Dictionary = {}
var surnames: Array = []
var given_names: Array = []
var traits: Array = []
var sponsors: Array = []
var activities: Array = []
var activities_by_name: Dictionary = {}
var morale_config: Dictionary = {}
var morale_events: Array = []
var activity_scaling: Dictionary = {}
var title_label: Label
var info_label: Label
var members_box: VBoxContainer
var member_grid: GridContainer
var member_filter := "全部"
var member_sort := "综合能力"
var log_label: RichTextLabel
var activity_select: OptionButton
var advance_button: Button
var pages: TabContainer
var home_box: VBoxContainer
var campus_view: Control
var plan_box: VBoxContainer
var schedule_box: VBoxContainer
var finance_box: VBoxContainer
var detail_box: VBoxContainer
var plan_summary: Label
const AUTO_GPA := 2.85
const AUTO_FATIGUE := 60.0
const AUTO_PREMATCH_FATIGUE := 40.0
const PLAYER_STATS := ["传球", "接球", "速度", "敏捷", "防守意识", "体能"]
const MANAGER_STATS := ["组织", "宣传", "财务", "外联", "后勤", "学业辅导"]

func _ready() -> void:
	if not _prepare_config() or not _load_config():
		var error_label := Label.new()
		error_label.text = "无法读取平衡参数，请检查 config/balance.csv。"
		add_child(error_label)
		return
	if not _load_content():
		var error_label := Label.new()
		error_label.text = "无法读取内容 CSV，请检查姓名、特性和赞助配置。"
		add_child(error_label)
		return
	_build_ui()
	_new_game()

func _prepare_config() -> bool:
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CONFIG_DIR)) != OK:
		return false
	for filename in ["balance.csv", "names.csv", "traits.csv", "sponsors.csv", "activities.csv", "club_activities.csv", "morale.csv", "morale_events.csv", "activity_scaling.csv"]:
		var destination: String = CONFIG_DIR + str(filename)
		if not FileAccess.file_exists(destination):
			if DirAccess.copy_absolute(ProjectSettings.globalize_path("res://config/" + filename), ProjectSettings.globalize_path(destination)) != OK:
				# Packaged resources may not have a native filesystem path.
				var source := FileAccess.open("res://config/" + filename, FileAccess.READ)
				var target := FileAccess.open(destination, FileAccess.WRITE)
				if source == null or target == null:
					return false
				target.store_buffer(source.get_buffer(source.get_length()))
	return true

func _load_config() -> bool:
	var balance_path := CONFIG_DIR + "balance.csv"
	if not FileAccess.file_exists(balance_path):
		return false
	var file := FileAccess.open(balance_path, FileAccess.READ)
	if file == null:
		return false
	file.get_csv_line()
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() == 1 and row[0].is_empty():
			continue
		if row.size() != 5 or config.has(row[1]) or not row[2].is_valid_float():
			return false
		config[row[1]] = float(row[2])
	return config.has("weeks_per_year") and config.has("starting_funds")


func _read_table(path: String, columns: int) -> Array:
	var result: Array = []
	if not FileAccess.file_exists(path):
		return result
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return result
	file.get_csv_line()
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() == 1 and row[0].is_empty():
			continue
		if row.size() != columns:
			return []
		result.append(row)
	return result

func _load_content() -> bool:
	for row in _read_table(CONFIG_DIR + "names.csv", 2):
		if row[0] == "surname" and not row[1].is_empty():
			surnames.append(row[1])
		elif row[0] == "given" and not row[1].is_empty():
			given_names.append(row[1])
	for row in _read_table(CONFIG_DIR + "traits.csv", 4):
		if row[0].is_empty() or not row[3].is_valid_float() or float(row[3]) <= 0:
			return false
		traits.append({"id": row[0], "name": row[1], "description": row[2], "training_multiplier": float(row[3])})
	for row in _read_table(CONFIG_DIR + "sponsors.csv", 5):
		if row[0].is_empty() or not row[2].is_valid_int() or not row[3].is_valid_int():
			return false
		sponsors.append({"id": row[0], "name": row[1], "min_fame": int(row[2]), "payment": int(row[3]), "description": row[4]})
	var activity_rows := _read_table(CONFIG_DIR + "activities.csv", 10) + _read_table(CONFIG_DIR + "club_activities.csv", 10)
	for row in activity_rows:
		if row[0].is_empty() or row[1].is_empty() or row[2] not in ["all", "player", "manager"] or activities_by_name.has(row[1]):
			return false
		for col in [4, 5, 6, 7, 8]:
			if not row[col].is_valid_float():
				return false
		var entry := {"id": row[0], "name": row[1], "roles": row[2], "stat": row[3], "growth": float(row[4]), "fatigue": float(row[5]), "gpa": float(row[6]), "cost": float(row[7]), "fame": float(row[8]), "description": row[9]}
		if entry.cost < 0 or entry.fame < 0:
			return false
		activities.append(entry)
		activities_by_name[entry.name] = entry
	for row in _read_table(CONFIG_DIR + "activity_scaling.csv", 3):
		if activity_scaling.has(row[0]) or not row[1].is_valid_float():
			return false
		activity_scaling[row[0]] = float(row[1])
	for key in ["attribute_weight", "morale_weight", "fatigue_penalty", "non_training_talent_weight", "random_spread"]:
		if not activity_scaling.has(key) or activity_scaling[key] < 0 or activity_scaling[key] > 1:
			return false
	for row in _read_table(CONFIG_DIR + "morale.csv", 3):
		if morale_config.has(row[0]) or not row[1].is_valid_float():
			return false
		morale_config[row[0]] = float(row[1])
	for required in ["starting_morale", "win_morale", "loss_morale", "bonding_morale", "weekly_event_chance", "low_morale_threshold"]:
		if not morale_config.has(required):
			return false
	if morale_config.starting_morale <= 0 or morale_config.starting_morale > 100 or morale_config.weekly_event_chance < 0 or morale_config.weekly_event_chance > 1:
		return false
	for row in _read_table(CONFIG_DIR + "morale_events.csv", 5):
		if row[0].is_empty() or not row[3].is_valid_float() or not row[4].is_valid_float() or float(row[4]) <= 0:
			return false
		morale_events.append({"id": row[0], "title": row[1], "description": row[2], "delta": float(row[3]), "weight": float(row[4])})
	return not surnames.is_empty() and not given_names.is_empty() and not traits.is_empty() and not sponsors.is_empty() and not morale_events.is_empty() and activities_by_name.has("休息") and activities_by_name.has("学习") and activities_by_name.has("综合训练")

func _empty_record() -> Dictionary:
	return {"appearances": 0, "wins": 0, "activities": 0, "bonding": 0}

func _history(member: Dictionary, text: String) -> void:
	member.history.append("第%d学年 %s：%s" % [int(state.year), _date_text(), text])

func _make_member(role: String, year: int) -> Dictionary:
	var chosen_trait: Dictionary = traits.pick_random()
	var stats: Dictionary = {}
	var labels: Array = MANAGER_STATS if role == "管理" else PLAYER_STATS
	for label in labels:
		stats[label] = 40.0 + randi_range(0, 15)
	var talent: String = ["A", "A", "A", "S", "SS"].pick_random()
	return {"name": str(surnames.pick_random()) + str(given_names.pick_random()), "role": role, "year": year, "gpa": 3.0, "skill": 45.0, "fatigue": 0.0, "talent": talent, "stats": stats, "plan": "学习", "avatar_seed": randi(), "trait_id": chosen_trait.id, "trait_name": chosen_trait.name, "trait_description": chosen_trait.description, "training_multiplier": chosen_trait.training_multiplier, "morale": float(morale_config.starting_morale), "joined_year": int(state.get("year", 1)), "history": [], "season_stats": _empty_record(), "career_stats": _empty_record(), "past_seasons": [], "last_activity_result": "暂无结算记录"}

func _migrate_members() -> void:
	for member in state.members:
		if not member.has("morale"):
			member.morale = float(morale_config.starting_morale)
		if not member.has("history"):
			member.history = ["旧存档：此前履历与个人数据未记录"]
		if not member.has("joined_year"):
			member.joined_year = 0
		if not member.has("season_stats"):
			member.season_stats = _empty_record()
		if not member.has("career_stats"):
			member.career_stats = _empty_record()
		if not member.has("past_seasons"):
			member.past_seasons = []
		if not member.has("last_activity_result"):
			member.last_activity_result = "暂无结算记录"
		if not member.has("stats"):
			member.stats = {}
			var labels: Array = MANAGER_STATS if member.role == "管理" else PLAYER_STATS
			for label in labels:
				member.stats[label] = float(member.get("skill", 45.0))
		if not member.has("talent"):
			member.talent = "A"
		if not member.has("plan"):
			member.plan = "学习"
		elif member.plan == "训练":
			member.plan = "综合训练"
		elif not activities_by_name.has(str(member.plan)):
			member.plan = "学习"
		if not member.has("trait_description"):
			member.trait_description = "旧存档中的特性"

func _new_game() -> void:
	state = {"year": 1, "week": 1, "funds": int(config.starting_funds), "fame": 0, "wins": 0, "losses": 0, "members": [], "messages": ["欢迎来到校园腰旗橄榄球社团！安排活动，然后推进一周。"], "match_pending": false, "alumni": []}
	var positions := ["QB", "WR", "WR", "WR", "RB", "DB", "DB", "DB", "DB", "K4"]
	for i in range(positions.size()):
		var player := _make_member(positions[i], 1)
		_history(player, "加入社团")
		state.members.append(player)
	var manager := _make_member("管理", 1)
	_history(manager, "加入社团")
	state.members.append(manager)
	_refresh()

func _style(fill: String, border: String, radius: int = 5, pad: int = 10) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(fill)
	box.border_color = Color(border)
	box.set_border_width_all(3)
	box.set_corner_radius_all(0)
	box.shadow_color = Color("8d774d80")
	box.shadow_size = 2
	box.shadow_offset = Vector2(2, 2)
	box.set_content_margin_all(pad)
	return box

func _build_ui() -> void:
	var theme := Theme.new()
	var ui_font := SystemFont.new()
	ui_font.font_names = PackedStringArray(["Noto Sans CJK SC", "Microsoft YaHei", "Noto Sans CJK", "Droid Sans Fallback", "sans-serif"])
	ui_font.font_weight = 600
	theme.default_font = ui_font
	theme.default_font_size = 18
	theme.set_color("font_color", "Label", Color("344a37"))
	theme.set_stylebox("panel", "PanelContainer", _style("fff9e6", "735c43", 5, 14))
	theme.set_stylebox("normal", "Button", _style("f9d774", "77512c", 4, 10))
	theme.set_stylebox("hover", "Button", _style("fff0c4", "986638", 4, 10))
	theme.set_stylebox("pressed", "Button", _style("ecc478", "8d5b30", 4, 10))
	theme.set_stylebox("disabled", "Button", _style("ddd6c2", "b6ad9c", 4, 10))
	theme.set_color("font_color", "Button", Color("543d28"))
	theme.set_color("font_hover_color", "Button", Color("3b2d20"))
	theme.set_color("font_pressed_color", "Button", Color("3b2d20"))
	theme.set_color("font_disabled_color", "Button", Color("827d71"))
	theme.set_stylebox("normal", "OptionButton", _style("fffaf0", "b9a982", 4, 8))
	theme.set_stylebox("hover", "OptionButton", _style("fff1c8", "a77e4b", 4, 8))
	theme.set_stylebox("pressed", "OptionButton", _style("f4dda5", "a77e4b", 4, 8))
	theme.set_stylebox("disabled", "OptionButton", _style("e9e2d2", "b9b09f", 4, 8))
	for type_name in ["OptionButton", "TabBar"]:
		theme.set_color("font_color", type_name, Color("46543d"))
	theme.set_stylebox("panel", "TabContainer", _style("e8dbb3", "735c43", 4, 12))
	theme.set_stylebox("tab_selected", "TabContainer", _style("fff9e6", "735c43", 4, 10))
	theme.set_stylebox("tab_unselected", "TabContainer", _style("8bd0cc", "467574", 4, 10))
	theme.set_stylebox("tab_hovered", "TabContainer", _style("bde9da", "467574", 4, 10))
	theme.set_color("font_selected_color", "TabContainer", Color("314b32"))
	theme.set_color("font_unselected_color", "TabContainer", Color("526347"))
	theme.set_color("font_hovered_color", "TabContainer", Color("314b32"))
	for tab_type in ["TabBar", "TabContainer"]:
		theme.set_stylebox("tab_selected", tab_type, _style("fff9e6", "735c43", 4, 10))
		theme.set_stylebox("tab_unselected", tab_type, _style("8bd0cc", "467574", 4, 10))
		theme.set_stylebox("tab_hovered", tab_type, _style("bde9da", "467574", 4, 10))
		theme.set_color("font_selected_color", tab_type, Color("314b32"))
		theme.set_color("font_unselected_color", tab_type, Color("526347"))
		theme.set_color("font_hovered_color", tab_type, Color("314b32"))
	for state_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		theme.set_color(state_name, "OptionButton", Color("4b4935"))
	theme.set_color("font_disabled_color", "OptionButton", Color("827d71"))
	theme.set_stylebox("panel", "PopupMenu", _style("fff9e6", "735c43", 4, 8))
	theme.set_stylebox("hover", "PopupMenu", _style("e4edbf", "e4edbf", 2, 4))
	theme.set_color("font_color", "PopupMenu", Color("344a37"))
	theme.set_color("font_hover_color", "PopupMenu", Color("344a37"))
	theme.set_stylebox("panel", "Window", _style("fff9e6", "735c43", 5, 16))
	self.theme = theme
	var background := ColorRect.new()
	background.color = Color("e5d6a9")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(side, 14)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", _style("4c9b76", "315e48", 5, 10))
	root.add_child(top)
	var top_contents := VBoxContainer.new()
	top.add_child(top_contents)
	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 24)
	title_label.add_theme_color_override("font_color", Color("fff8d8"))
	top_contents.add_child(title_label)
	info_label = Label.new()
	info_label.add_theme_font_size_override("font_size", 16)
	info_label.add_theme_color_override("font_color", Color("e7f4c9"))
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top_contents.add_child(info_label)
	pages = TabContainer.new()
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(pages)
	home_box = _make_page("社团主页")
	members_box = _make_page("成员资料")
	plan_box = _make_page("每周计划")
	schedule_box = _make_page("赛事日历")
	finance_box = _make_page("社团财务")
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 8)
	root.add_child(controls)
	advance_button = Button.new()
	advance_button.text = "▶  推进一周"
	advance_button.add_theme_stylebox_override("normal", _style("e8914c", "a65430", 4, 10))
	advance_button.add_theme_stylebox_override("hover", _style("f5ae68", "a65430", 4, 10))
	advance_button.add_theme_color_override("font_color", Color("392b20"))
	advance_button.pressed.connect(_advance_week)
	controls.add_child(advance_button)
	_add_button(controls, "保存", _save_game)
	_add_button(controls, "读取", _load_game)
	_add_button(controls, "新游戏", _confirm_new_game)

func _make_page(page_name: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = page_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pages.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	scroll.add_child(box)
	return box

func _confirm_new_game() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "开始新游戏"
	dialog.dialog_text = "开始新游戏并在推进后覆盖现有自动存档？"
	dialog.confirmed.connect(_new_game)
	dialog.canceled.connect(dialog.queue_free)
	dialog.confirmed.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()

func _clear_box(box: VBoxContainer) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()

func _label(text: String, size: int = 18) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _card(parent: Container) -> VBoxContainer:
	var card := PanelContainer.new()
	parent.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)
	return box

func _add_button(parent: Control, label: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = label
	button.pressed.connect(callback)
	parent.add_child(button)

func _date_text() -> String:
	var index: int = int(state.week) - 1
	return "%s%s" % [MONTHS[int(index / 4)], WEEK_NAMES[index % 4]]

func _is_holiday(week: int) -> bool:
	return (week >= 21 and week <= 24) or week >= 41

func _refresh() -> void:
	title_label.text = "橄榄球校园社团物语    ·    第 %d 学年  %s" % [int(state.year), _date_text()]
	info_label.text = "经费  %d     知名度  %d     战绩  %d 胜 %d 负" % [int(state.funds), int(state.fame), int(state.wins), int(state.losses)]
	_clear_box(home_box)
	var home_layout := HBoxContainer.new()
	home_layout.add_theme_constant_override("separation", 12)
	home_box.add_child(home_layout)
	var overview := _card(home_layout)
	overview.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scene_title := _label("▣  社团活动室", 22)
	scene_title.add_theme_color_override("font_color", Color("375e46"))
	overview.add_child(scene_title)
	campus_view = preload("res://scripts/campus_view.gd").new()
	campus_view.custom_minimum_size = Vector2(300, 300)
	overview.add_child(campus_view)
	campus_view.set_club(state.members, int(state.week), float(config.min_participation))
	overview.add_child(_label("%s\n成员 %d 人   ·   下场比赛：%s" % [_week_description(), state.members.size(), _next_match_text()], 16))
	var sidebar := VBoxContainer.new()
	sidebar.custom_minimum_size.x = 290
	sidebar.add_theme_constant_override("separation", 10)
	home_layout.add_child(sidebar)
	var notices := _card(sidebar)
	var notice_title := _label("◆  本周提醒", 20)
	notice_title.add_theme_color_override("font_color", Color("a45432"))
	notices.add_child(notice_title)
	notices.add_child(_label(_plan_warning(), 16))
	var news := _card(sidebar)
	var news_title := _label("◆  社团动态", 20)
	news_title.add_theme_color_override("font_color", Color("39866d"))
	news.add_child(news_title)
	for i in range(maxi(0, state.messages.size() - 4), state.messages.size()):
		news.add_child(_label("• " + str(state.messages[i]), 16))
	_refresh_members()
	_refresh_plan()
	_refresh_schedule()
	_refresh_finance()
	advance_button.disabled = bool(state.match_pending)

func _refresh_schedule() -> void:
	_clear_box(schedule_box)
	schedule_box.add_child(_label("学年日历", 22))
	schedule_box.add_child(_label("当前赛程为开发占位；完整联赛与对手将在下一阶段加入。"))
	for event in [["九月", "开学与省内预选"], ["十月第一周", "社团招新"], ["十月第二周、十一月第二及第四周", "省内赛（占位）"], ["十二月第四周", "全国赛（占位）"], ["一月第四周", "秋季期末考试"], ["二月", "寒假"], ["六月第四周", "春季期末考试与毕业"], ["七月至八月", "暑假；八月第四周年度拨款"]]:
		var card := _card(schedule_box)
		card.add_child(_label("%s    %s" % [event[0], event[1]]))

func _refresh_finance() -> void:
	_clear_box(finance_box)
	finance_box.add_child(_label("经费概览", 22))
	var card := _card(finance_box)
	card.add_child(_label("当前余额  %d" % int(state.funds), 24))
	card.add_child(_label("本周预计支出  %d\n学期每名成员基础开销  %d\n活动费用按参与人数和各活动配置计算；详见每周计划。" % [_planned_cost(), int(config.weekly_member_cost)]))
	var annual := _card(finance_box)
	annual.add_child(_label("年度收入估算", 21))
	annual.add_child(_label("按当前 %d 名成员估算学校拨款 %d。实际以八月第四周仍在校人数为准。" % [state.members.size(), int(config.annual_base_grant) + int(config.annual_grant_per_member) * state.members.size()]))
	annual.add_child(_label("赞助目前在年度结算时自动选择符合条件的最高金额，正式洽谈将在后续实现。"))

func _refresh_members() -> void:
	_clear_box(members_box)
	members_box.add_child(_label("社团成员", 23))
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 10)
	members_box.add_child(controls)
	var filter_label := _label("位置", 17)
	filter_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	controls.add_child(filter_label)
	var filter := OptionButton.new()
	var positions := ["全部", "QB", "WR", "RB", "DB", "K4", "管理", "已离开"]
	for position in positions:
		filter.add_item(position)
	filter.select(maxi(positions.find(member_filter), 0))
	filter.item_selected.connect(func(index: int):
		member_filter = positions[index]
		_refresh_members()
	)
	controls.add_child(filter)
	var sort_label := _label("排序", 17)
	sort_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	controls.add_child(sort_label)
	var order := OptionButton.new()
	var sorts := ["综合能力", "传球", "接球", "速度", "敏捷", "防守意识", "体能", "组织", "宣传", "财务", "外联", "后勤", "学业辅导", "GPA", "年级"]
	for item in sorts:
		order.add_item(item)
	order.select(maxi(sorts.find(member_sort), 0))
	order.item_selected.connect(func(index: int):
		member_sort = sorts[index]
		_refresh_members()
	)
	controls.add_child(order)
	members_box.add_child(_label("选择卡牌查看详情  ·  综合能力为六维平均值", 15))
	member_grid = GridContainer.new()
	member_grid.columns = 3
	member_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	member_grid.add_theme_constant_override("h_separation", 10)
	member_grid.add_theme_constant_override("v_separation", 10)
	members_box.add_child(member_grid)
	var displayed: Array = []
	if member_filter == "已离开":
		for item in state.get("alumni", []):
			displayed.append(item.member)
	else:
		for member in state.members:
			if member_filter == "全部" or str(member.role) == member_filter:
				displayed.append(member)
	displayed.sort_custom(func(left, right):
		var left_value := _sort_value(left)
		var right_value := _sort_value(right)
		return str(left.name) < str(right.name) if is_equal_approx(left_value, right_value) else left_value > right_value
	)
	if displayed.is_empty():
		members_box.add_child(_label("当前没有符合条件的成员。", 18))
	for member in displayed:
		_add_member_card(member)

func _average_stats(member: Dictionary) -> float:
	var values: Array = member.stats.values()
	if values.is_empty():
		return 0.0
	var total := 0.0
	for value in values:
		total += float(value)
	return total / values.size()

func _sort_value(member: Dictionary) -> float:
	if member_sort == "综合能力":
		return _average_stats(member)
	if member_sort == "GPA":
		return float(member.gpa)
	if member_sort == "年级":
		return float(member.year)
	return float(member.stats.get(member_sort, -1.0))

func _add_member_card(member: Dictionary) -> void:
	var button := Button.new()
	button.custom_minimum_size = Vector2(250, 136)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_stylebox_override("normal", _style("fff9e7", "a58b62", 0, 10))
	button.add_theme_stylebox_override("hover", _style("fff0c5", "ba8242", 0, 10))
	button.pressed.connect(_show_member_data.bind(member))
	member_grid.add_child(button)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 11
	row.offset_top = 9
	row.offset_right = -11
	row.offset_bottom = -9
	row.add_theme_constant_override("separation", 10)
	button.add_child(row)
	var portrait = preload("res://scripts/avatar.gd").new()
	portrait.custom_minimum_size = Vector2(68, 68)
	portrait.set_member(member)
	row.add_child(portrait)
	var info := VBoxContainer.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	info.add_child(_label("%s  ·  %s" % [member.name, member.role], 19))
	info.add_child(_label("%d年级  |  天赋 %s" % [int(member.year), member.talent], 15))
	info.add_child(_label("综合 %.0f   GPA %.2f" % [_average_stats(member), float(member.gpa)], 15))
	var status := "强制学习" if float(member.gpa) < float(config.min_participation) else "疲劳 %.0f · 士气 %.0f" % [float(member.fatigue), float(member.morale)]
	info.add_child(_label(status, 15))

func _detail_label(text: String, size: int = 18) -> Label:
	var result := _label(text, size)
	result.autowrap_mode = TextServer.AUTOWRAP_OFF
	return result

func _record_text(title: String, record: Dictionary) -> String:
	return "%s：出场 %d  胜场 %d  活动 %d  团建 %d" % [title, int(record.appearances), int(record.wins), int(record.activities), int(record.bonding)]

func _show_member(index: int) -> void:
	_show_member_data(state.members[index])

func _show_member_data(member: Dictionary) -> void:
	var dialog := AcceptDialog.new()
	dialog.title = str(member.name) + " · 学生档案"
	dialog.min_size = Vector2i(580, 480)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(540, 380)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dialog.add_child(scroll)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	content.custom_minimum_size = Vector2(510, 0)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	content.add_child(top)
	var portrait = preload("res://scripts/avatar.gd").new()
	portrait.custom_minimum_size = Vector2(96, 96)
	portrait.set_member(member)
	top.add_child(portrait)
	var bio := VBoxContainer.new()
	bio.custom_minimum_size.x = 390
	bio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(bio)
	bio.add_child(_detail_label("%s    %s" % [member.name, member.role], 22))
	bio.add_child(_detail_label("%d 年级   ·   天赋 %s   ·   综合 %.1f" % [int(member.year), member.talent, _average_stats(member)], 16))
	bio.add_child(_detail_label("GPA %.2f   ·   疲劳 %.0f   ·   士气 %.0f / 100" % [float(member.gpa), float(member.fatigue), float(member.morale)], 16))
	content.add_child(_detail_label("特性：%s  —  %s" % [member.get("trait_name", "无"), member.trait_description], 16))
	content.add_child(_label("最近活动：" + str(member.get("last_activity_result", "暂无结算记录")), 16))
	content.add_child(_detail_label("能力详情", 19))
	for key in member.stats:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		content.add_child(line)
		var stat_name := _detail_label(str(key), 16)
		stat_name.custom_minimum_size.x = 85
		stat_name.autowrap_mode = TextServer.AUTOWRAP_OFF
		line.add_child(stat_name)
		var bar := ProgressBar.new()
		bar.max_value = 100
		bar.value = float(member.stats[key])
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(180, 16)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_theme_stylebox_override("background", _style("e8dfc8", "b7a98e", 0, 0))
		bar.add_theme_stylebox_override("fill", _style("78bd83", "5b9b69", 0, 0))
		line.add_child(bar)
		var stat_value := _detail_label("%.0f" % float(member.stats[key]), 16)
		stat_value.autowrap_mode = TextServer.AUTOWRAP_OFF
		stat_value.custom_minimum_size.x = 35
		line.add_child(stat_value)
	content.add_child(_detail_label("个人赛季与生涯", 19))
	content.add_child(_detail_label(_record_text("本学年", member.season_stats), 16))
	content.add_child(_detail_label(_record_text("生涯累计", member.career_stats), 16))
	for season in member.past_seasons:
		content.add_child(_detail_label(_record_text("第%d学年" % int(season.year), season.record), 16))
	content.add_child(_detail_label("人物履历", 19))
	for entry in member.history:
		content.add_child(_label("• " + str(entry), 16))
	dialog.confirmed.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(620, 570))

func _available_activities(member: Dictionary) -> Array:
	var result: Array = []
	for action in activities:
		if action.roles == "all" or (action.roles == "manager" and member.role == "管理") or (action.roles == "player" and member.role != "管理"):
			result.append(action)
	return result

func _effective_action(member: Dictionary, week: int) -> String:
	if _is_holiday(week):
		return "休息"
	if float(member.gpa) < float(config.min_participation) or week in [20, 40]:
		return "学习"
	if week in [6, 10, 12, 16]:
		return "休息" if member.role == "管理" else "比赛"
	var selected := str(member.get("plan", "学习"))
	for action in _available_activities(member):
		if action.name == selected:
			return selected
	return "学习"

func _refresh_plan() -> void:
	_clear_box(plan_box)
	plan_box.add_child(_label("每周计划  ·  每人安排一项活动", 22))
	var help := _label("费用固定；收益受天赋、能力、士气、疲劳及随机波动影响。假期、考试和比赛覆盖个人安排。", 16)
	plan_box.add_child(help)
	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 12)
	plan_box.add_child(toolbar)
	var auto := Button.new()
	auto.text = "自动分配本周"
	auto.pressed.connect(_auto_assign)
	toolbar.add_child(auto)
	var rules := _label("优先强制学习 → 高疲劳休息 → GPA预警学习 → 赛前恢复 → 位置训练", 15)
	rules.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toolbar.add_child(rules)
	plan_summary = _label(_plan_warning(), 16)
	plan_box.add_child(plan_summary)
	var week: int = int(state.week)
	for i in range(state.members.size()):
		var member: Dictionary = state.members[i]
		var row_box := _card(plan_box)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row_box.add_child(row)
		var info := _detail_label("%s  ·  %s   GPA %.2f   疲劳 %.0f   士气 %.0f" % [member.name, member.role, float(member.gpa), float(member.fatigue), float(member.morale)], 16)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var choices := _available_activities(member)
		var selector := OptionButton.new()
		var selected := 0
		for j in range(choices.size()):
			selector.add_item(choices[j].name)
			if choices[j].name == member.plan:
				selected = j
		selector.select(selected)
		selector.custom_minimum_size.x = 160
		var effective := _effective_action(member, week)
		var locked := _is_holiday(week) or week in [6, 10, 12, 16, 20, 40] or float(member.gpa) < float(config.min_participation)
		selector.disabled = locked
		selector.item_selected.connect(_set_plan.bind(i, choices))
		row.add_child(selector)
		var explanation := "实际：%s" % effective
		if effective == "学习" and float(member.gpa) < float(config.min_participation) and not _is_holiday(week):
			explanation += "（GPA不足，强制学习）"
		elif effective == "比赛":
			explanation += "（比赛周）"
		elif activities_by_name.has(effective):
			var data: Dictionary = activities_by_name[effective]
			explanation += " · %s · 费用 %d · 随机浮动 ±%d%%" % [data.description, int(data.cost), roundi(float(activity_scaling.random_spread) * 100.0)]
		row_box.add_child(_label(explanation, 15))

func _set_plan(selected: int, index: int, choices: Array) -> void:
	state.members[index].plan = choices[selected].name
	_refresh_plan()
	_refresh_finance()
	if is_instance_valid(campus_view):
		campus_view.set_club(state.members, int(state.week), float(config.min_participation))

func _auto_assign() -> void:
	var week: int = int(state.week)
	if _is_holiday(week) or week in [6, 10, 12, 16, 20, 40]:
		_message("本周活动由假期、考试或比赛统一安排；自动分配未改动个人计划。")
		_refresh()
		return
	var budget := maxi(0, int(state.funds) - int(config.weekly_member_cost) * state.members.size())
	var next_is_match := week + 1 in [6, 10, 12, 16]
	var manager_publicity_used := false
	for member in state.members:
		var action := "学习"
		if float(member.gpa) < float(config.min_participation):
			action = "学习"
		elif float(member.fatigue) >= AUTO_FATIGUE:
			action = "休息"
		elif float(member.gpa) < AUTO_GPA:
			action = "学习"
		elif next_is_match and float(member.fatigue) >= AUTO_PREMATCH_FATIGUE:
			action = "休息"
		elif member.role == "管理":
			if not manager_publicity_used and activities_by_name.has("宣传"):
				action = "宣传"
				manager_publicity_used = true
			else:
				action = "社团组织"
		else:
			var role_plan := {"QB": "传球训练", "WR": "接球训练", "RB": "速度训练", "DB": "防守训练", "K4": "敏捷训练"}
			action = role_plan.get(str(member.role), "综合训练")
		if not activities_by_name.has(action):
			action = "学习"
		var cost := int(activities_by_name[action].cost)
		if cost > budget:
			action = "休息"
			cost = 0
		member.plan = action
		budget -= cost
	_message("已按疲劳、GPA、赛程、位置和预算分配本周活动；可继续手动调整。")
	_refresh()

func _next_match_text() -> String:
	for match_week in [6, 10, 12, 16]:
		if match_week >= int(state.week):
			return "%s%s（占位赛程）" % [MONTHS[int((match_week - 1) / 4)], WEEK_NAMES[(match_week - 1) % 4]]
	return "本学年暂无比赛（占位赛程）"

func _planned_cost() -> int:
	var week: int = state.week
	if _is_holiday(week):
		return 0
	var cost: int = int(config.weekly_member_cost) * state.members.size()
	for member in state.members:
		var action := _effective_action(member, week)
		if week not in [20, 40, 6, 10, 12, 16] and float(member.gpa) >= float(config.min_participation) and activities_by_name.has(action):
			cost += int(activities_by_name[action].cost)
	return cost

func _plan_warning() -> String:
	var lines: Array[String] = []
	lines.append("本周预计支出 %d，经费 %d。" % [_planned_cost(), int(state.funds)])
	if int(state.funds) < _planned_cost():
		lines.append("经费不足，请调整活动；基础开销仍需支付。")
	if _is_holiday(int(state.week)):
		lines.append("假期统一休息，计划暂停。")
	elif int(state.week) in [20, 40]:
		lines.append("考试周统一学习，计划暂停。")
	elif int(state.week) in [6, 10, 12, 16]:
		lines.append("比赛周：合格球员参加比赛，管理人员休息，强制学习人员继续学习；其他计划暂停。")
	var forced := 0
	var risk := 0
	var low_morale := 0
	for member in state.members:
		if float(member.morale) <= float(morale_config.low_morale_threshold):
			low_morale += 1
		if float(member.gpa) < float(config.min_participation):
			forced += 1
		elif float(member.gpa) < float(config.min_participation) + 0.15:
			risk += 1
	if forced > 0 or risk > 0:
		lines.append("%d 人强制学习；%d 人 GPA 接近门槛。" % [forced, risk])
	if low_morale > 0:
		lines.append("%d 人士气偏低；降至 0 时将离开社团。" % low_morale)
	return "\n".join(lines)

func _week_description() -> String:
	var week: int = state.week
	if week == 20 or week == 40:
		return "本周：期末考试（统一学习）"
	if _is_holiday(week):
		return "本周：假期休息"
	if week == 5:
		return "本周：招新（原型自动招募）"
	if week == 6 or week == 10 or week == 12 or week == 16:
		return "本周：比赛，推进后需要临场决策"
	return "本周：安排社团活动"

func _message(message: String) -> void:
	state.messages.append(message)
	while state.messages.size() > 20:
		state.messages.pop_front()

func _advance_week() -> void:
	var week: int = state.week
	if week == 6 or week == 10 or week == 12 or week == 16:
		if state.funds < int(config.weekly_member_cost) * state.members.size():
			_message("经费不足，无法承担本周社团开销。")
			_refresh()
			return
		state.match_pending = true
		_show_match_choice()
		_refresh()
		return
	_resolve_week(false)

# One random roll is shared by the positive effects of this member's activity.
# Costs and negative GPA/fatigue changes remain fixed and predictable.
func _activity_aptitude(member: Dictionary, data: Dictionary, stat_key: String) -> float:
	var key := stat_key
	if not member.stats.has(key):
		match str(data.id):
			"study": key = "学业辅导" if member.role == "管理" else "防守意识"
			"rest": key = "后勤" if member.role == "管理" else "体能"
			"bonding": key = "组织" if member.role == "管理" else "接球"
	return float(member.stats.get(key, _average_stats(member)))

func _activity_factor(member: Dictionary, aptitude: float, roll: float, training: bool) -> float:
	var base := 1.0 + float(activity_scaling.attribute_weight) * (aptitude - 50.0) / 50.0
	base += float(activity_scaling.morale_weight) * (float(member.morale) - 50.0) / 50.0
	base -= float(activity_scaling.fatigue_penalty) * float(member.fatigue) / 100.0
	base = clampf(base, 0.5, 1.5)
	var talent: float = float(config.get("talent_" + str(member.talent).to_lower() + "_multiplier", 1.0))
	var talent_factor: float = talent if training else 1.0 + (talent - 1.0) * float(activity_scaling.non_training_talent_weight)
	return base * talent_factor * roll

func _resolve_week(match_played: bool) -> void:
	var week: int = state.week
	var holiday := _is_holiday(week)
	var exam := week == 20 or week == 40
	var expense := _planned_cost()
	if state.funds < expense:
		_message("经费不足：本周活动无法执行。请选择新游戏或读取存档。")
		_refresh()
		return
	state.funds -= expense
	var fame_gained := 0
	for member in state.members:
		var action := _effective_action(member, week)
		var forced: bool = not holiday and float(member.gpa) < float(config.min_participation)
		if action == "比赛" and not match_played:
			action = "休息"
		if action == "比赛":
			member.gpa = maxf(0.0, float(member.gpa) - float(config.activity_loss))
			member.fatigue = minf(float(config.fatigue_max), float(member.fatigue) + float(config.match_gain))
			member.last_activity_result = "%s：参与比赛。" % _date_text()
			continue
		var data: Dictionary = activities_by_name[action]
		var stat_key: String = data.stat
		if stat_key == "role":
			var available_stats: Array = MANAGER_STATS if member.role == "管理" else PLAYER_STATS
			stat_key = available_stats.pick_random()
		var aptitude := _activity_aptitude(member, data, stat_key)
		var spread: float = activity_scaling.random_spread
		var roll := randf_range(1.0 - spread, 1.0 + spread)
		var factor := _activity_factor(member, aptitude, roll, false)
		var training_factor := _activity_factor(member, aptitude, roll, true)
		var results: Array[String] = []
		if not holiday and not exam and not forced and not match_played and action not in ["学习", "休息"]:
			member.season_stats.activities += 1
			member.career_stats.activities += 1
			if data.id == "bonding":
				member.season_stats.bonding += 1
				member.career_stats.bonding += 1
				var morale_delta := _change_morale(member, float(morale_config.bonding_morale) * factor, "参加社团团建")
				results.append("士气 %s" % _signed(morale_delta))
		var gpa_base: float = float(config.forced_study_gain) if forced else float(data.gpa)
		var before_gpa := float(member.gpa)
		member.gpa = clampf(before_gpa + gpa_base * (factor if gpa_base > 0 else 1.0), 0.0, float(config.gpa_max))
		var actual_gpa := float(member.gpa) - before_gpa
		if absf(actual_gpa) >= 0.001:
			results.append("GPA %.3f" % actual_gpa)
		var before_fatigue := float(member.fatigue)
		var fatigue_base: float = float(data.fatigue)
		member.fatigue = clampf(before_fatigue + fatigue_base * (factor if fatigue_base < 0 else 1.0), 0.0, float(config.fatigue_max))
		var actual_fatigue := float(member.fatigue) - before_fatigue
		if absf(actual_fatigue) >= 0.01:
			results.append("疲劳 %.1f" % actual_fatigue)
		if member.stats.has(stat_key) and float(data.growth) > 0:
			var cap: float = float(config.get("talent_" + str(member.talent).to_lower() + "_cap", 75.0))
			var before_stat: float = member.stats[stat_key]
			var growth: float = float(data.growth) * float(member.get("training_multiplier", 1.0)) * training_factor
			member.stats[stat_key] = maxf(before_stat, minf(cap, before_stat + growth))
			results.append("%s +%.2f" % [stat_key, float(member.stats[stat_key]) - before_stat])
		if not forced and not holiday and not exam and not match_played and float(data.fame) > 0:
			var individual_fame := maxi(1, roundi(float(data.fame) * factor))
			fame_gained += individual_fame
			results.append("知名度 +%d" % individual_fame)
		member.last_activity_result = "%s %s：%s" % [_date_text(), action, "，".join(results) if not results.is_empty() else "无数值变化"]
	if fame_gained > 0:
		state.fame += fame_gained
		_message("本周宣传增加知名度 %d。" % fame_gained)
	_remove_departed()
	if not holiday:
		_maybe_morale_event()
	_remove_departed()
	if week == 5:
		var recruit := _make_member("WR", 1)
		_history(recruit, "通过招新加入社团")
		state.members.append(recruit)
		_message("招新完成：一名 WR 新生加入社团。")
	if week == 40:
		var remaining: Array = []
		for member in state.members:
			if int(member.year) >= 4:
				_history(member, "毕业离开学校")
				_archive_member(member, "毕业")
				_message("%s 毕业了。感谢这四年的陪伴！" % member.name)
			else:
				member.year += 1
				remaining.append(member)
		state.members = remaining
	if week == 48:
		for member in state.members:
			member.past_seasons.append({"year": int(state.year), "record": member.season_stats.duplicate(true)})
			member.season_stats = _empty_record()
		var best_sponsor: Dictionary = {}
		for sponsor in sponsors:
			if state.fame >= sponsor.min_fame and (best_sponsor.is_empty() or sponsor.payment > best_sponsor.payment):
				best_sponsor = sponsor
		if not best_sponsor.is_empty():
			state.funds += int(best_sponsor.payment)
			_message("获得赞助：%s，收入 %d。" % [best_sponsor.name, int(best_sponsor.payment)])
		var grant: int = int(config.annual_base_grant) + int(config.annual_grant_per_member) * state.members.size()
		state.funds += grant
		_message("年度学校拨款到账：%d。" % grant)
	_message("%s结束，支出 %d。" % [_date_text(), expense])
	state.week += 1
	if state.week > int(config.weeks_per_year):
		state.week = 1
		state.year += 1
	_save_game(false)
	_refresh()

func _show_match_choice() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "比赛关键回合"
	dialog.dialog_text = "比分接近，进攻进入关键回合。选择战术：\n稳妥短传成功率较高；长传风险更大，成功可获得更多知名度。"
	dialog.ok_button_text = "稳妥短传"
	dialog.cancel_button_text = "高风险长传"
	dialog.confirmed.connect(func(): _finish_match(false))
	dialog.canceled.connect(func(): _finish_match(true))
	dialog.close_requested.connect(func(): _finish_match(false))
	add_child(dialog)
	dialog.popup_centered(Vector2i(650, 250))

func _signed(value: float) -> String:
	return ("+" if value > 0 else "") + (str(int(roundf(value))) if is_equal_approx(value, roundf(value)) else "%.1f" % value)

func _change_morale(member: Dictionary, delta: float, reason: String) -> float:
	var previous: float = float(member.morale)
	member.morale = clampf(previous + delta, 0.0, 100.0)
	var actual := float(member.morale) - previous
	_history(member, "%s（士气 %s）" % [reason, _signed(actual)])
	return actual

func _maybe_morale_event() -> void:
	if state.members.is_empty() or randf() >= float(morale_config.weekly_event_chance):
		return
	var weight := 0.0
	for event in morale_events:
		weight += float(event.weight)
	var roll := randf() * weight
	var chosen: Dictionary = morale_events.back()
	for event in morale_events:
		roll -= float(event.weight)
		if roll < 0:
			chosen = event
			break
	var member: Dictionary = state.members.pick_random()
	var actual := _change_morale(member, float(chosen.delta), "%s：%s" % [chosen.title, chosen.description])
	_message("%s：%s，%s（士气 %s）。" % [chosen.title, member.name, chosen.description, _signed(actual)])

func _archive_member(member: Dictionary, reason: String) -> void:
	if not state.has("alumni"):
		state.alumni = []
	state.alumni.append({"reason": reason, "member": member.duplicate(true)})

func _remove_departed() -> void:
	var remaining: Array = []
	for member in state.members:
		if float(member.morale) <= 0:
			_history(member, "士气归零，离开社团")
			_archive_member(member, "士气归零")
			_message("%s 的士气归零，决定离开社团。" % member.name)
		else:
			remaining.append(member)
	state.members = remaining

func _finish_match(risky: bool) -> void:
	if not bool(state.match_pending):
		return
	state.match_pending = false
	var available := 0
	for member in state.members:
		if member.role != "管理" and float(member.gpa) >= float(config.min_participation):
			available += 1
	var played := available >= 5
	var won := played and randf() < (0.45 if risky else 0.65)
	if not played:
		state.losses += 1
		_message("可出场球员不足 5 人，比赛弃权。")
	elif won:
		state.wins += 1
		state.fame += 30 if risky else 15
		_message("%s成功！球队赢得比赛。" % ("长传" if risky else "短传"))
	else:
		state.losses += 1
		_message("%s未能奏效，球队遗憾落败。" % ("长传" if risky else "短传"))
	for member in state.members:
		if played and member.role != "管理" and float(member.gpa) >= float(config.min_participation):
			member.season_stats.appearances += 1
			member.career_stats.appearances += 1
			if won:
				member.season_stats.wins += 1
				member.career_stats.wins += 1
		_change_morale(member, float(morale_config.win_morale if won else morale_config.loss_morale), "球队获胜" if won else ("球队失利" if played else "球队弃权"))
	_resolve_week(played)

func _save_game(show_message: bool = true) -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		_message("保存失败。")
	else:
		file.store_string(JSON.stringify(state))
		if show_message:
			_message("存档已保存到本机。")
	if show_message:
		_refresh()

func _load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		_message("尚无存档。")
		_refresh()
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var loaded = JSON.parse_string(file.get_as_text()) if file != null else null
	if not loaded is Dictionary or not loaded.has("members") or not loaded.has("week"):
		_message("存档无法读取。")
	else:
		state = loaded
		if not state.has("alumni"):
			state.alumni = []
		_migrate_members()
		state.match_pending = false
		_message("存档已读取。")
	_refresh()
