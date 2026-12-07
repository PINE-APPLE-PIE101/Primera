/// This is the main proc. Despite what the name suggests,
/// it instantly moves our mobile port to stationary port `new_dock`.
/// An optional non-sleeping before_takeoff callback may veto movement after preflight.
/obj/docking_port/mobile/proc/initiate_docking(obj/docking_port/stationary/new_dock, movement_direction, force=FALSE, datum/callback/before_takeoff)
	// Crashing this ship with NO SURVIVORS

	if(QDELETED(new_dock))
		remove_ripples()
		return DOCKING_NULL_DESTINATION

	if(new_dock.get_docked() == src)
		remove_ripples()
		return DOCKING_SUCCESS

	if(!force)
		if(!check_dock(new_dock))
			remove_ripples()
			return DOCKING_BLOCKED
		if(!canMove())
			remove_ripples()
			return DOCKING_IMMOBILIZED

	var/obj/docking_port/stationary/old_dock = get_docked()

	// The area that gets placed under shuttle turfs that do not have their own area to place down
	var/fallback_area_type = SHUTTLE_DEFAULT_UNDERLYING_AREA

	if(old_dock) //Dock overwrites
		fallback_area_type = old_dock.area_type

	/**************************************************************************************************************
		Both lists are associative with a turf:bitflag structure. (new_turfs bitflag space unused currently)
		The bitflag contains the data for what inhabitants of that coordinate should be moved to the new location
		The bitflags can be found in __DEFINES/shuttles.dm
	*/
	var/list/old_turfs = return_ordered_turfs(x, y, z, dir)
	var/arrival_direction = new_dock.dir
	var/list/new_turfs = return_ordered_turfs(new_dock.x, new_dock.y, new_dock.z, arrival_direction)
	CHECK_TICK
	/**************************************************************************************************************/

	// The fallback area is the area for shuttle turfs that have no area underneath them
	// If it no longer/has never existed it will be created
	var/area/fallback_area = GLOB.areas_by_type[fallback_area_type]
	if(!fallback_area)
		fallback_area = new fallback_area_type(null)

	var/rotation = 0
	if(arrival_direction != dir) //Even when the dirs are the same rotation is coming out as not 0 for some reason
		rotation = dir2angle(arrival_direction)-dir2angle(dir)
		if ((rotation % 90) != 0)
			rotation += (rotation % 90) //diagonal rotations not allowed, round up
		rotation = SIMPLIFY_DEGREES(rotation)

	if(!movement_direction)
		movement_direction = REVERSE_DIR(preferred_direction)

	var/list/moved_atoms = list() //Everything not a turf that gets moved in the shuttle
	var/list/areas_to_move = list() //unique assoc list of areas on turfs being moved
	var/list/underlying_areas = list() //unique assoc list of areas beneath turfs being moved
	var/list/shuttle_depths = list()

	. = preflight_check(old_turfs, new_turfs, areas_to_move, underlying_areas, rotation)
	if(.)
		remove_ripples()
		return

	/*******************************************Hiding turfs if necessary*******************************************/
	// TODO: Move this somewhere sane
	var/list/new_hidden_turfs
	if(hidden)
		new_hidden_turfs = list()
		for(var/i in 1 to old_turfs.len)
			CHECK_TICK
			var/turf/oldT = old_turfs[i]
			if(old_turfs[oldT] & MOVE_TURF)
				new_hidden_turfs += new_turfs[i]
	/***************************************************************************************************************/

	if(!force)
		if(!check_dock(new_dock))
			remove_ripples()
			return DOCKING_BLOCKED
		if(!canMove())
			remove_ripples()
			return DOCKING_IMMOBILIZED

	if(before_takeoff && !before_takeoff.Invoke())
		remove_ripples()
		return DOCKING_BLOCKED

	var/list/added_hidden_turfs
	if(new_hidden_turfs)
		added_hidden_turfs = new_hidden_turfs - SSshuttle.hidden_shuttle_turfs
		SSshuttle.update_hidden_docking_ports(null, added_hidden_turfs)

	// Moving to the new location will trample the ripples there at the exact
	// same time any mobs there are trampled, to avoid any discrepancy where
	// the ripples go away before it is safe.
	if(takeoff(old_turfs, new_turfs, moved_atoms, rotation, movement_direction, old_dock, fallback_area, shuttle_depths) == DOCKING_BLOCKED)
		if(added_hidden_turfs)
			SSshuttle.update_hidden_docking_ports(added_hidden_turfs, null)
		remove_ripples()
		return DOCKING_BLOCKED

	CHECK_TICK

	cleanup_runway(new_dock, old_turfs, new_turfs, areas_to_move, underlying_areas, moved_atoms, rotation, movement_direction, fallback_area, shuttle_depths)

	CHECK_TICK

	/*******************************************Unhiding turfs if necessary******************************************/
	if(new_hidden_turfs)
		if(hidden_turfs)
			SSshuttle.update_hidden_docking_ports(hidden_turfs - new_hidden_turfs, null)
		hidden_turfs = new_hidden_turfs
	/****************************************************************************************************************/

	check_poddoors()
	if(!QDELETED(new_dock))
		new_dock.last_dock_time = world.time
	setDir(arrival_direction)

	// remove any stragglers just in case, and clear the list
	remove_ripples()
	return DOCKING_SUCCESS

/obj/docking_port/mobile/proc/preflight_check(list/old_turfs, list/new_turfs, list/areas_to_move, list/underlying_areas, rotation)
	for(var/i in 1 to length(old_turfs))
		CHECK_TICK
		var/turf/oldT = old_turfs[i]
		var/turf/newT = new_turfs[i]
		if(!newT)
			return DOCKING_NULL_DESTINATION
		if(!oldT)
			return DOCKING_NULL_SOURCE

		var/area/old_area = oldT.loc
		var/move_mode = old_area.beforeShuttleMove(shuttle_areas) //areas

		move_mode = preflight_contents(oldT, newT, rotation, move_mode)

		move_mode = oldT.fromShuttleMove(newT, move_mode) //turfs
		move_mode = newT.toShuttleMove(oldT, move_mode, src) //turfs

		if(move_mode & MOVE_AREA)
			var/area/underlying_area = underlying_areas_by_turf[oldT]
			if(underlying_area)
				underlying_areas[underlying_area] = TRUE
			areas_to_move[old_area] = TRUE

		old_turfs[oldT] = move_mode

/// Each occupant contributes to the tile's move flags. A failed hook contributes nothing.
/obj/docking_port/mobile/proc/preflight_contents(turf/source, turf/destination, rotation, move_mode)
	for(var/atom/movable/occupant as anything in source.contents)
		CHECK_TICK
		if(QDELETED(occupant) || occupant.loc != source) // Recheck the occupant and its anchor after yielding.
			continue
		try
			move_mode = occupant.beforeShuttleMove(destination, rotation, move_mode, src)
		catch(var/exception/failure)
			log_move_callback_failure(failure, "beforeShuttleMove", occupant, destination)
	return move_mode

/** Optional source layer boundary. Null retains native turf selection. */
/obj/docking_port/mobile/proc/shuttle_layer_depth(turf/source)
	return null

/// Finish a copied tile and reveal its source substrate.
/obj/docking_port/mobile/proc/finish_shuttle_turf(turf/source, turf/destination, rotation, source_depth)
	destination.afterShuttleMove(source, rotation, source_depth)

/obj/docking_port/mobile/proc/takeoff(list/old_turfs, list/new_turfs, list/moved_atoms, rotation, movement_direction, old_dock, area/fallback_area, list/shuttle_depths, geometry_copied = FALSE)
	for(var/i in 1 to old_turfs.len)
		var/turf/oldT = old_turfs[i]
		var/turf/newT = new_turfs[i]
		var/move_mode = old_turfs[oldT]

		if(move_mode & MOVE_TURF)
			var/source_depth = shuttle_layer_depth(oldT)
			if(!isnull(source_depth))
				shuttle_depths[oldT] = source_depth
			if(geometry_copied)
				try
					oldT.commit_shuttle_copy(newT)
				catch(var/exception/failure)
					log_world("Shuttle [shuttle_id] copied [COORD(oldT)] to [COORD(newT)] but its departure effects failed at [failure.file]:[failure.line]: [failure]\n[failure.desc]")
			else
				oldT.onShuttleMove(newT, movement_force, movement_direction, move_mode & MOVE_AREA, source_depth, rotation)

		if(move_mode & MOVE_AREA)
			transfer_shuttle_area(oldT, newT, fallback_area)

		if(move_mode & MOVE_CONTENTS)
			for(var/k in oldT)
				var/atom/movable/moving_atom = k
				if(QDELETED(moving_atom) || moving_atom.loc != oldT)
					continue
				try
					moving_atom.onShuttleMove(newT, oldT, movement_force, movement_direction, old_dock, src)
				catch(var/exception/failure)
					log_move_callback_failure(failure, "onShuttleMove", moving_atom, newT)
					if(!recover_occupant_move(moving_atom, oldT, newT))
						continue
				moved_atoms[moving_atom] = oldT

		if(move_mode & MOVE_SPECIAL)
			SEND_SHUTTLE_SIGNAL(oldT, COMSIG_SHUTTLE_TURF_ON_MOVE_SPECIAL, newT, movement_force, movement_direction, old_dock, src)

/// A hook can throw on either side of abstract_move(). Never replay its side effects or pull an occupant back from elsewhere.
/obj/docking_port/mobile/proc/recover_occupant_move(atom/movable/occupant, turf/source, turf/destination)
	if(!QDELETED(occupant) && source != destination && occupant.loc == source)
		try
			occupant.abstract_move(destination)
		catch(var/exception/failure)
			log_move_callback_failure(failure, "abstract_move recovery", occupant, destination)
			// A stranded item or machine would itself obstruct the return berth. Finish the native relocation
			// only if the failed move never committed. Mobs retain their abstract_move access checks.
			if(isobj(occupant) && !QDELETED(occupant) && occupant.loc == source)
				try
					occupant.complete_abstract_move(destination)
				catch(var/exception/notification_failure)
					log_move_callback_failure(notification_failure, "Moved during cargo recovery", occupant, destination)
	return !QDELETED(occupant) && occupant.loc == destination

/// Transfer ownership and remember which area to uncover on the next move.
/obj/docking_port/mobile/proc/transfer_shuttle_area(turf/source, turf/destination, area/fallback_area)
	var/area/hull = source.loc
	hull.onShuttleMove(source, destination, src, fallback_area)

/// Hull areas travelling together, including areas whose decks have been breached.
/obj/docking_port/mobile/proc/moving_ceiling_areas()
	return shuttle_areas

/// Identify the hull responsible for a new roof at this position.
/obj/docking_port/mobile/proc/ceiling_area_for_tile(turf/source)
	return shuttle_areas[1]

/// A roof can survive the loss of its deck. Only the ship that installed it may uncover the upper level.
/obj/docking_port/mobile/proc/remove_departure_ceiling(turf/ceiling, obj/docking_port/stationary/new_dock, list/moving_areas)
	var/area/owner = ceiling?.shuttle_ceiling_owner?.resolve()
	if(!owner || !moving_areas[owner])
		return
	var/static/list/ceiling_types = typecacheof(/turf/open/floor/engine/hull/ceiling)
	var/visible = istype(ceiling, /turf/open/floor/engine/hull/ceiling)
	var/exposed_type = ceiling.type
	var/exposed_bases
	if(visible)
		var/list/exposed = ceiling.scraped_layers(1)
		if(!exposed)
			log_world("Shuttle [shuttle_id] found a ceiling without a substrate at [COORD(ceiling)]")
			return
		exposed_type = ceiling.physical_baseturf_type(exposed[1])
		exposed_bases = baseturfs_string_list(exposed[2], ceiling)
	else
		exposed_bases = ceiling.baseturfs_without(ceiling_types)
		if(exposed_bases == ceiling.baseturfs)
			return
		if(islist(exposed_bases) && !length(exposed_bases))
			exposed_bases = /turf/baseturf_bottom
	try
		if(visible)
			ceiling.ScrapeAway(flags = CHANGETURF_SHUTTLE_MOVE)
		else
			ceiling.remove_baseturfs_from_typecache(ceiling_types)
	catch(var/exception/failure)
		log_move_callback_failure(failure, "remove ceiling", ceiling, new_dock)
	if(ceiling.type != exposed_type || ceiling.baseturfs != exposed_bases)
		ceiling.restore_docking_geometry(exposed_type, exposed_bases)
	ceiling.shuttle_ceiling_owner = null

/obj/docking_port/mobile/proc/cleanup_runway(obj/docking_port/stationary/new_dock, list/old_turfs, list/new_turfs, list/areas_to_move, list/underlying_areas, list/moved_atoms, rotation, movement_direction, area/fallback_area, list/shuttle_depths)
	fallback_area.afterShuttleMove(0)
	for(var/i in 1 to underlying_areas.len)
		CHECK_TICK
		var/area/underlying_area = underlying_areas[i]
		underlying_area.afterShuttleMove(0)

	// Parallax handling
	// This needs to be done before the atom after move
	var/new_parallax_dir = NONE
	if(istype(new_dock, /obj/docking_port/stationary/transit))
		new_parallax_dir = preferred_direction
	for(var/i in 1 to areas_to_move.len)
		CHECK_TICK
		var/area/internal_area = areas_to_move[i]
		internal_area.afterShuttleMove(new_parallax_dir) //areas

	var/list/ceiling_areas = moving_ceiling_areas()
	for(var/i in 1 to old_turfs.len)
		CHECK_TICK
		var/turf/old_turf = old_turfs[i]
		var/old_move_mode = old_turfs[old_turf]
		var/turf/old_ceiling = get_step_multiz(old_turf, UP)
		if(old_ceiling)
			remove_departure_ceiling(old_ceiling, new_dock, ceiling_areas)
		if(!(old_move_mode & MOVE_TURF))
			continue
		var/turf/new_turf = new_turfs[i]
		finish_shuttle_turf(old_turf, new_turf, rotation, shuttle_depths?[old_turf])
		var/turf/new_ceiling = get_step_multiz(new_turf, UP) // check if a ceiling is needed
		if(new_ceiling)
			try
				new_ceiling.add_shuttle_ceiling(ceiling_area_for_tile(old_turf), CHANGETURF_SHUTTLE_MOVE)
			catch(var/exception/new_ceiling_failure)
				log_move_callback_failure(new_ceiling_failure, "place ceiling", new_ceiling, new_dock)
	for(var/i in 1 to moved_atoms.len)
		CHECK_TICK
		var/atom/movable/moved_object = moved_atoms[i]
		if(QDELETED(moved_object))
			continue
		var/turf/oldT = moved_atoms[moved_object]
		// The hull has already moved. A faulty occupant must not skip cleanup for the rest of the ship.
		try
			moved_object.afterShuttleMove(oldT, movement_force, dir, preferred_direction, movement_direction, rotation)
		catch(var/exception/failure)
			log_move_callback_failure(failure, "afterShuttleMove", moved_object, new_dock)

	// lateShuttleMove (There had better be a really good reason for additional stages beyond this)

	fallback_area.lateShuttleMove()

	for(var/i in 1 to areas_to_move.len)
		CHECK_TICK
		var/area/internal_area = areas_to_move[i]
		internal_area.lateShuttleMove()

	for(var/i in 1 to underlying_areas.len)
		CHECK_TICK
		var/area/underlying_area = underlying_areas[i]
		underlying_area.lateShuttleMove()

	for(var/i in 1 to old_turfs.len)
		CHECK_TICK
		if(!(old_turfs[old_turfs[i]] & (MOVE_CONTENTS|MOVE_TURF)))
			continue
		var/turf/oldT = old_turfs[i]
		var/turf/newT = new_turfs[i]
		try
			newT.lateShuttleMove(oldT)
		catch(var/exception/turf_failure)
			log_move_callback_failure(turf_failure, "lateShuttleMove", newT, new_dock)

	for(var/i in 1 to moved_atoms.len)
		CHECK_TICK
		var/atom/movable/moved_object = moved_atoms[i]
		if(QDELETED(moved_object))
			continue
		var/turf/oldT = moved_atoms[moved_object]
		try
			moved_object.lateShuttleMove(oldT, movement_force, movement_direction)
		catch(var/exception/failure)
			log_move_callback_failure(failure, "lateShuttleMove", moved_object, new_dock)

/// Keep the original error location alongside the shuttle, destination and failed callback.
/obj/docking_port/mobile/proc/log_move_callback_failure(exception/failure, stage, atom/subject, atom/destination)
	var/obj/docking_port/stationary/berth = destination
	var/target = istype(berth) ? "[berth.shuttle_id] [COORD(berth)]" : COORD(destination)
	log_world("Shuttle [shuttle_id] at [COORD(src)] moving to [target]: [subject?.type] [stage] failed at [failure.file]:[failure.line]: [failure]\n[failure.desc]")
