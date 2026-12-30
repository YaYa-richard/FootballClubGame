extends SceneTree
func _initialize():
	call_deferred("run_tests")
func run_tests():
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.morale_config.weekly_event_chance = 0.0
	var first: Dictionary = game.state.members[0]
	var second: Dictionary = game.state.members[1]
	first.talent = "A"
	second.talent = "SS"
	first.morale = 50.0
	second.morale = 90.0
	first.fatigue = 0.0
	second.fatigue = 0.0
	first.stats["传球"] = 40.0
	second.stats["传球"] = 70.0
	var first_factor: float = game._activity_factor(first, 40.0, 1.0, true)
	var second_factor: float = game._activity_factor(second, 70.0, 1.0, true)
	assert(second_factor > first_factor)
	assert(game._activity_factor(first, 40.0, 1.1, true) > game._activity_factor(first, 40.0, 0.9, true))
	first.plan = "传球训练"
	second.plan = "传球训练"
	var first_before: float = first.stats["传球"]
	var second_before: float = second.stats["传球"]
	var preview_cost: int = game._planned_cost()
	var initial_funds: int = game.state.funds
	game.activity_scaling.random_spread = 0.0
	game._resolve_week(false)
	assert(is_equal_approx(float(first.stats["传球"]) - first_before, 1.5 * first_factor * float(first.training_multiplier)))
	assert(is_equal_approx(float(second.stats["传球"]) - second_before, 1.5 * second_factor * float(second.training_multiplier)))
	assert(game.state.funds == initial_funds - preview_cost)
	assert(str(first.last_activity_result).contains("传球"))
	game.state.week = 2
	first.stats["传球"] = 90.0
	first.plan = "传球训练"
	game._resolve_week(false)
	assert(first.stats["传球"] == 90.0)
	first.plan = "学习"
	first.gpa = 3.0
	first.fatigue = 50.0
	first.morale = 50.0
	game.state.week = 3
	var before_gpa: float = first.gpa
	game._resolve_week(false)
	assert(first.gpa > before_gpa and first.fatigue < 50.0)
	print("PASS: aptitude, talent, morale, random bounds, deterministic costs, caps and study")
	quit()
