/// A Z change uses the immediate path even when entering stationary space.
/atom/movable/screen/parallax_home/update_parallax_motionblur(atom/movable/screen/parallax_layer/layer, new_parallax_movedir, matrix/new_transform)
	if(layer.absolute || new_parallax_movedir == NONE)
		parallax_animate_timers -= layer
		animate(layer, transform = matrix(), time = 0, flags = ANIMATION_END_NOW)
		return
	return ..()

#define OVERMAP_STAR_TILE (15 * ICON_SIZE_ALL)
/// Visual scale in base-layer pixels per sector metre.
#define OVERMAP_STAR_SCALE (ICON_SIZE_ALL / 8)
/// Extra translation on the nearest star layer during free flight.
#define OVERMAP_NEAR_STAR_GAIN 2
/// Maximum sector metres per second represented in the cruise background.
#define OVERMAP_CRUISE_VISUAL_SPEED 5
/// Large real speeds still use a bounded visual background.
#define OVERMAP_STAR_VISUAL_SPEED 11

/datum/overmap/flight_parallax
	/// Position at entry into the free-flight background, so a transfer does not scroll across sectors.
	var/origin_x
	var/origin_y
	/// Latest and previous camera poses within this flight scene.
	var/x
	var/y
	var/rotation
	var/at
	var/previous_x
	var/previous_y
	var/previous_rotation
	var/previous_at
	/// Display position stays continuous if the cruise view compresses the physical translation.
	var/visual_x = 0
	var/visual_y = 0
	var/previous_visual_x = 0
	var/previous_visual_y = 0
	/// Fade the dense foreground while the ship is at cruising speed.
	var/cruise_blend = 0
	/// A small, eased scroll gain while the main drive is actually in boost.
	var/boost_blend = 0
	/// Short streak direction in the star texture's own coordinates.
	var/streak_x = 0
	var/streak_y = 0
	/// Signed angular step, including whole turns during a stalled update.
	var/turn
	/// Previous angular velocity in camera coordinates.
	var/spin
	/// Sector in which the origin was sampled.
	var/datum/weakref/sector_ref

/datum/overmap/flight_parallax/New(datum/overmap/motion/state, physical_heading, datum/overmap/sector/sector)
	origin_x = state.sector_x
	origin_y = state.sector_y
	sector_ref = sector ? WEAKREF(sector) : null
	x = y = 0
	rotation = physical_heading - state.heading
	spin = -state.angular_velocity
	at = state.last_update

/// Publish one pose to any deck or exterior eye subscribed to this hull.
/datum/overmap/flight_parallax/proc/publish(datum/overmap/motion/state, physical_heading, cruise_view = FALSE, boost_view = FALSE)
	SHOULD_CALL_PARENT(TRUE)
	var/next_x = state.sector_x - origin_x
	var/next_y = state.sector_y - origin_y
	var/next_rotation = physical_heading - state.heading
	previous_at = at
	at = state.last_update
	var/elapsed = max(0, at - previous_at)
	var/expected_turn = (spin - state.angular_velocity) * (at - previous_at) / (2 SECONDS)
	spin = -state.angular_velocity
	var/next_blend = cruise_blend + clamp((cruise_view ? 1 : 0) - cruise_blend, -elapsed / (2 SECONDS), elapsed / (2 SECONDS))
	var/next_boost = boost_blend + clamp((boost_view ? 1 : 0) - boost_blend, -elapsed / (1 SECONDS), elapsed / (1 SECONDS))
	if(next_x == x && next_y == y && next_rotation == rotation && abs(expected_turn) < 180 && cruise_blend == next_blend && boost_blend == next_boost)
		return
	previous_visual_x = visual_x
	previous_visual_y = visual_y
	var/visual_limit = OVERMAP_STAR_VISUAL_SPEED + (OVERMAP_CRUISE_VISUAL_SPEED - OVERMAP_STAR_VISUAL_SPEED) * next_blend
	var/scale = (state.speed ? min(1, visual_limit / state.speed) : 1) * (1 + 0.12 * next_boost)
	visual_x += (next_x - x) * scale
	visual_y += (next_y - y) * scale
	cruise_blend = next_blend
	boost_blend = next_boost
	streak_x = streak_y = 0
	if(next_blend && state.speed > OVERMAP_CRUISE_VISUAL_SPEED)
		var/streak = 8 * next_blend * clamp((state.speed - OVERMAP_CRUISE_VISUAL_SPEED) / 25, 0, 1) / state.speed
		streak_x = round(-state.velocity_x * streak, 0.5)
		streak_y = round(-state.velocity_y * streak, 0.5)
	previous_x = x
	previous_y = y
	previous_rotation = rotation
	x = next_x
	y = next_y
	rotation = next_rotation
	var/wrapped_turn = WRAP(rotation - previous_rotation + 180, 0, 360) - 180
	turn = wrapped_turn + round(expected_turn - wrapped_turn, 360)
	SEND_SIGNAL(src, COMSIG_OVERMAP_PARALLAX_POSE)

/atom/movable/screen/parallax_home
	/// Source belonging to the current eye, independent of the client's body.
	var/datum/overmap/flight_parallax/flight_parallax

/atom/movable/screen/parallax_home/set_parallax_movedir(new_parallax_movedir, skip_windups)
	if(flight_parallax)
		return ..(NONE, TRUE)
	return ..()

/atom/movable/screen/parallax_home/regenerate_layers()
	. = ..()
	if(flight_parallax)
		update_flight_parallax_source(animate_parallax && displaying_layers ? flight_parallax : null, layers_changed = TRUE)

/// Switch the pose subscription when the eye, preference, or background changes.
/atom/movable/screen/parallax_home/proc/update_flight_parallax_source(datum/overmap/flight_parallax/next, layers_changed = FALSE)
	if(flight_parallax == next && !layers_changed)
		return
	if(flight_parallax != next)
		if(flight_parallax)
			UnregisterSignal(flight_parallax, list(COMSIG_OVERMAP_PARALLAX_POSE, COMSIG_QDELETING))
			for(var/atom/movable/screen/parallax_layer/layer as anything in parallax_layers)
				if(layer.absolute)
					continue
				animate(layer, tag = "parallax_flight")
				animate(layer, tag = "parallax_walk")
				layer.transform = matrix()
				layer.alpha = initial(layer.alpha)
				if(layer.trail_x || layer.trail_y)
					layer.set_cruise_trails(0, 0)
		if(next)
			set_parallax_movedir(NONE, TRUE)
			RegisterSignal(next, COMSIG_OVERMAP_PARALLAX_POSE, PROC_REF(flight_parallax_changed))
			RegisterSignal(next, COMSIG_QDELETING, PROC_REF(flight_parallax_deleted))
		var/flight_view_changed = !!flight_parallax != !!next
		flight_parallax = next
		if(flight_view_changed)
			for(var/atom/movable/screen/parallax_layer/layer as anything in parallax_layers)
				if(!layer.absolute)
					layer.update_o(owner.view || world.view)
	if(flight_parallax)
		draw_flight_parallax(flight_parallax, snap = TRUE)

/atom/movable/screen/parallax_home/proc/flight_parallax_changed(datum/overmap/flight_parallax/source)
	SIGNAL_HANDLER
	draw_flight_parallax(source)

/atom/movable/screen/parallax_home/proc/flight_parallax_deleted(datum/source)
	SIGNAL_HANDLER
	update_flight_parallax_source(null)

/// Animate toward the latest hull pose without interrupting the independent walking animation.
/atom/movable/screen/parallax_home/proc/draw_flight_parallax(datum/overmap/flight_parallax/pose, snap = FALSE)
	var/elapsed = pose.at - pose.previous_at
	var/half_tile = OVERMAP_STAR_TILE / 2
	for(var/atom/movable/screen/parallax_layer/layer as anything in parallax_layers)
		if(layer.absolute)
			continue
		var/scale = layer.speed * OVERMAP_STAR_SCALE
		var/foreground = istype(layer, /atom/movable/screen/parallax_layer/layer_3)
		if(foreground)
			scale *= OVERMAP_NEAR_STAR_GAIN
			if(pose.streak_x != layer.trail_x || pose.streak_y != layer.trail_y)
				layer.set_cruise_trails(pose.streak_x, pose.streak_y)
		var/opacity = initial(layer.alpha) * (foreground ? 1 - 0.35 * pose.cruise_blend : 1)
		var/step_x = -(pose.visual_x - pose.previous_visual_x) * scale
		var/step_y = -(pose.visual_y - pose.previous_visual_y) * scale
		var/steps = max(1, ceil(max(abs(step_x), abs(step_y)) / half_tile), ceil(abs(pose.turn) / 60))
		if(snap || elapsed <= 0 || steps > 8)
			animate(layer, tag = "parallax_flight")
			layer.flight_offset_x = WRAP(-pose.visual_x * scale + half_tile, 0, OVERMAP_STAR_TILE) - half_tile
			layer.flight_offset_y = WRAP(-pose.visual_y * scale + half_tile, 0, OVERMAP_STAR_TILE) - half_tile
			layer.transform = flight_star_transform(layer.flight_offset_x, layer.flight_offset_y, pose.rotation)
			layer.alpha = opacity
			continue
		for(var/index in 0 to steps - 1)
			var/fraction = index / steps
			var/from_x = WRAP(-pose.previous_visual_x * scale + step_x * fraction + half_tile, 0, OVERMAP_STAR_TILE) - half_tile
			var/from_y = WRAP(-pose.previous_visual_y * scale + step_y * fraction + half_tile, 0, OVERMAP_STAR_TILE) - half_tile
			var/angle = pose.previous_rotation + pose.turn * fraction
			var/rebase = max(abs(from_x - layer.flight_offset_x), abs(from_y - layer.flight_offset_y)) > half_tile
			layer.flight_offset_x = from_x + step_x / steps
			layer.flight_offset_y = from_y + step_y / steps
			var/matrix/target = flight_star_transform(layer.flight_offset_x, layer.flight_offset_y, angle + pose.turn / steps)
			// A tile wrap is visually equivalent once the outgoing segment has completed.
			if(rebase)
				var/matrix/start = flight_star_transform(from_x, from_y, angle)
				if(index)
					animate(transform = start, time = 0)
				else
					animate(layer, transform = start, time = 0, flags = ANIMATION_END_NOW, tag = "parallax_flight")
			if(!index && !rebase)
				animate(layer, transform = target, alpha = opacity, time = elapsed / steps, tag = "parallax_flight")
			else
				animate(transform = target, alpha = opacity, time = elapsed / steps)

/// The sector translation is applied in star coordinates before rotating into the eye's orientation.
/atom/movable/screen/parallax_home/proc/flight_star_transform(x, y, angle)
	var/matrix/pose = matrix()
	var/half_tile = OVERMAP_STAR_TILE / 2
	// The layer origin is the view's bottom-left corner; rotate the star field about the view centre instead.
	pose.Translate(x, y)
	pose.Translate(half_tile, half_tile)
	pose.Turn(angle)
	pose.Translate(-half_tile, -half_tile)
	return pose

/atom/movable/screen/parallax_layer
	/// Last streak filter delivered to the owner's nearest star layer.
	var/trail_x = 0
	var/trail_y = 0
	/// Latest tile-relative translation targeted by the hull animation.
	var/flight_offset_x
	var/flight_offset_y

/// Star streaks use a native render filter with no additional world objects.
/atom/movable/screen/parallax_layer/proc/set_cruise_trails(x, y)
	trail_x = x
	trail_y = y
	if(x || y)
		add_filter("overmap_cruise_trails", 1, motion_blur_filter(x, y))
	else
		remove_filter("overmap_cruise_trails")

/// Extend the grid to cover the corners of a rotated rectangular viewport.
/atom/movable/screen/parallax_layer/update_o(new_view)
	if(!absolute && home?.flight_parallax)
		var/list/size = getviewsize(new_view)
		var/diameter = ceil(sqrt(size[1] ** 2 + size[2] ** 2))
		new_view = "[diameter]x[diameter]"
	return ..(new_view)

#undef OVERMAP_STAR_TILE
#undef OVERMAP_STAR_SCALE
#undef OVERMAP_NEAR_STAR_GAIN
