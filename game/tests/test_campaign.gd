extends SceneTree
var checks := 0
var failures: Array[String] = []

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)

func _scene_index(state: NightCampaign, id: String) -> int:
	for i: int in state.content.scenes.size():
		if state.content.scenes[i].id == id:
			return i
	return -1

## How many measured bars a recording in music.json has, or 0 when it is not measured.
func _track_bars(music: Dictionary, file: String) -> int:
	var tracks: Array = [music.get("title", {})]
	for group: Dictionary in music.chapters.values():
		tracks.append_array(group.values())
	for track: Dictionary in tracks:
		if str(track.get("file", "")) == file:
			return track.get("bar_loudness", []).size()
	return 0

func _check_story_shape(state: NightCampaign) -> void:
	var scenes: Array = state.content.scenes
	check(scenes[0].id == "p_bay" and scenes[1].id == "c1_flat", "Open on the bay with Steve's parents, then Chapter 1")
	check(_scene_index(state, "p_veyr") == _scene_index(state, "i1_archive") + 1 and scenes[_scene_index(state, "p_veyr")].chapter == "Interlude 1", "Veyr closes the Archivist's interlude")
	check(_scene_index(state, "p_meeting") + 1 == _scene_index(state, "c8_lab") and scenes[_scene_index(state, "p_meeting")].chapter == "Chapter 8", "Sentinel Point opens Chapter 8 as Helen's notebook is read")
	var previous := ""
	for scene: Dictionary in scenes:
		if scene.chapter != previous:
			check(scene.has("card") and scene.card.has("chapter") and not str(scene.card.chapter.title).is_empty(), "Chapter card for " + str(scene.chapter))
		previous = scene.chapter
	for id: String in ["p_veyr", "p_meeting", "one_year"]:
		check(scenes[_scene_index(state, id)].get("card", {}).has("page"), "Time-jump page for " + id)
	var books: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/storybook.json")).books
	var narration: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/narration.json"))
	var voice: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/voice-manifest.json"))
	var music: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/music.json"))
	var narration_enabled: bool = bool(narration.get("enabled",true))
	check(narration_enabled == bool(voice.get("enabled",true)), "Storybook and dialogue voice activation match")
	var book_before := {}
	for key: String in books:
		book_before[str(books[key].before)] = key
	for scene: Dictionary in scenes:
		if not scene.get("card", {}).has("chapter") or scene.id == "postcredits":
			continue
		check(book_before.has(str(scene.id)), "A narrated cutscene eases into " + str(scene.chapter) + " before " + str(scene.id))
		if book_before.has(str(scene.id)) and not scene.id in ["p_bay", "c1_flat"]:
			var own: Array = music.chapters.get(scene.chapter, {}).values().map(func(track: Dictionary): return str(track.file))
			check(str(books[book_before[scene.id]].music.file) in own, "The " + str(scene.chapter) + " cutscene plays that chapter's own music")
	for key: String in books:
		var book: Dictionary = books[key]
		check(_scene_index(state, str(book.before)) >= 0, "Storybook " + key + " leads into a real scene")
		check(ResourceLoader.exists(str(book.music.file)), "Storybook " + key + " has its music")
		var bars := _track_bars(music, str(book.music.file))
		check(bars == 0 or float(book.end_bar) <= bars, "Storybook " + key + " ends before its music runs out")
		check(book.panels.size() >= 2, "Storybook " + key + " has at least two pictures")
		var last := -1.0
		for panel_index: int in book.panels.size():
			var panel: Dictionary = book.panels[panel_index]
			check(ResourceLoader.exists(str(panel.image)), "Storybook picture " + str(panel.image))
			check(float(panel.bar) > last and float(panel.bar) < float(book.end_bar), "Storybook panels run in bar order in " + key)
			last = float(panel.bar)
			var next_bar: float = float(book.panels[panel_index + 1].bar) if panel_index + 1 < book.panels.size() else float(book.end_bar)
			for line: Dictionary in panel.lines:
				check(float(line.bar) >= float(panel.bar) and float(line.bar) < next_bar and not str(line.text).contains("—"), "Caption sits inside its panel in " + key)
				check(str(line.get("narration","")).is_empty() != narration_enabled, "Narration follows the approved voice gate: " + str(line.text))
				check(not str(line.text).is_empty() and (str(line.get("narration","")).is_empty()
					or ResourceLoader.exists(str(line.narration))),"Caption does not depend on recorded narration: "+str(line.text))
	check(str(books.opening.before) == str(scenes[0].id), "The opening storybook comes first")
	var measured: Array = music.extras.values()
	for group: Dictionary in music.chapters.values():
		measured.append_array(group.values())
	for track: Dictionary in measured:
		check(float(track.get("bpm", 0)) >= 60.0 and float(track.get("bpm", 0)) <= 120.0, "Bar grid for " + str(track.file))
	for id: String in music.departures:
		check(_scene_index(state, id) >= 0, "Departure music belongs to a scene " + id)
	for scene: Dictionary in scenes:
		if scene.id != "postcredits":
			var plan: Dictionary = music.scene_music.get(scene.id, {})
			check(ResourceLoader.exists(str(plan.get("file", ""))), "Planned music for " + str(scene.id))
	check(music.scene_music.c1_flat.file == music.chapters["Chapter 1"].bgm.file and music.scene_music.c1_pier.file == music.chapters["Chapter 1"].theme.file
		and music.scene_music.c1_escape.file.ends_with("tape-anomaly.mp3") and music.scene_music.c10_live.file == music.title.file,
		"The Chapter 1 BGM for the morning, its theme at the harbor, Tape Anomaly for the ninth night; the main title for the finale")
	check(music.scene_music.p_bay.file.ends_with("prologue-bgm-variation.mp3") and music.scene_music.p_bay.role == "bgm"
		and music.scene_music.p_veyr.file == music.chapters.Prologue.bgm.file and music.scene_music.p_meeting.file == music.chapters.Prologue.bgm.file,
		"The bay plays the Prologue BGM variation; Veyr and Sentinel Point keep the Three Nights BGM")
	# The tapes catch two mornings, but in the apartment Nora greets Steve once and leaves once.
	var greetings := 0
	var departures := 0
	var flat: Dictionary = scenes[_scene_index(state, "c1_flat")]
	var lines: Array = flat.context + flat.intro + flat.outro
	for task: Dictionary in flat.tasks:
		lines += task.get("lead", []) + task.lines
	for topic: Dictionary in flat.talk:
		lines += topic.lines
	for id: String in lines:
		var line: Dictionary = state.content.lines[id]
		if line.speaker == "iris" and str(line.get("delivery", "live")) == "live":
			greetings += int(str(line.text).begins_with("Good morning"))
			departures += int(str(line.text).contains("feed Admiral and the otters"))
	check(greetings == 1 and departures == 1, "In the apartment Nora says good morning once and leaves for the otters once")

func _check_chapter_replay() -> void:
	var state := NightCampaign.new()
	var chapters: Array = state.chapter_list()
	check(chapters.size() == 15, "Every campaign chapter can be listed")
	check(chapters[0].chapter == "Prologue" and chapters[0].scene == 0 and chapters[1].chapter == "Chapter 1",
		"Chapter list follows campaign order")
	var target := _scene_index(state, "c4_safe")
	while int(state.data.scene) < target:
		var moved := false
		while not state.can_leave():
			for task: Dictionary in state.current().tasks:
				if not state.available(task.id):
					continue
				if not task.actor.is_empty():
					state.switch_actor(task.actor)
				var solution: Array = task.get("puzzle", {}).get("solution", []).duplicate()
				for i: int in solution.size():
					solution[i] = int(solution[i])
				check(state.choose(task.id, int(task.answer), solution).ok, "Reach the Chapter 4 checkpoint")
				moved = true
		check(moved, "Chapter checkpoint route always has a next task")
		state.mark_seen(state.current().get("context", []) + state.current().intro)
		state.advance()
	var checkpoint: Dictionary = state.chapter_checkpoint(target)
	check(not checkpoint.is_empty() and state.validate(checkpoint).is_empty(), "Chapter replay starts from a valid checkpoint")
	check(int(checkpoint.scene) == target and checkpoint.scene_id == "c4_safe" and checkpoint.chapter == "Chapter 4",
		"Chapter replay opens on its first scene")
	check(checkpoint.done.all(func(id: String): return int(state.task_scene[id]) < target),
		"Chapter replay excludes current and future tasks")
	check(checkpoint.finished == false and checkpoint.case_boards.is_empty() and checkpoint.walk_positions.is_empty(),
		"Chapter replay starts without a future or in-scene draft")
	check(state.restore(checkpoint) and state.current().id == "c4_safe", "Chapter checkpoint restores without changing the source")
	var fresh := NightCampaign.new()
	check(fresh.chapter_checkpoint(target).is_empty(), "Future chapters stay locked until reached")

func _check_migration() -> void:
	var old_order: Array = NightCampaign.ORDER_V1
	var probe := NightCampaign.new()
	# A player who had reached Chapter 4 under the old order keeps their place.
	var at_c4 := probe.data.duplicate(true)
	at_c4.content = "campaign-1"
	at_c4.scene = old_order.find("c4_safe")
	at_c4.actor = "steve"
	for i: int in old_order.find("c4_safe"):
		for scene: Dictionary in probe.content.scenes:
			if scene.id == old_order[i]:
				for task: Dictionary in scene.tasks:
					at_c4.done.append(task.id)
				at_c4.seen.append_array(scene.intro)
	at_c4.hints = {"p_meeting.terms": 2}
	check(probe.validate(at_c4).is_empty() and probe.restore(at_c4), "Accept a campaign-1 save from Chapter 4")
	check(probe.current().id == "c4_safe" and probe.data.content == probe.content.version, "Keep the Chapter 4 position under the new order")
	check(not probe.data.done.has("p_meeting.terms") and probe.data.done.has("p_veyr.levels") and not probe.data.hints.has("p_meeting.terms"), "Replay Sentinel Point later, keep the finished Veyr memory")
	# A player inside the old three-night prologue starts again at the bay.
	var in_prologue := NightCampaign.new().data.duplicate(true)
	in_prologue.content = "campaign-1"
	in_prologue.scene = 1
	in_prologue.actor = "helen"
	in_prologue.done = ["p_veyr.shield", "p_veyr.levels", "p_veyr.record"]
	check(probe.restore(in_prologue) and probe.current().id == "p_bay" and probe.data.done.is_empty() and probe.data.actor == "frank", "Old prologue saves begin at the bay")
	var v093: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/v0.9.3-save.json"))
	check(probe.restore(v093), "Load a v0.9.3 save fixture")
	check(probe.current().id == "p_bay" and probe.data.done.is_empty() and probe.data.seen.is_empty(), "Drop removed ids and fall back to the chapter start")
	# A line cut from the script leaves the transcript of a current save, not the save itself.
	var heard: Dictionary = NightCampaign.new().data.duplicate(true)
	var first_line: String = probe.content.scenes[0].intro[0]
	heard.seen = ["c1_flat.sunday.01", first_line]
	check(probe.restore(heard) and probe.data.seen == [first_line], "Forget transcript lines that were cut from the script")
	heard.seen = [42]
	check(not probe.validate(heard).is_empty(), "Still reject a malformed transcript")
	var station := NightCampaign.new()
	_reach_scene(station, "c10_station")
	for id: String in ["c10_station.playlist", "c10_station.route"]:
		var task: Dictionary = station.task_index[id]
		station.choose(id, int(task.answer), task.puzzle.solution)
	var old_desk: Dictionary = station.data.duplicate(true)
	old_desk.erase("puzzle_scores")
	old_desk.erase("puzzle_drafts")
	old_desk.case_boards["c10_station.relay"] = {"stage": 0, "placements": [[2, -1, 1]]}
	check(probe.restore(old_desk) and probe.current().id == "c10_station"
		and probe.available("c10_station.relay") and probe.data.case_boards.is_empty()
		and probe.data.done == old_desk.done, "An old relay board save reopens at the new receiver without losing progress")

func _check_script_v2_runtime() -> void:
	var state := NightCampaign.new()
	var flat_index := _scene_index(state, "c1_flat")
	state.data.scene = flat_index
	state.data.scene_id = "c1_flat"
	var gated: Dictionary
	for topic: Dictionary in state.current().get("talk", []):
		if not str(topic.get("after", "")).is_empty():
			gated = topic
			break
	check(not gated.is_empty(), "Chapter 1 includes task-gated small talk")
	check(gated not in state.available_talk("iris"), "Small talk waits for its scene task")
	state.data.done = [gated.after]
	var topics: Array = state.available_talk("iris")
	check(gated in topics, "Small talk unlocks after its scene task")
	check(not state.talk_heard(gated), "A topic is unheard before its lines play")
	state.mark_seen(gated.lines)
	check(state.talk_heard(gated), "A topic is heard after all its lines play")
	# A topic may instead wait for a line, so it opens once two people have met.
	var met: Dictionary = gated.duplicate(true)
	met.after = "c1_flat.in.09"
	state.current().talk.append(met)
	state.data.done = []
	check(met not in state.available_talk(str(met.speaker)), "Small talk waits for the line where two people meet")
	state.mark_seen([met.after])
	check(met in state.available_talk(str(met.speaker)), "Small talk opens once the meeting line has played")
	state.current().talk.erase(met)
	state.data.scene = 0
	state.data.scene_id = state.content.scenes[0].id
	state.data.done = []
	var lead_id := "c1_flat.saturday"
	var lead: Array = state.unseen_lead(lead_id)
	check(not lead.is_empty(), "A new lead exposes its lead-in lines")
	state.mark_seen(lead)
	check(state.unseen_lead(lead_id).is_empty(), "A lead-in plays only once per save")
	check(state.perspective_name("p_veyr.levels") == "The Archivist", "Background labels use the scene point of view")
	check(state.perspective_name("c9_gallery.antenna") == "Stephen", "Background labels use the task actor")
	check(state.lock_reason("p_bay.message") == "Solve “Frank’s radio” first", "Locked leads name the prerequisite")
	state.data.scene = _scene_index(state, "p_bay")
	state.data.actor = "frank"
	var task: Dictionary = state.task_index["p_bay.message"]
	state.data.done = ["p_bay.tune"]
	var miss: Dictionary = state.choose(task.id, 1)
	check(not miss.ok and miss.reason == task.wrong["1"], "Wrong choices use their authored reason")
	check(not miss.offer_hint and int(state.data.misses[task.id]) == 1, "The first miss records recoverable progress")
	miss = state.choose(task.id, 2)
	check(miss.offer_hint and int(state.data.misses[task.id]) == 2, "Two misses offer hint one without revealing it")
	for level: int in 3:
		state.hint(task.id)
	check(not state.answer_available(task.id), "Hint three alone does not reveal the answer")
	state.choose(task.id, 1)
	check(not state.answer_available(task.id), "One later miss keeps the answer hidden")
	state.choose(task.id, 2)
	check(state.answer_available(task.id), "Two misses after hint three offer the separate answer")
	check(state.reveal_answer(task.id) and state.answer_text(task.id).contains(task.options[int(task.answer)]), "Answer reveal is explicit and persistent")
	var solved: Dictionary = state.choose(task.id, int(task.answer))
	check(solved.ok and solved.finding == task.finding, "A solved task returns its finding line")

func _reach_scene(state: NightCampaign, scene_id: String) -> void:
	var target := _scene_index(state, scene_id)
	while int(state.data.scene) < target:
		_solve_current_scene(state,"Reach "+scene_id)
		state.advance()

func _solve_current_scene(state: NightCampaign, label: String) -> void:
	while not state.can_leave():
		var progressed:=false
		for task: Dictionary in state.current().tasks:
			if not state.available(task.id):
				continue
			if not task.actor.is_empty():
				state.switch_actor(task.actor)
			var solution: Array=task.get("puzzle",{}).get("solution",[]).duplicate()
			check(state.choose(task.id,int(task.answer),solution).ok,label+" through "+task.id)
			progressed=true
		check(progressed,label+" has an available lead")
		if not progressed:
			return

func _check_puzzle_save_state() -> void:
	var state:=NightCampaign.new()
	_reach_scene(state,"c3_house")
	var passes:=0
	while not state.available("c3_house.mail") and passes<state.current().tasks.size():
		passes+=1
		var progressed:=false
		for task: Dictionary in state.current().tasks:
			if task.id!="c3_house.mail" and state.available(task.id):
				var solution: Array=task.get("puzzle",{}).get("solution",[]).duplicate()
				check(state.choose(task.id,int(task.answer),solution).ok,"Reach Dale’s delivery")
				progressed=true
		if not progressed:
			break
	check(state.available("c3_house.mail"),"Stop before solving Dale’s delivery")
	var old_choice_save: Dictionary=state.data.duplicate(true)
	old_choice_save.misses["c3_house.mail"]=1
	old_choice_save.missed_options["c3_house.mail"]=[0]
	check(state.validate(old_choice_save).is_empty() and state.restore(old_choice_save),
		"Restore an older choice save after Dale’s delivery becomes an order board")
	var mail: Dictionary=state.task_index["c3_house.mail"]
	check(state.choose(mail.id,int(mail.answer),mail.puzzle.solution).ok,"Solve the converted delivery board")
	_solve_current_scene(state,"Finish the house")
	check(state.advance(),"Finish the remaining house leads before the archive")
	var power_id:="c3_archive.power"
	var draft: Dictionary=state.board_draft(power_id)
	draft.placements[0][0]=int(state.task_index[power_id].puzzle.stages[0].answer[0])
	check(state.store_board(power_id,draft),"Store a partial evidence board on the changed power task")
	state.record_puzzle_score(power_id,1,state.task_index[power_id].puzzle.solution.size())
	var checkpoint_save: Dictionary=state.data.duplicate(true)
	check(state.validate(checkpoint_save).is_empty(),"Validate partial board and puzzle score in a save")
	var restored:=NightCampaign.new()
	check(restored.restore(checkpoint_save)
		and restored.board_draft(power_id).placements==draft.placements
		and int(restored.data.puzzle_scores[power_id].best)==1,
		"Restore partial board placement and scoring")
	var row_id:="c3_archive.paper"
	var values: Array=[]
	for row: Dictionary in state.task_index[row_id].puzzle.rows:
		values.append(-1)
	values[0]=0
	check(restored.store_puzzle_draft(row_id,{"values":values,"offset":0.0}),
		"Store a retry draft for a row puzzle")
	var retry_save: Dictionary=restored.data.duplicate(true)
	check(restored.restore(retry_save) and restored.puzzle_draft(row_id).values==values,
		"Restore row selections for a retry")

func _check_instrument_progress() -> void:
	var state := NightCampaign.new()
	_reach_scene(state, "c1_pier")
	var id := "c1_pier.bait"
	var task: Dictionary = state.task_index[id]
	check(task.puzzle.get("mode") == "trace", "The pier asks for a measured sound, not four card matches")
	if task.puzzle.get("mode") != "trace":
		return
	for prior: Dictionary in state.current().tasks:
		if prior.id == id:
			break
		check(state.choose(prior.id, int(prior.answer), prior.get("puzzle", {}).get("solution", [])).ok,
			"Reach the pier recording")
	state.hint(id)
	var legacy := state.data.duplicate(true)
	legacy.case_boards[id] = {"stage": 0, "placements": [[0, -1, 2, -1]]}
	check(state.restore(legacy) and state.available(id) and state.data.done == legacy.done
		and state.data.case_boards.is_empty() and int(state.data.hints[id]) == 1,
		"An old card placement never blocks an upgraded case or loses journal progress")
	check(state.store_puzzle_draft(id, {"controls": [1, 2, -1]}), "Save the first pin on the dock track")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.data))
	check(state.restore(saved) and state.puzzle_draft(id).controls == [1, 2, -1],
		"One measurement survives a JSON round trip")
	for bad: Array in [[1, 2], [3, 0, 1], [1, 1.5, -1], [1, 7, 2], [1, -1, 6], [1, 2, 999]]:
		saved.puzzle_drafts[id].controls = bad
		check(not state.validate(saved).is_empty(), "Reject a malformed instrument reading " + str(bad))

	_reach_scene(state, "c2_aquarium")
	id = "c2_aquarium.plan"
	task = state.task_index[id]
	legacy = state.data.duplicate(true)
	legacy.puzzle_drafts[id] = {"values": [1, -1], "offset": 0}
	check(state.restore(legacy) and state.available(id) and state.puzzle_draft(id).is_empty(),
		"An earlier settings save can open the new pipe plan")
	var turns: Array = task.puzzle.solution.duplicate()
	check(not state.choose(id, int(task.answer), []).ok, "A blank route cannot open the north wing")
	turns[0] = 99
	check(not state.choose(id, int(task.answer), turns).ok, "Invalid rotations cannot bypass the route")
	turns[0] = (int(task.puzzle.solution[0]) + 1) % 2
	check(state.choose(id, int(task.answer), turns).ok,
		"A continuous path works even if an unused pipe is turned differently")

	_reach_scene(state, "c6_iris")
	id = "c6_iris.alibi"
	task = state.task_index[id]
	state.switch_actor("stephen")
	check(state.choose(id, int(task.answer), [14, 7, 12, 0]).reason == task.puzzle.feedback,
		"The bread slip is wrong while it runs on oven time")
	check(state.choose(id, int(task.answer), [10, 7, 10, 2]).reason == task.puzzle.feedback,
		"Turning a true clock to 8:10 does not make an alibi")
	check(state.choose(id, int(task.answer), [10, 7, 12, 1]).reason == task.puzzle.slips[1].miss,
		"The bus driver is on radio time but never looks up")
	check(state.choose(id, int(task.answer), [10, 5, 12, 0]).ok,
		"Only the errand Stephen runs needs its clock corrected")

func _check_storybook_caption_cleanup() -> void:
	var STORYBOOK := load("res://ui/storybook.gd")
	var book = STORYBOOK.new()
	root.add_child(book)
	var old_label := Label.new()
	old_label.text = "Opening line"
	book.caption_box.add_child(old_label)
	book.captions.append(old_label)
	book.caption_times.append(0.0)
	book._clear_captions()
	check(book.captions.is_empty() and book.caption_box.get_child_count() == 0,
		"Story opening removes old caption nodes immediately")
	book.queue_free()

## A stalled frame can hide the music clock and then return it behind the free-running
## fallback. The book must not jump ahead, fall back, and narrate a caption a second time.
func _check_storybook_clock_hitch() -> void:
	var fake := GDScript.new()
	fake.source_code = "extends Node\nvar current_file := \"\"\nvar at := 0.0\n" \
		+ "func play_story(file: String, _bar: float, _keep: bool) -> bool:\n\tcurrent_file = file\n\treturn true\n" \
		+ "func track_for_file(file: String) -> Dictionary:\n\treturn {\"file\": file, \"bpm\": 75.0, \"beat\": 0.0}\n" \
		+ "func bar_length(_track: Dictionary) -> float:\n\treturn 3.2\n" \
		+ "func bar_time(_track: Dictionary, bar: float) -> float:\n\treturn bar * 3.2\n" \
		+ "func position() -> float:\n\treturn at\n" \
		+ "func seek(seconds: float) -> void:\n\tat = seconds\n"
	fake.reload()
	var score: Node = fake.new()
	root.add_child(score)
	var STORYBOOK := load("res://ui/storybook.gd")
	var book = STORYBOOK.new()
	root.add_child(book)
	book.set_process(false)
	var narrated: Array[String] = []
	book.narrate.connect(func(line: Dictionary): narrated.append(str(line.text)))
	book.play({"title": "Opening", "music": {"file": "res://opening.mp3", "bar": 0}, "end_bar": 8,
		"panels": [
			{"bar": 0, "image": "res://icon.png", "lines": [
				{"bar": .25, "text": "Bellwether.", "seconds": 1.0},
				{"bar": 1.5, "text": "Six thousand people.", "seconds": 1.0}]},
			{"bar": 3.5, "image": "res://icon.png", "lines": [
				{"bar": 3.75, "text": "I'm Steve Mercer.", "seconds": 1.0}]}]}, score)
	while score.at < 5.5:
		score.at += .05
		book._process(.05)
	check(narrated == ["Bellwether.", "Six thousand people."], "The opening narrates its first page in order")
	# The music clock is unavailable for one long, stalled frame, then resumes where it was.
	score.at = -1.0
	book._process(6.0)
	score.at = 5.6
	for i: int in 20:
		score.at += .05
		book._process(.05)
	check(narrated.count("Six thousand people.") == 1, "A stalled frame never narrates an opening line twice")
	check(book.index == 0, "A stalled frame does not turn the page before the music reaches it")
	book.queue_free()
	score.queue_free()

## Two captions that appear while Steve is still speaking are both narrated, in order, and
## the last picture holds until his final line ends instead of cutting it with the music.
func _check_storybook_narrates_every_caption() -> void:
	var fake := GDScript.new()
	fake.source_code = "extends Node\nvar current_file := \"\"\nvar at := 0.0\nvar faded := false\n" \
		+ "func play_story(file: String, _bar: float, _keep: bool) -> bool:\n\tcurrent_file = file\n\treturn true\n" \
		+ "func track_for_file(file: String) -> Dictionary:\n\treturn {\"file\": file, \"bpm\": 75.0, \"beat\": 0.0}\n" \
		+ "func bar_length(_track: Dictionary) -> float:\n\treturn 3.2\n" \
		+ "func bar_time(_track: Dictionary, bar: float) -> float:\n\treturn bar * 3.2\n" \
		+ "func position() -> float:\n\treturn at\n" \
		+ "func seek(seconds: float) -> void:\n\tat = seconds\n" \
		+ "func fade_out(_seconds: float) -> void:\n\tfaded = true\n\tcurrent_file = \"\"\n"
	fake.reload()
	var score: Node = fake.new()
	root.add_child(score)
	var book = load("res://ui/storybook.gd").new()
	root.add_child(book)
	book.set_process(false)
	var narrated: Array[String] = []
	var closed := [false]
	book.narrate.connect(func(line: Dictionary): narrated.append(str(line.text)))
	book.finished.connect(func(): closed[0] = true)
	book.play({"title": "Aftermath", "music": {"file": "res://aftermath.mp3", "bar": 0}, "end_bar": 2,
		"panels": [{"bar": 0, "image": "res://icon.png", "lines": [
			{"bar": .1, "text": "A long first line.", "seconds": 4.0},
			{"bar": .5, "text": "So now I am home.", "seconds": 1.5},
			{"bar": .5, "text": "This is the story.", "seconds": 1.5}]}]}, score)
	var held_past_music := false
	var clock := 0.0
	while not closed[0] and clock < 20.0:
		clock += .05
		if not score.faded:
			score.at += .05
		book._process(.05)
		held_past_music = held_past_music or (clock > 6.6 and book.visible and book.closing < 0.0)
	check(narrated == ["A long first line.", "So now I am home.", "This is the story."], "Narrate every caption on a page, in order")
	check(held_past_music and score.faded, "Hold the last picture until the final line ends, and fade the music")
	check(closed[0] and clock > 7.4, "Close the book after the final line")
	book.queue_free()
	score.queue_free()

## A suspended or stalled browser audio clock (returning 0.0 or a frozen timestamp)
## must never trap a storybook cutscene or chapter title card from starting the next chapter.
func _check_stalled_audio_never_blocks_cutscene() -> void:
	var fake := GDScript.new()
	fake.source_code = "extends Node\nvar current_file := \"\"\nvar current_track := {\"bpm\": 75.0, \"beat\": 0.0}\nvar at := 0.0\n" \
		+ "func play_story(file: String, _bar: float, _keep: bool) -> bool:\n\tcurrent_file = file\n\treturn true\n" \
		+ "func track_for_file(file: String) -> Dictionary:\n\treturn {\"file\": file, \"bpm\": 75.0, \"beat\": 0.0}\n" \
		+ "func bar_length(_track: Dictionary) -> float:\n\treturn 3.2\n" \
		+ "func bar_time(_track: Dictionary, bar: float) -> float:\n\treturn bar * 3.2\n" \
		+ "func active_bar_length() -> float:\n\treturn 3.2\n" \
		+ "func position() -> float:\n\treturn at\n" \
		+ "func fade_out(_seconds: float) -> void:\n\tcurrent_file = \"\"\n" \
		+ "func seek(seconds: float) -> void:\n\tat = seconds\n"
	fake.reload()
	var score: Node = fake.new()
	root.add_child(score)
	var STORYBOOK := load("res://ui/storybook.gd")
	var book = STORYBOOK.new()
	root.add_child(book)
	book.set_process(false)
	var closed := [false]
	var narrated: Array[String] = []
	book.narrate.connect(func(line: Dictionary): narrated.append(str(line.text)))
	book.finished.connect(func(): closed[0] = true)
	# Case 1: browser audio clock stays frozen at 0.0 from the very start of the cutscene.
	score.at = 0.0
	book.play({"title": "Into the water", "music": {"file": "res://ch2.mp3", "bar": 0}, "end_bar": 3,
		"panels": [
			{"bar": 0, "image": "res://icon.png", "lines": [{"bar": .25, "text": "Nobody swam.", "seconds": 1.0}]},
			{"bar": 1.5, "image": "res://icon.png", "lines": [{"bar": 1.75, "text": "Only footprints.", "seconds": 1.0}]}]}, score)
	for i: int in 320:
		if closed[0]:
			break
		book._process(.05)
	check(closed[0], "Storybook finishes even when the browser music clock stays frozen at 0.0")
	check(narrated == ["Nobody swam.", "Only footprints."], "Stalled storybook still advances every panel and caption")
	# Case 2: music advances for 2 seconds, then stalls mid-cutscene.
	closed[0] = false
	narrated.clear()
	score.at = 0.0
	book.play({"title": "Into the water", "music": {"file": "res://ch2.mp3", "bar": 0}, "end_bar": 3,
		"panels": [
			{"bar": 0, "image": "res://icon.png", "lines": [{"bar": .25, "text": "First.", "seconds": 1.0}]},
			{"bar": 1.5, "image": "res://icon.png", "lines": [{"bar": 1.75, "text": "Second.", "seconds": 1.0}]}]}, score)
	for i: int in 320:
		if closed[0]:
			break
		if i < 40:
			score.at += .05
		book._process(.05)
	check(closed[0] and narrated == ["First.", "Second."], "Storybook finishes cleanly when browser music stalls mid-cutscene")
	book.queue_free()
	# Case 3: Title card when browser music clock stays frozen at 0.0.
	var CARD := load("res://ui/title_card.gd")
	var card = CARD.new()
	root.add_child(card)
	card.set_process(false)
	var card_done := [false]
	card.finished.connect(func(): card_done[0] = true)
	score.at = 0.0
	card.play({"chapter": {"kicker": "Chapter 2", "title": "The Aquarium Is Closed", "when": "Just after midnight", "goal": "Find Nora."}},
		"Aquarium north wing", score)
	for i: int in 300:
		if card_done[0]:
			break
		card._process(.05)
	check(card_done[0], "Chapter title card finishes even when the browser music clock stays frozen")
	card.queue_free()
	score.queue_free()

func _initialize() -> void:
	var state := NightCampaign.new()
	check(state.content.scenes.size()==34,"Every authored location is present")
	check(state.content.lines["c2_ship.command.01"].audio=="recording.release"
		and state.content.lines["c2_ship.escape.01"].audio=="recording.release",
		"The captured release command and its replay share one exact recording")
	check(state.validate(state.data).is_empty(),"Fresh state validates")
	check(not state.mark_theory("greeting","stand_in","open"), "The notebook cannot enter a future theory")
	var forged: Dictionary = state.data.duplicate(true)
	forged.notebook.marks["stand_in"] = "open"
	check(not state.validate(forged).is_empty(), "Reject future notebook marks from a save")
	forged = state.data.duplicate(true)
	forged.notebook.notes["greeting"] = "Too early."
	check(not state.validate(forged).is_empty(), "Reject notes on an unreached case")
	var wake_index := int(state.task_scene["c9_wake.rook"])
	check("nora" in state.content.scenes[wake_index].actors and state.task_index["c9_wake.rook"].actor == "nora" and state.task_index["c9_wake.agnes"].actor == "nora", "Nora can direct the Chapter 9 sleeper rescues after Iris releases her")
	check(not state.advance(),"Cannot skip an unresolved opening")
	_check_story_shape(state)
	_check_chapter_replay()
	_check_migration()
	_check_script_v2_runtime()
	_check_puzzle_save_state()
	_check_instrument_progress()
	_check_storybook_caption_cleanup()
	_check_storybook_clock_hitch()
	_check_storybook_narrates_every_caption()
	_check_stalled_audio_never_blocks_cutscene()
	check(not state.switch_actor("saren"),"Cannot switch to an unavailable actor")
	var ids: Dictionary={}
	for scene: Dictionary in state.content.scenes:
		check(not ids.has(scene.id),"Unique scene "+scene.id)
		ids[scene.id]=true
		for task: Dictionary in scene.tasks:
			if task.has("art"):
				check(ResourceLoader.exists(task.art), "Imported task art " + task.id)
			check(task.answer>=0 and task.answer<task.options.size(),"Valid answer "+task.id)
			for required: String in task.requires:
				check(state.task_index.has(required),"Known prerequisite "+required)
			for line: String in task.lines:
				check(state.content.lines.has(line),"Known spoken line "+line)
		if scene.has("departure_art"):
			check(ResourceLoader.exists(scene.departure_art), "Imported departure art " + scene.id)
	# Exhaust every valid task order per scene, including wrong answers and actor changes.
	for scene_index: int in range(state.content.scenes.size()):
		var frontier: Array[Dictionary]=[state.data.duplicate(true)]
		var visited: Dictionary={}
		var terminal: Dictionary={}
		while not frontier.is_empty():
			var candidate: Dictionary=frontier.pop_back()
			var sorted_done: Array=candidate.done.duplicate()
			sorted_done.sort()
			var key:=JSON.stringify(sorted_done)
			if visited.has(key):
				continue
			visited[key]=true
			check(state.restore(candidate),"Reachable state restores")
			if state.can_leave():
				terminal=candidate
				continue
			var exits:=0
			for task: Dictionary in state.current().tasks:
				state.restore(candidate)
				if not state.available(task.id):
					continue
				exits+=1
				state.restore(candidate)
				if not task.actor.is_empty():
					state.switch_actor(task.actor)
				var before_done: Array=state.data.done.duplicate()
				# Script-v2 beats have one Continue action and nothing to get wrong.
				if task.options.size() > 1:
					var bad: int=(int(task.answer)+1)%task.options.size()
					check(not state.choose(task.id,bad).ok,"Wrong answer rejected "+task.id)
					check(state.data.done==before_done and int(state.data.misses.get(task.id,0))>=1,"Wrong answer preserves progress and records the miss")
				else:
					check(task.get("type","")=="beat","Only authored beats have a single action "+task.id)
				var solution: Array=task.get("puzzle",{}).get("solution",[]).duplicate()
				if task.has("puzzle"):
					check(not state.choose(task.id,int(task.answer)).ok,"Puzzle cannot bypass settings "+task.id)
					var invalid: Array=solution.duplicate()
					invalid[0]=float(invalid[0])+0.5
					check(not state.choose(task.id,int(task.answer),invalid).ok,"Reject fractional settings "+task.id)
					for i: int in range(solution.size()):
						solution[i]=int(solution[i])
				check(state.choose(task.id,int(task.answer),solution).ok,"Correct approach succeeds "+task.id)
				check(not state.choose(task.id,int(task.answer)).ok,"Completed task is idempotent")
				frontier.append(state.data.duplicate(true))
			check(exits>0,"No reachable dead end in "+state.current().id)
		check(not terminal.is_empty(),"Scene has a complete solution")
		state.restore(terminal)
		check(state.advance(),"Advance completed scene")
		check(state.validate(state.data).is_empty(),"Progress remains valid")
	check(state.data.finished,"Full campaign reaches post-credits completion")
	check(state.mark_theory("greeting", "grief", "struck") and state.mark_theory("greeting", "grief", "open"), "Earlier case marks remain reversible through the ending")
	check(state.write_case_note("greeting", "Ask about the cough.") and state.validate(state.data).is_empty(), "Validate a personal notebook after credits")
	check(not state.write_case_note("greeting", "x".repeat(NightCampaign.NOTE_LIMIT + 1)), "Bound custom notes")
	forged = state.data.duplicate(true)
	forged.notebook.notes["greeting"] = {"bad":"entry"}
	check(not state.validate(forged).is_empty(), "Reject a malformed journal even when the case is unlocked")
	forged = state.data.duplicate(true)
	forged.erase("notebook")
	forged.erase("walk_positions")
	check(state.restore(forged) and state.data.notebook.marks.is_empty() and state.data.finished, "Read original schema-2 saves without losing progress")
	check(state.data.done.size()==state.task_index.size(),"Every puzzle solved")
	var bad_state: Dictionary=state.data.duplicate(true)
	bad_state.done.pop_front()
	check(not state.validate(bad_state).is_empty(),"Reject missing earlier puzzle")
	bad_state=state.data.duplicate(true)
	bad_state.done.append("invented")
	check(not state.validate(bad_state).is_empty(),"Reject unknown journal entry")
	bad_state=state.data.duplicate(true)
	bad_state.hints={"p_veyr.record":2.5}
	check(not state.validate(bad_state).is_empty(),"Reject fractional hint counter")
	var directory:=OS.get_environment("NIGHT_NINE_SAVE_DIR").path_join("campaign-test-"+str(OS.get_process_id()))
	var saves:=NightSaves.new(directory,state.validate)
	check(saves.write_slot("full",state.data),"Save complete campaign")
	check(saves.read_slot("full").get("ok",false),"Reload complete campaign")
	check(not saves.write_slot("../escape",state.data),"Reject save path traversal")
	check(saves.write_slot("full",state.data),"Preserve previous good backup")
	var file:=FileAccess.open(directory.path_join("full.json"),FileAccess.WRITE)
	file.store_string("broken")
	file.close()
	check(saves.read_slot("full").get("recovered",false),"Recover backup after interrupted/corrupt save")
	var exported: Dictionary = saves.export_slot("full")
	check(exported.get("ok", false) and exported.get("recovered", false), "Export the last valid save when the primary file is corrupt")
	check(saves.import_slot("imported", exported.text), "Import a portable backup into a separate slot")
	var imported: Dictionary = saves.read_slot("imported")
	check(imported.get("ok", false) and imported.state.finished and imported.state.done == state.data.done, "Portable backup retains completed campaign progress")
	var original_import: String = FileAccess.get_file_as_string(directory.path_join("imported.json"))
	var envelope: Dictionary = JSON.parse_string(exported.text)
	envelope.payload = "{}"
	check(not saves.import_slot("imported", JSON.stringify(envelope)), "Reject a backup with altered contents and an unchanged checksum")
	envelope.payload = JSON.stringify(bad_state)
	envelope.sha256 = str(envelope.payload).sha256_text()
	check(not saves.import_slot("imported", JSON.stringify(envelope)), "Reject invalid campaign state even with a valid backup checksum")
	envelope.payload = "null"
	envelope.sha256 = str(envelope.payload).sha256_text()
	check(not saves.import_slot("imported", JSON.stringify(envelope)), "Reject a backup whose valid JSON payload is not an object")
	check(not saves.import_slot("imported", "{broken"), "Reject malformed backup JSON")
	check(not saves.import_slot("imported", "x".repeat(NightSaves.MAX_BYTES + 1)), "Reject an oversized imported backup")
	check(FileAccess.get_file_as_string(directory.path_join("imported.json")) == original_import, "Rejected imports preserve the existing save")
	var result:={"checks":checks,"failures":failures,"scenes":state.content.scenes.size(),"puzzles":state.task_index.size(),"all_orders_explored":true}
	var output:=FileAccess.open("res://../tmp/qa/campaign-core-results.json",FileAccess.WRITE)
	output.store_string(JSON.stringify(result,"\t"))
	output.close()
	print(JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
