extends Node
## Use actual GUI input to investigate, align, play and record the opening clue.
var game: Node
var checks := 0
var failures: Array[String] = []
var folder := ""

func _ready() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)
		print("Tape input failure state: ", JSON.stringify({
			"check": message, "line": game.active_line, "status": game.status.text,
			"menu": game.menu.visible, "dialogue": game.dialogue_panel.visible,
			"paused": game.tape_compare.paused,
			"voice": game.voice.stream.resource_path if game.voice.stream else ""}))
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png(folder.path_join("failure-%d.png" % checks))

func frames(count: int = 3) -> void:
	for index: int in count:
		await get_tree().process_frame

func wait_for_approach() -> void:
	var deadline := Time.get_ticks_msec()+20000
	while game.stage.has_method("is_walking") and game.stage.is_walking() and Time.get_ticks_msec()<deadline:
		await get_tree().process_frame

func button(text: String, parent: Node) -> Button:
	for candidate: Node in parent.find_children("*", "Button", true, false):
		if candidate.text == text and candidate.is_visible_in_tree():
			return candidate
	return null

func click(control: Control) -> void:
	if control == null:
		check(false, "Expected visible input control")
		return
	var ancestor := control.get_parent()
	while ancestor != null:
		if ancestor is ScrollContainer:
			(ancestor as ScrollContainer).ensure_control_visible(control)
			await frames(3)
			break
		ancestor = ancestor.get_parent()
	await frames(1)
	var point := control.get_global_transform_with_canvas() * (control.size * 0.5)
	var move := InputEventMouseMotion.new()
	move.position = point
	control.get_viewport().push_input(move, true)
	# Keep native pointer motion from splitting the synthetic press and release.
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		control.get_viewport().push_input(event, true)
	await frames(2)

func key(code: Key, target: Window = null) -> void:
	if target == null:
		target = get_window()
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		event.window_id = target.get_window_id()
		Input.parse_input_event(event)
		await frames(1)

func capture(name_: String) -> void:
	await get_tree().create_timer(0.2).timeout
	RenderingServer.force_draw(false)
	check(get_viewport().get_texture().get_image().save_png(folder.path_join(name_ + ".png")) == OK, "Capture " + name_)

func _run() -> void:
	Engine.max_fps = 60
	folder = OS.get_environment("NIGHT_NINE_QA_DIR")
	if folder.is_empty():
		folder = ProjectSettings.globalize_path("res://../tmp/morning-tapes")
	DirAccess.make_dir_recursive_absolute(folder)
	game.campaign.reset()
	while game.campaign.current().id != "c1_flat":
		var scene: Dictionary = game.campaign.current()
		game.campaign.mark_seen(scene.get("context", []) + scene.intro)
		for task: Dictionary in scene.tasks:
			game.campaign.choose(task.id, int(task.answer), task.get("puzzle", {}).get("solution", []))
			game.campaign.mark_seen(task.lines)
		game.campaign.mark_seen(scene.outro)
		game.campaign.advance()
	game.started = true
	game.auto_dialogue = false
	game.menu.hide()
	game._load_stage(true)
	if game.title_card.visible:
		game.title_card.finish_now()
	var floor_stage: Node = game.stage.floor_stage
	var steve: Node2D = floor_stage.bodies.steve.body
	var nora: Node2D = floor_stage.bodies.iris.body
	var doorway := steve.position
	check(steve.is_visible_in_tree() and not nora.is_visible_in_tree() and not game.dialogue_panel.visible,
		"Steve comes through the kitchen door alone before anyone speaks")
	var timeout := Time.get_ticks_msec() + 8000
	while not nora.is_visible_in_tree() and Time.get_ticks_msec() < timeout:
		await frames(1)
	var nora_entry := nora.position
	check(steve.position.distance_to(doorway) > 50 and nora.is_visible_in_tree() and not game.dialogue_panel.visible,
		"Nora joins Steve after his walk-in")
	while not game.dialogue_panel.visible and Time.get_ticks_msec() < timeout:
		await frames(1)
	check(nora.position.distance_to(nora_entry) > 30 and game.active_line == "c1_flat.in.04" and game.speaker.text == "NORA REYES",
		"Nora walks in before her greeting, using her apparent name")
	game._next_line()
	check(game.words.text == "Morning, Nor.", "Steve answers the greeting")
	game._next_line()
	check(game.words.text.begins_with("Coffee"), "Coffee follows the greeting without an intervening tape or date")
	game._skip_dialogue()
	check("c1_flat.in.01" not in game.campaign.data.seen, "Helen does not play during the entrance")
	check("Optional:" in game.objective.text, "The voicemail is offered as an optional objective")
	await frames()
	var recorder: Dictionary = game.campaign.task_index["c1_flat.compare"]
	await click(game.hotspots[game.campaign.current().tasks.find(recorder)])
	await wait_for_approach()
	check(game.active_line == "c1_flat.in.01" and game.voice.playing and game.voice.stream.resource_path.ends_with("/recording.voicemail.wav"),
		"The silver recorder plays Helen's recording before its required puzzle unlocks")
	game._skip_dialogue()
	check("c1_flat.compare" not in game.campaign.data.done and game.campaign.data.done.all(func(id: String): return not id.begins_with("c1_flat.")),
		"Listening does not solve any kitchen lead")
	check(game._load("autosave") and not game.dialogue_panel.visible and game.stage.arrival_step == -1 and "c1_flat.in.01" in game.campaign.data.seen,
		"Restoring the autosave keeps the listen in the transcript without replaying it or the entrance")
	check("Optional:" not in game.objective.text and "Time Dad’s recorder" in game.objective.text,
		"After listening, only the required recorder objective remains")
	for task: Dictionary in game.campaign.current().tasks:
		if task.id == "c1_flat.compare":
			break
		game._choose(task.id, int(task.answer))
		game._skip_dialogue()
	await frames()
	var compare_task: Dictionary=game.campaign.task_index["c1_flat.compare"]
	var compare_index: int=game.campaign.current().tasks.find(compare_task)
	await click(game.hotspots[compare_index])
	await wait_for_approach()
	var panel: NightTapeCompare = game.tape_compare
	check(panel.visible and not game.root.get_node("InteractionPanel").visible, "Open the waveform workbench from the scene hotspot")
	check(panel.recording.pcm_a != panel.recording.pcm_b, "Load distinct Saturday and Sunday recordings")
	check(panel.recording.segments_a.size() == 4 and panel.recording.segments_b.size() == 4,
		"Show all four labeled kitchen segments on both tapes")
	check(panel.row_choices.size() == 4, "Show one conclusion row for every voice")
	await click(button("Record finding", panel))
	check("c1_flat.compare" not in game.campaign.data.done, "An empty finding does not solve the clue")
	for index: int in panel.row_choices.size():
		panel.row_choices[index].select(int([0, 2, 1, 0][index]) + 1)
	await click(button("Record finding", panel))
	check("c1_flat.compare" not in game.campaign.data.done, "The voice rows alone cannot bypass alignment")
	await capture("unaligned")
	var trace := panel.trace
	(panel.get_child(0) as ScrollContainer).ensure_control_visible(trace)
	await frames(3)
	var start := trace.get_global_transform_with_canvas() * Vector2(trace.size.x * 0.6, 210)
	var local_delta := -0.35 / (panel.recording.timeline_end - panel.recording.timeline_start) * (trace.size.x - NightTapeTrace.LEFT - NightTapeTrace.RIGHT)
	var finish := trace.get_global_transform_with_canvas() * Vector2(trace.size.x * 0.6 + local_delta, 210)
	var hover := InputEventMouseMotion.new()
	hover.position = start
	get_viewport().push_input(hover,true)
	await frames(1)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = start
	get_viewport().push_input(down, true)
	await frames(1)
	check(trace.dragging, "The press reaches the visible Sunday waveform")
	var move := InputEventMouseMotion.new()
	move.position = finish
	move.relative = finish - start
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(move, true)
	await frames(1)
	down = InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.position = finish
	get_viewport().push_input(down, true)
	await frames()
	check(is_equal_approx(panel.slider.value, -0.35), "Dragging Sunday aligns the actual waveform")
	panel.slider.grab_focus()
	await key(KEY_LEFT)
	check(is_equal_approx(panel.slider.value, -0.36), "Keyboard can fine-adjust the offset")
	await key(KEY_RIGHT)
	check(is_equal_approx(panel.slider.value, -0.35), "Keyboard adjustment returns to the shared onset")
	await click(button("Play together", panel))
	check(game.voice.playing and game.voice.stream == panel.active_stream, "Play the actual aligned recordings through the normal game mixer")
	var deadline := Time.get_ticks_msec() + 1500
	while game.voice.get_playback_position() <= 0.05 and Time.get_ticks_msec() < deadline:
		await get_tree().create_timer(0.05).timeout
	check(game.voice.get_playback_position() > 0.05, "Mixed evidence audio advances")
	await key(KEY_ESCAPE)
	check(game.menu.visible and panel.paused and game.voice.stream_paused, "Pause evidence playback and controls through the menu")
	var old_offset := panel.slider.value
	panel._set_offset(0)
	check(panel.slider.value == old_offset, "Paused controls preserve the investigation position")
	await click(button("Continue", game.menu))
	check(panel.visible and not panel.paused and not game.voice.stream_paused, "Continue resumes the same comparison")
	await click(button("Notebook", game.root))
	check(game.journal.visible and panel.paused, "Notebook pauses the evidence view")
	check(not game.casebook.transcript.contains("Iris:") and game.casebook.transcript.contains("Nora Reyes:"), "Notebook retains the apparent name in earlier dialogue")
	await key(KEY_ESCAPE)
	await click(button("Stop", panel))
	check(not game.voice.playing, "Stop releases the evidence playback")
	panel.row_choices[1].select(1)
	var misses_before := int(game.campaign.data.misses.get("c1_flat.compare", 0))
	await click(button("Record finding", panel))
	check("c1_flat.compare" not in game.campaign.data.done, "Wrong voice rows do not solve the clue")
	check(int(game.campaign.data.misses.get("c1_flat.compare", 0)) == misses_before + 1,
		"One wrong voice row attempt records a miss")
	check(panel.row_marks[0].text == "✓" and panel.row_marks[1].text == "✗"
		and panel.row_marks[2].text == "✓" and panel.row_marks[3].text == "✓",
		"Mark every voice row right or wrong after an attempt")
	check(panel.offset_mark.text == "✓", "Mark the correctly aligned offset")
	check(panel.feedback.text.contains("4 of 5 right"), "Report how many rows and offset are right")
	await click(button("Hint 1 of 3", panel))
	check(not panel.feedback.text.contains("0.35"), "First hint guides observation without the answer")
	await click(button("Hint 2 of 3", panel))
	check(not panel.feedback.text.contains("0.35"), "Second hint supplies direction without the exact offset")
	await click(button("Hint 3 of 3", panel))
	check(not panel.feedback.text.begins_with("Answer:"), "Final hint still guides without revealing the answer")
	for miss: int in 2:
		panel.row_choices[1].select(1)
		await click(button("Record finding",panel))
	var show_answer:=button("Show answer",panel)
	check(is_instance_valid(show_answer) and show_answer.visible,"Two misses after hint three offer the separate answer")
	await click(show_answer)
	await key(KEY_ENTER,game.answer_confirmation)
	check(panel.feedback.text.begins_with("Answer:"),"Confirmed answer reveal is separate from hints")
	await click(button("Back to the room", panel))
	check(not panel.visible and not game.voice.playing, "Back closes the workbench and stops its audio")
	await frames()
	await click(game.hotspots[compare_index])
	await wait_for_approach()
	check(is_equal_approx(panel.slider.value, -0.35), "Reopening preserves the current-session offset")
	var overlay: CheckButton
	for control: BaseButton in panel.buttons:
		if control is CheckButton:
			overlay = control
	await click(overlay)
	check(panel.trace.overlay, "Overlay compares both visible traces")
	for index: int in panel.row_choices.size():
		panel.row_choices[index].select(int([0, 2, 1, 0][index]) + 1)
	(panel.get_child(0) as ScrollContainer).scroll_vertical = 0
	await frames(5)
	await capture("morning-tape-comparison")
	get_window().size = Vector2i(960, 600)
	await frames(8)
	var room: Rect2 = game.root.get_global_rect()
	var back:=button("Back to the room",panel)
	(panel.get_child(0) as ScrollContainer).ensure_control_visible(back)
	await frames(3)
	check(room.encloses(back.get_global_rect()), "Keep the final controls within the 960 by 600 window")
	await capture("small-window")
	await click(button("Record finding", panel))
	check("c1_flat.compare" in game.campaign.data.done and not panel.visible, "Record the solved finding through the real campaign state")
	check(game.dialogue_panel.visible and game.active_line == "c1_flat.compare.01", "Play Steve's recorded discovery")
	game._skip_dialogue()
	game._save("tape-solved")
	check(game._load("tape-solved") and "c1_flat.compare" in game.campaign.data.done, "Save and load preserve the completed comparison")
	check(not panel.visible, "Loading clears the transient workbench")
	var report := {"checks": checks, "failures": failures, "input": "viewport mouse drag and keyboard events", "physical_audio_output_verified": false}
	var file := FileAccess.open(folder.path_join("tape-results.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print(JSON.stringify(report))
	await game.drain_audio()
	get_tree().quit(0 if failures.is_empty() else 1)
