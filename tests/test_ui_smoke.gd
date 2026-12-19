# res://tests/test_ui_smoke.gd
extends SceneTree

func _initialize() -> void:
	var main_packed := load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		push_error("FAIL: Could not load res://scenes/main.tscn")
		quit(1)
		return

	var main_node := main_packed.instantiate() as MainMenu
	root.add_child(main_node)
	await process_frame

	# Launch a Story Mode match through the UI controller
	main_node._on_start_pressed()
	await process_frame

	var game: GameScreen = main_node._active_game
	if game == null or game.state == null:
		push_error("FAIL: GameScreen failed to initialize match state")
		quit(1)
		return

	# Toggle light/dark mode and run a complete human + AI turn
	game.apply_theme(false)
	game.apply_theme(true)
	var start_week: int = game.state.week
	game._on_end_turn()
	await process_frame

	if game.state.week == start_week:
		push_error("FAIL: End Turn did not advance week")
		quit(1)
		return

	# Clean up auto-save created by smoke test
	StorageAdapter.delete_save()
	print("PASS: MainMenu and GameScreen instantiated, themed, and completed a full turn (Wk %d -> Wk %d)" % [start_week, game.state.week])
	quit(0)
