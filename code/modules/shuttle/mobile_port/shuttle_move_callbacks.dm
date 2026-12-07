/*
All ShuttleMove procs go here
*/

/************************************Base procs************************************/

/// Notify every attachment even if another listener fails after a turf has started moving.
/atom/proc/send_shuttle_signal(signal, list/arguments)
	var/listeners = _listen_lookup[signal]
	if(!islist(listeners))
		var/datum/listener = listeners
		return invoke_shuttle_listener(listener, listener._signal_procs[src][signal], signal, arguments)
	var/list/queued_calls = queue_signal_listeners(signal, listeners)
	. = NONE
	for(var/index in 1 to length(queued_calls) step 2)
		. |= invoke_shuttle_listener(queued_calls[index], queued_calls[index + 1], signal, arguments)

/atom/proc/invoke_shuttle_listener(datum/listener, handler, signal, list/arguments)
	try
		return NONE | call(listener, handler)(arglist(arguments))
	catch(var/exception/failure)
		var/turf/tile = isturf(src) ? src : arguments[2] // Area notifications pass the changed tile first.
		log_world("Shuttle signal [signal] at [COORD(tile)] to [listener?.type] failed at [failure.file]:[failure.line]: [failure]\n[failure.desc]")
	return NONE

// Called on every turf in the shuttle region, returns a bitflag for allowed movements of that turf
// returns the new move_mode (based on the old)
/turf/proc/fromShuttleMove(turf/newT, move_mode)
	. = move_mode
	if((move_mode & MOVE_AREA) && isshuttleturf(src))
		. |= MOVE_TURF | MOVE_CONTENTS
	if(SEND_SHUTTLE_SIGNAL(src, COMSIG_SHUTTLE_TURF_SHOULD_MOVE_SPECIAL, newT, move_mode))
		. |= MOVE_SPECIAL

// Called from the new turf before anything has been moved
// Only gets called if fromShuttleMove returns true first
// returns the new move_mode (based on the old)
/turf/proc/toShuttleMove(turf/oldT, move_mode, obj/docking_port/mobile/shuttle)
	. = move_mode
	if(!(. & MOVE_TURF))
		return

	var/shuttle_dir = shuttle.dir
	for(var/atom/movable/thing as anything in contents)
		if(thing.resistance_flags & SHUTTLE_CRUSH_PROOF)
			continue
		// BANDASTATION ADDITION START - A landing crushes a pod instead of pushing its large hull onto the shuttle.
		if(istype(thing, /obj/vehicle/sealed/spacepod))
			var/obj/vehicle/sealed/spacepod/pod = thing
			var/turf/pod_anchor = pod.loc
			// Overlapping docking regions can also contain cargo already aboard this moving shuttle.
			if(isturf(pod_anchor) && isshuttleturf(pod_anchor) && shuttle.shuttle_areas[get_area(pod_anchor)])
				continue
			pod.detonate()
			continue
		// BANDASTATION ADDITION END - A landing crushes a pod instead of pushing its large hull onto the shuttle.
		if(isliving(thing))
			var/mob/living/living_thing = thing
			if(living_thing.incorporeal_move) // Don't crush incorporeal things
				continue
			if (isvehicle(living_thing.buckled))
				living_thing.client?.give_award(/datum/award/achievement/misc/no_parking, living_thing)
			living_thing.buckled?.unbuckle_mob(living_thing, force = TRUE)
			living_thing.pulledby?.stop_pulling()
			living_thing.stop_pulling()
			living_thing.visible_message(span_warning("[shuttle] slams into [living_thing]!"))
			SSblackbox.record_feedback("tally", "shuttle_gib", 1, living_thing.type)
			log_shuttle("[key_name(living_thing)] was shuttle gibbed by [shuttle].")
			living_thing.investigate_log("has been gibbed by [shuttle].", INVESTIGATE_DEATHS)
			living_thing.gib(DROP_ALL_REMAINS)
		else if(!ismob(thing)) //non-living mobs shouldn't be affected by shuttles, which is why this is an else
			if(!thing.anchored)
				step(thing, shuttle_dir)
			else
				qdel(thing)

// Called on the old turf to move the turf data
/turf/proc/onShuttleMove(turf/new_turf, list/movement_force, move_dir, ignore_area_change = FALSE, selected_depth, rotation, defer_departure = FALSE)
	if(new_turf == src) // In case of in place shuttle rotation shenanigans.
		return
	// Destination turf changes.
	// Baseturfs is definitely a list or this proc wouldnt be called.
	var/shuttle_depth = isnull(selected_depth) ? depth_to_find_baseturf(/turf/baseturf_skipover/shuttle) : selected_depth

	if(!shuttle_depth)
		CRASH("A turf queued to move via shuttle somehow had no skipover in baseturfs. [src]([type]):[loc]")
	var/change_flags = CHANGETURF_SHUTTLE_MOVE | (ignore_area_change ? CHANGETURF_NO_AREA_CHANGE : NONE)
	if(defer_departure)
		change_flags |= CHANGETURF_IGNORE_AIR // The copy supplies the hull gas. Do not mix adjacent berth tiles during staging.
	new_turf = new_turf.CopyOnTop(src, 1, shuttle_depth, TRUE, change_flags)
	if(rotation && istype(src, /turf/closed/wall))
		var/turf/closed/wall/source_wall = src
		source_wall.rotate_copied_wall_icon(new_turf, rotation)
	if(!defer_departure)
		commit_shuttle_copy(new_turf)
	return TRUE

/// Publish a completed copy. Until this point the source still owns its air, attachments and occupants.
/turf/proc/commit_shuttle_copy(turf/new_turf)
	new_turf.blocks_air = TRUE
	new_turf.air_update_turf(TRUE, FALSE)
	blocks_air = TRUE
	air_update_turf(TRUE, TRUE)
	if(isopenturf(new_turf))
		var/turf/open/new_open = new_turf
		new_open.copy_air_with_tile(src)
	SEND_SHUTTLE_SIGNAL(src, COMSIG_TURF_ON_SHUTTLE_MOVE, new_turf)

// Called on the new turf after everything has been moved
/turf/proc/afterShuttleMove(turf/oldT, rotation, selected_depth, defer_finish = FALSE)
	//Dealing with the turf we left behind
	oldT.transfer_shuttle_components(src)

	SSexplosions.wipe_turf(src)
	var/shuttle_depth = isnull(selected_depth) ? depth_to_find_baseturf(/turf/baseturf_skipover/shuttle) : selected_depth

	if(shuttle_depth)
		oldT.ScrapeAway(shuttle_depth, CHANGETURF_SHUTTLE_MOVE)

	if(!defer_finish)
		finish_shuttle_copy(oldT, rotation)
	return TRUE

/// Rotate and notify the arrived tile after the underlying source has been revealed.
/turf/proc/finish_shuttle_copy(turf/oldT, rotation, isolate_rotation = FALSE)
	if(rotation)
		var/rotate_flags = ALL
		if(isolate_rotation)
			set_shuttle_dir(angle2dir(rotation + dir2angle(dir)))
			rotate_flags &= ~ROTATE_DIR
		shuttleRotate(rotation, params = rotate_flags)

	// if we have a lighting object that needs to be updated
	if(lighting_object?.needs_update)
		lighting_object.update()
		lighting_object.needs_update = FALSE
		SSlighting.objects_queue -= lighting_object

	SEND_SHUTTLE_SIGNAL(src, COMSIG_TURF_AFTER_SHUTTLE_MOVE, oldT)

	return TRUE

/// A failed direction listener may itself have interrupted copy_turf_state. Preserve working listeners and their veto.
/turf/proc/set_shuttle_dir(new_dir)
	SHOULD_NOT_OVERRIDE(TRUE)
	var/old_dir = dir
	if(SEND_SHUTTLE_SIGNAL(src, COMSIG_ATOM_PRE_DIR_CHANGE, old_dir, new_dir) & COMPONENT_ATOM_BLOCK_DIR_CHANGE)
		return
	SEND_SHUTTLE_SIGNAL(src, COMSIG_ATOM_DIR_CHANGE, old_dir, new_dir)
	dir = new_dir
	SEND_SHUTTLE_SIGNAL(src, COMSIG_ATOM_POST_DIR_CHANGE, old_dir, new_dir)
	if(smoothing_flags & SMOOTH_BORDER_OBJECT)
		QUEUE_SMOOTH_NEIGHBORS(src)

/// A component's transfer hooks may fail before or after detaching. Attempt each attachment once.
/turf/proc/transfer_shuttle_components(turf/destination)
	for(var/component_type in _datum_components)
		for(var/datum/component/attachment in GetComponents(component_type))
			// Components are also indexed under their parent types.
			if(QDELETED(attachment) || attachment.type != component_type || !attachment.can_transfer)
				continue
			try
				destination.TakeComponent(attachment)
			catch(var/exception/failure)
				log_world("Shuttle component [component_type] from [COORD(src)] to [COORD(destination)] failed at [failure.file]:[failure.line]: [failure]\n[failure.desc]")

/turf/proc/lateShuttleMove(turf/oldT)
	blocks_air = initial(blocks_air)
	air_update_turf(TRUE, blocks_air)
	oldT.blocks_air = initial(oldT.blocks_air)
	oldT.air_update_turf(TRUE, oldT.blocks_air)


/////////////////////////////////////////////////////////////////////////////////////

// Return the move_move (based on the old), without any side effects.
// This is for checking what would be moved if src is on a shuttle being moved.
/atom/movable/proc/hypotheticalShuttleMove(rotation, move_mode, obj/docking_port/mobile/moving_dock)
	return move_mode

// Called on every atom in shuttle turf contents before anything has been moved
// returns the new move_mode (based on the old)
// WARNING: Do not leave turf contents in beforeShuttleMove or dock() will runtime
/atom/movable/proc/beforeShuttleMove(turf/newT, rotation, move_mode, obj/docking_port/mobile/moving_dock)
	SHOULD_CALL_PARENT(TRUE)
	return SEND_SIGNAL(src, COMSIG_ATOM_BEFORE_SHUTTLE_MOVE, newT, rotation, move_mode, moving_dock) || move_mode

/// Called on atoms to move the atom to the new location
/atom/movable/proc/onShuttleMove(turf/newT, turf/oldT, list/movement_force, move_dir, obj/docking_port/stationary/old_dock, obj/docking_port/mobile/moving_dock)
	if(newT == oldT) // In case of in place shuttle rotation shenanigans.
		return

	if(loc != oldT) // This is for multi tile objects
		return

	abstract_move(newT)

	return TRUE

// Called on atoms after everything has been moved
/atom/movable/proc/afterShuttleMove(turf/oldT, list/movement_force, shuttle_dir, shuttle_preferred_direction, move_dir, rotation)
	SHOULD_CALL_PARENT(TRUE)

	if(light)
		update_light()
	if(rotation)
		shuttleRotate(rotation, params = ALL)

	SEND_SIGNAL(src, COMSIG_ATOM_AFTER_SHUTTLE_MOVE, oldT)

	return TRUE

/atom/movable/proc/lateShuttleMove(turf/oldT, list/movement_force, move_dir)
	if(!movement_force || anchored)
		return
	var/throw_force = movement_force["THROW"]
	if(!throw_force)
		return
	var/turf/target = get_edge_target_turf(src, move_dir)
	var/range = throw_force * 10
	range = CEILING(rand(range-(range*0.1), range+(range*0.1)), 10)/10
	var/speed = range/5
	safe_throw_at(target, range, speed, force = MOVE_FORCE_EXTREMELY_STRONG)

/////////////////////////////////////////////////////////////////////////////////////

// Called on areas before anything has been moved
// returns the new move_mode (based on the old)
/area/proc/beforeShuttleMove(list/shuttle_areas)
	if(!shuttle_areas[src])
		return NONE
	return MOVE_AREA

// Called on areas to move their turf between areas
/area/proc/onShuttleMove(turf/oldT, turf/newT, obj/docking_port/mobile/shuttle, area/fallback_area)
	if(newT == oldT) // In case of in place shuttle rotation shenanigans.
		return TRUE

	var/area/underlying_area = shuttle.underlying_areas_by_turf[oldT]
	oldT.change_area(src, underlying_area || fallback_area, shuttle_move = TRUE)
	shuttle.underlying_areas_by_turf -= oldT
	//The old turf has now been given back to the area that turf originaly belonged to

	var/area/old_dest_area = newT.loc
	set_parallax_movedir(old_dest_area.parallax_movedir)
	newT.change_area(old_dest_area, src, shuttle_move = TRUE)
	shuttle.underlying_areas_by_turf[newT] = old_dest_area
	return TRUE

// Called on areas after everything has been moved
/area/proc/afterShuttleMove(new_parallax_dir)
	try
		set_parallax_movedir(new_parallax_dir)
	catch(var/exception/failure)
		log_world("Shuttle area [type] updated its parallax with a notification error: [failure.file]:[failure.line]: [failure]\n[failure.desc]")
	return TRUE

/area/proc/lateShuttleMove()
	return

/************************************Turf move procs************************************/

/// Rotate the copied wall sprite while the destination's neighbors are still being moved.
/turf/closed/wall/proc/rotate_copied_wall_icon(turf/destination, rotation)
	if(!(smoothing_flags & USES_SMOOTHING) || !base_icon_state)
		return

	// The visible junction can already reflect an earlier move whose smoothing is still queued.
	var/junction_start = length(base_icon_state) + 2
	var/corner_start = findtextEx(icon_state, "-diagonal", junction_start)
	var/corner_suffix = corner_start ? "-diagonal" : ""
	var/junction = text2num(copytext(icon_state, junction_start, corner_start))
	if(!ISINRANGE(junction, 1, ALL_SMOOTHING_JUNCTIONS) || icon_state != "[base_icon_state]-[junction][corner_suffix]")
		return

	var/rotated_junction = NONE
	for(var/direction in GLOB.alldirs)
		if(junction & dir_to_junction(direction))
			rotated_junction |= dir_to_junction(turn(direction, -rotation))
	destination.icon_state = "[base_icon_state]-[rotated_junction][corner_suffix]"

/************************************Area move procs************************************/

/************************************Machinery move procs************************************/

/obj/machinery/door/airlock/beforeShuttleMove(turf/newT, rotation, move_mode, obj/docking_port/mobile/moving_dock)
	. = ..()

	if (cycle_pump)
		INVOKE_ASYNC(cycle_pump, TYPE_PROC_REF(/obj/machinery/atmospherics/components/unary/airlock_pump, undock))

	for(var/obj/machinery/door/airlock/other_airlock in range(2, src))  // includes src, extended because some escape pods have 1 plating turf exposed to space
		other_airlock.shuttledocked = FALSE
		other_airlock.air_tight = TRUE
		if (other_airlock.cycle_pump)
			INVOKE_ASYNC(other_airlock.cycle_pump, TYPE_PROC_REF(/obj/machinery/atmospherics/components/unary/airlock_pump, undock))
			continue
		INVOKE_ASYNC(other_airlock, TYPE_PROC_REF(/obj/machinery/door/, close), FALSE, TRUE) // force crush

/obj/machinery/door/airlock/afterShuttleMove(turf/oldT, list/movement_force, shuttle_dir, shuttle_preferred_direction, move_dir, rotation)
	. = ..()
	var/current_area = get_area(src)
	var/turf/local_turf
	var/tile_air_pressure
	for(var/obj/machinery/door/airlock/other_airlock in orange(2, src))  // does not include src, extended because some escape pods have 1 plating turf exposed to space
		if(get_area(other_airlock) != current_area)  // does not include double-wide airlocks unless actually docked
			// Cycle linking is only disabled if we are actually adjacent to another airlock
			shuttledocked = TRUE
			other_airlock.shuttledocked = TRUE
			if (other_airlock.cycle_pump)
				local_turf = get_step(src, REVERSE_DIR(other_airlock.cycle_pump.dir))
				tile_air_pressure = 0
				if (local_turf)
					tile_air_pressure = max(0, local_turf.return_air().return_pressure())
				INVOKE_ASYNC(other_airlock.cycle_pump, TYPE_PROC_REF(/obj/machinery/atmospherics/components/unary/airlock_pump, on_dock_request), tile_air_pressure)
			// Save external airlocks turf in case our own docking purpouses
			local_turf = get_turf(other_airlock)

	if (cycle_pump)
		tile_air_pressure = 0
		if (local_turf)
			local_turf = get_step(local_turf, REVERSE_DIR(cycle_pump.dir))
			if (local_turf)
				tile_air_pressure = max(0, local_turf.return_air().return_pressure())
			INVOKE_ASYNC(cycle_pump, TYPE_PROC_REF(/obj/machinery/atmospherics/components/unary/airlock_pump, on_dock_request), tile_air_pressure)
		else
			// In case, somebody decides to build an airlock on evac shuttle, we count CentComs blastdoors as valid docking airlock
			local_turf = get_step(src, REVERSE_DIR(cycle_pump.dir))
			if (local_turf)
				for(var/obj/machinery/door/poddoor/shuttledock/centcom_airlock in local_turf)
					// For some reason on docking moment those tiles are vacuum, and pump denies safe_dock attempt
					// To fix this we're lying, that external pressure is nominal
					INVOKE_ASYNC(cycle_pump, TYPE_PROC_REF(/obj/machinery/atmospherics/components/unary/airlock_pump, on_dock_request), ONE_ATMOSPHERE)
					break


/obj/machinery/camera/hypotheticalShuttleMove(rotation, move_mode, obj/docking_port/mobile/moving_dock)
	. = ..()
	if(. & MOVE_AREA)
		. |= MOVE_CONTENTS

/obj/machinery/camera/beforeShuttleMove(turf/newT, rotation, move_mode, obj/docking_port/mobile/moving_dock)
	. = ..()
	if(. & MOVE_AREA)
		. |= MOVE_CONTENTS
		SScameras.remove_camera_from_chunk(src)

/obj/machinery/camera/afterShuttleMove(turf/oldT, list/movement_force, shuttle_dir, shuttle_preferred_direction, move_dir, rotation)
	. = ..()
	SScameras.add_camera_to_chunk(src)

/obj/machinery/mech_bay_recharge_port/afterShuttleMove(turf/oldT, list/movement_force, shuttle_dir, shuttle_preferred_direction, move_dir)
	. = ..()
	recharging_turf = get_step(loc, dir)

/obj/machinery/computer/auxiliary_base/afterShuttleMove(turf/oldT, list/movement_force, shuttle_dir, shuttle_preferred_direction, move_dir, rotation)
	. = ..()
	if(is_mining_level(z)) //Avoids double logging and landing on other Z-levels due to badminnery
		SSblackbox.record_feedback("associative", "colonies_dropped", 1, list("x" = x, "y" = y, "z" = z))

/obj/machinery/atmospherics/lateShuttleMove(turf/oldT, list/movement_force, move_dir)
	. = ..()
	if(pipe_vision_img)
		pipe_vision_img.loc = loc

	var/missing_nodes = FALSE
	for(var/i in 1 to device_type)
		if(nodes[i])
			var/obj/machinery/atmospherics/node = nodes[i]
			var/connected = FALSE
			for(var/D in GLOB.cardinals)
				if(node in get_step(src, D))
					connected = TRUE
					break

			if(!connected)
				nullify_node(i)

		if(!nodes[i])
			missing_nodes = TRUE

	if(missing_nodes)
		atmos_init()
		for(var/obj/machinery/atmospherics/A in pipeline_expansion())
			A.atmos_init()
			if(A.return_pipenet(src))
				A.add_member(src)
		SSair.add_to_rebuild_queue(src)
	else
		// atmos_init() calls update_appearance(), so we don't need to call it
		update_appearance()

/obj/machinery/navbeacon/beforeShuttleMove(turf/newT, rotation, move_mode, obj/docking_port/mobile/moving_dock)
	. = ..()
	GLOB.navbeacons["[z]"] -= src
	GLOB.deliverybeacons -= src

/obj/machinery/navbeacon/afterShuttleMove(turf/oldT, list/movement_force, shuttle_dir, shuttle_preferred_direction, move_dir, rotation)
	. = ..()

	if(codes[NAVBEACON_PATROL_MODE])
		if(!GLOB.navbeacons["[z]"])
			GLOB.navbeacons["[z]"] = list()
		GLOB.navbeacons["[z]"] += src //Register with the patrol list!
	if(codes[NAVBEACON_DELIVERY_MODE])
		GLOB.deliverybeacons += src
		GLOB.deliverybeacontags += location

/************************************Mob move procs************************************/

/mob/onShuttleMove(turf/newT, turf/oldT, list/movement_force, move_dir, obj/docking_port/stationary/old_dock, obj/docking_port/mobile/moving_dock)
	if(HAS_TRAIT(src, TRAIT_BLOCK_SHUTTLE_MOVEMENT))
		return
	. = ..()

/mob/afterShuttleMove(turf/oldT, list/movement_force, shuttle_dir, shuttle_preferred_direction, move_dir, rotation)
	if(HAS_TRAIT(src, TRAIT_BLOCK_SHUTTLE_MOVEMENT))
		return
	. = ..()
	if(client && movement_force)
		var/shake_force = max(movement_force["THROW"], movement_force["KNOCKDOWN"])
		if(buckled)
			shake_force *= 0.25
		shake_camera(src, shake_force, 1)

/mob/living/lateShuttleMove(turf/oldT, list/movement_force, move_dir)
	var/knockdown = movement_force["KNOCKDOWN"]
	if(buckled && istype(get_area(src), /area/shuttle/arrival))
		//if we're on the arrival shuttle, unbuckle so that new player's don't get stuck in there
		buckled.user_unbuckle_mob(src, src)
		return
	if(knockdown > 0)
		if(buckled || HAS_TRAIT(src, TRAIT_NEGATES_GRAVITY))
			Immobilize(knockdown * 0.5)
			return
		Paralyze(knockdown)
	return ..()


/mob/living/simple_animal/hostile/megafauna/onShuttleMove(turf/newT, turf/oldT, list/movement_force, move_dir, obj/docking_port/stationary/old_dock, obj/docking_port/mobile/moving_dock)
	. = ..()
	message_admins("Megafauna [src] [ADMIN_FLW(src)] moved via shuttle from [ADMIN_COORDJMP(oldT)] to [ADMIN_COORDJMP(loc)]")

/mob/living/basic/boss/onShuttleMove(turf/newT, turf/oldT, list/movement_force, move_dir, obj/docking_port/stationary/old_dock, obj/docking_port/mobile/moving_dock)
	. = ..()
	message_admins("Megafauna [src] [ADMIN_FLW(src)] moved via shuttle from [ADMIN_COORDJMP(oldT)] to [ADMIN_COORDJMP(loc)]")

/************************************Structure move procs************************************/

/obj/structure/grille/hypotheticalShuttleMove(rotation, move_mode, obj/docking_port/mobile/moving_dock)
	. = ..()
	if(. & MOVE_AREA)
		. |= MOVE_CONTENTS

/obj/structure/grille/beforeShuttleMove(turf/newT, rotation, move_mode, obj/docking_port/mobile/moving_dock)
	. = ..()
	if(. & MOVE_AREA)
		. |= MOVE_CONTENTS

/obj/structure/lattice/hypotheticalShuttleMove(rotation, move_mode, obj/docking_port/mobile/moving_dock)
	. = ..()
	if(. & MOVE_AREA)
		. |= MOVE_CONTENTS

/obj/structure/lattice/beforeShuttleMove(turf/newT, rotation, move_mode, obj/docking_port/mobile/moving_dock)
	. = ..()
	if(. & MOVE_AREA)
		. |= MOVE_CONTENTS

/obj/structure/cable/onShuttleMove(turf/newT, turf/oldT, list/movement_force, move_dir, obj/docking_port/stationary/old_dock, obj/docking_port/mobile/moving_dock)
	// Disconnect only on committed takeoff, and discard links to the source turfs before the move can yield.
	cut_cable_from_powernet(FALSE)
	disconnect_cable()
	linked_dirs = NONE
	return ..()

/obj/structure/cable/lateShuttleMove(turf/oldT, list/movement_force, move_dir)
	. = ..()
	connect_cable(TRUE)
	// A neighbour's callback may have already assigned this cable to a partial network.
	for(var/direction in GLOB.cardinals)
		if(linked_dirs & direction)
			mergeConnectedNetworks(direction)
	mergeConnectedNetworksOnTurf()

/obj/machinery/power/shuttle_engine/hypotheticalShuttleMove(move_mode)
	. = ..()
	if(. & MOVE_AREA)
		. |= MOVE_CONTENTS

/obj/machinery/power/shuttle_engine/beforeShuttleMove(turf/newT, rotation, move_mode, obj/docking_port/mobile/moving_dock)
	. = ..()
	if(. & MOVE_AREA)
		. |= MOVE_CONTENTS

/obj/structure/ladder/beforeShuttleMove(turf/newT, rotation, move_mode, obj/docking_port/mobile/moving_dock)
	. = ..()
	if (!(resistance_flags & INDESTRUCTIBLE))
		disconnect()

/obj/structure/ladder/afterShuttleMove(turf/oldT, list/movement_force, shuttle_dir, shuttle_preferred_direction, move_dir, rotation)
	. = ..()
	if (!(resistance_flags & INDESTRUCTIBLE))
		LateInitialize()

/obj/structure/ladder/onShuttleMove(turf/newT, turf/oldT, list/movement_force, move_dir, obj/docking_port/stationary/old_dock, obj/docking_port/mobile/moving_dock)
	if (resistance_flags & INDESTRUCTIBLE)
		// simply don't be moved
		return FALSE
	return ..()

/************************************Misc move procs************************************/

/atom/movable/lighting_object/onShuttleMove()
	return FALSE

/obj/docking_port/mobile/hypotheticalShuttleMove(rotation, move_mode, obj/docking_port/mobile/moving_dock)
	. = ..()
	if(moving_dock == src)
		. |= MOVE_CONTENTS

/obj/docking_port/mobile/beforeShuttleMove(turf/newT, rotation, move_mode, obj/docking_port/mobile/moving_dock)
	. = ..()
	if(moving_dock == src)
		. |= MOVE_CONTENTS

// Never move the stationary docking port, otherwise things get WEIRD
/obj/docking_port/stationary/onShuttleMove()
	return FALSE

// Holy shit go away
/obj/effect/abstract/z_holder/onShuttleMove()
	return FALSE

// Special movable stationary port, for your mothership shenanigans
/obj/docking_port/stationary/movable/onShuttleMove(turf/newT, turf/oldT, list/movement_force, move_dir, obj/docking_port/stationary/old_dock, obj/docking_port/mobile/moving_dock)
	if(!moving_dock.can_move_docking_ports || old_dock == src)
		return FALSE

	if(newT == oldT) // In case of in place shuttle rotation shenanigans.
		return

	if(loc != oldT) // This is for multi tile objects
		return

	abstract_move(newT)

	return TRUE

/obj/docking_port/stationary/public_mining_dock/onShuttleMove(turf/newT, turf/oldT, list/movement_force, move_dir, obj/docking_port/stationary/old_dock, obj/docking_port/mobile/moving_dock)
	shuttle_id = "mining_public" //It will not move with the base, but will become enabled as a docking point.
