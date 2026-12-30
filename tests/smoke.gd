extends SceneTree
func _initialize():
	call_deferred("run_tests")
func run_tests():
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.morale_config.weekly_event_chance = 0.0
	assert(game.state.members.size() == 11)
	assert(game.member_grid.get_child_count() == 11)
	game.member_filter = "QB"
	game._refresh_members()
	assert(game.member_grid.get_child_count() == 1)
	game.member_filter = "全部"
	game.member_sort = "GPA"
	game._refresh_members()
	assert(game._sort_value(game.state.members[0]) == game.state.members[0].gpa)
	assert(game.state.members[0].has("avatar_seed"))
	assert(game.campus_view.actors.size() == 6)
	game.state.members[0].plan = "训练"
	game.campus_view.set_club(game.state.members, 1, 2.5)
	assert(game.campus_view.actors[0].action == "训练")
	game.campus_view.set_club(game.state.members, 20, 2.5)
	assert(game.campus_view.actors[0].action == "学习")
	game.campus_view.set_club(game.state.members, 21, 2.5)
	assert(game.campus_view.actors[0].action == "休息")
	var member = game.state.members[0]
	member.gpa = 2.4
	member.plan = "训练"
	var before = member.gpa
	game._resolve_week(false)
	assert(member.gpa > before)
	assert(game.state.week == 2)
	game.state.members[1].plan = "宣传"
	var fame = game.state.fame
	game._resolve_week(false)
	assert(game.state.fame > fame)
	game.state.week = 21
	member.fatigue = 50
	game._resolve_week(false)
	assert(member.fatigue < 50)
	game._save_game(false)
	game._load_game()
	assert(game.state.week == 22)
	print("PASS: scene states, forced study, individual publicity, holiday, save/load")
	quit()
