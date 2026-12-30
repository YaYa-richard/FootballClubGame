extends SceneTree
func _initialize():
	call_deferred("run_tests")
func run_tests():
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.morale_config.weekly_event_chance = 0.0
	game.state.week = 1
	game.state.members[0].gpa = 2.3
	game.state.members[0].fatigue = 95.0
	game.state.members[1].fatigue = 65.0
	game.state.members[2].gpa = 2.7
	game.state.members[3].fatigue = 0.0
	game._auto_assign()
	assert(game.state.members[0].plan == "学习")
	assert(game.state.members[1].plan == "休息")
	assert(game.state.members[2].plan == "学习")
	assert(game.state.members[3].plan == "接球训练")
	game.state.week = 5
	game.state.members[3].fatigue = 45.0
	game._auto_assign()
	assert(game.state.members[3].plan == "休息")
	game.state.week = 1
	game.state.funds = int(game.config.weekly_member_cost) * game.state.members.size()
	game._auto_assign()
	assert(game._planned_cost() <= game.state.funds)
	game.state.funds = 30000
	game.state.members[3].fatigue = 0.0
	game.state.members[3].plan = "接球训练"
	var before = float(game.state.members[3].stats["接球"])
	var cost = game._planned_cost()
	game._resolve_week(false)
	assert(float(game.state.members[3].stats["接球"]) > before)
	assert(game.state.funds == 30000 - cost)
	game.state.week = 20
	assert(game._effective_action(game.state.members[3], 20) == "学习")
	game.state.week = 21
	assert(game._effective_action(game.state.members[3], 21) == "休息")
	game.state.week = 6
	assert(game._effective_action(game.state.members[3], 6) == "比赛")
	print("PASS: auto priority, pre-match recovery, budget, targeted growth, costs and overrides")
	quit()
