extends Node2D
## Feet, paths and perspective are measured on the painted 1600 × 900 stage.
signal arrived(task_id: String)

const ART := Vector2(1600.0,900.0)
const WALK := "res://assets/illustrated/campaign/walk/"
const CONTACT_SHADOW := preload("contact_shadow.gdshader")
const IDLE_FRAME := 2
const DEPTH_TRAVEL := Vector2(1.0,.62)
const STEP_LENGTH := .43
const CRUISE_SPEED := .77
const START_SECONDS := .12
# Match the new passing poses to the exposure of each original contact pose.
const PASSING_TINT := {
	"steve": Color(.92,.89,.86), "stephen": Color(.91,.91,.93),
	"nora": Color(.86,.85,.86), "pell": Color(.92,.92,.93)
}
const GROUND := preload("ground_navigation.gd")
const SOCIAL := preload("social_direction.gd")
var navigation := GROUND.new()
var blockers: Array = []
var solids: Array = []
var story: Array = []
var navigation_key := -1
var obstacle_revision := 0
var room_id := ""
var performance_action := ""
var speaking_partner := ""
var authored_marks := {}
var desired_foot := Vector2.ZERO
var polygon := PackedVector2Array()
var depth: Array
var approach: Dictionary
var listen_tasks: Array
var object_marks := {}
var bodies := {}
var cast: Node2D
var playable: Array
var active_actor := ""
var route := PackedVector2Array()
var pending := ""
var phase := 0.0
var stride_speed := 0.0
var route_key := -1
var pose_time := 0.0
var marker: Node2D
var marker_alpha := 0.0
var keyboard_walking := false
var wide: Sprite2D
var occluders: Array[Polygon2D] = []
var steps: AudioStreamPlayer2D
var footfalls: Array[AudioStream] = []
## Feet of people drawn in the room who are not one of the walking bodies.
var company := PackedVector2Array()
static var shadow_material: ShaderMaterial
static var shadow_texture: ImageTexture

static func contact_shadow(parent: Node2D) -> Sprite2D:
	# A placeholder has no drawable pixels on the Compatibility renderer.
	if not shadow_texture:
		var pixel := Image.create(1,1,false,Image.FORMAT_RGBA8)
		pixel.fill(Color.WHITE)
		shadow_texture = ImageTexture.create_from_image(pixel)
		shadow_material = ShaderMaterial.new()
		shadow_material.shader = CONTACT_SHADOW
	var shadow := Sprite2D.new()
	shadow.texture = shadow_texture
	shadow.material = shadow_material
	shadow.show_behind_parent = true
	parent.add_child(shadow)
	return shadow

func configure(room: Dictionary, roles: Array, plate: Texture2D, wide_file: String, tint: Color) -> void:
	configure_navigation(room)
	approach = room.approach
	listen_tasks = room.get("listen",[])
	var surface: String = room.get("surface", "timber")
	for side: int in 2:
		var foot_file := "res://assets/audio/steps/%s-%d.wav" % [surface, side]
		if ResourceLoader.exists(foot_file):
			footfalls.append(load(foot_file))
	steps = AudioStreamPlayer2D.new()
	steps.max_distance = 3600
	steps.attenuation = .4
	add_child(steps)
	if ResourceLoader.exists(wide_file):
		wide = Sprite2D.new()
		wide.centered = false
		wide.texture = load(wide_file)
		wide.scale = ART / wide.texture.get_size()
		add_child(wide)
		plate = wide.texture
	cast = Node2D.new()
	cast.y_sort_enabled = true
	marker = Node2D.new()
	add_child(marker)
	marker.draw.connect(draw_marker)
	add_child(cast)
	playable = roles.duplicate()
	var marks: Dictionary = room.spawn.duplicate()
	marks.merge(room.get("residents",{}))
	authored_marks = marks
	for id: String in marks:
		var path := WALK + id + ".webp"
		# On the first morning Iris is posing as Nora. Use Nora's stride for the entrance.
		if room_id == "c1_flat" and id == "iris":
			path = WALK + "nora.webp"
		var idle_file := WALK + id + "-idle.webp"
		var pose_prefix := id
		# In the Gallery Iris has dropped Nora's navy fleece for her own olive-russet jacket.
		if room_id == "c9_gallery" and id == "iris":
			path = ""
			idle_file = WALK + "iris_gallery-idle.webp"
			pose_prefix = "iris_gallery"
		var has_sheet := not path.is_empty() and ResourceLoader.exists(path)
		if not has_sheet and not ResourceLoader.exists(idle_file):
			continue
		var body := Node2D.new()
		body.name = id
		body.position = point(marks[id])
		cast.add_child(body)
		var shadow := contact_shadow(body)
		var sprite := Sprite2D.new()
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		# The packer registers the soles on row 509 of a 512 pixel cell.
		sprite.offset.y = 3.0
		var sheet: Texture2D = load(path) if has_sheet else null
		var idle: Texture2D = load(idle_file) if ResourceLoader.exists(idle_file) else null
		sprite.modulate = Color.WHITE.lerp(tint,.11)
		body.add_child(sprite)
		var poses := {}
		for kind: String in ["reach","listen","read","kneel","operate","greet","talk","toward","away"]:
			var pose_file := WALK + pose_prefix + "-" + kind + ".webp"
			if ResourceLoader.exists(pose_file):
				poses[kind] = load(pose_file)
		bodies[id] = {"body":body,"sprite":sprite,"shadow":shadow,"sheet":sheet,"idle":idle,"poses":poses,
			"walk_role":path.get_file().get_basename(),
			# A mark may name the way someone faces: [x, y, true] looks screen-left.
			"left":marks[id].size() > 2 and bool(marks[id][2]),"facing":"side"}
		draw_body(id,false)
	for layer: Dictionary in room.get("occluders",[]):
		var occluder := Polygon2D.new()
		occluder.position.y = float(layer.behind_y)*ART.y
		var outlines := points(layer.polygon)
		var local := PackedVector2Array()
		var uv := PackedVector2Array()
		for corner: Vector2 in outlines:
			local.append(corner-occluder.position)
			uv.append(corner / ART * plate.get_size())
		occluder.polygon = local
		occluder.uv = uv
		occluder.texture = plate
		cast.add_child(occluder)
		occluders.append(occluder)

	repair_positions({})

## Paint a story layer over every occluder so a person painted into the room stays whole
## where the prop is drawn again in front of walkers.
func cover_occluders(texture: Texture2D) -> Array[Polygon2D]:
	var covers: Array[Polygon2D] = []
	for occluder: Polygon2D in occluders:
		var cover := Polygon2D.new()
		cover.polygon = occluder.polygon
		var uv := PackedVector2Array()
		for corner: Vector2 in occluder.polygon:
			uv.append((corner + occluder.position) / ART * texture.get_size())
		cover.uv = uv
		cover.texture = texture
		occluder.add_child(cover)
		covers.append(cover)
	return covers

func point(pair: Array) -> Vector2:
	return Vector2(pair[0],pair[1])*ART

func points(pairs: Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for pair: Array in pairs:
		result.append(point(pair))
	return result

func select_actor(id: String) -> void:
	if id != active_actor:
		cancel()
		active_actor = id
		navigation_key = -1

func has_actor() -> bool:
	return bodies.has(active_actor)

func body_at(screen: Vector2, figures: Dictionary = {}) -> String:
	# Match the floor's y-sort, including the furniture in front of a person.
	var ordered := cast.get_children()
	ordered.sort_custom(func(a: Node2D, b: Node2D):
		return a.position.y > b.position.y if a.position.y != b.position.y else a.get_index() > b.get_index())
	for node: Node2D in ordered:
		if not node.is_visible_in_tree():
			continue
		if node is Polygon2D and Geometry2D.is_point_in_polygon(node.to_local(screen),node.polygon):
			return ""
		var id := str(node.name)
		var sprite: Sprite2D = figures.get(id)
		if bodies.has(id):
			sprite = bodies[id].sprite
		if sprite and sprite.is_pixel_opaque(sprite.to_local(screen)):
			return id
	return ""

func configure_navigation(room: Dictionary) -> void:
	polygon = points(room.polygon)
	depth = room.depth
	blockers = room.get("blockers",[])
	update_solids([])

func update_solids(completed: Array) -> void:
	obstacle_revision += 1
	solids.clear()
	for item: Dictionary in blockers:
		# A doorway the story has opened is painted open by a story layer and can be crossed.
		var open: bool=item.has("opens_after") and item.opens_after in completed
		# A person a story layer paints in only takes up floor once the story puts them there.
		var absent: bool=item.has("after") and item.after not in completed
		if not open and not absent:
			solids.append(points(item.polygon))
	navigation_key = -1

## A person appears once a lead is done, or once every lead in a list is done.
static func revealed(requirement: Variant, completed: Array) -> bool:
	if requirement is Array:
		return requirement.all(func(lead: Variant): return lead in completed)
	return str(requirement).is_empty() or str(requirement) in completed

## A person who leaves mid-scene is gone once that lead or line is reached, unless a return mark brings them back.
static func departed(requirement: Variant, reached: Array) -> bool:
	return not str(requirement).is_empty() and revealed(requirement, reached)

static func present(reveal_req: Variant, leave_req: Variant, return_req: Variant, reached: Array) -> bool:
	if not revealed(reveal_req, reached):
		return false
	if departed(leave_req, reached):
		return not str(return_req).is_empty() and revealed(return_req, reached)
	return true

## Arrivals, departures, and returns may also wait for a line, so they read `reached`; doors only open on finished leads.
func set_story(completed: Array, reveal_after: Dictionary, reached: Array = [], leave_after: Dictionary = {}, return_after: Dictionary = {}, visitors := PackedVector2Array()) -> void:
	var changed := story!=completed
	if changed:
		story=completed.duplicate()
		update_solids(story)
	if company != visitors:
		company = visitors
		changed = true
	for id: String in bodies:
		var show_person: bool = present(reveal_after.get(id,""), leave_after.get(id,""), return_after.get(id,""), completed + reached)
		if bodies[id].body.visible!=show_person:
			bodies[id].body.visible = show_person
			changed=true
	if changed:
		repair_positions({})

func sync_navigation() -> bool:
	var neighbours := PackedVector2Array()
	for id: String in bodies:
		if id!=active_actor and bodies[id].body.visible:
			neighbours.append(bodies[id].body.position)
	neighbours.append_array(company)
	var key := hash([active_actor,neighbours,obstacle_revision])
	if key==navigation_key and navigation.mesh!=null:
		return false
	navigation.bake(polygon,depth,solids,neighbours,has_actor())
	navigation_key=key
	return true

func repair_positions(saved: Dictionary) -> void:
	var occupied := company.duplicate()
	var placement_order: Array[String] = []
	for id: String in bodies:
		if id not in playable:
			placement_order.append(id)
	for id: String in playable:
		if bodies.has(id):
			placement_order.append(id)
	for id: String in placement_order:
		var body: Node2D = bodies[id].body
		var saved_foot: Array = saved.get(id,[])
		var target := point(saved_foot) if saved_foot.size()>=3 else body.position
		if id not in playable:
			target=point(authored_marks[id])
		navigation.bake(polygon,depth,solids,occupied,id in playable)
		var settled := navigation.closest(target)
		if saved_foot.size()>=3:
			var anchor := navigation.closest(point(authored_marks[id]))
			if anchor.is_finite() and settled.is_finite() and navigation.path(anchor,settled).is_empty():
				settled=anchor
			bodies[id].left = saved_foot[2]
			bodies[id].facing = saved_foot[3] if saved_foot.size()==4 else "side"
		if settled.is_finite():
			body.position=settled
		if body.visible:
			occupied.append(body.position)
		draw_body(id,false)
	navigation_key=-1

func cancel() -> void:
	route.clear()
	pending = ""
	performance_action = ""
	speaking_partner = ""
	pose_time = 0.0
	keyboard_walking = false
	stride_speed = 0.0
	marker_alpha = 0.0
	marker.hide()
	if has_actor():
		draw_body(active_actor,false)

func height_at(at: Vector2) -> float:
	var t := clampf(inverse_lerp(depth[0],depth[2],at.y/ART.y),0.0,1.0)
	return lerpf(depth[1],depth[3],t)*ART.y

func draw_body(id: String, walking: bool, pose: String = "") -> void:
	var person: Dictionary = bodies[id]
	var sprite: Sprite2D = person.sprite
	var height := height_at(person.body.position)
	var poses: Dictionary = person.poses
	var still: Texture2D = poses.get(pose)
	if not still and pose in ["operate","kneel"]:
		still=poses.get("reach")
	var strip: Texture2D = poses.get(person.facing)
	var columns := 1
	var rows := 1
	var cell := 0
	if strip and pose.is_empty() and person.facing!="side":
		sprite.texture=strip
		columns=4
		cell=int(phase*.5)%4 if walking else 1
	elif not walking and (still or person.idle):
		sprite.texture=still if still else person.idle
	else:
		sprite.texture=person.sheet
		columns=4
		rows=2
		cell=int(phase)%8 if walking else IDLE_FRAME
	sprite.hframes=columns
	sprite.vframes=rows
	sprite.frame=cell
	var passing := rows == 2 and (cell in [2,3] if person.walk_role == "nora" else cell >= 6)
	sprite.self_modulate = PASSING_TINT.get(person.walk_role,Color.WHITE) if passing else Color.WHITE
	var cell_height := float(sprite.texture.get_height())/rows
	sprite.scale=Vector2.ONE*height/cell_height
	sprite.flip_h=person.left and not (strip and pose.is_empty() and person.facing!="side")
	sprite.position=Vector2(0,-height*.5)
	# The supporting shoe travels back under the hip between heel strikes.
	var stance := 0.0
	if walking and rows == 2:
		stance = [0.0,.075,-.02,-.115][cell % 4]
	person.shadow.scale = Vector2(.53 if walking and rows == 2 and cell % 4 == 0 else .37,.066)*height
	person.shadow.position = Vector2(-stance if person.left else stance,-.007)*height

func on_floor(at: Vector2) -> bool:
	sync_navigation()
	return navigation.contains(at)

func clear_segment(a: Vector2, b: Vector2) -> bool:
	sync_navigation()
	return navigation.clear(a,b)

func path_to(start: Vector2, finish: Vector2) -> PackedVector2Array:
	sync_navigation()
	return navigation.path(start,finish)

func start_path(next: PackedVector2Array, task: String, partner: String = "") -> bool:
	if next.is_empty():
		return false
	if route.is_empty() and not keyboard_walking:
		phase=0.0
		stride_speed=0.0
	route=next
	route_key=navigation_key
	keyboard_walking=false
	desired_foot=next[-1]
	pose_time=0.0
	performance_action=""
	speaking_partner=partner
	pending=task
	marker.position=desired_foot
	marker_alpha=1.0
	marker.modulate.a=1.0
	marker.show()
	marker.queue_redraw()
	return true

func walk_to(at: Vector2, task: String = "") -> bool:
	if not has_actor() or not bodies[active_actor].body.visible:
		return false
	sync_navigation()
	var distance := clampf(height_at(at)*.19,24.0,75.0)
	return start_path(navigation.nearby_path(bodies[active_actor].body.position,at,distance),task)

func approach_task(id: String) -> bool:
	var partner := SOCIAL.task_partner(room_id,id,active_actor)
	if bodies.has(partner) and bodies[partner].body.visible:
		return walk_to_person(partner,id)
	var target: Array = approach.get(id.get_slice(".",1),[])
	return target.size()==2 and walk_to(point(target),id)

func walk_to_person(id: String, task: String) -> bool:
	if not has_actor() or not bodies.has(id) or id==active_actor or not bodies[id].body.visible:
		return false
	sync_navigation()
	var foot: Vector2 = bodies[id].body.position
	var from: Vector2 = bodies[active_actor].body.position
	var spacing := clampf(height_at(foot)*.45,50.0,220.0)
	var best := PackedVector2Array()
	var least := INF
	for factor: float in [1.0,.82,1.22]:
		for side: int in 12:
			var offset := Vector2.from_angle(side*TAU/12.0)*Vector2(1.0,.52)*spacing*factor
			var landing := foot+offset
			var sightline := PackedVector2Array([landing,foot])
			if not Geometry2D.clip_polyline_with_polygon(sightline,polygon).is_empty():
				continue
			var candidate := navigation.path(from,landing)
			if candidate.is_empty():
				continue
			# Favour side-by-side staging and avoid speaking through a solid prop.
			var blocked := false
			for solid: PackedVector2Array in solids:
				if not Geometry2D.intersect_polyline_with_polygon(sightline,solid).is_empty():
					blocked=true
					break
			if blocked:
				continue
			var cost := absf(offset.normalized().y)*spacing*.70 + absf(1.0-factor)*spacing*1.6
			var last := from
			for step_: Vector2 in candidate:
				cost+=last.distance_to(step_)
				last=step_
			if cost<least:
				best=candidate
				least=cost
	return start_path(best,task,id)

func finish_person_now(id: String, task: String) -> bool:
	if not walk_to_person(id,task):
		return false
	finish_route(task)
	return true

func finish_now(id: String) -> bool:
	if not approach_task(id):
		return false
	finish_route(id)
	return true

func finish_route(id: String) -> void:
	var partner := speaking_partner
	var landing := route[-1]
	cancel()
	bodies[active_actor].body.position=landing
	speaking_partner=partner
	gaze_at_task(id)
	draw_body(active_actor,false)

func face_toward(id: String, art_point: Vector2) -> void:
	if not bodies.has(id):
		return
	var person: Dictionary = bodies[id]
	var offset: Vector2 = art_point-person.body.position
	if absf(offset.x)>4.0:
		person.left=offset.x<0.0
	person.facing="side"
	draw_body(id,false)

func gaze_at_task(id: String) -> void:
	if not has_actor():
		return
	if bodies.has(speaking_partner) and bodies[speaking_partner].body.visible:
		face_toward(active_actor,bodies[speaking_partner].body.position)
		face_toward(speaking_partner,bodies[active_actor].body.position)
	elif object_marks.has(id.get_slice(".",1)):
		face_toward(active_actor,point(object_marks[id.get_slice(".",1)]))

func face_motion(person: Dictionary, motion: Vector2) -> void:
	if motion.length_squared()<.0001:
		return
	var ratio := absf(motion.y)*1.9/maxf(absf(motion.x),.001)
	var threshold := .96 if person.facing!="side" else 1.35
	var requested := ("toward" if motion.y>0 else "away") if ratio>threshold else "side"
	person.facing = requested if person.poses.has(requested) else "side"
	if absf(motion.x)>.002:
		person.left = motion.x<0.0

func draw_marker() -> void:
	var oval := PackedVector2Array()
	for i: int in 31:
		var a := TAU * i / 30.0
		oval.append(Vector2(cos(a)*11.0,sin(a)*4.0))
	marker.draw_polyline(oval,Color(.93,.82,.58,.69),1.7,true)

func step(delta: float, direction: Vector2) -> void:
	if not has_actor():
		return
	var person: Dictionary = bodies[active_actor]
	var changed := sync_navigation()
	if changed and not navigation.contains(person.body.position):
		repair_positions({})
		sync_navigation()
	if route_key != navigation_key and not route.is_empty():
		route_key = navigation_key
		if not speaking_partner.is_empty():
			if not walk_to_person(speaking_partner,pending):
				cancel()
		else:
			route=navigation.nearby_path(person.body.position,desired_foot,clampf(height_at(desired_foot)*.19,24.0,75.0))
			if route.is_empty():
				cancel()
			else:
				marker.position = route[-1]
	if pose_time>0.0 and direction==Vector2.ZERO:
		pose_time = maxf(0.0,pose_time-delta)
		if pose_time==0.0:
			var completed := pending
			performance_action=""
			pending = ""
			draw_body(active_actor,false)
			arrived.emit(completed)
		return
	var body: Node2D = person.body
	var height := height_at(body.position)
	var speed := height*CRUISE_SPEED
	if direction!=Vector2.ZERO:
		route.clear()
		pending = ""
		speaking_partner = ""
		performance_action = ""
		pose_time = 0.0
		keyboard_walking = true
		marker.hide()
		var motion := direction.normalized()*DEPTH_TRAVEL*speed*delta
		route = navigation.slide(body.position,motion)
		route_key = navigation_key
		stride_speed = 1.0
		if route.is_empty():
			draw_body(active_actor,false)
	elif keyboard_walking:
		keyboard_walking = false
		draw_body(active_actor,false)
	if route.is_empty():
		return
	if not keyboard_walking:
		stride_speed = move_toward(stride_speed,1.0,delta/START_SECONDS)
		speed *= lerpf(.35,1.0,stride_speed)
	var time_left := delta
	var travelled := 0.0
	var heading := Vector2.ZERO
	while time_left > 0 and not route.is_empty():
		var movement := route[0]-body.position
		# Measure both cadence and speed in stride lengths, independent of perspective.
		var remaining := (movement / DEPTH_TRAVEL).length()
		if remaining < .001:
			body.position = route[0]
			route.remove_at(0)
			continue
		var pace := speed
		if not keyboard_walking and route.size() == 1:
			pace *= lerpf(.35,1.0,smoothstep(0.0,height*.11,remaining))
		var distance := minf(pace*time_left,remaining)
		var offset := movement * (distance/remaining)
		heading += offset
		body.position += offset
		travelled += distance
		time_left -= distance/pace
		if distance>=remaining:
			body.position=route[0]
			route.remove_at(0)
		else:
			break
	# Aim along the next few centimetres instead of turning for tiny polygon edges.
	if not keyboard_walking and route.size() > 1:
		var look_ahead := height * .09
		var cursor := body.position
		for waypoint: Vector2 in route:
			var ahead := cursor.move_toward(waypoint,look_ahead)
			look_ahead -= cursor.distance_to(ahead)
			cursor = ahead
			if look_ahead <= .001:
				break
		heading += cursor - body.position
	face_motion(person,heading)
	var previous_step := floori(phase / 4)
	phase += travelled * 4.0 / (height*STEP_LENGTH)
	var next_step := floori(phase / 4)
	if next_step != previous_step and footfalls.size() == 2 and is_visible_in_tree():
		steps.position = body.position
		steps.stream = footfalls[next_step % 2]
		steps.pitch_scale = 1.10 if active_actor == "nora" else (.95 if active_actor == "pell" else 1.0)
		steps.volume_db = lerpf(-24.0, -15.0, clampf(height / 560.0, 0.0, 1.0))
		steps.play()
	draw_body(active_actor,not route.is_empty() or (direction!=Vector2.ZERO and travelled>0.0))
	marker_alpha = maxf(0.0,marker_alpha-delta*1.5)
	marker.modulate.a = marker_alpha
	if route.is_empty():
		marker.hide()
		if not pending.is_empty():
			gaze_at_task(pending)
			performance_action=SOCIAL.action_for(room_id,pending,listen_tasks)
			pose_time=SOCIAL.hold_for(performance_action)
			draw_body(active_actor,false,SOCIAL.pose_for(performance_action))

func snapshot() -> Dictionary:
	var result := {}
	for id: String in playable:
		if not bodies.has(id):
			continue
		var foot: Vector2 = bodies[id].body.position/ART
		result[id] = [foot.x,foot.y,bodies[id].left]
		if bodies[id].facing!="side":
			result[id].append(bodies[id].facing)
	return result

func restore(saved: Dictionary) -> void:
	update_solids(story)
	repair_positions(saved)
