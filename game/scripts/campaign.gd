extends Node
## Native point-and-click campaign. Dialogue and voices share immutable line IDs.
var campaign := NightCampaign.new()
var saves: NightSaves
const ILLUSTRATED_STAGE := preload("res://render/illustrated/room.gd")
const CHAPTER_STAGE := preload("res://render/illustrated/campaign_room.gd")
const BAY_RECEIVER := preload("res://render/illustrated/bay_receiver.gd")
const SCORE := preload("res://audio/campaign_score.gd")
var receiver: Control
const PROP_BUTTON := preload("res://render/illustrated/prop_button.gd")
const PERFORMANCE_TEXT := {"conversation":"speaks","read":"reads","kneel":"kneels for a closer look",
	"operate":"works the controls","listen":"listens","observe":"looks closer","reach":"reaches out"}
var stage: Variant
var root: Control
var title: Label
var objective: Label
var status: Label
var speaker: Label
var words: RichTextLabel
var interaction: VBoxContainer
var dialogue_panel: PanelContainer
var menu: PanelContainer
var pause_shade: ColorRect
var scene_focus: Control
var title_art: TextureRect
var menu_settings: VBoxContainer
var menu_resume: Button
var menu_save: Button
var menu_load: Button
var menu_heading: Label
var menu_box: VBoxContainer
var menu_chapters: Button
var menu_replay_exit: Button
## Play Chapters replaces the menu column inside the same panel, over the chapter's painting.
var chapter_panel: VBoxContainer
var chapter_scroll: ScrollContainer
var chapter_list: VBoxContainer
var chapter_return: Button
var chapter_buttons: Array[Button] = []
var chapters_open := false
var chapter_backdrop: Control
var chapter_art: TextureRect
var chapter_art_back: TextureRect
var chapter_art_tween: Tween
var chapter_kicker: Label
var chapter_title: Label
var chapter_when: Label
var chapter_goal: Label
var chapter_preview := -1
var chapter_preview_timer: Timer
const CHAPTER_PICTURES := "res://assets/illustrated/chapters/"
const MARK_ICON := preload("res://ui/mark_icon.gd")
const CHAPTER_THUMB := Vector2(154, 87)
var browser_storage: RefCounted
var browser_storage_dialog: AcceptDialog
var browser_storage_status: Label
var browser_export: Button
var settings_open := false
var journal: PanelContainer
const CASEBOOK := preload("res://ui/hypothesis_notebook.gd")
var casebook: CASEBOOK
var actor: OptionButton
var actor_bar: HBoxContainer
const LIGHT_BEAT := 2.15
var light_remaining := -1.0
var cut_duration := LIGHT_BEAT
var cut_play_time := 0.0
var skipping_departure := false
var object_list: Button
const PERSON_TARGET := preload("res://render/illustrated/person_target.gd")
var person_target: PERSON_TARGET
var end_card: PanelContainer
const CLOSING_CREDITS := preload("res://ui/closing_credits.gd")
var credit_reel: CLOSING_CREDITS
var credit_list: PanelContainer
var credit_list_button: Button
var credit_list_open := false
var credits_panel: ColorRect
var credits_title: Label
var credits_body: RichTextLabel
var credits_toggle: Button
var credits_return: Button
var credits_prior_focus: Control
var showing_notices:=false
var credits_before_signal := false
var cut_skip: Button
var next_button: Button
var hotspots: Array[Button] = []
var voice: AudioStreamPlayer
var last_voice_pos := -1.0
var voice_stall := 0.0
var ambience: AudioStreamPlayer
## The previous location's ambience, fading out under the new one.
var ambience_out: AudioStreamPlayer
var ambience_level := 1.0
var ambience_out_level := 0.0
var ambience_db := -12.0
var ambience_out_db := -12.0
const AMBIENCE_IN_SECONDS := 2.4
const AMBIENCE_OUT_SECONDS := 2.0
var effect: AudioStreamPlayer
var score: SCORE
var music_volume: HSlider
var listening_inspection := false
var sound_manifest: Dictionary = {}
var new_game_confirmation: ConfirmationDialog
var replaying_chapter := false
var queue: Array = []
var queue_done: Callable
var voice_manifest: Dictionary = {}
## Spoken clips play at one dialogue level. content/voice-levels.json holds each
## clip's measured loudness and true peak (tools/build-voice-levels.py).
const VOICE_TARGET_LUFS := -20.0
## A boost stops before a clip's peaks pass this level at the voice player; the master bus sits 6 dB lower.
const VOICE_PEAK_CEILING_DB := 2.0
const VOICE_MAX_BOOST_DB := 10.0
const VOICE_MAX_CUT_DB := 8.0
var voice_levels: Dictionary = {}
var voice_level := .9
var selected_task := ""
var performance_status := ""
var settings := ConfigFile.new()
var profile := "high"
var started := false
var transitioning := false
var auto_dialogue := true
var line_remaining := 0.0
var active_line := ""
var reaction_active := false
## The place name is due but waits for a flashback painting to dissolve back to the room.
var dateline_waiting := false
const TEXT_SECONDS_BASE := 1.4
const TEXT_SECONDS_PER_CHARACTER := 0.055
const TEXT_SECONDS_MIN := 2.2
const TEXT_SECONDS_MAX := 9.0
const STATUS_FONT_SIZE := 18
const STATUS_TWO_LINE_FONT_SIZE := 15
## Follows a finding on the same status line, so a long finding still fits in two lines.
const NEW_THEORY_NOTE := "A new hypothesis is available in Steve’s notebook."
const DELIVERY_STYLES := {
	"live": {"label": "", "color": Color("647b77"), "text": Color("e9e5d7"), "italic": false},
	"narration": {"label": "NARRATION", "color": Color("b7976e"), "text": Color("f1d9ae"), "italic": true},
	"phone": {"label": "PHONE", "color": Color("6a9fc1"), "text": Color("d9edf7"), "italic": true},
	"radio": {"label": "RADIO", "color": Color("72bdb4"), "text": Color("d8f3ee"), "italic": true},
	"intercom": {"label": "INTERCOM", "color": Color("d4a15d"), "text": Color("ffe4b8"), "italic": true},
	"broadcast": {"label": "BROADCAST", "color": Color("d48776"), "text": Color("ffe0d7"), "italic": true},
	"memory": {"label": "MEMORY", "color": Color("9d8dc4"), "text": Color("e6def8"), "italic": true},
	"voicemail": {"label": "VOICEMAIL", "color": Color("6a9fc1"), "text": Color("d9edf7"), "italic": true},
	"recorded_playback": {"label": "RECORDING", "color": Color("72bdb4"), "text": Color("d8f3ee"), "italic": true},
	"private_recording": {"label": "PRIVATE RECORDING", "color": Color("b7976e"), "text": Color("f1d9ae"), "italic": true}
}
var save_root := ""
const SETTING_ROW := preload("res://ui/setting_row.gd")
const CASE_BOARD := preload("res://ui/case_board.gd")
const INSTRUMENT_PANEL := preload("res://ui/instrument.gd")
var puzzle_controls: Array[SETTING_ROW] = []
var case_board: CASE_BOARD
var closing := false
var tape_playback := false
var tape_compare: NightTapeCompare
const STORYBOOK := preload("res://ui/storybook.gd")
const FULLSCREEN_BUTTON := preload("res://ui/fullscreen_button.gd")
var fullscreen_button: FULLSCREEN_BUTTON
var fullscreen_setting: CheckButton
const TITLE_CARD := preload("res://ui/title_card.gd")
## The three painted "nights" use the illustrated prologue stage wherever they sit in the story.
const PAINTED_NIGHTS := ["p_veyr", "p_meeting", "p_bay"]
var storybooks: Dictionary = {}
## Small interface sounds, synthesized by tools/build-ui-sounds.py.
const UI_SOUNDS := {"solved": preload("res://assets/audio/effects/ui_solved.wav"),
	"wrong": preload("res://assets/audio/effects/ui_wrong.wav"), "hint": preload("res://assets/audio/effects/ui_hint.wav")}
var ui_player: AudioStreamPlayer
var heading_shade: TextureRect
var storybook: STORYBOOK
var title_card: TITLE_CARD
var option_buttons: Dictionary = {}
var puzzle_response: Label
var hint_button: Button
var hint_prompt: Button
var answer_button: Button
var answer_confirmation: ConfirmationDialog
var pending_answer_task := ""
var task_art: TextureRect

func _ready() -> void:
	save_root = NightDesktop.new().save_root().path_join("campaign")
	saves = NightSaves.new(save_root,campaign.validate)
	settings.load(save_root.path_join("settings.cfg"))
	profile = settings.get_value("graphics","profile","high")
	auto_dialogue = bool(settings.get_value("accessibility", "auto_advance_text", true))
	if profile not in ["high","performance"]:
		profile = "high"
	voice_manifest = JSON.parse_string(FileAccess.get_file_as_string("res://content/voice-manifest.json"))
	if FileAccess.file_exists("res://content/voice-levels.json"):
		voice_levels = JSON.parse_string(FileAccess.get_file_as_string("res://content/voice-levels.json")).get("clips", {})
	sound_manifest = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/soundscape-manifest.json"))
	if FileAccess.file_exists("res://content/storybook.json"):
		storybooks = JSON.parse_string(FileAccess.get_file_as_string("res://content/storybook.json")).get("books", {})
	voice = AudioStreamPlayer.new()
	voice.finished.connect(_after_spoken_line)
	add_child(voice)
	ambience = AudioStreamPlayer.new()
	ambience.volume_db = -24
	add_child(ambience)
	ambience_out = AudioStreamPlayer.new()
	add_child(ambience_out)
	effect = AudioStreamPlayer.new()
	effect.volume_db = -10
	add_child(effect)
	ui_player = AudioStreamPlayer.new()
	ui_player.volume_db = -12
	add_child(ui_player)
	score = SCORE.new()
	score.name = "CampaignScore"
	add_child(score)
	_build_ui()
	_load_stage(false)
	menu.show()
	var previous := saves.read_slot("autosave")
	var unlock_issue := ""
	if previous.get("ok", false):
		if not _record_reached_chapters(previous.state):
			unlock_issue = status.text
	var manual := saves.read_slot("manual")
	if manual.get("ok", false):
		if not _record_reached_chapters(manual.state) and unlock_issue.is_empty():
			unlock_issue = status.text
	_status(unlock_issue if not unlock_issue.is_empty() else ("Continue your saved game, or start a new game from the beginning." if previous.get("ok",false) else "Choose New game to begin. The story starts with a short illustrated prologue."))
	if "--campaign-qa" in OS.get_cmdline_user_args():
		var runner: Node = load("res://tests/campaign_runtime_qa.gd").new()
		runner.set("game", self)
		add_child(runner)
	if "--illustrated-prologue-qa" in OS.get_cmdline_user_args():
		var runner: Node = load("res://tests/illustrated_prologue_qa.gd").new()
		runner.set("game", self)
		add_child(runner)
	if "--campaign-input-qa" in OS.get_cmdline_user_args():
		var runner: Node = load("res://tests/campaign_input_qa.gd").new()
		runner.set("game", self)
		add_child(runner)
	if "--showreel" in OS.get_cmdline_user_args():
		var reel: Node = load("res://tests/showreel_capture.gd").new()
		reel.set("game", self)
		add_child(reel)
	if "--story-qa" in OS.get_cmdline_user_args():
		var runner: Node = load("res://tests/story_flow_qa.gd").new()
		runner.set("game", self)
		add_child(runner)
	if "--tape-qa" in OS.get_cmdline_user_args():
		var runner: Node = load("res://tests/tape_compare_qa.gd").new()
		runner.set("game", self)
		add_child(runner)
	if "--staging-qa" in OS.get_cmdline_user_args() or "--staging-capture" in OS.get_cmdline_user_args():
		var runner: Node = load("res://tests/campaign_staging_qa.gd").new()
		runner.set("game", self)
		add_child(runner)
	get_tree().auto_accept_quit = false

func _theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 20
	for type: String in ["Label","Button","RichTextLabel","OptionButton","CheckButton"]:
		theme.set_color("font_color",type,Color("e9e5d7"))
	for state: String in ["normal","hover","pressed","focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("16333d") if state == "normal" else Color("31545b")
		box.border_color = Color("59787c")
		box.set_border_width_all(1)
		box.set_corner_radius_all(5)
		box.content_margin_left = 16
		box.content_margin_right = 16
		box.content_margin_top = 10
		box.content_margin_bottom = 10
		theme.set_stylebox(state,"Button",box)
		theme.set_stylebox(state,"OptionButton",box)
	return theme

func _panel(parent: Node) -> PanelContainer:
	var p := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025,0.065,0.078,0.97)
	style.border_color = Color("647b77")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(22)
	p.add_theme_stylebox_override("panel",style)
	parent.add_child(p)
	return p

func _label(parent: Node, text: String, size: int = 20) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size",size)
	parent.add_child(l)
	return l

func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	b.focus_mode = Control.FOCUS_ALL
	parent.add_child(b)
	return b

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _theme()
	layer.add_child(root)
	# Its own layer, above every overlay, so full screen is always one click away.
	var corner := CanvasLayer.new()
	corner.name = "CornerControls"
	corner.layer = 100
	add_child(corner)
	fullscreen_button = FULLSCREEN_BUTTON.new()
	corner.add_child(fullscreen_button)
	fullscreen_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	fullscreen_button.offset_left = -40
	fullscreen_button.offset_right = -8
	fullscreen_button.offset_top = 6
	fullscreen_button.offset_bottom = 38
	# A soft shade keeps the title and objective readable over bright skies.
	var shade := TextureRect.new()
	shade.name = "HeadingShade"
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fade := Gradient.new()
	fade.set_color(0, Color(0.0, 0.03, 0.04, .78))
	fade.add_point(.55, Color(0.0, 0.03, 0.04, .5))
	fade.set_color(fade.get_point_count() - 1, Color(0.0, 0.03, 0.04, 0.0))
	var fill := GradientTexture2D.new()
	fill.gradient = fade
	# An ellipse from the top-left corner that reaches zero at the shade's right and bottom edges.
	fill.fill = GradientTexture2D.FILL_RADIAL
	fill.fill_from = Vector2(0.0, 0.0)
	fill.fill_to = Vector2(0.0, 1.0)
	shade.texture = fill
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.position = Vector2.ZERO
	shade.size = Vector2(1180, 190)
	root.add_child(shade)
	heading_shade = shade
	var heading := VBoxContainer.new()
	heading.position = Vector2(42,32)
	heading.custom_minimum_size.x = 830
	root.add_child(heading)
	title = _label(heading,"NIGHT NINE",30)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size.x = 830
	objective = _label(heading,"",20)
	objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective.modulate = Color("d6ddd3")
	for label: Label in [title, objective]:
		label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .85))
		label.add_theme_constant_override("shadow_outline_size", 6)
		label.add_theme_constant_override("shadow_offset_y", 1)
	heading.visibility_changed.connect(func(): shade.visible = heading.visible)
	var toolbar := HBoxContainer.new()
	toolbar.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	toolbar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	toolbar.offset_left = -552
	toolbar.offset_right = -42
	toolbar.offset_top = 32
	toolbar.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(toolbar)
	actor = OptionButton.new()
	actor.custom_minimum_size.x = 210
	actor.tooltip_text = "Switch investigator [Q]"
	actor.item_selected.connect(func(i: int): campaign.switch_actor(campaign.current().actors[i]); _refresh())
	actor.hide()
	toolbar.add_child(actor)
	actor_bar = HBoxContainer.new()
	actor_bar.name = "ActorBar"
	actor_bar.add_theme_constant_override("separation", 6)
	actor_bar.hide()
	toolbar.add_child(actor_bar)
	_button(toolbar,"Notebook",_open_journal)
	_button(toolbar,"Menu",func(): menu.show(); _pause_audio(true))
	status = _label(root,"",STATUS_FONT_SIZE)
	status.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	status.offset_left = 42
	status.offset_top = -48
	status.offset_right = -42
	status.offset_bottom = -2
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_panel = _panel(root)
	dialogue_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	dialogue_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	dialogue_panel.offset_left = 180
	dialogue_panel.offset_right = -180
	dialogue_panel.offset_top = -315
	dialogue_panel.offset_bottom = -65
	var dialog := VBoxContainer.new()
	dialogue_panel.add_child(dialog)
	speaker = _label(dialog,"",20)
	speaker.modulate = Color("e7b781")
	words = RichTextLabel.new()
	words.custom_minimum_size.y = 115
	words.size_flags_vertical = Control.SIZE_EXPAND_FILL
	words.bbcode_enabled = true
	words.fit_content = true
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.clip_contents = true
	words.add_theme_font_size_override("normal_font_size",25)
	dialog.add_child(words)
	var controls := HBoxContainer.new()
	dialog.add_child(controls)
	_button(controls,"Continue",_next_line)
	_button(controls,"Skip scene",_skip_dialogue)
	var auto := CheckButton.new()
	auto.text = "Auto-advance"
	auto.button_pressed = auto_dialogue
	auto.toggled.connect(func(on: bool):
		auto_dialogue=on
		settings.set_value("accessibility", "auto_advance_text", on)
		_save_settings())
	controls.add_child(auto)
	dialogue_panel.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_next_line()
			dialogue_panel.accept_event())
	dialogue_panel.hide()
	var interact_panel := _panel(root)
	interact_panel.name = "InteractionPanel"
	interact_panel.position = Vector2(42,150)
	interact_panel.size = Vector2(440,720)
	var scroll := ScrollContainer.new()
	scroll.follow_focus=true
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size=Vector2(280,0)
	interact_panel.add_child(scroll)
	interaction = VBoxContainer.new()
	interaction.custom_minimum_size.x = 360
	interaction.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(interaction)
	interact_panel.hide()
	tape_compare = NightTapeCompare.new()
	root.add_child(tape_compare)
	tape_compare.play_requested.connect(func(stream: AudioStreamWAV):
		effect.stop()
		voice.stop()
		_set_voice_stream(stream)
		voice.play()
		tape_playback = true)
	tape_compare.stop_requested.connect(func(): voice.stop(); tape_playback = false)
	tape_compare.finding_requested.connect(func(_values: Array):
		var task: Dictionary=campaign.task_index[tape_compare.task_id]
		_choose(tape_compare.task_id,int(task.answer),task.puzzle.solution))
	tape_compare.hint_requested.connect(func(): _request_hint(tape_compare.task_id))
	tape_compare.wrong_attempt.connect(func():
		campaign.record_miss(tape_compare.task_id)
		_update_help_controls(tape_compare.task_id)
		_save("autosave"))
	tape_compare.attempt_scored.connect(func(right: int, total: int):
		campaign.record_puzzle_score(tape_compare.task_id, right, total))
	tape_compare.draft_changed.connect(func(draft: Dictionary):
		if campaign.store_puzzle_draft(tape_compare.task_id, draft):
			_save("autosave"))
	tape_compare.answer_requested.connect(func(): _request_answer(tape_compare.task_id))
	tape_compare.closed.connect(func():
		if is_instance_valid(stage):
			stage.set_focus(-1))
	object_list = _button(root,"Objects  [I]",_open_objects)
	object_list.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	object_list.offset_left=42
	object_list.offset_right=213
	object_list.offset_top=-110
	object_list.offset_bottom=-60
	object_list.hide()
	person_target = PERSON_TARGET.new()
	person_target.name = "ScenePeople"
	person_target.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	person_target.pick = _person_at
	person_target.caption = _person_tooltip
	person_target.person_pressed.connect(_open_talk)
	root.add_child(person_target)
	root.move_child(person_target,0)
	person_target.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	next_button = _button(root,"Leave this location",_depart)
	next_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	next_button.offset_left = -350
	next_button.offset_top = -110
	next_button.offset_right = -40
	next_button.offset_bottom = -60
	next_button.hide()
	cut_skip = _button(root,"Continue  [Space]",_advance_scene)
	cut_skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	cut_skip.offset_left = -250
	cut_skip.offset_right = -44
	cut_skip.offset_top = -91
	cut_skip.offset_bottom = -45
	cut_skip.hide()
	# Keep speech above the scene controls, below every full-screen overlay.
	dialogue_panel.move_to_front()
	storybook = STORYBOOK.new()
	root.add_child(storybook)
	# Steve narrates the captions one at a time; the score dips under his voice.
	storybook.narrate.connect(func(line: Dictionary):
		var clip: String = line.get("narration", "")
		if not clip.is_empty() and ResourceLoader.exists(clip):
			tape_playback = false
			_set_voice_stream(load(clip), clip)
			voice.play())
	storybook.page_turned.connect(func(): voice.stop())
	title_card = TITLE_CARD.new()
	root.add_child(title_card)
	_build_menu()
	journal = _panel(root)
	journal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	journal.offset_left=170
	journal.offset_top=110
	journal.offset_right=-170
	journal.offset_bottom=-90
	var jbox := VBoxContainer.new()
	journal.add_child(jbox)
	_label(jbox,"FRANK’S RECORDER / STEVE’S NOTEBOOK",26)
	casebook = CASEBOOK.new()
	jbox.add_child(casebook)
	casebook.edited.connect(func(): _save("autosave"))
	_button(jbox,"Return to the scene",func(): journal.hide(); _pause_audio(false))
	journal.hide()
	journal.visibility_changed.connect(_sync_pause_shade)
	_sync_pause_shade()
	answer_confirmation = ConfirmationDialog.new()
	answer_confirmation.title = "Show the answer?"
	answer_confirmation.dialog_text = "Reveal the answer to this lead? This does not solve it for you."
	answer_confirmation.confirmed.connect(_reveal_pending_answer)
	root.add_child(answer_confirmation)
	end_card=_panel(root)
	end_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	end_card.offset_left=-295
	end_card.offset_right=295
	end_card.offset_top=-360
	end_card.offset_bottom=-90
	var credits:=VBoxContainer.new()
	credits.alignment=BoxContainer.ALIGNMENT_CENTER
	credits.add_theme_constant_override("separation",12)
	end_card.add_child(credits)
	_label(credits,"NIGHT NINE",44).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_label(credits,"The End",23).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_button(credits,"Read the notebook and transcript",_open_journal)
	_button(credits,"Credits",_open_credits)
	end_card.hide()
	root.move_child(end_card,0)
	_build_credits()

func _speaker_name(id: String) -> String:
	for topic: Dictionary in campaign.current().get("talk", []):
		if topic.get("speaker", "") != id:
			continue
		for line_id: String in topic.get("lines", []):
			var line: Dictionary = campaign.content.lines.get(line_id, {})
			if line.get("speaker", "") == id:
				return str(line.get("display", line.get("display_speaker", campaign.content.cast.get(id, id))))
	return str(campaign.content.cast.get(id, id))

func _linked_task(person_id: String) -> String:
	if not is_instance_valid(stage):
		return ""
	return str(stage.people.get("task_links", {}).get(person_id, ""))

func _person_for_task(task_id: String) -> String:
	if not is_instance_valid(stage):
		return ""
	var links: Dictionary = stage.people.get("task_links", {})
	for person_id: String in links:
		if str(links[person_id]) == task_id:
			return person_id
	return ""

func _actor_short_name(id: String) -> String:
	var full := str(campaign.content.cast.get(id, id))
	return full.get_slice(" ", 0)

func _can_switch_to(id: String) -> bool:
	return id in _present_actors() and id != campaign.data.actor

func _ensure_task_actor(id: String) -> bool:
	if not campaign.task_index.has(id):
		return true
	var needed: String = str(campaign.task_index[id].get("actor", ""))
	if needed.is_empty() or needed == campaign.data.actor:
		return true
	if needed not in _present_actors():
		return false
	if campaign.switch_actor(needed):
		_refresh()
		_status("Handing off to " + _actor_short_name(needed) + " for " + str(campaign.task_index[id].title) + ".")
		return true
	return false

func _person_tooltip(id: String) -> String:
	if id.is_empty():
		return ""
	if not campaign.available_talk(id).is_empty() or not _linked_task(id).is_empty():
		return "Talk to " + _speaker_name(id)
	if _can_switch_to(id):
		return "Play as " + _speaker_name(id)
	return ""

func _person_at(screen: Vector2) -> String:
	if not is_instance_valid(stage) or not _can_walk():
		return ""
	# A prop's small central marker always remains clickable, even if someone
	# walks across its much larger inspection rectangle.
	for prop: Button in hotspots:
		if prop.visible and prop.get_global_rect().get_center().distance_squared_to(screen) <= 100:
			return ""
	var id: String = stage.talk_body_at_screen(screen)
	if id.is_empty() or not stage.talk_body_visible(id):
		return ""
	if campaign.available_talk(id).is_empty() and _linked_task(id).is_empty() and not _can_switch_to(id):
		return ""
	return id

func _clear_interaction() -> void:
	(interaction.get_parent() as ScrollContainer).scroll_vertical = 0
	for child: Node in interaction.get_children():
		interaction.remove_child(child)
		child.queue_free()

func _open_talk(id: String, from_list: bool = false) -> void:
	var linked := _linked_task(id)
	var switchable := _can_switch_to(id)
	var topics := campaign.available_talk(id)
	if not _can_explore() or (topics.is_empty() and linked.is_empty() and not switchable) or not (stage.talk_body_visible(id) or stage.people.get("remote",{}).has(id)):
		return
	if switchable and topics.is_empty() and linked.is_empty():
		if stage.has_method("cancel_walk"):
			stage.cancel_walk()
		campaign.switch_actor(id)
		_refresh()
		_status("Now playing as " + _speaker_name(id) + ".")
		return
	if stage.has_method("cancel_walk"):
		stage.cancel_walk()
	stage.set_focus(-1)
	listening_inspection = false
	_clear_interaction()
	_investigation_size(false)
	_label(interaction, _speaker_name(id), 25)
	var first: Button
	if switchable:
		var play_btn := _button(interaction, "Play as " + _speaker_name(id), func():
			root.get_node("InteractionPanel").hide()
			campaign.switch_actor(id)
			_refresh()
			_status("Now playing as " + _speaker_name(id) + "."))
		play_btn.name = "PlayAs_" + id
		play_btn.modulate = Color("f1d598")
		first = play_btn
	_label(interaction, "Talk about:", 18)
	if not linked.is_empty() and campaign.task_index.has(linked):
		var task: Dictionary = campaign.task_index[linked]
		var complete: bool = linked in campaign.data.done
		var locked: bool = not complete and not campaign.available(linked)
		var lead := _button(interaction, ("✓ " if complete else ("🔒 " if locked else "")) + str(task.title), func():
			root.get_node("InteractionPanel").hide()
			if from_list and stage.has_method("walking_view") and stage.walking_view():
				if not stage.floor_stage.finish_now(linked):
					_status("The way to that spot is blocked.")
					return
				_inspect_on_arrival(linked)
			else:
				_inspect(linked))
		lead.name = "Lead_" + linked.get_slice(".", 1)
		lead.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lead.tooltip_text = campaign.lock_reason(linked) if locked else str(task.goal)
		if complete:
			lead.modulate = Color("8aa498")
		if not locked:
			first = lead
	for topic: Dictionary in campaign.available_talk(id):
		var heard: bool = campaign.talk_heard(topic)
		var button := _button(interaction, ("✓ " if heard else "") + str(topic.topic),
			_play_talk.bind(topic, id, from_list))
		button.name = "Talk_" + str(topic.id).get_file()
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if heard:
			button.modulate = Color("8aa498")
		if not first:
			first = button
	_button(interaction, "Back", func():
		if from_list:
			_open_objects()
		else:
			root.get_node("InteractionPanel").hide()
			object_list.grab_focus.call_deferred())
	root.get_node("InteractionPanel").show()
	if first:
		first.grab_focus()

func _play_talk(topic: Dictionary, id: String, from_list: bool) -> void:
	root.get_node("InteractionPanel").hide()
	_speak(topic.get("lines", []), _after_talk.bind(id, from_list))

func _after_talk(id: String, from_list: bool) -> void:
	if campaign.available_talk(id).any(func(topic: Dictionary): return not campaign.talk_heard(topic)):
		_open_talk(id, from_list)
	else:
		stage.set_focus(-1)

func _open_objects() -> void:
	if not started or campaign.data.finished or dialogue_panel.visible or transitioning or menu.visible or journal.visible or tape_compare.visible:
		return
	if stage.has_method("cancel_walk"):
		stage.cancel_walk()
	listening_inspection = false
	stage.set_focus(-1)
	_clear_interaction()
	_investigation_size(false)
	_label(interaction,"Objects at this location",25)
	var first: Button
	for task: Dictionary in campaign.current().tasks:
		if stage.has_method("hotspot_in_view") and not stage.hotspot_in_view(campaign.current().tasks.find(task)):
			continue
		var owner_id := _person_for_task(task.id)
		if not owner_id.is_empty() and (stage.talk_body_visible(owner_id) or not stage.actor_present(owner_id)):
			continue
		var lead:=_button(interaction,task.title,func():
			if task.id not in campaign.data.done and not campaign.available(task.id) and not task.has("optional_playback"):
				_status(campaign.lock_reason(task.id))
				return
			if task.id not in campaign.data.done and campaign.available(task.id):
				_ensure_task_actor(task.id)
			if stage.has_method("walking_view") and stage.walking_view():
				if not stage.floor_stage.finish_now(task.id):
					_status("The way to that spot is blocked.")
					return
			_inspect_on_arrival(task.id))
		lead.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		var locked: bool = not campaign.available(task.id) and task.id not in campaign.data.done
		lead.text = ("🔒 " if locked else "") + str(task.title)
		lead.tooltip_text = campaign.lock_reason(task.id) if locked else str(task.goal)
		if task.has("optional_playback"):
			if locked:
				lead.text = task.optional_playback.title
				lead.tooltip_text = task.title
			else:
				_button(interaction,task.optional_playback.title,_play_optional.bind(task))
		if not lead.disabled and not first:
			first=lead
	var speakers: Array[String] = []
	for person_id: String in stage.people.get("task_links", {}).keys():
		if person_id not in speakers:
			speakers.append(person_id)
	for topic: Dictionary in campaign.available_talk():
		var id: String = topic.get("speaker", "")
		if not id.is_empty() and id not in speakers:
			speakers.append(id)
	for remote: bool in [false,true]:
		var added := false
		for id: String in speakers:
			var channel: String = stage.people.get("remote",{}).get(id,"")
			var on_line := not channel.is_empty()
			if remote != on_line or (not remote and not stage.talk_body_visible(id)):
				continue
			if not added:
				_label(interaction, "On the line" if remote else "People here", 25)
				added = true
			var prefix := channel + ": " if remote else "Talk to "
			var talk := _button(interaction, prefix + _speaker_name(id), _open_talk.bind(id,true))
			if not first:
				first = talk
	_button(interaction,"Return to the scene",func(): root.get_node("InteractionPanel").hide(); object_list.grab_focus.call_deferred())
	root.get_node("InteractionPanel").show()
	if first:
		first.grab_focus()

func _sync_pause_shade() -> void:
	var paused := menu.visible or journal.visible
	if paused == pause_shade.visible:
		return
	pause_shade.visible = paused
	if paused:
		scene_focus = get_viewport().gui_get_focus_owner()
		get_viewport().gui_release_focus()
	# Keep Tab and keyboard activation inside the open panel, too.
	root.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if paused else Control.FOCUS_BEHAVIOR_INHERITED
	menu.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	journal.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	if not paused:
		if is_instance_valid(scene_focus) and scene_focus.is_visible_in_tree():
			scene_focus.grab_focus()
		scene_focus = null

func _build_menu() -> void:
	pause_shade = ColorRect.new()
	pause_shade.color = Color(.012,.024,.03,.47)
	pause_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_shade.hide()
	root.add_child(pause_shade)
	pause_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_art = TextureRect.new()
	title_art.name = "BellwetherTitle"
	title_art.texture = preload("res://assets/illustrated/title.webp")
	title_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	title_art.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(title_art)
	title_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_chapter_backdrop()
	menu = _panel(root)
	menu.position = Vector2(62,126)
	menu.size = Vector2(470,720)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation",12)
	menu.add_child(box)
	menu_box = box
	menu_heading = _label(box, "Paused", 30)
	menu_resume = _button(box,"Continue",_continue)
	_button(box,"New game",_request_new_game)
	menu_chapters = _button(box, "Play Chapters", _open_chapters)
	menu_replay_exit = _button(box, "Return to saved game", _return_from_chapter_replay)
	new_game_confirmation = ConfirmationDialog.new()
	new_game_confirmation.title = "Begin a new game?"
	new_game_confirmation.dialog_text = "Replace your autosave and begin again? Your manual save will remain available."
	new_game_confirmation.confirmed.connect(_new_game)
	root.add_child(new_game_confirmation)
	menu_save = _button(box,"Save game",func(): _save("manual"); _status("Game saved." if saves.last_error.is_empty() else saves.last_error))
	menu_load = _button(box,"Load saved game",func(): _load("manual"))
	_button(box, "Settings", func():
		settings_open = not settings_open
		_layout_menu())
	menu_settings = VBoxContainer.new()
	menu_settings.add_theme_constant_override("separation", 8)
	box.add_child(menu_settings)
	var quality := OptionButton.new()
	quality.add_item("Graphics: High")
	quality.add_item("Graphics: Performance")
	quality.select(0 if profile=="high" else 1)
	quality.item_selected.connect(func(i: int):
		profile="high" if i==0 else "performance"
		if is_instance_valid(stage):
			stage.set_quality(profile)
		settings.set_value("graphics","profile",profile)
		_save_settings())
	menu_settings.add_child(quality)
	fullscreen_setting = CheckButton.new()
	fullscreen_setting.text="Fullscreen"
	fullscreen_setting.button_pressed = FULLSCREEN_BUTTON.is_fullscreen()
	fullscreen_setting.toggled.connect(func(on: bool):
		if fullscreen_button.support == FULLSCREEN_BUTTON.Support.HOME_SCREEN_TIP:
			# Safari on iPhone: explain the Home Screen app instead of a switch that does nothing.
			fullscreen_setting.set_pressed_no_signal(false)
			fullscreen_button.show_tip()
			return
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
		fullscreen_button.refresh())
	menu_settings.add_child(fullscreen_setting)
	# A Home Screen app on iPhone is already as full as the screen allows.
	var show_fullscreen_setting := func(): fullscreen_setting.visible = fullscreen_button.support != FULLSCREEN_BUTTON.Support.INSTALLED_APP
	show_fullscreen_setting.call()
	fullscreen_button.support_changed.connect(show_fullscreen_setting)
	# Esc or the corner button can change the mode; keep the setting truthful.
	get_viewport().size_changed.connect(func(): fullscreen_setting.set_pressed_no_signal(FULLSCREEN_BUTTON.is_fullscreen()))
	_volume_control("Overall volume","master",1.0,func(value: float):
		AudioServer.set_bus_volume_db(0,-6.0 + linear_to_db(maxf(.0001,value)))
		AudioServer.set_bus_mute(0,value <= 0.0))
	_volume_control("Voice volume","voice",.9,func(value: float):
		voice_level = value
		voice.volume_db = linear_to_db(maxf(value, .00001)) + _voice_gain_db(voice.stream.resource_path if voice.stream != null else ""))
	music_volume = _volume_control("Music volume","music",.85,func(value: float): score.volume = value)
	var names := CheckButton.new()
	names.text = "Always show object names"
	names.button_pressed = bool(settings.get_value("interface", "object_names", false))
	names.toggled.connect(func(on: bool):
		settings.set_value("interface", "object_names", on)
		for marker: Button in hotspots:
			marker.set("show_names", on)
		_save_settings())
	menu_settings.add_child(names)
	var guide := _label(menu_settings,"Click the ground or use WASD to walk. Press I for objects, Tab to move focus and Space to advance dialogue.",16)
	guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guide.custom_minimum_size.x = 310
	if OS.has_feature("web"):
		_build_browser_storage()
		_button(box, "Browser storage", _open_browser_storage)
	_button(box,"Credits",_open_credits)
	if not OS.has_feature("web"):
		_button(box,"Quit",_quit)
	_build_chapter_menu()
	menu.visibility_changed.connect(func():
		if menu.visible:
			_sync_pause_shade()
		var puzzle: Control = root.get_node("InteractionPanel")
		if menu.visible and puzzle.visible:
			puzzle.hide()
			puzzle.set_meta("resume_after_menu", true)
		elif not menu.visible and bool(puzzle.get_meta("resume_after_menu", false)):
			puzzle.remove_meta("resume_after_menu")
			puzzle.show()
		if not menu.visible:
			get_viewport().gui_release_focus()
			_close_chapter_view()
			_sync_pause_shade()
		settings_open = false
		_layout_menu())
	_layout_menu()

## The chapter's opening painting fills the screen behind the menu panel, shaded on the
## panel's side, with the chapter card's words over the painting.
func _build_chapter_backdrop() -> void:
	chapter_backdrop = Control.new()
	chapter_backdrop.name = "ChapterBackdrop"
	chapter_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(chapter_backdrop)
	chapter_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var base := ColorRect.new()
	base.color = Color(0.008, 0.018, 0.024)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chapter_backdrop.add_child(base)
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for layer: int in 2:
		var art := TextureRect.new()
		art.name = "ChapterArt" if layer == 1 else "ChapterArtBehind"
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chapter_backdrop.add_child(art)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if layer == 0:
			chapter_art_back = art
		else:
			chapter_art = art
	for direction: Vector2 in [Vector2(1, 0), Vector2(0, 1)]:
		var ink := Color(0.008, 0.02, 0.026)
		var fade := Gradient.new()
		if direction.x > 0.0:
			fade.offsets = PackedFloat32Array([0.0, .38, .62, 1.0])
			fade.colors = PackedColorArray([Color(ink, .93), Color(ink, .72), Color(ink, .2), Color(ink, .08)])
		else:
			fade.offsets = PackedFloat32Array([0.0, .58, 1.0])
			fade.colors = PackedColorArray([Color(ink, 0.0), Color(ink, 0.0), Color(ink, .88)])
		var fill := GradientTexture2D.new()
		fill.gradient = fade
		fill.fill_to = direction
		var shade := TextureRect.new()
		shade.texture = fill
		shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shade.stretch_mode = TextureRect.STRETCH_SCALE
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chapter_backdrop.add_child(shade)
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var caption := VBoxContainer.new()
	caption.name = "ChapterCaption"
	caption.alignment = BoxContainer.ALIGNMENT_END
	caption.add_theme_constant_override("separation", 10)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chapter_backdrop.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	caption.offset_left = -760
	caption.offset_top = -420
	caption.offset_right = -72
	caption.offset_bottom = -68
	chapter_kicker = _caption_line(caption, 19, Color("e7b781"))
	chapter_kicker.uppercase = true
	chapter_title = _caption_line(caption, 46, Color("f1ead8"))
	var rule_row := HBoxContainer.new()
	rule_row.alignment = BoxContainer.ALIGNMENT_END
	rule_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_child(rule_row)
	var rule := ColorRect.new()
	rule.color = Color("e7b781")
	rule.custom_minimum_size = Vector2(120, 2)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule_row.add_child(rule)
	chapter_when = _caption_line(caption, 20, Color("9fb3ad"))
	chapter_goal = _caption_line(caption, 23, Color("dcd6c6"))
	chapter_preview_timer = Timer.new()
	chapter_preview_timer.one_shot = true
	chapter_preview_timer.timeout.connect(_load_chapter_painting)
	add_child(chapter_preview_timer)
	chapter_backdrop.hide()

func _caption_line(parent: Node, font_size: int, color: Color) -> Label:
	var line := Label.new()
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_font_size_override("font_size", font_size)
	line.add_theme_color_override("font_color", color)
	line.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .85))
	line.add_theme_constant_override("shadow_outline_size", 6)
	line.add_theme_constant_override("shadow_offset_y", 1)
	parent.add_child(line)
	return line

func _build_chapter_menu() -> void:
	chapter_panel = VBoxContainer.new()
	chapter_panel.name = "ChapterMenu"
	chapter_panel.add_theme_constant_override("separation", 12)
	menu.add_child(chapter_panel)
	_label(chapter_panel, "Play Chapters", 30)
	var help := _label(chapter_panel, "Replay any chapter you have reached. Your saved game keeps its place.", 17)
	help.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	help.modulate = Color("9fb3ad")
	chapter_scroll = ScrollContainer.new()
	chapter_scroll.name = "ChapterScroll"
	chapter_scroll.follow_focus = true
	chapter_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	chapter_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	chapter_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chapter_panel.add_child(chapter_scroll)
	var bar := chapter_scroll.get_v_scroll_bar()
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.35, 0.47, 0.49, .16)
	track.set_corner_radius_all(4)
	track.content_margin_left = 4
	track.content_margin_right = 4
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("scroll_focus", track)
	for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var grab := StyleBoxFlat.new()
		grab.bg_color = {"grabber": Color("59787c"), "grabber_highlight": Color("72bdb4"), "grabber_pressed": Color("e9c276")}[state]
		grab.set_corner_radius_all(4)
		bar.add_theme_stylebox_override(state, grab)
	var gutter := MarginContainer.new()
	gutter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gutter.add_theme_constant_override("margin_right", 14)
	chapter_scroll.add_child(gutter)
	chapter_list = VBoxContainer.new()
	chapter_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chapter_list.add_theme_constant_override("separation", 8)
	gutter.add_child(chapter_list)
	chapter_return = _button(chapter_panel, "Return", _close_chapters)
	chapter_panel.hide()

func _open_chapters() -> void:
	if started:
		_record_reached_chapters(campaign.data)
	chapters_open = true
	settings_open = false
	chapter_preview = -1
	if dialogue_panel.get_index() > pause_shade.get_index():
		root.move_child(dialogue_panel,pause_shade.get_index())
	_refresh_chapters()
	_layout_menu()
	chapter_scroll.scroll_vertical = 0
	var latest: Button
	for button: Button in chapter_buttons:
		if not button.disabled:
			latest = button
	if latest:
		# After the new rows are laid out, so the list can scroll to the selection.
		_select_chapter_row.call_deferred(latest)
	else:
		chapter_return.grab_focus()
		_show_chapter_art(title_art.texture)
		chapter_kicker.text = "Play Chapters"
		chapter_title.text = "Nothing to replay yet"
		chapter_when.hide()
		chapter_goal.text = "Each chapter unlocks when you reach it."
		chapter_goal.show()

func _select_chapter_row(row: Button) -> void:
	if not chapters_open or not is_instance_valid(row):
		return
	row.grab_focus()
	chapter_scroll.ensure_control_visible(row)
	_load_chapter_painting()

func _refresh_chapters() -> void:
	chapter_buttons.clear()
	for child: Node in chapter_list.get_children():
		chapter_list.remove_child(child)
		child.queue_free()
	for entry: Dictionary in campaign.chapter_list():
		var unlocked: bool = bool(saves.read_slot(_chapter_slot(int(entry.scene))).get("ok", false))
		var row := _chapter_row(entry, unlocked)
		chapter_list.add_child(row)
		chapter_buttons.append(row)

## One chapter: its opening painting, then the chapter, its title and where it opens.
## Locked chapters keep their title and painting hidden.
func _chapter_row(entry: Dictionary, unlocked: bool) -> Button:
	var index: int = int(entry.scene)
	var scene: Dictionary = campaign.content.scenes[index]
	var row := Button.new()
	row.name = "Chapter_%02d" % index
	row.custom_minimum_size.y = CHAPTER_THUMB.y + 22
	row.disabled = not unlocked
	row.focus_mode = Control.FOCUS_ALL if unlocked else Control.FOCUS_NONE
	row.accessibility_name = str(entry.chapter) + (", " + str(entry.title) if unlocked else ", locked")
	row.tooltip_text = "Play " + str(entry.chapter) if unlocked else "Reach this chapter to unlock it"
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = {"normal": Color("16333d"), "hover": Color("1f444d"), "pressed": Color("31545b"),
			"focus": Color("31545b"), "disabled": Color(0.05, 0.11, 0.13, .9)}[state]
		style.border_color = {"normal": Color("59787c"), "hover": Color("72bdb4"), "pressed": Color("e9c276"),
			"focus": Color("e9c276"), "disabled": Color("2b464c")}[state]
		style.set_border_width_all(2 if state in ["pressed", "focus"] else 1)
		style.set_corner_radius_all(6)
		row.add_theme_stylebox_override(state, style)
	row.pressed.connect(_play_chapter.bind(index))
	if unlocked:
		row.focus_entered.connect(_preview_chapter.bind(index))
		row.mouse_entered.connect(_preview_chapter.bind(index))
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	row.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 16)
	margin.add_child(line)
	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var border := StyleBoxFlat.new()
	border.bg_color = Color("0b1518")
	border.border_color = Color("b7976e") if unlocked else Color("2b464c")
	border.set_border_width_all(1)
	border.set_corner_radius_all(4)
	border.set_content_margin_all(2)
	frame.add_theme_stylebox_override("panel", border)
	line.add_child(frame)
	if unlocked:
		var picture := TextureRect.new()
		picture.name = "Picture"
		picture.texture = _chapter_picture(scene)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.custom_minimum_size = CHAPTER_THUMB
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(picture)
	else:
		var plate := CenterContainer.new()
		plate.custom_minimum_size = CHAPTER_THUMB
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(plate)
		var lock := MARK_ICON.new()
		lock.name = "Lock"
		lock.custom_minimum_size = Vector2(30, 30)
		lock.show_kind("locked")
		plate.add_child(lock)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 3)
	line.add_child(words)
	_row_line(words, str(entry.chapter).to_upper(), 15, Color("e7b781") if unlocked else Color("6f8784"))
	_row_line(words, str(entry.title) if unlocked else "Locked", 22, Color("f1ead8") if unlocked else Color("8fa3a0")).name = "Title"
	_row_line(words, str(scene.get("place", "")) if unlocked else "Reach this chapter to unlock it.", 15,
		Color("9fb3ad") if unlocked else Color("6f8784"))
	return row

func _row_line(parent: Node, text: String, font_size: int, color: Color) -> Label:
	var line := Label.new()
	line.text = text
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.add_theme_font_size_override("font_size", font_size)
	line.add_theme_color_override("font_color", color)
	parent.add_child(line)
	return line

func _chapter_picture(scene: Dictionary) -> Texture2D:
	var path := CHAPTER_PICTURES + str(scene.id) + ".webp"
	if not ResourceLoader.exists(path):
		path = _scene_painting(scene)
	return load(path) as Texture2D if ResourceLoader.exists(path) else null

## The caption follows at once; the full painting waits until the choice settles.
func _preview_chapter(scene_index: int) -> void:
	if not chapters_open or scene_index == chapter_preview:
		return
	chapter_preview = scene_index
	var scene: Dictionary = campaign.content.scenes[scene_index]
	var card: Dictionary = scene.get("card", {}).get("chapter", {})
	chapter_kicker.text = str(scene.chapter)
	chapter_title.text = str(card.get("title", scene.title))
	var when := str(card.get("when", ""))
	chapter_when.text = (when + "  ·  " if not when.is_empty() else "") + str(scene.get("place", ""))
	chapter_when.visible = not chapter_when.text.is_empty()
	chapter_goal.text = str(card.get("goal", ""))
	chapter_goal.visible = not chapter_goal.text.is_empty()
	chapter_preview_timer.start(.16)

func _load_chapter_painting() -> void:
	if not chapters_open or chapter_preview < 0:
		return
	var path := _scene_painting(campaign.content.scenes[chapter_preview])
	_show_chapter_art(load(path) as Texture2D if ResourceLoader.exists(path) else null)

func _show_chapter_art(texture: Texture2D) -> void:
	if texture == chapter_art.texture:
		return
	chapter_art_back.texture = chapter_art.texture
	chapter_art.texture = texture
	chapter_art.modulate.a = 0.0
	if chapter_art_tween:
		chapter_art_tween.kill()
	chapter_art_tween = create_tween()
	chapter_art_tween.tween_property(chapter_art, "modulate:a", 1.0, .35)

func _close_chapter_view() -> void:
	chapters_open = false
	chapter_preview = -1
	if is_instance_valid(chapter_preview_timer):
		chapter_preview_timer.stop()
	if is_instance_valid(chapter_art):
		chapter_art.texture = null
		chapter_art_back.texture = null

func _close_chapters() -> void:
	_close_chapter_view()
	_layout_menu()
	menu_chapters.grab_focus()

func _build_browser_storage() -> void:
	browser_storage = preload("res://ui/browser_storage.gd").new()
	browser_storage.backup_selected.connect(_import_browser_backup)
	browser_storage.status_changed.connect(_browser_storage_message)
	browser_storage_dialog = AcceptDialog.new()
	browser_storage_dialog.title = "Browser saves and offline storage"
	browser_storage_dialog.get_ok_button().text = "Return"
	root.add_child(browser_storage_dialog)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	browser_storage_dialog.add_child(box)
	var explanation := _label(box, "Saves stay in this browser on this device. The game caches its resources for offline play. Export a backup before clearing site data or changing browsers.", 19)
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	explanation.custom_minimum_size.x = 540
	browser_export = _button(box, "Export save backup", _export_browser_backup)
	_button(box, "Import save backup", browser_storage.choose_backup)
	_button(box, "Keep browser data", browser_storage.request_persistence)
	browser_storage_status = _label(box, "", 17)
	browser_storage_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	browser_storage_status.custom_minimum_size = Vector2(540, 72)

func _open_browser_storage() -> void:
	browser_export.disabled = (not started or replaying_chapter) \
		and not saves.read_slot("autosave").get("ok", false) \
		and not saves.read_slot("manual").get("ok", false)
	browser_storage_dialog.popup_centered(Vector2i(610, 380))

func _browser_storage_message(message: String) -> void:
	browser_storage_status.text = message
	_status(message)

func _export_browser_backup() -> void:
	var slot := "export" if started and not replaying_chapter else ("autosave" if saves.read_slot("autosave").get("ok", false) else "manual")
	if started and not replaying_chapter:
		_save(slot)
		if not saves.last_error.is_empty():
			_browser_storage_message("Could not export: " + saves.last_error)
			return
	var result: Dictionary = saves.export_slot(slot)
	if not result.get("ok", false):
		_browser_storage_message(result.error)
		return
	browser_storage.download(result.text)
	_browser_storage_message("Backup offered for download. Keep it somewhere safe.")

func _import_browser_backup(text: String) -> void:
	if not saves.import_slot("imported", text):
		_browser_storage_message("Could not import: " + saves.last_error)
		return
	if started:
		_save("before-import")
		if not saves.last_error.is_empty():
			_browser_storage_message("Could not preserve current progress: " + saves.last_error)
			return
	if _load("imported"):
		browser_storage_dialog.hide()
		_save("autosave")
		_status("Backup loaded." if saves.last_error.is_empty() else "Backup loaded, but could not save: " + saves.last_error)

func _volume_control(label: String, key: String, initial: float, change: Callable) -> HSlider:
	var row := HBoxContainer.new()
	menu_settings.add_child(row)
	_label(row,label,18).custom_minimum_size.x = 144
	var slider := HSlider.new()
	slider.name = key.capitalize() + "Volume"
	slider.accessibility_name = label
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = .01
	slider.value = float(settings.get_value("audio",key,initial))
	row.add_child(slider)
	change.call(slider.value)
	slider.value_changed.connect(func(value: float):
		change.call(value)
		settings.set_value("audio",key,value)
		_save_settings())
	return slider

func _layout_menu() -> void:
	title_art.visible = not started and menu.visible and not chapters_open
	menu_box.visible = not chapters_open
	chapter_panel.visible = chapters_open
	chapter_backdrop.visible = chapters_open and menu.visible
	menu_settings.visible = settings_open
	menu_heading.visible = started
	menu_save.visible = started and not replaying_chapter
	menu_resume.visible = started or saves.read_slot("autosave").get("ok", false)
	menu_load.visible = started or saves.read_slot("manual").get("ok", false)
	menu_replay_exit.visible = replaying_chapter
	if chapters_open:
		# The same panel and left edge as the menu, tall enough to scroll the chapters.
		menu.position = Vector2(78 if started else 100, 64)
		menu.size = Vector2(660, maxf(420.0, get_viewport().get_visible_rect().size.y - 128.0))
		return
	menu.position = Vector2(78, 103) if started or settings_open else Vector2(100, 473)
	menu.size = Vector2(430 if settings_open else 357, 0)

func _build_credits() -> void:
	credits_panel=ColorRect.new()
	credits_panel.name="Credits"
	credits_panel.color=Color(.008,.017,.023,.83)
	credits_panel.mouse_filter=Control.MOUSE_FILTER_STOP
	root.add_child(credits_panel)
	credits_panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	credits_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	credit_reel=CLOSING_CREDITS.new()
	credits_panel.add_child(credit_reel)
	credit_reel.finished.connect(func():
		credit_list_open=true
		_show_credits_page(false))
	credit_list=_panel(credits_panel)
	credit_list.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	credit_list.offset_left=155
	credit_list.offset_right=-155
	credit_list.offset_top=88
	credit_list.offset_bottom=-150
	var box:=VBoxContainer.new()
	box.add_theme_constant_override("separation",22)
	credit_list.add_child(box)
	credits_title=_label(box,"Credits",36)
	credits_body=RichTextLabel.new()
	credits_body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	credits_body.focus_mode=Control.FOCUS_ALL
	credits_body.selection_enabled=true
	box.add_child(credits_body)
	var actions:=HBoxContainer.new()
	credits_panel.add_child(actions)
	actions.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	actions.offset_bottom=-42
	actions.offset_top=-102
	actions.alignment=BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation",16)
	credit_list_button=_button(actions,"All credits",func():
		credit_list_open=not credit_list_open
		if not credit_list_open:
			credit_reel.start(credits_before_signal or campaign.data.finished,profile=="high")
		_show_credits_page(false))
	credits_toggle=_button(actions,"Third-party notices",func(): _show_credits_page(not showing_notices))
	credits_return=_button(actions,"Return",_close_credits)
	credits_return.focus_next=credits_return.get_path_to(credit_list_button)
	credits_body.focus_previous=credits_body.get_path_to(credits_return)
	credits_panel.hide()

func _show_credits_page(notices: bool) -> void:
	showing_notices=notices
	credits_title.text="Third-party notices" if notices else "Night Nine / Credits"
	credits_body.bbcode_enabled=not notices
	if notices:
		credits_body.text=FileAccess.get_file_as_string("res://LICENSES.txt")
	else:
		var full_credits := PackedStringArray()
		for page: int in CLOSING_CREDITS.PAGES.size():
			if not CLOSING_CREDITS.PAGE_TITLES[page].is_empty():
				full_credits.append("[b]%s[/b]" % CLOSING_CREDITS.PAGE_TITLES[page])
			for role_index: int in CLOSING_CREDITS.PAGES[page]:
				var row: Array = CLOSING_CREDITS.ROLES[role_index]
				full_credits.append("[b]%s[/b]\n%s" % [row[0],row[1]])
		credits_body.text="\n\n".join(full_credits)
	credit_list.visible=notices or credit_list_open
	credit_reel.visible=not credit_list.visible
	credit_list_button.visible=not notices
	credit_list_button.text="Play credit sequence" if credit_list_open else "All credits"
	credits_toggle.text="Back to credits" if notices else "Third-party notices"
	credits_body.scroll_to_line(0)

func _open_credits() -> void:
	credits_prior_focus=get_viewport().gui_get_focus_owner()
	credits_return.text = "Continue" if credits_before_signal else "Return"
	credit_list_open=false
	credit_reel.start(credits_before_signal or campaign.data.finished,profile=="high")
	_show_credits_page(false)
	credits_panel.show()
	if credits_before_signal or (started and campaign.data.finished):
		score.play_credits()
	_pause_audio(true)
	if credits_before_signal:
		credits_return.grab_focus()
	else:
		credits_toggle.grab_focus()

func _close_credits() -> void:
	credits_panel.hide()
	if credits_before_signal:
		credits_before_signal = false
		_enter_next_scene()
		return
	if started and campaign.data.finished:
		score.silence()
	_pause_audio(menu.visible or journal.visible)
	if is_instance_valid(credits_prior_focus) and credits_prior_focus.is_visible_in_tree():
		credits_prior_focus.grab_focus()

func _chapter_slot(scene_index: int) -> String:
	return "chapter-%02d" % scene_index

func _record_reached_chapters(source: Dictionary) -> bool:
	var normalized: Variant = campaign.migrate(source)
	if not normalized is Dictionary:
		_status("Could not update chapter replays: invalid campaign save.")
		return false
	var issue: String = campaign.validate(normalized)
	if not issue.is_empty():
		_status("Could not update chapter replays: " + issue)
		return false
	for entry: Dictionary in campaign.chapter_list():
		var scene_index: int = int(entry.scene)
		if scene_index > int(normalized.scene):
			continue
		var slot := _chapter_slot(scene_index)
		if saves.read_slot(slot).get("ok", false):
			continue
		var checkpoint: Dictionary = campaign.chapter_checkpoint(scene_index, normalized)
		if checkpoint.is_empty():
			_status("Could not create the replay checkpoint for " + str(entry.chapter) + ".")
			return false
		if saves.write_slot(slot, checkpoint):
			continue
		_status("Could not unlock chapter replay: " + saves.last_error)
		return false
	return true

func _play_chapter(scene_index: int) -> void:
	var result := saves.read_slot(_chapter_slot(scene_index))
	if not result.get("ok", false):
		_status(result.get("error", "Chapter replay is unavailable."))
		return
	if started and not replaying_chapter:
		_save("autosave")
		if not saves.last_error.is_empty():
			_status("Could not preserve your saved game: " + saves.last_error)
			return
	if not campaign.restore(result.state):
		_status("The chapter replay checkpoint failed validation.")
		return
	replaying_chapter = true
	started = true
	_close_chapter_view()
	menu.hide()
	_enter_with_story(true)

func _finish_chapter_replay(message: String) -> void:
	var result := saves.read_slot("autosave")
	var restored := false
	replaying_chapter = false
	_close_chapter_view()
	if result.get("ok", false) and campaign.restore(result.state):
		restored = true
		started = true
		_load_stage(false)
	else:
		started = false
		campaign.reset()
		_load_stage(false)
	menu.show()
	_pause_audio(true)
	_layout_menu()
	_status(message if restored else "No valid saved game was available. Returned to the title menu.")

func _return_from_chapter_replay() -> void:
	_finish_chapter_replay("Returned to your saved game.")

func _continue() -> void:
	if started:
		menu.hide()
		_pause_audio(false)
		return
	if not _load("autosave"):
		_new_game()

func _request_new_game() -> void:
	if started or saves.read_slot("autosave").get("ok",false):
		new_game_confirmation.popup_centered(Vector2i(560,180))
	else:
		_new_game()

func _new_game() -> void:
	# New Game deliberately preserves the manual slot.
	replaying_chapter = false
	campaign.reset()
	started=true
	menu.hide()
	_record_reached_chapters(campaign.data)
	_save("autosave")
	_enter_with_story(true)

func _book_before(scene_id: String) -> Dictionary:
	for book: Dictionary in storybooks.values():
		if str(book.get("before","")) == scene_id:
			return book
	return {}

## A storybook plays before its scene, then the scene arrives with its card.
func _enter_with_story(play_intro: bool) -> void:
	var book := _book_before(str(campaign.current().id))
	if book.is_empty() or campaign.data.finished:
		_load_stage(play_intro)
		return
	light_remaining = -1.0
	cut_skip.hide()
	transitioning = true
	title_card.cancel()
	tape_compare.reset_task()
	voice.stop()
	effect.stop()
	dialogue_panel.hide()
	root.get_node("InteractionPanel").hide()
	title.get_parent().hide()
	status.hide()
	for connection: Dictionary in storybook.finished.get_connections():
		storybook.finished.disconnect(connection.callable)
	storybook.finished.connect(func(): _load_stage(play_intro), CONNECT_ONE_SHOT)
	# New game and Load from the in-book menu arrive here with the audio still paused.
	_pause_audio(false)
	_crossfade_ambience("")
	storybook.play(book, score)

## How Steve got here, then what happens on arrival.
func _opening_lines() -> Array:
	var scene := campaign.current()
	return scene.get("context", []).duplicate() + scene.get("intro", [])

func _untouched_scene() -> bool:
	for id: String in _opening_lines():
		if id in campaign.data.seen:
			return false
	for task: Dictionary in campaign.current().tasks:
		if task.id in campaign.data.done:
			return false
	return true

func _load(slot: String) -> bool:
	var result := saves.read_slot(slot)
	if not result.get("ok",false):
		_status(result.get("error","Save unavailable."))
		return false
	if not campaign.restore(result.state):
		_status("The save failed validation.")
		return false
	replaying_chapter = false
	started=true
	menu.hide()
	if _untouched_scene() and not _book_before(str(campaign.current().id)).is_empty():
		_enter_with_story(true)
		return true
	_load_stage(false)
	_status("Recovered the previous valid save." if result.get("recovered",false) else "Game loaded.")
	return true

func _save(slot: String) -> void:
	if replaying_chapter:
		return
	if started and is_instance_valid(stage) and stage.room_id==campaign.current().id and stage.has_method("walk_task") and stage.floor_stage:
		campaign.data.walk_positions = stage.floor_stage.snapshot()
	if started and not saves.write_slot(slot,campaign.data):
		_status("Could not save: "+saves.last_error)

func _save_settings() -> void:
	DirAccess.make_dir_recursive_absolute(save_root)
	settings.save(save_root.path_join("settings.cfg"))

func _load_stage(play_intro: bool) -> void:
	if started:
		_record_reached_chapters(campaign.data)
	if is_instance_valid(title_card) and title_card.visible:
		title_card.cancel()
	if is_instance_valid(storybook) and storybook.visible:
		storybook.cancel()
	light_remaining=-1.0
	skipping_departure=false
	cut_skip.hide()
	actor.get_parent().show()
	_pause_audio(false)
	tape_compare.reset_task()
	listening_inspection = false
	if not started:
		score.play_title()
	elif campaign.data.finished:
		score.play_finale()
	elif campaign.current().id == "postcredits":
		score.fade_out(.85)
	else:
		score.play_scene(campaign.current())
	voice.stop()
	effect.stop()
	queue.clear()
	active_line=""
	queue_done=Callable()
	selected_task=""
	dialogue_panel.hide()
	_dialogue_layout(false)
	var puzzle: Control = root.get_node("InteractionPanel")
	if puzzle.has_meta("resume_after_menu"):
		puzzle.remove_meta("resume_after_menu")
	puzzle.hide()
	transitioning=false
	for button: Button in hotspots:
		button.queue_free()
	hotspots.clear()
	if is_instance_valid(stage):
		remove_child(stage)
		stage.queue_free()
	var prologue: bool = campaign.current().id in PAINTED_NIGHTS
	stage = ILLUSTRATED_STAGE.new() if prologue else CHAPTER_STAGE.new()
	add_child(stage)
	stage.build(campaign.current(),profile)
	if stage.has_signal("approach_finished"):
		stage.approach_finished.connect(_inspect_on_arrival)
		if stage.floor_stage:
			stage.sync_story(campaign.data.done, campaign.data.seen)
			stage.floor_stage.restore(campaign.data.get("walk_positions",{}))
	if started:
		_status("Click the ground or use WASD to walk. Select an object to investigate." if stage.has_method("walking_view") and stage.walking_view() else "Click a marked object to investigate.")
	actor.clear()
	for id: String in campaign.current().actors:
		actor.add_item(campaign.content.cast[id])
	for i: int in range(campaign.current().tasks.size()):
		var task: Dictionary = campaign.current().tasks[i]
		var b := PROP_BUTTON.new()
		b.show_names = bool(settings.get_value("interface", "object_names", false))
		b.text = task.title
		b.pressed.connect(func(): _inspect(task.id))
		root.add_child(b)
		b.add_theme_font_size_override("font_size",17)
		hotspots.append(b)
		root.move_child(b,0)
	# Object markers stay above the heading shade.
	root.move_child(heading_shade,0)
	_refresh()
	var audio_path := _ambience_for(campaign.current())
	if started and ResourceLoader.exists(audio_path):
		if ambience.stream==null or ambience.stream.resource_path!=audio_path:
			_crossfade_ambience(audio_path)
		elif not ambience.playing:
			ambience.play()
	else:
		_crossfade_ambience("")
	status.show()
	if play_intro and not campaign.data.finished:
		var card: Dictionary = campaign.current().get("card", {})
		if card.is_empty():
			_speak(_opening_lines(),_coach)
		else:
			transitioning = true
			title.get_parent().hide()
			status.hide()
			for connection: Dictionary in title_card.finished.get_connections():
				title_card.finished.disconnect(connection.callable)
			title_card.finished.connect(func():
				title.get_parent().show()
				status.show()
				_begin_opening(), CONNECT_ONE_SHOT)
			title_card.play(card, str(campaign.current().place), score, _scene_painting(campaign.current()))
	elif play_intro:
		_speak(_opening_lines(),Callable())
	elif started and not campaign.data.finished:
		_resume_dialogue()
	end_card.visible=campaign.data.finished
	if campaign.data.finished:
		title.get_parent().hide()
		# The end card has its own notebook and credits buttons.
		actor.get_parent().hide()
		_status("Night Nine completed. Your notebook and transcript are available.")

func _begin_opening() -> void:
	if stage.has_method("start_arrival_walk") and stage.start_arrival_walk():
		transitioning = true
		await stage.arrival_walk_finished
	transitioning = false
	_speak(_opening_lines(),_coach)

## The painting a scene opens on, for its chapter card.
func _scene_painting(scene: Dictionary) -> String:
	var prologue := {"p_bay": "bay.png", "p_veyr": "veyr.png", "p_meeting": "meeting.png"}
	if prologue.has(scene.id):
		return "res://assets/illustrated/rooms/" + str(prologue[scene.id])
	return "res://assets/illustrated/campaign/rooms/" + str(scene.id) + ".webp"

## A first-time tip for scenes that introduce a tool.
func _coach() -> void:
	var tip: String = campaign.current().get("coach", "")
	if not tip.is_empty() and not campaign.can_leave():
		_status(tip)

func _resume_dialogue() -> void:
	# Resume unheard dialogue after a save during an arrival or completed interaction.
	var pending: Array=[]
	for id: String in _opening_lines():
		if id not in campaign.data.seen:
			pending.append(id)
	for task_id: String in campaign.data.done:
		if campaign.task_scene[task_id]!=int(campaign.data.scene):
			continue
		for id: String in campaign.task_index[task_id].lines:
			if id not in campaign.data.seen:
				pending.append(id)
		var finding: String=campaign.task_index[task_id].get("finding","")
		if not finding.is_empty() and finding not in campaign.data.seen:
			pending.append(finding)
	if campaign.can_leave():
		for id: String in campaign.current().get("recap", []):
			if id not in campaign.data.seen:
				pending.append(id)
	for id: String in campaign.current().outro:
		if campaign.can_leave() and id not in campaign.data.seen:
			pending.append(id)
	var departing: bool=campaign.can_leave() and (not pending.is_empty() or campaign.current().outro.any(func(id: String): return id in campaign.data.seen))
	if departing:
		transitioning=true
		_speak(pending,_end_departure_dialogue)
	elif not pending.is_empty():
		_speak(pending,Callable())

## The investigators the story lets the player walk as right now. Someone the story still
## hides (Steve under the sound desk at the gate) cannot be chosen until they step out.
func _present_actors() -> Array:
	var investigators: Array = campaign.current().actors
	if not is_instance_valid(stage) or not stage.has_method("actor_present"):
		return investigators
	var present: Array = investigators.filter(func(id: String): return stage.actor_present(id))
	return present if not present.is_empty() else investigators

func _next_actor() -> String:
	var investigators: Array = campaign.current().actors
	var present := _present_actors()
	var at: int = investigators.find(campaign.data.actor)
	for step: int in range(1, investigators.size() + 1):
		var id: String = investigators[(at + step) % investigators.size()]
		if id in present:
			return id
	return campaign.data.actor

func _refresh() -> void:
	if is_instance_valid(stage):
		if stage.has_method("select_walker"):
			stage.select_walker(campaign.data.actor)
		stage.sync_story(campaign.data.done, campaign.data.seen)
		var present := _present_actors()
		if campaign.data.actor not in present:
			campaign.switch_actor(present[0])
			if stage.has_method("select_walker"):
				stage.select_walker(campaign.data.actor)
	var s := campaign.current()
	title.text=s.chapter.to_upper()+"  /  "+s.title
	objective.text=_objective_text(s)
	actor.select(s.actors.find(campaign.data.actor))
	actor.disabled=s.actors.size()==1
	actor.visible=false
	var choosable := _present_actors()
	for i: int in range(mini(s.actors.size(), actor.item_count)):
		actor.set_item_disabled(i, s.actors[i] not in choosable)
	for child: Node in actor_bar.get_children():
		actor_bar.remove_child(child)
		child.queue_free()
	actor_bar.visible = s.actors.size() > 1 and choosable.size() > 1
	if actor_bar.visible:
		for id: String in choosable:
			var active_now: bool = id == campaign.data.actor
			var pill := _button(actor_bar, ("● " if active_now else "") + _actor_short_name(id), func():
				campaign.switch_actor(id)
				_refresh()
				_status("Now playing as " + _actor_short_name(id) + "."))
			pill.name = "ActorPill_" + id
			pill.tooltip_text = ("Currently playing as " if active_now else "Switch to ") + str(campaign.content.cast.get(id, id)) + " [Q]"
			pill.modulate = Color("f1d598") if active_now else Color("c4d0cc")
	for i: int in range(hotspots.size()):
		var task: Dictionary=s.tasks[i]
		var complete: bool=task.id in campaign.data.done
		var locked: bool=not complete and not campaign.available(task.id)
		var owner_tag := (" · " + _actor_short_name(task.actor)) if s.actors.size() > 1 and not complete and not task.actor.is_empty() else ""
		hotspots[i].text=("✓ " if complete else ("🔒 " if locked else ""))+task.title+owner_tag
		hotspots[i].modulate=Color("8aa498") if complete else Color.WHITE
		hotspots[i].disabled=false
		hotspots[i].tooltip_text=campaign.lock_reason(task.id) if locked else (((_actor_short_name(task.actor) + ": ") if s.actors.size() > 1 and not task.actor.is_empty() else "") + str(task.goal))
		if locked and task.has("optional_playback"):
			hotspots[i].text = task.optional_playback.title
			hotspots[i].tooltip_text = task.title
	next_button.visible=false
	next_button.text="Finish" if int(campaign.data.scene)==campaign.content.scenes.size()-1 else "Leave this location"

func _objective_text(scene: Dictionary) -> String:
	var steps: Array = scene.get("objective_steps", [])
	var text: String = scene.objective
	var completed := 0
	for task: Dictionary in scene.tasks:
		completed += int(task.id in campaign.data.done)
	if completed > 0 and not steps.is_empty():
		text = steps[mini(completed - 1, steps.size() - 1)]
	for task: Dictionary in scene.tasks:
		if task.has("optional_playback") and not campaign.talk_heard(task.optional_playback):
			text += " " + str(task.optional_playback.objective)
	return text

func _inspect(id: String) -> void:
	if not _can_explore() or not campaign.task_index.has(id) or campaign.task_scene[id]!=int(campaign.data.scene):
		return
	if id not in campaign.data.done and not campaign.available(id) and not campaign.task_index[id].has("optional_playback"):
		_status(campaign.lock_reason(id))
		return
	if id not in campaign.data.done and campaign.available(id):
		_ensure_task_actor(id)
	if stage.has_method("walking_view") and stage.walking_view():
		root.get_node("InteractionPanel").hide()
		if stage.floor_stage.pending==id:
			if stage.floor_stage.finish_now(id):
				_inspect_on_arrival(id)
			return
		if stage.walk_task(id):
			_status("Walking to "+str(campaign.task_index[id].title)+".")
		else:
			_status("The way to that spot is blocked.")
		return
	_inspect_on_arrival(id)

func _inspect_on_arrival(id: String) -> void:
	if not _can_explore():
		return
	if id not in campaign.data.done and not campaign.available(id):
		if campaign.task_index[id].has("optional_playback"):
			_play_optional(campaign.task_index[id])
		else:
			_status(campaign.lock_reason(id))
		return
	var lead: Array = campaign.unseen_lead(id)
	if id not in campaign.data.done and not lead.is_empty():
		selected_task=id
		root.get_node("InteractionPanel").hide()
		stage.set_focus(campaign.current().tasks.find(campaign.task_index[id]))
		_speak(lead, _open_task.bind(id))
		return
	_open_task(id)

func _play_optional(task: Dictionary) -> void:
	if not _can_explore():
		return
	root.get_node("InteractionPanel").hide()
	stage.set_focus(campaign.current().tasks.find(task))
	_speak(task.optional_playback.lines,Callable())

func _open_task(id: String) -> void:
	if not _can_explore():
		return
	_status("")
	selected_task=id
	(interaction.get_parent() as ScrollContainer).scroll_vertical=0
	puzzle_controls.clear()
	option_buttons.clear()
	var task: Dictionary=campaign.task_index[id]
	var use_board: bool=task.get("puzzle",{}).get("presentation","")=="case_board"
	listening_inspection = id in ["p_veyr.levels","p_bay.tune"] or not task.sounds.is_empty() or task.has("audition_labels") or task.has("evidence_labels")
	stage.set_focus(campaign.current().tasks.find(task))
	if id in campaign.data.done:
		root.get_node("InteractionPanel").hide()
		_status(task.note)
		# The conversation happened once. Looking again recalls what Steve found.
		var finding: String = task.get("finding", "")
		_speak([finding] if not finding.is_empty() else task.lines,Callable())
		return
	if task.get("puzzle", {}).get("presentation", "") == "tape_alignment":
		root.get_node("InteractionPanel").hide()
		var saturday := _comparison_audio(task, 0)
		var sunday := _comparison_audio(task, 1)
		var segments: Variant = {}
		var segments_path: String = str(task.puzzle.get("segments", ""))
		if not segments_path.is_empty():
			segments = JSON.parse_string(FileAccess.get_file_as_string(segments_path))
			if not segments is Dictionary:
				_status("The cassette segment notes could not be read.")
				return
		if not tape_compare.open_task(id, saturday, sunday, segments, voice, task.puzzle,
				task.goal, task.background, campaign.perspective_name(id), campaign.puzzle_draft(id)):
			_status(tape_compare.recording.error)
			return
		tape_compare.set_hint_label(campaign.hint_label(id))
		tape_compare.show_answer_offer(campaign.answer_available(id) and id not in campaign.data.revealed)
		if id in campaign.data.revealed:
			tape_compare.feedback.text=campaign.answer_text(id)
		return
	for child: Node in interaction.get_children():
		interaction.remove_child(child)
		child.queue_free()
	task_art=null
	_investigation_size(use_board or task.type == "instrument")
	if use_board:
		_add_task_art(task,interaction)
		_open_case_board(task)
		return
	if task.type == "instrument":
		var instrument := INSTRUMENT_PANEL.new()
		interaction.add_child(instrument)
		instrument.configure(task, campaign.puzzle_draft(id), campaign.perspective_name(id))
		puzzle_response = instrument.response
		instrument.draft_changed.connect(func(draft: Dictionary):
			if campaign.store_puzzle_draft(id, draft):
				_save("autosave")
			else:
				puzzle_response.text = "Could not save these controls. Reset the instrument and try again.")
		instrument.submitted.connect(func(values: Array): _choose(id, int(task.answer), values))
		instrument.missed.connect(func(reason: String):
			_ui("wrong")
			puzzle_response.text = reason
			campaign.record_miss(id)
			_update_help_controls(id)
			_save("autosave"))
		instrument.note_played.connect(_play_note)
		_add_task_art(task, instrument.notes)
		for audio_id: String in task.sounds:
			_button(instrument.actions, campaign.content.get("sound_labels", {}).get(audio_id, "Listen"), _play_audio.bind(audio_id))
		_add_task_help(id, instrument.actions)
		root.get_node("InteractionPanel").show()
		return
	_label(interaction,task.title,25)
	if task.has("optional_playback"):
		_button(interaction,task.optional_playback.title,_play_optional.bind(task))
	var goal:=_label(interaction,task.goal,18)
	goal.name="Goal"
	goal.modulate=Color("e9c276")
	goal.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	# The whole panel scrolls, so the background is shown in full.
	var context:=VBoxContainer.new()
	context.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	interaction.add_child(context)
	var knowledge:=_label(context,"What %s knows" % campaign.perspective_name(id),16)
	knowledge.modulate=Color("72bdb4")
	var background:=_label(context,task.background,16)
	background.name="Background"
	background.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_add_task_art(task,interaction)
	var prompt:=_label(interaction,task.prompt,19)
	prompt.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	prompt.custom_minimum_size.x=355
	puzzle_response=_label(interaction,"",17)
	puzzle_response.name="PuzzleResponse"
	puzzle_response.modulate=Color("e9c276")
	puzzle_response.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if task.has("evidence_labels"):
		_show_recording_evidence(task)
	elif task.has("audition_labels"):
		_show_reel_index(task)
	if id == "p_bay.tune":
		receiver = BAY_RECEIVER.new()
		receiver.tuned.connect(func(): _choose(id,int(task.answer)))
		receiver.dial_moved.connect(stage.set_frequency)
		interaction.add_child(receiver)
	elif task.get("puzzle", {}).get("presentation", "") == "receiver":
		receiver = BAY_RECEIVER.new()
		interaction.add_child(receiver)
		receiver.configure(task.puzzle.get("receiver", {}), campaign.puzzle_draft(id))
		receiver.submitted.connect(func(values: Array): _choose(id, int(task.answer), values))
		receiver.draft_changed.connect(func(draft: Dictionary):
			if campaign.store_puzzle_draft(id, draft):
				_save("autosave"))
	elif task.has("puzzle"):
		var instruction:=_label(interaction,task.puzzle.instruction,17)
		instruction.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		instruction.custom_minimum_size.x=355
		if id == "p_veyr.levels":
			_recorder_gain(id, task)
		elif task.puzzle.get("presentation", "") == "broadcast_desk":
			listening_inspection = true
			var desk := preload("res://ui/broadcast_desk.gd").new()
			interaction.add_child(desk)
			desk.configure(task.puzzle, sound_manifest)
			desk.missed.connect(func(reason: String):
				puzzle_response.text = reason
				campaign.record_miss(id)
				_update_help_controls(id)
				_save("autosave"))
			desk.sent.connect(func(values: Array): _choose(id, int(task.answer), values))
		else:
			for row_index: int in task.puzzle.rows.size():
				var row: Dictionary=task.puzzle.rows[row_index]
				var selector:=SETTING_ROW.new()
				interaction.add_child(selector)
				selector.configure(row.label,row.options,row_index+1)
				var saved_values: Array=campaign.puzzle_draft(id).get("values", [])
				if row_index < saved_values.size() and int(saved_values[row_index]) >= 0:
					selector.choose(int(saved_values[row_index]))
				selector.changed.connect(func(_choice: int):
					var draft_values: Array=[]
					for current: SETTING_ROW in puzzle_controls:
						draft_values.append(current.selected)
					if campaign.store_puzzle_draft(id, {"values": draft_values, "offset": 0.0}):
						_save("autosave"))
				puzzle_controls.append(selector)
			# Feedback sits next to the rows it describes.
			interaction.move_child(puzzle_response,-1)
			_button(interaction,"Apply settings",func():
				var values: Array=[]
				for selector: SETTING_ROW in puzzle_controls:
					values.append(selector.selected)
				var missing:=values.find(-1)
				if missing>=0:
					puzzle_response.text="Pick a choice on row %d first." % (missing+1)
					puzzle_controls[missing].choices[0].grab_focus()
					return
				_choose(id,int(task.answer),values))
	for index: int in range(task.options.size()):
		if task.has("puzzle") or id == "p_bay.tune":
			break
		var caption: String = "Continue" if task.get("type", "") == "beat" else str(task.options[index])
		var b:=_button(interaction,caption,func():
			if task.get("sound_bank", false) and _play_audio(task.sounds[index]) <= 0:
				puzzle_response.text = "This cassette is missing. Restore the game audio before sending it."
				return
			_choose(id,index))
		b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size.x=355
		b.disabled=index in campaign.data.missed_options.get(id, [])
		option_buttons[index]=b
	for audio_id: String in task.sounds:
		if task.has("evidence_labels") or task.has("audition_labels"):
			break
		var caption: String = campaign.content.get("sound_labels",{}).get(audio_id,"Listen to recording")
		_button(interaction,caption,func():
			if _play_audio(audio_id)<=0.0:
				_status("Restore the missing recording from the game download, then reopen this location."))
	_add_task_help(id, interaction)
	root.get_node("InteractionPanel").show()
	if interaction.get_child_count()>2 and interaction.get_child(2) is Button:
		interaction.get_child(2).grab_focus()

func _add_task_help(id: String, parent: Container) -> void:
	hint_button=_button(parent,campaign.hint_label(id),_request_hint.bind(id))
	hint_prompt=_button(parent,"Need a hint?",_request_hint.bind(id))
	hint_prompt.visible=int(campaign.data.misses.get(id,0))>=2 and int(campaign.data.hints.get(id,0))==0
	answer_button=_button(parent,"Show answer",_request_answer.bind(id))
	answer_button.visible=campaign.answer_available(id) and id not in campaign.data.revealed
	if id in campaign.data.revealed:
		puzzle_response.text=campaign.answer_text(id)
	_button(parent,"Back",func(): root.get_node("InteractionPanel").hide(); stage.set_focus(-1))

func _investigation_size(wide: bool) -> void:
	var panel: PanelContainer=root.get_node("InteractionPanel")
	var viewport: Vector2=get_viewport().get_visible_rect().size
	var margin:=Vector2(24,78)
	if wide:
		panel.position=margin
		panel.size=Vector2(maxf(320.0,viewport.x-margin.x*2.0),maxf(360.0,viewport.y-margin.y-24.0))
	else:
		panel.position=Vector2(24,110)
		panel.size=Vector2(minf(440.0,viewport.x-48.0),maxf(340.0,viewport.y-140.0))

func _open_case_board(task: Dictionary) -> void:
	var id: String=task.id
	case_board=CASE_BOARD.new()
	interaction.add_child(case_board)
	case_board.configure(id,task.title,task.puzzle,campaign.board_draft(id),task.goal,task.background,campaign.perspective_name(id))
	case_board.set_hint_label(campaign.hint_label(id))
	case_board.show_answer_offer(campaign.answer_available(id) and id not in campaign.data.revealed)
	if id in campaign.data.revealed:
		case_board.response.text=campaign.answer_text(id)
	case_board.draft_changed.connect(func(draft: Dictionary):
		if campaign.store_board(id,draft):
			_save("autosave"))
	case_board.submitted.connect(func(values: Array): _choose(id,int(task.answer),values))
	case_board.hint_requested.connect(_request_hint.bind(id))
	case_board.wrong_attempt.connect(func():
		campaign.record_miss(id)
		_update_help_controls(id)
		_save("autosave"))
	case_board.attempt_scored.connect(func(right: int,total: int):
		campaign.record_puzzle_score(id,right,total))
	case_board.answer_requested.connect(_request_answer.bind(id))
	case_board.closed.connect(func():
		root.get_node("InteractionPanel").hide()
		stage.set_focus(-1)
		object_list.grab_focus())
	if task.has("evidence_labels"):
		_show_recording_evidence(task)
	elif task.has("audition_labels"):
		_show_reel_index(task)
	else:
		for audio_id: String in task.sounds:
			var caption: String=campaign.content.get("sound_labels",{}).get(audio_id,"Listen")
			_button(interaction,caption,_play_audio.bind(audio_id))
	root.get_node("InteractionPanel").show()

func _add_task_art(task: Dictionary,parent: Node) -> void:
	var path: String=task.get("art","")
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var frame:=PanelContainer.new()
	var border:=StyleBoxFlat.new()
	border.bg_color=Color("101b1e")
	border.border_color=Color("b7976e")
	border.set_border_width_all(2)
	border.set_corner_radius_all(5)
	border.set_content_margin_all(6)
	frame.add_theme_stylebox_override("panel",border)
	parent.add_child(frame)
	var aspect:=AspectRatioContainer.new()
	aspect.ratio=1672.0/941.0
	aspect.stretch_mode=AspectRatioContainer.STRETCH_FIT
	aspect.custom_minimum_size.y=150
	frame.add_child(aspect)
	task_art=TextureRect.new()
	task_art.name="TaskArt"
	task_art.texture=load(path)
	task_art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	task_art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	task_art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	aspect.add_child(task_art)

func _show_reel_index(task: Dictionary) -> void:
	var captions := VBoxContainer.new()
	for i: int in task.sounds.size():
		var id: String = task.sounds[i]
		var label: String = task.audition_labels[i]
		var take: Dictionary = sound_manifest.get(id.trim_prefix("effect."), {}) if id.begins_with("effect.") else _recording_for(id).take
		var play := _button(interaction, "Listen · " + label, func(): _play_audio(id))
		play.name = "ReelPlay%d" % i
		play.disabled = take.is_empty()
		var caption := _label(captions, label + "  “" + str(take.get("text", "")) + "”", 16)
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var reveal := CheckButton.new()
	reveal.text = "Show reel transcripts"
	reveal.name = "ReelCaptions"
	interaction.add_child(reveal)
	interaction.add_child(captions)
	captions.name = "ReelTranscripts"
	captions.hide()
	reveal.toggled.connect(func(on: bool): captions.visible = on)

func _show_recording_evidence(task: Dictionary) -> void:
	var recordings: Array[AudioStreamWAV] = []
	var duration := 0.0
	for id: String in task.sounds:
		var take: Dictionary = sound_manifest.get(id.trim_prefix("effect."), {}) if id.begins_with("effect.") else _recording_for(id).take
		var path: String = take.get("file", "")
		var clip: AudioStreamWAV = load(path) if not path.is_empty() and ResourceLoader.exists(path) else null
		recordings.append(clip)
		if clip != null:
			duration = maxf(duration, clip.get_length())
	for index: int in recordings.size():
		var id: String = task.sounds[index]
		var take: Dictionary = sound_manifest.get(id.trim_prefix("effect."), {}) if id.begins_with("effect.") else _recording_for(id).take
		var clip := recordings[index]
		var caption: String = task.evidence_labels[index]
		var listen := _button(interaction, "Listen · " + caption, func(): _play_audio(id))
		listen.name = "EvidencePlay%d" % index
		listen.disabled = clip == null or (not id.begins_with("effect.") and not voice_manifest.get("enabled",true))
		var transcript_text: String=str(take.get("text",""))
		if not transcript_text.is_empty() and (clip == null or listen.disabled):
			var transcript:=_label(interaction,"Text-only transcript: “"+transcript_text+"”",15)
			transcript.name="EvidenceTranscript%d" % index
			transcript.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		if clip == null:
			if transcript_text.is_empty():
				_label(interaction, "Recording unavailable.", 15)
			continue
		var trace := preload("res://ui/evidence_trace.gd").new()
		trace.name = "EvidenceTrace%d" % index
		trace.add_to_group("evidence_traces")
		interaction.add_child(trace)
		trace.configure(clip, duration)
		_label(interaction, "%.2f s" % clip.get_length(), 14)
	if task.has("clip_captions"):
		var captions := _label(interaction, "", 16)
		captions.name = "SoundCaptions"
		captions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var descriptions := PackedStringArray()
		for i: int in task.sounds.size():
			descriptions.append("%s: %s" % [task.evidence_labels[i], task.clip_captions[i]])
		captions.text = "\n".join(descriptions)
		captions.hide()
		var toggle := CheckButton.new()
		toggle.text = "Show sound captions"
		toggle.toggled.connect(func(on: bool): captions.visible = on)
		interaction.add_child(toggle)
		interaction.move_child(captions, -1)

func _recorder_gain(id: String, task: Dictionary) -> void:
	var row: Dictionary = task.puzzle.rows[0]
	_label(interaction, row.label, 17)
	var bank := GridContainer.new()
	bank.columns = 2
	interaction.add_child(bank)
	var gain := ButtonGroup.new()
	for option: String in row.options:
		var setting := Button.new()
		setting.text = option
		setting.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		setting.toggle_mode = true
		setting.button_group = gain
		bank.add_child(setting)
	var apply := _button(interaction, "Apply settings", func():
		var index := gain.get_buttons().find(gain.get_pressed_button())
		_choose(id, int(task.answer), [index]))
	apply.disabled = true
	gain.pressed.connect(func(_setting: BaseButton): apply.disabled = false)
	bank.get_child(0).grab_focus()

func _comparison_audio(task: Dictionary, index: int) -> AudioStreamWAV:
	var path_key := "recording_a" if index == 0 else "recording_b"
	var path: String = str(task.puzzle.get(path_key, ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		return load(path) as AudioStreamWAV
	if index >= task.get("sounds", []).size():
		return null
	var audio_id: String = task.sounds[index]
	var take: Dictionary = _recording_for(audio_id).take
	path = str(take.get("file", ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as AudioStreamWAV

func _row_attempt_feedback(task: Dictionary, values: Array, marks: Array[bool]) -> String:
	var role: String=str(task.get("actor",campaign.data.actor))
	if role.is_empty():
		role=str(campaign.data.actor)
	var details: Array[String]=[]
	for index: int in marks.size():
		if marks[index]:
			continue
		var row: Dictionary=task.puzzle.rows[index]
		var selected:=int(values[index])
		var feedback: Variant=row.get("feedback","")
		var line := ""
		if feedback is Array and selected>=0 and selected<feedback.size():
			line=str(feedback[selected])
		elif feedback is Dictionary and feedback.has(str(selected)):
			line=str(feedback[str(selected)])
		elif feedback is String:
			line=feedback
		if line.is_empty():
			line="%s: “%s” conflicts with the evidence." % [
				str(row.get("label","This row")),
				str(row.get("options",[])[selected]) if selected>=0 and selected<row.get("options",[]).size() else "No choice"
			]
		details.append(line)
	return "%d of %d rows are right. %s: %s" % [
		marks.count(true), marks.size(), campaign.content.cast[role], " ".join(details)]

func _ui(sound: String) -> void:
	ui_player.stream = UI_SOUNDS[sound]
	ui_player.play()

func _request_hint(id: String) -> void:
	_ui("hint")
	var text: String=campaign.hint(id)
	if is_instance_valid(case_board) and case_board.visible and case_board.task_id==id:
		case_board.response.text=text
	elif tape_compare.visible and tape_compare.task_id==id:
		tape_compare.feedback.text=text
	elif is_instance_valid(puzzle_response):
		puzzle_response.text=text
	else:
		_status(text)
	_update_help_controls(id)
	_save("autosave")

func _update_help_controls(id: String) -> void:
	var label: String=campaign.hint_label(id)
	if is_instance_valid(hint_button):
		hint_button.text=label
	if is_instance_valid(hint_prompt):
		hint_prompt.visible=int(campaign.data.misses.get(id,0))>=2 and int(campaign.data.hints.get(id,0))==0
	if is_instance_valid(answer_button):
		answer_button.visible=campaign.answer_available(id) and id not in campaign.data.revealed
	if is_instance_valid(case_board) and case_board.task_id==id:
		case_board.set_hint_label(label)
		case_board.show_answer_offer(campaign.answer_available(id) and id not in campaign.data.revealed)
	if tape_compare.task_id==id:
		tape_compare.set_hint_label(label)
		tape_compare.show_answer_offer(campaign.answer_available(id) and id not in campaign.data.revealed)

func _request_answer(id: String) -> void:
	if not campaign.answer_available(id):
		return
	pending_answer_task=id
	answer_confirmation.popup_centered()

func _reveal_pending_answer() -> void:
	var id:=pending_answer_task
	pending_answer_task=""
	if id.is_empty() or not campaign.reveal_answer(id):
		return
	var text:=campaign.answer_text(id)
	_update_help_controls(id)
	if is_instance_valid(case_board) and case_board.visible and case_board.task_id==id:
		case_board.response.text=text
	elif tape_compare.visible and tape_compare.task_id==id:
		tape_compare.feedback.text=text
	elif is_instance_valid(puzzle_response):
		puzzle_response.text=text
	else:
		_status(text)
	_save("autosave")

func _choose(id: String, answer: int, puzzle_input: Array = []) -> void:
	var theories_before := _available_theory_ids()
	var result:=campaign.choose(id,answer,puzzle_input)
	if not result.ok:
		_ui("wrong")
		if option_buttons.has(answer):
			option_buttons[answer].disabled=true
		var reason: String=result.reason
		var authored_rows: Array=campaign.task_index[id].get("puzzle",{}).get("rows",[])
		if result.has("offer_hint") and selected_task==id and campaign.task_index[id].type != "instrument" \
				and not authored_rows.is_empty() and puzzle_input.size()==authored_rows.size():
			var marks: Array[bool]=campaign.settings_marks(id,puzzle_input)
			if puzzle_controls.size()==marks.size():
				for row_index: int in marks.size():
					puzzle_controls[row_index].set_mark(marks[row_index])
			campaign.record_puzzle_score(id, marks.count(true), marks.size())
			reason=_row_attempt_feedback(campaign.task_index[id],puzzle_input,marks)
		if is_instance_valid(case_board) and case_board.visible and case_board.task_id==id:
			case_board.response.text=result.reason
		elif tape_compare.visible and tape_compare.task_id==id:
			tape_compare.feedback.text=result.reason
		elif is_instance_valid(puzzle_response):
			puzzle_response.text=reason
		else:
			_status(result.reason)
		_update_help_controls(id)
		_save("autosave")
		return
	var presentation: String=campaign.task_index[id].get("puzzle",{}).get("presentation","")
	if not puzzle_input.is_empty() and presentation not in ["tape_alignment","case_board","instrument"]:
		campaign.record_puzzle_score(id, puzzle_input.size(), puzzle_input.size())
	_ui("solved")
	var keep_art: bool=campaign.task_index[id].has("art") and is_instance_valid(task_art)
	root.get_node("InteractionPanel").visible=keep_art
	if keep_art:
		(interaction.get_parent() as ScrollContainer).ensure_control_visible(task_art)
		if presentation == "instrument":
			# The panel stays open for its painting. A stray tap must not play over the finding.
			interaction.get_node("Instrument").propagate_call("set_disabled", [true])
	if tape_compare.visible:
		tape_compare.close()
	var theories_after := _available_theory_ids()
	var unlocked := theories_after.keys().filter(func(theory_id: Variant): return not theories_before.has(theory_id))
	var note: String = str(campaign.task_index[id].note)
	if not unlocked.is_empty():
		note += " " + NEW_THEORY_NOTE
	_status(note)
	_save("autosave")
	_refresh()
	var lines: Array=result.lines.duplicate()
	if not str(result.finding).is_empty():
		lines.append(result.finding)
	_speak(lines,_after_task_dialogue)

func _available_theory_ids() -> Dictionary:
	var ids := {}
	for case_id: String in campaign.content.get("notebook_cases", {}):
		for theory: Dictionary in campaign.available_theories(case_id, campaign.data.done):
			ids[str(theory.id)] = true
	return ids

func _after_task_dialogue() -> void:
	root.get_node("InteractionPanel").hide()
	if campaign.can_leave() and not campaign.data.finished:
		_clear_scene()

func _clear_scene() -> void:
	if campaign.data.finished or transitioning:
		return
	transitioning=true
	if stage.has_method("cancel_walk"):
		stage.cancel_walk()
	root.get_node("InteractionPanel").hide()
	var recap: Array=[]
	for id: String in campaign.current().get("recap", []):
		if id not in campaign.data.seen:
			recap.append(id)
	_speak(recap,_after_recap)

func _after_recap() -> void:
	var departure_art: String=campaign.current().get("departure_art","")
	if not departure_art.is_empty() and stage.has_method("show_departure_art"):
		stage.show_departure_art(departure_art)
	var outro: Array=[]
	for id: String in campaign.current().outro:
		if id not in campaign.data.seen:
			outro.append(id)
	_speak(outro,_end_departure_dialogue)

func _speak(ids: Array, after: Callable) -> void:
	effect.stop()
	queue=ids.duplicate()
	queue_done=after
	stage.cinematic=true
	dialogue_panel.show()
	next_button.hide()
	_next_line()

func _after_spoken_line() -> void:
	if active_line.is_empty() or not dialogue_panel.visible:
		return
	var reaction: Dictionary = campaign.content.lines[active_line].get("reaction", {})
	if not reaction.is_empty():
		var duration:=_play_effect(str(reaction.sound))
		stage.end_dialogue()
		speaker.text = ""
		words.text = reaction.caption
		reaction_active=true
		line_remaining=maxf(duration,2.2)

func _next_line() -> void:
	if not active_line.is_empty() and campaign.content.lines[active_line].has("reaction") and not reaction_active:
		_after_spoken_line()
		if reaction_active:
			return
	if reaction_active:
		effect.stop()
		reaction_active=false
	voice.stop()
	last_voice_pos = -1.0
	voice_stall = 0.0
	stage.end_dialogue()
	if not active_line.is_empty():
		campaign.mark_seen([active_line])
		active_line=""
	if queue.is_empty():
		dialogue_panel.hide()
		stage.cinematic=false
		stage.set_focus(-1)
		_dialogue_layout(false)
		var callback:=queue_done
		queue_done=Callable()
		_save("autosave")
		_refresh()
		if callback.is_valid():
			callback.call()
		return
	var id: String=queue.pop_front()
	var line: Dictionary=campaign.content.lines[id]
	active_line=id
	reaction_active=false
	var delivery: String = line.get("delivery", "live")
	var style:=_delivery_style(delivery)
	var display_name: String=str(line.get("display", line.get("display_speaker", campaign.content.cast.get(line.speaker,line.speaker))))
	speaker.text=display_name.to_upper() + (("  /  " + str(style.label)) if not str(style.label).is_empty() else "")
	var visible_text: String=str(line.get("display_text", line.text))
	var caption: String=visible_text.replace("[","[lb]")
	words.text=("[i]"+caption+"[/i]") if style.italic else caption
	words.add_theme_color_override("default_color",style.text)
	var frame: StyleBoxFlat=dialogue_panel.get_theme_stylebox("panel").duplicate()
	frame.border_color=style.color
	dialogue_panel.add_theme_stylebox_override("panel",frame)
	var recording := _recording_for(line.audio, str(line.text))
	var duration:=0.0
	if delivery != "private_recording" and not recording.take.is_empty():
		duration=_play_audio(line.audio, recording.take)
	stage.begin_dialogue(line, voice, recording.take)
	_dialogue_layout(not stage.dialogue_shot.is_empty())
	var cue: String = line.get("cue","")
	if not cue.is_empty():
		duration=maxf(duration,_play_effect(cue))
	line_remaining=maxf(duration+0.6,_reading_time(visible_text))

func _dialogue_layout(staged: bool) -> void:
	var scene := campaign.current()
	var morning := active_line == "postcredits.answer.01"
	var show_dateline: bool = staged and (active_line in _opening_lines() or morning)
	dateline_waiting = show_dateline and stage.has_method("showing_flashback") and stage.showing_flashback()
	actor.visible=not staged and scene.actors.size()>1 and not campaign.data.finished
	title.get_parent().visible = not staged or (show_dateline and not dateline_waiting)
	objective.visible = not staged
	if show_dateline:
		title.text = "Sentinel Point, the following morning" if morning else scene.place
	status.visible = not staged
	dialogue_panel.offset_left = 140 if staged else 180
	dialogue_panel.offset_right = -140 if staged else -180
	dialogue_panel.offset_top = -240 if staged else -315
	dialogue_panel.offset_bottom = -40 if staged else -65
	words.custom_minimum_size.y = 60 if staged else 115

func _delivery_style(delivery: String) -> Dictionary:
	return DELIVERY_STYLES.get(delivery, DELIVERY_STYLES.live)

func _reading_time(text: String) -> float:
	return clampf(TEXT_SECONDS_BASE + TEXT_SECONDS_PER_CHARACTER * text.length(),
		TEXT_SECONDS_MIN, TEXT_SECONDS_MAX)

func _recording_for(id: String, expected_text: String = "") -> Dictionary:
	var take: Dictionary = voice_manifest.get("takes", {}).get(id, {})
	if not expected_text.is_empty():
		if not voice_manifest.get("enabled", true) \
				or str(take.get("text_hash", "")) != expected_text.sha256_text().substr(0, 16):
			return {"take": {}}
	return {"take": take}

func _play_audio(id: String, take: Dictionary = {}) -> float:
	voice.stop()
	tape_playback = id.begins_with("recording.") or id.begins_with("effect.")
	if id.begins_with("effect."):
		take=sound_manifest.get(id.trim_prefix("effect."),{})
	elif take.is_empty():
		if voice_manifest.get("takes", {}).has(id) and not voice_manifest.get("enabled", true):
			return 0.0
		take = _recording_for(id).take
	elif voice_manifest.get("takes", {}).has(id) and not voice_manifest.get("enabled", true):
		return 0.0
	var path: String=take.get("file","")
	if path.is_empty() or not ResourceLoader.exists(path):
		return 0.0
	var stream:=load(path) as AudioStream
	if not stream:
		return 0.0
	_set_voice_stream(stream, path)
	_sync_score_mix(true)
	voice.play()
	return voice.stream.get_length()

## Play one note cut from a longer recording, so an instrument sounds like its source.
func _play_note(note: Dictionary) -> void:
	var path: String = sound_manifest.get(str(note.sound).trim_prefix("effect."), {}).get("file", "")
	if not ResourceLoader.exists(path):
		return
	var clip := load(path) as AudioStreamWAV
	var stream := clip.duplicate() as AudioStreamWAV
	stream.data = clip.data.slice(roundi(note.from * clip.mix_rate) * 2, roundi(note.to * clip.mix_rate) * 2)
	effect.stop()
	voice.stop()
	_set_voice_stream(stream)
	voice.play()
	tape_playback = true

## How far to raise or lower a spoken clip so every voice sits at one level.
## Unmeasured sounds, like the tape puzzle's recordings, keep their own level.
func _voice_gain_db(path: String) -> float:
	var level: Dictionary = voice_levels.get(path, {})
	if level.is_empty():
		return 0.0
	var gain := clampf(VOICE_TARGET_LUFS - float(level.lufs), -VOICE_MAX_CUT_DB, VOICE_MAX_BOOST_DB)
	return minf(gain, VOICE_PEAK_CEILING_DB - float(level.peak))

func _set_voice_stream(stream: AudioStream, path: String = "") -> void:
	voice.stream = stream
	voice.volume_db = linear_to_db(maxf(voice_level, .00001)) + _voice_gain_db(path)

func _play_effect(id: String) -> float:
	effect.stop()
	var path: String=sound_manifest.get(id,{}).get("file","")
	if path.is_empty() or not ResourceLoader.exists(path):
		return 0.0
	var stream:=load(path) as AudioStream
	if not stream:
		return 0.0
	effect.stream=stream
	effect.play()
	return effect.stream.get_length()

func _skip_dialogue() -> void:
	if transitioning:
		skipping_departure=true
	effect.stop()
	campaign.mark_seen(queue)
	queue.clear()
	if not active_line.is_empty() and campaign.content.lines[active_line].has("reaction"):
		reaction_active=true
	_next_line()

func _depart() -> void:
	if campaign.data.finished or not campaign.can_leave() or transitioning or dialogue_panel.visible:
		return
	_clear_scene()

func _end_departure_dialogue() -> void:
	if skipping_departure:
		_advance_scene()
		return
	var next_index := int(campaign.data.scene) + 1
	if "opens_dark" in stage:
		stage.opens_dark = _opens_dark(next_index)
	stage.begin_departure_cut()
	cut_duration=stage.departure_duration() if stage.has_method("departure_duration") else LIGHT_BEAT
	var chapter_id: String = campaign.current().chapter
	var chapter_ending: bool = next_index >= campaign.content.scenes.size() or chapter_id != campaign.content.scenes[next_index].chapter
	# The film lasts whole bars of its music, so the next card starts on a bar line.
	var music_cut: float = score.play_departure(str(campaign.current().id), chapter_id, chapter_ending, cut_duration)
	cut_play_time = 0.0
	if music_cut > 0.0:
		cut_duration = music_cut
	if chapter_ending or music_cut > 0.0:
		# Let the film's recording take over from the location ambience.
		_crossfade_ambience("")
	elif stage.has_method("bridge_painting") and not stage.bridge_painting().is_empty():
		var next_scene: Dictionary = campaign.content.scenes[next_index]
		var next_sound := _ambience_for(next_scene)
		_crossfade_ambience(next_sound if ResourceLoader.exists(next_sound) else "")
		if music_cut <= 0.0:
			score.play_scene(next_scene)
	light_remaining=cut_duration
	title.get_parent().hide()
	actor.get_parent().hide()
	status.hide()
	cut_skip.show()

func _advance_scene(dissolve: bool=false) -> void:
	if credits_before_signal:
		return
	if campaign.current().id == "one_year":
		light_remaining = -1.0
		cut_skip.hide()
		credits_before_signal = true
		_open_credits()
		return
	_enter_next_scene(dissolve)

## The next scene opens on black when a storybook or a title card comes first (or the story ends).
func _opens_dark(next_index: int) -> bool:
	if next_index >= campaign.content.scenes.size() or campaign.current().id == "one_year":
		return true
	var next_scene: Dictionary = campaign.content.scenes[next_index]
	return not _book_before(str(next_scene.id)).is_empty() or not next_scene.get("card", {}).is_empty()

func _enter_next_scene(dissolve: bool=false) -> void:
	if replaying_chapter:
		var next_index := int(campaign.data.scene) + 1
		if next_index >= campaign.content.scenes.size() \
				or str(campaign.content.scenes[next_index].chapter) != str(campaign.current().chapter):
			_finish_chapter_replay("Chapter replay complete. Continue resumes your saved game.")
			return
	var last_frame: Dictionary={}
	if dissolve and stage.has_method("outgoing_frame") and not stage.opens_dark:
		last_frame=stage.outgoing_frame()
	if campaign.advance():
		_record_reached_chapters(campaign.data)
		_save("autosave")
		if not campaign.data.finished and not _book_before(str(campaign.current().id)).is_empty():
			_enter_with_story(true)
			return
		_load_stage(not campaign.data.finished)
		if not last_frame.is_empty() and stage.has_method("receive_frame"):
			stage.receive_frame(last_frame)

func _open_journal() -> void:
	var evidence := ""
	for id: String in campaign.data.done:
		evidence += "• "+campaign.task_index[id].note+"\n\n"
	var transcript := ""
	var transcript_ids: Array=campaign.data.seen.duplicate()
	if not active_line.is_empty() and active_line not in transcript_ids:
		transcript_ids.append(active_line)
	for id: String in transcript_ids:
		var line: Dictionary=campaign.content.lines[id]
		transcript += str(line.get("display_speaker", campaign.content.cast[line.speaker]))+": "+str(line.get("display_text", line.text))+"\n\n"
	casebook.open_book(campaign, evidence if not evidence.is_empty() else "No evidence collected yet.", transcript if not transcript.is_empty() else "No dialogue recorded yet.")
	journal.show()
	_pause_audio(true)

func _ambience_for(scene: Dictionary) -> String:
	var folder := "ambience-prologue" if scene.id in PAINTED_NIGHTS else "ambience-campaign"
	var authored := "res://assets/audio/" + folder + "/" + str(scene.id) + ".ogg"
	return authored if ResourceLoader.exists(authored) else ""

## The old location keeps sounding for a moment while the new one rises.
func _crossfade_ambience(path: String) -> void:
	if ambience.playing:
		var outgoing := ambience
		ambience = ambience_out
		ambience_out = outgoing
		ambience_out_level = ambience_level
		ambience_out_db = ambience_db
	ambience.stop()
	ambience.stream = null
	ambience_level = 0.0
	if path.is_empty():
		return
	ambience_db = -12.0 if path.ends_with(".ogg") else -24.0
	ambience.stream = load(path)
	if ambience.stream is AudioStreamOggVorbis:
		ambience.stream.loop = true
	elif ambience.stream is AudioStreamWAV:
		ambience.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		ambience.stream.loop_end = int(ambience.stream.get_length() * ambience.stream.mix_rate)
	ambience.volume_db = ambience_db + linear_to_db(.0001)
	ambience.play()

func _ride_ambience(delta: float) -> void:
	if ambience.stream_paused:
		return
	if ambience.playing:
		ambience_level = move_toward(ambience_level, 1.0, delta / AMBIENCE_IN_SECONDS)
		ambience.volume_db = ambience_db + linear_to_db(maxf(ambience_level, .0001))
	if ambience_out.playing:
		ambience_out_level = move_toward(ambience_out_level, 0.0, delta / AMBIENCE_OUT_SECONDS)
		ambience_out.volume_db = ambience_out_db + linear_to_db(maxf(ambience_out_level, .0001))
		if ambience_out_level <= 0.0:
			ambience_out.stop()
			ambience_out.stream = null

func _pause_audio(on: bool) -> void:
	if is_instance_valid(interaction):
		var desk := interaction.get_node_or_null("BroadcastDesk")
		if desk:
			desk.set_paused(on)
	var overlay := storybook.visible or title_card.visible
	score.pause_film(on and (light_remaining >= 0 or overlay) and not credits_before_signal)
	storybook.paused = on
	title_card.paused = on
	if is_instance_valid(receiver):
		receiver.set_paused(on)
	voice.stream_paused=on
	ambience.stream_paused=on
	ambience_out.stream_paused=on
	effect.stream_paused=on
	if is_instance_valid(tape_compare):
		tape_compare.set_paused(on)
	if is_instance_valid(stage):
		stage.set_performance_paused(on)

## Follow the recorded passage through frame hitches. If the audio clock stalls,
## keep the cut moving on game time and never replay a finished part of it.
func _advance_cut(delta: float, music_position: float) -> void:
	var elapsed := cut_duration - light_remaining
	cut_play_time = maxf(cut_play_time,elapsed) + delta
	var played: float = music_position - score.departure_start
	if score.departure_start >= 0.0 and played >= 0.0 and played <= cut_duration + 1.0:
		# Bound total drift, including when the mixer advances in tiny increments.
		elapsed = maxf(elapsed,maxf(played,cut_play_time-.45))
	else:
		elapsed += delta
	light_remaining = clampf(cut_duration-elapsed,0.0,cut_duration)

func _process(delta: float) -> void:
	_ride_ambience(delta)
	for strip: Node in get_tree().get_nodes_in_group("evidence_traces"):
		strip.follow(voice)
	if not is_instance_valid(stage):
		return
	_sync_score_mix()
	if dateline_waiting and dialogue_panel.visible \
			and not (stage.has_method("showing_flashback") and stage.showing_flashback()):
		dateline_waiting = false
		title.get_parent().show()
	if stage.has_method("tick_walk") and _can_walk():
		var direction := Vector2(
			int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A)),
			int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W)))
		stage.tick_walk(delta,direction)
	if light_remaining>=0.0:
		cut_skip.visible=not menu.visible and not journal.visible
	if light_remaining>=0.0 and not menu.visible and not journal.visible:
		_advance_cut(delta,score.position())
		stage.set_departure_progress(1.0-light_remaining/cut_duration)
		if light_remaining<=0.0:
			_advance_scene(true)
			return
	stage.set_recorder_running(tape_playback and voice.playing and not voice.stream_paused)
	var doing := ""
	if stage.has_method("walking_view") and stage.walking_view():
		doing = stage.floor_stage.performance_action
	if not doing.is_empty():
		var investigator: String = campaign.content.cast[stage.floor_stage.active_actor]
		var action_text: String = PERFORMANCE_TEXT[doing]
		var phrase := investigator + " " + action_text
		if doing == "conversation" and not stage.floor_stage.speaking_partner.is_empty():
			phrase += " with " + str(campaign.content.cast[stage.floor_stage.speaking_partner])
		if performance_status != phrase + ".":
			performance_status = phrase + "."
			_status(performance_status)
	elif not performance_status.is_empty():
		if status.text == performance_status:
			_status("")
		performance_status = ""
	for i: int in range(hotspots.size()):
		hotspots[i].performing = not doing.is_empty()
		hotspots[i].size = stage.hotspot_size(i)
		hotspots[i].position = stage.project_target(i)-hotspots[i].size*.5
		hotspots[i].visible=started and not campaign.data.finished and not transitioning and not dialogue_panel.visible and not menu.visible and not journal.visible and not tape_compare.visible and not root.get_node("InteractionPanel").visible
		if hotspots[i].visible and stage.has_method("hotspot_in_view"):
			hotspots[i].visible = stage.hotspot_in_view(i)
		if hotspots[i].visible:
			var owner_id := _person_for_task(campaign.current().tasks[i].id)
			if not owner_id.is_empty() and (stage.talk_body_visible(owner_id) or not stage.actor_present(owner_id)):
				hotspots[i].visible = false
	object_list.visible = started and not campaign.data.finished and not dialogue_panel.visible and not transitioning and not menu.visible and not journal.visible and not tape_compare.visible and not root.get_node("InteractionPanel").visible
	person_target.visible = object_list.visible
	if dialogue_panel.visible and not menu.visible and not journal.visible and auto_dialogue:
		line_remaining-=delta
		if voice.playing:
			var vpos: float = voice.get_playback_position()
			if last_voice_pos < 0.0 or absf(vpos - last_voice_pos) > 0.001:
				last_voice_pos = vpos
				voice_stall = 0.0
			else:
				voice_stall += delta
		else:
			last_voice_pos = -1.0
			voice_stall = 0.0
		var voice_stuck: bool = voice.playing and voice_stall >= 1.0
		if line_remaining<=0 and (not voice.playing or voice_stuck) and not effect.playing:
			if voice_stuck:
				voice.stop()
			_next_line()

func _can_explore() -> bool:
	return started and not campaign.data.finished and not transitioning and not dialogue_panel.visible and not menu.visible and not journal.visible and not credits_panel.visible and not tape_compare.visible and not storybook.visible and not title_card.visible

func _sync_score_mix(starting_audio: bool = false) -> void:
	var in_menu := started and (menu.visible or journal.visible or credits_panel.visible)
	score.set_lift(6.0 if title_card.visible else 0.0)
	if not started or credits_before_signal or (campaign.data.finished and credits_panel.visible):
		score.set_mix(false,false,false)
		return
	if in_menu:
		score.set_mix(false,false,true)
		return
	if storybook.visible or title_card.visible:
		score.set_mix(voice.playing,false,false,-14.0 if storybook.visible else -10.0)
		return
	var evidence := tape_compare.visible or (listening_inspection and interaction.is_visible_in_tree())
	var spoken_scene := dialogue_panel.visible
	var audible_voice := voice.playing or starting_audio
	if audible_voice and (not spoken_scene or tape_playback):
		evidence = true
	if spoken_scene and not active_line.is_empty():
		var line: Dictionary = campaign.content.lines[active_line]
		evidence = evidence or (audible_voice and line.get("delivery","live") != "live") or (effect.playing and (line.has("cue") or line.has("reaction")))
	score.set_mix(spoken_scene and audible_voice,evidence,false)

func _can_walk() -> bool:
	return _can_explore() and not actor.get_popup().visible and not root.get_node("InteractionPanel").visible

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed and _can_walk():
		if stage.has_method("walk_screen") and stage.walk_screen(event.position):
			_status("")
			get_viewport().set_input_as_handled()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if credits_panel.visible:
			if event.keycode==KEY_ESCAPE:
				if showing_notices:
					_show_credits_page(false)
				else:
					_close_credits()
			get_viewport().set_input_as_handled()
			return
		if (storybook.visible or title_card.visible) and not menu.visible and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_RIGHT]:
			if storybook.visible:
				storybook.next()
			else:
				title_card.skip()
			get_viewport().set_input_as_handled()
			return
		if event.keycode==KEY_ESCAPE:
			if journal.visible:
				journal.hide()
				_pause_audio(false)
			elif menu.visible and chapters_open:
				_close_chapters()
			elif menu.visible and settings_open:
				settings_open = false
				_layout_menu()
			elif started:
				menu.visible=not menu.visible
				_pause_audio(menu.visible)
			get_viewport().set_input_as_handled()
		elif event.keycode==KEY_SPACE and light_remaining>=0.0 and not menu.visible and not journal.visible:
			_advance_scene()
			get_viewport().set_input_as_handled()
		elif event.keycode in [KEY_SPACE,KEY_ENTER,KEY_KP_ENTER] and dialogue_panel.visible and not menu.visible and not journal.visible:
			_next_line()
			get_viewport().set_input_as_handled()
		elif event.keycode==KEY_Q and object_list.visible and _present_actors().size()>1:
			campaign.switch_actor(_next_actor())
			_refresh()
			get_viewport().set_input_as_handled()
		elif event.keycode==KEY_I and object_list.visible:
			_open_objects()
			get_viewport().set_input_as_handled()
		elif event.keycode==KEY_J and not menu.visible and not storybook.visible and not title_card.visible:
			_open_journal()

func _status(message: String) -> void:
	# The status line shares the 50 px band under the painting. A message that needs
	# a second line is set smaller, so both lines fit in the band.
	var width: float = status.size.x if status.size.x > 1.0 else status.get_parent_area_size().x - 84.0
	var one_line: bool = "\n" not in message and status.get_theme_font("font").get_string_size(
		message, HORIZONTAL_ALIGNMENT_LEFT, -1, STATUS_FONT_SIZE).x <= width
	status.add_theme_font_size_override("font_size", STATUS_FONT_SIZE if one_line else STATUS_TWO_LINE_FONT_SIZE)
	status.text=message

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()

func _exit_tree() -> void:
	shutdown_audio()

func shutdown_audio() -> void:
	if is_instance_valid(score):
		score.stop_all()
	for player: AudioStreamPlayer in [voice,ambience,ambience_out,effect,ui_player]:
		if is_instance_valid(player):
			player.stream_paused=false
			player.stop()
			player.stream=null

func drain_audio() -> void:
	shutdown_audio()
	# The mixer releases stopped WAV playbacks on its own thread. Allow the
	# deferred release cycle to finish even during a heavily loaded render test.
	await get_tree().create_timer(0.5).timeout

func _quit() -> void:
	if closing:
		return
	closing=true
	_save("autosave")
	dialogue_panel.hide()
	await drain_audio()
	get_tree().quit()
