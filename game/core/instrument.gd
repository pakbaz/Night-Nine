extends RefCounted
## Instrument controls are saved as integers. A pin, cart or note not yet placed is -1.

static func initial(puzzle: Dictionary) -> Array:
	var values: Array = []
	values.resize(puzzle.solution.size())
	values.fill(0 if puzzle.mode == "patch" else -1)
	match puzzle.mode:
		"calendar":
			values[0] = 7
		"gate":
			values[0] = 0
		"meter":
			values[0] = 0
			values[1] = 0
		"clocks":
			for i: int in puzzle.slips.size():
				values[i] = int(puzzle.slips[i].printed)
	return values

static func valid(puzzle: Dictionary, values: Variant) -> bool:
	if not values is Array or values.size() != puzzle.solution.size():
		return false
	for n: Variant in values:
		if typeof(n) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(n) or n != int(n) or n < -1:
			return false
	match puzzle.mode:
		"trace":
			return (values[0] == -1 and values[1] == -1 and values[2] == -1) or (
				values[0] >= 0 and values[0] < puzzle.tracks.size()
				and values[1] >= 0 and values[1] < puzzle.ticks.size()
				and (values[2] == -1 or (values[2] > values[1] and values[2] < puzzle.ticks.size())))
		"calendar":
			return values[0] >= 2 and values[0] <= 14 and values[1] < puzzle.dates.size()
		"gate":
			return (values[0] == 0 or values[0] == 2) and (
				(values[1] == -1 and values[2] == -1)
				or (values[0] == 2 and values[1] == 1 and values[2] <= 0))
		"queue":
			for cart: int in values:
				if cart >= puzzle.carts.size() or (cart >= 0 and puzzle.carts[cart].has("locked")):
					return false
			return values[1] == -1 or (values[0] >= 0 and values[0] != values[1])
		"meter":
			return values[0] >= 0 and values[0] <= 1 and values[1] >= 0 and values[1] <= 1 \
				and values[2] < puzzle.channels.size()
		"patch":
			for turns: int in values:
				if turns < 0 or turns > 3:
					return false
			return true
		"clocks":
			for i: int in puzzle.slips.size():
				if values[i] < 0 or values[i] > 59:
					return false
			return values[-1] < puzzle.slips.size()
		"melody":
			for i: int in values.size():
				if values[i] >= puzzle.strokes.size() or (i > 0 and values[i] >= 0 and values[i - 1] < 0):
					return false
			return true
	return false

## Each connector has exactly two ports. Follow the actual connections rather
## than comparing tile angles: unused pieces can face any direction.
static func route(puzzle: Dictionary, turns: Array) -> Dictionary:
	var width: int = puzzle.grid[0].size()
	var height: int = puzzle.grid.size()
	var ports: Array[Vector2i] = []
	var sources: Array[int] = []
	var outputs: Array[int] = []
	var crossed := false
	for row: Array in puzzle.grid:
		outputs.append(-1)
		for tile: String in row:
			var angle := int(turns[ports.size()])
			ports.append(Vector2i(("NESW".find(tile[0]) + angle) % 4, ("NESW".find(tile[1]) + angle) % 4))
			sources.append(-1)
	for source: int in height:
		if puzzle.inputs[source].is_empty():
			continue
		var at := Vector2i(0, source)
		var entry := 3
		while at.x >= 0 and at.x < width and at.y >= 0 and at.y < height:
			var cell := at.y * width + at.x
			var pipe := ports[cell]
			if entry != pipe.x and entry != pipe.y:
				break
			if sources[cell] != -1:
				crossed = true
				break
			sources[cell] = source
			var exit := pipe.y if entry == pipe.x else pipe.x
			at += [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT][exit]
			entry = (exit + 2) % 4
		if at.x == width:
			outputs[at.y] = source
	return {"ports": ports, "sources": sources, "outputs": outputs, "crossed": crossed}

static func assess(puzzle: Dictionary, values: Array) -> Dictionary:
	if not valid(puzzle, values):
		return {"reason": "Check the controls before trying again."}
	var right := 0
	var total := values.size()
	var reason := ""
	if puzzle.mode == "patch":
		var path := route(puzzle, values)
		total = path.outputs.size()
		for i: int in total:
			var actual: int = path.outputs[i]
			if actual == int(puzzle.links[i]):
				right += 1
			elif actual >= 0:
				reason = "%s reaches %s. Check which lines must stay clear." % [puzzle.inputs[actual], puzzle.outputs[i]]
		if path.crossed:
			reason = "Two inputs run into each other. Keep their paths separate."
			right = 0
		elif right < total and reason.is_empty():
			reason = "The line stops short. Follow it from the left and turn the piece at the break."
	elif puzzle.mode == "clocks":
		# Only the errand that is run has to be on radio time.
		var errand := int(values[-1])
		total = 2
		if errand < 0:
			reason = "Choose an errand first."
		else:
			var on_time := int(values[errand]) == int(puzzle.solution[errand])
			var chosen := errand == int(puzzle.solution[-1])
			right = int(on_time) + int(chosen)
			if not on_time:
				reason = puzzle.feedback
			elif not chosen:
				reason = puzzle.slips[errand].miss
	else:
		for i: int in total:
			if int(values[i]) == int(puzzle.solution[i]):
				right += 1
		if right < total:
			match puzzle.mode:
				"trace":
					reason = puzzle.feedback
					if values[0] >= 0 and values[0] != puzzle.solution[0]:
						reason = puzzle.tracks[int(values[0])].miss
				"calendar":
					reason = "The rings miss a reel or add an extra night. Try a different gap." if values[0] != puzzle.solution[0] \
						else "The spacing fits. Pick the first ring after the last reel."
				"gate":
					reason = puzzle.rows[0 if values[0] == 0 else 1].feedback
				"queue":
					reason = "The ident ends before Steve reaches the door. Give him time to walk first."
				"meter":
					reason = "Run both tests and choose a channel."
					if values[2] >= 0 and values[2] != puzzle.solution[2]:
						reason = puzzle.channels[int(values[2])].miss
				"melody":
					var slip := 0
					while int(values[slip]) == int(puzzle.solution[slip]):
						slip += 1
					reason = puzzle.feedback[0 if slip < puzzle.phrase else 1]
	return {"right": right, "total": total, "reason": reason}
