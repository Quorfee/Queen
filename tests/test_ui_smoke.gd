# res://tests/test_ui_smoke.gd
extends SceneTree

func _fail(msg: String) -> void:
	push_error("FAIL: %s" % msg)
	quit(1)

func _initialize() -> void:
	var main_packed := load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		_fail("Could not load res://scenes/main.tscn")
		return

	var main_node := main_packed.instantiate() as MainMenu
	root.add_child(main_node)
	await process_frame

	# Launch Story Mode match through MainMenu
	main_node._on_start_pressed()
	await process_frame

	var game: GameScreen = main_node._active_game
	if game == null or game.state == null:
		_fail("GameScreen failed to initialize match state")
		return

	# Verify opening Story Mode Coronation decree appeared and resolve it
	if not game._story_overlay.visible:
		_fail("Expected Story Mode Coronation overlay on new Story match")
		return
	game._resolve_story_choice(1)
	await process_frame
	if game._story_overlay.visible:
		_fail("Story overlay did not dismiss after choosing decree")
		return

	# Verify adaptive Portrait vs Landscape switching
	game.size = Vector2(1080, 1920)
	game._update_responsive_layout()
	if game.is_landscape_layout() or not game._content_split.vertical:
		_fail("Portrait viewport should use vertical BoxContainer layout")
		return

	game.size = Vector2(1920, 1080)
	game._update_responsive_layout()
	if not game.is_landscape_layout() or game._content_split.vertical:
		_fail("Landscape viewport should use horizontal BoxContainer layout")
		return

	# Toggle light/dark mode, cycle commit mode, toggle fortify, and advance a full turn
	game.apply_theme(false)
	game.apply_theme(true)
	game._on_cycle_commit_mode()
	game._on_toggle_fortify_mode()

	var start_week: int = game.state.week
	game._on_end_turn()
	await process_frame

	if game.state.week == start_week:
		_fail("End Turn did not advance week")
		return

	# Clean up auto-save & log created by smoke test
	StorageAdapter.delete_save()
	print("PASS: MainMenu & GameScreen verified (Story Decree, Portrait/Landscape switch, Light/Dark, Turn Wk %d -> Wk %d)" % [start_week, game.state.week])
	quit(0)
