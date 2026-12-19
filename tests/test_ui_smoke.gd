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

	# 1. Verify Story Mode launch, Coronation decree, Portrait/Landscape switch, and turn advance
	main_node._on_start_pressed()
	await process_frame

	var game: GameScreen = main_node._active_game
	if game == null or game.state == null:
		_fail("GameScreen failed to initialize match state")
		return

	if not game._story_overlay.visible:
		_fail("Expected Story Mode Coronation overlay on new Story match")
		return
	game._resolve_story_choice(1)
	await process_frame
	if game._story_overlay.visible:
		_fail("Story overlay did not dismiss after choosing decree")
		return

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

	game.apply_theme(false)
	game.apply_theme(true)
	game._on_toggle_mute()
	game._on_toggle_intel()
	if not game._intel_overlay.visible or game._intel_body.text.is_empty():
		_fail("Diplomacy & Intel drawer failed to open or render summary")
		return
	game._on_toggle_intel()
	game._on_cycle_commit_mode()
	game._on_toggle_fortify_mode()

	var start_week: int = game.state.week
	game._on_end_turn()
	await process_frame

	if game.state.week == start_week:
		_fail("End Turn did not advance week in 1P Story Mode")
		return

	# 2. Verify 2-Player Hotseat sequential deity draft & Pass-the-Throne handoff
	main_node._on_return_to_menu()
	await process_frame
	main_node._on_mode_changed(1) # 2P Hotseat (+2 AI)
	main_node._on_lock_draft_pressed() # Seat I drafts Ra
	main_node._on_lock_draft_pressed() # Seat II drafts Amun (unique!)
	if main_node._drafted_deities.size() != 2 or main_node._drafted_deities[0] == main_node._drafted_deities[1]:
		_fail("2P Hotseat draft did not lock 2 distinct deities")
		return

	main_node._on_start_pressed()
	await process_frame
	var hs_game: GameScreen = main_node._active_game
	if hs_game == null or hs_game._active_seat != 0:
		_fail("2P Hotseat failed to start on Seat 0")
		return

	hs_game._on_end_turn()
	await process_frame
	if hs_game._active_seat != 1 or not hs_game._handoff_overlay.visible:
		_fail("2P Hotseat End Turn should hand off to Seat 1 with Pass-the-Throne overlay")
		return
	hs_game._on_take_command()
	await process_frame
	if hs_game._handoff_overlay.visible:
		_fail("Pass-the-Throne overlay did not dismiss on Take Command")
		return

	StorageAdapter.delete_save()
	print("PASS: Story Mode, Portrait/Landscape, SoundFX mute, and 2P Hotseat Draft + Handoff verified!")
	quit(0)
