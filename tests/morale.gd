extends SceneTree
func _initialize():
	call_deferred("run_tests")
func run_tests():
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.morale_config.weekly_event_chance = 0.0
	for key in game.activity_scaling:
		game.activity_scaling[key] = 0.0
	var member: Dictionary = game.state.members[0]
	var manager: Dictionary = game.state.members.back()
	assert(member.morale == 70.0)
	assert(member.history.size() == 1)
	member.morale = 40.0
	member.plan = "社团团建"
	var cost: int = game._planned_cost()
	var funds: int = game.state.funds
	game._resolve_week(false)
	assert(member.morale == 52.0)
	assert(member.season_stats.bonding == 1)
	assert(member.career_stats.activities == 1)
	assert(game.state.funds == funds - cost)
	game.state.week = 6
	game.state.match_pending = true
	var previous_morale: float = member.morale
	game._finish_match(false)
	assert(member.season_stats.appearances == 1)
	assert(member.career_stats.appearances == 1)
	assert(manager.career_stats.appearances == 0)
	assert(member.morale == previous_morale + (8.0 if game.state.wins == 1 else -5.0))
	assert(member.career_stats.wins == game.state.wins)
	game.state.week = 48
	game._resolve_week(false)
	assert(member.past_seasons.size() == 1)
	assert(member.past_seasons[0].record.appearances == 1)
	assert(member.season_stats.appearances == 0)
	assert(member.career_stats.appearances == 1)
	game.state.week = 1
	game._change_morale(member, -100, "测试")
	game._remove_departed()
	assert(not game.state.members.has(member))
	assert(game.state.alumni.size() == 1)
	assert(game.state.alumni[0].member.history.back().contains("离开社团"))
	game.member_filter = "已离开"
	game._refresh_members()
	assert(game.member_grid.get_child_count() == 1)
	game._save_game(false)
	game._load_game()
	assert(game.state.alumni.size() == 1)
	assert(game.state.alumni[0].member.career_stats.appearances == 1)
	var legacy: Dictionary = game.state.members[0]
	for key in ["morale", "history", "joined_year", "season_stats", "career_stats", "past_seasons"]:
		legacy.erase(key)
	game._migrate_members()
	assert(legacy.morale == 70.0)
	assert(legacy.history[0].contains("未记录"))
	assert(legacy.career_stats.appearances == 0)
	game.state.week = 1
	game.morale_config.weekly_event_chance = 1.0
	game.morale_events = [{"id": "test", "title": "测试事件", "description": "随机事件验证", "delta": -100.0, "weight": 1.0}]
	var before_count: int = game.state.members.size()
	game._resolve_week(false)
	assert(game.state.members.size() == before_count - 1)
	assert(game.state.alumni.size() == 2)
	assert(str(game.state.alumni.back().member.history[-2]).contains("随机事件验证"))
	game.morale_config.weekly_event_chance = 0.0
	game.state.week = 6
	for i in range(game.state.members.size()):
		game.state.members[i].gpa = 2.0 if i >= 3 else 3.0
	var forfeiting: Dictionary = game.state.members[0]
	var prior_appearances: int = forfeiting.career_stats.appearances
	game.state.match_pending = true
	game._finish_match(false)
	assert(forfeiting.career_stats.appearances == prior_appearances)
	print("PASS: bonding, results, event, forfeit, records, rollover, leaving, archive, save and migration")
	quit()
