extends "res://ui/investigation_panel.gd"
## The same controls work with a pointer, a single touch, or Tab and Enter.
signal draft_changed(draft: Dictionary)
signal submitted(values: Array)
signal missed(reason: String)
signal note_played(note: Dictionary)

const RULES := preload("res://core/instrument.gd")
const DARK := Color("0d2026")
const EDGE := Color("486466")
const LINES := [Color("e9c276"), Color("72bdb4"), Color("bbade1"), Color("92b9dc")]

var puzzle: Dictionary
var values: Array
var actions := HFlowContainer.new()
var response: Label
var readout: Label
var confirm: Button
var body := BoxContainer.new()
var notes: VBoxContainer
var face: VBoxContainer
var keys: Array[Button] = []
var indicators: Array[Label] = []
var path: Dictionary
var schedule: Control
var page: Control

func configure(task: Dictionary, draft: Dictionary, perspective: String) -> void:
	name = "Instrument"
	puzzle = task.puzzle
	values = draft.get("controls", RULES.initial(puzzle))
	add_theme_constant_override("separation", 12)
	label_at(self, task.title, 28, INK)
	var goal := label_at(self, task.goal, 20, GOLD)
	goal.name = "Goal"
	body.add_theme_constant_override("separation", 22)
	add_child(body)
	var paper := PanelContainer.new()
	paper.add_theme_stylebox_override("panel", box(PAPER, Color("9c926e"), 1, 5, 18))
	paper.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	body.add_child(paper)
	notes = column(paper, 336)
	label_at(notes, "What %s knows" % perspective, 20, Color("403a2d"))
	var background := label_at(notes, task.background, 18, PAPER_INK)
	background.name = "Background"
	notes.add_child(HSeparator.new())
	label_at(notes, task.prompt, 19, PAPER_INK)
	var desk := column(body, 0)
	desk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desk.add_theme_constant_override("separation", 12)
	label_at(desk, puzzle.instruction, 21, INK)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", box(DARK, EDGE, 1, 8, 16))
	desk.add_child(frame)
	face = column(frame, 0)
	face.add_theme_constant_override("separation", 12)
	match puzzle.mode:
		"trace": _build_trace()
		"patch": _build_patch()
		"calendar": _build_calendar()
		"meter": _build_meters()
		"gate": _build_gate()
		"queue": _build_queue()
		"clocks": _build_clocks()
		"melody": _build_melody()
	readout = label_at(face, "", 18, TEAL)
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	response = label_at(desk, "", 18, GOLD)
	response.name = "PuzzleResponse"
	actions.add_theme_constant_override("h_separation", 10)
	actions.add_theme_constant_override("v_separation", 8)
	desk.add_child(actions)
	if puzzle.mode != "gate":
		confirm = primary_button(actions, puzzle.action, "Commit", func(): submitted.emit(values.duplicate()))
	button_at(actions, "Reset", "Reset", func():
		values = RULES.initial(puzzle)
		_changed())
	get_viewport().size_changed.connect(_arrange)
	_arrange()
	_refresh()
	keys[0].grab_focus.call_deferred()

func _arrange() -> void:
	body.vertical = get_viewport_rect().size.x < 1300

func _key(parent: Container, title: String, id: String, action: Callable) -> Button:
	var button := button_at(parent, title, id, action)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 60
	keys.append(button)
	return button

func _highlight(button: Button, active: bool) -> void:
	if active:
		paint(button, Color("374539"), GOLD, 2, GOLD)
	else:
		paint(button, Color("16333d"), EDGE, 1, INK)

func _changed() -> void:
	if response.text not in puzzle.hints and not response.text.begins_with("Answer:"):
		response.text = ""
	_refresh()
	draft_changed.emit({"controls": values.duplicate()})

func _refresh() -> void:
	match puzzle.mode:
		"trace": _show_trace()
		"patch": _show_patch()
		"calendar": _show_calendar()
		"meter": _show_meters()
		"gate": _show_gate()
		"queue": _show_queue()
		"clocks": _show_clocks()
		"melody": _show_melody()

func _build_trace() -> void:
	var grid := GridContainer.new()
	grid.columns = puzzle.ticks.size() + 1
	grid.add_theme_constant_override("v_separation", 8)
	face.add_child(grid)
	label_at(grid, puzzle.axis, 17, MUTED).custom_minimum_size.x = 150
	for i: int in puzzle.ticks.size():
		var number := label_at(grid, _tick(i), 18, INK)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for row: int in puzzle.tracks.size():
		var track: Dictionary = puzzle.tracks[row]
		var title := label_at(grid, track.name, 18, INK)
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		for i: int in puzzle.ticks.size():
			var sample := int(track.samples[i])
			var event: String = puzzle.legend[sample]
			var cell := _key(grid, event if puzzle.legend.size() > 2 else "",
				"Tick%d_%d" % [row, i], _pin.bind(row, i))
			cell.custom_minimum_size = Vector2(44, 84)
			cell.add_theme_font_size_override("font_size", 16)
			cell.tooltip_text = "%s · %s %s · %s" % [track.name, puzzle.axis, _tick(i), event]
			cell.accessibility_name = cell.tooltip_text
			cell.draw.connect(_draw_tick.bind(cell, row, i, sample))

func _tick(index: int) -> String:
	var tick: Variant = puzzle.ticks[index]
	return tick if tick is String else str(int(tick))

func _pin(row: int, tick: int) -> void:
	var first: int = values[1]
	var last: int = values[2]
	if row != values[0]:
		values = [row, tick, -1]
	elif tick == first:
		values = [row, last, -1] if last >= 0 else RULES.initial(puzzle)
	elif tick == last:
		values[2] = -1
	elif last < 0:
		values = [row, mini(first, tick), maxi(first, tick)]
	elif absi(tick - first) <= absi(tick - last):
		values[1] = tick
	else:
		values[2] = tick
	_changed()

func _draw_tick(cell: Button, row: int, tick: int, sample: int) -> void:
	var middle := cell.size * .5
	var pinned: bool = row == values[0] and tick in [values[1], values[2]]
	var color := GOLD if pinned else TEAL
	if puzzle.legend.size() == 2:
		cell.draw_line(Vector2(0, middle.y), Vector2(cell.size.x, middle.y), EDGE, 2)
		if sample:
			for bar: int in 5:
				var x := middle.x + (bar - 2) * 6
				var height := 16.0 - absf(bar - 2) * 5
				cell.draw_line(Vector2(x, middle.y - height), Vector2(x, middle.y + height), color, 4)
	elif sample:
		cell.draw_line(Vector2(9, cell.size.y - 12), cell.size - Vector2(9, 12), color, 3)
	if pinned:
		cell.draw_colored_polygon(PackedVector2Array([
			Vector2(middle.x - 8, 3), Vector2(middle.x + 8, 3), Vector2(middle.x, 13)]), GOLD)

func _show_trace() -> void:
	var track: int = values[0]
	var first: int = values[1]
	var last: int = values[2]
	var width: int = puzzle.ticks.size()
	for i: int in keys.size():
		var tick := i % width
		var on_strip := i / width == track
		var pin := on_strip and tick in [first, last]
		var bg := Color("204441") if on_strip and tick >= first and tick <= last else Color("132d34")
		paint(keys[i], bg, GOLD if pin else EDGE, 2 if pin else 1, INK, 4)
		keys[i].queue_redraw()
	confirm.disabled = last < 0
	if first < 0:
		readout.text = "Tap two points on one strip. Tap a pin again to lift it."
	elif last < 0:
		readout.text = "%s · %s %s marked. Tap a second point on this strip." % [
			puzzle.tracks[track].name, puzzle.axis, _tick(first)]
	else:
		var span := ""
		if puzzle.axis == "Second":
			span = " · %d seconds apart" % (int(puzzle.ticks[last]) - int(puzzle.ticks[first]))
		elif puzzle.axis == "Beat":
			span = " · %d beats selected" % (last - first + 1)
		readout.text = "%s · %s to %s%s. Tap to move the nearest pin." % [
			puzzle.tracks[track].name, _tick(first), _tick(last), span]

func _build_patch() -> void:
	var center := CenterContainer.new()
	face.add_child(center)
	var grid := GridContainer.new()
	grid.columns = puzzle.grid[0].size() + 2
	center.add_child(grid)
	for row: int in puzzle.grid.size():
		var source := label_at(grid, puzzle.inputs[row], 18, LINES[row])
		source.custom_minimum_size.x = 145
		source.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		source.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if not source.text.is_empty():
			source.text += "  →"
		for col: int in puzzle.grid[row].size():
			var index := keys.size()
			var tile := _key(grid, "", "Turn%d" % index, _turn.bind(index))
			tile.custom_minimum_size = Vector2(112, 112)
			tile.draw.connect(_draw_pipe.bind(tile, index, String.chr(65 + col) + str(row + 1)))
		var output := label_at(grid, "", 17, MUTED)
		output.custom_minimum_size.x = 160
		output.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		indicators.append(output)

func _turn(index: int) -> void:
	values[index] = (int(values[index]) + 1) % 4
	_changed()

func _draw_pipe(tile: Button, index: int, code: String) -> void:
	var source: int = path.sources[index]
	var color: Color = LINES[source] if source >= 0 else Color("8ca09e")
	var middle := tile.size * .5
	var radius := middle.x - 2
	var dirs := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
	var pipe: Vector2i = path.ports[index]
	var points := PackedVector2Array([middle + dirs[pipe.x] * radius, middle, middle + dirs[pipe.y] * radius])
	tile.draw_polyline(points, Color("061316"), 17, true)
	tile.draw_polyline(points, color, 10, true)
	if source >= 0:
		tile.draw_polyline(points, Color("fff7d9"), 3, true)
	tile.draw_circle(middle, 10, color, true, -1, true)
	tile.draw_circle(middle, 4, DARK, true, -1, true)
	tile.draw_string(tile.get_theme_font("font"), Vector2(6, 20), code, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, MUTED)

func _show_patch() -> void:
	path = RULES.route(puzzle, values)
	var connections: Array[String] = []
	for i: int in indicators.size():
		var feed: int = path.outputs[i]
		var output := indicators[i]
		output.text = "  " + str(puzzle.outputs[i])
		output.add_theme_color_override("font_color", LINES[feed] if feed >= 0 else MUTED)
		if feed >= 0:
			output.text += "\n  " + str(puzzle.inputs[feed])
			connections.append("%s → %s" % [puzzle.inputs[feed], puzzle.outputs[i]])
	for i: int in keys.size():
		var source: int = path.sources[i]
		var pipe: Vector2i = path.ports[i]
		var sides := ["top", "right", "bottom", "left"]
		keys[i].tooltip_text = "Turn clockwise · %s to %s" % [sides[pipe.x], sides[pipe.y]]
		keys[i].accessibility_name = keys[i].tooltip_text
		paint(keys[i], Color("1f3b3e") if source >= 0 else Color("142b32"), EDGE, 1, INK)
		keys[i].queue_redraw()
	readout.text = "No output yet. Follow the line from the left." if connections.is_empty() else "     ".join(connections)
	if path.crossed:
		readout.text = "Two inputs meet. Turn a connector to separate them."

func _build_calendar() -> void:
	var dial := HBoxContainer.new()
	face.add_child(dial)
	var less := _key(dial, "− 1 night", "Earlier", _space_rings.bind(-1))
	less.accessibility_name = "One night closer"
	var period := label_at(dial, "", 21, GOLD)
	period.custom_minimum_size.x = 220
	period.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	period.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	indicators.append(period)
	_key(dial, "+ 1 night", "Later", _space_rings.bind(1))
	var days := GridContainer.new()
	days.columns = 7
	face.add_child(days)
	for i: int in puzzle.dates.size():
		var date := _key(days, "", "Date%d" % i, _select_day.bind(i))
		date.custom_minimum_size = Vector2(90, 72)
		date.add_theme_font_size_override("font_size", 16)
		date.draw.connect(_draw_ring.bind(date, i))

func _space_rings(delta: int) -> void:
	values[0] = clampi(int(values[0]) + delta, 2, 14)
	_changed()

func _select_day(day: int) -> void:
	values[1] = day
	_changed()

func _draw_ring(day: Button, index: int) -> void:
	if index % int(values[0]) == 0:
		day.draw_arc(Vector2(day.size.x - 13, 13), 7, 0, TAU, 28, GOLD, 3, true)

func _show_calendar() -> void:
	var gap: int = values[0]
	var picked: int = values[1]
	var recorded := PackedInt32Array(puzzle.recorded)
	indicators[0].text = "Every %d nights" % gap
	keys[0].disabled = gap == 2
	keys[1].disabled = gap == 14
	for i: int in puzzle.dates.size():
		var day := keys[i + 2]
		var reel := i in recorded
		day.text = puzzle.dates[i]
		if reel:
			day.text += "\nREEL"
		elif picked == i:
			day.text += "\nNEXT"
		day.accessibility_name = day.text + (", ring" if i % gap == 0 else "")
		paint(day, Color("324643") if picked == i else Color("16333d"), GOLD if picked == i else EDGE,
			2 if picked == i else 1, GOLD if reel else INK)
		day.queue_redraw()
	confirm.disabled = picked < 0
	readout.text = "The first ring stays on %s. " % puzzle.dates[0]
	readout.text += "Tap a date to pencil it in." if picked < 0 else "Next loud night: %s." % puzzle.dates[picked]

func _build_meters() -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	face.add_child(grid)
	label_at(grid, "Test bench", 19, MUTED).custom_minimum_size.x = 155
	for test: int in 2:
		_key(grid, puzzle.tests[test], "Test%d" % test, _measure.bind(test))
	for i: int in puzzle.channels.size():
		_key(grid, puzzle.channels[i].name, "Select%d" % i, _select_channel.bind(i))
		for test: int in 2:
			var meter := label_at(grid, "", 19, INK)
			meter.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			meter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			meter.custom_minimum_size.x = 200
			meter.draw.connect(_draw_meter.bind(meter, test, i))
			indicators.append(meter)

func _measure(test: int) -> void:
	values[test] = 1
	_changed()

func _select_channel(index: int) -> void:
	values[2] = index
	_changed()

func _draw_meter(meter: Label, test: int, channel: int) -> void:
	var step := (meter.size.x - 40) / 8.0
	var level := int(puzzle.channels[channel].readings[test]) if values[test] else 0
	for i: int in 8:
		var bar := Rect2(i * step, meter.size.y * .5 - 13, step - 4, 26)
		meter.draw_rect(bar, LINES[test] if i < level else Color("263e44"))

func _show_meters() -> void:
	for test: int in 2:
		_highlight(keys[test], values[test] == 1)
	for i: int in puzzle.channels.size():
		_highlight(keys[i + 2], values[2] == i)
		for test: int in 2:
			var meter := indicators[i * 2 + test]
			meter.text = str(int(puzzle.channels[i].readings[test])) if values[test] else "?"
			meter.queue_redraw()
	confirm.disabled = values[0] == 0 or values[1] == 0 or values[2] < 0
	if values[0] == 0 or values[1] == 0:
		readout.text = "Run both tests above the gauges. A question mark means untested."
	else:
		readout.text = "Choose a name on the left." if values[2] < 0 else "Selected: " + str(puzzle.channels[values[2]].name)

func _build_gate() -> void:
	var lamps := HBoxContainer.new()
	var switches := HBoxContainer.new()
	face.add_child(lamps)
	face.add_child(switches)
	var captions := ["Light and motor", "All power off", "Light only"]
	for i: int in 3:
		var lamp := label_at(lamps, "", 19, INK)
		lamp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		indicators.append(lamp)
		_key(switches, "%s\n%s" % [puzzle.rows[0].options[i], captions[i]], "Selector%d" % i, _switch.bind(i))
	_key(face, "", "Pad", _press_pad)

func _switch(position: int) -> void:
	if position == 1:
		missed.emit("That would cut the stair light. Mr. Bell is still on the stairs.")
	elif position == 0 and values[1] == 1:
		submitted.emit([values[0], values[1], position])
	elif position != values[0]:
		values = [position, -1, -1]
		_changed()
		if position == 0:
			missed.emit("The motor started without a thumb on the pad. The latch stayed shut.")

func _press_pad() -> void:
	if values[0] == 0:
		missed.emit(puzzle.rows[0].feedback)
		return
	values[1] = -1 if values[1] == 1 else 1
	_changed()

func _show_gate() -> void:
	var running: bool = values[0] == 0
	var held: bool = values[1] == 1
	var labels := ["Stair light\nON", "Motor\n" + ("RUNNING" if running else "OFF"), "Pad\n" + ("READY" if held else "FREE")]
	for i: int in 3:
		var lamp := indicators[i]
		var on := i == 0 or (i == 1 and running) or (i == 2 and held)
		lamp.text = labels[i]
		lamp.add_theme_color_override("font_color", RIGHT if on else MUTED)
		lamp.add_theme_stylebox_override("normal", box(Color("18352a") if on else DARK, RIGHT if on else EDGE))
		_highlight(keys[i], values[0] == i)
	keys[3].text = "Release thumb pad" if held else "Hold thumb pad"
	_highlight(keys[3], held)
	readout.text = "The motor is running." if running else "The motor is still. The stair light is on."
	if held:
		readout.text = "Your thumb stays on the pad while you work the switch."

func _build_queue() -> void:
	var carts := HBoxContainer.new()
	face.add_child(carts)
	for i: int in puzzle.carts.size():
		_key(carts, "", "Cart%d" % i, _queue_cart.bind(i))
	schedule = Control.new()
	schedule.custom_minimum_size.y = 142
	schedule.draw.connect(_draw_schedule)
	face.add_child(schedule)

func _queue_cart(index: int) -> void:
	var cart: Dictionary = puzzle.carts[index]
	if cart.has("locked"):
		response.text = cart.locked
		return
	if index in values:
		values.erase(index)
		values.append(-1)
	else:
		values[values.find(-1)] = index
	_changed()

func _show_queue() -> void:
	for i: int in keys.size():
		var cart: Dictionary = puzzle.carts[i]
		var place := values.find(i)
		keys[i].text = ("%d. " % (place + 1) if place >= 0 else "") + str(cart.name)
		keys[i].text += "\nOn the hour" if cart.has("locked") else "\n%d seconds" % cart.seconds
		_highlight(keys[i], place >= 0)
	confirm.disabled = -1 in values
	readout.text = "Queue the first cart." if values[0] < 0 else "Add the second cart or tap the first to remove it."
	if not confirm.disabled:
		var start := 0 if puzzle.carts[values[0]].opens else int(puzzle.carts[values[0]].seconds)
		readout.text = "Steve reaches the door at %d s. The ident starts at %d s." % [puzzle.walk, start]
	schedule.queue_redraw()

func _draw_schedule() -> void:
	var font := schedule.get_theme_font("font", "Label")
	var scale := (schedule.size.x - 20) / 60.0
	for n: int in range(0, 61, 10):
		var x := 10 + n * scale
		schedule.draw_line(Vector2(x, 23), Vector2(x, 135), EDGE, 1)
		schedule.draw_string(font, Vector2(x - 9, 17), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, MUTED)
	var cursor := 10.0
	for i: int in values:
		if i < 0:
			break
		var cart: Dictionary = puzzle.carts[i]
		var bar := Rect2(cursor, 32, cart.seconds * scale, 42)
		schedule.draw_rect(bar, GOLD if cart.opens else TEAL)
		schedule.draw_string(font, bar.position + Vector2(0, 28), cart.name, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, 17, DARK)
		cursor = bar.end.x
	var arrival: float = 10 + puzzle.walk * scale
	schedule.draw_line(Vector2(10, 110), Vector2(arrival, 110), INK, 4)
	schedule.draw_line(Vector2(arrival, 28), Vector2(arrival, 122), INK, 2)
	schedule.draw_circle(Vector2(arrival, 110), 6, INK)
	schedule.draw_string(font, Vector2(arrival + 14, 116), "At the door · %d s" % puzzle.walk, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, INK)

func _build_clocks() -> void:
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 14)
	face.add_child(cards)
	for i: int in puzzle.slips.size():
		var slip: Dictionary = puzzle.slips[i]
		var frame := PanelContainer.new()
		frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		frame.add_theme_stylebox_override("panel", box(Color("132d34"), EDGE, 1, 6, 12))
		cards.add_child(frame)
		var card := column(frame, 0)
		label_at(card, slip.name, 20, GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var dial := label_at(card, "", 24, INK)
		dial.custom_minimum_size.y = 168
		dial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dial.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		dial.draw.connect(_draw_clock.bind(dial, i))
		indicators.append(dial)
		var turn := HBoxContainer.new()
		card.add_child(turn)
		_key(turn, "− 1", "Back%d" % i, _turn_clock.bind(i, -1)).accessibility_name = "%s, one minute back" % slip.name
		_key(turn, "+ 1", "Forward%d" % i, _turn_clock.bind(i, 1)).accessibility_name = "%s, one minute forward" % slip.name
		label_at(card, slip.clock, 17, INK)
		var witness := label_at(card, slip.witness, 17, MUTED)
		witness.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_key(card, "Choose " + slip.name, "Select%d" % i, _select_errand.bind(i))

func _turn_clock(index: int, minutes: int) -> void:
	values[index] = clampi(int(values[index]) + minutes, 0, 59)
	_changed()

func _select_errand(index: int) -> void:
	values[-1] = index
	_changed()

func _clock_time(index: int) -> String:
	return "%02d:%02d" % [int(puzzle.hour), int(values[index])]

func _draw_clock(dial: Label, index: int) -> void:
	const RADIUS := 62.0
	var center := Vector2(dial.size.x * .5, RADIUS + 4)
	dial.draw_circle(center, RADIUS, PAPER, true, -1, true)
	dial.draw_arc(center, RADIUS, 0, TAU, 72, GOLD, 3, true)
	for hour: int in 12:
		var way := Vector2.UP.rotated(TAU * hour / 12)
		dial.draw_line(center + way * (RADIUS - 12), center + way * (RADIUS - 5), PAPER_INK, 2 if hour % 3 else 4, true)
	var minute := float(values[index])
	dial.draw_line(center, center + Vector2.UP.rotated(TAU * (puzzle.hour + minute / 60) / 12) * 32, PAPER_INK, 6, true)
	dial.draw_line(center, center + Vector2.UP.rotated(TAU * minute / 60) * 48, Color("9a3f2f"), 3, true)
	dial.draw_circle(center, 5, PAPER_INK, true, -1, true)

func _show_clocks() -> void:
	var errand: int = values[-1]
	for i: int in puzzle.slips.size():
		indicators[i].text = _clock_time(i)
		indicators[i].queue_redraw()
		_highlight(keys[i * 3 + 2], errand == i)
	confirm.disabled = errand < 0
	readout.text = "Choose an errand under its clock." if errand < 0 \
		else "%s at %s by the radio." % [puzzle.slips[errand].name, _clock_time(errand)]

func _build_melody() -> void:
	var sheet := HBoxContainer.new()
	sheet.add_theme_constant_override("separation", 12)
	face.add_child(sheet)
	var pads := column(sheet, 170)
	for i: int in puzzle.strokes.size():
		_key(pads, puzzle.strokes[i].name, "Stroke%d" % i, _sing.bind(i))
	page = Control.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.draw.connect(_draw_page)
	sheet.add_child(page)
	_key(pads, "Erase last", "Erase", _erase)

func _sing(stroke: int) -> void:
	if puzzle.strokes[stroke].has("sound"):
		note_played.emit(puzzle.strokes[stroke])
	var next := values.find(-1)
	if next < 0:
		response.text = "The page is full. Erase the last note to change it."
		return
	values[next] = stroke
	_changed()

func _erase() -> void:
	var next := values.find(-1)
	var last := (values.size() if next < 0 else next) - 1
	if last >= 0:
		values[last] = -1
		_changed()

## Every note sits level with its own button, the way Helen drew the pitch by height.
func _draw_page() -> void:
	const PENCIL := Color("3b3a36")
	const RULE := Color("b3a985")
	var font := page.get_theme_font("font", "Label")
	var step := page.size.x / values.size()
	var phrase := int(puzzle.phrase)
	var foot := keys[-1].position.y + keys[-1].size.y * .5 + 6
	page.draw_rect(Rect2(Vector2.ZERO, page.size), PAPER)
	for i: int in puzzle.strokes.size():
		var y := keys[i].position.y + keys[i].size.y * .5
		page.draw_line(Vector2(8, y), Vector2(page.size.x - 8, y), Color(RULE, .5), 1)
	page.draw_dashed_line(Vector2(step * phrase, 8), Vector2(step * phrase, page.size.y - 8), RULE, 2, 8)
	page.draw_string(font, Vector2(12, foot), "Wick’s phrase", HORIZONTAL_ALIGNMENT_LEFT, step * phrase - 20, 17, PENCIL)
	page.draw_string(font, Vector2(step * phrase + 12, foot), "What comes next", HORIZONTAL_ALIGNMENT_LEFT, step * (values.size() - phrase) - 20, 17, PENCIL)
	var next := values.find(-1)
	if next >= 0:
		page.draw_rect(Rect2(next * step + 5, 6, step - 10, keys[-1].position.y - 12), Color(GOLD, .4))
	var joined := Vector2.INF
	for i: int in values.size():
		if int(values[i]) < 0:
			break
		if i == phrase:
			joined = Vector2.INF
		var pad := keys[int(values[i])]
		var from := Vector2(i * step + 12, pad.position.y + pad.size.y * .5)
		var to := Vector2((i + 1) * step - 12, from.y)
		if not puzzle.strokes[int(values[i])].has("sound"):
			page.draw_dashed_line(from, to, PENCIL, 2, 6)
			joined = Vector2.INF
			continue
		if joined != Vector2.INF:
			page.draw_line(joined, from, PENCIL, 7, true)
		page.draw_line(from, to, PENCIL, 7, true)
		joined = to

func _show_melody() -> void:
	var left := values.count(-1)
	confirm.disabled = left > 0
	readout.text = "%d left to draw. Each note plays as you tap it." % left if left else "The page is full. Wick is listening."
	page.queue_redraw()
