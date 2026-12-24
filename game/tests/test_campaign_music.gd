extends SceneTree
## Verify each supplied recording through the campaign scene and its ordinary transitions.
var game: Node
var catalog: Dictionary
var checks := 0
var errors: Array[String] = []
var recordings := {}
var report_dir := OS.get_environment("NIGHT_NINE_QA_DIR")
const FULLSCREEN_BUTTON := preload("res://ui/fullscreen_button.gd")
const APPROVED_CREDITS := "[b]Original Story, Creative Decisions and Music:[/b]\nSepehr Pakbaz\n\n[b]Built Using:[/b]\nGodot Game Engine\n\n[b]Built Entire Game With AI:[/b]\nGitHub Copilot\n\n[b]Models:[/b]\nGitHub Copilot Fusion\nClaude Opus 5.5\nGemini 4 Neon\n\n[b]Artworks, Characters:[/b]\nGPT Image 2.6\n\n[b]Music Generation:[/b]\nGoogle Lyria 3.5\n\n[b]Voices:[/b]\nElevenLabs 4\n\n[b]Code Deployment, Testing and hosting:[/b]\nGitHub\n\n[b]Game hosting:[/b]\nCloudflare Pages"

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		errors.append(label)
		push_error(label)

func frames(count: int) -> void:
	for i in count:
		await process_frame

## Safari on iPhone has no Fullscreen API; a Home Screen app has no browser bars to hide.
func verify_fullscreen_modes(corner: Rect2, screen: Vector2) -> void:
	var button: Button = game.fullscreen_button
	check(FULLSCREEN_BUTTON.support_from_probe("api") == FULLSCREEN_BUTTON.Support.TOGGLE
		and FULLSCREEN_BUTTON.support_from_probe("") == FULLSCREEN_BUTTON.Support.TOGGLE
		and FULLSCREEN_BUTTON.support_from_probe("app") == FULLSCREEN_BUTTON.Support.INSTALLED_APP
		and FULLSCREEN_BUTTON.support_from_probe("browser") == FULLSCREEN_BUTTON.Support.HOME_SCREEN_TIP,
		"Choose the full screen mode from what the browser supports")
	check(button.support == FULLSCREEN_BUTTON.Support.TOGGLE and game.fullscreen_setting.visible,
		"Outside a browser, the button and setting switch the window mode")
	var mode := DisplayServer.window_get_mode()
	button.set_support(FULLSCREEN_BUTTON.Support.HOME_SCREEN_TIP)
	button.pressed.emit()
	await frames(2)
	var tip: Rect2 = button.tip.get_global_rect()
	check(button.visible and button.tip.visible and DisplayServer.window_get_mode() == mode,
		"Where full screen is unavailable, explain Add to Home Screen instead of changing the window")
	check(button.tip.get_node("Text").text.contains("Add to Home Screen") and tip.position.x >= 0
		and tip.end.x <= screen.x + .5 and tip.position.y >= corner.end.y and tip.end.y < screen.y * .5,
		"Show the whole Home Screen tip below the corner button")
	button.tip_timer.timeout.emit()
	check(not button.tip.visible, "Close the Home Screen tip after a few seconds")
	game.fullscreen_setting.button_pressed = true
	await frames(1)
	check(not game.fullscreen_setting.button_pressed and button.tip.visible and DisplayServer.window_get_mode() == mode,
		"The Fullscreen setting also explains Add to Home Screen instead of staying on")
	button.set_support(FULLSCREEN_BUTTON.Support.INSTALLED_APP)
	check(not button.visible and not button.tip.visible and not game.fullscreen_setting.visible,
		"Hide full screen controls in a Home Screen app")
	button.set_support(FULLSCREEN_BUTTON.Support.TOGGLE)
	check(button.visible and game.fullscreen_setting.visible, "Restore the full screen controls")

func verify_credit_pages() -> void:
	var reel: Control = game.credit_reel
	var pages: Array = []
	for start: float in reel.CARD_START:
		reel.elapsed = start + .83
		reel.present()
		await frames(3)
		var text: Array[String] = []
		for label: Label in reel.names.find_children("*", "Label", true, false):
			text.append(label.text)
			check(label.size.y >= label.get_line_count() * label.get_line_height(), "Keep credit text fully visible: " + label.text)
			check(label.get_global_rect().end.y <= game.credits_return.get_global_rect().position.y - 20, "Keep credit text clear of navigation: " + label.text)
		pages.append(text)
		if DisplayServer.get_name() != "headless":
			RenderingServer.force_draw(false)
			check(root.get_texture().get_image().save_png(report_dir.path_join("credits-%02d.png" % pages.size())) == OK, "Capture credit page")
	for group: Array in [
		["Original Story, Creative Decisions and Music:", "Sepehr Pakbaz", "Built Using:", "Godot Game Engine"],
		["Built Entire Game With AI:", "GitHub Copilot", "Models:", "GitHub Copilot Fusion\nClaude Opus 5.5\nGemini 4 Neon"],
		["GPT Image 2.6", "Google Lyria 3.5", "ElevenLabs 4"],
		["GitHub", "Game hosting:", "Cloudflare Pages"],
	]:
		check(pages.any(func(page: Array): return group.all(func(name: String): return name in page)), "Show these credits together: " + ", ".join(group))
	reel.start(false, false)

func player() -> AudioStreamPlayer:
	return game.score.players[game.score.active_index]

func verify_track(kind: String, record: Dictionary) -> void:
	var path: String = record.file
	check(game.score.cue == kind and game.score.current_file == path, "Select " + path)
	var deck := player()
	check(deck.playing and deck.stream is AudioStreamMP3, "Play the supplied MP3 " + path)
	if deck.stream != null:
		check(absf(deck.stream.get_length()-load(path).get_length()) < .01, "Keep the master duration of " + path)
	recordings[path] = true

func finish_lines() -> void:
	for i in 28:
		if not game.dialogue_panel.visible:
			return
		game._next_line()
	check(false,"Return to exploration or the departure film after the lines")

## Storybooks and chapter cards are checked in story_flow_qa.gd; here they are passed quickly.
func clear_overlays() -> void:
	for i: int in 4:
		if game.storybook.visible:
			game.storybook.finish_now()
		if game.title_card.visible:
			game.title_card.finish_now()
		await frames(1)
	if game.transitioning and is_instance_valid(game.stage) and game.stage.has_signal("arrival_walk_finished") and game.stage.arrival_step >= 0:
		await game.stage.arrival_walk_finished
		await frames(1)

func planned(scene: Dictionary) -> Dictionary:
	return catalog.get("scene_music",{}).get(scene.id,{})

func has_book(scene_id: String) -> bool:
	var books: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/storybook.json")).books
	for book: Dictionary in books.values():
		if book.before == scene_id:
			return true
	return false

func solve(task: Dictionary) -> void:
	if not task.actor.is_empty():
		game.campaign.switch_actor(task.actor)
	var answer: Dictionary = game.campaign.choose(task.id,task.answer,task.get("puzzle",{}).get("solution",[]))
	check(answer.ok, "Prepare " + str(task.id))
	game.campaign.mark_seen(task.lines)

func verify_transitions() -> void:
	# Tick the fades independently of the audio thread for exact level checks.
	game.set_process(false)
	var score: Node = game.score
	score.set_process(false)
	score.stop_all()
	score.set_mix(false,false,false)
	score.play_scene({"id":"c1_dinner","chapter":"Chapter 1"})
	score._process(3.0)
	var first := player()
	first.seek(42.0)
	await frames(8)
	score.ride_db = 3.0
	score.lift_db = 4.0
	score.apply_levels()
	var before := first.volume_db
	score.play_title()
	score.apply_levels()
	check(is_equal_approx(first.volume_db,before),"Hold the outgoing level across a card lift and quiet bar")
	score._process(.3)
	score.pause_film(true)
	var frozen: float = score.elapsed
	score._process(.75)
	check(first.stream_paused and player().stream_paused and score.elapsed == frozen,"Freeze both recordings and the crossfade in a paused film")
	score.pause_film(false)
	score.play_scene({"id":"c1_dinner","chapter":"Chapter 1"})
	await frames(4)
	check(player() == first and score.position() > 41.0,"Return to a fading track without rewinding it")
	score._process(3.0)
	check(score.players[1-score.active_index].stream == null,"Release the old stream after the return")
	var length: float = score.play_departure("p_bay","Prologue",true,8.0)
	score._process(2.0)
	var film := player()
	var music: String = score.current_file
	var downbeat: float = score.departure_start + length
	score.seek(downbeat)
	await frames(6)
	score.play_story(music,37,true)
	check(player()==film and score.cue=="story","Continue the completed bay film directly into Eighteen months")
	score.seek(downbeat+.6)
	await frames(6)
	score.play_story(music,37,true)
	await frames(6)
	check(player()==film and score.position()>=downbeat+.6,"Keep playing when a slow frame ends the film after its downbeat")
	score.seek(downbeat-6.0)
	await frames(6)
	score.play_story(music,37,true)
	await frames(6)
	check(player()!=film and film.playing and absf(score.position()-downbeat)<.5,
		"After a skip, enter the book on bar 37 on a second deck")
	score._process(2.0)
	score.play_finale()
	score._process(2.0)
	player().stop()
	score.play_finale()
	check(player().playing and not player().stream.loop,"Restart an ended one-shot when replaying the ending")
	game.cut_duration = 10.0
	game.light_remaining = 10.0
	game.cut_play_time = 0.0
	score.departure_start = 30.0
	game._advance_cut(.01,33.0)
	check(is_equal_approx(game.light_remaining,7.0),"Catch up to the recorded bar after a slow frame")
	for frame: int in 10:
		game._advance_cut(.1,33.0)
	var remaining: float = game.light_remaining
	game._advance_cut(.1,33.1)
	check(remaining < 6.6 and game.light_remaining <= remaining,"Continue through a stalled audio clock without a backward cut")
	for frame: int in 74:
		game._advance_cut(.1,33.1+frame*.01)
	check(game.light_remaining==0.0,"Finish the shot even if the mixer advances at a fraction of normal speed")
	game.light_remaining = -1.0

func run() -> void:
	if report_dir.is_empty() or OS.get_environment("NIGHT_NINE_SAVE_DIR").is_empty():
		push_error("Set empty QA and save directories for the score test")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(report_dir)
	Engine.max_fps = 120
	catalog = JSON.parse_string(FileAccess.get_file_as_string("res://content/music.json"))
	game = load("res://scenes/campaign.tscn").instantiate()
	root.add_child(game)
	await frames(4)
	verify_track("title",catalog.title)
	var title_deck := player()
	game._open_credits()
	await frames(2)
	check(not game.credit_reel.landscape.texture.resource_path.contains("/rewards/"), "Keep completion artwork out of pre-game credits")
	check(game.credits_body.text == APPROVED_CREDITS, "Show exactly the approved credits")
	check(game.credits_body.text.contains("Sepehr Pakbaz") and player() == title_deck and not title_deck.stream_paused, "Keep the title playing under the soundtrack credit")
	check(game.credits_body.text.contains("[b]Music Generation:[/b]\nGoogle Lyria 3.5\n\n"), "Credit the music generation model along with the composer")
	await verify_credit_pages()
	game._close_credits()
	var old_volume: float=game.music_volume.value
	game.music_volume.value=0.0
	await frames(2)
	check(is_zero_approx(game.score.volume) and is_zero_approx(game.settings.get_value("audio","music",-1.0)), "Persist the independent music mute")
	game.music_volume.value=old_volume
	game._new_game()
	await frames(1)
	check(game.storybook.visible and game.score.current_file.ends_with("prologue-theme.mp3"), "Open the backstory on the Three Nights theme")
	var corner: Rect2 = game.fullscreen_button.get_global_rect()
	var screen: Vector2 = game.get_viewport().get_visible_rect().size
	check(game.fullscreen_button.is_visible_in_tree() and game.fullscreen_button.get_parent().layer > game.root.get_parent().layer
		and corner.end.x > screen.x - 20 and corner.position.y < 20, "Keep the full screen button in the top-right corner, above the story")
	await verify_fullscreen_modes(corner, screen)
	for i: int in 240:
		if game.voice.playing:
			break
		await frames(1)
	var told: String = game.voice.stream.resource_path if game.voice.stream != null else ""
	check(game.voice.playing and told.contains("book.opening") and absf(game._voice_gain_db(told)) > .5
		and is_equal_approx(game.voice.volume_db, linear_to_db(game.voice_level) + game._voice_gain_db(told)),
		"Steve narrates the backstory at the dialogue level")
	recordings[game.score.current_file] = true
	await clear_overlays()
	for scene: Dictionary in game.campaign.content.scenes:
		check(scene.id == game.campaign.current().id,"Enter " + str(scene.id))
		if scene.id == "postcredits":
			await create_timer(1.5).timeout
			check(game.score.cue=="silence","Leave the final radio signal clear")
			break
		var group: Dictionary = catalog.chapters[scene.chapter]
		var heard: Dictionary = planned(scene)
		# A storybook that shares its scene's recording must hand it on, not restart it.
		var book_deck: AudioStreamPlayer = player() if game.storybook.visible and game.score.current_file == heard.file else null
		var book_at: float = book_deck.get_playback_position() if book_deck != null else 0.0
		await clear_overlays()
		await frames(2)
		verify_track("bgm" if heard.role == "bgm" else "scene",heard)
		if book_deck != null:
			var kind: String = "bgm" if heard.role == "bgm" else "scene"
			check(player() == book_deck and book_deck.playing and book_deck.get_playback_position() >= book_at,
				"Carry the storybook's recording on into " + str(scene.id))
			var settled: float = clampf(float(game.score.TARGET_LUFS[kind]) - float(heard.get("lufs", -16.0)), -24.0, 6.0)
			await create_timer(float(game.score.FADE_SECONDS[kind]) + .4).timeout
			check(game.score.active_index >= 0 and absf(game.score.trim[game.score.active_index] - settled) < .05,
				"Settle the storybook's recording to the level of " + str(scene.id))
		check(heard.file != catalog.credits.file, "Keep the ending reward music out of " + str(scene.id))
		if scene.id == "p_bay":
			await create_timer(.35).timeout
			if game.voice_manifest.get("enabled",true):
				check(game.voice.playing and game.score.duck_target_db <= -9.0 and game.score.duck_db < -3.0,
					"Play approved dialogue and duck the score beneath it")
				var spoken: String = game.voice.stream.resource_path
				check(absf(game._voice_gain_db(spoken)) > .5
					and is_equal_approx(game.voice.volume_db, linear_to_db(game.voice_level) + game._voice_gain_db(spoken)),
					"Play the bay's first line at the dialogue level")
			else:
				check(not game.voice.playing and game.score.duck_db > -3.0,
					"Keep text-only dialogue silent without falsely ducking the score")
		finish_lines()
		var deck := player()
		if scene.id == "c1_dinner":
			# The score rides a quiet passage up and is back down before a loud one.
			var loud: Array = heard.bar_loudness
			var bar: float = game.score.bar_length(heard)
			var quiet := -1
			var peak := 0
			for i in loud.size() - 1:
				if quiet < 0 and maxf(loud[i],loud[i+1]) < float(heard.lufs) - 9.0:
					quiet = i
				if minf(loud[i],loud[i+1]) > minf(loud[peak],loud[peak+1]):
					peak = i
			check(quiet >= 0, "Find a quiet passage in the Chapter 1 BGM")
			deck.seek(float(heard.beat) + bar * (quiet + .1))
			await create_timer(1.2).timeout
			check(game.score.ride_db > .5 and game.score.ride_db <= game.score.MAX_RIDE_DB, "Ride the Chapter 1 BGM up through a quiet passage")
			deck.seek(float(heard.beat) + bar * (peak + .1))
			await create_timer(2.2).timeout
			check(game.score.ride_db < .1, "Bring the ride down before a loud passage")
		if scene.id == "c1_pier":
			deck.seek(29.0)
			game.menu.show()
			game._pause_audio(true)
			await frames(2)
			check(player()==deck and not deck.stream_paused and game.score.duck_target_db < 0, "Keep the pier music at a lower level in the pause menu")
			game._continue()
			await frames(3)
			check(not deck.stream_paused and deck.get_playback_position()>27.0, "Resume the same musical phrase")
		for task: Dictionary in scene.tasks:
			if task.id == "c1_flat.compare":
				game._inspect_on_arrival(task.id)
				await create_timer(.5).timeout
				check(game.tape_compare.visible and game.score.duck_db < -22.0, "Clear the soundtrack under the tape-alignment puzzle")
				var tape_scroll: ScrollContainer = game.tape_compare.get_child(0)
				check(tape_scroll.get_child(0).size.y <= tape_scroll.size.y + 1.0, "Fit the whole tape comparison, with Record finding, on one screen")
				game.tape_compare.close()
			if task.id == "c2_aquarium.guard":
				game.campaign.mark_seen(task.get("lead", []))
				game._open_task(task.id)
				await create_timer(.3).timeout
				var first: Control = game.interaction.get_node_or_null("EvidenceTrace0")
				var second: Control = game.interaction.get_node_or_null("EvidenceTrace1")
				check(first != null and second != null and first.playhead < 0.0 and second.playhead < 0.0,
					"Evidence waveforms rest without a playhead")
				if first != null and second != null:
					(game.interaction.get_node("EvidencePlay0") as Button).pressed.emit()
					await create_timer(.6).timeout
					check(first.playhead > 0.0 and first.playhead < 1.0 and second.playhead < 0.0,
						"Move a playhead across the evidence waveform that is playing")
					game.voice.stop()
					await frames(2)
					check(first.playhead < 0.0, "Hide the evidence playhead when the recording stops")
				game.root.get_node("InteractionPanel").hide()
			solve(task)
		game._refresh()
		var next_scene: Dictionary = game.campaign.content.scenes[int(game.campaign.data.scene)+1]
		var boundary: bool = next_scene.chapter != scene.chapter
		var cue: Dictionary = catalog.get("departures",{}).get(scene.id,{})
		var same_music: bool = not boundary and cue.is_empty() and planned(next_scene).get("file","") == heard.file and not has_book(next_scene.id)
		if same_music:
			deck.seek(23.0)
		game._depart()
		finish_lines()
		await frames(2)
		if not cue.is_empty():
			check(game.score.cue == "theme" and game.score.current_file == cue.file, "Departure music for " + str(scene.id))
			var bar: float = game.score.bar_length(cue)
			check(absf(game.cut_duration - float(cue.bars) * bar) < .01, "Departure lasts whole bars in " + str(scene.id))
			recordings[cue.file] = true
		elif boundary:
			verify_track("theme",group.theme)
			var bar: float = game.score.bar_length(group.theme)
			check(absf(fposmod(game.cut_duration + bar * .5, bar) - bar * .5) < .01, "Chapter film lasts whole bars in " + str(scene.id))
		elif same_music:
			check(player()==deck and game.score.current_file==heard.file,"Keep the chapter music through " + str(scene.id))
		game._advance_scene()
		if scene.id == "one_year":
			check(game.credits_panel.visible and game.score.current_file==catalog.credits.file and not player().stream_paused,"Play the exclusive reward cue with the completion film")
			check(game.credit_reel.landscape.texture.resource_path.contains("/rewards/"), "Reveal exclusive artwork only in the completion film")
			recordings[catalog.credits.file] = true
			game._close_credits()
		elif same_music:
			await frames(2)
			check(player()==deck and deck.get_playback_position()>21.0,"Continue the same BGM position in "+str(next_scene.id))
	# The end card plays the short Epilogue theme once.
	game.campaign.data.finished = true
	game._load_stage(false)
	await frames(2)
	verify_track("theme",catalog.finale)
	check(not player().stream.loop, "Play the Epilogue theme once under the end card")
	var mp3s := 0
	for name: String in DirAccess.get_files_at("res://assets/audio/music"):
		if name.ends_with(".mp3"):
			mp3s += 1
	check(recordings.size()==mp3s and mp3s==32, "Hear all 32 supplied in-game recordings")
	await verify_transitions()
	var file := FileAccess.open(report_dir.path_join("score-route.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"failures":errors,"stream_count":recordings.size(),"recordings":recordings.keys(),"audio_driver":AudioServer.get_driver_name()},"  ")+"\n")
	file.close()
	print("Soundtrack route: ",checks," checks, ",errors.size()," failures, ",recordings.size()," recordings")
	await game.drain_audio()
	quit(0 if errors.is_empty() else 1)
