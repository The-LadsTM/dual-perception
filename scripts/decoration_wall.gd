class_name DecorationWall
extends InteractiveWall

signal decoration_placed(item: DecorationItem)
signal decoration_removed(item: DecorationItem)
signal completed

@export var look_yaw_limit_degrees: float = 60.0
@export var look_pitch_limit_degrees: float = 40.0
@export var balloon_target_count: int = 10
@export_range(40.0, 90.0) var focus_fov: float = 60.0

var slots: Array[DecorationSlot] = []
var placed_count: int = 0
var attached_balloons: Array[PartyBalloon] = []


func get_focus_target() -> Vector3:
	return ($HappyString.global_position + $BirthdayString.global_position) * 0.5

func _ready() -> void:
	super()
	add_to_group("decoration_walls")
	for child in $BannerSlots.get_children():
		if child is DecorationSlot:
			slots.append(child)


func find_slot(item: DecorationItem, hit_position: Vector3) -> DecorationSlot:
	var nearest: DecorationSlot = null
	var nearest_distance: float = INF
	for slot in slots:
		if not slot.accepts(item):
			continue
		# Ignore depth: the ray hits the wall just behind the marker plane.
		var offset: Vector3 = to_local(hit_position) - to_local(slot.global_position)
		var distance := Vector2(offset.x, offset.y).length()
		if distance <= slot.snap_radius and distance < nearest_distance:
			nearest = slot
			nearest_distance = distance
	return nearest


func try_place(item: DecorationItem, hit_position: Vector3) -> bool:
	var slot := find_slot(item, hit_position)
	if slot == null or not slot.place(item):
		return false
	placed_count += 1
	decoration_placed.emit(item)
	if check_completion():
		completed.emit()
	return true


func balloon_pose_at(hit_position: Vector3, floating: bool = false) -> Transform3D:
	var pose := Transform3D(global_basis.orthonormalized(), hit_position + global_basis.z.normalized() * 0.045)
	if floating:
		pose.origin += global_basis.z.normalized() * DecorationItem.HOVER_DISTANCE
		pose.basis = pose.basis.scaled(Vector3.ONE * DecorationItem.HOVER_SCALE)
	return pose


func try_place_balloon(balloon: PartyBalloon, hit_position: Vector3) -> bool:
	if balloon.state != PartyBalloon.State.INFLATED or balloon.placed:
		return false
	# Any point on the front of the wall is valid; no balloon markers or grid.
	var local_hit := to_local(hit_position)
	var shape := $CollisionShape3D.shape as BoxShape3D
	var half_size := shape.size * 0.5
	if absf(local_hit.x) > half_size.x or absf(local_hit.y) > half_size.y or absf(local_hit.z - half_size.z) > 0.02:
		return false
	balloon.attach_to_wall(self, balloon_pose_at(hit_position))
	attached_balloons.append(balloon)
	placed_count += 1
	decoration_placed.emit(balloon)
	return true


func is_fully_decorated() -> bool:
	if not _all_banners_placed():
		return false
	var balloon_count := 0
	for balloon in attached_balloons:
		if is_instance_valid(balloon) and balloon.placed and balloon.state == PartyBalloon.State.ATTACHED and balloon.get_parent() == self:
			balloon_count += 1
	return balloon_count >= balloon_target_count


func _all_banners_placed() -> bool:
	var banner_count := 0
	for slot in slots:
		if slot.kind != "banner":
			continue
		if not is_instance_valid(slot.occupant) or not slot.occupant.placed or slot.occupant.kind != "banner":
			return false
		banner_count += 1
	return banner_count == 13


func check_completion() -> bool:
	if not _all_banners_placed():
		return false
	var phrase := ""
	for slot in slots:
		if slot.kind != "banner":
			continue
		# Judge the letters the player can read, never a pennant's source marker
		# or its hidden identity. Duplicate letters are interchangeable.
		phrase += slot.occupant.displayed_letter()
	return phrase == "HAPPYBIRTHDAY"


func take_banner_at(hit_position: Vector3) -> DecorationItem:
	var nearest: DecorationSlot = null
	var nearest_distance: float = INF
	for slot in slots:
		if slot.kind != "banner" or not is_instance_valid(slot.occupant):
			continue
		var offset: Vector3 = to_local(hit_position) - to_local(slot.global_position)
		var distance := Vector2(offset.x, offset.y).length()
		if distance <= slot.snap_radius and distance < nearest_distance:
			nearest = slot
			nearest_distance = distance
	if nearest == null:
		return null
	return take_item(nearest.occupant)


func find_item_under_ray(ray_origin: Vector3, ray_end: Vector3, camera: Camera3D) -> DecorationItem:
	# Balloons render above banners, so their visible pixels get first choice.
	var nearest: DecorationItem
	var nearest_distance := INF
	for balloon in attached_balloons:
		var distance := balloon.ray_pick_distance(ray_origin, ray_end, camera)
		if distance < nearest_distance:
			nearest = balloon
			nearest_distance = distance
	if nearest != null:
		return nearest
	for slot in slots:
		if not is_instance_valid(slot.occupant):
			continue
		var distance := slot.occupant.ray_pick_distance(ray_origin, ray_end, camera)
		if distance < nearest_distance:
			nearest = slot.occupant
			nearest_distance = distance
	return nearest


func take_item(item: DecorationItem) -> DecorationItem:
	if not is_instance_valid(item) or not item.placed:
		return null
	if item is PartyBalloon:
		var balloon := item as PartyBalloon
		if not attached_balloons.has(balloon) or balloon.state != PartyBalloon.State.ATTACHED:
			return null
		attached_balloons.erase(balloon)
		balloon.detach_from_wall()
	else:
		var slot := item.get_parent() as DecorationSlot
		if not slots.has(slot) or slot.occupant != item:
			return null
		slot.take_banner()
	placed_count -= 1
	decoration_removed.emit(item)
	return item
