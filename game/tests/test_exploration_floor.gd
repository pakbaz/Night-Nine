extends SceneTree

const FLOOR := preload("res://render/illustrated/exploration_floor.gd")
var checks := 0
var errors: Array[String] = []

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		errors.append(description)
		push_error(description)

## Every lead that must be finished before this one can start.
func requires_closure(scene: Dictionary, task: Dictionary) -> Array:
	var by_id := {}
	for item: Dictionary in scene.tasks:
		by_id[item.id] = item
	var done: Array = []
	var waiting: Array = task.get("requires",[]).duplicate()
	while not waiting.is_empty():
		var id: String = waiting.pop_back()
		if id in done:
			continue
		done.append(id)
		if by_id.has(id):
			waiting.append_array(by_id[id].get("requires",[]))
	return done

func _initialize() -> void:
	var state := NightCampaign.new()
	var rooms: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/illustrated-floor.json"))
	var landmarks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/illustrated-landmarks.json"))
	var illustrated: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/illustrated-campaign.json"))
	var scenes := {}
	for s: Dictionary in state.content.scenes:
		scenes[s.id] = s
		if illustrated.has(s.id):
			var expected := {}
			for task: Dictionary in s.tasks:
				expected[task.id] = true
			var authored := {}
			for task_id: String in landmarks.get(s.id,{}):
				authored[task_id] = true
			check(authored==expected,s.id+" has exactly one painted hotspot per task")
	for id: String in rooms:
		var layout: Dictionary = rooms[id]
		var stage := FLOOR.new()
		stage.configure_navigation(layout)
		check(stage.depth[0]<stage.depth[2] and stage.depth[1]<stage.depth[3],id+" valid perspective")
		var scene: Dictionary = scenes[id]
		var expected_approaches := {}
		for task: Dictionary in scene.tasks:
			expected_approaches[str(task.id).get_slice(".",1)] = true
		var authored_approaches := {}
		for key: String in layout.approach:
			authored_approaches[key] = true
		check(authored_approaches==expected_approaches,id+" has exactly one approach per task")
		for role: String in scene.actors:
			check(layout.spawn.has(role),id+" spawn for "+role)
		for role: String in layout.spawn:
			check(role in scene.actors,id+" registered investigator "+role)
			var start := stage.point(layout.spawn[role])
			for task: Dictionary in scene.tasks:
				var key: String = str(task.id).get_slice(".",1)
				# Each lead is walked with the doors and people the story has set by then.
				stage.update_solids(requires_closure(scene,task))
				check(stage.on_floor(start),id+" safe spawn for "+role+" before "+key)
				check(layout.approach.has(key),task.id+" staged approach")
				if not layout.approach.has(key):
					continue
				var end := stage.point(layout.approach[key])
				check(stage.on_floor(end),task.id+" approach lies inside the walkable painting")
				var route := stage.path_to(start,end)
				check(not route.is_empty(),task.id+" reachable by "+role)
				var last := start
				for next: Vector2 in route:
					check(stage.clear_segment(last,next),task.id+" route inside painted floor")
					last = next
				if not route.is_empty():
					check(last.distance_to(end)<.1,task.id+" reaches the marked object")
				if layout.has("landmarks"):
					check(layout.landmarks.get(key,[]).size()==4,task.id+" has a wide painting hitbox")
		stage.free()
	var bent := FLOOR.new()
	bent.polygon = PackedVector2Array([Vector2(0,0),Vector2(150,0),Vector2(150,35),Vector2(35,35),Vector2(35,150),Vector2(0,150)])
	check(not bent.clear_segment(Vector2(130,20),Vector2(20,130)),"Avoid a concave corner")
	check(bent.path_to(Vector2(130,20),Vector2(20,130)).size()>1,"Route around the occluding corner")
	check(bent.path_to(Vector2(20,20),Vector2(110,110)).is_empty(),"Ignore clicks on scenery")
	bent.free()
	var legacy := state.data.duplicate(true)
	legacy.erase("walk_positions")
	check(state.restore(legacy) and state.data.walk_positions.is_empty(),"Read an existing save without foot positions")
	var corrupt := state.data.duplicate(true)
	corrupt.walk_positions = {"archivist":[1.5,.4,false]}
	check(not state.validate(corrupt).is_empty(),"Reject an offscreen saved position")
	corrupt.walk_positions = {"archivist":[.5,.4,false,"upside-down"]}
	check(not state.validate(corrupt).is_empty(),"Reject an unknown saved facing")
	check(FLOOR.present("c1_flat.in.04", "c1_flat.sunday.06", "c1_flat.control.02", ["c1_flat.in.04"]),
		"Nora is present after her entrance before leaving to feed the otters")
	check(not FLOOR.present("c1_flat.in.04", "c1_flat.sunday.06", "c1_flat.control.02", ["c1_flat.in.04", "c1_flat.sunday.06"]),
		"Nora leaves the flat while feeding the otters")
	check(FLOOR.present("c1_flat.in.04", "c1_flat.sunday.06", "c1_flat.control.02", ["c1_flat.in.04", "c1_flat.sunday.06", "c1_flat.control.02"]),
		"Nora returns to the flat once the morning comparison tape check completes")
	print("Floor checks: ",checks,"; authored rooms: ",rooms.size(),"; failures: ",errors.size())
	quit(0 if errors.is_empty() else 1)
